import 'dart:math' as math;
import 'package:flutter/material.dart';

// ──────────────────────────────────────────────────────────────────────────────
//  PAGE TURN ANIMATOR — 3D Page-Curl Transition
//
//  Simulates realistic page-turning when navigating between diary entries:
//    • 3D perspective page-curl using Matrix4 transforms
//    • Paper texture on both front and back surfaces
//    • Shadow casting from the curling page
//    • Swipe gesture integration
// ──────────────────────────────────────────────────────────────────────────────

/// Controller for page-turn animations between diary entries.
class PageTurnController extends ChangeNotifier {
  double _progress = 0.0;
  bool _isAnimating = false;
  PageTurnDirection _direction = PageTurnDirection.forward;

  double get progress => _progress;
  bool get isAnimating => _isAnimating;
  PageTurnDirection get direction => _direction;

  void startTurn(PageTurnDirection dir) {
    _direction = dir;
    _isAnimating = true;
    notifyListeners();
  }

  void updateProgress(double value) {
    _progress = value.clamp(0.0, 1.0);
    notifyListeners();
  }

  void completeTurn() {
    _progress = 1.0;
    _isAnimating = false;
    notifyListeners();
  }

  void cancelTurn() {
    _progress = 0.0;
    _isAnimating = false;
    notifyListeners();
  }

  void reset() {
    _progress = 0.0;
    _isAnimating = false;
    notifyListeners();
  }
}

enum PageTurnDirection { forward, backward }

/// A widget that wraps two pages and animates a page-curl transition between them.
class PageTurnTransition extends StatefulWidget {
  const PageTurnTransition({
    super.key,
    required this.currentPage,
    required this.nextPage,
    this.controller,
    this.onTurnComplete,
    this.paperColor = const Color(0xFFF7F1E5),
    this.enableSwipe = true,
  });

  final Widget currentPage;
  final Widget nextPage;
  final PageTurnController? controller;
  final VoidCallback? onTurnComplete;
  final Color paperColor;
  final bool enableSwipe;

  @override
  State<PageTurnTransition> createState() => _PageTurnTransitionState();
}

class _PageTurnTransitionState extends State<PageTurnTransition>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late PageTurnController _pageController;
  double _dragProgress = 0.0;
  bool _isDragging = false;

  @override
  void initState() {
    super.initState();
    _pageController = widget.controller ?? PageTurnController();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );

    _animController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        widget.onTurnComplete?.call();
        _pageController.completeTurn();
      }
    });
  }

  @override
  void dispose() {
    _animController.dispose();
    if (widget.controller == null) _pageController.dispose();
    super.dispose();
  }

  void _onHorizontalDragStart(DragStartDetails details) {
    if (!widget.enableSwipe) return;
    _isDragging = true;
    _dragProgress = 0.0;
  }

  void _onHorizontalDragUpdate(DragUpdateDetails details) {
    if (!_isDragging) return;
    final width = MediaQuery.of(context).size.width;
    final delta = -details.primaryDelta! / width;
    _dragProgress = (_dragProgress + delta).clamp(0.0, 1.0);
    setState(() {});
  }

  void _onHorizontalDragEnd(DragEndDetails details) {
    if (!_isDragging) return;
    _isDragging = false;

    if (_dragProgress > 0.35) {
      // Complete the turn
      _pageController.startTurn(PageTurnDirection.forward);
      _animController.forward(from: _dragProgress);
    } else {
      // Snap back
      _animController.reverse(from: _dragProgress).then((_) {
        _dragProgress = 0.0;
        if (mounted) setState(() {});
      });
    }
  }

  double get _effectiveProgress {
    if (_isDragging) return _dragProgress;
    if (_animController.isAnimating) return _animController.value;
    return 0.0;
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onHorizontalDragStart: _onHorizontalDragStart,
      onHorizontalDragUpdate: _onHorizontalDragUpdate,
      onHorizontalDragEnd: _onHorizontalDragEnd,
      child: AnimatedBuilder(
        animation: _animController,
        builder: (context, _) {
          final progress = _effectiveProgress;

          if (progress < 0.01) {
            return widget.currentPage;
          }

          return Stack(
            children: [
              // Next page (revealed underneath)
              widget.nextPage,

              // Current page with curl effect
              _buildCurlingPage(progress),

              // Shadow from curling page
              if (progress > 0.05)
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _PageShadowPainter(
                        progress: progress,
                        color: Colors.black,
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildCurlingPage(double progress) {
    // Page curls from right edge to left
    // Use Transform with perspective for 3D effect
    final angle = progress * math.pi / 2; // 0 to 90 degrees

    return Transform(
      alignment: Alignment.centerLeft,
      transform: Matrix4.identity()
        ..setEntry(3, 2, 0.001) // perspective
        ..rotateY(-angle),
      child: Opacity(
        opacity: (1.0 - progress * 0.3).clamp(0.0, 1.0),
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [
                widget.paperColor,
                Color.lerp(widget.paperColor, Colors.black, 0.05)!,
              ],
            ),
          ),
          child: widget.currentPage,
        ),
      ),
    );
  }
}

/// Paints the shadow cast by a curling page edge.
class _PageShadowPainter extends CustomPainter {
  const _PageShadowPainter({
    required this.progress,
    required this.color,
  });

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    // Shadow line at the fold edge, moving from right to left
    final foldX = size.width * (1.0 - progress);
    final shadowWidth = 30.0 * progress;

    final shadowPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [
          Colors.transparent,
          color.withValues(alpha: 0.15 * progress),
          color.withValues(alpha: 0.05 * progress),
          Colors.transparent,
        ],
        stops: const [0.0, 0.3, 0.7, 1.0],
      ).createShader(
        Rect.fromLTWH(foldX - shadowWidth, 0, shadowWidth * 2, size.height),
      );

    canvas.drawRect(
      Rect.fromLTWH(foldX - shadowWidth, 0, shadowWidth * 2, size.height),
      shadowPaint,
    );
  }

  @override
  bool shouldRepaint(_PageShadowPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
