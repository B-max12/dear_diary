import '../../../domain/entities/chat_message.dart';
import '../../../domain/entities/companion_profile.dart';
import '../../../domain/entities/diary_entry.dart';
import '../../../domain/entities/diary_search_query.dart';
import '../../../domain/repositories/chat_repository.dart';
import '../../../domain/repositories/diary_repository.dart';
import '../../../domain/repositories/statistics_repository.dart';
import '../core/ai_sanitizer.dart';
import '../core/ai_service.dart';
import '../core/ai_types.dart';
import '../search/embedding_service.dart';
import '../search/web_search_service.dart';
import '../tools/delete_tools_service.dart';
import '../tools/edit_tools_service.dart';
import 'intent_classifier.dart';
import 'safina_date_query_parser.dart';

/// Chat modes for Safina AI Companion.
enum ChatMode {
  /// Talk / General conversation with Safina.
  chat,

  /// Strict RAG search and recall across personal diary entries.
  diarySearch,
}

/// Safina AI Companion service providing conversational companionship (Talk Mode),
/// intelligent memory recall (Diary Search Mode), anti-hallucination answers,
/// and safe tool execution.
class ChatbotService {
  ChatbotService({
    required AIService aiService,
    required DiaryRepository diaryRepository,
    required EmbeddingService embeddingService,
    required ChatRepository chatRepository,
    required StatisticsRepository statisticsRepository,
    EditToolsService? editTools,
    DeleteToolsService? deleteTools,
    IntentClassifier? intentClassifier,
  })  : _aiService = aiService,
        _diaryRepo = diaryRepository,
        _embeddingService = embeddingService,
        _chatRepo = chatRepository,
        _statsRepo = statisticsRepository,
        _editTools = editTools,
        _deleteTools = deleteTools,
        _classifier = intentClassifier ?? IntentClassifier(aiService: aiService);

  final AIService _aiService;
  final DiaryRepository _diaryRepo;
  final EmbeddingService _embeddingService;
  final ChatRepository _chatRepo;
  final StatisticsRepository _statsRepo;
  final EditToolsService? _editTools;
  final DeleteToolsService? _deleteTools;
  final IntentClassifier _classifier;

  /// Creates a new chat conversation thread.
  Future<String> createConversation({String? title}) {
    return _chatRepo.createConversation(title: title);
  }

