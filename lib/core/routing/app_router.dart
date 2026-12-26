import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme_engine/sanctuary_theme_id.dart';
import '../../core/theme_engine/sanctuary_theme_provider.dart';
import '../../core/utils/app_uuid.dart';
import '../../core/utils/date_iso.dart';
import '../../domain/entities/voice_entry_extra.dart';
import '../../domain/entities/writing_template.dart';
import '../../presentation/providers/security_providers.dart';
import '../../presentation/screens/analysis/analysis_screen.dart';
import '../../presentation/screens/analysis/insights_hub_screen.dart';
import '../../presentation/screens/analysis/mood_intelligence_screen.dart';
import '../../presentation/screens/diary/sanctuary_entry_editor_screen.dart';
import '../../presentation/screens/diary/sanctuary_entry_reader_screen.dart';
import '../../presentation/screens/map/footsteps_map_screen.dart';
import '../../presentation/screens/map/world_map_screen.dart';
// Google feature screens kept for future use
// import '../../presentation/screens/calendar/google_calendar_sync_screen.dart';
// import '../../presentation/screens/settings/gmail_digest_screen.dart';
import '../../presentation/screens/audio/audio_library_screen.dart';
import '../../presentation/screens/audio/voice_journal_screen.dart';
import '../../presentation/screens/calendar/calendar_screen.dart';
import '../../presentation/screens/categories/category_manager_screen.dart';
import '../../presentation/screens/chat/chat_screen.dart';
import '../../presentation/screens/community/community_screen.dart';
import '../../presentation/screens/analysis/sunday_summary_screen.dart';
import '../../presentation/screens/conflict_resolution_screen.dart';
import '../../presentation/screens/contacts/contacts_screen.dart';
import '../../presentation/screens/diary/diary_list_screen.dart';
import '../../presentation/screens/diary/entry_editor_screen.dart';
import '../../presentation/screens/dreams/dream_journal_screen.dart';
import '../../presentation/screens/export/export_screen.dart';
import '../../presentation/screens/gratitude/gratitude_jar_screen.dart';
import '../../presentation/screens/relationships/relationship_directory_screen.dart';
import '../../presentation/screens/home/home_shell.dart';
import '../../presentation/screens/home/more_screen.dart';
import '../../presentation/screens/home/nav_items.dart';
import '../../presentation/screens/jade/calligraphy_entry_screen.dart';
import '../../presentation/screens/onboarding/choose_ui_screen.dart';
import '../../presentation/screens/onboarding/onboarding_flow_screen.dart';
import '../../presentation/screens/guide/features_guide_screen.dart';
import '../../presentation/screens/letters/letter_editor_screen.dart';
import '../../presentation/screens/letters/letter_list_screen.dart';
import '../../presentation/screens/letters/time_capsule_editor_screen.dart';
import '../../presentation/screens/letters/time_capsule_list_screen.dart';
import '../../presentation/screens/photos/photo_album_screen.dart';
import '../../presentation/screens/profile/profile_screen.dart';
import '../../presentation/screens/reflection/reflection_history_screen.dart';
import '../../presentation/screens/reflection/reflection_screen.dart';
import '../../presentation/screens/reminders/reminders_screen.dart';
import '../../presentation/screens/routine/daily_rituals_screen.dart';
import '../../presentation/screens/routine/routine_screen.dart';
import '../../presentation/screens/search/search_screen.dart';
import '../../presentation/screens/security/e2ee_backup_screen.dart';
import '../../presentation/screens/security/lock_screen.dart';
import '../../presentation/screens/security/security_settings_screen.dart';
import '../../presentation/screens/settings/ai_settings_screen.dart';
import '../../presentation/screens/settings/customizations_screen.dart';
import '../../presentation/screens/settings/my_world_studio_screen.dart';
import '../../presentation/screens/templates/guided_template_screen.dart';
import '../../presentation/screens/templates/templates_screen.dart';
import '../../presentation/screens/typewriter/typewriter_entry_screen.dart';
import '../../presentation/screens/settings/data_backup_screen.dart';
import '../../presentation/screens/settings/language_picker_screen.dart';
import '../../presentation/screens/settings/settings_screen.dart';
import '../../presentation/screens/settings/storage_management_screen.dart';
import '../../presentation/screens/splash/splash_screen.dart';
import '../../presentation/screens/statistics/statistics_screen.dart';
import '../../presentation/screens/today/today_screen.dart';
import '../../presentation/screens/trash/trash_screen.dart';
import '../../presentation/screens/vault/bank_vault_screen.dart';
import '../../presentation/screens/videos/video_library_screen.dart';
import '../../presentation/screens/search/archival_timeline_screen.dart';
import '../../presentation/screens/workshop/wax_seal_carver_screen.dart';
import '../../presentation/widgets/placeholder_screen.dart';
import 'route_names.dart';

