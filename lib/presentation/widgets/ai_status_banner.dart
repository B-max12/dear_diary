import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/ai_providers.dart';
import '../screens/settings/settings_screen.dart';

/// Reusable banner for analytics and AI-powered screens.
///
/// Shows whether the insights are powered by Safina AI or running on
/// offline heuristic analysis. Also gives a one-tap link to Settings -> AI
/// if no provider is configured.
class AIStatusBanner extends ConsumerWidget {
  final bool isAIGenerated;
  final String featureName;
  final VoidCallback? onRefresh;

  const AIStatusBanner({
    super.key,
    required this.isAIGenerated,
    required this.featureName,
    this.onRefresh,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeProviderAsync = ref.watch(activeAIProviderNameProvider);

    return activeProviderAsync.when(
      data: (providerName) {
        final isConfigured = providerName.isNotEmpty && providerName != 'none';

        if (isAIGenerated) {
          return Container(
            margin: const EdgeInsets.only(bottom: 16),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  const Color(0xFFD4AF37).withValues(alpha: 0.15),
                  const Color(0xFF292524).withValues(alpha: 0.8),
                ],
              ),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: const Color(0xFFD4AF37).withValues(alpha: 0.4),
                width: 1,
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.auto_awesome,
                  color: Color(0xFFD4AF37),
                  size: 18,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: RichText(
                    text: TextSpan(
                      text: 'Synthesized by ',
                      style: const TextStyle(
                        color: Color(0xFFE7E5E4),
                        fontSize: 12,
                        fontFamily: 'CrimsonPro',
                      ),
                      children: [
                        TextSpan(
                          text: 'Safina AI ($providerName)',
                          style: const TextStyle(
                            color: Color(0xFFFFF8E7),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const TextSpan(
                          text: ' • Tailored to your authentic words',
                        ),
                      ],
                    ),
                  ),
                ),
                if (onRefresh != null)
                  IconButton(
                    icon: const Icon(Icons.refresh, size: 18, color: Color(0xFFD4AF37)),
                    tooltip: 'Regenerate with Safina',
                    onPressed: onRefresh,
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
          );
        }

        // Offline / Heuristic fallback banner
        return Container(
          margin: const EdgeInsets.only(bottom: 16),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFF292524).withValues(alpha: 0.9),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: const Color(0xFF78716C).withValues(alpha: 0.3),
              width: 1,
            ),
          ),
          child: Row(
            children: [
              Icon(
                isConfigured ? Icons.psychology_outlined : Icons.cloud_off_outlined,
                color: const Color(0xFFA8A29E),
                size: 18,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      isConfigured
                          ? 'Calculated via Statistical Heuristics'
                          : 'Safina AI Not Configured',
                      style: const TextStyle(
                        color: Color(0xFFFFF8E7),
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isConfigured
                          ? 'Showing diary metrics. Tap refresh to call Safina.'
                          : 'Connect Gemini, OpenAI, or Claude in Settings for deep psychological insights.',
                      style: const TextStyle(
                        color: Color(0xFFA8A29E),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (!isConfigured)
                TextButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const SettingsScreen()),
                    );
                  },
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    backgroundColor: const Color(0xFFD4AF37).withValues(alpha: 0.15),
                    foregroundColor: const Color(0xFFD4AF37),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: const Text('Setup', style: TextStyle(fontSize: 12)),
                )
              else if (onRefresh != null)
                IconButton(
                  icon: const Icon(Icons.refresh, size: 18, color: Color(0xFFD4AF37)),
                  tooltip: 'Regenerate',
                  onPressed: onRefresh,
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
        );
      },
      loading: () => const SizedBox.shrink(),
      error: (_, __) => const SizedBox.shrink(),
    );
  }
}
