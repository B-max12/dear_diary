import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../domain/entities/contact_entry.dart';
import '../../../services/contacts/contacts_service.dart';
import '../../../services/security/app_lock_service.dart';
import '../../providers/contact_providers.dart';

class _CountryCode {
  final String name;
  final String flag;
  final String dial;
  const _CountryCode(this.name, this.flag, this.dial);
}

class ContactsScreen extends ConsumerStatefulWidget {
  const ContactsScreen({super.key});

  @override
  ConsumerState<ContactsScreen> createState() => _ContactsScreenState();
}

class _ContactsScreenState extends ConsumerState<ContactsScreen> {
  final TextEditingController _searchController = TextEditingController();

  static const List<String> _categories = [
    'All',
    'Phone',
    'WhatsApp',
    'Instagram',
    'Facebook',
    'Email',
  ];

  static const List<List<Color>> _cardGradients = [
    [Color(0xFF2C3E50), Color(0xFF1A252F)], // Midnight Slate
    [Color(0xFF8E44AD), Color(0xFF5B2C6F)], // Royal Purple
    [Color(0xFF16A085), Color(0xFF117864)], // Emerald Teal
    [Color(0xFFD35400), Color(0xFFA04000)], // Vintage Bronze
    [Color(0xFF2E4053), Color(0xFF1C2833)], // Dark Titanium
    [Color(0xFF7D6608), Color(0xFF514105)], // Antique Gold
  ];

  static const List<_CountryCode> _countryCodes = [
    _CountryCode('Pakistan', '🇵🇰', '+92'),
    _CountryCode('United States', '🇺🇸', '+1'),
    _CountryCode('United Kingdom', '🇬🇧', '+44'),
    _CountryCode('Saudi Arabia', '🇸🇦', '+966'),
    _CountryCode('United Arab Emirates', '🇦🇪', '+971'),
    _CountryCode('Turkey', '🇹🇷', '+90'),
    _CountryCode('China', '🇨🇳', '+86'),
    _CountryCode('France', '🇫🇷', '+33'),
    _CountryCode('Germany', '🇩🇪', '+49'),
    _CountryCode('Canada', '🇨🇦', '+1'),
    _CountryCode('Australia', '🇦🇺', '+61'),
    _CountryCode('India', '🇮🇳', '+91'),
    _CountryCode('Bangladesh', '🇧🇩', '+880'),
    _CountryCode('Qatar', '🇶🇦', '+974'),
    _CountryCode('Kuwait', '🇰🇼', '+965'),
    _CountryCode('Malaysia', '🇲🇾', '+60'),
  ];

