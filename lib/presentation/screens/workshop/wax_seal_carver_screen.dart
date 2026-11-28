import 'package:flutter/material.dart';
import '../../../core/routing/navigation_extensions.dart';
import '../../../services/security/stamp_service.dart';
import '../../engine/candlelight_engine.dart';
import '../../engine/wax_seal_3d_painter.dart';

/// Screen allowing the writer to customize, carve, and forge a signature 3D wax seal
/// with custom colors, motifs, borders, metallic dusting, underlays, and initials.
class WaxSealCarverScreen extends StatefulWidget {
  const WaxSealCarverScreen({super.key});

  @override
  State<WaxSealCarverScreen> createState() => _WaxSealCarverScreenState();
}

class _WaxSealCarverScreenState extends State<WaxSealCarverScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _sealAnimController;
  WaxColor _selectedWaxColor = WaxColor.crimson;
  SealShape _selectedShape = SealShape.circle;
  SealMotif _selectedMotif = SealMotif.quillInk;
  SealBorder _selectedBorder = SealBorder.ropeTwist;
  WaxDusting _selectedDusting = WaxDusting.none;
  SealUnderlay _selectedUnderlay = SealUnderlay.none;
  double _patinaIntensity = 0.0;
  String _customInitials = 'DD';
  List<SealDesign> _savedCollection = [];

  @override
  void initState() {
    super.initState();
    _sealAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..forward();
    _loadSavedSeals();
  }

  Future<void> _loadSavedSeals() async {
    final def = await StampService.instance.getDefaultSeal();
    final saved = await StampService.instance.getSavedSeals();
    if (!mounted) return;
    setState(() {
      if (def != null) {
        final d = SealDesign.fromJson(def);
        _selectedWaxColor = d.waxColor;
        _selectedShape = d.shape;
        _selectedMotif = d.motif;
        _selectedBorder = d.border;
        _selectedDusting = d.dusting;
        _selectedUnderlay = d.underlay;
        _patinaIntensity = d.patinaIntensity;
        _customInitials = d.initialsText;
      }
      _savedCollection = saved.map(SealDesign.fromJson).toList();
    });
  }

  @override
  void dispose() {
    _sealAnimController.dispose();
    super.dispose();
  }

  void _triggerStampAnimation() {
    _sealAnimController.forward(from: 0.0);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final currentDesign = SealDesign(
      shape: _selectedShape,
      border: _selectedBorder,
      motif: _selectedMotif,
      waxColor: _selectedWaxColor,
      initialsText: _customInitials,
      dusting: _selectedDusting,
      underlay: _selectedUnderlay,
      patinaIntensity: _patinaIntensity,
    );

    final chipBg = isDark ? const Color(0xFF292524) : theme.cardColor;
    final chipSelectedBg = isDark ? const Color(0xFF78350F) : const Color(0xFFD4AF37);
    final headerColor = isDark ? const Color(0xFFD4AF37) : const Color(0xFFB45309);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const AppBackButton(),
        title: const Text('🕯️ Wax Seal Carver Workshop'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Color(0xFFD4AF37)),
            tooltip: 'Re-sheen',
            onPressed: _triggerStampAnimation,
          ),
        ],
      ),
      body: CandlelightOverlay(
        config: AtmosphereConfig.presets[0],
        enabled: isDark,
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 3D Preview Canvas
                Center(
                  child: AnimatedBuilder(
                    animation: _sealAnimController,
                    builder: (context, child) {
                      return CustomPaint(
                        size: const Size(190, 190),
                        painter: WaxSeal3DPainter(
                          design: currentDesign,
                          sheenPhase: _sealAnimController.value,
                          size: 190.0,
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 24),

                // Wax Color Picker
                Text(
                  'PIGMENT WAX COLOR',
                  style: TextStyle(
                    color: headerColor,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  alignment: WrapAlignment.center,
                  children: WaxColor.all.map((color) {
                    final isSelected = color == _selectedWaxColor;
                    return GestureDetector(
                      onTap: () {
                        setState(() => _selectedWaxColor = color);
                        _triggerStampAnimation();
                      },
                      child: Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: color.primary,
                          border: Border.all(
                            color: isSelected
                                ? (isDark ? const Color(0xFFFFF8E7) : Colors.black87)
                                : (isDark ? const Color(0xFF44403C) : Colors.black12),
                            width: isSelected ? 3 : 1.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: color.primary.withValues(alpha: 0.5),
                              blurRadius: isSelected ? 8 : 3,
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 24),

                // Seal Shape Selector
                Text(
                  'SEAL MATRIX SHAPE',
                  style: TextStyle(
                    color: headerColor,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: SealShape.values.map((shape) {
                    final isSelected = shape == _selectedShape;
                    return ChoiceChip(
                      label: Text('${shape.emoji} ${shape.label}'),
                      selected: isSelected,
                      selectedColor: chipSelectedBg,
                      backgroundColor: chipBg,
                      labelStyle: TextStyle(
                        color: isSelected ? Colors.white : (isDark ? const Color(0xFFA8A29E) : theme.textTheme.bodyMedium?.color),
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                      ),
                      onSelected: (_) {
                        setState(() => _selectedShape = shape);
                        _triggerStampAnimation();
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 24),

                // Motif Selector
                Text(
                  'CENTRAL EMBOSSED MOTIF',
                  style: TextStyle(
                    color: headerColor,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: SealMotif.values.map((motif) {
                    final isSelected = motif == _selectedMotif;
                    return ChoiceChip(
                      label: Text(motif.label),
                      selected: isSelected,
                      selectedColor: chipSelectedBg,
                      backgroundColor: chipBg,
                      labelStyle: TextStyle(
                        color: isSelected
                            ? Colors.white
                            : (isDark ? const Color(0xFFA8A29E) : theme.textTheme.bodyMedium?.color),
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                      ),
                      onSelected: (_) {
                        setState(() => _selectedMotif = motif);
                        _triggerStampAnimation();
                      },
                    );
                  }).toList(),
                ),
                if (_selectedMotif == SealMotif.initials) ...[
                  const SizedBox(height: 14),
                  TextField(
                    style: TextStyle(
                      color: isDark ? const Color(0xFFFFF8E7) : theme.textTheme.bodyLarge?.color,
                      letterSpacing: 4,
                      fontWeight: FontWeight.bold,
                    ),
                    decoration: InputDecoration(
                      labelText: 'Custom Initials (1-3 letters)',
                      labelStyle: TextStyle(color: headerColor),
                      filled: true,
                      fillColor: chipBg,
                    ),
                    maxLength: 3,
                    onChanged: (val) {
                      setState(() => _customInitials = val.toUpperCase().trim());
                      _triggerStampAnimation();
                    },
                  ),
                ],
                const SizedBox(height: 24),

                // Border Style Selector
                Text(
                  'ENGRAVED BORDER',
                  style: TextStyle(
                    color: headerColor,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: SealBorder.values.map((border) {
                    final isSelected = border == _selectedBorder;
                    return ChoiceChip(
                      label: Text(border.label),
                      selected: isSelected,
                      selectedColor: chipSelectedBg,
                      backgroundColor: chipBg,
                      labelStyle: TextStyle(
                        color: isSelected
                            ? Colors.white
                            : (isDark ? const Color(0xFFA8A29E) : theme.textTheme.bodyMedium?.color),
                      ),
                      onSelected: (_) {
                        setState(() => _selectedBorder = border);
                        _triggerStampAnimation();
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 24),

                // Metallic Leaf Dusting Selector
                Text(
                  'METALLIC LEAF DUSTING',
                  style: TextStyle(
                    color: headerColor,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: WaxDusting.values.map((dust) {
                    final isSelected = dust == _selectedDusting;
                    return ChoiceChip(
                      label: Text(dust.label),
                      selected: isSelected,
                      selectedColor: chipSelectedBg,
                      backgroundColor: chipBg,
                      labelStyle: TextStyle(
                        color: isSelected
                            ? Colors.white
                            : (isDark
                                ? const Color(0xFFA8A29E)
                                : theme.textTheme.bodyMedium?.color),
                      ),
                      onSelected: (_) {
                        setState(() => _selectedDusting = dust);
                        _triggerStampAnimation();
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 24),

                // Botanical & Ribbon Underlay Selector
                Text(
                  'BOTANICAL & RIBBON UNDERLAY',
                  style: TextStyle(
                    color: headerColor,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: SealUnderlay.values.map((underlay) {
                    final isSelected = underlay == _selectedUnderlay;
                    return ChoiceChip(
                      label: Text(
                        underlay.emoji.isEmpty
                            ? underlay.label
                            : '${underlay.emoji} ${underlay.label}',
                      ),
                      selected: isSelected,
                      selectedColor: chipSelectedBg,
                      backgroundColor: chipBg,
                      labelStyle: TextStyle(
                        color: isSelected
                            ? Colors.white
                            : (isDark
                                ? const Color(0xFFA8A29E)
                                : theme.textTheme.bodyMedium?.color),
                      ),
                      onSelected: (_) {
                        setState(() => _selectedUnderlay = underlay);
                        _triggerStampAnimation();
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 20),

                // Antique Patina Slider
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'ANTIQUE PATINA & WEATHERING',
                        style: TextStyle(
                          color: headerColor,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ),
                    Text(
                      '${(_patinaIntensity * 100).round()}%',
                      style: TextStyle(
                        color: headerColor,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                Slider(
                  value: _patinaIntensity,
                  min: 0.0,
                  max: 1.0,
                  activeColor: const Color(0xFFD4AF37),
                  onChanged: (v) => setState(() => _patinaIntensity = v),
                ),
                const SizedBox(height: 16),

                if (_savedCollection.isNotEmpty) ...[
                  Text(
                    'MY FORGED SEAL COLLECTION',
                    style: TextStyle(
                      color: headerColor,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 78,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _savedCollection.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 12),
                      itemBuilder: (context, index) {
                        final item = _savedCollection[index];
                        return GestureDetector(
                          onTap: () {
                            setState(() {
                              _selectedWaxColor = item.waxColor;
                              _selectedShape = item.shape;
                              _selectedMotif = item.motif;
                              _selectedBorder = item.border;
                              _selectedDusting = item.dusting;
                              _selectedUnderlay = item.underlay;
                              _patinaIntensity = item.patinaIntensity;
                              _customInitials = item.initialsText;
                            });
                            _triggerStampAnimation();
                          },
                          child: CustomPaint(
                            size: const Size(68, 68),
                            painter: WaxSeal3DPainter(
                              design: item,
                              size: 62,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 24),
                ],

                // Save & Set as Personal Seal Button
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: chipSelectedBg,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: const BorderSide(color: Color(0xFFD4AF37)),
                    ),
                  ),
                  onPressed: () async {
                    _triggerStampAnimation();
                    await StampService.instance
                        .saveDefaultSeal(currentDesign.toJson());
                    await _loadSavedSeals();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: const Text(
                            '✨ Personal wax seal forged and saved to your collection.',
                          ),
                          backgroundColor:
                              isDark ? const Color(0xFF292524) : null,
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.check, color: Colors.white),
                  label: const Text(
                    'Forge & Set as Personal Seal',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
