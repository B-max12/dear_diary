import 'package:dear_diary/domain/entities/app_customizations.dart';
import 'package:dear_diary/domain/entities/user_profile.dart';
import 'package:dear_diary/domain/entities/writing_template.dart';
import 'package:dear_diary/presentation/screens/home/more_screen.dart';
import 'package:dear_diary/presentation/screens/onboarding/choose_ui_screen.dart';
import 'package:dear_diary/presentation/screens/onboarding/onboarding_flow_screen.dart';
import 'package:dear_diary/presentation/screens/templates/guided_template_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('UserProfile.calculateAge computes exact years and months', () {
    final birth = DateTime(2002, 5, 15);
    final ref = DateTime(2026, 12, 18);
    final age = UserProfile.calculateAge(birth, ref);
    expect(age.years, 24);
    expect(age.months, 7);
    expect(UserProfile.formatAgeYearsMonths(birth, ref), '24 yrs, 7 mos');
  });

  test('AppUiStyle exposes all 6 live Personal Sanctuaries', () {
    expect(AppUiStyle.values.length, 6);
    expect(AppUiStyle.values.every((s) => s.isReady), isTrue);
    expect(
      AppUiStyle.values.map((s) => s.label).toList(),
      containsAll([
        'Dear Diary Classic',
        'Storybook',
        'The Typewriter',
        'Jade Serenity',
        'Ethereal Glass',
        'My World',
      ]),
    );
  });

  testWidgets('OnboardingFlowScreen renders Screen 1 -> Screen 2 -> Screen 3 -> Gmail Backup -> Choose UI', (
    tester,
  ) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: OnboardingFlowScreen()),
      ),
    );
    await tester.pumpAndSettle();

    // Screen 1: Welcome + Terms
    expect(find.text('Welcome'), findsOneWidget);
    final continueBtn1 = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(continueBtn1.onPressed, isNull);

    // Agree to Terms & Conditions
    await tester.tap(find.byKey(const ValueKey('onboarding-terms-row')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    // Screen 2: Your Birthday + Select Your Gender
    expect(find.text('Your Birthday'), findsOneWidget);
    expect(find.text('Select Your Gender'), findsOneWidget);

    await tester.ensureVisible(find.text('Continue'));
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    // Screen 3: Photo + Your Name + Bio
    expect(find.text('Photo'), findsOneWidget);
    expect(find.text('Your Name'), findsOneWidget);
    expect(find.text('Bio'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'Awab');
    await tester.ensureVisible(find.text('Continue to Backup Setup'));
    await tester.tap(find.text('Continue to Backup Setup'));
    await tester.pumpAndSettle();

    // Screen 4: Gmail / Google Drive Backup Setup (before Choose a UI)
    expect(find.byKey(const Key('onboarding_gmail_backup_screen')), findsOneWidget);
    expect(find.text('Backup Your Memories'), findsOneWidget);
    expect(find.byKey(const Key('onboarding_connect_gmail_button')), findsOneWidget);

    await tester.ensureVisible(
      find.byKey(const Key('onboarding_backup_continue_button')),
    );
    await tester.tap(
      find.byKey(const Key('onboarding_backup_continue_button')),
    );
    await tester.pumpAndSettle();

    // Screen 5: Choose a UI
    expect(find.text('Choose a UI'), findsOneWidget);
    expect(find.text('Dear Diary Classic'), findsOneWidget);
    expect(find.text('READY NOW'), findsWidgets);
  });

  testWidgets('ChooseUiScreen displays existing UI and placeholders', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: ChooseUiScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Choose a UI'), findsOneWidget);
    expect(find.text('Dear Diary Classic'), findsOneWidget);
  });

  testWidgets('MoreScreen shows all 5 stacked category cards and drills in', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: MoreScreen(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Journal & Memories'), findsOneWidget);
    expect(find.text('Insights & Rituals'), findsOneWidget);
    expect(find.text('Keepsakes'), findsOneWidget);
    expect(find.text('Tools & Privacy'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);

    // Drill into Journal & Memories
    await tester.tap(find.text('Journal & Memories'));
    await tester.pumpAndSettle();
    expect(find.text('Templates'), findsOneWidget);
  });

  testWidgets('GuidedTemplateScreen splits Daily Reflections and Reviews into prompt boxes', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(430, 932));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final fiveMin = WritingTemplate.byId('five_minute_journal')!;
    expect(fiveMin.promptSections.length, 5);

    final weekly = WritingTemplate.byId('weekly_review')!;
    expect(weekly.promptSections.length, 3);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: GuidedTemplateScreen(template: weekly),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Weekly Review'), findsWidgets);
    expect(find.text('What went well?'), findsOneWidget);
    expect(find.text("What didn't go as planned?"), findsOneWidget);
    expect(find.text('What will I focus on next week?'), findsOneWidget);
    expect(find.byType(TextField), findsNWidgets(3));
  });
}
