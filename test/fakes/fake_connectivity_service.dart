import 'dart:async';

import 'package:dear_diary/data/sync/connectivity_service.dart';

class FakeConnectivityService implements ConnectivityService {
  FakeConnectivityService({bool online = true}) : _online = online;

  final StreamController<bool> _changes = StreamController<bool>.broadcast();
  bool _online;

  set online(bool value) {
    if (value == _online) return;
    _online = value;
    _changes.add(value);
  }

  @override
  bool get isOnline => _online;

  @override
  Stream<bool> get onlineChanges => _changes.stream;

  @override
  void dispose() => _changes.close();
}
