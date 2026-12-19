/// Category grouping for built-in journal writing templates matching StoryPad categories.
enum WritingTemplateCategory {
  daily('Daily Reflection', '🌅'),
  gratitude('Reflection & Gratitude', '🙏'),
  growth('Growth & Productivity', '🚀'),
  wellness('Health & Wellness', '🌿'),
  creative('Creative & Writing', '✨'),
  travel('Travel', '🧭'),
  special('Special Days & Celebrations', '🎉');

  const WritingTemplateCategory(this.label, this.icon);
  final String label;
  final String icon;
}

/// StoryPad structured prompt template for new or existing diary entries.
class WritingTemplate {
  const WritingTemplate({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.emoji,
    required this.category,
    required this.defaultEntryTitle,
    required this.bodyPrompt,
    this.note,
  });

  final String id;
  final String title;
  final String subtitle;
  final String emoji;
  final WritingTemplateCategory category;
  final String defaultEntryTitle;
  final String bodyPrompt;
  final String? note;

  /// Splits [bodyPrompt] into individual structured prompt cards (matching the
  /// Daily Reflections & Reflection/Review multi-box screens).
  List<String> get promptSections {
    final parts = bodyPrompt
        .split(RegExp(r'\n\s*\n'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    if (parts.isEmpty) return ['Write your reflection...'];
    return parts;
  }

  /// Returns a localized version of this template for [localeCode] (preserving
  /// stable [id], [category], and [emoji]).
  WritingTemplate localizedFor(String localeCode) {
    if (!localeCode.toLowerCase().startsWith('ur')) return this;
    final localized = _urduOverrides[id];
    if (localized == null) return this;
    return WritingTemplate(
      id: id,
      title: localized.title,
      subtitle: localized.subtitle,
      emoji: emoji,
      category: category,
      defaultEntryTitle: localized.title,
      bodyPrompt: localized.bodyPrompt,
      note: localized.note ?? note,
    );
  }

  /// Compiles ONLY answered sections into clean journal prose, strictly
  /// excluding untouched/skipped prompts and gentle template hints so they
  /// never pollute saved entries, timeline snippets, or AI retrieval.
  static String compileAnsweredSections(
    List<({String prompt, String answer})> sections, {
    String freeWriting = '',
  }) {
    final buf = StringBuffer();
    for (final s in sections) {
      final ans = s.answer.trim();
      if (ans.isEmpty) continue;
      if (buf.isNotEmpty) buf.write('\n\n');
      final heading = s.prompt.trim();
      if (heading.isNotEmpty) {
        buf.writeln(heading);
      }
      buf.write(ans);
    }
    final free = freeWriting.trim();
    if (free.isNotEmpty) {
      if (buf.isNotEmpty) buf.write('\n\n');
      buf.write(free);
    }
    return buf.toString().trim();
  }

  static const Map<String, ({String title, String subtitle, String bodyPrompt, String? note})>
      _urduOverrides = {
    'daily_check_in': (
      title: 'روزانہ حال احوال',
      subtitle: 'آج کے خیالات، احساسات اور جذبات محفوظ کریں۔',
      bodyPrompt: 'آج آپ کیسا محسوس کر رہے ہیں؟\n\nآج آپ کے ذہن میں کیا چل رہا ہے؟',
      note: 'بغیر کسی جھجک کے ایمانداری سے اپنے دل کی بات لکھیں۔',
    ),
    'morning_intentions': (
      title: 'صبح کے ارادے',
      subtitle: 'آج کے دن کی ترجیحات اور مزاج طے کریں۔',
      bodyPrompt: 'آج میری تین اہم ترجیحات کیا ہیں؟\n\nآج میں سارا دن کیسا محسوس کرنا چاہتا ہوں؟',
      note: 'پرسکون صبح پورے دن کو سمت دیتی ہے۔',
    ),
    'evening_wind_down': (
      title: 'شام کا سکون',
      subtitle: 'دن بھر کا جائزہ لیں اور ذہنی بوجھ ہلکا کریں۔',
      bodyPrompt: 'آج کیا اچھا رہا؟\n\nآج کس بات نے آزمائش میں ڈالا؟\n\nسونے سے پہلے میں کس فکر کو چھوڑ رہا ہوں؟',
      note: null,
    ),
    'weekly_review': (
      title: 'ہفتہ وار جائزہ',
      subtitle: 'گزشتہ ہفتے پر غور کریں اور اگلے ہفتے کی تیاری کریں۔',
      bodyPrompt: 'اس ہفتے کیا اچھا رہا؟\n\nکون سی بات توقع کے مطابق نہ رہی؟\n\nآنے والے ہفتے میں میری توجہ کس چیز پر ہوگی؟',
      note: null,
    ),
    'monthly_review': (
      title: 'ماہانہ جائزہ',
      subtitle: 'اس مہینے کی ترقی، سبق اور کامیابیاں محفوظ کریں۔',
      bodyPrompt: 'اس مہینے مجھے کس بات پر فخر ہے؟\n\nمیں نے کیا سیکھا؟\n\nاگلے مہینے میں کیا بہتری لاؤں گا؟',
      note: null,
    ),
    'daily_gratitude': (
      title: 'روزانہ شکرگزاری',
      subtitle: 'آج کی چھوٹی بڑی نعمتوں کو یاد کریں۔',
      bodyPrompt: 'آج آپ کن باتوں پر شکر گزار ہیں؟',
      note: 'چھوٹی خوشیوں کا شکر دل کو سکون دیتا ہے۔',
    ),
  };

  static WritingTemplate? byId(String id) {
    for (final t in defaults) {
      if (t.id == id) return t;
    }
    return null;
  }

  /// Adapted from StoryPad's seven bundled YAML catalogs (see licenses/storypad.txt).
  static const defaults = <WritingTemplate>[
    WritingTemplate(
      id: "daily_check_in",
      title: "Daily Check-in",
      subtitle: "Capture daily thoughts, feelings, and emotional state.",
      emoji: "🌤️",
      defaultEntryTitle: "Daily Check-in",
      bodyPrompt: "How are you feeling today?\n\nWhat's been on your mind?",
      note: "Take a minute to write honestly - no judgment, just awareness.",
      category: WritingTemplateCategory.daily,
    ),
    WritingTemplate(
      id: "morning_intentions",
      title: "Morning Intentions",
      subtitle: "Set focus, priorities, and mood for the day.",
      emoji: "🌅",
      defaultEntryTitle: "Morning Intentions",
      bodyPrompt: "What are my top 3 priorities today?\n\nHow do I want to feel throughout the day?",
      category: WritingTemplateCategory.daily,
    ),
    WritingTemplate(
      id: "evening_wind_down",
      title: "Evening Wind-Down",
      subtitle: "Reflect on the day and release lingering thoughts.",
      emoji: "🌙",
      defaultEntryTitle: "Evening Wind-Down",
      bodyPrompt: "What went well today?\n\nWhat challenged me?\n\nWhat am I letting go of before sleep?",
      category: WritingTemplateCategory.daily,
    ),
    WritingTemplate(
      id: "five_minute_journal",
      title: "🕔 5-Minute Journal",
      subtitle: "A structured morning and evening reflection routine.",
      emoji: "⏱️",
      defaultEntryTitle: "🕔 5-Minute Journal",
      bodyPrompt: "I am grateful for...\n\nWhat would make today great?\n\nDaily affirmation: I am...\n\nThree amazing things that happened today...\n\nHow could I have made today even better?",
      category: WritingTemplateCategory.daily,
    ),
    WritingTemplate(
      id: "morning_motivation",
      title: "Morning Motivation",
      subtitle: "Start your day with positivity and focus.",
      emoji: "🎯",
      defaultEntryTitle: "Morning Motivation",
      bodyPrompt: "What's my focus today?\n\nOne thing I'm looking forward to...",
      category: WritingTemplateCategory.daily,
    ),
    WritingTemplate(
      id: "weekly_review",
      title: "Weekly Review",
      subtitle: "Reflect on the past week and plan for the next.",
      emoji: "📅",
      defaultEntryTitle: "Weekly Review",
      bodyPrompt: "What went well?\n\nWhat didn't go as planned?\n\nWhat will I focus on next week?",
      category: WritingTemplateCategory.gratitude,
    ),
    WritingTemplate(
      id: "monthly_review",
      title: "Monthly Review",
      subtitle: "Assess growth, challenges, and lessons from the month.",
      emoji: "📊",
      defaultEntryTitle: "Monthly Review",
      bodyPrompt: "What are you proud of?\n\nWhat did you learn?\n\nWhat will you improve next month?",
      category: WritingTemplateCategory.gratitude,
    ),
    WritingTemplate(
      id: "year_in_review",
      title: "Year in Review",
      subtitle: "Reflect on the entire year and set new intentions.",
      emoji: "🏆",
      defaultEntryTitle: "Year in Review",
      bodyPrompt: "Highlights of the year\n\nBiggest lessons learned\n\nIntentions for the next year",
      category: WritingTemplateCategory.gratitude,
    ),
    WritingTemplate(
      id: "daily_gratitude",
      title: "Daily Gratitude",
      subtitle: "Appreciate the small things that make each day meaningful.",
      emoji: "🙏",
      defaultEntryTitle: "Daily Gratitude",
      bodyPrompt: "What are you grateful for today?",
      note: "Cultivate a positive mindset by noticing the good things in your life, big or small.",
      category: WritingTemplateCategory.gratitude,
    ),
    WritingTemplate(
      id: "weekly_gratitude",
      title: "Weekly Gratitude",
      subtitle: "Acknowledge the highlights and joys of your week.",
      emoji: "💌",
      defaultEntryTitle: "Weekly Gratitude",
      bodyPrompt: "What moments made me smile?\n\nWho am I thankful for this week?",
      category: WritingTemplateCategory.gratitude,
    ),
    WritingTemplate(
      id: "milestone_reflection",
      title: "Milestone Reflection",
      subtitle: "Capture big life or project moments.",
      emoji: "🌟",
      defaultEntryTitle: "Milestone Reflection",
      bodyPrompt: "What happened?\n\nHow did it make me feel?\n\nWhat did I learn?",
      category: WritingTemplateCategory.gratitude,
    ),
    WritingTemplate(
      id: "goal_tracker",
      title: "Goal Tracker",
      subtitle: "Track progress toward a personal or professional goal.",
      emoji: "🎯",
      defaultEntryTitle: "Goal Tracker",
      bodyPrompt: "My goal\n\nWhy is this important?\n\nKey steps to reach it\n\nProgress so far",
      category: WritingTemplateCategory.growth,
    ),
    WritingTemplate(
      id: "project_log",
      title: "Project Log",
      subtitle: "Document updates, progress, and notes for ongoing projects.",
      emoji: "📋",
      defaultEntryTitle: "Project Log",
      bodyPrompt: "Project name\n\nWhat did I accomplish today?\n\nAny blockers or lessons?",
      category: WritingTemplateCategory.growth,
    ),
    WritingTemplate(
      id: "brain_dump",
      title: "Brain Dump",
      subtitle: "Clear your mind by writing everything that's on it.",
      emoji: "💡",
      defaultEntryTitle: "Brain Dump",
      bodyPrompt: "What's on your mind?",
      note: "Don't filter or organize, just write. The goal is to get everything out of your head and onto the page.",
      category: WritingTemplateCategory.growth,
    ),
    WritingTemplate(
      id: "weekly_learning",
      title: "Weekly Learning",
      subtitle: "Log new things learned during the week.",
      emoji: "📚",
      defaultEntryTitle: "Weekly Learning",
      bodyPrompt: "New skills or lessons\n\nHow I can apply them",
      category: WritingTemplateCategory.growth,
    ),
    WritingTemplate(
      id: "skills_tracker",
      title: "Skills Tracker",
      subtitle: "Monitor growth while learning a new skill.",
      emoji: "🛠️",
      defaultEntryTitle: "Skills Tracker",
      bodyPrompt: "Skill I'm learning\n\nCurrent level\n\nWhat I practiced today\n\nWhat I'll try next",
      category: WritingTemplateCategory.growth,
    ),
    WritingTemplate(
      id: "mood_journal",
      title: "Mood Journal",
      subtitle: "Log moods and identify emotional patterns.",
      emoji: "🌈",
      defaultEntryTitle: "Mood Journal",
      bodyPrompt: "Emotion\n\nPossible triggers\n\nWhat helps me feel better?",
      category: WritingTemplateCategory.wellness,
    ),
    WritingTemplate(
      id: "workout_log",
      title: "Workout Log",
      subtitle: "Track your fitness activities and progress.",
      emoji: "🏃",
      defaultEntryTitle: "Workout Log",
      bodyPrompt: "Type\n\nDuration\n\nHow I felt afterward",
      category: WritingTemplateCategory.wellness,
    ),
    WritingTemplate(
      id: "meal_planner",
      title: "Meal Planner",
      subtitle: "Plan meals for the day or week to stay organized.",
      emoji: "🥗",
      defaultEntryTitle: "Meal Planner",
      bodyPrompt: "Breakfast\n\nLunch\n\nDinner\n\nSnacks",
      category: WritingTemplateCategory.wellness,
    ),
    WritingTemplate(
      id: "dream_journal",
      title: "Dream Journal",
      subtitle: "Record and analyze dreams for insights.",
      emoji: "🌌",
      defaultEntryTitle: "Dream Journal",
      bodyPrompt: "What I remember\n\nEmotions felt\n\nPossible meaning or theme",
      category: WritingTemplateCategory.wellness,
    ),
    WritingTemplate(
      id: "self_check_in",
      title: "Self Check-in",
      subtitle: "Reconnect with yourself when you feel off or unclear.",
      emoji: "🌱",
      defaultEntryTitle: "Self Check-in",
      bodyPrompt: "How do I feel right now?\n\nWhat's been on my mind lately?\n\nWhat do I need most today?",
      note: "Take a moment to pause and connect with your inner self, especially when you're feeling overwhelmed.",
      category: WritingTemplateCategory.wellness,
    ),
    WritingTemplate(
      id: "book_review",
      title: "Book Review",
      subtitle: "Capture thoughts, lessons, and favorite quotes from books.",
      emoji: "📖",
      defaultEntryTitle: "Book Review",
      bodyPrompt: "Book title\n\nFavorite part\n\nKey takeaway\n\nQuote I loved",
      category: WritingTemplateCategory.creative,
    ),
    WritingTemplate(
      id: "story_idea",
      title: "Story Idea",
      subtitle: "Jot down new story ideas before they fade.",
      emoji: "✨",
      defaultEntryTitle: "Story Idea",
      bodyPrompt: "Core concept\n\nCharacters\n\nPossible conflict",
      note: "Capture the spark of a new idea before it slips away. Don't worry about details, just get the core concept down.",
      category: WritingTemplateCategory.creative,
    ),
    WritingTemplate(
      id: "character_profile",
      title: "Character Profile",
      subtitle: "Develop detailed profiles for fictional characters.",
      emoji: "👤",
      defaultEntryTitle: "Character Profile",
      bodyPrompt: "Character name\n\nAge / Background\n\nPersonality traits\n\nMotivation\n\nConflict",
      category: WritingTemplateCategory.creative,
    ),
    WritingTemplate(
      id: "trip_planner",
      title: "Trip Planner",
      subtitle: "Organize plans, destinations, and checklists for your next trip.",
      emoji: "🧭",
      defaultEntryTitle: "Trip Planner",
      bodyPrompt: "Destination\n\nDates\n\nMust-visit places\n\nPacking list",
      category: WritingTemplateCategory.travel,
    ),
    WritingTemplate(
      id: "travel_journal",
      title: "Travel Journal",
      subtitle: "Document your experiences, feelings, and discoveries while traveling.",
      emoji: "📸",
      defaultEntryTitle: "Travel Journal",
      bodyPrompt: "What I did today\n\nFavorite moment\n\nSomething unexpected I experienced",
      category: WritingTemplateCategory.travel,
    ),
    WritingTemplate(
      id: "past_memory",
      title: "Past Memory",
      subtitle: "Save an old memory, like the day you were born, a first date, or a past wedding.",
      emoji: "⏳",
      defaultEntryTitle: "Past Memory",
      bodyPrompt: "The original event & date\n\nWhere it took place\n\nWhat I remember most vividly\n\nLooking back on it from today",
      note: "It is never too late to write down an old memory.",
      category: WritingTemplateCategory.special,
    ),
    WritingTemplate(
      id: "my_birthday",
      title: "My Birthday",
      subtitle: "Reflect on the year that passed and set hopes for the year ahead.",
      emoji: "🎂",
      defaultEntryTitle: "My Birthday",
      bodyPrompt: "How I feel turning this age\n\nWhere and how I celebrated\n\nLessons I'm taking with me\n\nHopes for the year ahead",
      category: WritingTemplateCategory.special,
    ),
    WritingTemplate(
      id: "anniversary",
      title: "Anniversary",
      subtitle: "Reflect on a relationship or wedding anniversary.",
      emoji: "💍",
      defaultEntryTitle: "Anniversary",
      bodyPrompt: "How many years together\n\nWhere we are right now\n\nFavorite memory from this year\n\nWhat I love about us",
      category: WritingTemplateCategory.special,
    ),
    WritingTemplate(
      id: "milestone_transition",
      title: "Milestone & Transition",
      subtitle: "For graduations, new homes, career wins, or big life changes.",
      emoji: "📖",
      defaultEntryTitle: "Milestone & Transition",
      bodyPrompt: "The milestone or change\n\nHow I got here & who helped\n\nWhat I will miss or leave behind\n\nWhat I'm excited for next",
      note: "Use this to mark the closing of one chapter and the start of another.",
      category: WritingTemplateCategory.special,
    ),
    WritingTemplate(
      id: "celebrating_others",
      title: "Celebrating Others",
      subtitle: "Capture memories for someone's birthday, a reunion, or a new baby.",
      emoji: "📖",
      defaultEntryTitle: "Celebrating Others",
      bodyPrompt: "Who we are celebrating\n\nWhere we gathered\n\nFavorite moments together\n\nMy wishes for them",
      category: WritingTemplateCategory.special,
    ),
    WritingTemplate(
      id: "holiday_reflection",
      title: "Holiday & Festival",
      subtitle: "For New Year, cultural festivals, or major holidays.",
      emoji: "🎉",
      defaultEntryTitle: "Holiday & Festival",
      bodyPrompt: "The holiday we're marking\n\nTraditions we honored today\n\nMost memorable moment\n\nWhat I'm grateful for this season",
      category: WritingTemplateCategory.special,
    ),
    WritingTemplate(
      id: "in_loving_memory",
      title: "In Loving Memory",
      subtitle: "A remembrance entry for a loved one who has passed away.",
      emoji: "🕊️",
      defaultEntryTitle: "In Loving Memory",
      bodyPrompt: "Who I'm remembering\n\nA place that reminds me of them\n\nA favorite memory of them\n\nWhat they taught me",
      note: "Take your time. There's no right or wrong way to remember someone you love.",
      category: WritingTemplateCategory.special,
    ),
  ];
}