class _RouterRefreshNotifier extends ChangeNotifier {
  void refresh() => notifyListeners();
}

/// Single source of truth for navigation.
final Provider<GoRouter> appRouterProvider = Provider<GoRouter>((ref) {
  // Triggers GoRouter redirect re-evaluation when session changes.
  final refreshNotifier = _RouterRefreshNotifier();
  ref.onDispose(refreshNotifier.dispose);

  ref.listen<bool>(appLockStateProvider, (_, __) {
    refreshNotifier.refresh();
  });
  return GoRouter(
    initialLocation: RouteNames.splash,
    refreshListenable: refreshNotifier,
    redirect: (context, state) => evaluateRedirect(
      state.matchedLocation,
      isLocked: ref.read(appLockStateProvider),
    ),
    routes: [
      GoRoute(
        path: RouteNames.lock,
        pageBuilder: (context, state) =>
            _fadePage(state: state, child: const LockScreen()),
      ),
      GoRoute(
        path: RouteNames.splash,
        pageBuilder: (context, state) =>
            _fadePage(state: state, child: const SplashScreen()),
      ),
      GoRoute(
        path: RouteNames.onboarding,
        pageBuilder: (context, state) =>
            _fadePage(state: state, child: const OnboardingFlowScreen()),
      ),
      GoRoute(
        path: RouteNames.chooseUi,
        pageBuilder: (context, state) =>
            _fadePage(state: state, child: const ChooseUiScreen()),
      ),
      GoRoute(
        path: RouteNames.typewriterEntry,
        pageBuilder: (context, state) => _fadePage(
          state: state,
          child: TypewriterEntryScreen(
            initialMoodId: state.uri.queryParameters['mood'],
            initialTitle: state.uri.queryParameters['title'],
            initialContent: state.uri.queryParameters['content'],
          ),
        ),
      ),
      GoRoute(
        path: RouteNames.calligraphyEntry,
        pageBuilder: (context, state) => _fadePage(
          state: state,
          child: CalligraphyEntryScreen(
            initialMoodId: state.uri.queryParameters['mood'],
            initialTitle: state.uri.queryParameters['title'],
            initialContent: state.uri.queryParameters['content'],
          ),
        ),
      ),
      GoRoute(
        path: RouteNames.myWorldStudio,
        pageBuilder: (context, state) =>
            _fadePage(state: state, child: const MyWorldStudioScreen()),
      ),
      GoRoute(
        path: RouteNames.waxSealWorkshop,
        pageBuilder: (context, state) =>
            _fadePage(state: state, child: const WaxSealCarverScreen()),
      ),
      // Full-screen Writing & Reading routes (OUTSIDE ShellRoute so no main
      // global bottom dock ever stacks underneath the editor's 5-tool bar).
      GoRoute(
        path: RouteNames.diaryNew,
        pageBuilder: (context, state) {
          final dateParam = state.uri.queryParameters['date'];
          final extra = state.extra is VoiceEntryExtra
              ? state.extra as VoiceEntryExtra
              : null;
          final catParam = state.uri.queryParameters['category'];
          final moodParam = state.uri.queryParameters['mood'];
          final categoryId = AppUuid.isValid(catParam) ? catParam : extra?.categoryId;
          final moodId = AppUuid.isValid(moodParam) ? moodParam : extra?.moodId;
          final categoryHint = !AppUuid.isValid(catParam) ? (catParam ?? extra?.categoryNameHint) : extra?.categoryNameHint;
          final moodHint = !AppUuid.isValid(moodParam) ? (moodParam ?? extra?.moodNameHint) : extra?.moodNameHint;

          return _fadePage(
            state: state,
            child: _ThemedNewEntryHost(
              initialDate:
                  dateParam != null ? DateIso.parse(dateParam) : null,
              initialCategoryId: categoryId,
              initialCategoryNameHint: categoryHint,
              initialMoodId: moodId,
              initialMoodNameHint: moodHint,
              initialTitle: extra?.title ?? state.uri.queryParameters['title'],
              initialContent: extra?.content ?? state.uri.queryParameters['content'],
              initialAudioPath: extra?.audioPath,
            ),
          );
        },
      ),
      GoRoute(
        path: RouteNames.diaryEntry,
        pageBuilder: (context, state) => _fadePage(
          state: state,
          child: _ThemedEntryDetailHost(
            entryId: state.pathParameters['id']!,
            focusMediaId: state.uri.queryParameters['focusMedia'],
            editMode: state.uri.queryParameters['mode'] == 'edit',
          ),
        ),
      ),
      GoRoute(
        path: RouteNames.guidedTemplate,
        pageBuilder: (context, state) {
          final extra = state.extra is WritingTemplate
              ? state.extra as WritingTemplate
              : null;
          final id = state.uri.queryParameters['id'];
          final resolved = extra ??
              (id != null ? WritingTemplate.byId(id) : null) ??
              WritingTemplate.defaults.first;
          return _fadePage(
            state: state,
            child: GuidedTemplateScreen(template: resolved),
          );
        },
      ),
      // ── Main app shell ───────────────────────────────────────
      ShellRoute(
        builder: (context, state, child) => HomeShell(child: child),
        routes: [
          for (final item in allNavItems)
            GoRoute(
              path: item.route,
              pageBuilder: (context, state) => _fadePage(
                state: state,
                child: _screenFor(item.route, item.label, state: state),
              ),
            ),
          GoRoute(
            path: RouteNames.categories,
            pageBuilder: (context, state) => _fadePage(
              state: state,
              child: const CategoryManagerScreen(),
            ),
          ),
          GoRoute(
            path: RouteNames.search,
            pageBuilder: (context, state) => _fadePage(
              state: state,
              child: const SearchScreen(),
            ),
          ),
          GoRoute(
            path: RouteNames.reflectionHistory,
            pageBuilder: (context, state) => _fadePage(
              state: state,
              child: const ReflectionHistoryScreen(),
            ),
          ),
          GoRoute(
            path: RouteNames.letterEditor,
            pageBuilder: (context, state) => _fadePage(
              state: state,
              child: LetterEditorScreen(
                letterId: state.uri.queryParameters['id'],
              ),
            ),
          ),
          GoRoute(
            path: RouteNames.aiSettings,
            pageBuilder: (context, state) => _fadePage(
              state: state,
              child: const AISettingsScreen(),
            ),
          ),
          GoRoute(
            path: RouteNames.analysis,
            pageBuilder: (context, state) => _fadePage(
              state: state,
              child: const AnalysisScreen(),
            ),
          ),
          GoRoute(
            path: RouteNames.moodIntelligence,
            pageBuilder: (context, state) => _fadePage(
              state: state,
              child: const MoodIntelligenceScreen(),
            ),
          ),
          GoRoute(
            path: RouteNames.trash,
            pageBuilder: (context, state) => _fadePage(
              state: state,
              child: const TrashScreen(),
            ),
          ),
          GoRoute(
            path: RouteNames.export,
            pageBuilder: (context, state) => _fadePage(
              state: state,
              child: const ExportScreen(),
            ),
          ),
          GoRoute(
            path: RouteNames.gratitude,
            pageBuilder: (context, state) => _fadePage(
              state: state,
              child: const GratitudeJarScreen(),
            ),
          ),
          GoRoute(
            path: RouteNames.dreams,
            pageBuilder: (context, state) => _fadePage(
              state: state,
              child: const DreamJournalScreen(),
            ),
          ),
          GoRoute(
            path: RouteNames.voiceJournal,
            pageBuilder: (context, state) => _fadePage(
              state: state,
              child: const VoiceJournalScreen(),
            ),
          ),
          GoRoute(
            path: RouteNames.conflicts,
            pageBuilder: (context, state) => _fadePage(
              state: state,
              child: const ConflictResolutionScreen(),
            ),
          ),
          GoRoute(
            path: RouteNames.securitySettings,
            pageBuilder: (context, state) => _fadePage(
              state: state,
              child: const SecuritySettingsScreen(),
            ),
          ),
          GoRoute(
            path: RouteNames.profile,
            pageBuilder: (context, state) => _fadePage(
              state: state,
              child: const ProfileScreen(),
            ),
          ),
          GoRoute(
            path: RouteNames.featuresGuide,
            pageBuilder: (context, state) => _fadePage(
              state: state,
              child: const FeaturesGuideScreen(),
            ),
          ),
          GoRoute(
            path: RouteNames.relationships,
            pageBuilder: (context, state) => _fadePage(
              state: state,
              child: const RelationshipDirectoryScreen(),
            ),
          ),
          GoRoute(
            path: RouteNames.sundaySummary,
            pageBuilder: (context, state) => _fadePage(
              state: state,
              child: const SundaySummaryScreen(),
            ),
          ),
          GoRoute(
            path: RouteNames.e2eeBackup,
            pageBuilder: (context, state) => _fadePage(
              state: state,
              child: const E2EEBackupScreen(),
            ),
          ),
          GoRoute(
            path: RouteNames.timeCapsules,
            pageBuilder: (context, state) => _fadePage(
              state: state,
              child: const TimeCapsuleListScreen(),
            ),
          ),
          GoRoute(
            path: RouteNames.timeCapsuleWrite,
            pageBuilder: (context, state) => _fadePage(
              state: state,
              child: const TimeCapsuleEditorScreen(),
            ),
          ),
          GoRoute(
            path: RouteNames.footsteps,
            pageBuilder: (context, state) => _fadePage(
              state: state,
              child: const FootstepsMapScreen(),
            ),
          ),
          GoRoute(
            path: RouteNames.locationPicker,
            pageBuilder: (context, state) => _fadePage(
              state: state,
              child: const FootstepsMapScreen(isPicker: true),
            ),
          ),
          // Removed legacy insight routes — safely redirect to InsightsHub while
          // preserving all shared diary data and deep links.
          GoRoute(
            path: RouteNames.wrapped,
            redirect: (_, __) => RouteNames.insightsHub,
          ),
          GoRoute(
            path: RouteNames.lifeCorrelator,
            redirect: (_, __) => RouteNames.insightsHub,
          ),
          GoRoute(
            path: RouteNames.emotionArc,
            redirect: (_, __) => RouteNames.insightsHub,
          ),
          GoRoute(
            path: RouteNames.timeMirror,
            redirect: (_, __) => RouteNames.insightsHub,
          ),
          GoRoute(
            path: RouteNames.archivalTimeline,
            pageBuilder: (context, state) => _fadePage(
              state: state,
              child: const ArchivalTimelineScreen(),
            ),
          ),
          GoRoute(
            path: RouteNames.worldMap,
            pageBuilder: (context, state) => _fadePage(
              state: state,
              child: const WorldMapScreen(),
            ),
          ),
          GoRoute(
            path: RouteNames.customizations,
            pageBuilder: (context, state) => _fadePage(
              state: state,
              child: const CustomizationsScreen(),
            ),
          ),
          GoRoute(
            path: RouteNames.dataBackup,
            pageBuilder: (context, state) => _fadePage(
              state: state,
              child: const DataBackupScreen(),
            ),
          ),
          GoRoute(
            path: RouteNames.storageManagement,
            pageBuilder: (context, state) => _fadePage(
              state: state,
              child: const StorageManagementScreen(),
            ),
          ),
          GoRoute(
            path: RouteNames.languagePicker,
            pageBuilder: (context, state) => _fadePage(
              state: state,
              child: const LanguagePickerScreen(),
            ),
          ),
          GoRoute(
            path: RouteNames.more,
            pageBuilder: (context, state) => _fadePage(
              state: state,
              child: const MoreScreen(),
            ),
          ),
          GoRoute(
            path: RouteNames.community,
            pageBuilder: (context, state) => _fadePage(
              state: state,
              child: const CommunityScreen(),
            ),
          ),
          GoRoute(
            path: RouteNames.templates,
            pageBuilder: (context, state) => _fadePage(
              state: state,
              child: const TemplatesScreen(),
            ),
          ),
          // Google routes hidden from UI (kept for future use)
          // GoRoute(
          //   path: RouteNames.googleCalendarSync,
          //   pageBuilder: (context, state) => _fadePage(
          //     state: state,
          //     child: const GoogleCalendarSyncScreen(),
          //   ),
          // ),
          // GoRoute(
          //   path: RouteNames.gmailDigest,
          //   pageBuilder: (context, state) => _fadePage(
          //     state: state,
          //     child: const GmailDigestScreen(),
          //   ),
          // ),
        ],
      ),
    ],
  );
});

