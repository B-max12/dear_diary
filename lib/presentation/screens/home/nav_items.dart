import 'package:flutter/material.dart';

import '../../../core/routing/route_names.dart';

/// A single navigation destination (sidebar / bottom bar / "More" sheet).
class NavItem {
  const NavItem({
    required this.route,
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String route;
  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

const NavItem navToday = NavItem(
  route: RouteNames.today,
  label: 'Today',
  icon: Icons.wb_sunny_outlined,
  selectedIcon: Icons.wb_sunny,
);
const NavItem navCalendar = NavItem(
  route: RouteNames.calendar,
  label: 'Calendar',
  icon: Icons.calendar_month_outlined,
  selectedIcon: Icons.calendar_month,
);
const NavItem navDiary = NavItem(
  route: RouteNames.diary,
  label: 'Diary',
  icon: Icons.menu_book_outlined,
  selectedIcon: Icons.menu_book,
);
const NavItem navTemplates = NavItem(
  route: RouteNames.templates,
  label: 'Templates',
  icon: Icons.dashboard_customize_outlined,
  selectedIcon: Icons.dashboard_customize,
);
const NavItem navPhotos = NavItem(
  route: RouteNames.photos,
  label: 'Photos',
  icon: Icons.photo_library_outlined,
  selectedIcon: Icons.photo_library,
);
const NavItem navAudio = NavItem(
  route: RouteNames.audio,
  label: 'Audio',
  icon: Icons.mic_none_outlined,
  selectedIcon: Icons.mic,
);
const NavItem navVideos = NavItem(
  route: RouteNames.videos,
  label: 'Videos',
  icon: Icons.videocam_outlined,
  selectedIcon: Icons.videocam,
);
const NavItem navStatistics = NavItem(
  route: RouteNames.statistics,
  label: 'Statistics',
  icon: Icons.insights_outlined,
  selectedIcon: Icons.insights,
);
const NavItem navRoutine = NavItem(
  route: RouteNames.routine,
  label: 'Routine',
  icon: Icons.checklist_outlined,
  selectedIcon: Icons.checklist,
);
const NavItem navReflection = NavItem(
  route: RouteNames.reflection,
  label: 'Reflect',
  icon: Icons.self_improvement_outlined,
  selectedIcon: Icons.self_improvement,
);
const NavItem navAI = NavItem(
  route: RouteNames.ai,
  label: 'Safina',
  icon: Icons.auto_awesome_outlined,
  selectedIcon: Icons.auto_awesome,
);
const NavItem navLetters = NavItem(
  route: RouteNames.letters,
  label: 'Letter to God',
  icon: Icons.mark_email_unread_outlined,
  selectedIcon: Icons.mark_email_unread,
);
const NavItem navContacts = NavItem(
  route: RouteNames.contacts,
  label: 'Contacts',
  icon: Icons.contact_phone_outlined,
  selectedIcon: Icons.contact_phone,
);
const NavItem navReminders = NavItem(
  route: RouteNames.reminders,
  label: 'Remind',
  icon: Icons.alarm_outlined,
  selectedIcon: Icons.alarm,
);
const NavItem navStudyBuddy = NavItem(
  route: RouteNames.studyBuddy,
  label: 'BunBun Study Buddy',
  icon: Icons.cruelty_free_outlined,
  selectedIcon: Icons.cruelty_free_rounded,
);
const NavItem navBankVault = NavItem(
  route: RouteNames.bankVault,
  label: 'Bank Vault',
  icon: Icons.account_balance_outlined,
  selectedIcon: Icons.account_balance,
);
const NavItem navFeaturesGuide = NavItem(
  route: RouteNames.featuresGuide,
  label: 'Features Guide',
  icon: Icons.help_outline_rounded,
  selectedIcon: Icons.help_rounded,
);
const NavItem navMoodIntelligence = NavItem(
  route: RouteNames.moodIntelligence,
  label: 'Mood Intelligence',
  icon: Icons.psychology_outlined,
  selectedIcon: Icons.psychology,
);
const NavItem navGratitude = NavItem(
  route: RouteNames.gratitude,
  label: 'Gratitude Jar',
  icon: Icons.favorite_border_rounded,
  selectedIcon: Icons.favorite_rounded,
);
const NavItem navTimeCapsules = NavItem(
  route: RouteNames.timeCapsules,
  label: 'Time Capsules',
  icon: Icons.hourglass_top_outlined,
  selectedIcon: Icons.hourglass_full,
);
const NavItem navDreams = NavItem(
  route: RouteNames.dreams,
  label: 'Dream Journal',
  icon: Icons.nightlight_round,
  selectedIcon: Icons.nightlight,
);
const NavItem navVoiceJournal = NavItem(
  route: RouteNames.voiceJournal,
  label: 'Voice Journal',
  icon: Icons.mic_outlined,
  selectedIcon: Icons.mic,
);
const NavItem navRelationships = NavItem(
  route: RouteNames.relationships,
  label: 'Circle of Trust',
  icon: Icons.people_outline,
  selectedIcon: Icons.people,
);
const NavItem navSundaySummary = NavItem(
  route: RouteNames.sundaySummary,
  label: 'Sunday Summary',
  icon: Icons.newspaper_outlined,
  selectedIcon: Icons.newspaper,
);
const NavItem navFootsteps = NavItem(
  route: RouteNames.footsteps,
  label: 'World Map & Footsteps',
  icon: Icons.map_outlined,
  selectedIcon: Icons.map,
);
const NavItem navGoogleCalendar = NavItem(
  route: RouteNames.googleCalendarSync,
  label: 'Google Calendar',
  icon: Icons.calendar_today_outlined,
  selectedIcon: Icons.calendar_today,
);
const NavItem navGmailDigest = NavItem(
  route: RouteNames.gmailDigest,
  label: 'Gmail Digest',
  icon: Icons.email_outlined,
  selectedIcon: Icons.email,
);
const NavItem navLifeCorrelator = NavItem(
  route: RouteNames.lifeCorrelator,
  label: 'Life Correlator',
  icon: Icons.bubble_chart_outlined,
  selectedIcon: Icons.bubble_chart,
);
const NavItem navWrapped = NavItem(
  route: RouteNames.wrapped,
  label: 'Diary Wrapped',
  icon: Icons.card_giftcard_outlined,
  selectedIcon: Icons.card_giftcard,
);
const NavItem navSettings = NavItem(
  route: RouteNames.settings,
  label: 'Settings',
  icon: Icons.settings_outlined,
  selectedIcon: Icons.settings,
);
const NavItem navCategories = NavItem(
  route: RouteNames.categories,
  label: 'Categories & Moods',
  icon: Icons.category_outlined,
  selectedIcon: Icons.category,
);

const NavItem navWaxSeal = NavItem(
  route: RouteNames.waxSealWorkshop,
  label: 'Wax Seal Carver',
  icon: Icons.shield_outlined,
  selectedIcon: Icons.shield,
);
const NavItem navEmotionArc = NavItem(
  route: RouteNames.emotionArc,
  label: 'Emotion Arc',
  icon: Icons.timeline_outlined,
  selectedIcon: Icons.timeline,
);
const NavItem navTimeMirror = NavItem(
  route: RouteNames.timeMirror,
  label: 'Time Mirror',
  icon: Icons.flip_outlined,
  selectedIcon: Icons.flip,
);
const NavItem navInsightsHub = NavItem(
  route: RouteNames.insightsHub,
  label: 'Insights',
  icon: Icons.insights_outlined,
  selectedIcon: Icons.insights,
);
const NavItem navDailyRituals = NavItem(
  route: RouteNames.dailyRituals,
  label: 'Daily Rituals',
  icon: Icons.self_improvement_outlined,
  selectedIcon: Icons.self_improvement,
);
const NavItem navArchivalTimeline = NavItem(
  route: RouteNames.archivalTimeline,
  label: 'Archival Timeline',
  icon: Icons.history_edu_outlined,
  selectedIcon: Icons.history_edu,
);

/// Grouped navigation section for the 2-step category "More" sheet & sidebar.
class NavSection {
  const NavSection({required this.title, required this.items});
  final String title;
  final List<NavItem> items;
}

/// 4 clean categories wrapping all journal options without duplicates or
/// removed analytics screens. Routine, Reminders, and Reflect live inside
/// Daily Rituals.
const List<NavSection> navSections = [
  NavSection(
    title: 'Journal & Memories',
    items: [
      navDiary,
      navTemplates,
      navVoiceJournal,
      navDreams,
      navArchivalTimeline,
      navPhotos,
      navAudio,
      navVideos,
      navFootsteps,
    ],
  ),
  NavSection(
    title: 'Insights & Rituals',
    items: [
      navInsightsHub,
      navStatistics,
      navMoodIntelligence,
      navSundaySummary,
      navDailyRituals,
    ],
  ),
  NavSection(
    title: 'Keepsakes',
    items: [
      navGratitude,
      navTimeCapsules,
      navLetters,
      navWaxSeal,
      navRelationships,
    ],
  ),
  NavSection(
    title: 'Tools & Privacy',
    items: [
      navContacts,
      navBankVault,
      navCategories,
      navSettings,
      navFeaturesGuide,
    ],
  ),
];

/// Active navigation routes registered inside ShellRoute.
const List<NavItem> allNavItems = [
  navToday,
  navCalendar,
  navDiary,
  navTemplates,
  navInsightsHub,
  navDailyRituals,
  navMoodIntelligence,
  navArchivalTimeline,
  navFootsteps,
  navGratitude,
  navTimeCapsules,
  navDreams,
  navVoiceJournal,
  navRelationships,
  navSundaySummary,
  navWaxSeal,
  navPhotos,
  navAudio,
  navVideos,
  navStatistics,
  navRoutine,
  navReflection,
  navAI,
  navLetters,
  navContacts,
  navReminders,
  navStudyBuddy,
  navBankVault,
  navCategories,
  navFeaturesGuide,
  navSettings,
];

/// Calm StoryPad-style bottom navigation (3 core tabs + More).
const List<NavItem> mobileNavItems = [
  navToday, // shown as "Timeline"
  navCalendar, // shown as "Calendar"
  navAI, // shown as "Safina"
];
