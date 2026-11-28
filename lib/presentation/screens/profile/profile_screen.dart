import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../domain/entities/user_profile.dart';
import '../../../services/security/app_lock_service.dart';
import '../../providers/session_provider.dart';

/// User profile screen with vintage journal aesthetic (Task 33).
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _bioController;
  late TextEditingController _captionController;
  late TextEditingController _locationController;

  String? _avatarUrl;
  String _writingStyle = 'Reflective';
  bool _saving = false;
  bool _uploadingImage = false;
  bool _initialized = false;

  static const List<String> _writingStyles = [
    'Reflective',
    'Poetic',
    'Minimalist',
    'Stream of Consciousness',
    'Gratitude-Focused',
  ];

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _bioController = TextEditingController();
    _captionController = TextEditingController();
    _locationController = TextEditingController();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _bioController.dispose();
    _captionController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  void _populate(UserProfile user) {
    if (_initialized) return;
    _nameController.text = user.displayName;
    _bioController.text = user.bio ?? '';
    _captionController.text =
        user.caption ?? 'A place where my thoughts come home.';
    _locationController.text = user.location ?? '';
    _avatarUrl = user.avatarUrl;
    if (user.writingStyle != null &&
        _writingStyles.contains(user.writingStyle)) {
      _writingStyle = user.writingStyle!;
    }
    _initialized = true;

    // Check local storage if avatar is missing from stream
    if (_avatarUrl == null || _avatarUrl!.isEmpty) {
      SharedPreferences.getInstance().then((prefs) {
        final cached = prefs.getString('dear_diary.profile.avatar_url_${user.id}') ??
            prefs.getString('dear_diary.profile.local_avatar_${user.id}');
        if (cached != null && cached.isNotEmpty && mounted) {
          setState(() {
            _avatarUrl = cached;
          });
        }
      });
    }
  }

  ImageProvider? _resolveAvatarImage(String? url) {
    if (url == null || url.trim().isEmpty) return null;
    if (url.startsWith('http://') || url.startsWith('https://')) {
      return NetworkImage(url);
    }
    try {
      final file = File(url);
      if (file.existsSync()) {
        return FileImage(file);
      }
    } catch (_) {}
    return null;
  }

  Future<void> _pickAndUploadPhoto() async {
    final picker = ImagePicker();
    final file = await AppLockService.runWithPickerBypass(
      () => picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 85,
      ),
    );
    if (file == null) return;

    setState(() => _uploadingImage = true);
    try {
      final bytes = await file.readAsBytes();
      final authRepo = ref.read(localProfileStoreProvider);
      final fileName = 'avatar_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final url = await authRepo.saveAvatar(
        fileName: fileName,
        bytes: bytes,
      );

      setState(() {
        _avatarUrl = url;
        _uploadingImage = false;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Portrait saved successfully. Tap Save to apply.')),
        );
      }
    } catch (e) {
      setState(() => _uploadingImage = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save image. Please try again.')),
        );
      }
    }
  }

  void _removePhoto() {
    setState(() => _avatarUrl = null);
  }

  Future<void> _saveProfile(UserProfile current) async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);
    final updated = current.copyWith(
      displayName: _nameController.text.trim(),
      bio: _bioController.text.trim(),
      caption: _captionController.text.trim(),
      location: _locationController.text.trim(),
      avatarUrl: _avatarUrl,
      clearAvatarUrl: _avatarUrl == null,
      writingStyle: _writingStyle,
    );

    try {
      final authRepo = ref.read(localProfileStoreProvider);
      await authRepo.updateProfile(updated);
      ref.invalidate(sessionProvider);

      final prefs = await SharedPreferences.getInstance();
      if (_avatarUrl != null && _avatarUrl!.isNotEmpty) {
        await prefs.setString('dear_diary.profile.avatar_url_${current.id}', _avatarUrl!);
      } else {
        await prefs.remove('dear_diary.profile.avatar_url_${current.id}');
        await prefs.remove('dear_diary.profile.local_avatar_${current.id}');
      }

      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Profile saved successfully.'),
            duration: Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save profile. Please try again.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: const Text('My Vintage Profile'),
        actions: [
          session.when(
            data: (user) => user != null
                ? TextButton(
                    onPressed: _saving ? null : () => _saveProfile(user),
                    child: _saving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Save'),
                  )
                : const SizedBox.shrink(),
            loading: () => const SizedBox.shrink(),
            error: (_, __) => const SizedBox.shrink(),
          ),
        ],
      ),
      body: session.when(
        data: (user) {
          if (user == null) {
            return const Center(child: Text('Your journal is opening.'));
          }
          _populate(user);

          return SafeArea(
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  // Vintage Header Card with Avatar & Quote
                  Card(
                    elevation: 0,
                    color: theme.colorScheme.surfaceContainerHighest
                        .withValues(alpha: 0.5),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(
                        color: theme.dividerColor.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 24,
                        horizontal: 20,
                      ),
                      child: Column(
                        children: [
                          Stack(
                            alignment: Alignment.bottomRight,
                            children: [
                              CircleAvatar(
                                radius: 52,
                                backgroundColor: theme.colorScheme.primary
                                    .withValues(alpha: 0.15),
                                backgroundImage: _resolveAvatarImage(_avatarUrl),
                                onBackgroundImageError: (_, __) {},
                                child: _uploadingImage
                                    ? const CircularProgressIndicator()
                                    : (_avatarUrl == null ||
                                            _avatarUrl!.isEmpty)
                                        ? Icon(
                                            Icons.person,
                                            size: 56,
                                            color: theme.colorScheme.primary,
                                          )
                                        : null,
                              ),
                              CircleAvatar(
                                radius: 18,
                                backgroundColor: theme.colorScheme.primary,
                                child: IconButton(
                                  icon: const Icon(
                                    Icons.camera_alt,
                                    size: 18,
                                    color: Colors.white,
                                  ),
                                  tooltip: 'Upload photo',
                                  onPressed: _pickAndUploadPhoto,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          if (_avatarUrl != null)
                            TextButton.icon(
                              onPressed: _removePhoto,
                              icon: const Icon(Icons.delete_outline, size: 16),
                              label: const Text('Remove Photo'),
                              style: TextButton.styleFrom(
                                foregroundColor: theme.colorScheme.error,
                              ),
                            ),
                          const SizedBox(height: 8),
                          Text(
                            'Local journal',
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color:
                                    theme.dividerColor.withValues(alpha: 0.2),
                              ),
                            ),
                            child: Text(
                              '“${_captionController.text.isNotEmpty ? _captionController.text : 'A place where my thoughts come home.'}”',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontStyle: FontStyle.italic,
                                color: theme.colorScheme.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Basic Information
                  Text('Basic Information',
                      style: theme.textTheme.titleMedium),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _nameController,
                    decoration: const InputDecoration(
                      labelText: 'Display Name',
                      prefixIcon: Icon(Icons.badge_outlined),
                    ),
                    validator: (val) {
                      if (val == null || val.trim().isEmpty) {
                        return 'Display name cannot be empty';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _captionController,
                    maxLength: 100,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Personal Quote / Caption',
                      prefixIcon: Icon(Icons.format_quote_outlined),
                      helperText: 'A short sentence displayed in your journal banner',
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _bioController,
                    maxLines: 4,
                    maxLength: 400,
                    decoration: const InputDecoration(
                      labelText: 'Journal Bio',
                      alignLabelWithHint: true,
                      prefixIcon: Padding(
                        padding: EdgeInsets.only(bottom: 50),
                        child: Icon(Icons.history_edu_outlined),
                      ),
                      helperText: 'Write a few words about your journey and reflections',
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _locationController,
                    decoration: const InputDecoration(
                      labelText: 'Location (Optional)',
                      prefixIcon: Icon(Icons.place_outlined),
                    ),
                  ),

                  const SizedBox(height: 28),

                  // Writing Preferences
                  Text('Writing Preferences',
                      style: theme.textTheme.titleMedium),
                  const SizedBox(height: 12),
                  Card(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Preferred Writing Style',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              )),
                          const SizedBox(height: 8),
                          DropdownButtonFormField<String>(
                            initialValue: _writingStyle,
                            decoration: const InputDecoration(
                              prefixIcon: Icon(Icons.edit_note_outlined),
                            ),
                            items: _writingStyles.map((style) {
                              return DropdownMenuItem(
                                value: style,
                                child: Text(style),
                              );
                            }).toList(),
                            onChanged: (val) {
                              if (val != null) {
                                setState(() => _writingStyle = val);
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 32),
                  FilledButton.icon(
                    onPressed: _saving ? null : () => _saveProfile(user),
                    icon: _saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.check),
                    label: const Text('Save Changes'),
                  ),
                ],
              ),
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => const Center(child: Text('Could not load profile.')),
      ),
    );
  }
}
