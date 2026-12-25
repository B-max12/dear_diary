import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/wax_seal_snapshot.dart';

/// Persisted seal record attached to a stamped diary entry or private letter.
///
/// New stamps persist a full immutable [WaxSealSnapshot] alongside legacy
/// top-level keys (`motif`, `waxColor`, `initials`, `stampedAt`). Legacy
/// records lacking a `design` object reconstruct safely with `circle`,
/// `ropeTwist`, natural wax, and no underlay without overwriting storage.
@immutable
class StampData {
  StampData({
    required this.stampedAt,
    WaxSealSnapshot? design,
    String motif = 'quillInk',
    String waxColor = 'Crimson',
    String initials = 'DD',
  }) : design = design ??
            WaxSealSnapshot.fromLegacy(
              motif: motif,
              waxColor: waxColor,
              initials: initials,
            );

  final DateTime stampedAt;
  final WaxSealSnapshot design;

  String get motif => design.motif;
  String get waxColor => design.waxColorName;
  String get initials => design.initialsText;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'stampedAt': stampedAt.toIso8601String(),
        'motif': design.motif,
        'waxColor': design.waxColorName,
        'initials': design.initialsText,
        'design': design.toJson(),
      };

  factory StampData.fromJson(Map<String, dynamic> json) {
    final stampedAt =
        DateTime.tryParse(json['stampedAt'] as String? ?? '') ?? DateTime.now();
    final designMap = json['design'];
    final WaxSealSnapshot resolved;
    if (designMap is Map<String, dynamic>) {
      resolved = WaxSealSnapshot.fromJson(designMap);
    } else if (designMap is Map) {
      resolved = WaxSealSnapshot.fromJson(Map<String, dynamic>.from(designMap));
    } else {
      resolved = WaxSealSnapshot.fromLegacy(
        motif: json['motif'] as String? ?? 'quillInk',
        waxColor: json['waxColor'] as String? ?? 'crimson',
        initials: json['initials'] as String? ?? 'DD',
      );
    }
    return StampData(stampedAt: stampedAt, design: resolved);
  }
}

/// Service managing wax seal design defaults, custom handwritten signatures,
/// and permanent entry/letter stamping.
class StampService {
  StampService._();
  static final StampService instance = StampService._();

  static const String _entryPrefix = 'dear_diary_stamp_entry_';
  static const String _letterPrefix = 'dear_diary_stamp_letter_';
  static const String _defaultSealKey = 'dear_diary_default_seal_design';
  static const String _collectionKey = 'dear_diary_seal_collection';
  static const String _customSignaturesKey = 'dear_diary_custom_signatures';

  final Map<String, StampData> _entryCache = {};
  final Map<String, StampData> _letterCache = {};
  Map<String, dynamic>? _defaultSeal;
  List<Map<String, dynamic>> _sealCollection = [];
  List<SavedCustomSignature> _customSignatures = [];
  bool _initialized = false;

  /// Optional test hook to inject storage failures when verifying durability.
  @visibleForTesting
  Future<bool> Function(String key, String value)? testWriteOverride;

  void resetCache() {
    _entryCache.clear();
    _letterCache.clear();
    _defaultSeal = null;
    _sealCollection = [];
    _customSignatures = [];
    _initialized = false;
  }