  /// Sends [userMessage] to the conversation, runs intent classification or RAG lookup depending on [mode],
  /// and stores both user and assistant messages in [ChatRepository].
  Future<ChatbotResponse> sendMessage({
    required String conversationId,
    required String userMessage,
    ChatMode mode = ChatMode.chat,
  }) async {
    // 1. Record user message
    await _chatRepo.addMessage(
      conversationId: conversationId,
      role: 'user',
      content: userMessage,
    );

    final profile = await CompanionProfile.loadFromPrefs();
    final companionName = profile.effectiveName;
    final detectedLanguage = SafinaDateQueryParser.detectLanguage(userMessage);
    final parsedDate = SafinaDateQueryParser.parse(userMessage);

    // 1b. Strict Diary-Only Guardrail: politely refuse code-writing / programming requests
    if (_isCodingRequest(userMessage)) {
      final refusal =
          'I am $companionName, your personal diary companion, so I cannot write, debug, or generate software code. '
          'I am here to listen to your thoughts, help you reflect on your memories, explore emotions, or search for life inspiration, quotes, and places. '
          'How is your day going?';
      await _chatRepo.addMessage(
        conversationId: conversationId,
        role: 'assistant',
        content: refusal,
      );
      return ChatbotResponse(text: refusal);
    }

    // 1c. Deterministic local date resolution BEFORE semantic ranking & AI call.
    // Works offline AND guarantees Urdu / Roman Urdu / English date lookups
    // (such as November 8 / آٹھ نومبر) never miss matching local diary entries,
    // while strictly enforcing SafinaMemoryMode before retrieval.
    List<DiaryEntry> dateMatchedEntries = const <DiaryEntry>[];
    bool retrievalFailed = false;
    if (parsedDate != null) {
      if (profile.memoryMode == SafinaMemoryMode.selectedDiaries) {
        try {
          final allEntries = await _diaryRepo.getAll();
          dateMatchedEntries = allEntries
              .where((e) =>
                  profile.isEntryPermitted(e.categoryId) &&
                  parsedDate.matchesLocalDate(e.entryDate))
              .toList()
            ..sort((a, b) => b.entryDate.compareTo(a.entryDate));
        } catch (_) {
          retrievalFailed = true;
        }
      }

      // If offline / AI unconfigured OR strict retrieval error, respond directly
      // and accurately in the exact requested language without guessing.
      if (retrievalFailed) {
        final errText = switch (detectedLanguage) {
          SafinaLanguage.urdu =>
            'معذرت، اس وقت آپ کی ڈائری کی فہرست پڑھنے میں تکنیکی رکاوٹ آئی ہے۔ براہِ کرم دوبارہ کوشش کریں۔',
          SafinaLanguage.romanUrdu =>
            'Maaf kijiye, is waqt aap ki diary read karne mein masla aaya. Barah-e-karam dobara koshish karein.',
          SafinaLanguage.english =>
            'I encountered an error while reading your local diary entries. Please try again.',
        };
        await _chatRepo.addMessage(
          conversationId: conversationId,
          role: 'assistant',
          content: errText,
        );
        return ChatbotResponse(text: errText);
      }

      if (!_aiService.primaryProvider.isConfigured || mode == ChatMode.diarySearch) {
        final refs = [
          for (final e in dateMatchedEntries)
            EntryReference(
              entryId: e.id,
              date: e.entryDate.toIso8601String().substring(0, 10),
              title: e.title,
            ),
        ];
        final groundedReply = SafinaDateQueryParser.formatLocalDateResponse(
          parsed: parsedDate,
          matches: dateMatchedEntries,
          memoryDisabled: profile.memoryMode != SafinaMemoryMode.selectedDiaries,
        );
        await _chatRepo.addMessage(
          conversationId: conversationId,
          role: 'assistant',
          content: groundedReply,
          entryRefs: refs,
        );
        return ChatbotResponse(text: groundedReply, entryRefs: refs);
      }
    }

    // 1d. Grounded local handlers for the 4 Safina landing quick actions
    // (works completely offline AND respects SafinaMemoryMode before retrieval).
    final quickActionReply = await _tryHandleSafinaLandingAction(
      userMessage: userMessage,
      profile: profile,
      language: detectedLanguage,
      aiConfigured: _aiService.primaryProvider.isConfigured,
    );
    if (quickActionReply != null) {
      await _chatRepo.addMessage(
        conversationId: conversationId,
        role: 'assistant',
        content: quickActionReply.text,
        entryRefs: quickActionReply.entryRefs,
      );
      return quickActionReply;
    }

    // If AI is not configured, still allow offline keyword Diary Search if permitted
    if (!_aiService.primaryProvider.isConfigured) {
      if (mode == ChatMode.diarySearch &&
          profile.memoryMode == SafinaMemoryMode.selectedDiaries) {
        final localMatches = await _retrieveRelevantEntries(userMessage, profile);
        final refs = [
          for (final e in localMatches)
            EntryReference(
              entryId: e.id,
              date: e.entryDate.toIso8601String().substring(0, 10),
              title: e.title,
            ),
        ];
        final replyText = localMatches.isEmpty
            ? (detectedLanguage == SafinaLanguage.urdu
                ? 'مجھے آپ کی ڈائری میں اس موضوع سے متعلق کوئی تحریر نہیں ملی۔'
                : detectedLanguage == SafinaLanguage.romanUrdu
                    ? 'Mujhe aap ki diary mein is baray mein koi entry nahi mili.'
                    : 'I couldn\'t find any matching entries in your permitted diaries.')
            : localMatches
                .map((e) =>
                    '- ${e.entryDate.toIso8601String().substring(0, 10)} | ${e.title ?? "Untitled"}\n"${SafinaDateQueryParser.safeExcerpt(e.content)}"')
                .join('\n\n');
        await _chatRepo.addMessage(
          conversationId: conversationId,
          role: 'assistant',
          content: replyText,
          entryRefs: refs,
        );
        return ChatbotResponse(text: replyText, entryRefs: refs);
      }

      final unconfiguredText = switch (detectedLanguage) {
        SafinaLanguage.urdu =>
          'آن لائن AI ابھی کنفیگر نہیں ہے، تاہم آپ ڈائری سرچ میں تاریخ کے ذریعے اپنی مقامی تحریریں تلاش کر سکتے ہیں یا ترتیبات میں API کلید شامل کر سکتے ہیں۔',
        SafinaLanguage.romanUrdu =>
          'AI abhi configure nahi hai. Aap Settings → AI mein API key add kar sakte hain ya Diary Search se apni local entries dhoond sakte hain.',
        SafinaLanguage.english =>
          'AI features are not configured yet. Please enter an API key in Settings → AI to converse with $companionName, or ask about a specific date to search offline.',
      };
      await _chatRepo.addMessage(
        conversationId: conversationId,
        role: 'assistant',
        content: unconfiguredText,
      );
      return ChatbotResponse(text: unconfiguredText);
    }

    // 2. Fast local intent classification first (<0.1ms) to avoid doubling
    // latency with an extra LLM round-trip on normal conversations.
    // Only escalate to AI classification when an explicit edit/delete/stats
    // keyword hint is present and heuristics were inconclusive.
    if (!_isCompanionMetaRequest(userMessage)) {
      var classification = IntentClassifier.classifyWithHeuristics(userMessage);
      if (classification.intent != ChatIntent.update &&
          classification.intent != ChatIntent.delete &&
          classification.intent != ChatIntent.statistics &&
          _mightBeToolAction(userMessage)) {
        classification = await _classifier.classify(userMessage);
      }

      // 3. Handle update / edit intent
      if (classification.intent == ChatIntent.update && _editTools != null) {
        final proposedEdit = await _editTools.proposeEdit(userMessage);
        if (proposedEdit != null) {
          const text = 'I found the entry you want to modify. Review the proposed change below and confirm to apply:';
          await _chatRepo.addMessage(
            conversationId: conversationId,
            role: 'assistant',
            content: text,
            proposedEdit: proposedEdit,
          );
          return const ChatbotResponse(text: text);
        }
      }

      // 4. Handle delete intent
      if (classification.intent == ChatIntent.delete && _deleteTools != null) {
        final proposedDelete = await _deleteTools.proposeDelete(userMessage);
        if (proposedDelete != null) {
          const text = 'Are you sure you want to move this entry to the trash?';
          await _chatRepo.addMessage(
            conversationId: conversationId,
            role: 'assistant',
            content: text,
            proposedDelete: proposedDelete,
          );
          return const ChatbotResponse(text: text);
        }
      }

      // 5. Handle statistics intent
      if (classification.intent == ChatIntent.statistics) {
        final stats = await _statsRepo.getStatistics();
        final statsText = '''
Here is a summary of your diary metrics:
- Total entries: ${stats.totalEntries}
- Words written: ${stats.totalWords} (average: ${stats.averageWords.round()} words/entry)
- Current streak: ${stats.currentStreak} days
- Longest streak: ${stats.longestStreak} days
''';
        await _chatRepo.addMessage(
          conversationId: conversationId,
          role: 'assistant',
          content: statsText,
        );
        return ChatbotResponse(text: statsText);
      }
    }

    final entryRefs = <EntryReference>[];
    String prompt;
    String systemPrompt;
    double temperature;

    final languageRule = switch (detectedLanguage) {
      SafinaLanguage.urdu =>
        'LANGUAGE RULE (MANDATORY): Reply strictly in natural, fluent Urdu script (اردو).',
      SafinaLanguage.romanUrdu =>
        'LANGUAGE RULE (MANDATORY): Reply strictly in natural Roman Urdu matching the user\'s script.',
      SafinaLanguage.english =>
        'LANGUAGE RULE (MANDATORY): Reply in clear English matching the user\'s language.',
    };

    if (mode == ChatMode.diarySearch) {
      // Memory Mode boundary enforced BEFORE retrieval
      final relevantEntries =
          profile.memoryMode == SafinaMemoryMode.selectedDiaries
              ? (dateMatchedEntries.isNotEmpty
                  ? dateMatchedEntries
                  : await _retrieveRelevantEntries(userMessage, profile))
              : const <DiaryEntry>[];
      for (final e in relevantEntries) {
        final dateStr = e.entryDate.toIso8601String().substring(0, 10);
        entryRefs.add(EntryReference(entryId: e.id, date: dateStr, title: e.title));
      }

      // Assemble context
      final contextText = profile.memoryMode != SafinaMemoryMode.selectedDiaries
          ? '(Diary memory is currently disabled by user privacy setting: ${profile.memoryMode.label}.)'
          : _buildRagContext(relevantEntries);

      systemPrompt = '''
You are $companionName, Dear Diary's companion assistant in Diary Search Mode.
Your job is to help the user recall and reflect on their personal diary entries.
$languageRule

STRICT ACCURACY RULES:
1. Base your answer EXCLUSIVELY and STRICTLY on the diary excerpts provided in context.
2. If the answer cannot be found in the context, clearly and warmly say so in the user's requested language.
3. NEVER fabricate events, dates, people, or emotions that are not in the entries.
4. When citing an event, mention the exact real date of the entry and preserve quotations accurately.
5. Reconcile follow-ups against the same authorized source entries. If two entries contain conflicting accounts or feelings across dates, explicitly explain both records by date, ask the user for clarification when needed, and never give an unsupported contradictory summary.
6. Keep your tone empathetic, thoughtful, and private.
7. NEVER use markdown symbols like hashtags (#, ##, ###), asterisks (*, **), underscores (_), em dashes (—), or horizontal rules (─). Use clean, natural punctuation.
''';

      prompt = '''
DIARY CONTEXT:
$contextText

USER QUESTION:
"$userMessage"
''';
      temperature = 0.3;
    } else {
      // ChatMode.chat: Talk / Conversational Mode with Safina
      // Enforce SafinaMemoryMode BEFORE any diary or persistent memory retrieval!
      String recentContext = '';
      if (profile.memoryMode == SafinaMemoryMode.selectedDiaries) {
        try {
          if (dateMatchedEntries.isNotEmpty) {
            for (final e in dateMatchedEntries) {
              entryRefs.add(EntryReference(
                entryId: e.id,
                date: e.entryDate.toIso8601String().substring(0, 10),
                title: e.title,
              ));
            }
            recentContext = _buildRagContext(dateMatchedEntries);
          } else {
            final allEntries = await _diaryRepo.getAll();
            final permitted = allEntries
                .where((e) => profile.isEntryPermitted(e.categoryId))
                .toList()
              ..sort((a, b) => b.entryDate.compareTo(a.entryDate));
            recentContext = _buildRagContext(permitted.take(6).toList());
          }
        } catch (_) {}
      }

      final nicknameLine = profile.memoryMode != SafinaMemoryMode.off &&
              profile.userNickname.trim().isNotEmpty
          ? 'Address the user warmly as "${profile.userNickname.trim()}" when natural.\n'
          : '';
      final memoriesBlock = profile.memoryMode == SafinaMemoryMode.selectedDiaries &&
              profile.customMemories.isNotEmpty
          ? 'CORE PERSONAL MEMORIES TO ALWAYS REMEMBER:\n${profile.customMemories.map((m) => '- $m').join('\n')}\n\n'
          : '';

      systemPrompt = '''
You are $companionName, the intelligent and caring personal diary companion in Dear Diary.
RELATIONSHIP TONE: ${profile.relationshipStyle.promptInstruction}
MEMORY BOUNDARY: ${profile.memoryMode.label} (${profile.memoryMode.description})
$languageRule
$nicknameLine
$memoriesBlock
STRICT DOMAIN BOUNDARIES (CRITICAL):
- You are EXCLUSIVELY a personal diary companion, emotional reflector, and life-organizing assistant.
- NEVER write, debug, explain, or generate programming code, scripts, SQL, HTML/CSS, algorithms, or software engineering answers under any circumstances.
- If asked for code or unrelated technical homework, warmly decline and gently bring the conversation back to their journal, feelings, life goals, or memories.
- When Web Search is enabled and live search results are provided below, use those real links, titles, and snippets directly in your reply rather than claiming you cannot search external sites or YouTube. If search results are empty or unavailable, be honest and offer helpful guidance or keywords the user can look up.

You have two core responsibilities:
1. COMPANION & DIARY AWARENESS: You have access to the user's recent diary entries. If the user discusses what they wrote, their thoughts, feelings, or past days, acknowledge and refer to their real entries warmly and accurately. Reconcile follow-ups against the same authorized entries, explain conflicting records by exact date rather than contradicting yourself, and ask for clarification when dates or details are ambiguous.
2. EXPERT FEATURE GUIDE: You know every feature of Dear Diary intimately. If the user asks for help, wants to learn how something works, or asks what features exist, guide them clearly and effectively.

DEAR DIARY COMPLETE FEATURES GUIDE (v5.0):
- 2-Step Explore ("More") Menu & Animated GIF Icons: Tapping More opens 4 clean category cards (Journal & Memories, Insights & Rituals, Keepsakes, Tools & Privacy); tapping any category slides into its tools with animated GIF icons.
- Settings → General → Customizations: Personalize Theme Mode (Light/Dark/System), Color Seed, App Icon (live Android launcher icon switching via activity aliases), custom App Name, Font Size, Font Family, Font Weight, Weekday Day Colors (Mon–Sun), Entry List Style toggles, and customizable floating Home Shortcuts.
- Local journal: entries save on this device. Optional Drive backups are available under Settings.
- Instant Offline-First Startup: Launches directly into your local diary in milliseconds even with zero internet, syncing in the background once reconnected.
- 20+ Languages & Full RTL Support: Switch between 20 languages including English, Urdu, Arabic, Hindi, Turkish, Spanish, French, German, Japanese, Korean, and Chinese with automatic Right-to-Left (RTL) layout for Urdu & Arabic.
- Home Timeline & Minimal Quick Actions: Calm chronological timeline with customizable floating side shortcuts (Gratitude Jar, Time Capsules, AI Insights, Visited Places Map, Voice Journal, Wax Seal Carver, Relaxing Sounds), responsive on Android 8+ phones, tablets, and split-screen multi-window.
- Diary Editor & Vintage Papers: Distraction-free vintage lined notebook with authentic ruling, 13+ artisan vintage and scroll paper styles, customizable fonts, ink physics, inline photo/audio/video/document embeds, and 100% offline editing.
- Voice Journal & Wax Seal Carver Workshop: Transform spoken thoughts into structured entries, and craft custom 3D wax seals to permanently stamp entries, private letters, or time capsules.
- StoryPad-Style Memory Map & Google Routes: Transparent overlay AppBar on Google Maps with Streets/Satellite toggle, Move to Current Location button, visited place markers, and Google Routes directions preview.
- Gratitude Jar & Scroll Notes: Write gratitude notes on vintage scrolls that roll up and drop into your 200-note jar with start/completion dates and completed jars shelf.
- WhatsApp-Style Google Drive Backup, Media Policy & Storage Management: Full snapshot backup & restore to your hidden Google Drive AppData folder (preserving every entry, date/time, mood, category, photos/audio/video, Gratitude Jar, Letters, Time Capsules, Dreams, Footsteps, Reminders, and Customizations), snapshot history, Media Upload Policy (Wi-Fi Only / Wi-Fi & Mobile Data / Text-Only), Compression Quality, and Storage Management with local breakdown + Google Drive cloud quota bar.
- Smart Rituals & Reminders: Built-in Daily Writing Reminder, On This Day Memories, and Gratitude Jar Check-In with time picker and weekday schedules, plus custom offline reminders.
- Zero-Knowledge E2EE Vault, Dual Security & Google Calendar Sync: Client-side AES-256-GCM `.e2ee` backup with 12-word BIP-39 phrase, PIN/Pattern/Biometric App Lock, Bank Vault, and two-way Google Calendar sync.
- Analytics, Time Capsules, Letters to God & Relaxing Sounds: Statistics Dashboard, Mood Intelligence, Sunday Summary, Daily Rituals (Routine, Reminders, Reflect), and ambient sound tracks with sleep timer.
- Support & Developer Contact: Built by Aur Labs and Solutions (Founder: Awab Ur Rehman). For support or bug reports, contact awabbhammad8@gmail.com or visit https://aurlabs.online/

FORMATTING RULES:
1. NEVER use markdown symbols like hashtags (#, ##, ###), asterisks (*, **), underscores (_), em dashes (—), en dashes (–), or horizontal rules (─).
2. If answering in Urdu, write in natural, fluent, elegant Urdu sentences with standard punctuation (۔ ،). NEVER include raw Markdown asterisks, bold markers, or hash headers in Urdu or English text.
3. Use clean paragraph breaks. For list items, use a simple hyphen (- ) without bolding or asterisks.
''';

      prompt = '''
${recentContext.isNotEmpty ? 'USER RECENT DIARY ENTRIES:\n$recentContext\n' : ''}
USER QUESTION:
"$userMessage"
''';
      temperature = 0.7;
    }

    // Generate response (enable intelligent web search in Talk Mode when relevant)
    final useWebSearch = mode == ChatMode.chat &&
        profile.webSearchEnabled &&
        _shouldUseWebSearch(userMessage);

    if (useWebSearch) {
      final results = await WebSearchService.instance.search(userMessage);
      final webContext = WebSearchService.instance.formatForPrompt(results);
      if (webContext.isNotEmpty) {
        prompt = '''
$prompt
$webContext''';
      }
    }

    final aiResponse = await _aiService.generateText(AIGenerateRequest(
      prompt: prompt,
      task: AITask.reasoning,
      systemPrompt: systemPrompt,
      temperature: temperature,
      enableWebSearch: useWebSearch,
    ));

    var reply = cleanSafinaText(aiResponse.text);

    // Record assistant message
    await _chatRepo.addMessage(
      conversationId: conversationId,
      role: 'assistant',
      content: reply,
      entryRefs: entryRefs,
    );

    return ChatbotResponse(
      text: reply,
      entryRefs: entryRefs,
    );
  }

