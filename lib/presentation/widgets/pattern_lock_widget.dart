import 'package:flutter/material.dart';

/// Interactive Android-style 3x3 dot grid pattern lock widget.
/// Supports touch on mobile and mouse dragging on desktop.
class PatternLockWidget extends StatefulWidget {
  const PatternLockWidget({
    super.key,
    required this.onPatternComplete,
    this.dimension = 280.0,
    this.dotRadius = 10.0,
    this.hitRadius = 32.0,
    this.selectedColor,
    this.unselectedColor,
    this.lineColor,
  });

  final ValueChanged<List<int>> onPatternComplete;
  final double dimension;
  final double dotRadius;
  final double hitRadius;
  final Color? selectedColor;
  final Color? unselectedColor;
  final Color? lineColor;

  @override
  State<PatternLockWidget> createState() => PatternLockWidgetState();
}

class PatternLockWidgetState extends State<PatternLockWidget> {
  final List<int> _selectedPoints = [];
  Offset? _currentDragPos;

  void clear() {
    setState(() {
      _selectedPoints.clear();
      _currentDragPos = null;
    });
  }

  Offset _getDotCenter(int index, Size size) {
    final row = index ~/ 3;
    final col = index % 3;
    final cellWidth = size.width / 3;
    final cellHeight = size.height / 3;
    return Offset(
      cellWidth * col + cellWidth / 2,
      cellHeight * row + cellHeight / 2,
    );
  }

  int? _findHitDot(Offset localPos, Size size) {
    for (int i = 0; i < 9; i++) {
      final center = _getDotCenter(i, size);
      final dist = (localPos - center).distance;
      if (dist <= widget.hitRadius) {
        return i;
      }
    }
    return null;
  }

  void _handleTouch(Offset localPos, Size size) {
    _currentDragPos = localPos;
    final hit = _findHitDot(localPos, size);
    if (hit != null && !_selectedPoints.contains(hit)) {
      setState(() {
        _selectedPoints.add(hit);
      });
    } else {
      setState(() {});
    }
  }

  void _handleEnd() {
    if (_selectedPoints.isNotEmpty) {
      widget.onPatternComplete(List<int>.from(_selectedPoints));
    }
    setState(() {
      _currentDragPos = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selColor = widget.selectedColor ?? theme.colorScheme.primary;
    final unselColor = widget.unselectedColor ?? theme.colorScheme.outlineVariant;
    final lColor = widget.lineColor ?? theme.colorScheme.primary.withValues(alpha: 0.7);

    return SizedBox(
      width: widget.dimension,
      height: widget.dimension,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = Size(constraints.maxWidth, constraints.maxHeight);

          return GestureDetector(
            onPanStart: (details) {
              _selectedPoints.clear();
              _handleTouch(details.localPosition, size);
            },
            onPanUpdate: (details) {
              _handleTouch(details.localPosition, size);
            },
            onPanEnd: (_) => _handleEnd(),
            child: CustomPaint(
              size: size,
              painter: _PatternPainter(
                selectedPoints: _selectedPoints,
                currentDragPos: _currentDragPos,
                dotRadius: widget.dotRadius,
                selectedColor: selColor,
                unselectedColor: unselColor,
                lineColor: lColor,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _PatternPainter extends CustomPainter {
  _PatternPainter({
    required this.selectedPoints,
    required this.currentDragPos,
    required this.dotRadius,
    required this.selectedColor,
    required this.unselectedColor,
    required this.lineColor,
  });

  final List<int> selectedPoints;
  final Offset? currentDragPos;
  final double dotRadius;
  final Color selectedColor;
  final Color unselectedColor;
  final Color lineColor;

  Offset _getDotCenter(int index, Size size) {
    final row = index ~/ 3;
    final col = index % 3;
    final cellWidth = size.width / 3;
    final cellHeight = size.height / 3;
    return Offset(
      cellWidth * col + cellWidth / 2,
      cellHeight * row + cellHeight / 2,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final linePaint = Paint()
      ..color = lineColor
      ..strokeWidth = 4.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    // Draw connecting lines between selected dots
    if (selectedPoints.isNotEmpty) {
      final path = Path();
      final firstCenter = _getDotCenter(selectedPoints.first, size);
      path.moveTo(firstCenter.dx, firstCenter.dy);

      for (int i = 1; i < selectedPoints.length; i++) {
        final center = _getDotCenter(selectedPoints[i], size);
        path.lineTo(center.dx, center.dy);
      }

      if (currentDragPos != null) {
        path.lineTo(currentDragPos!.dx, currentDragPos!.dy);
      }

      canvas.drawPath(path, linePaint);
    }

    // Draw all 9 dots
    for (int i = 0; i < 9; i++) {
      final center = _getDotCenter(i, size);
      final isSelected = selectedPoints.contains(i);

      final dotPaint = Paint()
        ..color = isSelected ? selectedColor : unselectedColor
        ..style = PaintingStyle.fill;

      canvas.drawCircle(center, isSelected ? dotRadius * 1.3 : dotRadius, dotPaint);

      if (isSelected) {
        final ringPaint = Paint()
          ..color = selectedColor.withValues(alpha: 0.25)
          ..style = PaintingStyle.fill;
        canvas.drawCircle(center, dotRadius * 2.6, ringPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PatternPainter oldDelegate) => true;
}
