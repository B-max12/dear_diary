import 'dart:async';
import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../../../core/routing/route_names.dart';
import '../../../core/utils/app_uuid.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/utils/document_codec.dart';
import '../../../core/utils/document_search.dart';
import '../../../domain/entities/category.dart';
import '../../../domain/entities/mood.dart';
import '../../../domain/entities/notebook_settings.dart';
import '../../../data/local/files/media_file_service.dart';
import '../../../data/sync/sync_engine.dart';
import '../../../services/security/app_lock_service.dart';
import '../../controllers/entry_editor_controller.dart';
import '../../controllers/voice_recorder_controller.dart';
import '../../providers/audio_providers.dart';
import '../../providers/diary_providers.dart';
import '../../providers/diary_screen_providers.dart';
import '../../providers/embedding_providers.dart';
import '../../providers/lookup_providers.dart';
import '../../providers/media_providers.dart';
import '../../providers/notebook_providers.dart';
import '../../providers/sync_providers.dart';
import '../../../services/location/footstep_service.dart';
import '../../../services/maps/google_maps_places_service.dart';
import '../map/footsteps_map_screen.dart';
import '../../../services/security/stamp_service.dart';
import '../../providers/map_providers.dart';
import 'package:geolocator/geolocator.dart';
import '../../widgets/ambient_sound_pill.dart';
import '../../widgets/app_loading.dart';
import '../../widgets/audio_embed.dart';
import '../../widgets/lock_embed.dart';
import '../../widgets/notebook_paper.dart';
import '../../widgets/notebook_settings_sheet.dart';
import '../../widgets/photo_embed.dart';
import '../../widgets/rich_editor_field.dart';
import '../../widgets/rich_text_toolbar.dart';
import '../../widgets/video_embed.dart';
import '../../widgets/document_embed.dart';
import '../../widgets/vintage_margin_border.dart';
import '../../widgets/voice_recorder_sheet.dart';
import '../../widgets/wax_seal_stamp_badge.dart';
import '../../widgets/storypad_emoji_icon.dart';
import '../../widgets/writing_templates_sheet.dart';
import '../../../domain/entities/writing_template.dart';
import '../../../core/utils/haptics.dart';

/// New-entry / edit-entry screen — vintage notebook page + rich editor.
///
/// New:  /diary/new            (optional ?date= & category= & mood=)
/// Edit: /diary/entry/`<id>`
class EntryEditorScreen extends ConsumerStatefulWidget {
  const EntryEditorScreen({
    super.key,
    this.entryId,
    this.initialDate,
    this.initialCategoryId,
    this.initialCategoryNameHint,
    this.initialMoodId,
    this.initialMoodNameHint,
    this.focusMediaId,
    this.initialTitle,
    this.initialContent,
    this.initialAudioPath,
  });

  final String? entryId;
  final DateTime? initialDate;
  final String? initialCategoryId;
  final String? initialCategoryNameHint;
  final String? initialMoodId;
  final String? initialMoodNameHint;

  /// When set (via ?focusMedia=), the editor scrolls to this photo's or
  /// voice note's embed after loading (heuristic — Task 10 assumption 5).
  final String? focusMediaId;
  final String? initialTitle;
  final String? initialContent;
  final String? initialAudioPath;

  @override
  ConsumerState<EntryEditorScreen> createState() => _EntryEditorScreenState();
}

class _EntryEditorScreenState extends ConsumerState<EntryEditorScreen> {
  EntryEditorController? _controller;
  QuillController? _quillController;
  final FocusNode _editorFocusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();
  String? _error;
  late final TextEditingController _titleTextController;
  bool _isHeaderCollapsed = false;
  TextDirection _writingDirection = TextDirection.ltr;
  bool _isStamped = false;
  bool _isStamping = false;
  StampData? _stampData;
  FootstepLocation? _pinnedLocation;

  @override
  void initState() {
    super.initState();
    InlineLockChip.clearSession();
    clearVideoSession();
    _titleTextController = TextEditingController(text: widget.initialTitle ?? '');
    if (widget.entryId != null) {
      _isHeaderCollapsed = true;
    }

    if (widget.entryId == null) {
      final validMoodId = AppUuid.isValid(widget.initialMoodId) ? widget.initialMoodId : null;
      final validCategoryId = AppUuid.isValid(widget.initialCategoryId) ? widget.initialCategoryId : null;

      _controller = EntryEditorController.newEntry(
        repository: ref.read(diaryRepositoryProvider),
        blockRepository: ref.read(entryBlockRepositoryProvider),
        entryDate: widget.initialDate ?? DateTime.now(),
        categoryId: validCategoryId,
        moodId: validMoodId,
        onEntrySaved: _onEntrySaved,
      );
      if (widget.initialTitle != null && widget.initialTitle!.isNotEmpty) {
        _controller?.setTitle(widget.initialTitle!);
      }
      _attachDocument(
        Document.fromJson(DocumentCodec.plainTextToDeltaJson(widget.initialContent ?? '')),
        placeCursorAtEnd: false,
      );
      if (widget.initialAudioPath != null && widget.initialAudioPath!.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _attachInitialAudio(widget.initialAudioPath!);
        });
      }

