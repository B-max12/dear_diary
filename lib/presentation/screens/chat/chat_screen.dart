import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/route_names.dart';
import '../../../core/theme_engine/sanctuary_theme_id.dart';
import '../../../core/theme_engine/sanctuary_theme_provider.dart';
import '../../../core/utils/date_format.dart';
import '../../../domain/entities/category.dart';
import '../../../domain/entities/chat_message.dart';
import '../../../domain/entities/companion_profile.dart';
import '../../../services/ai/chat/chatbot_service.dart';
import '../../../services/ai/chat/safina_draft_store.dart';
import '../../../services/security/app_lock_service.dart';
import '../../providers/ai_providers.dart';
import '../../providers/chat_providers.dart';
import '../../providers/companion_providers.dart';
import '../../providers/diary_providers.dart';
import '../../providers/diary_screen_providers.dart';
import '../../widgets/delete_confirm_card.dart';
import '../../widgets/proposed_edit_card.dart';
import 'widgets/chat_history_sidebar.dart';

/// The Safina AI Companion screen (spec Task 21) with:
/// - Dual Mode: Talk / Chat Mode vs Diary Search Mode
/// - Conversation history sidebar (with Star, Lock, Rename, Delete)
/// - Lock screen protection for private chats
/// - Message-level deletion
class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key, this.entryId});

  final String? entryId;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  ChatMode _currentMode = ChatMode.chat;
  bool _suppressDraftSave = false;
  String? _loadedDraftConvId;
  String? _lastFailedMessage;

  @override
  void initState() {
    super.initState();
    _textController.addListener(_onComposerChanged);
    _initConversation();
  }

  @override
  void dispose() {
    _textController.removeListener(_onComposerChanged);
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onComposerChanged() {
    if (_suppressDraftSave) return;
    final convId = ref.read(activeConversationIdProvider);
    SafinaDraftStore.instance.saveDraft(convId, _textController.text);
  }

  Future<void> _restoreDraftFor(String? convId) async {
    final keyId = convId ?? SafinaDraftStore.newConversationKey;
    if (_loadedDraftConvId == keyId) return;
    _loadedDraftConvId = keyId;
    final saved = await SafinaDraftStore.instance.loadDraft(convId);
    if (!mounted) return;
    if (_textController.text != saved) {
      _suppressDraftSave = true;
      _textController.text = saved;
      _textController.selection = TextSelection.collapsed(offset: saved.length);
      _suppressDraftSave = false;
    }
  }

  Future<void> _initConversation() async {
    var activeId = ref.read(activeConversationIdProvider);
    if (activeId == null) {
      final repo = ref.read(chatRepositoryProvider);
      final latest = await repo.getLatestConversation();
      if (latest != null && mounted) {
        activeId = latest.id;
        ref.read(activeConversationIdProvider.notifier).state = latest.id;
      }
    }

    if (widget.entryId != null && mounted) {
      try {
        final entry = await ref.read(diaryRepositoryProvider).getById(widget.entryId!);
        if (entry != null && mounted) {
          final preview = entry.content.length > 150 ? '${entry.content.substring(0, 150)}...' : entry.content;
          final seeded = 'I want to discuss my entry "${entry.title ?? 'Recent memory'}": "$preview"';
          _textController.text = seeded;
          _textController.selection = TextSelection.collapsed(offset: seeded.length);
          _loadedDraftConvId = activeId ?? SafinaDraftStore.newConversationKey;
          return;
        }
      } catch (_) {}
    }

    if (mounted) {
      await _restoreDraftFor(activeId);
    }
  }

  Future<void> _startNewChat() async {
    final chatbot = await ref.read(chatbotServiceProvider.future);
    final newId = await chatbot.createConversation();
    ref.read(activeConversationIdProvider.notifier).state = newId;
    await _restoreDraftFor(newId);
  }

  Future<void> _sendMessage([String? textToSend]) async {
    final fromComposer = textToSend == null;
    final rawComposerAtSubmit = _textController.text;
    final text = (textToSend ?? rawComposerAtSubmit).trim();
    if (text.isEmpty) return;

    final isGenerating = ref.read(chatIsGeneratingProvider);
    if (isGenerating) return;

    var conversationId = ref.read(activeConversationIdProvider);
    if (conversationId == null) {
      final chatbot = await ref.read(chatbotServiceProvider.future);
      conversationId = await chatbot.createConversation();
      await SafinaDraftStore.instance.migrateNewDraft(conversationId);
      _loadedDraftConvId = conversationId;
      ref.read(activeConversationIdProvider.notifier).state = conversationId;
    }

    // Preserve draft in storage BEFORE attempting send so failed, offline,
    // or cancelled sends never lose unsent text.
    if (fromComposer) {
      await SafinaDraftStore.instance.saveDraft(conversationId, rawComposerAtSubmit);
    }

    ref.read(chatIsGeneratingProvider.notifier).state = true;
    if (mounted && _lastFailedMessage != null) {
      setState(() => _lastFailedMessage = null);
    }
    _scrollToBottom();

    try {
      final primary = await ref.read(primaryAIProviderProvider.future);
      final isLocalCapable = _currentMode == ChatMode.diarySearch ||
          ChatbotService.canHandleLocally(text);
      if (!primary.isConfigured && !isLocalCapable) {
        if (mounted) {
          setState(() => _lastFailedMessage = text);
        }
        _showApiSetupGuideSheet();
        return;
      }
      final chatbot = await ref.read(chatbotServiceProvider.future);
      await chatbot.sendMessage(
        conversationId: conversationId,
        userMessage: text,
        mode: _currentMode,
      );

      // Clear ONLY the submitted version on confirmed send; preserve any new
      // text typed by the user while the request was in flight.
      if (fromComposer) {
        final remaining = await SafinaDraftStore.instance.clearSubmittedOnly(
          conversationId: conversationId,
          submittedText: rawComposerAtSubmit,
          currentComposerText: _textController.text,
        );
        if (mounted) {
          _suppressDraftSave = true;
          _textController.text = remaining;
          _textController.selection =
              TextSelection.collapsed(offset: remaining.length);
          _suppressDraftSave = false;
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _lastFailedMessage = text);
        final err = e.toString().toLowerCase();
        if (err.contains('api key') ||
            err.contains('unconfigured') ||
            err.contains('no key found') ||
            err.contains('apikey')) {
          _showApiSetupGuideSheet();
        } else {
          final theme = Theme.of(context);
          final companionName =
              ref.read(companionProfileProvider).value?.effectiveName ??
                  'Safina';
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                '$companionName could not respond. Your draft was preserved.',
              ),
              backgroundColor: theme.colorScheme.error,
              duration: const Duration(seconds: 8),
              action: SnackBarAction(
                label: 'Retry',
                textColor: Colors.white,
                onPressed: () => _sendMessage(text),
              ),
            ),
          );
        }
      }
    } finally {
      if (mounted) {
        ref.read(chatIsGeneratingProvider.notifier).state = false;
        _scrollToBottom();
      }
    }
  }

  Future<void> _openMemoryModeSheet(CompanionProfile current) async {
    final categories =
        ref.read(displayCategoriesProvider).value ?? const <Category>[];
    var selectedMode = current.memoryMode;
    final selectedCats = Set<String>.from(current.allowedCategoryIds);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Safina Memory Mode',
                  style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Choose what context Safina is allowed to access before searching your diary.',
                  style: Theme.of(ctx).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                for (final mode in SafinaMemoryMode.values)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      selectedMode == mode
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                      color: selectedMode == mode
                          ? Theme.of(ctx).colorScheme.primary
                          : null,
                    ),
                    title: Text(
                      mode.label,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(mode.description),
                    onTap: () => setSheetState(() => selectedMode = mode),
                  ),
                if (selectedMode == SafinaMemoryMode.selectedDiaries &&
                    categories.isNotEmpty) ...[
                  const Divider(height: 20),
                  Text(
                    'Approved Diaries (leave all unchecked to allow all)',
                    style: Theme.of(ctx).textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final cat in categories)
                        FilterChip(
                          label: Text(cat.name),
                          selected: selectedCats.contains(cat.id),
                          onSelected: (checked) {
                            setSheetState(() {
                              if (checked) {
                                selectedCats.add(cat.id);
                              } else {
                                selectedCats.remove(cat.id);
                              }
                            });
                          },
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () async {
                      final updated = current.copyWith(
                        memoryMode: selectedMode,
                        allowedCategoryIds: selectedCats.toList(),
                      );
                      await updated.saveToPrefs();
                      ref.invalidate(companionProfileProvider);
                      if (ctx.mounted) Navigator.of(ctx).pop();
                    },
                    child: const Text('Save Memory Preference'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showApiSetupGuideSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 48,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),
            const Icon(Icons.auto_awesome, size: 48, color: Colors.amber),
            const SizedBox(height: 14),
            const Text(
              'Connect an AI Model to Chat',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),
            const Text(
              'To chat with Safina (سفینہ), please connect an AI model by adding an API key. You can get a 100% free, fast key from Groq or OpenRouter in under 2 minutes.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, height: 1.4),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              icon: const Icon(Icons.help_outline_rounded),
              label: const Text('Read AI Setup Guide'),
              onPressed: () {
                Navigator.of(ctx).pop();
                context.push(RouteNames.featuresGuide);
              },
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              icon: const Icon(Icons.settings_outlined),
              label: const Text('Open AI Settings'),
              onPressed: () {
                Navigator.of(ctx).pop();
                context.push(RouteNames.aiSettings);
              },
            ),
          ],
        ),
      ),
    );
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent + 80,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _promptUnlockActive(String convId) async {
    final enabled = await AppLockService.isEnabled();
    if (!mounted) return;

    if (!enabled) {
      // Prompt user to set a PIN
      final pinController = TextEditingController();
      var error = '';

      final set = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: const Row(
              children: [
                Icon(Icons.shield_outlined, size: 22),
                SizedBox(width: 8),
                Text('Set Up Chat PIN'),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Create a 4-digit PIN to access this chat:'),
                const SizedBox(height: 14),
                TextField(
                  controller: pinController,
                  obscureText: true,
                  keyboardType: TextInputType.number,
                  maxLength: 4,
                  autofocus: true,
                  decoration: InputDecoration(
                    hintText: '4-digit PIN',
                    errorText: error.isNotEmpty ? error : null,
                    border: const OutlineInputBorder(),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () async {
                  final text = pinController.text.trim();
                  if (text.length != 4 || int.tryParse(text) == null) {
                    setDialogState(() {
                      error = 'PIN must be exactly 4 digits';
                    });
                    return;
                  }
                  await AppLockService.setPin(text);
                  if (ctx.mounted) Navigator.of(ctx).pop(true);
                },
                child: const Text('Set PIN'),
              ),
            ],
          ),
        ),
      );

      if (set == true) {
        ref.read(unlockedChatIdsProvider.notifier).unlock(convId);
      }
      return;
    }

    if (!mounted) return;
    final pinController = TextEditingController();
    var error = '';

    final unlocked = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.lock_outline, size: 22),
              SizedBox(width: 8),
              Text('Unlock Chat'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Enter your 4-digit PIN to access this chat:'),
              const SizedBox(height: 14),
              TextField(
                controller: pinController,
                obscureText: true,
                keyboardType: TextInputType.number,
                maxLength: 4,
                autofocus: true,
                decoration: InputDecoration(
                  hintText: 'PIN',
                  errorText: error.isNotEmpty ? error : null,
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final valid = await AppLockService.verifyPin(pinController.text.trim());
                if (valid) {
                  if (ctx.mounted) Navigator.of(ctx).pop(true);
                } else {
                  setDialogState(() {
                    error = 'Incorrect PIN';
                  });
                }
              },
              child: const Text('Unlock'),
            ),
          ],
        ),
      ),
    );

    if (unlocked == true) {
      ref.read(unlockedChatIdsProvider.notifier).unlock(convId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final aiServiceAsync = ref.watch(aiServiceProvider);
    final messagesAsync = ref.watch(chatMessagesProvider);
    final isGenerating = ref.watch(chatIsGeneratingProvider);
    final isSidebarOpen = ref.watch(chatHistorySidebarOpenProvider);

    final activeId = ref.watch(activeConversationIdProvider);
    ref.listen<String?>(activeConversationIdProvider, (previous, next) {
      if (previous != next) {
        _restoreDraftFor(next);
      }
    });
    final lockedIds = ref.watch(lockedChatIdsProvider);
    final unlockedIds = ref.watch(unlockedChatIdsProvider);

    final isLocked = activeId != null &&
        lockedIds.contains(activeId) &&
        !unlockedIds.contains(activeId);

    final companionProfile =
        ref.watch(companionProfileProvider).value ?? const CompanionProfile();
    final companionName = companionProfile.effectiveName;
    final sanctuaryDef = ref.watch(activeSanctuaryThemeProvider);
    final atmosphere = ref.watch(sanctuaryAtmosphereProvider);
    final isNight = atmosphere.resolveIsNight(
      Theme.of(context).brightness,
      DateTime.now(),
    );
    final useSanctuary = sanctuaryDef.id.usesSanctuaryChrome;
    final sanctuaryTokens = sanctuaryDef.tokensFor(isNight);

    return aiServiceAsync.when(
      loading: () => Scaffold(
        backgroundColor: useSanctuary ? sanctuaryTokens.background : null,
        appBar: AppBar(title: Text(companionName)),
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (_, __) => Scaffold(
        backgroundColor: useSanctuary ? sanctuaryTokens.background : null,
        appBar: AppBar(title: Text(companionName)),
        body: Center(
          child: Text('Could not initialize $companionName. Please check settings.'),
        ),
      ),
      data: (aiService) {
        final isConfigured = aiService.isConfigured;

        return LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 720;
            final showInlineSidebar = isWide && isSidebarOpen;

            return Scaffold(
              key: _scaffoldKey,
              backgroundColor: useSanctuary ? sanctuaryTokens.background : null,
              drawer: isWide
                  ? null
                  : Drawer(
                      child: SafeArea(
                        child: ChatHistorySidebar(
                          onClose: () => Navigator.of(context).pop(),
                          onNewChat: () {
                            Navigator.of(context).pop();
                            _startNewChat();
                          },
                        ),
                      ),
                    ),
              appBar: AppBar(
                backgroundColor: useSanctuary ? sanctuaryTokens.surface : null,
                foregroundColor: useSanctuary ? sanctuaryTokens.textPrimary : null,
                title: Text(
                  companionName,
                  style: useSanctuary
                      ? TextStyle(
                          fontFamily: sanctuaryDef.headingFontFamily ?? 'serif',
                          fontWeight: FontWeight.w700,
                        )
                      : null,
                ),
                leading: IconButton(
                  tooltip: isWide
                      ? (isSidebarOpen ? 'Hide History' : 'Show History')
                      : 'Chat History',
                  icon: Icon(
                    isWide
                        ? (isSidebarOpen
                            ? Icons.view_sidebar_rounded
                            : Icons.view_sidebar_outlined)
                        : Icons.history_rounded,
                  ),
                  onPressed: () {
                    if (isWide) {
                      ref
                          .read(chatHistorySidebarOpenProvider.notifier)
                          .toggle();
                    } else {
                      _scaffoldKey.currentState?.openDrawer();
                    }
                  },
                ),
                actions: [
                  IconButton(
                    key: const Key('safina_memory_mode_button'),
                    tooltip: 'Memory Mode: ${companionProfile.memoryMode.label}',
                    icon: Icon(
                      switch (companionProfile.memoryMode) {
                        SafinaMemoryMode.off => Icons.memory_outlined,
                        SafinaMemoryMode.thisChatOnly => Icons.chat_bubble_outline_rounded,
                        SafinaMemoryMode.selectedDiaries => Icons.auto_stories_outlined,
                      },
                    ),
                    onPressed: () => _openMemoryModeSheet(companionProfile),
                  ),
                  IconButton(
                    tooltip: 'View Full Analysis',
                    icon: const Icon(Icons.insights_outlined),
                    onPressed: () => context.push(RouteNames.analysis),
                  ),
                  IconButton(
                    tooltip: 'New Conversation',
                    icon: const Icon(Icons.add_comment_outlined),
                    onPressed: _startNewChat,
                  ),
                ],
              ),
              body: Row(
                children: [
                  if (showInlineSidebar)
                    ChatHistorySidebar(
                      onClose: () => ref
                          .read(chatHistorySidebarOpenProvider.notifier)
                          .setOpen(false),
                      onNewChat: _startNewChat,
                    ),
                  Expanded(
                    child: Column(
                      children: [
                        if (!isConfigured) _buildUnconfiguredBanner(theme),
                        if (_lastFailedMessage != null)
                          Container(
                            key: const Key('safina_retry_banner'),
                            color: theme.colorScheme.errorContainer
                                .withValues(alpha: 0.45),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 6,
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.sync_problem_rounded,
                                  size: 16,
                                  color: theme.colorScheme.error,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Message not sent. Draft saved safely.',
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ),
                                TextButton(
                                  key: const Key('safina_retry_send_button'),
                                  onPressed: () => _sendMessage(_lastFailedMessage),
                                  child: const Text('Retry'),
                                ),
                              ],
                            ),
                          ),
                        if (!isLocked) _buildModeSelector(theme),
                        if (isLocked)
                          Expanded(
                            child: _buildLockedPlaceholder(theme, activeId),
                          )
                        else ...[
                          Expanded(
                            child: messagesAsync.when(
                              data: (messages) {
                                if (messages.isEmpty && !isGenerating) {
                                  return _buildEmptyState(theme);
                                }
                                return ListView.builder(
                                  controller: _scrollController,
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 12),
                                  itemCount:
                                      messages.length + (isGenerating ? 1 : 0),
                                  itemBuilder: (context, index) {
                                    if (index == messages.length) {
                                      return const _TypingIndicatorBubble();
                                    }
                                    return _ChatBubble(
                                      message: messages[index],
                                    );
                                  },
                                );
                              },
                              loading: () => const Center(
                                child: CircularProgressIndicator(),
                              ),
                              error: (_, __) => const Center(
                                child: Text('Could not load chat messages.'),
                              ),
                            ),
                          ),
                          _buildInputBar(theme, isGenerating),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildLockedPlaceholder(ThemeData theme, String convId) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.lock_rounded,
                size: 56,
                color: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Locked Conversation',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'This chat is secured with your PIN to protect your privacy.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              icon: const Icon(Icons.lock_open_rounded, size: 18),
              label: const Text('Unlock Chat'),
              onPressed: () => _promptUnlockActive(convId),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUnconfiguredBanner(ThemeData theme) {
    return Container(
      color: theme.colorScheme.errorContainer.withValues(alpha: 0.4),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Icon(Icons.info_outline, size: 18, color: theme.colorScheme.error),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'AI is not configured. Visit Settings → AI.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onErrorContainer,
              ),
            ),
          ),
          TextButton(
            onPressed: () => context.push(RouteNames.aiSettings),
            child: const Text('Settings'),
          ),
        ],
      ),
    );
  }

  Widget _buildModeSelector(ThemeData theme) {
    final companionName =
        ref.watch(companionProfileProvider).value?.effectiveName ?? 'Safina';
    final sanctuaryDef = ref.watch(activeSanctuaryThemeProvider);
    final atmosphere = ref.watch(sanctuaryAtmosphereProvider);
    final isNight = atmosphere.resolveIsNight(theme.brightness, DateTime.now());
    final useSanctuary = sanctuaryDef.id.usesSanctuaryChrome;
    final tokens = sanctuaryDef.tokensFor(isNight);
    final accent = useSanctuary ? tokens.primaryAccent : theme.colorScheme.primary;
    final onAccent = useSanctuary
        ? (accent.computeLuminance() > 0.55 ? Colors.black87 : Colors.white)
        : theme.colorScheme.onPrimary;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: useSanctuary ? tokens.surface : theme.colorScheme.surface,
        border: Border(
          bottom: BorderSide(
            color: useSanctuary
                ? tokens.border.withValues(alpha: 0.6)
                : theme.dividerColor.withValues(alpha: 0.5),
          ),
        ),
      ),
      child: Center(
        child: SegmentedButton<ChatMode>(
          showSelectedIcon: false,
          style: ButtonStyle(
            visualDensity: VisualDensity.compact,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            backgroundColor: WidgetStateProperty.resolveWith((states) {
              if (states.contains(WidgetState.selected)) return accent;
              return useSanctuary ? tokens.background : null;
            }),
            foregroundColor: WidgetStateProperty.resolveWith((states) {
              if (states.contains(WidgetState.selected)) return onAccent;
              return useSanctuary ? tokens.textPrimary : null;
            }),
            side: useSanctuary
                ? WidgetStatePropertyAll(BorderSide(color: tokens.border))
                : null,
          ),
          segments: [
            ButtonSegment<ChatMode>(
              value: ChatMode.chat,
              icon: const Icon(Icons.chat_bubble_outline_rounded, size: 16),
              label: Text('Talk with $companionName'),
            ),
            const ButtonSegment<ChatMode>(
              value: ChatMode.diarySearch,
              icon: Icon(Icons.manage_search_rounded, size: 18),
              label: Text('Diary Search'),
            ),
          ],
          selected: {_currentMode},
          onSelectionChanged: (newSelection) {
            if (newSelection.isNotEmpty) {
              setState(() => _currentMode = newSelection.first);
            }
          },
        ),
      ),
    );
  }

  Widget _buildEmptyState(ThemeData theme) {
    final sanctuaryDef = ref.watch(activeSanctuaryThemeProvider);
    final atmosphere = ref.watch(sanctuaryAtmosphereProvider);
    final isNight = atmosphere.resolveIsNight(theme.brightness, DateTime.now());
    final useSanctuary = sanctuaryDef.id.usesSanctuaryChrome;
    final tokens = sanctuaryDef.tokensFor(isNight);
    final companionName =
        ref.watch(companionProfileProvider).value?.effectiveName ?? 'Safina';

    final headingFamily =
        useSanctuary ? (sanctuaryDef.headingFontFamily ?? 'serif') : 'serif';
    final accent = useSanctuary ? tokens.primaryAccent : theme.colorScheme.primary;
    final cardSurface = useSanctuary
        ? tokens.surface
        : theme.colorScheme.surfaceContainerLowest;
    final borderCol = useSanctuary
        ? tokens.border
        : theme.colorScheme.outlineVariant.withValues(alpha: 0.5);
    final primaryText =
        useSanctuary ? tokens.textPrimary : theme.colorScheme.onSurface;
    final secondaryText = useSanctuary
        ? tokens.textSecondary
        : theme.colorScheme.onSurfaceVariant;

    final headerGradient = switch (sanctuaryDef.id) {
      SanctuaryThemeId.storybook => const [Color(0xFF3E3A5E), Color(0xFF9C7B5C)],
      SanctuaryThemeId.typewriter => const [Color(0xFF2B2016), Color(0xFF6B4C2B)],
      SanctuaryThemeId.etherealGlass => const [Color(0xFF282454), Color(0xFF8B7AE0)],
      SanctuaryThemeId.jadeSerenity => const [Color(0xFFD5E9DC), Color(0xFFF3EFE6)],
      SanctuaryThemeId.myWorld => const [Color(0xFFCDE1EF), Color(0xFFF1E7F9)],
      SanctuaryThemeId.classic => [
          theme.colorScheme.primaryContainer,
          theme.colorScheme.surface,
        ],
    };
    final darkBanner = sanctuaryDef.id == SanctuaryThemeId.storybook ||
        sanctuaryDef.id == SanctuaryThemeId.typewriter ||
        sanctuaryDef.id == SanctuaryThemeId.etherealGlass;
    final bannerTitleColor = darkBanner ? Colors.white : primaryText;
    final bannerSubColor = darkBanner
        ? Colors.white.withValues(alpha: 0.88)
        : secondaryText;

    final bannerAsset =
        useSanctuary ? sanctuaryDef.assets.heroFor(isNight) : null;

    final bannerGlyph = switch (sanctuaryDef.id) {
      SanctuaryThemeId.storybook => '🏮',
      SanctuaryThemeId.typewriter => '🪔',
      SanctuaryThemeId.etherealGlass => '🪷',
      SanctuaryThemeId.jadeSerenity => '🌸',
      SanctuaryThemeId.myWorld => '✨',
      SanctuaryThemeId.classic => '🌿',
    };

    final actions = <({
      Key key,
      IconData icon,
      String title,
      String subtitle,
      String prompt,
    })>[
      (
        key: const Key('safina_action_reflect'),
        icon: Icons.edit_note_rounded,
        title: 'Reflect with me',
        subtitle: 'Talk about your thoughts',
        prompt: 'Reflect with me about my thoughts today',
      ),
      (
        key: const Key('safina_action_start_writing'),
        icon: Icons.lightbulb_outline_rounded,
        title: 'Help me start writing',
        subtitle: 'Get a gentle prompt',
        prompt: 'Help me start writing with a gentle writing prompt',
      ),
      (
        key: const Key('safina_action_summarize_today'),
        icon: Icons.format_list_bulleted_rounded,
        title: 'Summarize today',
        subtitle: 'Turn your day into a short note',
        prompt: 'Summarize today',
      ),
      (
        key: const Key('safina_action_understand_mood'),
        icon: Icons.show_chart_rounded,
        title: 'Understand my mood',
        subtitle: 'Find patterns in your feelings',
        prompt: 'Understand my mood patterns',
      ),
    ];

    return SingleChildScrollView(
      key: const Key('safina_landing_view'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Illustrated Safina Landing Header (matches Row 2 Col 2 across all 5 boards)
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Container(
              height: 118,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: headerGradient,
                ),
                border: Border.all(color: borderCol.withValues(alpha: 0.6)),
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (bannerAsset != null)
                    Image.asset(
                      bannerAsset,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                    ),
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        colors: [
                          headerGradient.first.withValues(alpha: 0.72),
                          headerGradient.last.withValues(alpha: 0.28),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 16,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                companionName,
                                style: TextStyle(
                                  fontFamily: headingFamily,
                                  fontSize: 25,
                                  fontWeight: FontWeight.w700,
                                  color: bannerTitleColor,
                                  height: 1.1,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Your gentle guide for reflection.',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: bannerSubColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(bannerGlyph, style: const TextStyle(fontSize: 34)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 14),

          // Support prompt pill matching boards
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: cardSurface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: borderCol),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'How can I support you today?',
                    style: TextStyle(
                      fontFamily: headingFamily,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: primaryText,
                    ),
                  ),
                ),
                Icon(Icons.chevron_right_rounded, size: 18, color: secondaryText),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // Four Reference Action Cards wired to real local + AI flows
          for (final item in actions)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Material(
                color: cardSurface,
                borderRadius: BorderRadius.circular(18),
                child: InkWell(
                  key: item.key,
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => _sendMessage(item.prompt),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: borderCol),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.14),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(item.icon, size: 20, color: accent),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.title,
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  color: primaryText,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                item.subtitle,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: secondaryText,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: secondaryText,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

          if (ref.watch(primaryAIProviderProvider).value?.isConfigured ==
              false) ...[
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: cardSurface.withValues(alpha: 0.8),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: borderCol),
              ),
              child: Row(
                children: [
                  Icon(Icons.vpn_key_outlined, size: 18, color: accent),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Offline local reflection & date search active. Add an AI key for open conversation.',
                      style: TextStyle(fontSize: 11.5, color: secondaryText),
                    ),
                  ),
                  TextButton(
                    onPressed: () => context.push(RouteNames.aiSettings),
                    child: const Text('AI Setup'),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildInputBar(ThemeData theme, bool isGenerating) {
    final isTalk = _currentMode == ChatMode.chat;
    final sanctuaryDef = ref.watch(activeSanctuaryThemeProvider);
    final atmosphere = ref.watch(sanctuaryAtmosphereProvider);
    final isNight = atmosphere.resolveIsNight(theme.brightness, DateTime.now());
    final useSanctuary = sanctuaryDef.id.usesSanctuaryChrome;
    final tokens = sanctuaryDef.tokensFor(isNight);
    final accent = useSanctuary ? tokens.primaryAccent : theme.colorScheme.primary;

    return Container(
      decoration: BoxDecoration(
        color: useSanctuary ? tokens.surface : theme.colorScheme.surface,
        border: Border(
          top: BorderSide(
            color: useSanctuary ? tokens.border : theme.dividerColor,
          ),
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: SafeArea(
        child: Row(
          children: [
            Expanded(
              child: TextField(
                key: const Key('safina_composer_field'),
                controller: _textController,
                minLines: 1,
                maxLines: 4,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _sendMessage(),
                style: useSanctuary
                    ? TextStyle(color: tokens.textPrimary)
                    : null,
                decoration: InputDecoration(
                  hintText: isTalk
                      ? 'Talk with ${ref.watch(companionProfileProvider).value?.effectiveName ?? 'Safina'} about anything...'
                      : 'Search your diary entries...',
                  hintStyle: theme.textTheme.bodyMedium?.copyWith(
                    color: useSanctuary ? tokens.textSecondary : theme.hintColor,
                  ),
                  filled: true,
                  fillColor: useSanctuary
                      ? tokens.background.withValues(alpha: 0.72)
                      : theme.colorScheme.surfaceContainerHighest
                          .withValues(alpha: 0.35),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: useSanctuary
                        ? BorderSide(color: tokens.border)
                        : BorderSide.none,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: useSanctuary
                        ? BorderSide(color: tokens.border)
                        : BorderSide.none,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              key: const Key('safina_send_button'),
              style: IconButton.styleFrom(backgroundColor: accent),
              icon: isGenerating
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.send_rounded, size: 20),
              onPressed: isGenerating ? null : () => _sendMessage(),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChatBubble extends ConsumerWidget {
  const _ChatBubble({required this.message});

  final ChatMessage message;

  Future<void> _handleDeleteMessage(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Message?'),
        content: const Text(
          'Are you sure you want to delete this message? This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(chatRepositoryProvider).deleteMessage(message.id);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isUser = message.isUser;
    final sanctuaryDef = ref.watch(activeSanctuaryThemeProvider);
    final atmosphere = ref.watch(sanctuaryAtmosphereProvider);
    final isNight = atmosphere.resolveIsNight(theme.brightness, DateTime.now());
    final useSanctuary = sanctuaryDef.id.usesSanctuaryChrome;
    final tokens = sanctuaryDef.tokensFor(isNight);
    final accent = useSanctuary ? tokens.primaryAccent : theme.colorScheme.primary;
    final onAccent = useSanctuary
        ? (accent.computeLuminance() > 0.55 ? Colors.black87 : Colors.white)
        : theme.colorScheme.onPrimary;
    final assistantBg = useSanctuary
        ? tokens.surface
        : theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.45);
    final assistantBorder = useSanctuary
        ? tokens.border
        : theme.colorScheme.outlineVariant.withValues(alpha: 0.4);
    final assistantText =
        useSanctuary ? tokens.textPrimary : theme.colorScheme.onSurface;
    final assistantMuted =
        useSanctuary ? tokens.textSecondary : theme.hintColor.withValues(alpha: 0.8);

    // Destructive delete proposal (Task 23).
    if (!isUser && message.proposedDelete != null) {
      return DeleteConfirmCard(message: message);
    }

    // Proposed edit card (Task 22).
    if (!isUser && message.proposedEdit != null) {
      return ProposedEditCard(message: message);
    }

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: EdgeInsets.only(
          left: isUser ? 48 : 12,
          right: isUser ? 12 : 48,
          bottom: 8,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isUser ? accent : assistantBg,
          borderRadius: BorderRadius.circular(16).copyWith(
            bottomRight: isUser ? const Radius.circular(2) : null,
            bottomLeft: !isUser ? const Radius.circular(2) : null,
          ),
          border: isUser ? null : Border.all(color: assistantBorder),
        ),
        child: Column(
          crossAxisAlignment:
              isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            SelectableText(
              isUser
                  ? message.content
                  : ChatbotService.cleanSafinaText(message.content),
              style: theme.textTheme.bodyMedium?.copyWith(
                fontFamily: useSanctuary ? sanctuaryDef.bodyFontFamily : null,
                color: isUser ? onAccent : assistantText,
                height: 1.4,
              ),
            ),
            if (!isUser && message.entryRefs.isNotEmpty) ...[
              const SizedBox(height: 10),
              Divider(height: 12, color: assistantBorder),
              Text(
                'Referenced Entries:',
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: accent,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final r in message.entryRefs)
                    _EntryRefCard(ref: r, accent: accent),
                ],
              ),
            ],
            const SizedBox(height: 6),
            // Timestamp and delete icon row
            Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment:
                  isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
              children: [
                Text(
                  DiaryDateFormat.time(message.createdAt),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: isUser
                        ? onAccent.withValues(alpha: 0.72)
                        : assistantMuted,
                    fontSize: 10,
                  ),
                ),
                const SizedBox(width: 6),
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => _handleDeleteMessage(context, ref),
                  child: Padding(
                    padding: const EdgeInsets.all(2),
                    child: Icon(
                      Icons.delete_outline_rounded,
                      size: 14,
                      color: isUser
                          ? onAccent.withValues(alpha: 0.72)
                          : assistantMuted,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _EntryRefCard extends StatelessWidget {
  const _EntryRefCard({required this.ref, this.accent});

  final EntryReference ref;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accentColor = accent ?? theme.colorScheme.primary;
    final title = (ref.title ?? '').trim();
    final date = ref.date;

    return InkWell(
      onTap: () => context.push(RouteNames.diaryEntryPath(ref.entryId)),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: accentColor.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: accentColor.withValues(alpha: 0.28)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.menu_book_outlined, size: 14, color: accentColor),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                title.isEmpty ? date : '$date: $title',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: accentColor,
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right, size: 14, color: accentColor),
          ],
        ),
      ),
    );
  }
}

class _TypingIndicatorBubble extends StatelessWidget {
  const _TypingIndicatorBubble();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(left: 12, bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest
              .withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(16).copyWith(
            bottomLeft: const Radius.circular(2),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _PulsingDot(color: theme.colorScheme.primary),
            const SizedBox(width: 4),
            _PulsingDot(color: theme.colorScheme.primary),
            const SizedBox(width: 4),
            _PulsingDot(color: theme.colorScheme.primary),
          ],
        ),
      ),
    );
  }
}

class _PulsingDot extends StatefulWidget {
  const _PulsingDot({required this.color});

  final Color color;

  @override
  State<_PulsingDot> createState() => _PulsingDotState();
}

class _PulsingDotState extends State<_PulsingDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _controller,
      child: Container(
        width: 6,
        height: 6,
        decoration: BoxDecoration(
          color: widget.color,
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}
