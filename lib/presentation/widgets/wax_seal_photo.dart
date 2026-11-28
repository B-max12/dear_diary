import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'wax_seal_badge.dart';

class WaxSealPhotoService {
  WaxSealPhotoService._();
  static final WaxSealPhotoService instance = WaxSealPhotoService._();

  static const String _prefKey = 'dear_diary_secret_photos';
  final Set<String> _secretPhotoIds = {};
  bool _loaded = false;

  Future<void> _ensureLoaded() async {
    if (_loaded) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_prefKey) ?? [];
      _secretPhotoIds.addAll(list);
      _loaded = true;
    } catch (_) {}
  }

  Future<bool> isSecret(String mediaId) async {
    await _ensureLoaded();
    return _secretPhotoIds.contains(mediaId);
  }

  Future<void> toggleSecret(String mediaId) async {
    await _ensureLoaded();
    if (_secretPhotoIds.contains(mediaId)) {
      _secretPhotoIds.remove(mediaId);
    } else {
      _secretPhotoIds.add(mediaId);
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_prefKey, _secretPhotoIds.toList());
  }
}

/// An interactive overlay that places a wax seal over secret photos.
/// Requires the user to tap-and-hold to "melt" the wax and reveal the memory.
class WaxSealPhotoOverlay extends StatefulWidget {
  const WaxSealPhotoOverlay({
    super.key,
    required this.mediaId,
    required this.child,
    this.initiallyRevealed = false,
  });

  final String mediaId;
  final Widget child;
  final bool initiallyRevealed;

  @override
  State<WaxSealPhotoOverlay> createState() => _WaxSealPhotoOverlayState();
}

class _WaxSealPhotoOverlayState extends State<WaxSealPhotoOverlay>
    with SingleTickerProviderStateMixin {
  bool _isSecret = false;
  bool _isRevealed = false;
  late AnimationController _meltController;

  @override
  void initState() {
    super.initState();
    _isRevealed = widget.initiallyRevealed;
    _meltController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );

    WaxSealPhotoService.instance.isSecret(widget.mediaId).then((secret) {
      if (mounted) setState(() => _isSecret = secret);
    });
  }

  @override
  void dispose() {
    _meltController.dispose();
    super.dispose();
  }

  void _meltSeal() {
    if (_isRevealed) return;
    _meltController.forward().then((_) {
      if (mounted) {
        setState(() => _isRevealed = true);
      }
    });
  }

  void _reSeal() {
    setState(() {
      _isRevealed = false;
    });
    _meltController.reverse();
  }

  @override
  Widget build(BuildContext context) {
    if (!_isSecret) {
      return widget.child;
    }

    if (_isRevealed) {
      return Stack(
        children: [
          widget.child,
          Positioned(
            top: 12,
            right: 12,
            child: GestureDetector(
              onTap: _reSeal,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFD97706).withValues(alpha: 0.5)),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.lock_outline, size: 13, color: Color(0xFFFBBF24)),
                    SizedBox(width: 4),
                    Text(
                      'Re-Seal',
                      style: TextStyle(fontSize: 11, color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    }

    return AnimatedBuilder(
      animation: _meltController,
      builder: (context, _) {
        final meltProgress = _meltController.value;
        final blurVal = (1.0 - meltProgress) * 16.0;
        final opacity = (1.0 - meltProgress).clamp(0.0, 1.0);

        return GestureDetector(
          onLongPress: _meltSeal,
          onTap: () {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('🔒 Touch and hold the wax seal to melt and reveal this memory'),
                duration: Duration(seconds: 2),
              ),
            );
          },
          child: Stack(
            fit: StackFit.passthrough,
            children: [
              widget.child,

              // Frosted glass blur filter
              Positioned.fill(
                child: ClipRect(
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: blurVal, sigmaY: blurVal),
                    child: Container(
                      color: Colors.black.withValues(alpha: 0.45 * opacity),
                    ),
                  ),
                ),
              ),

              // Animated Wax Seal Stamp in Center
              Positioned.fill(
                child: Opacity(
                  opacity: opacity,
                  child: Center(
                    child: Transform.scale(
                      scale: 1.0 + (meltProgress * 0.3),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const WaxSealBadge(
                            color: Color(0xFF8B2519),
                            initial: 'S',
                            size: 68,
                          ),
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                            decoration: BoxDecoration(
                              color: const Color(0xFF221714).withValues(alpha: 0.85),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: const Color(0xFF8B2519).withValues(alpha: 0.6),
                              ),
                            ),
                            child: const Column(
                              children: [
                                Text(
                                  'WAX SEALED MEMORY',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 1.4,
                                    color: Color(0xFFFBBF24),
                                  ),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  'Touch & hold to melt seal',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.white70,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