      final moodHint = widget.initialMoodNameHint ?? (!AppUuid.isValid(widget.initialMoodId) ? widget.initialMoodId : null);
      if (validMoodId == null && moodHint != null && moodHint.isNotEmpty) {
        _resolveMoodByName(moodHint);
      }
      final catHint = widget.initialCategoryNameHint ?? (!AppUuid.isValid(widget.initialCategoryId) ? widget.initialCategoryId : null);
      if (validCategoryId == null && catHint != null && catHint.isNotEmpty) {
        _resolveCategoryByName(catHint);
      }
    } else {
      _loadExisting();
    }
  }

  Future<void> _resolveMoodByName(String name) async {
    try {
      final moods = await ref.read(lookupRepositoryProvider).getMoods();
      if (!mounted) return;
      final matched = moods.where((m) => m.name.toLowerCase() == name.toLowerCase()).firstOrNull;
      if (matched != null) {
        _controller?.setMoodId(matched.id);
        setState(() {});
      }
    } catch (_) {}
  }

  Future<void> _resolveCategoryByName(String name) async {
    try {
      final categories = await ref.read(lookupRepositoryProvider).getCategories();
      if (!mounted) return;
      final matched = categories.where((c) => c.name.toLowerCase() == name.toLowerCase()).firstOrNull;
      if (matched != null) {
        _controller?.setCategoryId(matched.id);
        setState(() {});
      }
    } catch (_) {}
  }

  void _onEntrySaved(String entryId, String content) {
    final embeddingServiceAsync = ref.read(embeddingServiceProvider);
    final embeddingService = embeddingServiceAsync.value;
    if (embeddingService != null && embeddingService.isReady) {
      unawaited(embeddingService.updateEntryEmbeddings(
        entryId: entryId,
        content: content,
      ));
    }
  }

  Future<void> _loadExisting() async {
    try {
      final diaryRepo = ref.read(diaryRepositoryProvider);
      final blockRepo = ref.read(entryBlockRepositoryProvider);

      final entry = await diaryRepo.getById(widget.entryId!);
      if (!mounted) return;
      if (entry == null) {
        setState(() => _error = 'This entry no longer exists.');
        return;
      }

      final blocks = await blockRepo.getByEntry(entry.id);
      final rawDelta = blocks.isEmpty && entry.content.trim().isNotEmpty
          ? DocumentCodec.plainTextToDeltaJson(entry.content)
          : DocumentCodec.blocksToDelta([
              for (final block in blocks)
                EncodedBlock(
                  type: block.blockType,
                  content: block.content,
                  metadata: block.metadata,
                ),
            ]);
      // Older builds seeded the metadata date into the editable document.
      // Metadata belongs in the app bar, never in the diary body. Only remove
      // an exact leading duplicate, preserving every other user paragraph.
      final delta = DocumentCodec.removeLeadingMetadataDate(
        rawDelta,
        DiaryDateFormat.longDate(entry.entryDate),
      );

      final controller = EntryEditorController.existing(
        repository: diaryRepo,
        blockRepository: blockRepo,
        entry: entry,
        onEntrySaved: _onEntrySaved,
      );
      controller.initializeDocument(delta);
      _titleTextController.text = controller.title;

      _isStamped = await StampService.instance.isEntryStamped(entry.id);
      if (_isStamped) {
        _stampData = await StampService.instance.getEntryStamp(entry.id);
      }
      _pinnedLocation = await FootstepService.instance.getFootstepForEntry(entry.id);

      _attachDocument(Document.fromJson(delta), placeCursorAtEnd: true);
      setState(() => _controller = controller);

      if (widget.focusMediaId != null) {
        _scrollToFocusMedia();
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not open this entry.');
    }
  }

  void _attachDocument(Document document, {required bool placeCursorAtEnd}) {
    final quill = QuillController(
      document: document,
      selection: const TextSelection.collapsed(offset: 0),
      readOnly: _isStamped,
    );
    quill.addListener(_onDocumentChanged);
    _quillController = quill;
  }

  Future<void> _confirmStampEntry() async {
    final controller = _controller;
    if (controller == null || _isStamped || _isStamping) return;

    if (_quillController?.document.toPlainText().trim().isEmpty ?? true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cannot stamp an empty entry. Write your memories first!')),
      );
      return;
    }

    // Resolve active Wax Studio design ONCE before confirming & stamping.
    final activeDesign = await StampService.instance.resolveActiveDesign();
    if (!mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Seal & Stamp this Entry?'),
        content: const Text(
          'Once stamped with the wax seal, this entry will become permanently preserved and read-only for lifetime authenticity.\n\nYou will not be able to edit or delete its content afterwards.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton.icon(
            icon: const Icon(Icons.shield_rounded),
            label: const Text('Place Wax Seal & Lock'),
            onPressed: () => Navigator.pop(dialogContext, true),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    setState(() => _isStamping = true);
    try {
      await controller.saveNow();
      final id = controller.entryId;
      if (id == null) {
        throw StateError('Entry could not be saved before sealing.');
      }
      final savedStamp = await StampService.instance.stampEntry(
        id,
        design: activeDesign,
      );
      if (!mounted) return;
      _quillController?.readOnly = true;
      setState(() {
        _isStamped = true;
        _isStamping = false;
        _stampData = savedStamp;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Entry sealed and permanently preserved.')),
      );
    } catch (e) {
      if (mounted) {
        setState(() => _isStamping = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not seal entry: $e')),
        );
      }
    }
  }

  Future<void> _pinLocation() async {
    final controller = _controller;
    if (controller == null) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Acquiring precise GPS coordinates…'),
        duration: Duration(seconds: 2),
      ),
    );

    Position? pos;
    try {
      pos = await ref.read(userLocationProvider.future);
    } catch (_) {}

    if (pos == null) {
      try {
        final loc = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(accuracy: LocationAccuracy.medium),
        ).timeout(const Duration(seconds: 5));
        pos = loc;
      } catch (_) {}
    }

    if (!mounted) return;

    final titleController = TextEditingController(
      text: _pinnedLocation?.placeName ?? (_titleTextController.text.trim().isNotEmpty ? _titleTextController.text.trim() : 'Writing Spot'),
    );
    final latController = TextEditingController(
      text: pos != null ? pos.latitude.toStringAsFixed(5) : (_pinnedLocation?.latitude.toStringAsFixed(5) ?? '0.0'),
    );
    final lngController = TextEditingController(
      text: pos != null ? pos.longitude.toStringAsFixed(5) : (_pinnedLocation?.longitude.toStringAsFixed(5) ?? '0.0'),
    );

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.pin_drop_rounded, color: Color(0xFFD4AF37)),
            SizedBox(width: 8),
            Text('Pin Location to Footsteps'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Save this memory to the Footsteps World Map with live GPS coordinates.',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: titleController,
              decoration: const InputDecoration(
                labelText: 'Place / City Name',
                prefixIcon: Icon(Icons.place_outlined),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: latController,
                    decoration: const InputDecoration(
                      labelText: 'Latitude',
                      isDense: true,
                    ),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: lngController,
                    decoration: const InputDecoration(
                      labelText: 'Longitude',
                      isDense: true,
                    ),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Pin on Map'),
          ),
        ],
      ),
    );

    if (result == true && mounted) {
      await controller.saveNow();
      final id = controller.entryId;
      if (id != null) {
        final lat = double.tryParse(latController.text) ?? 0.0;
        final lng = double.tryParse(lngController.text) ?? 0.0;
        final footstep = FootstepLocation(
          entryId: id,
          placeName: titleController.text.trim().isEmpty ? 'Diary Location' : titleController.text.trim(),
          latitude: lat,
          longitude: lng,
          entryDate: controller.entryDate,
          entryTitle: controller.title.isEmpty ? 'Untitled Memory' : controller.title,
          snippet: controller.content.length > 100 ? '${controller.content.substring(0, 100)}…' : controller.content,
        );
        await FootstepService.instance.saveFootstep(footstep);
        setState(() => _pinnedLocation = footstep);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('📍 Location "${footstep.placeName}" pinned to Footsteps & World Map!'),
            ),
          );
        }
      }
    }
  }

  Future<void> _attachInitialAudio(String audioPath) async {
    final controller = _controller;
    final quill = _quillController;
    if (controller == null || quill == null) return;
    try {
      final file = File(audioPath);
      if (!await file.exists()) return;

      if (controller.isNew) {
        await controller.saveNow();
      }
      final entryId = controller.entryId;
      if (entryId == null) return;

      final extension = audioPath.split('.').last.toLowerCase();
      var durationSeconds = 0;
      try {
        final playback = ref.read(audioPlaybackServiceFactoryProvider)();
        final duration = await playback.load(audioPath).timeout(
          const Duration(seconds: 2),
          onTimeout: () => null,
        );
        await playback.dispose();
        if (duration != null && duration.inSeconds > 0) {
          durationSeconds = duration.inSeconds;
        }
      } catch (_) {}

      final media = await ref.read(mediaRepositoryProvider).createAudio(
            entryId: entryId,
            sourcePath: audioPath,
            durationSeconds: durationSeconds,
            fileExtension: extension,
            mimeType: _audioMimeType(extension),
          );

      int index = quill.document.length;
      quill.document.insert(index, DearAudioEmbed(media.id));
      quill.updateSelection(
        TextSelection.collapsed(offset: index + 1),
        ChangeSource.local,
      );
      await controller.saveNow();
      debugPrint('[EntryEditorScreen] Attached initial audio note: ${media.id}');
    } catch (e) {
      debugPrint('[EntryEditorScreen] Error attaching initial audio: $e');
    }
  }

  void _onDocumentChanged() {
    final controller = _controller;
    final quill = _quillController;
    if (controller == null || quill == null) return;
    controller.setDocumentJson(quill.document.toDelta().toJson());
  }

  // ── Photo attach (Task 10) ────────────────────────────────────

  Future<void> _pickAndInsertPhoto(ImageSource source) async {
    final controller = _controller;
    final quill = _quillController;
    if (controller == null || quill == null) return;

    void snack(String message) => ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));

    try {
      final picked = await AppLockService.runWithPickerBypass(
        () => ImagePicker().pickImage(
          source: source,
          maxWidth: 2000,
          imageQuality: 85,
        ),
      );
      if (picked == null) return; // user cancelled

      final bytes = await picked.readAsBytes();

      // A photo must link to an entry — create the entry first if this
      // is a brand-new one (local-first: works offline).
      if (controller.isNew) {
        await controller.saveNow();
      }
      final entryId = controller.entryId;
      if (entryId == null) {
        snack('Open your journal before attaching photos.');
        return;
      }

      final media = await ref.read(mediaRepositoryProvider).createPhoto(
            entryId: entryId,
            originalBytes: bytes,
          );

      // Insert the compact [📷 PHOTO] block at the cursor.
      int index = quill.selection.baseOffset;
      if (index < 0 || index > quill.document.length) {
        index = quill.document.length;
      }
      quill.document.insert(index, DearPhotoEmbed(media.id));
      quill.updateSelection(
        TextSelection.collapsed(offset: index + 1),
        ChangeSource.local,
      );
    } catch (_) {
      snack('Could not attach that photo.');
    }
  }

  // ── Voice note record (Task 11) ───────────────────────────────

  Future<void> _recordAndInsertAudio() async {
    final controller = _controller;
    final quill = _quillController;
    if (controller == null || quill == null) return;

    void snack(String message) => ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));

    final recorded = await showModalBottomSheet<RecordedVoiceNote>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const VoiceRecorderSheet(),
    );

    if (recorded == null) return;

    try {
      if (controller.isNew) {
        await controller.saveNow();
      }
      final entryId = controller.entryId;
      if (entryId == null) {
        snack('Open your journal before attaching audio.');
        return;
      }

      final media = await ref.read(mediaRepositoryProvider).createAudio(
            entryId: entryId,
            sourcePath: recorded.path,
            durationSeconds: recorded.durationSeconds,
          );

      // Insert the compact [🎙 VOICE NOTE] block at the cursor.
      int index = quill.selection.baseOffset;
      if (index < 0 || index > quill.document.length) {
        index = quill.document.length;
      }
      quill.document.insert(index, DearAudioEmbed(media.id));
      quill.updateSelection(
        TextSelection.collapsed(offset: index + 1),
        ChangeSource.local,
      );
    } catch (_) {
      snack('Could not save the voice note.');
    }
  }

  Future<void> _pickAndInsertAudio() async {
    final controller = _controller;
    final quill = _quillController;
    if (controller == null || quill == null) return;
    void snack(String message) => ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));

    const extensions = [
      'mp3', 'wav', 'm4a', 'aac', 'ogg', 'opus', 'flac', 'wma',
      'MP3', 'WAV', 'M4A', 'AAC', 'OGG', 'OPUS', 'FLAC', 'WMA',
    ];
    try {
      final picked = await AppLockService.runWithPickerBypass(
        () => FilePicker.pickFiles(
          type: FileType.custom,
          allowedExtensions: extensions,
        ),
      );
      if (picked.isEmpty) return;
      final platformFile = picked.single;
      var path = platformFile.path;

      // Handle cases where path is virtual or null (Android SAF) but bytes are readable
      if (path == null || path.isEmpty || !File(path).existsSync()) {
        try {
          final fileBytes = await platformFile.readAsBytes();
          if (fileBytes.isNotEmpty) {
            final tempDir = await getTemporaryDirectory();
            final safeName = platformFile.name.replaceAll(RegExp(r'[^\w\.-]'), '_');
            final tempFile = File('${tempDir.path}/upload_${DateTime.now().millisecondsSinceEpoch}_$safeName');
            await tempFile.writeAsBytes(fileBytes);
            path = tempFile.path;
          }
        } catch (_) {}
      }

      if (path == null || path.isEmpty || !File(path).existsSync()) {
        snack('The selected audio file is no longer available.');
        return;
      }

      const maxBytes = 100 * 1024 * 1024;
      final length = await File(path).length();
      if (length > maxBytes) {
        snack('Audio files must be 100 MB or smaller.');
        return;
      }

      final extension = path.split('.').last.toLowerCase();

      // Graceful duration probing (non-fatal if player probe fails or times out)
      var durationSeconds = 0;
      try {
        final playback = ref.read(audioPlaybackServiceFactoryProvider)();
        final duration = await playback.load(path).timeout(
          const Duration(seconds: 2),
          onTimeout: () => null,
        );
        await playback.dispose();
        if (duration != null && duration.inSeconds > 0) {
          durationSeconds = duration.inSeconds;
        }
      } catch (e) {
        debugPrint('Audio duration probe skipped: $e');
      }

      if (controller.isNew) {
        await controller.saveNow();
      }
      var entryId = controller.entryId;
      if (entryId == null) {
        await controller.saveNow();
        entryId = controller.entryId;
      }
      if (entryId == null) {
        snack('Save the entry first to attach audio.');
        return;
      }

      final media = await ref.read(mediaRepositoryProvider).createAudio(
            entryId: entryId,
            sourcePath: path,
            durationSeconds: durationSeconds,
            fileExtension: extension,
            mimeType: _audioMimeType(extension),
          );

      int index = quill.selection.baseOffset;
      if (index < 0 || index > quill.document.length) {
        index = quill.document.length;
      }
      quill.document.insert(index, DearAudioEmbed(media.id));
      quill.updateSelection(
        TextSelection.collapsed(offset: index + 1),
        ChangeSource.local,
      );
      await controller.saveNow();
      snack('Audio attached successfully.');
    } catch (e, st) {
      debugPrint('Could not import audio: $e\n$st');
      snack('Could not import that audio file.');
    }
  }

  String _audioMimeType(String extension) => switch (extension) {
        'mp3' => 'audio/mpeg',
        'wav' => 'audio/wav',
        'ogg' => 'audio/ogg',
        'aac' => 'audio/aac',
        'm4a' => 'audio/mp4',
        'opus' => 'audio/opus',
        'flac' => 'audio/flac',
        'wma' => 'audio/x-ms-wma',
        _ => 'audio/octet-stream',
      };

  // ── Video attach flow ──────────────────────────────────────

  Future<void> _pickAndInsertVideo() async {
    final controller = _controller;
    final quill = _quillController;
    if (controller == null || quill == null) return;

    void snack(String msg) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }

    try {
      final picker = ImagePicker();
      final picked = await AppLockService.runWithPickerBypass(
        () => picker.pickVideo(
          source: ImageSource.gallery,
          maxDuration: const Duration(minutes: 10),
        ),
      );

      String? path = picked?.path;
      if (path == null) {
        final files = await AppLockService.runWithPickerBypass(
          () => FilePicker.pickFiles(
            type: FileType.video,
          ),
        );
        if (files.isEmpty) return;
        path = files.first.path;
      }

      if (path == null || !File(path).existsSync()) {
        snack('Could not read the selected video file.');
        return;
      }

      const maxBytes = 250 * 1024 * 1024; // 250 MB max
      final fileLength = await File(path).length();
      if (fileLength > maxBytes) {
        snack('Video files must be 250 MB or smaller.');
        return;
      }

      final extension = path.split('.').last.toLowerCase();

      if (controller.isNew) {
        await controller.saveNow();
      }
      var entryId = controller.entryId;
      if (entryId == null) {
        await controller.saveNow();
        entryId = controller.entryId;
      }
      if (entryId == null) {
        snack('Save the entry first to attach video.');
        return;
      }

      final media = await ref.read(mediaRepositoryProvider).createVideo(
            entryId: entryId,
            sourcePath: path,
            fileExtension: extension,
            mimeType: 'video/$extension',
          );

      int index = quill.selection.baseOffset;
      if (index < 0 || index > quill.document.length) {
        index = quill.document.length;
      }
      quill.document.insert(index, DearVideoEmbed(media.id));
      quill.updateSelection(
        TextSelection.collapsed(offset: index + 1),
        ChangeSource.local,
      );
      await controller.saveNow();
      snack('Video attached successfully.');
    } catch (e, st) {
      debugPrint('Could not import video: $e\n$st');
      snack('Could not import that video file.');
    }
  }

  Future<void> _pickAndInsertDocument() async {
    final controller = _controller;
    final quill = _quillController;
    if (controller == null || quill == null) return;
    void snack(String message) => ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));

    try {
      final picked = await AppLockService.runWithPickerBypass(
        () => FilePicker.pickFiles(
          type: FileType.custom,
          allowedExtensions: [
            'pdf', 'PDF',
            'doc', 'DOC',
            'docx', 'DOCX',
            'xls', 'XLS',
            'xlsx', 'XLSX',
            'ppt', 'PPT',
            'pptx', 'PPTX',
            'txt', 'TXT',
            'csv', 'CSV',
            'json', 'JSON',
            'odt', 'ODT',
            'ods', 'ODS',
            'odp', 'ODP',
            'rtf', 'RTF',
            'xml', 'XML',
            'zip', 'ZIP',
            'epub', 'EPUB',
            'md', 'MD',
            'log', 'LOG',
          ],
        ),
      );

      if (picked.isEmpty) return;
      final file = picked.single;
      final path = file.path;
      if (path == null || path.isEmpty) return;

      final srcFile = File(path);
      if (!await srcFile.exists()) return;

      final ext = file.extension ?? path.split('.').last.toLowerCase();
      final size = await srcFile.length();
      final name = file.name.isNotEmpty ? file.name : path.split(Platform.pathSeparator).last;

      if (controller.isNew) {
        await controller.saveNow();
      }
      var entryId = controller.entryId;
      if (entryId == null) {
        await controller.saveNow();
        entryId = controller.entryId;
      }
      if (entryId == null) {
        snack('Save the entry first to attach documents.');
        return;
      }

      print('[EntryEditor] _pickAndInsertDocument: creating document record entryId=$entryId, name=$name, ext=$ext, size=$size');
      final media = await ref.read(mediaRepositoryProvider).createDocument(
            entryId: entryId,
            sourcePath: path,
            fileName: name,
            fileExtension: ext,
            mimeType: _docMimeType(ext),
            caption: name,
          );
      print('[EntryEditor] _pickAndInsertDocument: created document media id=${media.id}, storagePath=${media.storagePath}');

      final mediaDir = await ref.read(mediaDirectoryProvider.future);
      final destFile = MediaFileService.documentFileIn(mediaDir, media.id, extension: ext);
      final localPath = destFile.existsSync() ? destFile.path : path;

      int index = quill.selection.baseOffset;
      if (index < 0 || index > quill.document.length) {
        index = quill.document.length;
      }
      quill.document.insert(
        index,
        DearDocEmbed(
          filePath: media.storagePath,
          fileName: name,
          fileExtension: ext,
          fileSizeBytes: size,
          mediaId: media.id,
          storagePath: media.storagePath,
          localPath: localPath,
        ),
      );
      quill.updateSelection(
        TextSelection.collapsed(offset: index + 1),
        ChangeSource.local,
      );
      await controller.saveNow();

      print('[EntryEditor] _pickAndInsertDocument: entry saved. Triggering immediate cloud sync for document upload...');
      ref.read(syncEngineProvider).syncNow().catchError((err) {
        print('[EntryEditor] _pickAndInsertDocument: sync trigger error: $err');
      });

      snack('Document attached and backup initiated.');
    } catch (e, st) {
      debugPrint('Could not import document: $e\n$st');
      print('[EntryEditor] _pickAndInsertDocument: ERROR: $e\n$st');
      snack('Could not attach document.');
    }
  }

  String _docMimeType(String extension) => switch (extension.toLowerCase()) {
        'pdf' => 'application/pdf',
        'doc' => 'application/msword',
        'docx' =>
          'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
        'xls' => 'application/vnd.ms-excel',
        'xlsx' =>
          'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        'ppt' => 'application/vnd.ms-powerpoint',
        'pptx' =>
          'application/vnd.openxmlformats-officedocument.presentationml.presentation',
        'txt' || 'log' => 'text/plain',
        'md' => 'text/markdown',
        'epub' => 'application/epub+zip',
        'csv' => 'text/csv',
        'json' => 'application/json',
        'xml' => 'application/xml',
        'zip' => 'application/zip',
        _ => 'application/octet-stream',
      };

  Future<void> _tagLocation() async {
    final controller = _controller;
    if (controller == null) return;
    if (controller.isNew) {
      await controller.saveNow();
    }
    final entryId = controller.entryId;
    if (entryId == null) return;

    if (!mounted) return;
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.my_location_rounded),
              title: const Text('Use Current GPS Location'),
              subtitle: const Text('Fetch live coordinates & readable address'),
              onTap: () => Navigator.of(sheetCtx).pop('gps'),
            ),
            ListTile(
              leading: const Icon(Icons.map_outlined),
              title: const Text('Pick on Map'),
              subtitle: const Text('Choose or search a place manually'),
              onTap: () => Navigator.of(sheetCtx).pop('map'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );

    if (choice == null || !mounted) return;

    LocationPickResult? result;
    if (choice == 'gps') {
      final gps =
          await GoogleMapsPlacesService().getCurrentLocationWithAddress();
      if (gps == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Could not fetch GPS location. Check permissions.'),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
        return;
      }
      result = LocationPickResult(
        latitude: gps.position.latitude,
        longitude: gps.position.longitude,
        placeName: gps.place.address ?? gps.place.displayName,
      );
    } else {
      result = await Navigator.push<LocationPickResult>(
        context,
        MaterialPageRoute(
          builder: (_) => const FootstepsMapScreen(isPicker: true),
        ),
      );
    }

    if (result != null && mounted) {
      final plain = _quillController?.document.toPlainText().trim() ?? '';
      final snippet = plain.length > 80 ? '${plain.substring(0, 80)}...' : plain;
      final footstep = FootstepLocation(
        entryId: entryId,
        placeName: result.placeName,
        latitude: result.latitude,
        longitude: result.longitude,
        entryDate: controller.entryDate,
        entryTitle: controller.title.isNotEmpty ? controller.title : 'Diary Entry',
        snippet: snippet,
      );
      await FootstepService.instance.saveFootstep(footstep);
      setState(() => _pinnedLocation = footstep);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('📍 Location pinned: ${result.placeName}'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  /// Approximate scroll to the focused photo or voice note embed.
  void _scrollToFocusMedia() {
    final quill = _quillController;
    if (quill == null || widget.focusMediaId == null) return;

    final delta = quill.document.toDelta().toJson();
    var offset = offsetOfEmbedInDeltaJson(
      delta,
      'dear-photo',
      widget.focusMediaId!,
    );
    if (offset < 0) {
      offset = offsetOfEmbedInDeltaJson(
        delta,
        'dear-audio',
        widget.focusMediaId!,
      );
    }
    if (offset < 0) {
      offset = offsetOfEmbedInDeltaJson(
        delta,
        'dear-doc',
        widget.focusMediaId!,
      );
    }
    if (offset < 0) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      final settings =
          ref.read(notebookSettingsProvider).value ?? const NotebookSettings();
      final width = MediaQuery.sizeOf(context).width;
      final marginX = width >= 700 ? 72.0 : 44.0;

      final estimate = estimateScrollForOffset(
        charOffset: offset,
        gap: settings.lineGap,
        fontSize: settings.fontSize,
        usableWidth: width - marginX - 32,
      );
      _scrollController.jumpTo(
        estimate.clamp(0.0, _scrollController.position.maxScrollExtent),
      );
    });
  }

  void _openNotebookSettings() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => const NotebookSettingsSheet(),
    );
  }

  Future<void> _pickAndApplyTemplate() async {
    final template = await showWritingTemplatesSheet(context);
    if (template == null || !mounted) return;

    final currentPlainText =
        _quillController?.document.toPlainText().trim() ?? '';
    final hasExistingContent = currentPlainText.isNotEmpty;

    if (!hasExistingContent) {
      _applyTemplateDirectly(template, replace: true);
    } else {
      final action = await showDialog<String>(
        context: context,
        builder: (ctx) {
          final isDark = Theme.of(ctx).brightness == Brightness.dark;
          return AlertDialog(
            backgroundColor: isDark
                ? const Color(0xFF26211D)
                : const Color(0xFFFAF7F0),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.12)
                    : Colors.black.withValues(alpha: 0.08),
              ),
            ),
            title: Row(
              children: [
                Text(template.emoji, style: const TextStyle(fontSize: 22)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Apply "${template.title}"',
                    style: const TextStyle(fontSize: 18),
                  ),
                ),
              ],
            ),
            content: const Text(
              'Your page already has text. Would you like to append the template prompts to the end, or replace your current content?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, 'cancel'),
                child: const Text('Cancel'),
              ),
              OutlinedButton(
                onPressed: () => Navigator.pop(ctx, 'append'),
                child: const Text('Append to End'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, 'replace'),
                child: const Text('Replace All'),
              ),
            ],
          );
        },
      );

      if (action == 'replace') {
        _applyTemplateDirectly(template, replace: true);
      } else if (action == 'append') {
        _applyTemplateDirectly(template, replace: false);
      }
    }
  }

  void _applyTemplateDirectly(
    WritingTemplate template, {
    required bool replace,
  }) {
    if (_titleTextController.text.trim().isEmpty || replace) {
      final newTitle = template.defaultEntryTitle.isNotEmpty
          ? template.defaultEntryTitle
          : template.title;
      _titleTextController.text = newTitle;
      _controller?.setTitle(newTitle);
    }

    if (replace || _quillController == null) {
      _quillController?.removeListener(_onDocumentChanged);
      _quillController?.dispose();
      _attachDocument(
        Document.fromJson(
          DocumentCodec.plainTextToDeltaJson(template.bodyPrompt),
        ),
        placeCursorAtEnd: true,
      );
      setState(() {});
    } else {
      final len = _quillController!.document.length;
      final appendText = '\n\n${template.bodyPrompt}';
      _quillController!.document.insert(len - 1, appendText);
      _quillController!.updateSelection(
        TextSelection.collapsed(offset: len - 1 + appendText.length),
        ChangeSource.local,
      );
    }
    AppHaptics.mediumImpact();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Applied "${template.title}" template'),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _pickDate() async {
    final controller = _controller;
    if (controller == null) return;
    final firstDate = DateTime(1900);
    final lastDate = DateTime.now().add(const Duration(days: 365));

    var initial = controller.entryDate;
    if (initial.isBefore(firstDate)) initial = firstDate;
    if (initial.isAfter(lastDate)) initial = lastDate;

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: firstDate,
      lastDate: lastDate,
    );
    if (picked != null && mounted) controller.setEntryDate(picked);
  }

  Future<void> _confirmDelete() async {
    final controller = _controller;
    if (controller == null || controller.isNew) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete this entry?'),
        content: const Text('This entry will be removed from your diary.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await controller.delete();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not delete the entry.')),
        );
      }
      return;
    }
    if (mounted && Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  @override
  void deactivate() {
    InlineLockChip.clearSession();
    clearVideoSession();
    super.deactivate();
  }

  @override
  void dispose() {
    InlineLockChip.clearSession();
    clearVideoSession();
    _quillController?.removeListener(_onDocumentChanged);
    _controller?.dispose(); // flushes unsaved changes
    _quillController?.dispose();
    _editorFocusNode.dispose();
    _scrollController.dispose();
    _titleTextController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(lookupSeedingProvider);

    final theme = Theme.of(context);
    final controller = _controller;
    final categories =
        ref.watch(categoriesProvider).value ?? const <Category>[];
    final moods = ref.watch(moodsProvider).value ?? const <Mood>[];

    // ── Notebook appearance (Task 09) ─────────────────────────────
    final settings =
        ref.watch(notebookSettingsProvider).value ?? const NotebookSettings();
    final brightness = MediaQuery.platformBrightnessOf(context);
    final isDark = brightness == Brightness.dark;
    final paper = resolvePaper(settings, brightness);
    final ink = resolveAccessibleInk(settings, paper.page);
    final gap = settings.lineGap;
    final marginX = MediaQuery.sizeOf(context).width >= 700 ? 72.0 : 44.0;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 4,
        title: controller == null
            ? const Text('Entry')
            : InkWell(
                onTap: _isStamped ? null : _pickDate,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          MediaQuery.sizeOf(context).width < 430
                              ? DiaryDateFormat.shortDate(controller.entryDate)
                              : DiaryDateFormat.entryHeader(
                                  controller.entryDate,
                                ),
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (!_isStamped) ...[
                        const SizedBox(width: 4),
                        Icon(
                          Icons.edit_outlined,
                          size: 13,
                          color: theme.textTheme.bodySmall?.color,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
        actions: [
          if (MediaQuery.sizeOf(context).width >= 410 &&
              MediaQuery.textScalerOf(context).scale(1.0) <= 1.2)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 10, horizontal: 2),
              child: AmbientSoundPill(),
            ),
          if (MediaQuery.sizeOf(context).width >= 380)
            IconButton(
              icon: const Icon(Icons.auto_stories_outlined),
              tooltip: 'Guided Templates',
              onPressed: _isStamped ? null : _pickAndApplyTemplate,
            ),
          if (MediaQuery.sizeOf(context).width >= 430)
            IconButton(
              icon: const Icon(Icons.palette_outlined),
              tooltip: 'Notebook style',
              onPressed: _openNotebookSettings,
            ),
          if (controller != null && !controller.isNew && !_isStamped)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: 'Delete entry',
              onPressed: _confirmDelete,
            ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            tooltip: 'More options',
            onSelected: (value) {
              if (value == 'templates') {
                _pickAndApplyTemplate();
              } else if (value == 'notebook') {
                _openNotebookSettings();
              } else if (value == 'location') {
                _tagLocation();
              }
            },
            itemBuilder: (context) {
              final width = MediaQuery.sizeOf(context).width;
              final isNarrow = width < 370;
              return [
                const PopupMenuItem(
                  value: 'templates',
                  child: Row(
                    children: [
                      Icon(Icons.auto_stories_outlined, size: 20),
                      SizedBox(width: 12),
                      Text('Writing Templates'),
                    ],
                  ),
                ),
                if (isNarrow)
                  const PopupMenuItem(
                    value: 'notebook',
                    child: Row(
                      children: [
                        Icon(Icons.palette_outlined, size: 20),
                        SizedBox(width: 12),
                        Text('Notebook Style'),
                      ],
                    ),
                  ),
                const PopupMenuItem(
                  value: 'location',
                  child: Row(
                    children: [
                      Icon(Icons.add_location_alt_outlined, size: 20),
                      SizedBox(width: 12),
                      Text('Tag Location'),
                    ],
                  ),
                ),
              ];
            },
          ),
          if (_isStamped)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(
                child: Row(
                  key: const Key('entry_readonly_badge'),
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.lock_outline_rounded,
                      size: 14,
                      color: isDark
                          ? const Color(0xFFEFC587)
                          : theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Read-only',
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: isDark
                            ? const Color(0xFFEFC587)
                            : theme.colorScheme.primary,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else if (controller != null)
            _AutosaveIndicator(controller: controller),
        ],
      ),
      body: SafeArea(
        child: _error != null
            ? Center(
                child: Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyLarge,
                ),
              )
            : controller == null || _quillController == null
                ? const AppLoading()
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _titleTextController,
                                enabled: !_isStamped,
                                onChanged: (val) {
                                  controller.setTitle(val);
                                  // Auto-prompt to collapse if user enters title
                                },
                                style: theme.textTheme.headlineSmall,
                                textInputAction: TextInputAction.next,
                                decoration: const InputDecoration(
                                  hintText: 'Title',
                                  border: InputBorder.none,
                                  filled: false,
                                ),
                              ),
                            ),
                            // Three dots button: toggles Category & Mood bar to yield a longer writing page
                            AnimatedBuilder(
                              animation: controller,
                              builder: (context, _) {
                                final currentCat = categories
                                    .where((c) => c.id == controller.categoryId)
                                    .firstOrNull;
                                final currentMood = moods
                                    .where((m) => m.id == controller.moodId)
                                    .firstOrNull;

                                return Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (_isHeaderCollapsed && (currentCat != null || currentMood != null)) ...[
                                      InkWell(
                                        onTap: () => setState(() => _isHeaderCollapsed = false),
                                        borderRadius: BorderRadius.circular(12),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: theme.colorScheme.primaryContainer.withValues(alpha: 0.4),
                                            borderRadius: BorderRadius.circular(12),
                                          ),
                                          child: Text(
                                            '${currentMood?.icon ?? "📝"} ${currentCat?.name ?? "Daily"}',
                                            style: theme.textTheme.labelSmall?.copyWith(
                                              fontWeight: FontWeight.bold,
                                              color: theme.colorScheme.primary,
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                    ],
                                    IconButton(
                                      icon: Icon(
                                        _isHeaderCollapsed
                                            ? Icons.more_horiz_rounded
                                            : Icons.keyboard_arrow_up_rounded,
                                        color: theme.colorScheme.primary,
                                        size: 24,
                                      ),
                                      tooltip: _isHeaderCollapsed
                                          ? 'Show Category & Mood bar'
                                          : 'Hide bar for longer writing page',
                                      onPressed: () => setState(() => _isHeaderCollapsed = !_isHeaderCollapsed),
                                    ),
                                  ],
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                      AnimatedCrossFade(
                        firstChild: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(20, 2, 20, 4),
                              child: AnimatedBuilder(
                                animation: controller,
                                builder: (context, _) => Row(
                                  children: [
                                    Expanded(
                                      child: _CategoryField(
                                        controller: controller,
                                        categories: categories,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: _MoodField(
                                        controller: controller,
                                        moods: moods,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            ],
                          ),
                          secondChild: const SizedBox.shrink(),
                          crossFadeState: _isHeaderCollapsed
                              ? CrossFadeState.showSecond
                              : CrossFadeState.showFirst,
                          duration: const Duration(milliseconds: 220),
                        ),
                        if (_pinnedLocation != null)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
                            color: theme.colorScheme.primaryContainer.withValues(alpha: 0.25),
                            child: Row(
                              children: [
                                Icon(Icons.pin_drop_rounded, size: 14, color: theme.colorScheme.primary),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    'Pinned on World Map: ${_pinnedLocation!.placeName} (${_pinnedLocation!.latitude.toStringAsFixed(3)}, ${_pinnedLocation!.longitude.toStringAsFixed(3)})',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: theme.colorScheme.primary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        Expanded(
                          child: VintageMarginContainer(
                            style: settings.marginStyle,
                            isDark: isDark,
                            child: NotebookPaper(
                              paper: paper,
                              paperTemplate: settings.paperTemplate,
                              gap: gap,
                              marginX: marginX,
                              paddingTop: 16,
                              baselineOffset: NotebookLineMetrics.baselineOffset(
                                context: context,
                                fontSize: settings.fontSize,
                                lineGap: gap,
                              ),
                              scrollController: _scrollController,
                              child: _isStamped && _stampData != null
                                  ? SingleChildScrollView(
                                      controller: _scrollController,
                                      padding: const EdgeInsets.only(bottom: 32),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          RichEditorField(
                                            controller: _quillController!,
                                            focusNode: _editorFocusNode,
                                            scrollable: false,
                                            ink: ink,
                                            fontSize: settings.fontSize,
                                            lineGap: gap,
                                            marginX: marginX,
                                            paddingTop: 16,
                                            textDirection: _writingDirection,
                                          ),
                                          WaxSealStampBadge(
                                            stampData: _stampData!,
                                          ),
                                        ],
                                      ),
                                    )
                                  : RichEditorField(
                                      controller: _quillController!,
                                      focusNode: _editorFocusNode,
                                      scrollController: _scrollController,
                                      ink: ink,
                                      fontSize: settings.fontSize,
                                      lineGap: gap,
                                      marginX: marginX,
                                      paddingTop: 16,
                                      textDirection: _writingDirection,
                                    ),
                            ),
                          ),
                        ),
                        // StoryPad-style bottom RichTextToolbar docked right above the keyboard (hidden when sealed read-only)
                        if (!_isStamped)
                        ClipRect(
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                            child: Container(
                              decoration: BoxDecoration(
                                color: Theme.of(context).brightness == Brightness.dark
                                    ? const Color(0xFF231E19).withValues(alpha: 0.88)
                                    : const Color(0xFFFBF8F2).withValues(alpha: 0.90),
                                border: Border(
                                  top: BorderSide(
                                    color: Theme.of(context).brightness == Brightness.dark
                                        ? Colors.white.withValues(alpha: 0.10)
                                        : Colors.white.withValues(alpha: 0.85),
                                    width: 1.2,
                                  ),
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(
                                      alpha: Theme.of(context).brightness == Brightness.dark
                                          ? 0.40
                                          : 0.08,
                                    ),
                                    blurRadius: 10,
                                    offset: const Offset(0, -3),
                                  ),
                                ],
                              ),
                              child: RichTextToolbar(
                                controller: _quillController!,
                                isStamped: _isStamped,
                                onPickTemplate: _isStamped ? null : _pickAndApplyTemplate,
                                onStamp: _isStamped ? null : _confirmStampEntry,
                                onPinLocation: _isStamped ? null : _pinLocation,
                                textDirection: _writingDirection,
                                onDirectionChanged: (dir) {
                                  setState(() => _writingDirection = dir);
                                },
                                onLanguageSelected: (lang) {
                                  setState(() {
                                    if (lang == 'ur' || lang == 'ar') {
                                      _writingDirection = TextDirection.rtl;
                                      _quillController?.formatSelection(Attribute.rightAlignment);
                                    } else {
                                      _writingDirection = TextDirection.ltr;
                                    }
                                  });
                                },
                                onPickPhoto: _isStamped ? null : _pickAndInsertPhoto,
                                onRecordAudio: _isStamped ? null : _recordAndInsertAudio,
                                onPickAudio: _isStamped ? null : _pickAndInsertAudio,
                                onPickVideo: _isStamped ? null : _pickAndInsertVideo,
                                onPickDocument: _isStamped ? null : _pickAndInsertDocument,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
      ),
    );
  }
}

class _CategoryField extends StatelessWidget {
  const _CategoryField({required this.controller, required this.categories});

  final EntryEditorController controller;
  final List<Category> categories;

  @override
  Widget build(BuildContext context) {
    final id = controller.categoryId;
    final known = id != null && categories.any((c) => c.id == id);

    return DropdownButtonFormField<String>(
      isExpanded: true,
      initialValue: id == null ? '' : (known ? id : null),
      items: [
        const DropdownMenuItem(value: '', child: Text('None')),
        for (final category in categories)
          DropdownMenuItem(
            value: category.id,
            child: Text(category.name, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: (value) =>
          controller.setCategoryId(value == '' ? null : value),
      decoration: InputDecoration(
        hintText: 'Category',
        isDense: true,
        suffixIcon: IconButton(
          tooltip: 'Manage categories & moods',
          icon: const Icon(Icons.settings_outlined, size: 18),
          onPressed: () => context.push(RouteNames.categories),
        ),
      ),
      menuMaxHeight: 320,
    );
  }
}

class _MoodField extends StatelessWidget {
  const _MoodField({required this.controller, required this.moods});

  final EntryEditorController controller;
  final List<Mood> moods;

  @override
  Widget build(BuildContext context) {
    final id = controller.moodId;
    final known = id != null && moods.any((m) => m.id == id);

    return DropdownButtonFormField<String>(
      isExpanded: true,
      initialValue: id == null ? '' : (known ? id : null),
      items: [
        const DropdownMenuItem(value: '', child: Text('None')),
        for (final mood in moods)
          DropdownMenuItem(
            value: mood.id,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedStoryPadEmoji(emoji: mood.icon, size: 20),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(mood.name, overflow: TextOverflow.ellipsis),
                ),
              ],
            ),
          ),
      ],
      onChanged: (value) => controller.setMoodId(value == '' ? null : value),
      decoration: const InputDecoration(hintText: 'Mood', isDense: true),
      menuMaxHeight: 320,
    );
  }
}

class _AutosaveIndicator extends ConsumerWidget {
  const _AutosaveIndicator({required this.controller});

  final EntryEditorController controller;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final syncAsync = ref.watch(syncStateProvider);
    final SyncState? syncState = syncAsync.whenData((v) => v).value;

    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final localLabel = switch (controller.autosaveState) {
          AutosaveState.idle => 'Draft',
          AutosaveState.unsaved => 'Unsaved',
          AutosaveState.saving => 'Saving…',
          AutosaveState.saved =>
            'Saved · ${DiaryDateFormat.time(controller.lastSavedAt!)}',
          AutosaveState.error => 'Save failed. Tap to retry',
        };

        if (controller.autosaveState == AutosaveState.error) {
          return TextButton(
            onPressed: () => controller.saveNow(),
            child: Text(localLabel),
          );
        }

        // Cloud sync indicator (only when local save is done).
        var cloudLabel = '';
        var cloudIcon = Icons.cloud_off_outlined;
        Color? cloudColor;
        if (controller.autosaveState == AutosaveState.saved && syncState != null) {
          switch (syncState) {
            case SyncState.syncing:
              cloudLabel = 'Syncing…';
              cloudIcon = Icons.sync;
              cloudColor = theme.colorScheme.primary;
            case SyncState.synced:
              cloudLabel = 'Synced';
              cloudIcon = Icons.cloud_done_outlined;
              cloudColor = theme.colorScheme.primary;
            case SyncState.error:
              cloudLabel = 'Sync error';
              cloudIcon = Icons.sync_problem_outlined;
              cloudColor = theme.colorScheme.error;
            case SyncState.offline:
              cloudLabel = 'Offline';
              cloudIcon = Icons.cloud_off_outlined;
              cloudColor = theme.textTheme.bodySmall?.color;
            case SyncState.pending:
              cloudLabel = 'Pending';
              cloudIcon = Icons.cloud_upload_outlined;
              cloudColor = theme.colorScheme.primary;
            case SyncState.conflict:
              cloudLabel = 'Conflict';
              cloudIcon = Icons.warning_amber_outlined;
              cloudColor = theme.colorScheme.error;
          }
        }

        return Padding(
          padding: const EdgeInsets.only(right: 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(localLabel, style: theme.textTheme.labelSmall),
              if (cloudLabel.isNotEmpty) ...[
                const SizedBox(width: 8),
                Icon(cloudIcon, size: 14, color: cloudColor),
                const SizedBox(width: 3),
                Text(
                  cloudLabel,
                  style: theme.textTheme.labelSmall?.copyWith(color: cloudColor),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
