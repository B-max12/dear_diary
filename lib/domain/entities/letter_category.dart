/// Categories for Letters to God representing the purpose/intent of the letter.
class LetterCategory {
  const LetterCategory({
    required this.id,
    required this.name,
    required this.urduSubtitle,
    required this.icon,
  });

  final String id;
  final String name;
  final String urduSubtitle;
  final String icon;

  static const List<LetterCategory> all = [
    LetterCategory(
      id: 'prayer',
      name: 'Prayer',
      urduSubtitle: 'Dua',
      icon: '🤲',
    ),
    LetterCategory(
      id: 'wish',
      name: 'A Wish',
      urduSubtitle: 'Khwahish',
      icon: '🌟',
    ),
    LetterCategory(
      id: 'dream',
      name: 'A Dream',
      urduSubtitle: 'Khwab',
      icon: '🌙',
    ),
    LetterCategory(
      id: 'gratitude',
      name: 'Gratitude',
      urduSubtitle: 'Shukr / Ehsaan-mandi',
      icon: '🌻',
    ),
    LetterCategory(
      id: 'hope',
      name: 'A Hope',
      urduSubtitle: 'Umeed',
      icon: '🌱',
    ),
    LetterCategory(
      id: 'talk',
      name: 'Just a Talk',
      urduSubtitle: 'Sirf baat karne ke liye',
      icon: '💬',
    ),
    LetterCategory(
      id: 'question',
      name: 'A Question',
      urduSubtitle: 'Sawal',
      icon: '❓',
    ),
    LetterCategory(
      id: 'need_answer',
      name: 'Need an Answer',
      urduSubtitle: 'Kisi jawab ki talash',
      icon: '🧭',
    ),
    LetterCategory(
      id: 'loss',
      name: 'A Loss',
      urduSubtitle: 'Kisi ke kho jane ka gham',
      icon: '🕊️',
    ),
    LetterCategory(
      id: 'confession',
      name: 'A Confession',
      urduSubtitle: 'Iqrar / Aitraf',
      icon: '📜',
    ),
    LetterCategory(
      id: 'forgiveness',
      name: 'Forgiveness',
      urduSubtitle: 'Maafi / Maghfirat',
      icon: '💧',
    ),
    LetterCategory(
      id: 'guilt',
      name: 'Guilt',
      urduSubtitle: 'Ehsas-e-Jurm',
      icon: '🌧️',
    ),
    LetterCategory(
      id: 'bad_habit',
      name: 'A Bad Habit',
      urduSubtitle: 'Buri aadat chhorne ki dua',
      icon: '⛓️',
    ),
    LetterCategory(
      id: 'guidance',
      name: 'Guidance',
      urduSubtitle: 'Hidayat / Rahnumai',
      icon: '🕯️',
    ),
    LetterCategory(
      id: 'peace',
      name: 'Inner Peace',
      urduSubtitle: 'Sukoon aur Shifa',
      icon: '🌿',
    ),
  ];

  static LetterCategory? findById(String? id) {
    if (id == null) return null;
    for (final cat in all) {
      if (cat.id == id) return cat;
    }
    return null;
  }
}
