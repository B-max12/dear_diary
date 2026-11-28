import 'dart:async';
import 'dart:typed_data';

import 'package:dear_diary/core/errors/failures.dart';
import 'package:dear_diary/data/remote/supabase/cloud_data_source.dart';

/// In-memory fake cloud for tests: tables + file storage + ordered log.
class FakeCloudDataSource implements CloudDataSource {
  FakeCloudDataSource({bool authenticated = true})
      : _authenticated = authenticated;

  bool _authenticated;
  final StreamController<bool> _availability =
      StreamController<bool>.broadcast();

  /// Rows per table, keyed by id.
  final Map<String, Map<String, Map<String, dynamic>>> _tables = {};
  final Map<String, int> upsertCallCount = {};

  /// Files by storage path (Task 10 & 11).
  final Map<String, Uint8List> files = {};

  /// Ordered operations log: 'upsert:`<table>`' / 'upload:`<path>`'.
  final List<String> callLog = [];

  int _failNextUpserts = 0;
  int _failNextUploads = 0;

  /// Makes the next [count] upsert calls throw.
  void failNextUpserts(int count) => _failNextUpserts = count;

  /// Makes the next [count] file uploads throw.
  void failNextUploads(int count) => _failNextUploads = count;

  /// Simulates sign-in / sign-out (fires the availability stream).
  set authenticated(bool value) {
    _authenticated = value;
    _availability.add(value);
  }

  Map<String, dynamic>? rowOf(String table, String id) =>
      _tables[table]?[id];

  List<Map<String, dynamic>> rowsOf(String table) =>
      List<Map<String, dynamic>>.from(
          (_tables[table] ?? const <String, dynamic>{}).values);

  int callsFor(String table) => upsertCallCount[table] ?? 0;

  Uint8List? fileBytesOf(String path) => files[path];

  @override
  bool get canSync => _authenticated;

  @override
  Stream<bool> get syncAvailabilityStream async* {
    yield canSync;
    yield* _availability.stream;
  }

  @override
  Future<void> upsert(String table, List<Map<String, dynamic>> rows) async {
    if (!_authenticated) {
      throw const NetworkFailure('Not signed in — cloud sync unavailable.');
    }
    if (_failNextUpserts > 0) {
      _failNextUpserts--;
      throw const NetworkFailure('Simulated network failure.');
    }

    upsertCallCount[table] = callsFor(table) + 1;
    callLog.add('upsert:$table');
    final tableRows = _tables.putIfAbsent(table, () => {});
    for (final row in rows) {
      tableRows[row['id'] as String] = Map<String, dynamic>.of(row);
    }
  }

  @override
  Future<void> uploadFile({
    required String path,
    required Uint8List bytes,
    required String contentType,
  }) async {
    if (!_authenticated) {
      throw const NetworkFailure('Not signed in — cloud sync unavailable.');
    }
    if (_failNextUploads > 0) {
      _failNextUploads--;
      throw const NetworkFailure('Simulated upload failure.');
    }

    callLog.add('upload:$path');
    files[path] = Uint8List.fromList(bytes);
  }

  @override
  Future<void> deleteFile(String path) async {
    files.remove(path);
  }

  @override
  Future<Uint8List?> downloadFile(String path) async {
    return files[path];
  }

  @override
  Future<List<Map<String, dynamic>>> fetchRows(String table, {String? userId}) async {
    final list = rowsOf(table);
    if (userId == null) return list;
    return list.where((r) => r['user_id'] == userId).toList();
  }

  @override
  Future<List<Map<String, dynamic>>> fetchUpdated(
    String table,
    String userId,
    DateTime since, {
    int limit = 200,
  }) async {
    if (!_authenticated) {
      throw const NetworkFailure('Not signed in.');
    }
    final tableRows = _tables[table] ?? const {};
    final result = <Map<String, dynamic>>[];
    for (final row in tableRows.values) {
      final rowUserId = row['user_id'] as String?;
      if (rowUserId != userId) continue;
      final updatedAtStr = row['updated_at'] as String?;
      if (updatedAtStr == null) continue;
      try {
        final updatedAt = DateTime.parse(updatedAtStr);
        if (updatedAt.isAfter(since)) {
          result.add(Map<String, dynamic>.of(row));
        }
      } catch (_) {}
    }
    result.sort((a, b) {
      final aStr = a['updated_at'] as String? ?? '';
      final bStr = b['updated_at'] as String? ?? '';
      return aStr.compareTo(bStr);
    });
    return result.take(limit).toList();
  }

  void dispose() => _availability.close();
}

