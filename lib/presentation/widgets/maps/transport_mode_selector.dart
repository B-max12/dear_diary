import 'package:flutter/material.dart';
import '../../../domain/entities/maps/route_result.dart';


class TransportModeSelector extends StatelessWidget {
  const TransportModeSelector({
    super.key,
    required this.selectedMode,
    required this.onModeSelected,
  });

  final TransportMode selectedMode;
  final ValueChanged<TransportMode> onModeSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1F28) : Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _ModeItem(
            icon: Icons.directions_car_rounded,
            label: 'Drive',
            isSelected: selectedMode == TransportMode.driving,
            onTap: () => onModeSelected(TransportMode.driving),
          ),
          const SizedBox(width: 4),
          _ModeItem(
            icon: Icons.directions_walk_rounded,
            label: 'Walk',
            isSelected: selectedMode == TransportMode.walking,
            onTap: () => onModeSelected(TransportMode.walking),
          ),
          const SizedBox(width: 4),
          _ModeItem(
            icon: Icons.directions_bike_rounded,
            label: 'Cycle',
            isSelected: selectedMode == TransportMode.cycling,
            onTap: () => onModeSelected(TransportMode.cycling),
          ),
        ],
      ),
    );
  }
}

class _ModeItem extends StatelessWidget {
  const _ModeItem({
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final primaryColor = Theme.of(context).colorScheme.primary;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? primaryColor : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 18,
              color: isSelected ? Colors.white : Colors.grey,
            ),
            if (isSelected) ...[
              const SizedBox(width: 6),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
