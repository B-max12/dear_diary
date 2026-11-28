/// Details of records and files pulled during cloud restore.
class RestoreReport {
  const RestoreReport({
    this.entries = 0,
    this.photos = 0,
    this.audio = 0,
    this.videos = 0,
    this.documents = 0,
    this.categoriesAndMoods = 0,
    this.other = 0,
  });

  final int entries;
  final int photos;
  final int audio;
  final int videos;
  final int documents;
  final int categoriesAndMoods;
  final int other;

  int get mediaTotal => photos + audio + videos + documents;
  int get total => entries + mediaTotal + categoriesAndMoods + other;

  String toSummaryString() {
    final parts = <String>[];
    if (entries > 0) parts.add('$entries ${entries == 1 ? "entry" : "entries"}');
    if (photos > 0) parts.add('$photos ${photos == 1 ? "photo" : "photos"}');
    if (audio > 0) parts.add('$audio audio');
    if (videos > 0) parts.add('$videos ${videos == 1 ? "video" : "videos"}');
    if (documents > 0) parts.add('$documents ${documents == 1 ? "doc" : "docs"}');
    if (parts.isEmpty) {
      return total > 0 ? '$total items' : 'All items are up to date.';
    }
    return 'Restored ${parts.join(', ')} from cloud.';
  }
}