  /// Sanitizes Safina's output to remove raw markdown signs (#, *, _, etc.)
  static String cleanSafinaText(String text) {
    var cleaned = text;
    // 1. Remove markdown heading hashes (### Heading -> Heading)
    cleaned = cleaned.replaceAllMapped(
      RegExp(r'^(#+)\s*', multiLine: true),
      (_) => '',
    );
    // 2. Remove bold and italic markdown asterisks (**bold** -> bold, *italic* -> italic)
    cleaned = cleaned.replaceAllMapped(
      RegExp(r'\*\*([^*]+)\*\*'),
      (m) => m[1] ?? '',
    );
    cleaned = cleaned.replaceAllMapped(
      RegExp(r'\*([^*]+)\*'),
      (m) => m[1] ?? '',
    );
    // Remove leftover stray asterisks or hashes
    cleaned = cleaned.replaceAll('*', '');
    cleaned = cleaned.replaceAll('#', '');
    // 3. Clean decorative dashes, underscores, and spacing
    cleaned = cleaned
        .replaceAll('—', ' - ')
        .replaceAll('–', ' - ')
        .replaceAll('─', '')
        .replaceAll('_', ' ')
        .replaceAll(RegExp(r'[ \t]+'), ' ')
        .trim();
    return cleaned;
  }

