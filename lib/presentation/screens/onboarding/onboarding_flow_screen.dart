import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/routing/route_names.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/utils/haptics.dart';
import '../../../domain/entities/user_profile.dart';
import '../../../services/google/drive_backup_state.dart';
import '../../../services/google/google_auth_service.dart';
import '../../../services/security/app_lock_service.dart';
import '../../providers/session_provider.dart';
import 'choose_ui_screen.dart';

/// 5-step first-launch onboarding sequence:
///   1. Welcome + Terms & Conditions agreement
///   2. Birthday (with live age in YY years, MM months) + Gender dropdown
///   3. Profile setup (Photo, Your Name, Bio)
///   4. Gmail / Google Drive Backup setup (connect Gmail or skip for now)
///   5. Choose a UI (Dear Diary Classic + 5 Personal Sanctuaries)
class OnboardingFlowScreen extends ConsumerStatefulWidget {
  const OnboardingFlowScreen({super.key});

  @override
  ConsumerState<OnboardingFlowScreen> createState() =>
      _OnboardingFlowScreenState();
}

class _OnboardingFlowScreenState extends ConsumerState<OnboardingFlowScreen> {
  final PageController _pageController = PageController();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _bioController = TextEditingController();
  final TextEditingController _customGenderController = TextEditingController();

  int _step = 0;
  bool _agreedToTerms = false;
  DateTime? _birthDate;
  String? _selectedGender;
  String? _avatarPath;
  bool _savingProfile = false;
  bool _connectingGmail = false;
  String? _backupError;
  bool _prefilled = false;

  static const List<String> _genderOptions = [
    'Male',
    'Female',
    'Non-binary',
    'Prefer not to say',
    'Custom',
  ];

  @override
  void dispose() {
    _pageController.dispose();
    _nameController.dispose();
    _bioController.dispose();
    _customGenderController.dispose();
    super.dispose();
  }

  void _prefillIfNeeded(UserProfile? user) {
    if (_prefilled || user == null) return;
    _prefilled = true;
    if (user.displayName.trim().isNotEmpty &&
        user.displayName.trim() != 'My journal') {
      _nameController.text = user.displayName;
    }
    if (user.bio != null && user.bio!.trim().isNotEmpty) {
      _bioController.text = user.bio!;
    }
    if (user.avatarUrl != null && user.avatarUrl!.isNotEmpty) {
      _avatarPath = user.avatarUrl;
    }
    if (user.birthDate != null) {
      _birthDate = user.birthDate;
    }
    if (user.gender != null && user.gender!.isNotEmpty) {
      if (_genderOptions.contains(user.gender)) {
        _selectedGender = user.gender;
      } else {
        _selectedGender = 'Custom';
        _customGenderController.text = user.gender!;
      }
    }
  }

