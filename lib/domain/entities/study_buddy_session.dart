import 'dart:convert';

/// Explicit persistent lifecycle states for BunBun Study Buddy (Section 07A).
enum StudyBuddyState {
  sleeping,
  awake,
  choosing,
  running,
  paused,
  completed,
  cancelled,
  breakTime,
}

/// Independent random local activities BunBun chooses automatically on Break.
enum BunBunBreakActivity {
  teaTime('Tea Time', 'Sipping warm boba tea', '🧋'),
  watchingReels('Watching Reels', 'Scrolling cozy clips', '📱'),
  takingANap('Taking a Nap', 'Curled up for a quick snooze', '💤'),
  readingABook('Reading a Book', 'Enjoying a light chapter', '📖'),
  listeningToMusic('Listening to Music', 'Swaying to lo-fi beats', '🎧'),
  justRelaxing('Just Relaxing', 'Breathing slow and recharging', '✨');

  const BunBunBreakActivity(this.title, this.subtitle, this.emoji);
  final String title;
  final String subtitle;
  final String emoji;

  static BunBunBreakActivity? fromName(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    for (final a in values) {
      if (a.name == raw) return a;
    }
    return null;
  }
}

/// Persistent snapshot of an active or settled BunBun Study Buddy session.
///
/// Key guarantees (Section 07A):
/// - Uses a persistent [sessionId] and explicit state enum.
/// - Computes remaining time from [monotonicDeadlineMs] within the same boot
///   and falls back cleanly to [wallDeadlineEpochMs] after a device reboot.
/// - Counts ONLY active study time ([accumulatedStudySeconds]) — pauses,
///   early stops, cancels, and skips NEVER qualify for the > 30 min High-Five.
/// - Awards High-Five strictly ONCE per session for natural completion of
///   strictly MORE than 30 minutes (`> 1800` study seconds).
class StudyBuddySession {
  const StudyBuddySession({
    this.sessionId,
    this.state = StudyBuddyState.sleeping,
    this.targetDurationSeconds = 1800,
    this.accumulatedStudySeconds = 0,
    this.remainingSeconds = 0,
    this.segmentStartedMonotonicMs,
    this.monotonicDeadlineMs,
    this.wallDeadlineEpochMs,
    this.highFiveAwarded = false,
    this.highFiveTapped = false,
    this.completionRecorded = false,
    this.breakActivity,
    this.breakWallDeadlineEpochMs,
    this.breakRemainingSeconds = 0,
    this.breakExpired = false,
    this.clockOriginId,
    this.alertScheduled = false,
    this.alertStatusNote,
    this.completedSessionsCount = 0,
  });

  static const int highFiveThresholdSeconds = 30 * 60; // 1800s -> strictly > 1800
  static const int defaultBreakDurationSeconds = 5 * 60; // 5-minute break countdown

  final String? sessionId;
  final StudyBuddyState state;
  final int targetDurationSeconds;
  final int accumulatedStudySeconds;
  final int remainingSeconds;
  final int? segmentStartedMonotonicMs;
  final int? monotonicDeadlineMs;
  final int? wallDeadlineEpochMs;
  final bool highFiveAwarded;
  final bool highFiveTapped;
  final bool completionRecorded;
  final BunBunBreakActivity? breakActivity;
  final int? breakWallDeadlineEpochMs;
  final int breakRemainingSeconds;
  final bool breakExpired;
  final String? clockOriginId;
  final bool alertScheduled;
  final String? alertStatusNote;
  final int completedSessionsCount;

  /// Strictly MORE than 30 minutes (`> 1800` seconds) of natural active study.
  bool get qualifiesForHighFive =>
      state == StudyBuddyState.completed &&
      completionRecorded &&
      highFiveAwarded &&
      accumulatedStudySeconds > highFiveThresholdSeconds;

  bool get isActiveSession =>
      state == StudyBuddyState.running || state == StudyBuddyState.paused;

  double get progressFraction {
    if (targetDurationSeconds <= 0) return 0.0;
    final done = (targetDurationSeconds - remainingSeconds)
        .clamp(0, targetDurationSeconds);
    return (done / targetDurationSeconds).clamp(0.0, 1.0);
  }

