import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/shared_prefs_notebook_settings_repository.dart';
import '../../domain/entities/notebook_settings.dart';
import '../../domain/repositories/notebook_settings_repository.dart';

final Provider<NotebookSettingsRepository>
    notebookSettingsRepositoryProvider = Provider<NotebookSettingsRepository>(
  (ref) => const SharedPreferencesNotebookSettingsRepository(),
);

/// Notebook appearance (paper / ink / size) with optimistic updates.
final AsyncNotifierProvider<NotebookSettingsController, NotebookSettings>
    notebookSettingsProvider =
    AsyncNotifierProvider<NotebookSettingsController, NotebookSettings>(
        NotebookSettingsController.new);

class NotebookSettingsController extends AsyncNotifier<NotebookSettings> {
  @override
  Future<NotebookSettings> build() {
    return ref.watch(notebookSettingsRepositoryProvider).load();
  }

  NotebookSettingsRepository get _repo =>
      ref.read(notebookSettingsRepositoryProvider);

  Future<void> _update(NotebookSettings Function(NotebookSettings) mutate) async {
    final current = state.value ?? const NotebookSettings();
    final next = mutate(current);
    if (next == current) return;

    state = AsyncValue.data(next); // instant visual feedback
    try {
      await _repo.save(next);
    } catch (e, st) {
      state = AsyncValue.error(e, st); // honest failure state
    }
  }

  Future<void> setPaper(PaperChoice choice) =>
      _update((s) => s.copyWith(paper: choice));

  Future<void> setCustomPaperHex(String hex) =>
      _update((s) => s.copyWith(paper: PaperChoice.custom, customPaperHex: hex));

  Future<void> setInk(InkChoice choice) =>
      _update((s) => s.copyWith(ink: choice));

  Future<void> setCustomInkHex(String hex) =>
      _update((s) => s.copyWith(ink: InkChoice.custom, customInkHex: hex));

  Future<void> setSize(NotebookFontSize size) =>
      _update((s) => s.copyWith(size: size));

  Future<void> setFontFamily(NotebookFontFamily fontFamily) =>
      _update((s) => s.copyWith(fontFamily: fontFamily));

  Future<void> setMarginStyle(VintageMarginStyle marginStyle) =>
      _update((s) => s.copyWith(marginStyle: marginStyle));

  Future<void> setPaperTemplate(VintagePaperTemplate paperTemplate) =>
      _update((s) => s.copyWith(paperTemplate: paperTemplate));
}
