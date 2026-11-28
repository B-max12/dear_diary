import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/companion_profile.dart';
import '../providers/companion_providers.dart';

/// Card allowing each user to customize their AI companion's name,
/// relationship tone, nickname, web search preference, and core memories.
class CompanionPersonaCard extends ConsumerStatefulWidget {
  const CompanionPersonaCard({super.key});

  @override
  ConsumerState<CompanionPersonaCard> createState() =>
      _CompanionPersonaCardState();
}

class _CompanionPersonaCardState extends ConsumerState<CompanionPersonaCard> {
  final _nameController = TextEditingController();
  final _nicknameController = TextEditingController();
  final _memoryController = TextEditingController();
  bool _seededControllers = false;

  @override
  void dispose() {
    _nameController.dispose();
    _nicknameController.dispose();
    _memoryController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final profileAsync = ref.watch(companionProfileProvider);
    final notifier = ref.read(companionProfileProvider.notifier);

    return profileAsync.when(
      loading: () => const SizedBox.shrink(),
      error: (_, __) => const SizedBox.shrink(),
      data: (profile) {
        if (!_seededControllers) {
          _nameController.text = profile.name;
          _nicknameController.text = profile.userNickname;
          _seededControllers = true;
        }

        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.auto_awesome, color: theme.colorScheme.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Companion Persona & Memory',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Personalize your companion’s name, relationship tone, and the core memories she always remembers.',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _nameController,
                  decoration: const InputDecoration(
                    labelText: 'Companion Name',
                    hintText: 'Safina',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  onSubmitted: (val) =>
                      notifier.updateProfile(profile.copyWith(name: val.trim())),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _nicknameController,
                  decoration: const InputDecoration(
                    labelText: 'What should she call you? (optional)',
                    hintText: 'e.g., Awab',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  onSubmitted: (val) => notifier.updateProfile(
                      profile.copyWith(userNickname: val.trim())),
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.tonal(
                    onPressed: () {
                      notifier.updateProfile(profile.copyWith(
                        name: _nameController.text.trim().isEmpty
                            ? 'Safina'
                            : _nameController.text.trim(),
                        userNickname: _nicknameController.text.trim(),
                      ));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Companion name & nickname saved.'),
                          duration: Duration(seconds: 2),
                        ),
                      );
                    },
                    child: const Text('Save Name & Nickname'),
                  ),
                ),
                const SizedBox(height: 10),
                Text('Relationship Tone', style: theme.textTheme.labelLarge),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final style in CompanionRelationshipStyle.values)
                      ChoiceChip(
                        label: Text(style.label),
                        selected: profile.relationshipStyle == style,
                        onSelected: (_) => notifier.updateProfile(
                          profile.copyWith(relationshipStyle: style),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Intelligent Web Search'),
                  subtitle: const Text(
                    'Search live quotes, places & life info (never used for code)',
                  ),
                  value: profile.webSearchEnabled,
                  onChanged: (val) => notifier.updateProfile(
                    profile.copyWith(webSearchEnabled: val),
                  ),
                ),
                const Divider(height: 20),
                Text('Core Personal Memories', style: theme.textTheme.labelLarge),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _memoryController,
                        decoration: const InputDecoration(
                          hintText: 'Add a memory or fact to always remember...',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        onSubmitted: (val) async {
                          await notifier.addMemory(val);
                          _memoryController.clear();
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filledTonal(
                      icon: const Icon(Icons.add),
                      tooltip: 'Add Memory',
                      onPressed: () async {
                        await notifier.addMemory(_memoryController.text);
                        _memoryController.clear();
                      },
                    ),
                  ],
                ),
                if (profile.customMemories.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (var i = 0; i < profile.customMemories.length; i++)
                        InputChip(
                          label: Text(profile.customMemories[i]),
                          onDeleted: () => notifier.removeMemoryAt(i),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

