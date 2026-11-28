import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/audio/multi_ambient_player_service.dart';

class RelaxSoundsState {
  const RelaxSoundsState({
    this.activeVolumes = const {},
    this.downloadingTrackIds = const {},
    this.cachedTrackIds = const {},
    this.isPlaying = false,
    this.remainingTimer,
    this.savedMixes = const [],
    this.errorMessage,
  });

  final Map<String, double> activeVolumes;
  final Set<String> downloadingTrackIds;
  final Set<String> cachedTrackIds;
  final bool isPlaying;
  final Duration? remainingTimer;
  final List<SavedSoundMix> savedMixes;
  final String? errorMessage;

  bool get hasActiveTracks => activeVolumes.isNotEmpty;

  RelaxSoundsState copyWith({
    Map<String, double>? activeVolumes,
    Set<String>? downloadingTrackIds,
    Set<String>? cachedTrackIds,
    bool? isPlaying,
    Duration? remainingTimer,
    bool clearTimer = false,
    List<SavedSoundMix>? savedMixes,
    String? errorMessage,
    bool clearError = false,
  }) {
    return RelaxSoundsState(
      activeVolumes: activeVolumes ?? this.activeVolumes,
      downloadingTrackIds: downloadingTrackIds ?? this.downloadingTrackIds,
      cachedTrackIds: cachedTrackIds ?? this.cachedTrackIds,
      isPlaying: isPlaying ?? this.isPlaying,
      remainingTimer:
          clearTimer ? null : (remainingTimer ?? this.remainingTimer),
      savedMixes: savedMixes ?? this.savedMixes,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final relaxSoundsProvider =
    NotifierProvider<RelaxSoundsNotifier, RelaxSoundsState>(
  RelaxSoundsNotifier.new,
);

class RelaxSoundsNotifier extends Notifier<RelaxSoundsState> {
  StreamSubscription<void>? _sub;
  final MultiAmbientPlayerService _service = MultiAmbientPlayerService.instance;

  @override
  RelaxSoundsState build() {
    _sub?.cancel();
    _sub = _service.changes.listen((_) => _syncFromService());
    ref.onDispose(() => _sub?.cancel());

    unawaited(_loadMixes());
    unawaited(_service.refreshCacheIndex());
    return RelaxSoundsState(
      activeVolumes: _service.activeVolumes,
      downloadingTrackIds: _service.downloadingTrackIds,
      cachedTrackIds: _service.cachedTrackIds,
      isPlaying: _service.isPlaying,
      remainingTimer: _service.remainingTimer,
      errorMessage: _service.lastError,
    );
  }

  void _syncFromService() {
    state = state.copyWith(
      activeVolumes: _service.activeVolumes,
      downloadingTrackIds: _service.downloadingTrackIds,
      cachedTrackIds: _service.cachedTrackIds,
      isPlaying: _service.isPlaying,
      remainingTimer: _service.remainingTimer,
      clearTimer: _service.remainingTimer == null,
      errorMessage: _service.lastError,
      clearError: _service.lastError == null,
    );
  }

  Future<void> _loadMixes() async {
    final mixes = await _service.loadSavedMixes();
    state = state.copyWith(savedMixes: mixes);
  }

  Future<void> toggleTrack(RelaxSoundTrack track) =>
      _service.toggleTrack(track);

  Future<void> setVolume(String trackId, double volume) =>
      _service.setTrackVolume(trackId, volume);

  Future<void> togglePlayPause() =>
      _service.isPlaying ? _service.pauseAll() : _service.playAll();

  Future<void> stopAll() => _service.stopAll();

  Future<void> applyMix(SavedSoundMix mix) => _service.applyMix(mix);

  Future<void> saveCurrentMix(String name) async {
    if (_service.activeVolumes.isEmpty) return;
    final mix = SavedSoundMix(
      id: 'mix_${DateTime.now().millisecondsSinceEpoch}',
      name: name.trim().isEmpty ? 'My Sound Mix' : name.trim(),
      volumesByTrackId: Map<String, double>.from(_service.activeVolumes),
    );
    await _service.saveMix(mix);
    await _loadMixes();
  }

  Future<void> deleteMix(String mixId) async {
    await _service.deleteMix(mixId);
    await _loadMixes();
  }

  void setTimer(Duration? duration) {
    if (duration == null) {
      _service.cancelTimer();
    } else {
      _service.startTimer(duration);
    }
  }
}
