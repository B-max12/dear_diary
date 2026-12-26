import 'package:flutter/material.dart';

import '../theme_engine/sanctuary_theme_id.dart';
import '../theme_engine/sanctuary_visual_scope.dart';

/// Central registry for the animated GIF icons placed in `icons/` and their
/// theme-matched variants in `assets/themed_icons/{eg,js,mw,sb,tw}/`.
abstract final class AppGifIcons {
  // Navigation & Categories
  static const String journalMemories = 'icons/journal-memories.gif';
  static const String rituals = 'icons/Rituals.gif';
  static const String keepsakes = 'icons/keesakes.gif';
  static const String toolsPrivacy = 'icons/service-tools.gif';
  static const String more = 'icons/more.gif';

  // Core Screens
  static const String diary = 'icons/diary.gif';
  static const String bookOnHomeScreen = 'icons/book-on-home-screen.gif';
  static const String write = 'icons/write.gif';
  static const String calendar = 'icons/calendar.gif';
  static const String safina = 'icons/safina.gif';
  static const String aiInsight = 'icons/Ai-insight.gif';
  static const String search = 'icons/search.gif';
  static const String settings = 'icons/settings.gif';
  static const String categoriesMood = 'icons/categories-mood.gif';
  static const String picture = 'icons/picture.gif';
  static const String audio = 'icons/audio.gif';
  static const String video = 'icons/video.gif';
  static const String location = 'icons/location.gif';
  static const String archivalTimeline = 'icons/archival-timeline.gif';
  static const String memory = 'icons/memory.gif';
  static const String statistics = 'icons/statistics.gif';
  static const String analysisChart = 'icons/analysis-chart.gif';
  static const String timeMirror = 'icons/time-mirror.gif';
  static const String gratitudeJar = 'icons/Gratitude jar.gif';
  static const String dreamJournal = 'icons/dream-journal.gif';
  static const String timeCapsule = 'icons/time-capsule.gif';
  static const String letterToGod = 'icons/letter-to-god.gif';
  static const String waxSeal = 'icons/wax-seal.gif';
  static const String circleOfTrust = 'icons/circle-of-trust.gif';
  static const String contacts = 'icons/contacts.gif';
  static const String reminder = 'icons/reminder.gif';
  static const String bankVault = 'icons/bank-vault.gif';
  static const String e2eeVault = 'icons/zero-knowledge e2ee-vault.gif';
  static const String securityPrivacy = 'icons/security-privacy.gif';
  static const String recentlyDeleted = 'icons/recently-deleted.gif';
  static const String featureGuide = 'icons/feature-guide.gif';
  static const String aboutDeveloper = 'icons/about developer.gif';

  // Settings & Customizations
  static const String customizations = 'icons/customizations.gif';
  static const String dataBackup = 'icons/data & Backup.gif';
  static const String googleDrive = 'icons/Google drive.gif';
  static const String storageManagement = 'icons/storage-management.gif';
  static const String language = 'icons/language.gif';
  static const String importExports = 'icons/import-exports.gif';
  static const String lightMode = 'icons/light-mood.gif';
  static const String nightMode = 'icons/night-mode.gif';
  static const String colorSeed = 'icons/color-seed.gif';
  static const String appIcons = 'icons/apps-icons.gif';
  static const String appName = 'icons/app-name.gif';
  static const String fontSize = 'icons/font-size.gif';
  static const String fontFamily = 'icons/font-family.gif';
  static const String fontWeight = 'icons/font-weight.gif';
  static const String dayColors = 'icons/day-colors.gif';
  static const String listStyle = 'icons/list-style.gif';

  // Music & Relaxing Sounds
  static const String music = 'icons/music.gif';
  static const String musicBox = 'icons/music-box.gif';
  static const String musicNote = 'icons/music-note.gif';
  static const String bamboo = 'icons/bamboo.gif';
  static const String bubbles = 'icons/bubbles.gif';
  static const String campfire = 'icons/capm-fire.gif';
  static const String coffeeShop = 'icons/coffee-shop.gif';
  static const String cricket = 'icons/cricket.gif';
  static const String drop = 'icons/drop.gif';
  static const String electricGuitar = 'icons/electric-guitar.gif';
  static const String forestBirds = 'icons/forest-birds.gif';
  static const String frog = 'icons/frog.gif';
  static const String heartbeat = 'icons/heartbeat.gif';
  static const String heavyRain = 'icons/heavy-rain.gif';
  static const String lightRain = 'icons/light-rain.gif';
  static const String oceanWaves = 'icons/ocean waves.gif';
  static const String piano = 'icons/Piano.gif';
  static const String rainOnWindow = 'icons/rain on windo.gif';
  static const String river = 'icons/river.gif';
  static const String seagull = 'icons/seagull.gif';
  static const String sereneMoments = 'icons/serene-moments.gif';
  static const String singingBowl = 'icons/singing-bowl.gif';
  static const String thunder = 'icons/thunder.gif';
  static const String tickingClock = 'icons/ticking-clock.gif';
  static const String typing = 'icons/typing.gif';
  static const String windChime = 'icons/winde-chime.gif';

