import 'package:flutter/material.dart';
import '../../../domain/entities/maps/navigation_step.dart';


class NavigationInstructionBanner extends StatelessWidget {
  const NavigationInstructionBanner({
    super.key,
    required this.step,
    required this.distanceToManeuver,
    required this.isMuted,
    required this.onToggleMute,
    required this.onExit,
  });

  final NavigationStep? step;
  final double distanceToManeuver;
  final bool isMuted;
  final VoidCallback onToggleMute;
  final VoidCallback onExit;

  IconData _getManeuverIcon(ManeuverType? type) {
    switch (type) {
      case ManeuverType.turnLeft:
      case ManeuverType.turnSharpLeft:
        return Icons.turn_left_rounded;
      case ManeuverType.turnSlightLeft:
        return Icons.turn_slight_left_rounded;
      case ManeuverType.turnRight:
      case ManeuverType.turnSharpRight:
        return Icons.turn_right_rounded;
      case ManeuverType.turnSlightRight:
        return Icons.turn_slight_right_rounded;
      case ManeuverType.uTurn:
        return Icons.u_turn_left_rounded;
      case ManeuverType.roundabout:
        return Icons.roundabout_left_rounded;
      case ManeuverType.arrive:
        return Icons.place_rounded;
      case ManeuverType.depart:
      case ManeuverType.continueStraight:
      default:
        return Icons.straight_rounded;
    }
  }

  String _formatDistance(double meters) {
    if (meters < 1000) {
      return '${meters.round()} m';
    }
    return '${(meters / 1000).toStringAsFixed(1)} km';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: const Color(0xFF1B3A4B),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(
              _getManeuverIcon(step?.type),
              color: Colors.white,
              size: 32,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _formatDistance(distanceToManeuver),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  step?.instruction ?? 'Proceed along the route',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          IconButton(
            icon: Icon(
              isMuted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
              color: Colors.white,
            ),
            tooltip: isMuted ? 'Unmute voice guidance' : 'Mute voice guidance',
            onPressed: onToggleMute,
          ),
          IconButton(
            icon: const Icon(Icons.close_rounded, color: Colors.white70),
            tooltip: 'End navigation',
            onPressed: onExit,
          ),
        ],
      ),
    );
  }
}
