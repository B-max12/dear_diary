import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

class MapControls extends StatelessWidget {
  const MapControls({
    super.key,
    required this.onZoomIn,
    required this.onZoomOut,
    required this.onRecenter,
    required this.onToggleStyle,
    required this.currentStyle,
  });

  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;
  final VoidCallback onRecenter;
  final VoidCallback onToggleStyle;
  final MapType currentStyle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final bgColor = isDark
        ? const Color(0xFF1E1F28).withValues(alpha: 0.9)
        : Colors.white.withValues(alpha: 0.95);
    final iconColor = isDark ? Colors.white : const Color(0xFF2C2523);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Style switch button
        _ControlButton(
          icon: Icons.layers_rounded,
          tooltip: 'Map Style: ${currentStyle.name}',
          bgColor: bgColor,
          iconColor: iconColor,
          onPressed: onToggleStyle,
        ),
        const SizedBox(height: 8),

        // Recenter to current GPS location
        _ControlButton(
          icon: Icons.my_location_rounded,
          tooltip: 'My Location',
          bgColor: bgColor,
          iconColor: const Color(0xFF4285F4),
          onPressed: onRecenter,
        ),
        const SizedBox(height: 8),

        // Zoom In
        _ControlButton(
          icon: Icons.add_rounded,
          tooltip: 'Zoom In',
          bgColor: bgColor,
          iconColor: iconColor,
          onPressed: onZoomIn,
        ),
        const SizedBox(height: 4),

        // Zoom Out
        _ControlButton(
          icon: Icons.remove_rounded,
          tooltip: 'Zoom Out',
          bgColor: bgColor,
          iconColor: iconColor,
          onPressed: onZoomOut,
        ),
      ],
    );
  }
}

class _ControlButton extends StatelessWidget {
  const _ControlButton({
    required this.icon,
    required this.tooltip,
    required this.bgColor,
    required this.iconColor,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final Color bgColor;
  final Color iconColor;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: IconButton(
        icon: Icon(icon, color: iconColor, size: 22),
        tooltip: tooltip,
        onPressed: onPressed,
      ),
    );
  }
}