  String get formattedRemaining {
    final s = remainingSeconds.clamp(0, 86400);
    final hrs = s ~/ 3600;
    final mins = (s % 3600) ~/ 60;
    final secs = s % 60;
    if (hrs > 0) {
      return '${hrs.toString().padLeft(2, '0')}:${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
    }
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  String get formattedBreakRemaining {
    final s = breakRemainingSeconds.clamp(0, 3600);
    final mins = s ~/ 60;
    final secs = s % 60;
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  StudyBuddySession copyWith({
    String? sessionId,
    bool clearSessionId = false,
    StudyBuddyState? state,
    int? targetDurationSeconds,
    int? accumulatedStudySeconds,
    int? remainingSeconds,
    int? segmentStartedMonotonicMs,
    bool clearDeadlines = false,
    int? monotonicDeadlineMs,
    int? wallDeadlineEpochMs,
    bool? highFiveAwarded,
    bool? highFiveTapped,
    bool? completionRecorded,
    BunBunBreakActivity? breakActivity,
    bool clearBreakActivity = false,
    int? breakWallDeadlineEpochMs,
    bool clearBreakDeadline = false,
    int? breakRemainingSeconds,
    bool? breakExpired,
    String? clockOriginId,
    bool? alertScheduled,
    String? alertStatusNote,
    bool clearAlertStatusNote = false,
    int? completedSessionsCount,
  }) {
    return StudyBuddySession(
      sessionId: clearSessionId ? null : (sessionId ?? this.sessionId),
      state: state ?? this.state,
      targetDurationSeconds:
          targetDurationSeconds ?? this.targetDurationSeconds,
      accumulatedStudySeconds:
          accumulatedStudySeconds ?? this.accumulatedStudySeconds,
      remainingSeconds: remainingSeconds ?? this.remainingSeconds,
      segmentStartedMonotonicMs: clearDeadlines
          ? null
          : (segmentStartedMonotonicMs ?? this.segmentStartedMonotonicMs),
      monotonicDeadlineMs:
          clearDeadlines ? null : (monotonicDeadlineMs ?? this.monotonicDeadlineMs),
      wallDeadlineEpochMs:
          clearDeadlines ? null : (wallDeadlineEpochMs ?? this.wallDeadlineEpochMs),
      highFiveAwarded: highFiveAwarded ?? this.highFiveAwarded,
      highFiveTapped: highFiveTapped ?? this.highFiveTapped,
      completionRecorded: completionRecorded ?? this.completionRecorded,
      breakActivity: clearBreakActivity
          ? null
          : (breakActivity ?? this.breakActivity),
      breakWallDeadlineEpochMs: (clearBreakDeadline || clearBreakActivity)
          ? null
          : (breakWallDeadlineEpochMs ?? this.breakWallDeadlineEpochMs),
      breakRemainingSeconds: (clearBreakDeadline || clearBreakActivity)
          ? 0
          : (breakRemainingSeconds ?? this.breakRemainingSeconds),
      breakExpired: (clearBreakDeadline || clearBreakActivity)
          ? false
          : (breakExpired ?? this.breakExpired),
      clockOriginId: clearDeadlines ? null : (clockOriginId ?? this.clockOriginId),
      alertScheduled: alertScheduled ?? this.alertScheduled,
      alertStatusNote: clearAlertStatusNote
          ? null
          : (alertStatusNote ?? this.alertStatusNote),
      completedSessionsCount:
          completedSessionsCount ?? this.completedSessionsCount,
    );
  }

  Map<String, dynamic> toJson() => {
        'sessionId': sessionId,
        'state': state.name,
        'targetDurationSeconds': targetDurationSeconds,
        'accumulatedStudySeconds': accumulatedStudySeconds,
        'remainingSeconds': remainingSeconds,
        'segmentStartedMonotonicMs': segmentStartedMonotonicMs,
        'monotonicDeadlineMs': monotonicDeadlineMs,
        'wallDeadlineEpochMs': wallDeadlineEpochMs,
        'highFiveAwarded': highFiveAwarded,
        'highFiveTapped': highFiveTapped,
        'completionRecorded': completionRecorded,
        'breakActivity': breakActivity?.name,
        'breakWallDeadlineEpochMs': breakWallDeadlineEpochMs,
        'breakRemainingSeconds': breakRemainingSeconds,
        'breakExpired': breakExpired,
        'clockOriginId': clockOriginId,
        'alertScheduled': alertScheduled,
        'alertStatusNote': alertStatusNote,
        'completedSessionsCount': completedSessionsCount,
      };

  String toJsonString() => jsonEncode(toJson());

  factory StudyBuddySession.fromJson(Map<String, dynamic> json) {
    final stateName = json['state'] as String?;
    final parsedState = StudyBuddyState.values.firstWhere(
      (s) => s.name == stateName,
      orElse: () => StudyBuddyState.sleeping,
    );
    return StudyBuddySession(
      sessionId: json['sessionId'] as String?,
      state: parsedState,
      targetDurationSeconds:
          (json['targetDurationSeconds'] as num?)?.toInt() ?? 1800,
      accumulatedStudySeconds:
          (json['accumulatedStudySeconds'] as num?)?.toInt() ?? 0,
      remainingSeconds: (json['remainingSeconds'] as num?)?.toInt() ?? 0,
      segmentStartedMonotonicMs:
          (json['segmentStartedMonotonicMs'] as num?)?.toInt(),
      monotonicDeadlineMs: (json['monotonicDeadlineMs'] as num?)?.toInt(),
      wallDeadlineEpochMs: (json['wallDeadlineEpochMs'] as num?)?.toInt(),
      highFiveAwarded: (json['highFiveAwarded'] as bool?) ?? false,
      highFiveTapped: (json['highFiveTapped'] as bool?) ?? false,
      completionRecorded: (json['completionRecorded'] as bool?) ?? false,
      breakActivity:
          BunBunBreakActivity.fromName(json['breakActivity'] as String?),
      breakWallDeadlineEpochMs:
          (json['breakWallDeadlineEpochMs'] as num?)?.toInt(),
      breakRemainingSeconds:
          (json['breakRemainingSeconds'] as num?)?.toInt() ?? 0,
      breakExpired: (json['breakExpired'] as bool?) ?? false,
      clockOriginId: json['clockOriginId'] as String?,
      alertScheduled: (json['alertScheduled'] as bool?) ?? false,
      alertStatusNote: json['alertStatusNote'] as String?,
      completedSessionsCount:
          (json['completedSessionsCount'] as num?)?.toInt() ?? 0,
    );
  }

  static StudyBuddySession? tryParse(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return StudyBuddySession.fromJson(decoded);
      }
    } catch (_) {}
    return null;
  }
}
