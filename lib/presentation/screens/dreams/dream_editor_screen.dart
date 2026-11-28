import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_format.dart';
import '../../../domain/entities/dream_entry.dart';
import '../../../services/dreams/dream_journal_service.dart';
import '../../providers/dream_providers.dart';

/// Screen for recording, tagging symbols, and interpreting a nocturnal dream.
class DreamEditorScreen extends ConsumerStatefulWidget {
  const DreamEditorScreen({super.key, this.existing});

  final DreamEntry? existing;

  @override
  ConsumerState<DreamEditorScreen> createState() => _DreamEditorScreenState();
}

class _DreamEditorScreenState extends ConsumerState<DreamEditorScreen> {
  late final TextEditingController _titleController;
  late final TextEditingController _contentController;
  late DateTime _date;
  bool _isLucid = false;
  int _sleepQuality = 4;
  int _clarityRating = 3;
  final Set<String> _selectedSymbols = {};
  String? _aiInterpretation;
  bool _isInterpreting = false;

  @override
  void initState() {
    super.initState();
    final d = widget.existing;
    _titleController = TextEditingController(text: d?.title ?? '');
    _contentController = TextEditingController(text: d?.content ?? '');
    _date = d?.date ?? DateTime.now();
    _isLucid = d?.isLucid ?? false;
    _sleepQuality = d?.sleepQuality ?? 4;
    _clarityRating = d?.clarityRating ?? 3;
    if (d?.symbols != null) {
      _selectedSymbols.addAll(d!.symbols);
    }
    _aiInterpretation = d?.aiInterpretation;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  Future<void> _interpretDream() async {
    final content = _contentController.text.trim();
    if (content.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Describe your dream first.')),
      );
      return;
    }

    setState(() => _isInterpreting = true);
    final interpreter = ref.read(dreamInterpreterProvider);
    final result = await interpreter.interpret(
      dreamContent: content,
      symbols: _selectedSymbols.toList(),
      isLucid: _isLucid,
    );

    if (mounted) {
      setState(() {
        _aiInterpretation = result;
        _isInterpreting = false;
      });
    }
  }

  Future<void> _save() async {
    final title = _titleController.text.trim();
    final content = _contentController.text.trim();

    if (content.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please describe what happened in the dream.')),
      );
      return;
    }

    await ref.read(dreamEntriesProvider.notifier).saveDream(
          id: widget.existing?.id,
          date: _date,
          title: title.isEmpty ? 'Midnight Dream' : title,
          content: content,
          isLucid: _isLucid,
          sleepQuality: _sleepQuality,
          clarityRating: _clarityRating,
          symbols: _selectedSymbols.toList(),
          aiInterpretation: _aiInterpretation,
        );

    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.existing == null ? 'Record Dream' : 'Edit Dream',
          style: const TextStyle(fontFamily: 'serif', fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.check),
            tooltip: 'Save Dream',
            onPressed: _save,
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            // Lucid Dream Banner & Date
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Icon(Icons.nightlight_round, size: 20, color: Color(0xFF8B5CF6)),
                    const SizedBox(width: 8),
                    Text(
                      DateFormatters.entryHeader(_date),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
                FilterChip(
                  avatar: const Text('✨', style: TextStyle(fontSize: 12)),
                  label: const Text('Lucid Dream'),
                  selected: _isLucid,
                  selectedColor: const Color(0xFF8B5CF6).withValues(alpha: 0.25),
                  checkmarkColor: const Color(0xFF8B5CF6),
                  onSelected: (val) => setState(() => _isLucid = val),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Title
            TextField(
              controller: _titleController,
              decoration: InputDecoration(
                hintText: 'Dream Title (e.g. Flight across glowing city)',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Dream Narrative
            TextField(
              controller: _contentController,
              maxLines: 9,
              decoration: InputDecoration(
                hintText:
                    'I woke up remembering... The atmosphere was strange and vibrant. I remember walking towards...',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Sliders: Clarity & Sleep Quality
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Vividness: $_clarityRating/5',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                      Slider(
                        value: _clarityRating.toDouble(),
                        min: 1,
                        max: 5,
                        divisions: 4,
                        activeColor: const Color(0xFF8B5CF6),
                        onChanged: (v) => setState(() => _clarityRating = v.toInt()),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Sleep Quality: $_sleepQuality/5',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                      Slider(
                        value: _sleepQuality.toDouble(),
                        min: 1,
                        max: 5,
                        divisions: 4,
                        activeColor: const Color(0xFF6A8E7F),
                        onChanged: (v) => setState(() => _sleepQuality = v.toInt()),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Symbols & Archetypes
            Text(
              'Symbols & Archetypes',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: DreamJournalService.defaultSymbols.map((sym) {
                final isSelected = _selectedSymbols.contains(sym.name);
                return FilterChip(
                  label: Text('${sym.emoji} ${sym.name}'),
                  selected: isSelected,
                  selectedColor: const Color(0xFF8B5CF6).withValues(alpha: 0.2),
                  onSelected: (val) {
                    setState(() {
                      if (val) {
                        _selectedSymbols.add(sym.name);
                      } else {
                        _selectedSymbols.remove(sym.name);
                      }
                    });
                  },
                );
              }).toList(),
            ),

            const SizedBox(height: 24),

            // AI Interpretation Card / Trigger
            if (_aiInterpretation != null) ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF282236)
                      : const Color(0xFFF7F3FF),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: const Color(0xFF8B5CF6).withValues(alpha: 0.35),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Row(
                          children: [
                            Text('🔮 ', style: TextStyle(fontSize: 18)),
                            Text(
                              'Safina’s Dream Interpretation',
                              style: TextStyle(
                                fontFamily: 'serif',
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF8B5CF6),
                              ),
                            ),
                          ],
                        ),
                        IconButton(
                          icon: _isInterpreting
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.refresh, size: 18),
                          onPressed: _isInterpreting ? null : _interpretDream,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _aiInterpretation!,
                      style: TextStyle(
                        fontSize: 13.5,
                        height: 1.5,
                        color: isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
            ] else ...[
              OutlinedButton.icon(
                icon: _isInterpreting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.auto_awesome, color: Color(0xFF8B5CF6)),
                label: const Text('Ask Safina to Interpret Dream'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: _isInterpreting ? null : _interpretDream,
              ),
              const SizedBox(height: 20),
            ],

            // Save Button
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                icon: const Icon(Icons.check),
                label: const Text('Save Dream Entry'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF5B4A82),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: _save,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