Widget _screenFor(String route, String fallbackLabel, {GoRouterState? state}) {
  return switch (route) {
    RouteNames.today => const TodayScreen(),
    RouteNames.calendar => const CalendarScreen(),
    RouteNames.diary => const DiaryListScreen(),
    RouteNames.templates => const TemplatesScreen(),
    RouteNames.categories => const CategoryManagerScreen(),
    RouteNames.photos => const PhotoAlbumScreen(),
    RouteNames.audio => const AudioLibraryScreen(),
    RouteNames.videos => const VideoLibraryScreen(),
    RouteNames.statistics => const StatisticsScreen(),
    RouteNames.routine => const RoutineScreen(),
    RouteNames.reflection => const ReflectionScreen(),
    RouteNames.letters => const LetterListScreen(),
    RouteNames.ai => const ChatScreen(),
    RouteNames.contacts => const ContactsScreen(),
    RouteNames.reminders => RemindersScreen(
        initialShowStudyBuddy: state?.uri.queryParameters['tab'] == 'study',
      ),
    RouteNames.studyBuddy => const RemindersScreen(initialShowStudyBuddy: true),
    RouteNames.bankVault => const BankVaultScreen(),
    RouteNames.featuresGuide => const FeaturesGuideScreen(),
    RouteNames.settings => const SettingsScreen(),
    RouteNames.moodIntelligence => const MoodIntelligenceScreen(),
    RouteNames.gratitude => const GratitudeJarScreen(),
    RouteNames.dreams => const DreamJournalScreen(),
    RouteNames.voiceJournal => const VoiceJournalScreen(),
    RouteNames.relationships => const RelationshipDirectoryScreen(),
    RouteNames.sundaySummary => const SundaySummaryScreen(),
    RouteNames.insightsHub => const InsightsHubScreen(),
    RouteNames.dailyRituals => const DailyRitualsScreen(),
    RouteNames.e2eeBackup => const E2EEBackupScreen(),
    RouteNames.timeCapsules => const TimeCapsuleListScreen(),
    RouteNames.footsteps => const WorldMapScreen(),
    RouteNames.locationPicker => const FootstepsMapScreen(isPicker: true),
    RouteNames.worldMap => const WorldMapScreen(),
    // RouteNames.googleCalendarSync => const GoogleCalendarSyncScreen(),
    // RouteNames.gmailDigest => const GmailDigestScreen(),
    RouteNames.wrapped => const InsightsHubScreen(),
    RouteNames.lifeCorrelator => const InsightsHubScreen(),
    RouteNames.waxSealWorkshop => const WaxSealCarverScreen(),
    RouteNames.emotionArc => const InsightsHubScreen(),
    RouteNames.timeMirror => const InsightsHubScreen(),
    RouteNames.archivalTimeline => const ArchivalTimelineScreen(),
    _ => PlaceholderScreen(title: fallbackLabel),
  };
}

