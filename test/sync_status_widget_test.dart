import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dear_diary/data/remote/supabase/cloud_data_source.dart';
import 'package:dear_diary/data/sync/connectivity_service.dart';
import 'package:dear_diary/data/sync/sync_engine.dart';
import 'package:dear_diary/presentation/providers/sync_providers.dart';
import 'package:dear_diary/presentation/widgets/sync_status.dart';

class _RecordingEngine extends SyncEngine {
  _RecordingEngine()
      : super(cloud: _OfflineCloud(), connectivity: _OfflineConnectivity());

  int syncNowCalls = 0;

  @override
  Future<void> syncNow() async => syncNowCalls++;
}

class _OfflineCloud implements CloudDataSource {
  @override
  bool get canSync => false;

  @override
  Stream<bool> get syncAvailabilityStream => const Stream.empty();

  @override
  Future<void> upsert(String table, List<Map<String, dynamic>> rows) async {}

  @override
  Future<void> uploadFile({
    required String path,
    required Uint8List bytes,
    required String contentType,
  }) async {}

  @override
  Future<void> deleteFile(String path) async {}

  @override
  Future<Uint8List?> downloadFile(String path) async => null;

  @override
  Future<List<Map<String, dynamic>>> fetchRows(String table, {String? userId}) async => const [];

  @override
  Future<List<Map<String, dynamic>>> fetchUpdated(
    String table,
    String userId,
    DateTime since, {
    int limit = 200,
  }) async => const [];
}


class _OfflineConnectivity implements ConnectivityService {
  @override
  bool get isOnline => false;

  @override
  Stream<bool> get onlineChanges => const Stream.empty();

  @override
  void dispose() {}
}

void main() {
  Future<void> pumpState(
      WidgetTester tester, SyncState state, SyncEngine engine) async {
    await tester.pumpWidget(
      ProviderScope(
        key: ValueKey(state),
        overrides: [
          syncStateProvider.overrideWith((ref) => Stream.value(state)),
          syncEngineProvider.overrideWithValue(engine),
        ],
        child: const MaterialApp(
          home: Scaffold(body: SyncStatusChip()),
        ),
      ),
    );
  }

  testWidgets('renders the correct label for every state', (tester) async {
    final engine = _RecordingEngine();
    for (final state in SyncState.values) {
      await pumpState(tester, state, engine);
      await tester.pump();

      expect(find.text(syncVisualFor(state).label), findsOneWidget);
    }
  });

  testWidgets('tap on error state retries the sync', (tester) async {
    final engine = _RecordingEngine();
    await pumpState(tester, SyncState.error, engine);
    await tester.pump();

    await tester.tap(find.byType(SyncStatusChip));
    await tester.pump();

    expect(engine.syncNowCalls, 1);
  });
}
