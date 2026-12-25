import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/routing/navigation_extensions.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/utils/haptics.dart';
import '../../../domain/entities/wax_seal_snapshot.dart';
import '../../../services/security/stamp_service.dart';
import '../../engine/wax_seal_studio_renderer.dart';
import '../../providers/customization_providers.dart';
import '../../widgets/signature_pad_sheet.dart';

/// Tangible **Wax Studio** workshop matching `Wax-Studio-Kit` (`Wax-Studio.jpg`,
/// `Rendering.md`, `IDE-Prompt.md`) plus the user-drawn **Custom Sign** board.
///
/// Features:
/// - Fixed desk & envelope stationery preview (`assets/wax_studio/stationery.webp`)
/// - Live height-field shaded wax seal + authentic Press Seal animation (0–1980 ms)
/// - 5 clean icon tabs: Wax, Shape, Motif (16 vector glyphs + Monogram + Custom Sign),
///   Border (5 contour-specific borders), and Finish (4 finishes + 4 underlays + Patina + Collection)
/// - "Add Custom Sign" button launching a tactile signature drawing board that
///   records, saves persistently, and embosses the user's own signature onto any stamp
/// - Separate "Save Design" (persists default + Forged Collection) and "Press Seal"
///   (interactive preview on a sample entry — never mutates real diary entries)
class WaxSealCarverScreen extends ConsumerStatefulWidget {
  const WaxSealCarverScreen({super.key});

  @override
  ConsumerState<WaxSealCarverScreen> createState() =>
      _WaxSealCarverScreenState();
}