class _ThemedNewEntryHost extends ConsumerWidget {
  const _ThemedNewEntryHost({
    this.initialDate,
    this.initialCategoryId,
    this.initialCategoryNameHint,
    this.initialMoodId,
    this.initialMoodNameHint,
    this.initialTitle,
    this.initialContent,
    this.initialAudioPath,
  });

  final DateTime? initialDate;
  final String? initialCategoryId;
  final String? initialCategoryNameHint;
  final String? initialMoodId;
  final String? initialMoodNameHint;
  final String? initialTitle;
  final String? initialContent;
  final String? initialAudioPath;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(activeSanctuaryIdProvider);
    if (active == SanctuaryThemeId.classic) {
      return EntryEditorScreen(
        initialDate: initialDate,
        initialCategoryId: initialCategoryId,
        initialCategoryNameHint: initialCategoryNameHint,
        initialMoodId: initialMoodId,
        initialMoodNameHint: initialMoodNameHint,
        initialTitle: initialTitle,
        initialContent: initialContent,
        initialAudioPath: initialAudioPath,
      );
    }
    return SanctuaryEntryEditorScreen(
      initialDate: initialDate,
      initialCategoryId: initialCategoryId,
      initialCategoryNameHint: initialCategoryNameHint,
      initialMoodId: initialMoodId,
      initialMoodNameHint: initialMoodNameHint,
      initialTitle: initialTitle,
      initialContent: initialContent,
      initialAudioPath: initialAudioPath,
    );
  }
}