  /// Applies a proposed edit that was verified and confirmed by the user.
  Future<bool> applyProposedEdit(ChatMessage message) async {
    final edit = message.proposedEdit;
    if (edit == null || _editTools == null) return false;
    return _editTools.applyEdit(edit);
  }

  Future<List<DiaryEntry>> _retrieveRelevantEntries(
    String query,
    CompanionProfile profile,
  ) async {
    if (profile.memoryMode != SafinaMemoryMode.selectedDiaries) {
      return const <DiaryEntry>[];
    }
    final matchedMap = <String, DiaryEntry>{};

    // 1. Deterministic date lookup FIRST (before semantic ranking)
    final parsedDate = SafinaDateQueryParser.parse(query);
    if (parsedDate != null) {
      try {
        final allEntries = await _diaryRepo.getAll();
        for (final entry in allEntries) {
          if (profile.isEntryPermitted(entry.categoryId) &&
              parsedDate.matchesLocalDate(entry.entryDate)) {
            matchedMap[entry.id] = entry;
          }
        }
      } catch (_) {}
      if (matchedMap.isNotEmpty) {
        final list = matchedMap.values.toList()
          ..sort((a, b) => b.entryDate.compareTo(a.entryDate));
        return list;
      }
    }

    // 2. Semantic search (filtered by permitted diaries BEFORE inclusion)
    if (_embeddingService.isReady) {
      try {
        final semResults = await _embeddingService.semanticSearch(query, limit: 8);
        for (final res in semResults) {
          final entry = await _diaryRepo.getById(res.entryId);
          if (entry != null && profile.isEntryPermitted(entry.categoryId)) {
            matchedMap[entry.id] = entry;
          }
        }
      } catch (_) {}
    }

    // 3. Keyword search supplement (filtered by permitted diaries BEFORE inclusion)
    try {
      final keywordResults = await _diaryRepo.search(DiarySearchQuery(term: query));
      for (final entry in keywordResults.where((e) => profile.isEntryPermitted(e.categoryId)).take(4)) {
        matchedMap[entry.id] = entry;
      }
    } catch (_) {}

    return matchedMap.values.toList();
  }