class _WaxSealCarverScreenState extends ConsumerState<WaxSealCarverScreen>
    with SingleTickerProviderStateMixin {
  static const Color _bgTop = Color(0xFF261B15);
  static const Color _bgMid = Color(0xFF1D1613);
  static const Color _bgBottom = Color(0xFF17120F);
  static const Color _cream = Color(0xFFFFF1D8);
  static const Color _honey = Color(0xFFEFC587);
  static const Color _soft = Color(0xFFCCBBA6);
  static const Color _ink = Color(0xFF211711);
  static const Color _chipFill = Color(0xFF2A211C);
  static const Color _chipActiveFill = Color(0xFF402B1D);
  static const Color _chipBorder = Color(0xFF493B31);
  static const Color _chipActiveBorder = Color(0xFFDBAF74);

  static const List<({String name, String short, Color color})> _waxColors = [
    (name: 'Crimson', short: 'Crimson', color: Color(0xFF8B2519)),
    (name: 'Forest Green', short: 'Forest', color: Color(0xFF2D5A1E)),
    (name: 'Royal Purple', short: 'Purple', color: Color(0xFF5A1E6E)),
    (name: 'Midnight Blue', short: 'Midnight', color: Color(0xFF1E3A6E)),
    (name: 'Antique Gold', short: 'Gold', color: Color(0xFF8B7328)),
    (name: 'Obsidian Black', short: 'Onyx', color: Color(0xFF2A2A2A)),
    (name: 'Copper Rose', short: 'Rose', color: Color(0xFFA45A49)),
    (name: 'Emerald Jade', short: 'Jade', color: Color(0xFF14532D)),
    (name: 'Pearl Ivory', short: 'Ivory', color: Color(0xFFD6CFC2)),
  ];

  static const List<({String id, String label})> _shapes = [
    (id: 'circle', label: 'Circle'),
    (id: 'oval', label: 'Oval'),
    (id: 'shield', label: 'Shield'),
    (id: 'octagon', label: 'Octagon'),
    (id: 'heart', label: 'Heart'),
  ];

  static const List<({String id, String label})> _borders = [
    (id: 'ropeTwist', label: 'Rope twist'),
    (id: 'laurelWreath', label: 'Laurel'),
    (id: 'greekKey', label: 'Greek key'),
    (id: 'plainBead', label: 'Beaded'),
    (id: 'doubleRing', label: 'Double ring'),
  ];

  static const List<({String id, String label})> _dustings = [
    (id: 'none', label: 'Natural'),
    (id: 'goldLeaf', label: 'Gold leaf'),
    (id: 'antiqueSilver', label: 'Silver dust'),
    (id: 'roseBronze', label: 'Rose bronze'),
  ];

  static const List<({String id, String label})> _underlays = [
    (id: 'none', label: 'None'),
    (id: 'satinRibbon', label: 'Silk ribbon'),
    (id: 'pressedLavender', label: 'Lavender'),
    (id: 'vintageTwine', label: 'Twine'),
  ];

  static const List<({String id, String label})> _motifs = [
    (id: 'quillInk', label: 'Quill & Ink'),
    (id: 'initials', label: 'Edit initials'),
    (id: 'customSignature', label: 'Custom Sign'),
    (id: 'botanicalBranch', label: 'Olive sprig'),
    (id: 'crescentStar', label: 'Crescent & Star'),
    (id: 'royalCrown', label: 'Royal crown'),
    (id: 'compass', label: 'Compass rose'),
    (id: 'laurelWreath', label: 'Laurel wreath'),
    (id: 'geometricPattern', label: 'Rosette'),
    (id: 'roseBlossom', label: 'Vintage rose'),
    (id: 'skeletonKey', label: 'Secret key'),
    (id: 'wiseOwl', label: 'Midnight owl'),
    (id: 'monarchButterfly', label: 'Butterfly'),
    (id: 'treeOfLife', label: 'Tree of life'),
    (id: 'zodiacAries', label: 'Aries'),
    (id: 'zodiacTaurus', label: 'Taurus'),
    (id: 'zodiacGemini', label: 'Gemini'),
    (id: 'zodiacCancer', label: 'Cancer'),
  ];

  late final AnimationController _pressController;
  WaxSealSnapshot _design = WaxSealSnapshot.defaultDesign;
  int _activeTab = 0; // 0=Wax, 1=Shape, 2=Motif, 3=Border, 4=Finish
  int _motifPage = 0; // 0..2 (6 per page = 18 total)
  bool _showingSealedSample = false;
  bool _pressing = false;
  bool _hapticFiredForPress = false;
  bool _savingDesign = false;
  bool _exportingPng = false;
  ui.Image? _liquidPoolImage;

  List<WaxSealSnapshot> _savedCollection = [];
  List<SavedCustomSignature> _savedSignatures = [];

  @override
  void initState() {
    super.initState();
    _pressController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1980),
    )
      ..addListener(_onPressTick)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) {
          setState(() {
            _pressing = false;
            _showingSealedSample = true;
          });
        }
      });
    _loadSavedState();
  }

  @override
  void dispose() {
    _pressController.removeListener(_onPressTick);
    _pressController.dispose();
    super.dispose();
  }

  void _onPressTick() {
    final ms = _pressController.value * 1980.0;
    if (!_hapticFiredForPress && ms >= 655.0) {
      _hapticFiredForPress = true;
      AppHaptics.mediumImpact();
    }
  }

  Future<void> _loadSavedState() async {
    final def = await StampService.instance.getDefaultSeal();
    final saved = await StampService.instance.getSavedSeals();
    final sigs = await StampService.instance.getSavedSignatures();
    if (!mounted) return;
    setState(() {
      if (def != null) {
        _design = WaxSealSnapshot.fromJson(def);
        final mIdx = _motifs.indexWhere((m) => m.id == _design.motif);
        if (mIdx >= 0) _motifPage = mIdx ~/ 6;
      }
      _savedCollection = saved.map(WaxSealSnapshot.fromJson).toList();
      _savedSignatures = sigs;
    });
  }

  Future<void> _saveCurrentDesign() async {
    if (_savingDesign) return;
    setState(() => _savingDesign = true);
    try {
      await StampService.instance.saveDefaultSeal(_design.toJson());
      final saved = await StampService.instance.getSavedSeals();
      AppHaptics.mediumImpact();
      if (!mounted) return;
      setState(() {
        _savedCollection = saved.map(WaxSealSnapshot.fromJson).toList();
        _savingDesign = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Wax seal design saved as your active signature stamp.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _savingDesign = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not save seal design: $e'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _startPressPreview() async {
    if (_pressing) return;
    final custom = ref.read(appCustomizationsProvider);
    final disableMotion =
        MediaQuery.disableAnimationsOf(context) || custom.effectiveLiteMode;

    if (disableMotion) {
      AppHaptics.lightImpact();
      setState(() => _showingSealedSample = true);
      return;
    }

    // Front-load pool & final seal frames before animating (`Rendering.md`).
    final pool = await WaxStudioRenderer.instance.renderLiquidPool(_design);
    await WaxStudioRenderer.instance.renderSeal(_design, rasterSize: 320);
    if (!mounted) return;
    setState(() {
      _liquidPoolImage = pool;
      _pressing = true;
      _hapticFiredForPress = false;
    });
    _pressController.forward(from: 0.0);
  }

  Future<void> _exportTransparentPng() async {
    if (_exportingPng) return;
    setState(() => _exportingPng = true);
    try {
      final bytes = await WaxStudioRenderer.instance.exportSealPngBytes(
        _design,
        size: 512,
      );
      if (bytes == null) {
        throw StateError('Renderer could not generate PNG.');
      }
      final dir = await getTemporaryDirectory();
      final out = File(
        '${dir.path}/wax_seal_${_design.shape}_${_design.motif}.png',
      );
      await out.writeAsBytes(bytes, flush: true);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(out.path, mimeType: 'image/png')],
          text: 'Wax seal created in ${AppConstants.appName}',
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not export PNG: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _exportingPng = false);
    }
  }

  void _resetSampleDesign() {
    AppHaptics.selection();
    setState(() {
      _design = WaxSealSnapshot.defaultDesign;
      _activeTab = 0;
      _motifPage = 0;
      _showingSealedSample = false;
    });
  }

  Future<void> _openInitialsDialog() async {
    final controller = TextEditingController(text: _design.initialsText);
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF2B211B),
        title: const Text(
          'Edit Monogram Initials',
          style: TextStyle(
            fontFamily: 'WaxLora',
            fontFamilyFallback: ['serif'],
            color: _cream,
          ),
        ),
        content: TextField(
          key: const Key('wax_initials_input'),
          controller: controller,
          autofocus: true,
          maxLength: 3,
          textCapitalization: TextCapitalization.characters,
          style: const TextStyle(
            fontFamily: 'WaxLora',
            fontFamilyFallback: ['serif'],
            color: _cream,
            fontSize: 22,
            letterSpacing: 4,
            fontWeight: FontWeight.bold,
          ),
          decoration: const InputDecoration(
            hintText: 'Up to 3 letters',
            hintStyle: TextStyle(color: _soft, fontSize: 14, letterSpacing: 0),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: _soft)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: _honey,
              foregroundColor: _ink,
            ),
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Apply'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (result != null && result.isNotEmpty && mounted) {
      setState(() {
        _design = _design.copyWith(
          motif: 'initials',
          initialsText: result,
        );
      });
    }
  }

  Future<void> _openSignatureBoard() async {
    final chosen = await showWaxSignaturePadSheet(
      context,
      savedSignatures: _savedSignatures,
      initialStrokes: _design.motif == 'customSignature'
          ? _design.customSignatureStrokes
          : const [],
    );
    if (!mounted) return;
    final refreshed = await StampService.instance.getSavedSignatures();
    if (!mounted) return;
    setState(() {
      _savedSignatures = refreshed;
      if (chosen != null && !chosen.isEmpty) {
        _design = _design.copyWith(
          motif: 'customSignature',
          customSignatureStrokes: chosen.strokes,
          customSignatureId: chosen.id,
        );
      }
    });
  }

  double _ease(double x) {
    final t = x.clamp(0.0, 1.0);
    return t * t * (3.0 - 2.0 * t);
  }

  @override
  Widget build(BuildContext context) {
    final custom = ref.watch(appCustomizationsProvider);
    final liteMode = custom.effectiveLiteMode;
    final screenH = MediaQuery.sizeOf(context).height;
    final heroHeight = (screenH * 0.29).clamp(180.0, 250.0);

    return Scaffold(
      key: const Key('wax_studio_screen'),
      backgroundColor: _bgMid,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_bgTop, _bgMid, _bgBottom],
          ),
        ),
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ── Top Bar ─────────────────────────────────────────────
              _buildHeader(),

              if (_showingSealedSample)
                Expanded(child: _buildSealedSampleView(liteMode))
              else ...[
                // ── Fixed Desk & Envelope Stationery Preview ──────────
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                  child: _buildDeskPreview(heroHeight, liteMode),
                ),
                const SizedBox(height: 10),

                // ── 5-Tab Bar (Wax, Shape, Motif, Border, Finish) ─────
                _buildTabBar(),

                // ── Scrollable Controls Area ──────────────────────────
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
                    child: _buildActiveTabPanel(liteMode),
                  ),
                ),

                // ── Bottom Action Bar (Save Design + Press Seal) ──────
                _buildBottomActions(),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 6),
      child: Row(
        children: [
          IconButton(
            key: const Key('wax_studio_back_button'),
            tooltip: _showingSealedSample ? 'Back to studio' : 'Back',
            onPressed: _showingSealedSample
                ? () => setState(() => _showingSealedSample = false)
                : () => context.safePop(),
            icon: const Icon(Icons.arrow_back_rounded, color: _cream),
          ),
          Expanded(
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(width: 16, height: 0.9, color: const Color(0xFF866749)),
                    const SizedBox(width: 8),
                    Text(
                      AppConstants.appName.toUpperCase(),
                      style: const TextStyle(
                        fontFamily: 'WaxDMSans',
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 2.3,
                        color: _honey,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(width: 16, height: 0.9, color: const Color(0xFF866749)),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  _showingSealedSample ? 'Sealed entry' : 'Wax Studio',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'WaxLora',
                    fontFamilyFallback: ['serif'],
                    fontSize: 23,
                    color: _cream,
                  ),
                ),
              ],
            ),
          ),
          if (!_showingSealedSample)
            IconButton(
              key: const Key('wax_studio_reset_button'),
              tooltip: 'Reset design',
              onPressed: _pressing ? null : _resetSampleDesign,
              icon: const Icon(Icons.refresh_rounded, color: _cream, size: 21),
            ),
          IconButton(
            key: const Key('wax_studio_export_button'),
            tooltip: 'Save transparent seal as PNG',
            onPressed: (_pressing || _exportingPng) ? null : _exportTransparentPng,
            icon: _exportingPng
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: _honey,
                    ),
                  )
                : const Icon(Icons.download_rounded, color: _cream, size: 22),
          ),
        ],
      ),
    );
  }

  Widget _buildDeskPreview(double height, bool liteMode) {
    final sealDiameter = (height * 0.72).clamp(132.0, 184.0);
    return Container(
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0x43FFDDA8)),
        color: const Color(0xFFB0895A),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/wax_studio/stationery.webp',
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => Container(
              color: const Color(0xFF8C6B4A),
            ),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                radius: 0.9,
                colors: [
                  Color(0x00231400),
                  Color(0x06301302),
                  Color(0x40371803),
                ],
              ),
            ),
          ),
          Center(
            child: AnimatedBuilder(
              animation: _pressController,
              builder: (context, _) {
                if (!_pressing) {
                  return WaxSealVisual(
                    key: const Key('wax_studio_hero_seal'),
                    snapshot: _design,
                    size: sealDiameter,
                    liteMode: liteMode,
                    rasterSize: 320,
                  );
                }

                final t = _pressController.value * 1980.0;
                final down = _ease((t - 135.0) / 520.0);
                final up = _ease((t - 997.0) / 480.0);
                final air = (1.0 - down + up).clamp(0.0, 1.0);
                final squeeze = _ease((t - 572.0) / 150.0);
                final stay = 1.0 - _ease((t - 1000.0) / 160.0);
                final scaleR = 0.889 + 0.111 * squeeze + 0.010 * squeeze * stay;
                final revealAlpha = t >= 764.0
                    ? 1.0
                    : (t > 596.0 ? _ease((t - 596.0) / 168.0) : 0.0);
                final poolAlpha = t < 145.0 ? _ease(t / 140.0) : 1.0;

                return Stack(
                  alignment: Alignment.center,
                  clipBehavior: Clip.none,
                  children: [
                    if (t < 764.0 && _liquidPoolImage != null)
                      Opacity(
                        opacity: poolAlpha,
                        child: Transform.scale(
                          scale: scaleR,
                          child: SizedBox(
                            width: sealDiameter,
                            height: sealDiameter,
                            child: RawImage(image: _liquidPoolImage),
                          ),
                        ),
                      ),
                    if (revealAlpha > 0.0)
                      Opacity(
                        opacity: revealAlpha,
                        child: Transform.scale(
                          scale: scaleR,
                          child: WaxSealVisual(
                            snapshot: _design,
                            size: sealDiameter,
                            liteMode: liteMode,
                            rasterSize: 320,
                          ),
                        ),
                      ),
                    if (air < 0.995)
                      Transform.translate(
                        offset: Offset(
                          air * 20.0,
                          -220.0 * air + 3.0 * stay * squeeze,
                        ),
                        child: Transform.scale(
                          scale: 1.0 + 0.22 * air,
                          child: CustomPaint(
                            size: Size(sealDiameter, sealDiameter),
                            painter: WaxBrassStampPainter(
                              shape: _design.shape,
                              air: air,
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabBar() {
    const tabs = [
      (label: 'Wax', icon: Icons.water_drop_outlined),
      (label: 'Shape', icon: Icons.hexagon_outlined),
      (label: 'Motif', icon: Icons.history_edu_outlined),
      (label: 'Border', icon: Icons.radio_button_unchecked_rounded),
      (label: 'Finish', icon: Icons.auto_awesome_outlined),
    ];

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            children: [
              for (var i = 0; i < tabs.length; i++)
                Expanded(
                  child: InkWell(
                    key: Key('wax_tab_${tabs[i].label.toLowerCase()}'),
                    onTap: _pressing
                        ? null
                        : () {
                            AppHaptics.selection();
                            setState(() => _activeTab = i);
                          },
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            tabs[i].icon,
                            size: 21,
                            color: _activeTab == i ? _honey : _soft,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            tabs[i].label,
                            style: TextStyle(
                              fontFamily: 'WaxDMSans',
                              fontSize: 12,
                              fontWeight: _activeTab == i
                                  ? FontWeight.w700
                                  : FontWeight.w400,
                              color: _activeTab == i ? _honey : _soft,
                            ),
                          ),
                          const SizedBox(height: 6),
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            height: 2.5,
                            width: _activeTab == i ? 42 : 0,
                            decoration: BoxDecoration(
                              color: _honey,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Container(
          height: 1,
          margin: const EdgeInsets.symmetric(horizontal: 16),
          color: const Color(0xFF4A3A2E),
        ),
      ],
    );
  }

  Widget _buildActiveTabPanel(bool liteMode) {
    return switch (_activeTab) {
      0 => _buildWaxColorPanel(),
      1 => _buildShapePanel(),
      2 => _buildMotifPanel(),
      3 => _buildBorderPanel(),
      _ => _buildFinishPanel(liteMode),
    };
  }

  Widget _sectionHeading(String left, {String? right, Widget? trailing}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        children: [
          Expanded(
            child: Text(
              left,
              style: const TextStyle(
                fontFamily: 'WaxLora',
                fontFamilyFallback: ['serif'],
                fontSize: 19,
                color: _cream,
              ),
            ),
          ),
          if (trailing != null)
            trailing
          else if (right != null)
            Text(
              right,
              style: const TextStyle(
                fontFamily: 'WaxLora',
                fontFamilyFallback: ['serif'],
                fontStyle: FontStyle.italic,
                fontSize: 14.5,
                color: _honey,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildWaxColorPanel() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionHeading('Wax colour', right: _design.waxColorName),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 18,
          runSpacing: 16,
          children: [
            for (final c in _waxColors)
              _WaxDropButton(
                label: c.short,
                fullName: c.name,
                color: c.color,
                selected: _design.waxColorName == c.name,
                onTap: () {
                  AppHaptics.selection();
                  setState(() => _design = _design.copyWith(waxColorName: c.name));
                },
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildShapePanel() {
    final activeLabel = _shapes
        .firstWhere((s) => s.id == _design.shape, orElse: () => _shapes.first)
        .label;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionHeading('Seal shape', right: activeLabel),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final s in _shapes)
              _StudioOptionCard(
                key: Key('wax_shape_${s.id}'),
                width: 104,
                height: 82,
                selected: _design.shape == s.id,
                label: s.label,
                onTap: () {
                  AppHaptics.selection();
                  setState(() => _design = _design.copyWith(shape: s.id));
                },
                icon: CustomPaint(
                  size: const Size(38, 38),
                  painter: WaxShapeThumbPainter(
                    shapeId: s.id,
                    color: _design.shape == s.id ? _honey : _soft,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildMotifPanel() {
    final pageItems = _motifs.skip(_motifPage * 6).take(6).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionHeading(
          'Impression',
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                key: const Key('wax_motif_prev_page'),
                tooltip: 'Previous six motifs',
                visualDensity: VisualDensity.compact,
                onPressed: _motifPage > 0
                    ? () => setState(() => _motifPage--)
                    : null,
                icon: Icon(
                  Icons.chevron_left_rounded,
                  color: _motifPage > 0 ? _honey : const Color(0xFF88725C),
                ),
              ),
              Text(
                '${_motifPage + 1} / 3',
                style: const TextStyle(
                  fontFamily: 'WaxDMSans',
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5,
                  color: _soft,
                ),
              ),
              IconButton(
                key: const Key('wax_motif_next_page'),
                tooltip: 'Next six motifs',
                visualDensity: VisualDensity.compact,
                onPressed: _motifPage < 2
                    ? () => setState(() => _motifPage++)
                    : null,
                icon: Icon(
                  Icons.chevron_right_rounded,
                  color: _motifPage < 2 ? _honey : const Color(0xFF88725C),
                ),
              ),
            ],
          ),
        ),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final m in pageItems)
              _StudioOptionCard(
                key: Key('wax_motif_${m.id}'),
                width: 104,
                height: 82,
                selected: _design.motif == m.id,
                label: m.label,
                onTap: () {
                  AppHaptics.selection();
                  if (m.id == 'initials') {
                    _openInitialsDialog();
                  } else if (m.id == 'customSignature') {
                    _openSignatureBoard();
                  } else {
                    setState(() => _design = _design.copyWith(motif: m.id));
                  }
                },
                icon: CustomPaint(
                  size: const Size(38, 38),
                  painter: WaxMotifThumbPainter(
                    motifId: m.id,
                    color: _design.motif == m.id ? _honey : _cream,
                    initialsText: _design.initialsText,
                    customSignatureStrokes: m.id == 'customSignature'
                        ? _design.customSignatureStrokes
                        : const [],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),

        // Dedicated Custom Signature Action Button (always accessible from Motif tab!)
        OutlinedButton.icon(
          key: const Key('wax_add_custom_sign_button'),
          style: OutlinedButton.styleFrom(
            foregroundColor: _honey,
            backgroundColor: _chipFill,
            side: const BorderSide(color: _chipActiveBorder, width: 1.2),
            padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          onPressed: _openSignatureBoard,
          icon: const Icon(Icons.draw_rounded, size: 20),
          label: Text(
            _design.motif == 'customSignature' && _design.hasCustomSignature
                ? 'Edit Custom Sign on Stamp'
                : 'Add Custom Sign on Stamp',
            style: const TextStyle(
              fontFamily: 'WaxDMSans',
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),

        if (_savedSignatures.isNotEmpty) ...[
          const SizedBox(height: 12),
          const Text(
            'YOUR SAVED SIGNS',
            style: TextStyle(
              fontFamily: 'WaxDMSans',
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.2,
              color: _honey,
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 54,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _savedSignatures.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, idx) {
                final sig = _savedSignatures[idx];
                final active = _design.motif == 'customSignature' &&
                    _design.customSignatureId == sig.id;
                return InkWell(
                  onTap: () {
                    AppHaptics.selection();
                    setState(() {
                      _design = _design.copyWith(
                        motif: 'customSignature',
                        customSignatureStrokes: sig.strokes,
                        customSignatureId: sig.id,
                      );
                    });
                  },
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: active ? _chipActiveFill : _chipFill,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: active ? _chipActiveBorder : _chipBorder,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CustomPaint(
                          size: const Size(30, 30),
                          painter: WaxMotifThumbPainter(
                            motifId: 'customSignature',
                            color: active ? _honey : _cream,
                            customSignatureStrokes: sig.strokes,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          sig.name,
                          style: TextStyle(
                            fontFamily: 'WaxDMSans',
                            fontSize: 12,
                            fontWeight:
                                active ? FontWeight.w700 : FontWeight.w400,
                            color: active ? _cream : _soft,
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
      ],
    );
  }

  Widget _buildBorderPanel() {
    final activeLabel = _borders
        .firstWhere((b) => b.id == _design.border, orElse: () => _borders.first)
        .label;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionHeading('Engraved border', right: activeLabel),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final b in _borders)
              _StudioOptionCard(
                key: Key('wax_border_${b.id}'),
                width: 104,
                height: 82,
                selected: _design.border == b.id,
                label: b.label,
                onTap: () {
                  AppHaptics.selection();
                  setState(() => _design = _design.copyWith(border: b.id));
                },
                icon: CustomPaint(
                  size: const Size(38, 38),
                  painter: WaxBorderThumbPainter(
                    borderName: b.id,
                    color: _design.border == b.id ? _honey : _soft,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildFinishPanel(bool liteMode) {
    final activeDustLabel = _dustings
        .firstWhere((d) => d.id == _design.dusting, orElse: () => _dustings.first)
        .label;
    final activeUnderlayLabel = _underlays
        .firstWhere(
          (u) => u.id == _design.underlay,
          orElse: () => _underlays.first,
        )
        .label;
    final activeWaxColor = _waxColors
        .firstWhere(
          (c) => c.name == _design.waxColorName,
          orElse: () => _waxColors.first,
        )
        .color;
    final finishDotColors = <String, Color>{
      'none': activeWaxColor,
      'goldLeaf': const Color(0xFFDBB35B),
      'antiqueSilver': const Color(0xFFC2C6CD),
      'roseBronze': const Color(0xFFC58768),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionHeading('Surface finish', right: activeDustLabel),
        Row(
          children: [
            for (var i = 0; i < _dustings.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: _StudioOptionCard(
                  key: Key('wax_finish_${_dustings[i].id}'),
                  height: 68,
                  selected: _design.dusting == _dustings[i].id,
                  label: _dustings[i].label,
                  onTap: () {
                    AppHaptics.selection();
                    setState(
                      () => _design = _design.copyWith(dusting: _dustings[i].id),
                    );
                  },
                  icon: Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        center: const Alignment(-0.35, -0.35),
                        colors: [
                          Colors.white.withValues(alpha: 0.65),
                          finishDotColors[_dustings[i].id]!,
                          Colors.black.withValues(alpha: 0.45),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 16),

        _sectionHeading('Underlay', right: activeUnderlayLabel),
        Row(
          children: [
            for (var i = 0; i < _underlays.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: _StudioOptionCard(
                  key: Key('wax_underlay_${_underlays[i].id}'),
                  height: 54,
                  selected: _design.underlay == _underlays[i].id,
                  label: _underlays[i].label,
                  onTap: () {
                    AppHaptics.selection();
                    setState(
                      () => _design = _design.copyWith(underlay: _underlays[i].id),
                    );
                  },
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 16),

        // Antique Patina Slider
        Row(
          children: [
            const Expanded(
              child: Text(
                'Antique patina',
                style: TextStyle(
                  fontFamily: 'WaxLora',
                  fontFamilyFallback: ['serif'],
                  fontSize: 16,
                  color: _cream,
                ),
              ),
            ),
            Text(
              '${(_design.patinaIntensity * 100).round()}%',
              style: const TextStyle(
                fontFamily: 'WaxDMSans',
                fontWeight: FontWeight.w700,
                color: _honey,
              ),
            ),
          ],
        ),
        Slider(
          key: const Key('wax_patina_slider'),
          value: _design.patinaIntensity,
          min: 0.0,
          max: 1.0,
          activeColor: _honey,
          inactiveColor: _chipBorder,
          onChanged: (v) =>
              setState(() => _design = _design.copyWith(patinaIntensity: v)),
        ),

        if (_savedCollection.isNotEmpty) ...[
          const SizedBox(height: 10),
          const Text(
            'FORGED COLLECTION',
            style: TextStyle(
              fontFamily: 'WaxDMSans',
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.2,
              color: _honey,
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 76,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _savedCollection.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (_, idx) {
                final item = _savedCollection[idx];
                return InkWell(
                  onTap: () {
                    AppHaptics.selection();
                    setState(() => _design = item);
                  },
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    width: 72,
                    height: 72,
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: _chipFill,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: item == _design ? _chipActiveBorder : _chipBorder,
                      ),
                    ),
                    child: Center(
                      child: WaxSealVisual(
                        snapshot: item,
                        size: 56,
                        showUnderlay: false,
                        liteMode: liteMode,
                        rasterSize: 128,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildBottomActions() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 6, 18, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                flex: 5,
                child: OutlinedButton.icon(
                  key: const Key('wax_studio_save_design_button'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _cream,
                    backgroundColor: _chipFill,
                    side: const BorderSide(color: _chipActiveBorder),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                  ),
                  onPressed: (_pressing || _savingDesign)
                      ? null
                      : _saveCurrentDesign,
                  icon: const Icon(Icons.bookmark_added_outlined, size: 19),
                  label: Text(
                    _savingDesign ? 'Saving…' : 'Save design',
                    style: const TextStyle(
                      fontFamily: 'WaxDMSans',
                      fontWeight: FontWeight.w700,
                      fontSize: 14.5,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 6,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [
                        Color(0xFFE6B676),
                        Color(0xFFF9DCA1),
                        Color(0xFFECCA91),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(color: const Color(0xFFFFEBBC), width: 0.8),
                  ),
                  child: FilledButton.icon(
                    key: const Key('wax_studio_press_seal_button'),
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      foregroundColor: _ink,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                    onPressed: _pressing ? null : _startPressPreview,
                    icon: const Icon(Icons.verified_outlined, size: 19),
                    label: Text(
                      _pressing ? 'Pressing…' : 'Press seal',
                      style: const TextStyle(
                        fontFamily: 'WaxDMSans',
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Preview on a sample diary page',
            style: TextStyle(
              fontFamily: 'WaxDMSans',
              fontSize: 11.5,
              color: _soft,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSealedSampleView(bool liteMode) {
    final sampleNow = DateTime.now();
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 26),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFF33261F),
                  Color(0xFF2B211B),
                  Color(0xFF251D18),
                ],
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFF574433)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      DiaryDateFormat.shortDate(sampleNow).toUpperCase(),
                      style: const TextStyle(
                        fontFamily: 'WaxDMSans',
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.8,
                        color: _honey,
                      ),
                    ),
                    const Spacer(),
                    const Icon(Icons.lock_outline_rounded, size: 14, color: _honey),
                    const SizedBox(width: 5),
                    const Text(
                      'Read-only',
                      style: TextStyle(
                        fontFamily: 'WaxDMSans',
                        fontSize: 12,
                        color: _honey,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                const Text(
                  'A quiet evening',
                  style: TextStyle(
                    fontFamily: 'WaxLora',
                    fontFamilyFallback: ['serif'],
                    fontSize: 26,
                    color: _cream,
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'The rain stopped just before sunset.\n'
                  'I left my tea on the windowsill and watched the last few drops slide down the glass.\n\n'
                  'For once, I let the whole evening go by without checking the time.',
                  style: TextStyle(
                    fontFamily: 'WaxLora',
                    fontFamilyFallback: ['serif'],
                    fontSize: 15.5,
                    height: 1.7,
                    color: Color(0xFFF0DECA),
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: Container(height: 1, color: const Color(0xFF80603F)),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: WaxSealVisual(
                        snapshot: _design,
                        size: 132,
                        liteMode: liteMode,
                        rasterSize: 280,
                      ),
                    ),
                    Expanded(
                      child: Container(height: 1, color: const Color(0xFF80603F)),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Center(
                  child: Text(
                    'Sealed on ${DiaryDateFormat.shortDate(sampleNow)} at ${DiaryDateFormat.time(sampleNow)}',
                    style: const TextStyle(
                      fontFamily: 'WaxLora',
                      fontFamilyFallback: ['serif'],
                      fontStyle: FontStyle.italic,
                      fontSize: 13,
                      color: Color(0xFFE5C69D),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFE6B676), Color(0xFFF9DCA1), Color(0xFFECCA91)],
              ),
              borderRadius: BorderRadius.circular(15),
            ),
            child: FilledButton.icon(
              key: const Key('wax_studio_back_to_studio_button'),
              style: FilledButton.styleFrom(
                backgroundColor: Colors.transparent,
                shadowColor: Colors.transparent,
                foregroundColor: _ink,
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15),
                ),
              ),
              onPressed: () => setState(() => _showingSealedSample = false),
              icon: const Icon(Icons.arrow_back_rounded, size: 19),
              label: const Text(
                'Back to studio',
                style: TextStyle(
                  fontFamily: 'WaxDMSans',
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'This preview uses a sample entry',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'WaxDMSans',
              fontSize: 11.5,
              color: _soft,
            ),
          ),
        ],
      ),
    );
  }
}

class _WaxDropButton extends StatelessWidget {
  const _WaxDropButton({
    required this.label,
    required this.fullName,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String fullName;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isIvory = fullName == 'Pearl Ivory';
    return Semantics(
      button: true,
      selected: selected,
      label: fullName,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(28),
        child: SizedBox(
          width: 56,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 48,
                height: 48,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: selected
                      ? Border.all(color: const Color(0xFFEFC587), width: 2.2)
                      : null,
                ),
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color,
                    gradient: RadialGradient(
                      center: const Alignment(-0.35, -0.45),
                      radius: 0.95,
                      colors: [
                        Color.lerp(color, const Color(0xFFFFF4DC), 0.42)!,
                        color,
                        Color.lerp(color, Colors.black, 0.45)!,
                      ],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.55),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: selected
                      ? Icon(
                          Icons.check_rounded,
                          size: 20,
                          color: isIvory
                              ? const Color(0xFF211711)
                              : const Color(0xFFFFF9EE),
                        )
                      : null,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'WaxDMSans',
                  fontSize: 11.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                  color: selected
                      ? const Color(0xFFEFC587)
                      : const Color(0xFFCCBBA6),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StudioOptionCard extends StatelessWidget {
  const _StudioOptionCard({
    super.key,
    this.width,
    required this.height,
    required this.selected,
    required this.label,
    required this.onTap,
    this.icon,
  });

  final double? width;
  final double height;
  final bool selected;
  final String label;
  final VoidCallback onTap;
  final Widget? icon;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(13),
        child: Container(
          width: width,
          height: height,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFF402B1D) : const Color(0xFF2A211C),
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color:
                  selected ? const Color(0xFFDBAF74) : const Color(0xFF493B31),
              width: selected ? 1.4 : 1.0,
            ),
          ),
          child: Stack(
            children: [
              if (selected)
                const Positioned(
                  top: 0,
                  right: 0,
                  child: CircleAvatar(
                    radius: 6.5,
                    backgroundColor: Color(0xFFEFC587),
                    child: Icon(
                      Icons.check_rounded,
                      size: 9,
                      color: Color(0xFF211711),
                    ),
                  ),
                ),
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icon != null) ...[
                      icon!,
                      const SizedBox(height: 5),
                    ],
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'WaxDMSans',
                        fontSize: 11.5,
                        fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                        color: selected
                            ? const Color(0xFFFFF1D8)
                            : const Color(0xFFCCBBA6),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
