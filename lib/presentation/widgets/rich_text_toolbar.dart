import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/utils/letter_cipher.dart';
import 'lock_embed.dart';
import 'rich_editor_field.dart';
import 'text_color_palette.dart';
import 'text_color_picker_sheet.dart';

/// Formatting toolbar with vintage styling and custom embed tools.
class RichTextToolbar extends StatefulWidget {
  const RichTextToolbar({
    super.key,
    required this.controller,
    this.onPickPhoto,
    this.onRecordAudio,
    this.onPickAudio,
    this.onPickVideo,
    this.onPickDocument,
    this.onPickTemplate,
    this.onStamp,
    this.onPinLocation,
    this.isStamped = false,
    this.textDirection = TextDirection.ltr,
    this.onDirectionChanged,
    this.onLanguageSelected,
  });

  final QuillController controller;

  /// Writing direction for the text area (LTR or RTL for Urdu/Arabic).
  final TextDirection textDirection;
  final ValueChanged<TextDirection>? onDirectionChanged;
  final ValueChanged<String>? onLanguageSelected;

  /// Starts the photo attach flow (gallery / camera — Task 10).
  /// Null hides the attach button (e.g. in tests).
  final Future<void> Function(ImageSource source)? onPickPhoto;

  /// Starts the voice note recording flow (Task 11).
  /// Null hides the record button (e.g. in tests).
  final Future<void> Function()? onRecordAudio;

  /// Imports an existing desktop audio file into managed media storage.
  final Future<void> Function()? onPickAudio;

  /// Starts the video attach flow (gallery/file).
  final Future<void> Function()? onPickVideo;

  /// Starts the document attach flow (PDF, Word, Excel, PPT, TXT, etc.).
  final Future<void> Function()? onPickDocument;

  /// Opens the StoryPad structured writing templates gallery sheet.
  final VoidCallback? onPickTemplate;

  /// Seals and permanently stamps the page (locks editing forever).
  final VoidCallback? onStamp;

  /// Pins current GPS location and records it on World Map & Footsteps.
  final VoidCallback? onPinLocation;

  /// Whether this entry is already sealed and permanently read-only.
  final bool isStamped;

  @override
  State<RichTextToolbar> createState() => _RichTextToolbarState();
}

