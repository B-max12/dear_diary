import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:dear_diary/data/repositories/shared_prefs_notebook_settings_repository.dart';
import 'package:dear_diary/domain/entities/notebook_settings.dart';

void main() {
  test('loads defaults when nothing is stored', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    const repo = SharedPreferencesNotebookSettingsRepository();
    expect(await repo.load(), const NotebookSettings());
  });

  test('save then load round-trips', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    const repo = SharedPreferencesNotebookSettingsRepository();
    const settings = NotebookSettings(
      paper: PaperChoice.cream,
      ink: InkChoice.blue,
      size: NotebookFontSize.l,
      customPaperHex: '#EFEFEF',
      customInkHex: '#123456',
    );
    await repo.save(settings);
    expect(await repo.load(), settings);
  });

  test('corrupt stored payload degrades to defaults', () async {
    SharedPreferences.setMockInitialValues(
      <String, Object>{
        SharedPreferencesNotebookSettingsRepository.storageKey:
            '### not json ###',
      },
    );
    const repo = SharedPreferencesNotebookSettingsRepository();
    expect(await repo.load(), const NotebookSettings());
  });
}
