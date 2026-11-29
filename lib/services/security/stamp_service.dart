import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class StampData {
  const StampData({
    required this.stampedAt,
    this.motif = 'quillInk',
    this.waxColor = 'crimson',
    this.initials = 'DD',
  });

  final DateTime stampedAt;
  final String motif;
  final String waxColor;
  final String initials;

  Map<String, dynamic> toJson() => {
        'stampedAt': stampedAt.toIso8601String(),
        'motif': motif,
        'waxColor': waxColor,
        'initials': initials,
      };

  factory StampData.fromJson(Map<String, dynamic> json) => StampData(
        stampedAt: DateTime.tryParse(json['stampedAt'] as String? ?? '') ?? DateTime.now(),
        motif: json['motif'] as String? ?? 'quillInk',
        waxColor: json['waxColor'] as String? ?? 'crimson',
        initials: json['initials'] as String? ?? 'DD',
      );
}

/// Service managing the sealing and stamping of entries and letters.
/// Once an entry or letter is stamped, it is permanently locked and uneditable.
class StampService {
  StampService._();
  static final StampService instance = StampService._();

  static const String _entryPrefix = 'dear_diary_stamp_entry_';
  static const String _letterPrefix = 'dear_diary_stamp_letter_';
  static const String _defaultSealKey = 'dear_diary_default_seal_design';
  static const String _collectionKey = 'dear_diary_seal_collection';

  final Map<String, StampData> _entryCache = {};
  final Map<String, StampData> _letterCache = {};
  Map<String, dynamic>? _defaultSeal;
  List<Map<String, dynamic>> _sealCollection = [];
  bool _initialized = false;

  void resetCache() {
    _entryCache.clear();
    _letterCache.clear();
    _defaultSeal = null;
    _sealCollection = [];
    _initialized = false;
  }

  Future<void> _ensureInit() async {
    if (_initialized) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final defRaw = prefs.getString(_defaultSealKey);
      if (defRaw != null && defRaw.isNotEmpty) {
        _defaultSeal = jsonDecode(defRaw) as Map<String, dynamic>;
      }
      final colRaw = prefs.getString(_collectionKey);
      if (colRaw != null && colRaw.isNotEmpty) {
        final decoded = jsonDecode(colRaw) as List<dynamic>;
        _sealCollection = decoded.cast<Map<String, dynamic>>();
      }
      for (final key in prefs.getKeys()) {
        if (key.startsWith(_entryPrefix)) {
          final entryId = key.substring(_entryPrefix.length);
          final raw = prefs.getString(key);
          if (raw != null && raw.isNotEmpty) {
            _entryCache[entryId] = StampData.fromJson(jsonDecode(raw) as Map<String, dynamic>);
          }
        } else if (key.startsWith(_letterPrefix)) {
          final letterId = key.substring(_letterPrefix.length);
          final raw = prefs.getString(key);
          if (raw != null && raw.isNotEmpty) {
            _letterCache[letterId] = StampData.fromJson(jsonDecode(raw) as Map<String, dynamic>);
          }
        }
      }
      _initialized = true;
    } catch (e) {
      debugPrint('[StampService] init error: $e');
    }
  }

  Future<bool> isEntryStamped(String entryId) async {
    await _ensureInit();
    return _entryCache.containsKey(entryId);
  }

  Future<StampData?> getEntryStamp(String entryId) async {
    await _ensureInit();
    return _entryCache[entryId];
  }

  Future<void> stampEntry(
    String entryId, {
    DateTime? stampedAt,
    String motif = 'quillInk',
    String waxColor = 'crimson',
    String initials = 'DD',
  }) async {
    await _ensureInit();
    final data = StampData(
      stampedAt: stampedAt ?? DateTime.now(),
      motif: motif,
      waxColor: waxColor,
      initials: initials,
    );
    _entryCache[entryId] = data;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('$_entryPrefix$entryId', jsonEncode(data.toJson()));
    } catch (e) {
      debugPrint('[StampService] stampEntry error: $e');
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

  Future<void> stampLetter(
    String letterId, {
    DateTime? stampedAt,
    String motif = 'quillInk',
    String waxColor = 'crimson',
    String initials = 'DD',
  }) async {
    await _ensureInit();
    final data = StampData(
      stampedAt: stampedAt ?? DateTime.now(),
      motif: motif,
      waxColor: waxColor,
      initials: initials,
    );
    _letterCache[letterId] = data;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('$_letterPrefix$letterId', jsonEncode(data.toJson()));
    } catch (e) {
      debugPrint('[StampService] stampLetter error: $e');
    }
  }

  /// Returns the user's saved default signature seal design JSON, if any.
  Future<Map<String, dynamic>?> getDefaultSeal() async {
    await _ensureInit();
    return _defaultSeal;
  }

  /// Returns all custom seals forged and saved by the user.
  Future<List<Map<String, dynamic>>> getSavedSeals() async {
    await _ensureInit();
    return List<Map<String, dynamic>>.unmodifiable(_sealCollection);
  }

  /// Saves [designJson] as the active default seal and adds it to the collection.
  Future<void> saveDefaultSeal(Map<String, dynamic> designJson) async {
    await _ensureInit();
    _defaultSeal = designJson;
    final encoded = jsonEncode(designJson);
    _sealCollection.removeWhere((item) => jsonEncode(item) == encoded);
    _sealCollection.insert(0, designJson);
    if (_sealCollection.length > 12) {
      _sealCollection = _sealCollection.sublist(0, 12);
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_defaultSealKey, encoded);
      await prefs.setString(_collectionKey, jsonEncode(_sealCollection));
    } catch (e) {
      debugPrint('[StampService] saveDefaultSeal error: $e');
    }
  }
}
