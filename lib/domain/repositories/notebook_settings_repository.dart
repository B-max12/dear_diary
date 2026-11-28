import '../entities/notebook_settings.dart';

/// Contract for loading/saving per-device notebook appearance settings.
abstract interface class NotebookSettingsRepository {
  Future<NotebookSettings> load();

  Future<void> save(NotebookSettings settings);
}
