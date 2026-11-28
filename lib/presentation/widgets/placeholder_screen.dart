import 'package:flutter/material.dart';

/// Temporary screen for destinations not built yet (Tasks 05+).
class PlaceholderScreen extends StatelessWidget {
  const PlaceholderScreen({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.auto_stories_outlined, size: 54, color: theme.colorScheme.primary),
          const SizedBox(height: 14),
          Text(title, style: theme.textTheme.headlineSmall),
          const SizedBox(height: 6),
          Text('This room is still being built.', style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

