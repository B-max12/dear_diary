import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/utils/block_codec.dart';
import '../../core/utils/text_metrics.dart';
import '../../domain/entities/diary_entry.dart';
import '../../domain/entities/diary_entry_patch.dart';
import '../../domain/repositories/diary_repository.dart';
import '../../domain/repositories/entry_block_repository.dart';

/// Local autosave state shown in the editor app bar.
enum AutosaveState { idle, unsaved, saving, saved, error }

/// Controller for creating/editing ONE diary entry.
///
/// AUTOSAVE-SAFE ARCHITECTURE (Task 05): every change schedules a
/// debounced save (default 2s). A brand-new entry is created in the
/// local database on the FIRST save; afterwards the same id is updated.
///
/// Task 08 RICH EDITOR: the controller accepts Delta-JSON ops from the
/// rich editor, persists them as entry_blocks via [EntryBlockRepository],
/// and maintains a plain-text mirror on the diary entry (`content` field)
/// for search and word count (spec §58).
class EntryEditorController extends ChangeNotifier {
  EntryEditorController.newEntry({
    required DiaryRepository repository,
    EntryBlockRepository? blockRepository,
    EntryBlockRepository? blocks,
    required DateTime entryDate,
    String? categoryId,
    String? moodId,
    this.autosaveDelay = const Duration(seconds: 2),
    this.onEntrySaved,
  })  : assert(blockRepository != null || blocks != null),
        _repository = repository,
        _blockRepository = (blockRepository ?? blocks)!,
        _entryId = null,
        _entryDate = entryDate,
        _categoryId = categoryId,
        _moodId = moodId;

  EntryEditorController.existing({
    required DiaryRepository repository,
    EntryBlockRepository? blockRepository,
    EntryBlockRepository? blocks,
    required DiaryEntry entry,
    this.autosaveDelay = const Duration(seconds: 2),
    this.onEntrySaved,
  })  : assert(blockRepository != null || blocks != null),
        _repository = repository,
        _blockRepository = (blockRepository ?? blocks)!,
        _entryId = entry.id,
        _entryDate = entry.entryDate,
        _title = entry.title ?? '',
        _content = entry.content,
        _categoryId = entry.categoryId,
        _moodId = entry.moodId;

  final DiaryRepository _repository;
  final EntryBlockRepository _blockRepository;
  final Duration autosaveDelay;
  final void Function(String entryId, String content)? onEntrySaved;

  String? _entryId;
  DateTime _entryDate;
  String _title = '';
  String _content = '';
  String? _categoryId;
  String? _moodId;

  /// The raw Delta ops from the rich editor (null if not yet set).
  List<dynamic>? _deltaJson;

  /// Initial Delta ops loaded from blocks (for initializing the editor).
  List<dynamic>? _initialDeltaJson;

  bool _dirty = false;
  bool _saving = false;
  bool _disposed = false;
  DateTime? _lastSavedAt;
  Object? _lastError;
  Timer? _debounce;

  // ── State ─────────────────────────────────────────────────────

  String? get entryId => _entryId;
  bool get isNew => _entryId == null;
  DateTime get entryDate => _entryDate;
  String get title => _title;
  String get content => _content;
  String? get categoryId => _categoryId;
  String? get moodId => _moodId;
  bool get isDirty => _dirty;
  bool get isSaving => _saving;
  DateTime? get lastSavedAt => _lastSavedAt;
  int get wordCount => TextMetrics.countWords(_content);

  /// Delta ops for the rich editor.  Null until loaded/set.
  List<dynamic>? get deltaJson => _deltaJson;

  /// Initial Delta ops loaded from existing blocks (read once by the UI
  /// to initialize QuillController, then ignored).
  List<dynamic>? get initialDeltaJson => _initialDeltaJson;

  AutosaveState get autosaveState {
    if (_saving) return AutosaveState.saving;
    if (_lastError != null) return AutosaveState.error;
    if (_dirty) return AutosaveState.unsaved;
    if (_lastSavedAt != null) return AutosaveState.saved;
    return AutosaveState.idle;
  }

  // ── Mutators (each schedules an autosave) ─────────────────────

  void setTitle(String value) {
    _title = value;
    _changed();
  }

  /// Called by the plain-text fallback (TextField).  Prefer
  /// [setDeltaJson] from the rich editor.
  void setContent(String value) {
    _content = value;
    _changed();
  }