class _ThemedEntryDetailHost extends ConsumerWidget {
  const _ThemedEntryDetailHost({
    required this.entryId,
    this.focusMediaId,
    this.editMode = false,
  });

  final String entryId;
  final String? focusMediaId;
  final bool editMode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(activeSanctuaryIdProvider);
    if (active == SanctuaryThemeId.classic) {
      return EntryEditorScreen(
        entryId: entryId,
        focusMediaId: focusMediaId,
      );
    }
    if (editMode) {
      return SanctuaryEntryEditorScreen(entryId: entryId);
    }
    return SanctuaryEntryReaderScreen(entryId: entryId);
  }
}

/// Pure function — testable in isolation.
String? evaluateRedirect(String location, {required bool isLocked}) {
  if (location == RouteNames.splash) return null;
  if (isLocked && location != RouteNames.lock) return RouteNames.lock;
  if (!isLocked && location == RouteNames.lock) return RouteNames.today;
  return null;
}

CustomTransitionPage<void> _fadePage({
  required GoRouterState state,
  required Widget child,
}) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: const Duration(milliseconds: 200),
    reverseTransitionDuration: const Duration(milliseconds: 160),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curvedAnimation = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: curvedAnimation,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0.015, 0),
            end: Offset.zero,
          ).animate(curvedAnimation),
          child: child,
        ),
      );
    },
  );
}
