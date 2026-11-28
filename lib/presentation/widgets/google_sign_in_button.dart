import 'package:flutter/material.dart';

/// Branded Google Sign-In button designed to seamlessly fit the app's vintage aesthetic.
class GoogleSignInButton extends StatelessWidget {
  const GoogleSignInButton({
    super.key,
    required this.onPressed,
    this.label = 'Continue with Google',
    this.isLoading = false,
  });

  final VoidCallback? onPressed;
  final String label;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return OutlinedButton(
      onPressed: isLoading ? null : onPressed,
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 16),
        backgroundColor: isDark ? const Color(0xFF1E1E26) : Colors.white,
        foregroundColor: isDark ? Colors.white : const Color(0xFF2B2520),
        side: BorderSide(
          color: isDark ? Colors.white24 : const Color(0xFFD4C7B5),
          width: 1.2,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        elevation: isDark ? 0 : 0.5,
      ),
      child: isLoading
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _GoogleLogoIcon(size: 20),
                const SizedBox(width: 12),
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.2,
                  ),
                ),
              ],
            ),
    );
  }
}

/// Custom-painted vector 4-color Google 'G' icon for crisp, zero-asset rendering
class _GoogleLogoIcon extends StatelessWidget {
  const _GoogleLogoIcon({required this.size});
  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(size, size),
      painter: _GoogleLogoPainter(),
    );
  }
}

class _GoogleLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final Rect rect = Rect.fromLTWH(0, 0, w, h);
    final Offset center = Offset(w / 2, h / 2);
    final double radius = w / 2;
    final double strokeWidth = w * 0.21;

    final Paint paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.butt;

    // Blue arc (top-right & right)
    paint.color = const Color(0xFF4285F4);
    canvas.drawArc(
      rect.deflate(strokeWidth / 2),
      -0.785, // ~ -45 deg
      1.57,   // ~ 90 deg
      false,
      paint,
    );

    // Green arc (bottom-right & bottom)
    paint.color = const Color(0xFF34A853);
    canvas.drawArc(
      rect.deflate(strokeWidth / 2),
      0.785,  // ~ 45 deg
      1.57,   // ~ 90 deg
      false,
      paint,
    );

    // Yellow arc (bottom-left)
    paint.color = const Color(0xFFFBBC05);
    canvas.drawArc(
      rect.deflate(strokeWidth / 2),
      2.356, // ~ 135 deg
      1.18,  // ~ 68 deg
      false,
      paint,
    );

    // Red arc (top-left)
    paint.color = const Color(0xFFEA4335);
    canvas.drawArc(
      rect.deflate(strokeWidth / 2),
      3.534, // ~ 203 deg
      1.96,  // ~ 112 deg
      false,
      paint,
    );

    // Blue crossbar
    final Paint barPaint = Paint()
      ..color = const Color(0xFF4285F4)
      ..style = PaintingStyle.fill;
    canvas.drawRect(
      Rect.fromLTWH(
        center.dx,
        center.dy - strokeWidth / 2,
        radius - strokeWidth / 2 + 1,
        strokeWidth,
      ),
      barPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
