import 'dart:ui';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/localization/app_localizations.dart';
import 'core/routing/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/theme_engine/sanctuary_theme_provider.dart';
import 'core/theme_engine/sanctuary_visual_scope.dart';
import 'domain/entities/app_customizations.dart';
import 'presentation/providers/customization_providers.dart';
import 'presentation/providers/security_providers.dart';
import 'presentation/widgets/lock_embed.dart';
import 'presentation/widgets/video_embed.dart';
import 'services/security/app_lock_service.dart';

import 'presentation/providers/theme_providers.dart';

/// Root widget of Dear Diary — with lifecycle observer that re-locks on resume (spec §71, Task 26).
class DearDiaryApp extends ConsumerStatefulWidget {
  const DearDiaryApp({super.key});

  @override
  ConsumerState<DearDiaryApp> createState() => _DearDiaryAppState();
}

class _DearDiaryAppState extends ConsumerState<DearDiaryApp>
    with WidgetsBindingObserver {
  int _consecutiveSlowFrames = 0;
  final DateTime _startedAt = DateTime.now();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addTimingsCallback(_onFrameTimings);
    _checkInitialLock();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeTimingsCallback(_onFrameTimings);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Automatically simplifies heavy blur and ambient glow during genuinely
  /// sustained frame drops in release builds (never tripping during debug JIT
  /// or initial cold startup, and never disabling hero animations).
  void _onFrameTimings(List<FrameTiming> timings) {
    if (!mounted || kDebugMode) return;
    if (DateTime.now().difference(_startedAt).inSeconds < 12) return;
    final custom = ref.read(appCustomizationsProvider);
    if (custom.liteMode != LiteModeSetting.auto || custom.autoLiteEngaged) {
      return;
    }
    for (final t in timings) {
      if (t.totalSpan.inMilliseconds > 50) {
        _consecutiveSlowFrames++;
        if (_consecutiveSlowFrames >= 24) {
          ref.read(appCustomizationsProvider.notifier).reportAutoLiteEngaged(true);
          return;
        }
      } else {
        _consecutiveSlowFrames = 0;
      }
    }
  }

  Future<void> _checkInitialLock() async {
    final enabled = await AppLockService.isEnabled();
    if (enabled && mounted) {
      ref.read(appLockStateProvider.notifier).state = true;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      if (AppLockService.cachedIsEnabled && !AppLockService.isBypassActive) {
        ref.read(appLockStateProvider.notifier).state = true;
      }
      InlineLockChip.clearSession();
      clearVideoSession();
    }

  }

  ThemeData _applyCustomizations(
    ThemeData base,
    Color? seedColor,
    String? fontFamily,
    Brightness brightness,
  ) {
    var themed = base;
    if (seedColor != null) {
      final seeded = ColorScheme.fromSeed(
        seedColor: seedColor,
        brightness: brightness,
      );
      themed = themed.copyWith(
        colorScheme: seeded,
        primaryColor: seeded.primary,
      );
    }
    if (fontFamily != null) {
      themed = themed.copyWith(
        textTheme: themed.textTheme.apply(fontFamily: fontFamily),
        primaryTextTheme: themed.primaryTextTheme.apply(fontFamily: fontFamily),
      );
    }
    return themed;
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);
    final themeMode = ref.watch(themeModeProvider);
    final vintageTheme = ref.watch(vintageThemeProvider);
    final custom = ref.watch(appCustomizationsProvider);
    final activeSanctuaryId = ref.watch(activeSanctuaryIdProvider);
    final activeSanctuaryDef = ref.watch(activeSanctuaryThemeProvider);

    final baseLight = activeSanctuaryId.usesSanctuaryChrome
        ? AppTheme.fromSanctuary(activeSanctuaryDef, brightness: Brightness.light)
        : AppTheme.light(vintageTheme);
    final baseDark = activeSanctuaryId.usesSanctuaryChrome
        ? AppTheme.fromSanctuary(activeSanctuaryDef, brightness: Brightness.dark)
        : AppTheme.dark(vintageTheme);

    // Only apply user's Classic colorSeed override on Classic UI (so Storybook,
    // Typewriter, Ethereal Glass, Jade Serenity & My World retain their exact
    // curated palettes everywhere across all screens).
    final effectiveSeed =
        activeSanctuaryId.usesSanctuaryChrome ? null : custom.colorSeed;

    final lightTheme = _applyCustomizations(
      baseLight,
      effectiveSeed,
      custom.fontFamily.fontFamily,
      Brightness.light,
    );
    final darkTheme = _applyCustomizations(
      baseDark,
      effectiveSeed,
      custom.fontFamily.fontFamily,
      Brightness.dark,
    );

    // Theme Mode (Light / Dark / System) applies exclusively to Classic UI.
    // The 5 illustrated Sanctuary UIs always render in their curated signature
    // look without dark/light mode switching.
    final effectiveThemeMode =
        activeSanctuaryId.usesSanctuaryChrome ? ThemeMode.light : themeMode;

    return MaterialApp.router(
      title: custom.effectiveAppName,
      debugShowCheckedModeBanner: false,
      theme: lightTheme,
      darkTheme: darkTheme,
      themeMode: effectiveThemeMode,
      routerConfig: router,
      scrollBehavior: const MaterialScrollBehavior().copyWith(
        scrollbars: true,
      ),
      builder: (context, child) {
        final media = MediaQuery.of(context);
        return SanctuaryVisualScope(
          themeId: activeSanctuaryId,
          child: Directionality(
            textDirection: AppLocalizations.directionFor(custom.localeCode),
            child: MediaQuery(
              data: media.copyWith(
                textScaler: TextScaler.linear(custom.fontScale.factor),
              ),
              child: child ?? const SizedBox.shrink(),
            ),
          ),
        );
      },
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        FlutterQuillLocalizations.delegate,
      ],
      locale: custom.localeCode == 'system'
          ? null
          : Locale(AppLocalizations.resolveEffectiveCode(custom.localeCode)),
      supportedLocales: AppLocalizations.supportedLanguages
          .where((l) => l.code != 'system')
          .map((l) => Locale(l.code)),
    );
  }
}
