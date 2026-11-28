import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_localizations.dart';
import '../../providers/customization_providers.dart';

/// Language selector ported from StoryPad's 20 languages + Urdu RTL support.
class LanguagePickerScreen extends ConsumerWidget {
  const LanguagePickerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentCode = ref.watch(appCustomizationsProvider).localeCode;
    final notifier = ref.read(appCustomizationsProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: Text(AppLocalizations.tr(currentCode, 'language'))),
      body: ListView.separated(
        itemCount: AppLocalizations.supportedLanguages.length,
        separatorBuilder: (_, __) => const Divider(height: 1),
        itemBuilder: (context, index) {
          final lang = AppLocalizations.supportedLanguages[index];
          final selected = lang.code == currentCode;
          return ListTile(
            title: Text(
              lang.nativeName,
              style: TextStyle(
                fontWeight: selected ? FontWeight.bold : FontWeight.w500,
              ),
            ),
            subtitle: Text(
              lang.isRtl ? '${lang.englishName} · RTL' : lang.englishName,
            ),
            trailing: selected
                ? Icon(
                    Icons.check_circle,
                    color: Theme.of(context).colorScheme.primary,
                  )
                : null,
            onTap: () async {
              await notifier.setLocaleCode(lang.code);
              if (context.mounted) {
                Navigator.of(context).pop();
              }
            },
          );
        },
      ),
    );
  }
}

