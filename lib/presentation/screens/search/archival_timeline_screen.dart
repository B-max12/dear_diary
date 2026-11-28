import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/routing/navigation_extensions.dart';
import '../../../domain/entities/diary_entry.dart';
import '../../../domain/entities/mood.dart';
import '../../../presentation/providers/diary_providers.dart';
import '../../../presentation/providers/diary_screen_providers.dart';
import '../../engine/candlelight_engine.dart';
import '../../engine/entry_fingerprint_painter.dart';

/// Screen providing high-density archival search, multi-year chronological timeline,
/// and unique visual glyph fingerprints for diary entries.
class ArchivalTimelineScreen extends ConsumerStatefulWidget {
  const ArchivalTimelineScreen({super.key});

  @override
  ConsumerState<ArchivalTimelineScreen> createState() => _ArchivalTimelineScreenState();
}

class _ArchivalTimelineScreenState extends ConsumerState<ArchivalTimelineScreen> {
  String _filterQuery = '';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final entriesAsync = ref.watch(diaryEntriesStreamProvider);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const AppBackButton(),
        title: const Text('📜 Archival Chronicle & Timeline'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh Timeline',
            onPressed: () {
              ref.invalidate(diaryEntriesStreamProvider);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Chronicle timeline refreshed'),
                  duration: Duration(milliseconds: 1000),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
          ),
        ],
      ),
      body: CandlelightOverlay(
        config: AtmosphereConfig.presets[0],
        enabled: isDark,
        child: SafeArea(
          child: Column(
            children: [
              // Search Header
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: TextField(
                  style: TextStyle(
                    color: isDark ? const Color(0xFFFFF8E7) : theme.textTheme.bodyLarge?.color,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Filter archival timeline by keyword or feeling...',
                    hintStyle: TextStyle(
                      color: isDark ? const Color(0xFF78716C) : theme.hintColor,
                    ),
                    prefixIcon: const Icon(Icons.search, color: Color(0xFFD4AF37)),
                    filled: true,
                    fillColor: isDark
                        ? const Color(0xFF292524).withValues(alpha: 0.85)
                        : theme.cardColor,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                        color: isDark ? const Color(0xFF44403C) : theme.dividerColor,
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                        color: isDark ? const Color(0xFF44403C) : theme.dividerColor,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFFD4AF37)),
                    ),
                  ),
                  onChanged: (val) => setState(() => _filterQuery = val.toLowerCase().trim()),
                ),
              ),

              // Timeline List
              Expanded(
                child: entriesAsync.when(
                  loading: () => const Center(
                    child: CircularProgressIndicator(color: Color(0xFFD4AF37)),
                  ),
                  error: (err, _) => Center(child: Text('Error: $err')),
                  data: (List<DiaryEntry> entries) {
                    final filtered = entries.where((e) {
                      if (_filterQuery.isEmpty) return true;
                      return e.plainTextContent.toLowerCase().contains(_filterQuery) ||
                          (e.title?.toLowerCase().contains(_filterQuery) ?? false);
                    }).toList()
                      ..sort((a, b) => b.entryDate.compareTo(a.entryDate));

                    if (filtered.isEmpty) {
                      return Center(
                        child: Text(
                          'No chronicle entries match your inquiry.',
                          style: TextStyle(
                            color: isDark ? const Color(0xFFA8A29E) : theme.textTheme.bodySmall?.color,
                          ),
                        ),
                      );
                    }

                    return ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      itemCount: filtered.length,
                      itemBuilder: (context, index) {
                        final item = filtered[index];
                        return _ArchivalTimelineTile(
                          entry: item,
                          isFirst: index == 0,
                          isLast: index == filtered.length - 1,
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ArchivalTimelineTile extends ConsumerWidget {
  final DiaryEntry entry;
  final bool isFirst;
  final bool isLast;

  const _ArchivalTimelineTile({
    required this.entry,
    required this.isFirst,
    required this.isLast,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final d = entry.entryDate;
    final dateStr = '${d.day} ${_monthName(d.month)}, ${d.year}';

    final moods = ref.watch(displayMoodsProvider).value ?? const <Mood>[];
    final mood = entry.moodId != null
        ? moods.where((m) => m.id == entry.moodId).firstOrNull
        : null;

    final cardBg = isDark
        ? const Color(0xFF292524).withValues(alpha: 0.85)
        : theme.cardColor;
    final borderColor = isDark
        ? const Color(0xFF44403C)
        : theme.dividerColor;
    final titleColor = isDark
        ? const Color(0xFFFFF8E7)
        : (theme.textTheme.titleMedium?.color ?? Colors.black87);
    final bodyColor = isDark
        ? const Color(0xFFE7E5E4)
        : (theme.textTheme.bodyMedium?.color ?? Colors.black87);
    final spineColor = isDark
        ? const Color(0xFF78350F)
        : const Color(0xFFD4AF37).withValues(alpha: 0.5);

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Timeline Axis with Node Glyph
          SizedBox(
            width: 54,
            child: Column(
              children: [
                Container(
                  width: 2,
                  height: 16,
                  color: isFirst ? Colors.transparent : spineColor,
                ),
                SizedBox(
                  width: 38,
                  height: 38,
                  child: CustomPaint(
                    painter: EntryFingerprintPainter(
                      textHash: entry.id + entry.content,
                      primaryColor: const Color(0xFFD4AF37),
                      accentColor: isDark ? const Color(0xFFFFF8E7) : theme.colorScheme.primary,
                      rings: 4,
                    ),
                  ),
                ),
                Expanded(
                  child: Container(
                    width: 2,
                    color: isLast ? Colors.transparent : spineColor,
                  ),
                ),
              ],
            ),
          ),

          // Content Card
          Expanded(
            child: Container(
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: borderColor),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.04),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          dateStr,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: isDark ? const Color(0xFFD4AF37) : const Color(0xFFB45309),
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      if (mood != null) ...[
                        const SizedBox(width: 8),
                        Text(
                          '${mood.icon} ${mood.name}',
                          style: TextStyle(
                            color: isDark ? const Color(0xFFA8A29E) : theme.textTheme.bodySmall?.color,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (entry.title?.isNotEmpty == true) ...[
                    const SizedBox(height: 6),
                    Text(
                      entry.title!,
                      style: TextStyle(
                        color: titleColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Text(
                    entry.plainTextContent,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: bodyColor,
                      height: 1.45,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _monthName(int m) {
    const names = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return names[(m - 1) % 12];
  }
}
