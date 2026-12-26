/// Central route paths. Never hard-code route strings elsewhere.
abstract final class RouteNames {
  static const String splash = '/';
  static const String onboarding = '/onboarding';
  static const String chooseUi = '/choose-ui';
  static const String more = '/more';

  static const String today = '/today';
  static const String calendar = '/calendar';
  static const String diary = '/diary';
  static const String diaryNew = '/diary/new';
  static const String typewriterEntry = '/diary/typewriter';
  static const String calligraphyEntry = '/diary/calligraphy';
  static const String diaryEntry = '/diary/entry/:id';
  static const String categories = '/categories';
  static const String search = '/search';
  static const String photos = '/photos';
  static const String audio = '/audio';
  static const String videos = '/videos';
  static const String statistics = '/statistics';
  static const String routine = '/routine';
  static const String reflection = '/reflection';
  static const String ai = '/ai';
  static const String letters = '/letters';
  static const String profile = '/profile';
  static const String settings = '/settings';

  // Sub-routes & features (Tasks 16-26)
  static const String reflectionHistory = '/reflection/history';
  static const String letterEditor = '/letters/write';
  static const String aiSettings = '/settings/ai';
  static const String analysis = '/analysis';
  static const String trash = '/trash';
  static const String export = '/export';
  static const String conflicts = '/conflicts';
  static const String lock = '/lock';
  static const String securitySettings = '/settings/security';
  static const String contacts = '/contacts';
  static const String featuresGuide = '/guide';
  static const String bankVault = '/vault';
  static const String reminders = '/reminders';
  static const String studyBuddy = '/study-buddy';
  static const String moodIntelligence = '/analysis/mood-intelligence';
  static const String gratitude = '/gratitude';
  static const String dreams = '/dreams';
  static const String voiceJournal = '/voice-journal';
  static const String relationships = '/relationships';
  static const String sundaySummary = '/sunday-summary';
  static const String insightsHub = '/insights';
  static const String dailyRituals = '/rituals';
  static const String e2eeBackup = '/settings/security/e2ee';
  static const String timeCapsules = '/time-capsules';
  static const String timeCapsuleWrite = '/time-capsules/write';
  static const String footsteps = '/footsteps';
  static const String wrapped = '/wrapped';
  static const String lifeCorrelator = '/analysis/life-correlator';

  // Heritage & Creative Workshop Routes
  static const String waxSealWorkshop = '/workshop/wax-seal';
  static const String emotionArc = '/analysis/emotion-arc';
  static const String timeMirror = '/analysis/time-mirror';
  static const String archivalTimeline = '/search/timeline';

  // Google APIs & World Maps Routes
  static const String worldMap = '/world-map';
  static const String googleCalendarSync = '/google-calendar-sync';
  static const String gmailDigest = '/gmail-digest';
  static const String locationSearch = '/location-search';
  static const String navigation = '/navigation';
  static const String locationPicker = '/location-picker';

  // StoryPad-inspired Settings Sub-routes
  static const String customizations = '/settings/customizations';
  static const String myWorldStudio = '/settings/my-world';
  static const String dataBackup = '/settings/data-backup';
  static const String storageManagement = '/settings/storage';
  static const String languagePicker = '/settings/language';
  static const String templates = '/templates';
  static const String guidedTemplate = '/templates/guided';
  static const String community = '/community';


  /// Typed path builder for a single entry.
  static String diaryEntryPath(String id) => '/diary/entry/$id';

  /// Typed path builder for a private letter.
  static String letterEditorPath([String? id]) =>
      id == null ? '/letters/write' : '/letters/write?id=$id';
}
