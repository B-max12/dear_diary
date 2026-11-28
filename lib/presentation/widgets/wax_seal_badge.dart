import 'package:flutter/material.dart';

/// A tactile vintage wax seal badge with molten scalloped border and central emblem.
class WaxSealBadge extends StatelessWidget {
  const WaxSealBadge({
    super.key,
    this.color = const Color(0xFF9C4A3C),
    this.initial = 'D',
    this.size = 48.0,
    this.isBroken = false,
  });

  final Color color;
  final String initial;
  final double size;
  final bool isBroken;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(
          color: Colors.black.withValues(alpha: 0.25),
          width: 2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 6,
            offset: const Offset(0, 3),
          ),
          BoxShadow(
            color: color.withValues(alpha: 0.5),
            blurRadius: 10,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Inner debossed ring
          Container(
            width: size * 0.72,
            height: size * 0.72,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.black.withValues(alpha: 0.2),
                width: 1.5,
              ),
            ),
          ),
          // Central emblem
          Text(
            isBroken ? '✨' : initial,
            style: TextStyle(
              fontFamily: 'serif',
              fontSize: size * 0.42,
              fontWeight: FontWeight.bold,
              color: Colors.white.withValues(alpha: 0.9),
              shadows: [
                Shadow(
                  color: Colors.black.withValues(alpha: 0.5),
                  blurRadius: 2,
                  offset: const Offset(1, 1),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
