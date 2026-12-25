import 'package:flutter/material.dart';

import '../../core/utils/app_uuid.dart';
import '../../core/utils/haptics.dart';
import '../../domain/entities/wax_seal_snapshot.dart';
import '../../services/security/stamp_service.dart';

/// Opens the Wax Studio Signature Board so the user can draw, preview, save,
/// and reuse their own handwritten signature on any wax seal.
Future<SavedCustomSignature?> showWaxSignaturePadSheet(
  BuildContext context, {
  List<SavedCustomSignature> savedSignatures = const [],
  List<List<List<double>>> initialStrokes = const [],
}) {
  return showModalBottomSheet<SavedCustomSignature>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _WaxSignaturePadSheet(
      initialSaved: savedSignatures,
      initialStrokes: initialStrokes,
    ),
  );
}

class _WaxSignaturePadSheet extends StatefulWidget {
  const _WaxSignaturePadSheet({
    required this.initialSaved,
    required this.initialStrokes,
  });

  final List<SavedCustomSignature> initialSaved;
  final List<List<List<double>>> initialStrokes;

  @override
  State<_WaxSignaturePadSheet> createState() => _WaxSignaturePadSheetState();
}

class _WaxSignaturePadSheetState extends State<_WaxSignaturePadSheet> {
  final List<List<Offset>> _strokes = [];
  List<Offset>? _activeStroke;
  Size _boardSize = const Size(320, 210);
  double _nibWidth = 4.2;
  bool _saving = false;
  late final List<SavedCustomSignature> _saved = List.of(widget.initialSaved);
  final TextEditingController _nameController = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.initialStrokes.isNotEmpty) {
      // Defer denormalization until first layout if needed; seed with nominal size.
      _loadNormalizedStrokes(widget.initialStrokes, _boardSize);
    }
  }

  void _loadNormalizedStrokes(
    List<List<List<double>>> normalized,
    Size boardSize,
  ) {
    _strokes.clear();
    final padX = boardSize.width * 0.12;
    final padY = boardSize.height * 0.14;
    final w = boardSize.width - padX * 2;
    final h = boardSize.height - padY * 2;
    for (final s in normalized) {
      if (s.length < 2) continue;
      _strokes.add([
        for (final p in s) Offset(padX + p[0] * w, padY + p[1] * h),
      ]);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  bool get _hasDrawing => _strokes.any((s) => s.length >= 2);

  /// Normalizes strokes into `[0.0 .. 1.0]` preserving aspect ratio and
  /// centering cleanly so the engraved signature sits neatly inside any die.
  List<List<List<double>>> _normalizeStrokes() {
    double minX = double.infinity;
    double maxX = double.negativeInfinity;
    double minY = double.infinity;
    double maxY = double.negativeInfinity;

    for (final stroke in _strokes) {
      for (final p in stroke) {
        if (p.dx < minX) minX = p.dx;
        if (p.dx > maxX) maxX = p.dx;
        if (p.dy < minY) minY = p.dy;
        if (p.dy > maxY) maxY = p.dy;
      }
    }
    if (!minX.isFinite || !maxX.isFinite) return const [];

    final spanX = (maxX - minX).abs().clamp(24.0, double.infinity);
    final spanY = (maxY - minY).abs().clamp(24.0, double.infinity);
    final maxSpan = spanX > spanY ? spanX : spanY;
    final offsetX = (maxSpan - spanX) * 0.5;
    final offsetY = (maxSpan - spanY) * 0.5;

    final out = <List<List<double>>>[];
    for (final stroke in _strokes) {
      if (stroke.length < 2) continue;
      // Decimate overly dense points while retaining crisp curvature
      final sampled = <List<double>>[];
      Offset? prev;
      for (var i = 0; i < stroke.length; i++) {
        final p = stroke[i];
        if (i == 0 ||
            i == stroke.length - 1 ||
            prev == null ||
            (p - prev).distance >= 2.2) {
          final nx = ((p.dx - minX + offsetX) / maxSpan).clamp(0.0, 1.0);
          final ny = ((p.dy - minY + offsetY) / maxSpan).clamp(0.0, 1.0);
          sampled.add(<double>[
            double.parse(nx.toStringAsFixed(4)),
            double.parse(ny.toStringAsFixed(4)),
          ]);
          prev = p;
        }
      }
      if (sampled.length >= 2) out.add(sampled);
    }
    return out;
  }

  Future<void> _saveAndApply() async {
    if (!_hasDrawing || _saving) return;
    setState(() => _saving = true);
    try {
      final normalized = _normalizeStrokes();
      final label = _nameController.text.trim().isNotEmpty
          ? _nameController.text.trim()
          : 'Sign #${_saved.length + 1}';
      final sig = SavedCustomSignature(
        id: AppUuid.generate(),
        name: label,
        strokes: normalized,
        createdAt: DateTime.now(),
      );
      await StampService.instance.saveCustomSignature(sig);
      AppHaptics.mediumImpact();
      if (mounted) {
        Navigator.of(context).pop(sig);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save signature: $e')),
        );
      }
    }
  }

  Future<void> _deleteSaved(SavedCustomSignature sig) async {
    await StampService.instance.deleteCustomSignature(sig.id);
    if (!mounted) return;
    setState(() {
      _saved.removeWhere((s) => s.id == sig.id);
    });
  }

  @override
  Widget build(BuildContext context) {
    const espresso = Color(0xFF1D1613);
    const cardBg = Color(0xFF2B211B);
    const paperSurface = Color(0xFFF7EFE2);
    const cream = Color(0xFFFFF1D8);
    const honey = Color(0xFFEFC587);
    const soft = Color(0xFFCCBBA6);
    const ink = Color(0xFF211711);

    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        decoration: const BoxDecoration(
          color: espresso,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          border: Border(top: BorderSide(color: Color(0xFF574433))),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: soft.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Custom Sign Board',
                          style: TextStyle(
                            fontFamily: 'WaxLora',
                            fontFamilyFallback: ['serif'],
                            fontSize: 21,
                            fontWeight: FontWeight.w700,
                            color: cream,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Draw your personal sign below to carve it into your wax seal.',
                          style: TextStyle(
                            fontFamily: 'WaxDMSans',
                            fontSize: 12.5,
                            color: soft,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, color: cream),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Signature Name Input
              TextField(
                key: const Key('signature_name_field'),
                controller: _nameController,
                maxLength: 24,
                style: const TextStyle(
                  fontFamily: 'WaxDMSans',
                  color: cream,
                  fontSize: 14,
                ),
                decoration: InputDecoration(
                  hintText: 'Sign name (optional, e.g. My Sign)',
                  hintStyle: TextStyle(color: soft.withValues(alpha: 0.65)),
                  counterText: '',
                  filled: true,
                  fillColor: cardBg,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFF493B31)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFF493B31)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: honey),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Drawing Surface
              Container(
                key: const Key('wax_signature_pad_canvas'),
                height: 210,
                decoration: BoxDecoration(
                  color: paperSurface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: honey.withValues(alpha: 0.55), width: 1.4),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.35),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    _boardSize = Size(
                      constraints.maxWidth,
                      constraints.maxHeight,
                    );
                    return GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onPanStart: (details) {
                        final pt = Offset(
                          details.localPosition.dx
                              .clamp(4.0, constraints.maxWidth - 4.0),
                          details.localPosition.dy
                              .clamp(4.0, constraints.maxHeight - 4.0),
                        );
                        setState(() {
                          _activeStroke = <Offset>[pt, pt];
                          _strokes.add(_activeStroke!);
                        });
                      },
                      onPanUpdate: (details) {
                        final stroke = _activeStroke;
                        if (stroke == null) return;
                        final pt = Offset(
                          details.localPosition.dx
                              .clamp(4.0, constraints.maxWidth - 4.0),
                          details.localPosition.dy
                              .clamp(4.0, constraints.maxHeight - 4.0),
                        );
                        setState(() => stroke.add(pt));
                      },
                      onPanEnd: (_) => _activeStroke = null,
                      child: Stack(
                        children: [
                          // Subtle baseline guide
                          Positioned(
                            left: 24,
                            right: 24,
                            bottom: 48,
                            child: IgnorePointer(
                              child: Container(
                                height: 1,
                                color: const Color(0x337A5C3E),
                              ),
                            ),
                          ),
                          if (!_hasDrawing)
                            const Center(
                              child: IgnorePointer(
                                child: Text(
                                  'Sign here with your finger',
                                  style: TextStyle(
                                    fontFamily: 'WaxLora',
                                    fontFamilyFallback: ['serif'],
                                    fontStyle: FontStyle.italic,
                                    fontSize: 16,
                                    color: Color(0x886E5846),
                                  ),
                                ),
                              ),
                            ),
                          CustomPaint(
                            size: Size.infinite,
                            painter: _LiveSignaturePainter(
                              strokes: _strokes,
                              strokeWidth: _nibWidth,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),

              // Nib Weight + Undo + Clear Row
              Row(
                children: [
                  for (final opt in const [
                    ('Fine', 2.8),
                    ('Medium', 4.2),
                    ('Bold', 6.0),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(opt.$1),
                        selected: (_nibWidth - opt.$2).abs() < 0.2,
                        selectedColor: const Color(0xFF402B1D),
                        backgroundColor: cardBg,
                        side: BorderSide(
                          color: (_nibWidth - opt.$2).abs() < 0.2
                              ? honey
                              : const Color(0xFF493B31),
                        ),
                        labelStyle: TextStyle(
                          fontFamily: 'WaxDMSans',
                          fontSize: 12,
                          color: (_nibWidth - opt.$2).abs() < 0.2 ? honey : soft,
                        ),
                        onSelected: (_) => setState(() => _nibWidth = opt.$2),
                      ),
                    ),
                  const Spacer(),
                  IconButton(
                    key: const Key('signature_undo_button'),
                    tooltip: 'Undo stroke',
                    onPressed: _strokes.isEmpty
                        ? null
                        : () => setState(() => _strokes.removeLast()),
                    icon: const Icon(Icons.undo_rounded),
                    color: cream,
                    disabledColor: soft.withValues(alpha: 0.3),
                  ),
                  IconButton(
                    key: const Key('signature_clear_button'),
                    tooltip: 'Clear board',
                    onPressed: _strokes.isEmpty
                        ? null
                        : () => setState(() => _strokes.clear()),
                    icon: const Icon(Icons.delete_outline_rounded),
                    color: cream,
                    disabledColor: soft.withValues(alpha: 0.3),
                  ),
                ],
              ),

              // Saved Signatures Strip (reuse or delete)
              if (_saved.isNotEmpty) ...[
                const SizedBox(height: 10),
                const Text(
                  'SAVED SIGNS',
                  style: TextStyle(
                    fontFamily: 'WaxDMSans',
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.3,
                    color: honey,
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 64,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _saved.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (_, idx) {
                      final sig = _saved[idx];
                      return InkWell(
                        onTap: () => Navigator.of(context).pop(sig),
                        onLongPress: () => _deleteSaved(sig),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          width: 96,
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: cardBg,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFF493B31)),
                          ),
                          child: Column(
                            children: [
                              Expanded(
                                child: CustomPaint(
                                  size: const Size(76, 34),
                                  painter: _SavedSignPreviewPainter(
                                    strokes: sig.strokes,
                                    color: cream,
                                  ),
                                ),
                              ),
                              Text(
                                sig.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontFamily: 'WaxDMSans',
                                  fontSize: 10.5,
                                  color: soft,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
              const SizedBox(height: 16),

              // Primary Save & Apply CTA
              FilledButton.icon(
                key: const Key('signature_save_apply_button'),
                style: FilledButton.styleFrom(
                  backgroundColor: honey,
                  foregroundColor: ink,
                  disabledBackgroundColor: honey.withValues(alpha: 0.25),
                  disabledForegroundColor: ink.withValues(alpha: 0.45),
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                ),
                onPressed: (!_hasDrawing || _saving) ? null : _saveAndApply,
                icon: const Icon(Icons.draw_rounded, size: 20),
                label: Text(
                  _saving ? 'Saving Sign…' : 'Save & Apply to Stamp',
                  style: const TextStyle(
                    fontFamily: 'WaxDMSans',
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LiveSignaturePainter extends CustomPainter {
  const _LiveSignaturePainter({
    required this.strokes,
    required this.strokeWidth,
  });

  final List<List<Offset>> strokes;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF211711)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;

    for (final stroke in strokes) {
      if (stroke.length < 2) continue;
      final path = Path()..moveTo(stroke.first.dx, stroke.first.dy);
      if (stroke.length == 2) {
        path.lineTo(stroke.last.dx, stroke.last.dy);
      } else {
        for (var i = 1; i < stroke.length - 1; i++) {
          final mid = Offset(
            (stroke[i].dx + stroke[i + 1].dx) * 0.5,
            (stroke[i].dy + stroke[i + 1].dy) * 0.5,
          );
          path.quadraticBezierTo(stroke[i].dx, stroke[i].dy, mid.dx, mid.dy);
        }
        path.lineTo(stroke.last.dx, stroke.last.dy);
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_LiveSignaturePainter oldDelegate) => true;
}

class _SavedSignPreviewPainter extends CustomPainter {
  const _SavedSignPreviewPainter({
    required this.strokes,
    required this.color,
  });

  final List<List<List<double>>> strokes;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    for (final stroke in strokes) {
      if (stroke.length < 2) continue;
      final path = Path()
        ..moveTo(stroke.first[0] * size.width, stroke.first[1] * size.height);
      for (var i = 1; i < stroke.length; i++) {
        path.lineTo(stroke[i][0] * size.width, stroke[i][1] * size.height);
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_SavedSignPreviewPainter old) =>
      old.strokes != strokes || old.color != color;
}
