/// Default categories & moods seeded per user (spec §8, §10).
///
/// Seeded LOCALLY with deterministic per-user ids (see DeterministicUuid)
/// and then synced — never by the server (migration 0003).
abstract final class DefaultLookups {
  static const List<(String, int)> categories = [
    ('Personal', 1),
    ('Daily', 2),
    ('Dream', 3),
    ('Work', 4),
    ('Study', 5),
    ('Ideas', 6),
    ('Travel', 7),
    ('Family', 8),
    ('Friends', 9),
    ('Goals', 10),
    ('Memories', 11),
    ('Other', 12),
  ];

  static const List<(String, String, int)> moods = [
    ('Happy', '😊', 1),
    ('Excited', '😄', 2),
    ('Normal', '😐', 3),
    ('Sad', '😔', 4),
    ('Very Sad', '😞', 5),
    ('Angry', '😡', 6),
    ('Nothing / Numb', '😶', 7),
    ('Anxious', '😰', 8),
    ('Grateful', '❤️', 9),
    ('Peaceful', '✨', 10),
  ];
}