  /// Resolves a base `icons/<file>.gif` path to the active Sanctuary UI's
  /// matching color-graded icon directory, falling back to `icons/` on Classic.
  static String resolveForTheme(String assetPath, SanctuaryThemeId themeId) {
    if (themeId == SanctuaryThemeId.classic) return assetPath;
    if (!assetPath.startsWith('icons/')) return assetPath;
    final folder = switch (themeId) {
      SanctuaryThemeId.etherealGlass => 'assets/themed_icons/eg',
      SanctuaryThemeId.jadeSerenity => 'assets/themed_icons/js',
      SanctuaryThemeId.myWorld => 'assets/themed_icons/mw',
      SanctuaryThemeId.storybook => 'assets/themed_icons/sb',
      SanctuaryThemeId.typewriter => 'assets/themed_icons/tw',
      SanctuaryThemeId.classic => 'icons',
    };
    final filename = assetPath.substring('icons/'.length);
    return '$folder/$filename';
  }

  static String? forRoute(String route) => switch (route) {
        '/today' => diary,
        '/diary' => diary,
        '/diary/new' => write,
        '/templates' => bookOnHomeScreen,
        '/calendar' => calendar,
        '/categories' => categoriesMood,
        '/search' => search,
        '/photos' => picture,
        '/audio' => audio,
        '/voice-journal' => musicNote,
        '/videos' => video,
        '/footsteps' => location,
        '/world-map' => location,
        '/search/timeline' => archivalTimeline,
        '/wrapped' => memory,
        '/ai' => safina,
        '/settings/ai' => safina,
        '/analysis' => aiInsight,
        '/analysis/mood-intelligence' => analysisChart,
        '/analysis/life-correlator' => analysisChart,
        '/analysis/emotion-arc' => analysisChart,
        '/statistics' => statistics,
        '/sunday-summary' => memory,
        '/insights' => aiInsight,
        '/rituals' => rituals,
        '/routine' => rituals,
        '/reflection' => sereneMoments,
        '/analysis/time-mirror' => timeMirror,
        '/gratitude' => gratitudeJar,
        '/dreams' => dreamJournal,
        '/time-capsules' => timeCapsule,
        '/letters' => letterToGod,
        '/workshop/wax-seal' => waxSeal,
        '/relationships' => circleOfTrust,
        '/contacts' => contacts,
        '/reminders' => reminder,
        '/vault' => bankVault,
        '/settings/security/e2ee' => e2eeVault,
        '/settings/security' => securityPrivacy,
        '/trash' => recentlyDeleted,
        '/guide' => featureGuide,
        '/profile' => appName,
        '/settings' => settings,
        '/settings/customizations' => customizations,
        '/settings/data-backup' => dataBackup,
        '/settings/storage' => storageManagement,
        '/settings/language' => language,
        '/google-calendar-sync' => calendar,
        '/gmail-digest' => letterToGod,
        '/export' => importExports,
        _ => null,
      };
}

/// Renders an animated GIF icon from [AppGifIcons] on a uniform crisp white
/// badge (matching the GIF asset backgrounds) with graceful Material fallback.
class AnimatedGifIcon extends StatelessWidget {
  const AnimatedGifIcon(
    this.assetPath, {
    super.key,
    this.size = 24,
    this.fallbackIcon = Icons.auto_awesome_outlined,
    this.fallbackColor,
    this.circular = false,
    this.padding = 2.0,
    this.backgroundColor = Colors.white,
    this.themeId,
  });

  final String? assetPath;
  final double size;
  final IconData fallbackIcon;
  final Color? fallbackColor;
  final bool circular;
  final double padding;
  final Color backgroundColor;
  final SanctuaryThemeId? themeId;

  @override
  Widget build(BuildContext context) {
    final path = assetPath;
    if (path == null ||
        path.isEmpty ||
        MediaQuery.disableAnimationsOf(context) ||
        !TickerMode.valuesOf(context).enabled) {
      return Icon(fallbackIcon, size: size, color: fallbackColor);
    }

    final resolvedTheme =
        SanctuaryVisualScope.resolveThemeId(context, override: themeId);
    final themedPath = AppGifIcons.resolveForTheme(path, resolvedTheme);
    final hasThemedVariant = themedPath != path;

    final inner = Container(
      width: size,
      height: size,
      color: backgroundColor,
      padding: EdgeInsets.all(padding),
      child: Image.asset(
        themedPath,
        fit: BoxFit.contain,
        gaplessPlayback: true,
        errorBuilder: (_, __, ___) {
          if (hasThemedVariant) {
            return Image.asset(
              path,
              fit: BoxFit.contain,
              gaplessPlayback: true,
              errorBuilder: (_, __, ___) => Icon(
                fallbackIcon,
                size: size - padding * 2,
                color: fallbackColor,
              ),
            );
          }
          return Icon(
            fallbackIcon,
            size: size - padding * 2,
            color: fallbackColor,
          );
        },
      ),
    );

    if (circular) {
      return ClipOval(child: inner);
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.26),
      child: inner,
    );
  }
}