  Future<void> _ensureInit() async {
    if (_initialized) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final defRaw = prefs.getString(_defaultSealKey);
      if (defRaw != null && defRaw.isNotEmpty) {
        final decoded = jsonDecode(defRaw);
        if (decoded is Map) {
          _defaultSeal = Map<String, dynamic>.from(decoded);
        }
      }
      final colRaw = prefs.getString(_collectionKey);
      if (colRaw != null && colRaw.isNotEmpty) {
        final decoded = jsonDecode(colRaw) as List<dynamic>;
        _sealCollection = decoded
            .whereType<Map>()
            .map((m) => Map<String, dynamic>.from(m))
            .toList();
      }
      final sigRaw = prefs.getString(_customSignaturesKey);
      if (sigRaw != null && sigRaw.isNotEmpty) {
        final decoded = jsonDecode(sigRaw) as List<dynamic>;
        _customSignatures = decoded
            .whereType<Map>()
            .map((m) => SavedCustomSignature.fromJson(Map<String, dynamic>.from(m)))
            .where((s) => !s.isEmpty)
            .toList();
      }
      for (final key in prefs.getKeys()) {
        if (key.startsWith(_entryPrefix)) {
          final entryId = key.substring(_entryPrefix.length);
          final raw = prefs.getString(key);
          if (raw != null && raw.isNotEmpty) {
            _entryCache[entryId] = StampData.fromJson(
              Map<String, dynamic>.from(jsonDecode(raw) as Map),
            );
          }
        } else if (key.startsWith(_letterPrefix)) {
          final letterId = key.substring(_letterPrefix.length);
          final raw = prefs.getString(key);
          if (raw != null && raw.isNotEmpty) {
            _letterCache[letterId] = StampData.fromJson(
              Map<String, dynamic>.from(jsonDecode(raw) as Map),
            );
          }
        }
      }
      _initialized = true;
    } catch (e) {
      debugPrint('[StampService] init error: $e');
    }
  }

  Future<bool> _persistString(String key, String value) async {
    if (testWriteOverride != null) {
      return testWriteOverride!(key, value);
    }
    final prefs = await SharedPreferences.getInstance();
    return prefs.setString(key, value);
  }

  /// Resolves the active design ONCE before real sealing:
  /// explicit choice -> saved default from Wax Studio -> standard Crimson Quill.
  Future<WaxSealSnapshot> resolveActiveDesign({
    WaxSealSnapshot? explicit,
  }) async {
    if (explicit != null) return explicit;
    final savedDefault = await getDefaultSeal();
    if (savedDefault != null) {
      return WaxSealSnapshot.fromJson(savedDefault);
    }
    return WaxSealSnapshot.defaultDesign;
  }

  Future<bool> isEntryStamped(String entryId) async {
    await _ensureInit();
    return _entryCache.containsKey(entryId);
  }

  Future<StampData?> getEntryStamp(String entryId) async {
    await _ensureInit();
    return _entryCache[entryId];
  }

  /// Stamps [entryId] durably. Persists BEFORE mutating memory cache and
  /// propagates failures so callers never show a false locked state.
  Future<StampData> stampEntry(
    String entryId, {
    DateTime? stampedAt,
    WaxSealSnapshot? design,
    String? motif,
    String? waxColor,
    String? initials,
  }) async {
    await _ensureInit();
    final WaxSealSnapshot resolvedDesign;
    if (design != null) {
      resolvedDesign = design;
    } else if (motif != null || waxColor != null || initials != null) {
      resolvedDesign = WaxSealSnapshot.fromLegacy(
        motif: motif ?? 'quillInk',
        waxColor: waxColor ?? 'Crimson',
        initials: initials ?? 'DD',
      );
    } else {
      resolvedDesign = await resolveActiveDesign();
    }

    final data = StampData(
      stampedAt: stampedAt ?? DateTime.now(),
      design: resolvedDesign,
    );

    final ok = await _persistString(
      '$_entryPrefix$entryId',
      jsonEncode(data.toJson()),
    );
    if (!ok) {
      throw StateError('Could not persist wax seal stamp for entry $entryId.');
    }
    _entryCache[entryId] = data;
    return data;
  }

  /// Removes a stored entry stamp (used for scoped cleanup / test hygiene).
  Future<void> removeEntryStamp(String entryId) async {
    await _ensureInit();
    _entryCache.remove(entryId);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('$_entryPrefix$entryId');
    } catch (e) {
      debugPrint('[StampService] removeEntryStamp error: $e');
    }
  }

  Future<bool> isLetterStamped(String letterId) async {
    await _ensureInit();
    return _letterCache.containsKey(letterId);
  }

  Future<StampData?> getLetterStamp(String letterId) async {
    await _ensureInit();
    return _letterCache[letterId];
  }

  /// Stamps [letterId] durably using the resolved active seal snapshot.
  Future<StampData> stampLetter(
    String letterId, {
    DateTime? stampedAt,
    WaxSealSnapshot? design,
    String? motif,
    String? waxColor,
    String? initials,
  }) async {
    await _ensureInit();
    final WaxSealSnapshot resolvedDesign;
    if (design != null) {
      resolvedDesign = design;
    } else if (motif != null || waxColor != null || initials != null) {
      resolvedDesign = WaxSealSnapshot.fromLegacy(
        motif: motif ?? 'quillInk',
        waxColor: waxColor ?? 'Crimson',
        initials: initials ?? 'DD',
      );
    } else {
      resolvedDesign = await resolveActiveDesign();
    }

    final data = StampData(
      stampedAt: stampedAt ?? DateTime.now(),
      design: resolvedDesign,
    );

    final ok = await _persistString(
      '$_letterPrefix$letterId',
      jsonEncode(data.toJson()),
    );
    if (!ok) {
      throw StateError('Could not persist wax seal stamp for letter $letterId.');
    }
    _letterCache[letterId] = data;
    return data;
  }

  /// Returns the user's saved default signature seal design JSON, if any.
  Future<Map<String, dynamic>?> getDefaultSeal() async {
    await _ensureInit();
    return _defaultSeal == null ? null : Map<String, dynamic>.from(_defaultSeal!);
  }

  /// Returns all custom seals forged and saved by the user.
  Future<List<Map<String, dynamic>>> getSavedSeals() async {
    await _ensureInit();
    return List<Map<String, dynamic>>.unmodifiable(_sealCollection);
  }

  /// Saves [designJson] as the active default seal and adds it to the collection.
  /// Persists before mutating cache and throws on storage error.
  Future<void> saveDefaultSeal(Map<String, dynamic> designJson) async {
    await _ensureInit();
    final normalized = WaxSealSnapshot.fromJson(designJson).toJson();
    final encoded = jsonEncode(normalized);
    final nextCollection = List<Map<String, dynamic>>.from(_sealCollection)
      ..removeWhere((item) => jsonEncode(item) == encoded)
      ..insert(0, normalized);
    final capped = nextCollection.length > 12
        ? nextCollection.sublist(0, 12)
        : nextCollection;

    final okDefault = await _persistString(_defaultSealKey, encoded);
    final okCol = await _persistString(_collectionKey, jsonEncode(capped));
    if (!okDefault || !okCol) {
      throw StateError('Could not save wax seal design locally.');
    }
    _defaultSeal = normalized;
    _sealCollection = capped;
  }

  /// Returns all saved user handwritten custom signatures.
  Future<List<SavedCustomSignature>> getSavedSignatures() async {
    await _ensureInit();
    return List<SavedCustomSignature>.unmodifiable(_customSignatures);
  }

  /// Persists a user-drawn custom signature so it can be reused anytime.
  Future<void> saveCustomSignature(SavedCustomSignature signature) async {
    await _ensureInit();
    if (signature.isEmpty) {
      throw ArgumentError('Cannot save an empty custom signature.');
    }
    final next = List<SavedCustomSignature>.from(_customSignatures)
      ..removeWhere((s) => s.id == signature.id)
      ..insert(0, signature);
    final capped = next.length > 10 ? next.sublist(0, 10) : next;
    final ok = await _persistString(
      _customSignaturesKey,
      jsonEncode(capped.map((s) => s.toJson()).toList()),
    );
    if (!ok) {
      throw StateError('Could not save custom signature locally.');
    }
    _customSignatures = capped;
  }

  /// Deletes a saved custom signature by [id].
  Future<void> deleteCustomSignature(String id) async {
    await _ensureInit();
    final next = _customSignatures.where((s) => s.id != id).toList();
    final ok = await _persistString(
      _customSignaturesKey,
      jsonEncode(next.map((s) => s.toJson()).toList()),
    );
    if (!ok) {
      throw StateError('Could not update saved custom signatures.');
    }
    _customSignatures = next;
  }
}
