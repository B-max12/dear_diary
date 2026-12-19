import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:dear_diary/core/theme_engine/sanctuary_theme_id.dart';
import 'package:dear_diary/core/theme_engine/sanctuary_theme_provider.dart';
import 'package:dear_diary/domain/entities/companion_profile.dart';
import 'package:dear_diary/domain/entities/diary_entry_patch.dart';
import 'package:dear_diary/domain/entities/writing_template.dart';
import 'package:dear_diary/presentation/providers/calendar_providers.dart';
import 'package:dear_diary/presentation/providers/chat_providers.dart';
import 'package:dear_diary/presentation/providers/customization_providers.dart';
import 'package:dear_diary/presentation/providers/diary_providers.dart';
import 'package:dear_diary/presentation/providers/media_providers.dart';
import 'package:dear_diary/presentation/screens/calendar/calendar_screen.dart';
import 'package:dear_diary/presentation/screens/community/community_screen.dart';
import 'package:dear_diary/services/ai/chat/chatbot_service.dart';
import 'package:dear_diary/services/google/drive_backup_state.dart';
import 'package:dear_diary/services/google/google_drive_backup_service.dart';

import 'helpers/app_overrides.dart';

/// Section 11 End-to-End Integration Test:
/// "Create a November 8 guided entry offline with a photo. Edit mid-sentence,
/// switch themes and save. Verify Timeline, Calendar and authorized Safina open
/// the same ID. Check Share contains only public text. Reconnect to Wi-Fi, edit
/// during backup, then restore the latest text and photo exactly once on a
/// clean test installation."
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Section 11 — Full November 8 Offline-to-Backup-to-Clean-Restore E2E (Data, Safina, Mid-Upload Edit, Clean Install)', () async {
    SharedPreferences.setMockInitialValues({});

    final sourceO = AppTestOverrides();
    final cleanO = AppTestOverrides();
    final sourceDocs = await Directory.systemTemp.createTemp('nov8_e2e_src_');
    final cleanDocs = await Directory.systemTemp.createTemp('nov8_e2e_clean_');
    addTearDown(() async {
      await sourceO.dispose();
      await cleanO.dispose();
      if (await sourceDocs.exists()) await sourceDocs.delete(recursive: true);
      if (await cleanDocs.exists()) await cleanDocs.delete(recursive: true);
    });

    final container = ProviderContainer(overrides: sourceO.overrides);
    addTearDown(container.dispose);

    final sourceDiaryRepo = container.read(diaryRepositoryProvider);
    final sourceMediaRepo = container.read(mediaRepositoryProvider);

    // 1. Create a November 8 guided entry OFFLINE with a valid synthetic photo
    final nov8 = DateTime(2026, 11, 8, 9, 30);
    final template = WritingTemplate.byId('daily_check_in')!.localizedFor('en');
    final prompts = template.promptSections;
    final initialBody = WritingTemplate.compileAnsweredSections([
      (
        prompt: prompts[0],
        answer: 'Hello man. How are you? I am working on a book.',
      ),
      (
        prompt: prompts[1],
        answer: 'آج آٹھ نومبر کو سکون محسوس ہوا۔',
      ),
    ]);

    final created = await sourceDiaryRepo.create(
      entryDate: nov8,
      title: 'November 8 Guided Reflection',
      content: initialBody,
      categoryId: 'cat_personal',
    );

    // Create a genuine 16×16 PNG photo offline and persist via MediaRepository
    final syntheticImg = img.Image(width: 16, height: 16);
    img.fill(syntheticImg, color: img.ColorRgb8(120, 170, 210));
    final pngBytes = Uint8List.fromList(img.encodePng(syntheticImg));

    final savedMedia = await sourceMediaRepo.createPhoto(
      entryId: created.id,
      originalBytes: pngBytes,
      caption: 'Nov 8 sunset',
    );
    expect(savedMedia.entryId, created.id);
    final mediaFilesOnSource = await sourceMediaRepo.getByEntry(created.id);
    expect(mediaFilesOnSource.length, 1);

    // 2. Edit mid-sentence ("working" -> "writing"), switch across ALL 5 themes, and save
    final editedBody = initialBody.replaceFirst('working', 'writing');
    expect(editedBody, contains('I am writing on a book.'));
    expect(editedBody, contains('آج آٹھ نومبر کو سکون محسوس ہوا۔'));

    final customNotifier = container.read(appCustomizationsProvider.notifier);
    for (final themeId in const [
      SanctuaryThemeId.storybook,
      SanctuaryThemeId.typewriter,
      SanctuaryThemeId.etherealGlass,
      SanctuaryThemeId.jadeSerenity,
      SanctuaryThemeId.myWorld,
    ]) {
      customNotifier.setUiStyle(themeId.uiStyle);
      expect(container.read(activeSanctuaryIdProvider), themeId);
    }

    final savedMidEdit = await sourceDiaryRepo.update(
      created.id,
      DiaryEntryPatch(content: FieldPatch.set(editedBody)),
    );
    expect(savedMidEdit.id, created.id);

    // 3. Verify Timeline, Calendar date query, and authorized Safina ALL resolve
    //    the EXACT SAME entry ID!
    final timelineEntries = await sourceDiaryRepo.getAll();
    expect(timelineEntries.length, 1);
    expect(timelineEntries.first.id, created.id);

    final calEntries =
        await sourceDiaryRepo.watchByDate(DateTime(2026, 11, 8)).first;
    expect(calEntries.length, 1);
    expect(calEntries.first.id, created.id);

    await const CompanionProfile(
      memoryMode: SafinaMemoryMode.selectedDiaries,
      allowedCategoryIds: ['cat_personal'],
    ).saveToPrefs();

    final chatbot = await container.read(chatbotServiceProvider.future);
    final convId = await chatbot.createConversation(title: 'E2E Nov 8');
    for (final query in const [
      'میں نے آٹھ نومبر کو کیا لکھا تھا؟',
      'Maine 8 November ko kya likha tha?',
      'What did I write on November 8?',
    ]) {
      final reply = await chatbot.sendMessage(
        conversationId: convId,
        userMessage: query,
        mode: ChatMode.diarySearch,
      );
      expect(reply.entryRefs.map((r) => r.entryId), contains(created.id));
    }

    // Unauthorized Memory Mode (Off) blocks access completely!
    await const CompanionProfile(
      memoryMode: SafinaMemoryMode.off,
    ).saveToPrefs();
    final blockedReply = await chatbot.sendMessage(
      conversationId: convId,
      userMessage: 'What did I write on November 8?',
      mode: ChatMode.diarySearch,
    );
    expect(blockedReply.entryRefs, isEmpty);

    // 4. Verify Share Dear Diary contains ONLY public text (zero private data!)
    for (final lang in const ['en', 'ur']) {
      final msg = CommunityDestinations.buildPublicShareMessage(lang);
      expect(msg, contains('https://aurlabs.online/dear-diary'));
      expect(msg, isNot(contains('November 8')));
      expect(msg, isNot(contains('writing on a book')));
      expect(msg, isNot(contains('سکون محسوس')));
    }

    // 5. Reconnect to Wi-Fi, start Drive backup, edit DURING backup, then run final backup
    final driveNotifier =
        container.read(driveBackupCoordinatorProvider.notifier);
    await driveNotifier.connectAccount('e2e.tester@example.com');
    driveNotifier.recordLocalChange();

    final firstUploadCompleter = Completer<DateTime>();
    final firstBackupFuture =
        driveNotifier.runBackup(() => firstUploadCompleter.future);

    // Mid-upload edit!
    final latestText = '$editedBody\nUpdated mid-upload before final sync.';
    await sourceDiaryRepo.update(
      created.id,
      DiaryEntryPatch(content: FieldPatch.set(latestText)),
    );
    driveNotifier.recordLocalChange();

    firstUploadCompleter.complete(DateTime.utc(2026, 11, 8, 12, 0));
    await firstBackupFuture;
    expect(
      container.read(driveBackupCoordinatorProvider).hasPendingChanges,
      isTrue,
      reason: 'Mid-upload edit MUST remain pending after first backup finishes',
    );
    expect(container.read(driveBackupCoordinatorProvider).isUpToDate, isFalse);

    // Second backup captures latest text + photo snapshot
    late Map<String, dynamic> finalSnapshot;
    await driveNotifier.runBackup(() async {
      finalSnapshot = await GoogleDriveBackupService.buildSnapshot(
        sourceO.db,
        sourceDocs,
        'u-1',
      );
      return DateTime.utc(2026, 11, 8, 12, 2);
    });
    expect(container.read(driveBackupCoordinatorProvider).isUpToDate, isTrue);

    // Compress + decompress round trip simulating Drive wire payload
    final gzBytes =
        GoogleDriveBackupService.compressPayload(jsonEncode(finalSnapshot));
    final decodedSnapshot =
        jsonDecode(GoogleDriveBackupService.decompressPayload(gzBytes))
            as Map<String, dynamic>;

    // Copy photo binary into clean install media folder (simulating Drive attachment fetch)
    final srcMediaFile = sourceO.mediaDirectory
        .listSync()
        .whereType<File>()
        .firstWhere((f) => f.path.contains(savedMedia.id));
    final dstMediaFile =
        File('${cleanO.mediaDirectory.path}/${srcMediaFile.uri.pathSegments.last}');
    await srcMediaFile.copy(dstMediaFile.path);

    // 6. Restore onto a CLEAN test installation (fresh DB + fresh container)
    final cleanContainer = ProviderContainer(overrides: cleanO.overrides);
    addTearDown(cleanContainer.dispose);

    final restoredCount = await GoogleDriveBackupService.restoreRecords(
      cleanO.db,
      cleanDocs,
      'u-1',
      decodedSnapshot,
    );
    expect(restoredCount, greaterThanOrEqualTo(2)); // entry + media

    // Verify latest text & photo exist EXACTLY ONCE on clean test install!
    final cleanDiaryRepo = cleanContainer.read(diaryRepositoryProvider);
    final cleanMediaRepo = cleanContainer.read(mediaRepositoryProvider);

    final restoredEntries = await cleanDiaryRepo.getAll();
    expect(restoredEntries.length, 1);
    expect(restoredEntries.first.id, created.id);
    expect(restoredEntries.first.content, latestText);
    expect(restoredEntries.first.content, contains('writing on a book'));
    expect(restoredEntries.first.content, contains('Updated mid-upload'));

    final restoredMedia = await cleanMediaRepo.getByEntry(created.id);
    expect(restoredMedia.length, 1);
    expect(restoredMedia.first.id, savedMedia.id);
    expect(dstMediaFile.existsSync(), isTrue);
    expect(await dstMediaFile.length(), greaterThan(0));
  });

  testWidgets('Section 11 — Calendar UI renders the November 8 Guided Entry inline with exact ID', (tester) async {
    final o = AppTestOverrides();
    addTearDown(o.dispose);
    final container = ProviderContainer(overrides: o.overrides);
    addTearDown(container.dispose);

    final created = await container.read(diaryRepositoryProvider).create(
          entryDate: DateTime(2026, 11, 8, 9, 30),
          title: 'November 8 Guided Reflection',
          content: 'I am writing on a book.',
        );

    container.read(calendarMonthProvider.notifier).setMonth(DateTime(2026, 11));
    container
        .read(calendarSelectedDateProvider.notifier)
        .select(DateTime(2026, 11, 8));

    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: CalendarScreen()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byKey(ValueKey('calendar_story_${created.id}')), findsOneWidget);
    expect(find.text('November 8 Guided Reflection'), findsOneWidget);
  });
}