  /// Called by the rich editor whenever the document changes.
  void setDeltaJson(List<dynamic> ops) {
    _deltaJson = ops;
    // Maintain the plain-text mirror for search/word count.
    _content = BlockCodec.extractPlainText(ops);
    _changed();
  }

  /// Alias for [setDeltaJson].
  void setDocumentJson(List<dynamic> ops) => setDeltaJson(ops);

  /// Initializes the document from a pre-loaded Delta without triggering an autosave.
  void initializeDocument(List<dynamic> ops) {
    _initialDeltaJson = ops;
    _deltaJson = ops;
    _content = BlockCodec.extractPlainText(ops);
    notifyListeners();
  }

  void setCategoryId(String? value) {
    _categoryId = value;
    _changed();
  }

  void setMoodId(String? value) {
    _moodId = value;
    _changed();
  }

  void setEntryDate(DateTime value) {
    _entryDate = value;
    _changed();
  }

  /// Loads existing blocks for an entry and converts them to Delta ops.
  /// Called once after construction for existing entries.
  Future<void> loadBlocks() async {
    final id = _entryId;
    if (id == null) return;

    final blocks = await _blockRepository.getByEntryId(id);
    if (blocks.isEmpty) {
      // Legacy entry — no blocks yet. Create Delta from plain text.
      _initialDeltaJson = BlockCodec.plainTextToDeltaOps(_content);
    } else {
      _initialDeltaJson = BlockCodec.toDeltaOps(blocks);
    }
    _deltaJson = _initialDeltaJson;
    _notify();
  }

  void _changed() {
    _dirty = true;
    _lastError = null;
    _notify();
    _debounce?.cancel();
    _debounce = Timer(autosaveDelay, () => unawaited(saveNow()));
  }

  // ── Save ──────────────────────────────────────────────────────

  /// Saves immediately (also called by the debounce and on dispose).
  Future<void> saveNow() async {
    if (_saving) {
      _dirty = true; // remember to save again after the current pass
      return;
    }
    _debounce?.cancel();

    var guard = 0;
    while (guard++ < 10) {
      _saving = true;
      _dirty = false;
      _lastError = null;
      _notify();

      try {
        if (_entryId == null) {
          final created = await _repository.create(
            entryDate: _entryDate,
            title: _title,
            categoryId: _categoryId,
            moodId: _moodId,
            content: _content,
          );
          _entryId = created.id;
        } else {
          await _repository.update(
            _entryId!,
            DiaryEntryPatch(
              entryDate: FieldPatch.set(_entryDate),
              title: FieldPatch.set(_title),
              categoryId: FieldPatch.set(_categoryId),
              moodId: FieldPatch.set(_moodId),
              content: FieldPatch.set(_content),
            ),
          );
        }

        // Persist rich blocks if we have Delta data.
        if (_deltaJson != null && _entryId != null) {
          final blocks = BlockCodec.fromDeltaJson(
            entryId: _entryId!,
            userId: '', // userId is set by the block repo companion
            deltaOps: _deltaJson!,
          );
          await _blockRepository.replaceAll(_entryId!, blocks);
        }

        _lastSavedAt = DateTime.now();

        // Post-save hook (fire-and-forget — embedding generation, etc).
        if (_entryId != null) {
          onEntrySaved?.call(_entryId!, _content);
        }
      } catch (e) {
        _dirty = true;
        _lastError = e;
        break;
      }

      _saving = false;
      _notify();

      // Changes made WHILE we were saving → run another pass.
      if (!_dirty) break;
    }

    _saving = false;
    _notify();
  }

  // ── Delete ────────────────────────────────────────────────────

  /// Soft-deletes the entry (Trash/restore UI arrives later).
  Future<void> delete() async {
    final id = _entryId;
    if (id == null) return; // never persisted — nothing to delete
    await _blockRepository.deleteByEntryId(id);
    await _repository.delete(id);
    _dirty = false;
    _lastError = null;
    _notify();
  }

  // ── Lifecycle ─────────────────────────────────────────────────

  @override
  void dispose() {
    _disposed = true;
    _debounce?.cancel();
    if (_dirty) {
      // Flush unsaved changes — the local-first write completes even
      // though this controller is gone (spec §80 autosave behaviour).
      unawaited(saveNow());
    }
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }
}