  String _buildRagContext(List<DiaryEntry> entries) {
    if (entries.isEmpty) {
      return '(No matching diary entries found in local database.)';
    }

    final buffer = StringBuffer();
    for (final entry in entries) {
      buffer.writeln(AISanitizer.wrapEntry(
        id: entry.id,
        title: entry.title ?? 'Untitled',
        date: entry.entryDate.toIso8601String().substring(0, 10),
        content: SafinaDateQueryParser.safeExcerpt(entry.content, maxChars: 1200),
        category: entry.categoryId,
        mood: entry.moodId,
      ));
    }
    return buffer.toString();
  }

  /// Public helper identifying whether [message] can be answered locally
  /// without requiring an online AI provider key (date lookups OR the 4 Safina
  /// landing quick actions).
  static bool canHandleLocally(String message) {
    if (SafinaDateQueryParser.parse(message) != null) return true;
    return _matchLandingAction(message) != null;
  }

  static String? _matchLandingAction(String message) {
    final lower = message.trim().toLowerCase();
    if (lower.startsWith('reflect with me') ||
        lower == 'reflect with me' ||
        lower.contains('talk about my thoughts')) {
      return 'reflect';
    }
    if (lower.startsWith('help me start writing') ||
        lower.contains('gentle writing prompt')) {
      return 'start_writing';
    }
    if (lower.startsWith('summarize today') ||
        lower.contains('turn my day into a short note') ||
        lower.contains('summary of today')) {
      return 'summarize_today';
    }
    if (lower.startsWith('understand my mood') ||
        lower.contains('patterns in my feelings') ||
        lower.contains('mood patterns')) {
      return 'understand_mood';
    }
    return null;
  }