class _RichTextToolbarState extends State<RichTextToolbar> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onSelectionChanged);
  }

  @override
  void didUpdateWidget(RichTextToolbar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onSelectionChanged);
      widget.controller.addListener(_onSelectionChanged);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onSelectionChanged);
    super.dispose();
  }

  void _onSelectionChanged() {
    if (mounted) setState(() {});
  }

  bool _hasAttr(Attribute attribute) {
    return widget.controller.getSelectionStyle().containsKey(attribute.key) &&
        widget.controller
                .getSelectionStyle()
                .attributes[attribute.key]
                ?.value ==
            attribute.value;
  }

  void _toggleAttr(Attribute attribute) {
    final isSet = _hasAttr(attribute);
    if (isSet) {
      widget.controller.formatSelection(Attribute.clone(attribute, null));
    } else {
      widget.controller.formatSelection(attribute);
    }
  }

  String? _activeColorHex() {
    final style = widget.controller.getSelectionStyle();
    final attr = style.attributes[Attribute.color.key];
    return attr?.value as String?;
  }

  void _openColorPicker() {
    TextColorPickerSheet.show(
      context: context,
      currentColorHex: _activeColorHex(),
      onColorSelected: (hex) {
        if (hex == null) {
          widget.controller
              .formatSelection(Attribute.clone(Attribute.color, null));
        } else {
          widget.controller.formatSelection(ColorAttribute(hex));
        }
      },
    );
  }

  void _insertDivider() {
    final index = widget.controller.selection.baseOffset;
    widget.controller.document.insert(index, DividerEmbed());
    widget.controller.updateSelection(
      TextSelection.collapsed(offset: index + 1),
      ChangeSource.local,
    );
  }

  Future<void> _handleLock() async {
    final selection = widget.controller.selection;
    if (!selection.isCollapsed && selection.end > selection.start) {
      final plainText = widget.controller.document.getPlainText(
        selection.start,
        selection.end - selection.start,
      );
      if (plainText.trim().isNotEmpty) {
        final encrypted = LetterCipher.encrypt(plainText.trim(), 'user');
        widget.controller.document
            .delete(selection.start, selection.end - selection.start);
        widget.controller.document
            .insert(selection.start, DearLockEmbed(encrypted));
        widget.controller.updateSelection(
          TextSelection.collapsed(offset: selection.start + 1),
          ChangeSource.local,
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Selected text encrypted and locked.'),
              duration: Duration(seconds: 2),
            ),
          );
        }
        return;
      }
    }

    // If no text selected, prompt user to enter confidential note to lock
    final noteController = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.lock_outline, size: 20),
            SizedBox(width: 8),
            Text('Lock Secret Note'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Enter confidential text to encrypt and lock into this entry:',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: noteController,
              autofocus: true,
              maxLines: 3,
              decoration: const InputDecoration(
                hintText: 'Your confidential secret...',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(noteController.text.trim()),
            child: const Text('Lock & Insert'),
          ),
        ],
      ),
    );

    if (result != null && result.isNotEmpty) {
      final encrypted = LetterCipher.encrypt(result, 'user');
      final offset = widget.controller.selection.baseOffset >= 0
          ? widget.controller.selection.baseOffset
          : widget.controller.document.length - 1;
      widget.controller.document.insert(offset, DearLockEmbed(encrypted));
      widget.controller.updateSelection(
        TextSelection.collapsed(offset: offset + 1),
        ChangeSource.local,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final goldColor = isDark ? const Color(0xFFD4AF37) : const Color(0xFFB45309);

    if (widget.isStamped) {
      return Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: goldColor.withValues(alpha: 0.1),
          border: Border(top: BorderSide(color: goldColor.withValues(alpha: 0.3))),
        ),
        child: Row(
          children: [
            Icon(Icons.shield_rounded, size: 18, color: goldColor),
            const SizedBox(width: 8),
            Text(
              '✦ Wax Sealed & Lifetime Preserved (Read-Only) ✦',
              style: TextStyle(
                color: goldColor,
                fontWeight: FontWeight.bold,
                fontSize: 12,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            if (widget.onStamp != null) ...[
              IconButton(
                icon: const Icon(Icons.shield_outlined, size: 18),
                color: const Color(0xFF881337),
                tooltip: 'Stamp & Seal Entry (Permanent Read-Only)',
                onPressed: widget.onStamp,
              ),
              const _ToolbarDivider(),
            ],
            if (widget.onPinLocation != null) ...[
              IconButton(
                icon: const Icon(Icons.pin_drop_outlined, size: 18),
                color: theme.colorScheme.primary,
                tooltip: 'Pin GPS Location & Add to Footsteps Map',
                onPressed: widget.onPinLocation,
              ),
              const _ToolbarDivider(),
            ],
            if (widget.onPickTemplate != null) ...[
              IconButton(
                icon: const Icon(Icons.auto_stories_outlined, size: 18),
                color: theme.colorScheme.primary,
                tooltip: 'Insert StoryPad Template',
                onPressed: widget.onPickTemplate,
              ),
              const _ToolbarDivider(),
            ],
            if (widget.onPickPhoto != null ||
                widget.onRecordAudio != null ||
                widget.onPickAudio != null ||
                widget.onPickVideo != null ||
                widget.onPickDocument != null) ...[
              _UnifiedMediaAttachButton(
                onPickPhoto: widget.onPickPhoto,
                onRecordAudio: widget.onRecordAudio,
                onPickAudio: widget.onPickAudio,
                onPickVideo: widget.onPickVideo,
                onPickDocument: widget.onPickDocument,
              ),
              const _ToolbarDivider(),
            ],
            IconButton(
              icon: const Icon(Icons.lock_outline, size: 18),
              tooltip: 'Lock confidential block',
              onPressed: _handleLock,
            ),
            const _ToolbarDivider(),
            _ToolbarIconButton(
              icon: Icons.undo,
              tooltip: 'Undo',
              onTap: () => widget.controller.undo(),
            ),
            _ToolbarIconButton(
              icon: Icons.redo,
              tooltip: 'Redo',
              onTap: () => widget.controller.redo(),
            ),
            const _ToolbarDivider(),
            _ToolbarToggle(
              icon: Icons.format_bold,
              tooltip: 'Bold',
              isSelected: _hasAttr(Attribute.bold),
              onTap: () => _toggleAttr(Attribute.bold),
            ),
            _ToolbarToggle(
              icon: Icons.format_italic,
              tooltip: 'Italic',
              isSelected: _hasAttr(Attribute.italic),
              onTap: () => _toggleAttr(Attribute.italic),
            ),
            _ToolbarToggle(
              icon: Icons.format_underlined,
              tooltip: 'Underline',
              isSelected: _hasAttr(Attribute.underline),
              onTap: () => _toggleAttr(Attribute.underline),
            ),
            _ToolbarToggle(
              icon: Icons.format_strikethrough,
              tooltip: 'Strikethrough',
              isSelected: _hasAttr(Attribute.strikeThrough),
              onTap: () => _toggleAttr(Attribute.strikeThrough),
            ),
            _TextColorButton(
              currentColorHex: _activeColorHex(),
              onTap: _openColorPicker,
            ),
            const _ToolbarDivider(),
            _ToolbarToggle(
              icon: Icons.title,
              tooltip: 'Heading 1',
              isSelected: _hasAttr(Attribute.h1),
              onTap: () => _toggleAttr(Attribute.h1),
            ),
            _ToolbarToggle(
              icon: Icons.format_size,
              tooltip: 'Heading 2',
              isSelected: _hasAttr(Attribute.h2),
              onTap: () => _toggleAttr(Attribute.h2),
            ),
            _ToolbarToggle(
              icon: Icons.format_quote,
              tooltip: 'Quote',
              isSelected: _hasAttr(Attribute.blockQuote),
              onTap: () => _toggleAttr(Attribute.blockQuote),
            ),
            const _ToolbarDivider(),
            _ToolbarToggle(
              icon: Icons.format_list_bulleted,
              tooltip: 'Bullet list',
              isSelected: _hasAttr(Attribute.ul),
              onTap: () => _toggleAttr(Attribute.ul),
            ),
            _ToolbarToggle(
              icon: Icons.format_list_numbered,
              tooltip: 'Numbered list',
              isSelected: _hasAttr(Attribute.ol),
              onTap: () => _toggleAttr(Attribute.ol),
            ),
            _ToolbarToggle(
              icon: Icons.check_box_outlined,
              tooltip: 'Checklist',
              isSelected: _hasAttr(Attribute.unchecked),
              onTap: () => _toggleAttr(Attribute.unchecked),
            ),
            const _ToolbarDivider(),
            _ToolbarToggle(
              icon: Icons.format_align_left,
              tooltip: 'Align left',
              isSelected: _hasAttr(Attribute.leftAlignment),
              onTap: () => _toggleAttr(Attribute.leftAlignment),
            ),
            _ToolbarToggle(
              icon: Icons.format_align_center,
              tooltip: 'Align center',
              isSelected: _hasAttr(Attribute.centerAlignment),
              onTap: () => _toggleAttr(Attribute.centerAlignment),
            ),
            _ToolbarToggle(
              icon: Icons.format_align_right,
              tooltip: 'Align right',
              isSelected: _hasAttr(Attribute.rightAlignment),
              onTap: () => _toggleAttr(Attribute.rightAlignment),
            ),
            const _ToolbarDivider(),
            _ToolbarToggle(
              icon: widget.textDirection == TextDirection.rtl
                  ? Icons.format_textdirection_r_to_l
                  : Icons.format_textdirection_l_to_r,
              tooltip: widget.textDirection == TextDirection.rtl
                  ? 'Direction: RTL (Right-to-Left)'
                  : 'Direction: LTR (Left-to-Right)',
              isSelected: widget.textDirection == TextDirection.rtl,
              onTap: () {
                final next = widget.textDirection == TextDirection.rtl
                    ? TextDirection.ltr
                    : TextDirection.rtl;
                widget.onDirectionChanged?.call(next);
                if (next == TextDirection.rtl) {
                  widget.controller.formatSelection(Attribute.rightAlignment);
                } else {
                  widget.controller.formatSelection(Attribute.leftAlignment);
                }
              },
            ),
            _LanguageScriptButton(
              onSelected: (code) {
                widget.onLanguageSelected?.call(code);
                if (code == 'ur' || code == 'ar') {
                  widget.onDirectionChanged?.call(TextDirection.rtl);
                  widget.controller.formatSelection(Attribute.rightAlignment);
                } else {
                  widget.onDirectionChanged?.call(TextDirection.ltr);
                  widget.controller.formatSelection(Attribute.leftAlignment);
                }
              },
            ),
            const _ToolbarDivider(),
            IconButton(
              icon: const Icon(Icons.horizontal_rule, size: 18),
              tooltip: 'Insert divider',
              onPressed: _insertDivider,
            ),
            IconButton(
              icon: const Icon(Icons.format_clear, size: 18),
              tooltip: 'Clear formatting',
              onPressed: () {
                final List<Attribute<dynamic>> formatAttributes = [
                  Attribute.bold,
                  Attribute.italic,
                  Attribute.underline,
                  Attribute.strikeThrough,
                  Attribute.color,
                  Attribute.h1,
                  Attribute.h2,
                  Attribute.blockQuote,
                  Attribute.ul,
                  Attribute.ol,
                ];
                for (final attr in formatAttributes) {
                  widget.controller
                      .formatSelection(Attribute.clone(attr, null));
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _UnifiedMediaAttachButton extends StatelessWidget {
  const _UnifiedMediaAttachButton({
    this.onPickPhoto,
    this.onRecordAudio,
    this.onPickAudio,
    this.onPickVideo,
    this.onPickDocument,
  });

  final Future<void> Function(ImageSource source)? onPickPhoto;
  final Future<void> Function()? onRecordAudio;
  final Future<void> Function()? onPickAudio;
  final Future<void> Function()? onPickVideo;
  final Future<void> Function()? onPickDocument;

  void _openSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            if (onPickPhoto != null) ...[
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('Select from Gallery'),
                onTap: () {
                  Navigator.pop(ctx);
                  onPickPhoto!(ImageSource.gallery);
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: const Text('Take Photo'),
                onTap: () {
                  Navigator.pop(ctx);
                  onPickPhoto!(ImageSource.camera);
                },
              ),
            ],
            if (onPickVideo != null)
              ListTile(
                leading: const Icon(Icons.videocam_outlined),
                title: const Text('Attach Video'),
                onTap: () {
                  Navigator.pop(ctx);
                  onPickVideo!();
                },
              ),
            if (onRecordAudio != null)
              ListTile(
                leading: const Icon(Icons.mic_none_outlined),
                title: const Text('Record Voice'),
                onTap: () {
                  Navigator.pop(ctx);
                  onRecordAudio!();
                },
              ),
            if (onPickAudio != null)
              ListTile(
                leading: const Icon(Icons.audio_file_outlined),
                title: const Text('Upload Audio'),
                onTap: () {
                  Navigator.pop(ctx);
                  onPickAudio!();
                },
              ),
            if (onPickDocument != null)
              ListTile(
                leading: const Icon(Icons.attach_file_rounded),
                title: const Text('Upload Document (PDF, Word, Excel…)'),
                onTap: () {
                  Navigator.pop(ctx);
                  onPickDocument!();
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return IconButton(
      tooltip: 'Attach Media (Photo, Voice, Video, Document)',
      icon: Icon(
        Icons.add_photo_alternate_outlined,
        size: 20,
        color: theme.textTheme.bodyMedium?.color,
      ),
      onPressed: () => _openSheet(context),
    );
  }
}

class _ToolbarIconButton extends StatelessWidget {
  const _ToolbarIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: Icon(icon, size: 18),
      tooltip: tooltip,
      onPressed: onTap,
    );
  }
}

class _ToolbarToggle extends StatelessWidget {
  const _ToolbarToggle({
    required this.icon,
    required this.tooltip,
    required this.isSelected,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return IconButton(
      icon: Icon(
        icon,
        size: 18,
        color: isSelected
            ? theme.colorScheme.primary
            : theme.textTheme.bodyMedium?.color,
      ),
      style: isSelected
          ? IconButton.styleFrom(
              backgroundColor:
                  theme.colorScheme.primaryContainer.withValues(alpha: 0.4),
            )
          : null,
      tooltip: tooltip,
      onPressed: onTap,
    );
  }
}

class _ToolbarDivider extends StatelessWidget {
  const _ToolbarDivider();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      height: 20,
      child: VerticalDivider(width: 12),
    );
  }
}

class _TextColorButton extends StatelessWidget {
  const _TextColorButton({
    required this.currentColorHex,
    required this.onTap,
  });

  final String? currentColorHex;
  final VoidCallback onTap;

  Color? _parseHex(String? hex) {
    if (hex == null) return null;
    final clean = hex.trim().replaceFirst('#', '');
    if (clean.length == 6) {
      final v = int.tryParse('FF$clean', radix: 16);
      if (v != null) return Color(v);
    }
    return RichTextColorPalette.findByHex(hex)?.color;
  }

  @override
  Widget build(BuildContext context) {
    final activeColor = _parseHex(currentColorHex);
    return IconButton(
      icon: Stack(
        alignment: Alignment.center,
        children: [
          const Icon(Icons.format_color_text, size: 18),
          if (activeColor != null)
            Positioned(
              bottom: 2,
              right: 2,
              child: Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: activeColor,
                  shape: BoxShape.circle,
                ),
              ),
            ),
        ],
      ),
      tooltip: 'Text color (10 shades per color)',
      onPressed: onTap,
    );
  }
}

class _LanguageScriptButton extends StatelessWidget {
  const _LanguageScriptButton({required this.onSelected});

  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: 'Writing Language & Script (Urdu, French, Chinese, Arabic...)',
      icon: const Icon(Icons.language, size: 18),
      onSelected: onSelected,
      itemBuilder: (ctx) => const [
        PopupMenuItem(
          value: 'ur',
          child: Row(
            children: [
              Text('🇵🇰 ', style: TextStyle(fontSize: 18)),
              Text('اردو (Urdu) - RTL', style: TextStyle(fontWeight: FontWeight.bold)),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'ar',
          child: Row(
            children: [
              Text('🇸🇦 ', style: TextStyle(fontSize: 18)),
              Text('العربية (Arabic) - RTL', style: TextStyle(fontWeight: FontWeight.bold)),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'fr',
          child: Row(
            children: [
              Text('🇫🇷 ', style: TextStyle(fontSize: 18)),
              Text('Français (French)', style: TextStyle(fontWeight: FontWeight.bold)),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'zh',
          child: Row(
            children: [
              Text('🇨🇳 ', style: TextStyle(fontSize: 18)),
              Text('中文 (Chinese)', style: TextStyle(fontWeight: FontWeight.bold)),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'es',
          child: Row(
            children: [
              Text('🇪🇸 ', style: TextStyle(fontSize: 18)),
              Text('Español (Spanish)', style: TextStyle(fontWeight: FontWeight.bold)),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'de',
          child: Row(
            children: [
              Text('🇩🇪 ', style: TextStyle(fontSize: 18)),
              Text('Deutsch (German)', style: TextStyle(fontWeight: FontWeight.bold)),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'en',
          child: Row(
            children: [
              Text('🇬🇧 ', style: TextStyle(fontSize: 18)),
              Text('English (Default)', style: TextStyle(fontWeight: FontWeight.bold)),
            ],
          ),
        ),
      ],
    );
  }
}