  static _CountryCode _detectCountry(String phone) {
    final clean = phone.trim().replaceAll(' ', '');
    for (final c in _countryCodes) {
      if (clean.startsWith(c.dial)) return c;
    }
    return _countryCodes.first;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showPhoneActionSheet(BuildContext context, ContactEntry contact) {
    if (contact.phone.isEmpty && contact.whatsapp.isEmpty) return;
    final targetPhone = contact.phone.isNotEmpty ? contact.phone : contact.whatsapp;

    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Connect with ${contact.name}',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(
                targetPhone,
                style: TextStyle(color: Theme.of(ctx).textTheme.bodySmall?.color),
              ),
              const SizedBox(height: 20),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Colors.green,
                  child: Icon(Icons.call, color: Colors.white),
                ),
                title: const Text('Phone Call'),
                subtitle: const Text('Open dialer with number'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  ContactsService.dialPhoneNumber(targetPhone);
                },
              ),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFF25D366),
                  child: Icon(Icons.chat, color: Colors.white),
                ),
                title: const Text('WhatsApp'),
                subtitle: const Text('Open WhatsApp direct chat'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  ContactsService.openWhatsApp(targetPhone);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showContactForm([ContactEntry? existing]) {
    final isEditing = existing != null;
    final nameController = TextEditingController(text: existing?.name ?? '');
    final phoneController = TextEditingController(text: existing?.phone ?? '');
    final whatsappController = TextEditingController(text: existing?.whatsapp ?? '');
    final emailController = TextEditingController(text: existing?.email ?? '');
    final instagramController = TextEditingController(text: existing?.instagram ?? '');
    final facebookController = TextEditingController(text: existing?.facebook ?? '');
    final notesController = TextEditingController(text: existing?.notes ?? '');

    var selectedCategory = existing?.category ?? 'Phone';
    var selectedColorIdx = existing?.cardColorIndex ?? 0;
    String? photoPath = existing?.photoPath;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: EdgeInsets.only(
            top: 20,
            left: 20,
            right: 20,
            bottom: MediaQuery.of(context).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      isEditing ? 'Edit Contact' : 'New Private Contact',
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Center(
                  child: GestureDetector(
                    onTap: () async {
                      final picker = ImagePicker();
                      final picked = await AppLockService.runWithPickerBypass(
                        () => picker.pickImage(source: ImageSource.gallery),
                      );
                      if (picked != null) {
                        setSheetState(() => photoPath = picked.path);
                      }
                    },
                    child: CircleAvatar(
                      radius: 36,
                      backgroundColor: Theme.of(ctx).colorScheme.primary.withValues(alpha: 0.15),
                      backgroundImage: photoPath != null ? FileImage(File(photoPath!)) : null,
                      child: photoPath == null
                          ? const Icon(Icons.camera_alt, size: 28)
                          : null,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(
                    labelText: 'Full Name *',
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _categories.contains(selectedCategory) && selectedCategory != 'All'
                      ? selectedCategory
                      : 'Phone',
                  decoration: const InputDecoration(
                    labelText: 'Category',
                    prefixIcon: Icon(Icons.category_outlined),
                  ),
                  items: _categories
                      .where((c) => c != 'All')
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (val) {
                    if (val != null) setSheetState(() => selectedCategory = val);
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<_CountryCode>(
                  initialValue: _detectCountry(phoneController.text),
                  decoration: const InputDecoration(
                    labelText: 'Country & Flag',
                    prefixIcon: Icon(Icons.flag_outlined),
                  ),
                  items: _countryCodes
                      .map((c) => DropdownMenuItem(
                            value: c,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(c.flag, style: const TextStyle(fontSize: 18)),
                                const SizedBox(width: 8),
                                Text('${c.name} (${c.dial})', style: const TextStyle(fontSize: 13)),
                              ],
                            ),
                          ))
                      .toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setSheetState(() {
                        if (phoneController.text.isEmpty) {
                          phoneController.text = '${val.dial} ';
                        } else {
                          var text = phoneController.text.trim();
                          for (final other in _countryCodes) {
                            if (text.startsWith(other.dial)) {
                              text = text.substring(other.dial.length).trim();
                              break;
                            }
                          }
                          phoneController.text = '${val.dial} $text';
                        }
                      });
                    }
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(
                    labelText: 'Phone Number',
                    prefixIcon: Center(
                      widthFactor: 1.2,
                      child: Text(
                        _detectCountry(phoneController.text).flag,
                        style: const TextStyle(fontSize: 18),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: whatsappController,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'WhatsApp Number',
                    prefixIcon: Icon(Icons.chat_bubble_outline),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Email Address',
                    prefixIcon: Icon(Icons.email_outlined),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: instagramController,
                  decoration: const InputDecoration(
                    labelText: 'Instagram ID / Username',
                    prefixIcon: Icon(Icons.camera_outlined),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: facebookController,
                  decoration: const InputDecoration(
                    labelText: 'Facebook ID / Profile',
                    prefixIcon: Icon(Icons.facebook_outlined),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: notesController,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Private Notes',
                    prefixIcon: Icon(Icons.notes_outlined),
                  ),
                ),
                const SizedBox(height: 16),
                const Text('Card Gradient Style:'),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: List.generate(_cardGradients.length, (idx) {
                    final isSel = selectedColorIdx == idx;
                    return GestureDetector(
                      onTap: () => setSheetState(() => selectedColorIdx = idx),
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(colors: _cardGradients[idx]),
                          shape: BoxShape.circle,
                          border: isSel
                              ? Border.all(color: Colors.white, width: 3)
                              : null,
                          boxShadow: isSel
                              ? [const BoxShadow(color: Colors.black45, blurRadius: 4)]
                              : null,
                        ),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton(
                    onPressed: () {
                      final name = nameController.text.trim();
                      if (name.isEmpty) return;

                      if (isEditing) {
                        ref.read(contactsProvider.notifier).updateContact(
                              existing.copyWith(
                                name: name,
                                category: selectedCategory,
                                phone: phoneController.text.trim(),
                                whatsapp: whatsappController.text.trim(),
                                email: emailController.text.trim(),
                                instagram: instagramController.text.trim(),
                                facebook: facebookController.text.trim(),
                                notes: notesController.text.trim(),
                                photoPath: photoPath,
                                cardColorIndex: selectedColorIdx,
                              ),
                            );
                      } else {
                        ref.read(contactsProvider.notifier).addContact(
                              name: name,
                              category: selectedCategory,
                              phone: phoneController.text.trim(),
                              whatsapp: whatsappController.text.trim(),
                              email: emailController.text.trim(),
                              instagram: instagramController.text.trim(),
                              facebook: facebookController.text.trim(),
                              notes: notesController.text.trim(),
                              photoPath: photoPath,
                              cardColorIndex: selectedColorIdx,
                            );
                      }
                      Navigator.of(ctx).pop();
                    },
                    child: Text(isEditing ? 'Save Changes' : 'Add Contact'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAtmCard(ContactEntry contact) {
    final colors = _cardGradients[contact.cardColorIndex % _cardGradients.length];

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          colors: colors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: colors.first.withValues(alpha: 0.35),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _showContactForm(contact),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top: Contact Name & Category badge
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            contact.name.toUpperCase(),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.2,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'DEAR DIARY PRIVATE CONTACT',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.6),
                              fontSize: 9,
                              letterSpacing: 1.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        contact.category,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Card Chip & Contactless waves
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 30,
                      decoration: BoxDecoration(
                        color: const Color(0xFFD4AF37),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: Colors.amber.shade200, width: 1),
                      ),
                      child: const Center(
                        child: Icon(Icons.memory, color: Colors.black54, size: 20),
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Icon(Icons.contactless, color: Colors.white54, size: 22),
                  ],
                ),
                const SizedBox(height: 14),

                // Middle: Phone Number & Contact/Profile photo
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: () => _showPhoneActionSheet(context, contact),
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  if (contact.phone.isNotEmpty || contact.whatsapp.isNotEmpty) ...[
                                    Text(
                                      _detectCountry(contact.phone.isNotEmpty
                                              ? contact.phone
                                              : contact.whatsapp)
                                          .flag,
                                      style: const TextStyle(fontSize: 16),
                                    ),
                                    const SizedBox(width: 6),
                                  ],
                                  Expanded(
                                    child: Text(
                                      contact.phone.isNotEmpty
                                          ? contact.phone
                                          : (contact.whatsapp.isNotEmpty
                                              ? contact.whatsapp
                                              : (contact.email.isNotEmpty
                                                  ? contact.email
                                                  : 'No Phone Added')),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 16,
                                        letterSpacing: 1.5,
                                        fontFamily: 'monospace',
                                        fontWeight: FontWeight.bold,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Tap to Call or WhatsApp',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.7),
                                  fontSize: 10,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    CircleAvatar(
                      radius: 24,
                      backgroundColor: Colors.white.withValues(alpha: 0.25),
                      backgroundImage: contact.photoPath != null
                          ? FileImage(File(contact.photoPath!))
                          : null,
                      child: contact.photoPath == null
                          ? const Icon(Icons.person, color: Colors.white, size: 26)
                          : null,
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Platform-specific action card when category is selected
                if (ref.watch(selectedContactCategoryProvider).toLowerCase() == 'email' &&
                    contact.email.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.email_outlined, color: Colors.white, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            contact.email,
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        FilledButton.tonal(
                          style: FilledButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            backgroundColor: Colors.white,
                            foregroundColor: Colors.black87,
                          ),
                          onPressed: () => ContactsService.sendEmail(contact.email),
                          child: const Text('Send Email', style: TextStyle(fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ),
                  )
                else if (ref.watch(selectedContactCategoryProvider).toLowerCase() == 'whatsapp' &&
                    contact.whatsapp.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF25D366).withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFF25D366).withValues(alpha: 0.5)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.chat, color: Color(0xFF25D366), size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            contact.whatsapp,
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            backgroundColor: const Color(0xFF25D366),
                            foregroundColor: Colors.white,
                          ),
                          onPressed: () => ContactsService.openWhatsApp(contact.whatsapp),
                          child: const Text('Chat WhatsApp', style: TextStyle(fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ),
                  )
                else if (ref.watch(selectedContactCategoryProvider).toLowerCase() == 'instagram' &&
                    contact.instagram.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.pinkAccent.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.pinkAccent.withValues(alpha: 0.5)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.camera_alt_outlined, color: Colors.pinkAccent, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            contact.instagram.startsWith('@') ? contact.instagram : '@${contact.instagram}',
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            backgroundColor: Colors.pinkAccent,
                            foregroundColor: Colors.white,
                          ),
                          onPressed: () => ContactsService.openInstagram(contact.instagram),
                          child: const Text('Open Profile', style: TextStyle(fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ),
                  )
                else if (ref.watch(selectedContactCategoryProvider).toLowerCase() == 'facebook' &&
                    contact.facebook.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1877F2).withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFF1877F2).withValues(alpha: 0.5)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.public, color: Color(0xFF1877F2), size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            contact.facebook,
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            backgroundColor: const Color(0xFF1877F2),
                            foregroundColor: Colors.white,
                          ),
                          onPressed: () => ContactsService.openFacebook(contact.facebook),
                          child: const Text('Open Facebook', style: TextStyle(fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ),
                  ),

                // Bottom: Action Buttons & Share Button
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        if (contact.phone.isNotEmpty)
                          IconButton(
                            icon: const Icon(Icons.call, color: Colors.greenAccent, size: 20),
                            tooltip: 'Call Phone',
                            onPressed: () => ContactsService.dialPhoneNumber(contact.phone),
                          ),
                        if (contact.whatsapp.isNotEmpty)
                          IconButton(
                            icon: const Icon(Icons.chat, color: Color(0xFF25D366), size: 20),
                            tooltip: 'Chat on WhatsApp',
                            onPressed: () => ContactsService.openWhatsApp(contact.whatsapp),
                          ),
                        if (contact.email.isNotEmpty)
                          IconButton(
                            icon: const Icon(Icons.email, color: Colors.white70, size: 20),
                            tooltip: 'Send Email',
                            onPressed: () => ContactsService.sendEmail(contact.email),
                          ),
                        if (contact.instagram.isNotEmpty)
                          IconButton(
                            icon: const Icon(Icons.camera_alt_outlined, color: Colors.pinkAccent, size: 20),
                            tooltip: 'Open Instagram',
                            onPressed: () => ContactsService.openInstagram(contact.instagram),
                          ),
                        if (contact.facebook.isNotEmpty)
                          IconButton(
                            icon: const Icon(Icons.public, color: Color(0xFF64B5F6), size: 20),
                            tooltip: 'Open Facebook',
                            onPressed: () => ContactsService.openFacebook(contact.facebook),
                          ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline, color: Colors.white60, size: 20),
                          tooltip: 'Delete Contact',
                          onPressed: () {
                            ref.read(contactsProvider.notifier).deleteContact(contact.id);
                          },
                        ),
                      ],
                    ),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: colors.first,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      ),
                      onPressed: () {
                        ContactsService.instance.shareContact(contact);
                      },
                      icon: const Icon(Icons.share, size: 16),
                      label: const Text(
                        'Share',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final contacts = ref.watch(filteredContactsProvider);
    final selectedCategory = ref.watch(selectedContactCategoryProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Private Contacts'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(100),
          child: Column(
            children: [
              // Search Bar
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: TextField(
                  controller: _searchController,
                  onChanged: (val) {
                    ref.read(contactSearchQueryProvider.notifier).state = val;
                  },
                  decoration: InputDecoration(
                    hintText: 'Search contacts...',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _searchController.clear();
                              ref.read(contactSearchQueryProvider.notifier).state = '';
                            },
                          )
                        : null,
                    filled: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),

              // Category Tabs Header Bar
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: Row(
                  children: _categories.map((cat) {
                    final isSel = selectedCategory == cat;
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: FilterChip(
                        selected: isSel,
                        label: Text(cat),
                        onSelected: (_) {
                          ref.read(selectedContactCategoryProvider.notifier).state = cat;
                        },
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ),
      ),
      body: contacts.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.contact_phone_outlined,
                    size: 64,
                    color: Theme.of(context).dividerColor,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'No contacts in $selectedCategory',
                    style: TextStyle(
                      fontSize: 16,
                      color: Theme.of(context).textTheme.bodySmall?.color,
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () => _showContactForm(),
                    icon: const Icon(Icons.add),
                    label: const Text('Add Contact'),
                  ),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: contacts.length,
              itemBuilder: (ctx, idx) => _buildAtmCard(contacts[idx]),
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showContactForm(),
        icon: const Icon(Icons.person_add),
        label: const Text('Add Contact'),
      ),
    );
  }
}