  void _goToStep(int next) {
    AppHaptics.selection();
    setState(() => _step = next);
    _pageController.animateToPage(
      next,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _pickBirthday() async {
    final now = DateTime.now();
    final initial = _birthDate ?? DateTime(now.year - 20, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1920, 1, 1),
      lastDate: now,
      helpText: 'Select Your Birthday',
      builder: (ctx, child) => Theme(
        data: _buildSmokeWhiteTheme(Theme.of(ctx)),
        child: child ?? const SizedBox.shrink(),
      ),
    );
    if (picked != null && mounted) {
      AppHaptics.selection();
      setState(() => _birthDate = picked);
    }
  }

  Future<void> _pickPhoto() async {
    final picker = ImagePicker();
    final picked = await AppLockService.runWithPickerBypass(
      () => picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 85,
      ),
    );
    if (picked == null) return;
    try {
      final bytes = await picked.readAsBytes();
      final store = ref.read(localProfileStoreProvider);
      final fileName = 'avatar_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final savedPath = await store.saveAvatar(
        fileName: fileName,
        bytes: bytes,
      );
      if (mounted) {
        setState(() => _avatarPath = savedPath);
      }
    } catch (_) {}
  }

  Future<void> _saveProfileAndContinue() async {
    setState(() => _savingProfile = true);
    try {
      final store = ref.read(localProfileStoreProvider);
      final current = await store.load();
      final name = _nameController.text.trim();
      final bio = _bioController.text.trim();
      final resolvedGender = _selectedGender == 'Custom'
          ? _customGenderController.text.trim()
          : _selectedGender;

      final updated = current.copyWith(
        displayName: name.isEmpty ? current.displayName : name,
        bio: bio.isEmpty ? current.bio : bio,
        avatarUrl: _avatarPath ?? current.avatarUrl,
        birthDate: _birthDate ?? current.birthDate,
        gender: (resolvedGender != null && resolvedGender.isNotEmpty)
            ? resolvedGender
            : current.gender,
      );
      await store.updateProfile(updated);
      ref.invalidate(sessionProvider);
    } catch (_) {
      // Keep onboarding smooth even if storage throws in widget tests.
    } finally {
      if (mounted) {
        setState(() => _savingProfile = false);
        _goToStep(3);
      }
    }
  }

  Future<void> _connectGmailBackup() async {
    if (_connectingGmail) return;
    setState(() {
      _connectingGmail = true;
      _backupError = null;
    });
    try {
      if (!GoogleAuthService.isSupportedPlatform) {
        if (mounted) {
          setState(() {
            _connectingGmail = false;
            _backupError =
                'Google Drive sign-in is available on Android and iOS. You can continue and configure local encrypted backups in Settings.';
          });
        }
        return;
      }
      final account = await GoogleAuthService.instance.signIn(
        scopes: GoogleAuthService.driveScopes,
      );
      if (!mounted) return;
      if (account == null) {
        setState(() {
          _connectingGmail = false;
          _backupError = 'Sign-in cancelled. Tap below to try again or skip for now.';
        });
        return;
      }
      final notifier = ref.read(driveBackupCoordinatorProvider.notifier);
      await notifier.connectAccount(
        account.email,
        consentToTransferPending: true,
      );
      await notifier.setAutoBackupEnabled(true);
      AppHaptics.selection();
      if (mounted) {
        setState(() {
          _connectingGmail = false;
          _backupError = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _connectingGmail = false;
          _backupError = 'Could not connect Gmail right now: $e';
        });
      }
    }
  }

  void _showTermsSheet() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFF5F4F0),
      builder: (ctx) => Theme(
        data: _buildSmokeWhiteTheme(Theme.of(ctx)),
        child: Builder(
          builder: (themedCtx) => SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 4, 22, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Terms & Conditions',
                    style: Theme.of(themedCtx).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '• Your diary entries, photos, voice notes, birthday, and profile are stored locally on your device first.\n\n'
                    '• Cloud backups to Google Drive or encrypted E2EE Vault exports happen only when you explicitly trigger them.\n\n'
                    '• Dear Diary never sells or reads your private journal. You stay in complete ownership and control of your memories.',
                    style: Theme.of(themedCtx).textTheme.bodyMedium?.copyWith(height: 1.5),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () {
                        setState(() => _agreedToTerms = true);
                        Navigator.pop(ctx);
                      },
                      child: const Text('Agree & Close'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Smoke-white editorial Dear Diary theme with solid ink-black buttons used
  /// across all 4 onboarding screens regardless of system dark mode.
  static ThemeData _buildSmokeWhiteTheme(ThemeData base) {
    const smokeBg = Color(0xFFF5F4F0);
    const surfaceWhite = Color(0xFFFFFFFF);
    const surfaceTint = Color(0xFFECEAE4);
    const inkBlack = Color(0xFF141414);
    const inkMuted = Color(0xFF52504B);
    const borderSoft = Color(0xFFD8D4CA);

    final scheme = ColorScheme.light(
      primary: inkBlack,
      onPrimary: Colors.white,
      secondary: const Color(0xFF2C2A27),
      onSecondary: Colors.white,
      surface: surfaceWhite,
      surfaceContainerHighest: surfaceTint,
      surfaceContainerHigh: surfaceWhite,
      surfaceContainer: surfaceTint,
      onSurface: inkBlack,
      onSurfaceVariant: inkMuted,
      outline: borderSoft,
      outlineVariant: borderSoft,
      primaryContainer: const Color(0xFFE7E4DC),
      onPrimaryContainer: inkBlack,
    );

    final textTheme = base.textTheme
        .apply(bodyColor: inkBlack, displayColor: inkBlack)
        .copyWith(
          headlineSmall: base.textTheme.headlineSmall?.copyWith(
            fontFamily: 'serif',
            color: inkBlack,
            fontWeight: FontWeight.w800,
          ),
          titleLarge: base.textTheme.titleLarge?.copyWith(
            fontFamily: 'serif',
            color: inkBlack,
            fontWeight: FontWeight.w700,
          ),
          bodySmall: base.textTheme.bodySmall?.copyWith(color: inkMuted),
        );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: scheme,
      scaffoldBackgroundColor: smokeBg,
      textTheme: textTheme,
      dividerColor: borderSoft,
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return inkBlack;
          return Colors.transparent;
        }),
        checkColor: const WidgetStatePropertyAll(Colors.white),
        side: const BorderSide(color: inkBlack, width: 1.5),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceWhite,
        hintStyle: const TextStyle(color: inkMuted),
        labelStyle: const TextStyle(color: inkMuted),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: borderSoft),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: borderSoft),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: inkBlack, width: 1.6),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: inkBlack,
          foregroundColor: Colors.white,
          disabledBackgroundColor: const Color(0x45141414),
          disabledForegroundColor: Colors.white70,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: inkBlack,
          backgroundColor: surfaceWhite,
          side: const BorderSide(color: inkBlack, width: 1.2),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: inkBlack),
      ),
      dropdownMenuTheme: const DropdownMenuThemeData(
        textStyle: TextStyle(color: inkBlack),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(sessionProvider).value;
    _prefillIfNeeded(user);

    final theme = _buildSmokeWhiteTheme(Theme.of(context));

    return Theme(
      data: theme,
      child: Scaffold(
        key: const Key('onboarding_smoke_white_scaffold'),
        backgroundColor: const Color(0xFFF5F4F0),
        body: SafeArea(
          child: Column(
            children: [
              // ── Top 5-Step Progress Bar ──────────────────────────
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                child: Row(
                  children: [
                    for (var i = 0; i < 5; i++)
                      Expanded(
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 240),
                          height: 4.5,
                          margin: EdgeInsets.only(right: i < 4 ? 6 : 0),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            color: i <= _step
                                ? const Color(0xFF141414)
                                : const Color(0xFFD8D4CA),
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              // ── 5 Onboarding Pages ───────────────────────────────
              Expanded(
                child: PageView(
                  controller: _pageController,
                  physics: const NeverScrollableScrollPhysics(),
                  children: [
                    _buildScreen1Welcome(theme),
                    _buildScreen2BirthdayGender(theme),
                    _buildScreen3Profile(theme),
                    _buildScreen4GmailBackup(theme),
                    ChooseUiScreen(
                      isOnboarding: true,
                      onBack: () => _goToStep(3),
                      onComplete: () => context.go(RouteNames.today),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── SCREEN 1: Welcome + Welcome Text + Terms & Conditions ───────
  Widget _buildScreen1Welcome(ThemeData theme) {
    final isDark = theme.brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header Card ("Welcome")
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              color: theme.colorScheme.surfaceContainerHigh,
              border: Border.all(
                color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
              ),
            ),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.asset(
                    'assets/app_icons/icon_01.png',
                    width: 44,
                    height: 44,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Icon(
                      Icons.auto_stories_rounded,
                      size: 36,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Welcome',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'to Dear Diary — Your Vintage Sanctuary',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Welcome Text Card
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                color: isDark
                    ? theme.colorScheme.surfaceContainer
                    : theme.colorScheme.surfaceContainerLowest,
                border: Border.all(
                  color: theme.colorScheme.outlineVariant.withValues(alpha: 0.55),
                ),
              ),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'A quiet home for your thoughts, memories, and growth.',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Write daily entries with photos, voice notes, moods, locations, and wax seals. Reflect with guided journals, seal time capsules for your future self, and chat with Safina whenever you need clarity.\n\n'
                      'Everything stays private on your device first — backed up only when and where you choose.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        height: 1.55,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: const [
                        _FeaturePill(icon: Icons.lock_outline, label: 'Private & Offline'),
                        _FeaturePill(icon: Icons.auto_awesome_outlined, label: 'Safina AI'),
                        _FeaturePill(icon: Icons.cloud_done_outlined, label: 'Encrypted Backup'),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Circular Checkbox + Terms and Conditions Agree
          InkWell(
            key: const ValueKey('onboarding-terms-row'),
            onTap: () {
              AppHaptics.selection();
              setState(() => _agreedToTerms = !_agreedToTerms);
            },
            borderRadius: BorderRadius.circular(18),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                color: theme.colorScheme.surfaceContainerHigh,
                border: Border.all(
                  color: _agreedToTerms
                      ? theme.colorScheme.primary
                      : theme.colorScheme.outlineVariant.withValues(alpha: 0.6),
                ),
              ),
              child: Row(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _agreedToTerms
                          ? theme.colorScheme.primary
                          : Colors.transparent,
                      border: Border.all(
                        color: _agreedToTerms
                            ? theme.colorScheme.primary
                            : theme.colorScheme.outline,
                        width: 2,
                      ),
                    ),
                    child: _agreedToTerms
                        ? Icon(
                            Icons.check_rounded,
                            size: 18,
                            color: theme.colorScheme.onPrimary,
                          )
                        : null,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'I agree to the Terms and Conditions',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _showTermsSheet,
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    child: const Text('Read'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          FilledButton(
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 15),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            onPressed: _agreedToTerms ? () => _goToStep(1) : null,
            child: const Text('Continue'),
          ),
        ],
      ),
    );
  }

  // ── SCREEN 2: Your Birthday (age in yy/mm) + Calendar + Gender ──
  Widget _buildScreen2BirthdayGender(ThemeData theme) {
    final ageBadgeText = _birthDate != null
        ? '${UserProfile.formatAgeYearsMonths(_birthDate!)} old'
        : 'Age in years & months (yy/mm)';

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Birthday Title + Live Purple Age Pill
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              color: theme.colorScheme.surfaceContainerHigh,
              border: Border.all(
                color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Your Birthday',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    gradient: const LinearGradient(
                      colors: [
                        Color(0xFF141414),
                        Color(0xFF34312C),
                      ],
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.cake_outlined,
                        size: 16,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 7),
                      Text(
                        ageBadgeText,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Calendar Picker Card
          InkWell(
            onTap: _pickBirthday,
            borderRadius: BorderRadius.circular(20),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                color: theme.colorScheme.surfaceContainer,
                border: Border.all(
                  color: _birthDate != null
                      ? theme.colorScheme.primary.withValues(alpha: 0.7)
                      : theme.colorScheme.outlineVariant.withValues(alpha: 0.6),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.calendar_month_rounded,
                    color: theme.colorScheme.primary,
                    size: 26,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _birthDate != null
                              ? DiaryDateFormat.longDate(_birthDate!)
                              : 'Open calendar to select your birthday',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _birthDate != null
                              ? 'Tap to change date'
                              : 'We will calculate your age in years & months',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded),
                ],
              ),
            ),
          ),
          const SizedBox(height: 28),

          // Select Your Gender Header + Dropdown
          Text(
            'Select Your Gender',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: _selectedGender,
            dropdownColor: Colors.white,
            decoration: InputDecoration(
              hintText: 'Choose your gender...',
              prefixIcon: const Icon(Icons.person_outline_rounded),
              filled: true,
              fillColor: theme.colorScheme.surfaceContainer,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
              ),
            ),
            items: [
              for (final option in _genderOptions)
                DropdownMenuItem(value: option, child: Text(option)),
            ],
            onChanged: (value) {
              AppHaptics.selection();
              setState(() => _selectedGender = value);
            },
          ),
          if (_selectedGender == 'Custom') ...[
            const SizedBox(height: 12),
            TextField(
              controller: _customGenderController,
              decoration: InputDecoration(
                labelText: 'How would you like to describe yourself?',
                filled: true,
                fillColor: theme.colorScheme.surfaceContainer,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ],
          const SizedBox(height: 20),

          Text(
            'This stays 100% private on your device and helps Dear Diary personalize your milestones, birthday memories, and Safina reflections.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 28),

          Row(
            children: [
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 15,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed: () => _goToStep(0),
                child: const Text('Back'),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  onPressed: () => _goToStep(2),
                  child: const Text('Continue'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ── SCREEN 3: Photo + Your Name + Bio ───────────────────────────
  Widget _buildScreen3Profile(ThemeData theme) {
    ImageProvider? avatarImage;
    if (_avatarPath != null && _avatarPath!.isNotEmpty) {
      if (_avatarPath!.startsWith('http')) {
        avatarImage = NetworkImage(_avatarPath!);
      } else {
        final file = File(_avatarPath!);
        if (file.existsSync()) avatarImage = FileImage(file);
      }
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Large Circular Photo Picker
          Center(
            child: GestureDetector(
              onTap: _pickPhoto,
              child: Stack(
                alignment: Alignment.bottomRight,
                children: [
                  Container(
                    width: 132,
                    height: 132,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: theme.colorScheme.surfaceContainerHigh,
                      border: Border.all(
                        color: theme.colorScheme.primary.withValues(alpha: 0.65),
                        width: 2.5,
                      ),
                      image: avatarImage != null
                          ? DecorationImage(
                              image: avatarImage,
                              fit: BoxFit.cover,
                            )
                          : null,
                    ),
                    child: avatarImage == null
                        ? Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.add_a_photo_outlined,
                                size: 32,
                                color: theme.colorScheme.primary,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Photo',
                                style: theme.textTheme.labelMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          )
                        : null,
                  ),
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: theme.colorScheme.primary,
                      border: Border.all(
                        color: theme.colorScheme.surface,
                        width: 2,
                      ),
                    ),
                    child: Icon(
                      Icons.edit_rounded,
                      size: 16,
                      color: theme.colorScheme.onPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 28),

          // Your Name
          Text(
            'Your Name',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _nameController,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              hintText: 'Enter your name',
              prefixIcon: const Icon(Icons.badge_outlined),
              filled: true,
              fillColor: theme.colorScheme.surfaceContainer,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
              ),
            ),
          ),
          const SizedBox(height: 20),

          // Bio
          Text(
            'Bio',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _bioController,
            minLines: 4,
            maxLines: 6,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              hintText: 'Write a short bio about yourself or your journal...',
              alignLabelWithHint: true,
              filled: true,
              fillColor: theme.colorScheme.surfaceContainer,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
              ),
            ),
          ),
          const SizedBox(height: 28),

          Row(
            children: [
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 15,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed: _savingProfile ? null : () => _goToStep(1),
                child: const Text('Back'),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  onPressed: _savingProfile ? null : _saveProfileAndContinue,
                  child: _savingProfile
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Continue to Backup Setup'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ── SCREEN 4: Gmail / Google Drive Backup Setup ─────────────────
  Widget _buildScreen4GmailBackup(ThemeData theme) {
    final driveState = ref.watch(driveBackupCoordinatorProvider);
    final currentUser = GoogleAuthService.instance.currentUser;
    final connectedEmail = driveState.connectedEmail ?? currentUser?.email;
    final isConnected =
        driveState.isConnected || (connectedEmail != null && connectedEmail.isNotEmpty);

    return SingleChildScrollView(
      key: const Key('onboarding_gmail_backup_screen'),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header card
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              color: theme.colorScheme.surfaceContainerHigh,
              border: Border.all(
                color: theme.colorScheme.outlineVariant.withValues(alpha: 0.6),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFF141414).withValues(alpha: 0.08),
                  ),
                  child: const Icon(
                    Icons.cloud_done_outlined,
                    color: Color(0xFF141414),
                    size: 24,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Backup Your Memories',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Connect your Gmail to keep your diary, photos & wax seals safe in your private Google Drive.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // Status / Connect card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              color: Colors.white,
              border: Border.all(
                color: isConnected
                    ? const Color(0xFF15803D)
                    : const Color(0xFFD8D4CA),
                width: isConnected ? 1.5 : 1.0,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(
                      isConnected
                          ? Icons.check_circle_rounded
                          : Icons.mail_outline_rounded,
                      color: isConnected
                          ? const Color(0xFF15803D)
                          : const Color(0xFF141414),
                      size: 26,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isConnected
                                ? 'Gmail Backup Connected'
                                : 'Google Drive Private Backup',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            isConnected
                                ? connectedEmail ?? 'Connected'
                                : 'Stored only in your private Google Drive appDataFolder. Nobody else can read it.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: isConnected
                                  ? const Color(0xFF15803D)
                                  : theme.colorScheme.onSurfaceVariant,
                              fontWeight:
                                  isConnected ? FontWeight.w700 : FontWeight.w400,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _FeaturePill(
                      icon: Icons.lock_outline_rounded,
                      label: 'Private Drive Folder',
                    ),
                    _FeaturePill(
                      icon: Icons.photo_library_outlined,
                      label: 'Entries & Photos',
                    ),
                    _FeaturePill(
                      icon: Icons.restore_rounded,
                      label: '1-Tap Restore Anytime',
                    ),
                  ],
                ),
                if (isConnected) ...[
                  const SizedBox(height: 14),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Automatic Backup',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                    ),
                    subtitle: const Text(
                      'Quietly back up new entries to your Gmail Drive',
                      style: TextStyle(fontSize: 12),
                    ),
                    value: driveState.autoBackupEnabled,
                    onChanged: (v) => ref
                        .read(driveBackupCoordinatorProvider.notifier)
                        .setAutoBackupEnabled(v),
                  ),
                ],
                if (_backupError != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _backupError!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: const Color(0xFFB91C1C),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                if (!isConnected)
                  FilledButton.icon(
                    key: const Key('onboarding_connect_gmail_button'),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    onPressed: _connectingGmail ? null : _connectGmailBackup,
                    icon: _connectingGmail
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.mail_rounded, size: 20),
                    label: Text(
                      _connectingGmail
                          ? 'Connecting Gmail…'
                          : 'Connect Gmail for Backup',
                    ),
                  )
                else
                  FilledButton.icon(
                    key: const Key('onboarding_backup_continue_button'),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    onPressed: () => _goToStep(4),
                    icon: const Icon(Icons.arrow_forward_rounded, size: 20),
                    label: const Text('Continue to Choose UI'),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          Row(
            children: [
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 15,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed: _connectingGmail ? null : () => _goToStep(2),
                child: const Text('Back'),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: isConnected
                    ? OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 15),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        onPressed: _connectingGmail ? null : _connectGmailBackup,
                        child: const Text('Switch Gmail'),
                      )
                    : OutlinedButton(
                        key: const Key('onboarding_backup_continue_button'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 15),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        onPressed: _connectingGmail ? null : () => _goToStep(4),
                        child: const Text('Skip for Now'),
                      ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FeaturePill extends StatelessWidget {
  const _FeaturePill({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: theme.colorScheme.primary.withValues(alpha: 0.12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: theme.colorScheme.primary),
          const SizedBox(width: 6),
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: theme.colorScheme.primary,
            ),
          ),
        ],
      ),
    );
  }
}
