import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/route_names.dart';
import '../../../core/theme_engine/sanctuary_theme_provider.dart';
import '../../../core/utils/date_format.dart';
import '../../../domain/entities/category.dart';
import '../../../domain/entities/chat_message.dart';
import '../../../domain/entities/companion_profile.dart';
import '../../../services/ai/chat/chatbot_service.dart';
import '../../../services/ai/chat/safina_date_query_parser.dart';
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

  @override
  void initState() {
    super.initState();
    _initConversation();
  }

  @override
  void dispose() {
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _initConversation() async {
    final activeId = ref.read(activeConversationIdProvider);
    if (activeId == null) {
      final repo = ref.read(chatRepositoryProvider);
      final latest = await repo.getLatestConversation();
      if (latest != null && mounted) {
        ref.read(activeConversationIdProvider.notifier).state = latest.id;
      }
    }

    if (widget.entryId != null && mounted) {
      try {
        final entry = await ref.read(diaryRepositoryProvider).getById(widget.entryId!);
        if (entry != null && mounted) {
          final preview = entry.content.length > 150 ? '${entry.content.substring(0, 150)}...' : entry.content;
          _textController.text = 'I want to discuss my entry "${entry.title ?? 'Recent memory'}": "$preview"';
        }
      } catch (_) {}
    }
  }

  Future<void> _startNewChat() async {
    final chatbot = await ref.read(chatbotServiceProvider.future);
    final newId = await chatbot.createConversation();
    ref.read(activeConversationIdProvider.notifier).state = newId;
  }

  Future<void> _sendMessage([String? textToSend]) async {
    final text = (textToSend ?? _textController.text).trim();
    if (text.isEmpty) return;

    final isGenerating = ref.read(chatIsGeneratingProvider);
    if (isGenerating) return;

    _textController.clear();
    var conversationId = ref.read(activeConversationIdProvider);
    if (conversationId == null) {
      final chatbot = await ref.read(chatbotServiceProvider.future);
      conversationId = await chatbot.createConversation();
      ref.read(activeConversationIdProvider.notifier).state = conversationId;
    }

    ref.read(chatIsGeneratingProvider.notifier).state = true;
    _scrollToBottom();

    try {
      final primary = await ref.read(primaryAIProviderProvider.future);
      final isLocalDateOrSearch =
          _currentMode == ChatMode.diarySearch ||
              SafinaDateQueryParser.parse(text) != null;
      if (!primary.isConfigured && !isLocalDateOrSearch) {
        _showApiSetupGuideSheet();
        return;
      }
      final chatbot = await ref.read(chatbotServiceProvider.future);
      await chatbot.sendMessage(
        conversationId: conversationId,
        userMessage: text,
        mode: _currentMode,
      );
    } catch (e) {
      if (mounted) {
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
                '$companionName could not respond. Please check your connection or AI settings.',
              ),
              backgroundColor: theme.colorScheme.error,
              duration: const Duration(seconds: 8),
              action: SnackBarAction(
                label: 'Settings',
                onPressed: () => context.push(RouteNames.aiSettings),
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
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(bottom: BorderSide(color: theme.dividerColor.withValues(alpha: 0.5))),
      ),
      child: Center(
        child: SegmentedButton<ChatMode>(
          showSelectedIcon: false,
          style: ButtonStyle(
            visualDensity: VisualDensity.compact,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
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
    final isTalk = _currentMode == ChatMode.chat;
    final samplePrompts = isTalk
        ? [
            'Tell me an inspiring thought for today',
            'How can I stay focused on my personal goals?',
            'Suggest a creative writing topic',
            'Help me reflect on gratitude',
          ]
        : [
            'What did I write about my goals?',
            'When did I first mention coding?',
            'How many entries did I write this month?',
            'What did I do last weekend?',
          ];

    final companionName =
        ref.watch(companionProfileProvider).value?.effectiveName ?? 'Safina';

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isTalk ? Icons.auto_awesome_rounded : Icons.manage_search_rounded,
              size: 56,
              color: theme.colorScheme.primary.withValues(alpha: 0.7),
            ),
            const SizedBox(height: 16),
            Text(
              isTalk ? 'Talk with $companionName' : 'Search Your Diary',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              isTalk
                  ? '$companionName is your empathetic, thoughtful companion.\nAsk questions, explore ideas, or reflect together.'
                  : '$companionName strictly searches and recalls your personal diary entries.\nDates and citations are accurately provided.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 24),
            if (ref.watch(primaryAIProviderProvider).value?.isConfigured == false) ...[
              Card(
                elevation: 0,
                color: theme.colorScheme.surfaceContainerHighest,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.vpn_key_outlined, size: 20, color: Colors.amber),
                          const SizedBox(width: 8),
                          Text('AI Setup Guide Available',
                              style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'No API key is configured yet. Follow our quick guide to get a free key (Groq, OpenRouter, etc.) and connect your favorite model in seconds.',
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton.icon(
                            icon: const Icon(Icons.help_outline, size: 16),
                            label: const Text('Read Guide'),
                            onPressed: () => context.push(RouteNames.featuresGuide),
                          ),
                          const SizedBox(width: 8),
                          FilledButton.tonalIcon(
                            icon: const Icon(Icons.settings_outlined, size: 16),
                            label: const Text('AI Settings'),
                            onPressed: () => context.push(RouteNames.aiSettings),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
            ],
            const SizedBox(height: 24),
            Text(
              'Try asking:',
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                for (final prompt in samplePrompts)
                  ActionChip(
                    label: Text(prompt, style: theme.textTheme.bodySmall),
                    onPressed: () => _sendMessage(prompt),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInputBar(ThemeData theme, bool isGenerating) {
    final isTalk = _currentMode == ChatMode.chat;
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(top: BorderSide(color: theme.dividerColor)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: SafeArea(
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _textController,
                minLines: 1,
                maxLines: 4,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _sendMessage(),
                decoration: InputDecoration(
                  hintText: isTalk
                      ? 'Talk with ${ref.watch(companionProfileProvider).value?.effectiveName ?? 'Safina'} about anything...'
                      : 'Search your diary entries...',
                  hintStyle: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.hintColor,
                  ),
                  filled: true,
                  fillColor: theme.colorScheme.surfaceContainerHighest
                      .withValues(alpha: 0.35),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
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
          color: isUser
              ? theme.colorScheme.primary
              : theme.colorScheme.surfaceContainerHighest
                  .withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(16).copyWith(
            bottomRight: isUser ? const Radius.circular(2) : null,
            bottomLeft: !isUser ? const Radius.circular(2) : null,
          ),
          border: isUser
              ? null
              : Border.all(
                  color: theme.colorScheme.outlineVariant
                      .withValues(alpha: 0.4),
                ),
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
                color: isUser
                    ? theme.colorScheme.onPrimary
                    : theme.colorScheme.onSurface,
                height: 1.4,
              ),
            ),
            if (!isUser && message.entryRefs.isNotEmpty) ...[
              const SizedBox(height: 10),
              const Divider(height: 12),
              Text(
                'Referenced Entries:',
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final r in message.entryRefs) _EntryRefCard(ref: r),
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
                        ? theme.colorScheme.onPrimary.withValues(alpha: 0.7)
                        : theme.hintColor.withValues(alpha: 0.8),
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
                          ? theme.colorScheme.onPrimary.withValues(alpha: 0.7)
                          : theme.hintColor.withValues(alpha: 0.8),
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
  const _EntryRefCard({required this.ref});

  final EntryReference ref;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final title = (ref.title ?? '').trim();
    final date = ref.date;

    return InkWell(
      onTap: () => context.push(RouteNames.diaryEntryPath(ref.entryId)),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: theme.colorScheme.primary.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.menu_book_outlined,
                size: 14, color: theme.colorScheme.primary),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                title.isEmpty ? date : '$date: $title',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w500,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right,
                size: 14, color: theme.colorScheme.primary),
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