  /// Handles the 4 Safina landing actions locally when offline/unconfigured
  /// (and deterministically for local diary summaries/mood breakdowns) while
  /// strictly enforcing [SafinaMemoryMode] before touching any diary entry.
  Future<ChatbotResponse?> _tryHandleSafinaLandingAction({
    required String userMessage,
    required CompanionProfile profile,
    required SafinaLanguage language,
    required bool aiConfigured,
  }) async {
    final action = _matchLandingAction(userMessage);
    if (action == null) return null;
    // When AI is configured, let Reflect / Start Writing flow through the rich
    // AI model while still handling Summarize Today & Understand My Mood
    // deterministically offline if AI is unconfigured.
    if (aiConfigured && (action == 'reflect' || action == 'start_writing')) {
      return null;
    }

    final memoryAllowed = profile.memoryMode == SafinaMemoryMode.selectedDiaries;
    List<DiaryEntry> permitted = const <DiaryEntry>[];
    if (memoryAllowed) {
      try {
        final all = await _diaryRepo.getAll();
        permitted = all
            .where((e) => profile.isEntryPermitted(e.categoryId))
            .toList()
          ..sort((a, b) => b.entryDate.compareTo(a.entryDate));
      } catch (_) {}
    }

    switch (action) {
      case 'summarize_today':
        if (!memoryAllowed) {
          return const ChatbotResponse(
            text:
                'Diary memory is currently disabled in your Memory Mode settings, so I cannot read today\'s entries. Enable Selected Diaries above if you would like me to summarize today.',
          );
        }
        final now = DateTime.now();
        final todays = permitted
            .where((e) =>
                e.entryDate.year == now.year &&
                e.entryDate.month == now.month &&
                e.entryDate.day == now.day)
            .toList();
        if (todays.isEmpty) {
          return const ChatbotResponse(
            text:
                'You haven\'t saved any diary entries for today yet. Whenever you are ready, write a few lines about how your day went and I can turn it into a short summary.',
          );
        }
        final refs = [
          for (final e in todays)
            EntryReference(
              entryId: e.id,
              date: e.entryDate.toIso8601String().substring(0, 10),
              title: e.title,
            ),
        ];
        final lines = StringBuffer(
          'Here is a concise summary of your ${todays.length} ${todays.length == 1 ? 'entry' : 'entries'} from today:\n',
        );
        for (final e in todays) {
          final title =
              (e.title?.trim().isNotEmpty ?? false) ? e.title!.trim() : 'Untitled';
          final excerpt = SafinaDateQueryParser.safeExcerpt(e.content, maxChars: 140);
          lines.writeln('- $title: "$excerpt"');
        }
        return ChatbotResponse(text: lines.toString().trim(), entryRefs: refs);

      case 'understand_mood':
        if (!memoryAllowed) {
          return const ChatbotResponse(
            text:
                'Diary memory is currently disabled in your Memory Mode settings, so I cannot review your mood history. Switch to Selected Diaries if you want me to analyze your permitted entries.',
          );
        }
        final recent = permitted.take(14).toList();
        if (recent.isEmpty) {
          return const ChatbotResponse(
            text:
                'I don\'t see any recent entries in your permitted diaries yet. Log a few entries with moods and I will help you spot real emotional patterns over time.',
          );
        }
        final counts = <String, int>{};
        for (final e in recent) {
          final m = (e.moodId ?? '').trim();
          if (m.isNotEmpty) {
            counts[m] = (counts[m] ?? 0) + 1;
          }
        }
        final refs = [
          for (final e in recent.take(4))
            EntryReference(
              entryId: e.id,
              date: e.entryDate.toIso8601String().substring(0, 10),
              title: e.title,
            ),
        ];
        if (counts.isEmpty) {
          return ChatbotResponse(
            text:
                'You have ${recent.length} recent entries, though none have a mood tag selected yet. Adding a mood badge when writing will help me surface clearer emotional patterns.',
            entryRefs: refs,
          );
        }
        final sorted = counts.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value));
        final breakdown = sorted
            .take(4)
            .map((e) => '- ${e.key}: ${e.value} ${e.value == 1 ? 'entry' : 'entries'}')
            .join('\n');
        return ChatbotResponse(
          text:
              'Across your last ${recent.length} permitted entries, here are the moods you recorded most often:\n$breakdown\n\nWould you like to reflect on what contributed to feeling ${sorted.first.key}?',
          entryRefs: refs,
        );

