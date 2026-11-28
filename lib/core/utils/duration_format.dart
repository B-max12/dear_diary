/// Audio duration labels ("01:24" — spec §21).
abstract final class DurationFormat {
  static String mmss(int totalSeconds) {
    final clamped = totalSeconds < 0 ? 0 : totalSeconds;
    final minutes = clamped ~/ 60;
    final seconds = clamped % 60;
    return '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }

  static String mmssFromDuration(Duration duration) => mmss(duration.inSeconds);
}