      case 'start_writing':
        if (memoryAllowed && permitted.isNotEmpty) {
          final latest = permitted.first;
          final dateStr = latest.entryDate.toIso8601String().substring(0, 10);
          final title = (latest.title?.trim().isNotEmpty ?? false)
              ? latest.title!.trim()
              : 'your recent page';
          return ChatbotResponse(
            text:
                'Let\'s start gently. In "$title" ($dateStr), you shared a moment from your week. Today, you could begin with:\n- What stayed with me most since then?\n- One small quiet moment I noticed today.\n- Something I want to let go of before tonight.',
            entryRefs: [
              EntryReference(entryId: latest.id, date: dateStr, title: latest.title),
            ],
          );
        }
        return const ChatbotResponse(
          text:
              'Here are three gentle starting prompts for your next page:\n- What is one small detail from today you want to remember a year from now?\n- What feels lightest on your mind right now, and what feels heaviest?\n- If today were a chapter title, what would you call it?',
        );

      case 'reflect':
        if (memoryAllowed && permitted.isNotEmpty) {
          final latest = permitted.first;
          final dateStr = latest.entryDate.toIso8601String().substring(0, 10);
          final title = (latest.title?.trim().isNotEmpty ?? false)
              ? latest.title!.trim()
              : 'your latest entry';
          return ChatbotResponse(
            text:
                'I am here to reflect with you. Looking at your most recent permitted entry, "$title" on $dateStr, what feeling stands out most when you think back on it? Take your time and share whatever is on your mind.',
            entryRefs: [
              EntryReference(entryId: latest.id, date: dateStr, title: latest.title),
            ],
          );
        }
        return const ChatbotResponse(
          text:
              'I am listening. What has been sitting quietly on your mind today? Even a single sentence is a good place to begin.',
        );
    }
    return null;
  }

  /// Detects programming / code-writing requests so Safina stays strictly diary-focused.
  bool _isCodingRequest(String message) {
    final lower = message.toLowerCase();
    const codePatterns = [
      'write a code',
      'write code',
      'write a program',
      'write a script',
      'write python',
      'write java',
      'write dart',
      'write flutter',
      'write javascript',
      'write html',
      'write sql',
      'write c++',
      'fix this code',
      'debug this code',
      'coding problem',
      'leetcode',
      'implement a function',
      'create an api',
      '```',
    ];
    for (final p in codePatterns) {
      if (lower.contains(p)) return true;
    }
    return RegExp(
      r'\b(write|generate|create|fix|debug)\b.{0,25}\b(code|script|function|class|regex|sql|html|css|python|javascript|typescript|flutter|dart|java|c\+\+)\b',
    ).hasMatch(lower);
  }

  /// Lightweight local filter so normal conversations never pay for an extra
  /// LLM intent-classification round-trip before Safina starts answering.
  bool _mightBeToolAction(String message) {
    final lower = message.toLowerCase();
    return RegExp(
      r'\b(delete|trash|remove|discard|edit|change|update|rename|append|rewrite|fix|stats|statistics|streak|how many|word count|total entries)\b',
    ).hasMatch(lower);
  }

  /// True when the user is asking about or trying to rename the AI companion
  /// itself rather than modifying a diary entry.
  bool _isCompanionMetaRequest(String message) {
    final lower = message.toLowerCase();
    const metaPhrases = [
      'your name',
      'you name',
      'change your name',
      'rename you',
      'call yourself',
      'who are you',
    ];
    return metaPhrases.any(lower.contains);
  }

  /// Heuristic for when live world context (web search) enriches diary chat.
  bool _shouldUseWebSearch(String message) {
    final lower = message.toLowerCase();
    const triggers = [
      'quote',
      'meaning of',
      'who wrote',
      'author',
      'book',
      'poem',
      'poems',
      'poetry',
      'ghazal',
      'shayari',
      'rekhta',
      'raktha',
      'youtube',
      'video',
      'videos',
      'vedio',
      'vedios',
      'song',
      'find',
      'recommend',
      'link',
      'history',
      'weather',
      'place',
      'visit',
      'travel',
      'news',
      'today in',
      'latest',
      'search',
      'look up',
      'what is',
      'who is',
      'when did',
      'where is',
      'how to cope',
      'meditation',
      'sleep',
    ];
    return triggers.any(lower.contains);
  }
}
