import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/utils/app_uuid.dart';
import '../../domain/entities/contact_entry.dart';

class ContactsService {
  static ContactsService? _instance;
  static ContactsService get instance => _instance ??= ContactsService();

  File? _file;

  Future<File> _getFile() async {
    if (_file != null) return _file!;
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/private_contacts.json');
    if (!file.existsSync()) {
      file.writeAsStringSync(jsonEncode([]));
    }
    _file = file;
    return file;
  }

  Future<List<ContactEntry>> loadContacts() async {
    try {
      final file = await _getFile();
      final content = await file.readAsString();
      if (content.trim().isEmpty) return [];
      final List<dynamic> list = jsonDecode(content);
      return list.map((e) => ContactEntry.fromJson(e as Map<String, dynamic>)).toList();
    } catch (e) {
      debugPrint('Error loading contacts: $e');
      return [];
    }
  }

  Future<void> saveContacts(List<ContactEntry> contacts) async {
    final file = await _getFile();
    final jsonList = contacts.map((c) => c.toJson()).toList();
    await file.writeAsString(jsonEncode(jsonList));
  }

  Future<ContactEntry> addContact({
    required String name,
    required String category,
    String phone = '',
    String whatsapp = '',
    String email = '',
    String instagram = '',
    String facebook = '',
    String? photoPath,
    String notes = '',
    bool isFavorite = false,
    int cardColorIndex = 0,
  }) async {
    final contacts = await loadContacts();
    final now = DateTime.now();
    final newContact = ContactEntry(
      id: AppUuid.generate(),
      name: name,
      category: category,
      phone: phone,
      whatsapp: whatsapp,
      email: email,
      instagram: instagram,
      facebook: facebook,
      photoPath: photoPath,
      notes: notes,
      isFavorite: isFavorite,
      cardColorIndex: cardColorIndex,
      createdAt: now,
      updatedAt: now,
    );

    contacts.insert(0, newContact);
    await saveContacts(contacts);
    return newContact;
  }

  Future<void> updateContact(ContactEntry updated) async {
    final contacts = await loadContacts();
    final idx = contacts.indexWhere((c) => c.id == updated.id);
    if (idx >= 0) {
      contacts[idx] = updated.copyWith(updatedAt: DateTime.now());
      await saveContacts(contacts);
    }
  }

  Future<void> deleteContact(String id) async {
    final contacts = await loadContacts();
    contacts.removeWhere((c) => c.id == id);
    await saveContacts(contacts);
  }

  /// Shares a contact's details via native system share sheet.
  Future<void> shareContact(ContactEntry contact) async {
    final buffer = StringBuffer();
    buffer.writeln('📇 Contact: ${contact.name}');
    if (contact.phone.isNotEmpty) buffer.writeln('📞 Phone: ${contact.phone}');
    if (contact.whatsapp.isNotEmpty) buffer.writeln('💬 WhatsApp: ${contact.whatsapp}');
    if (contact.email.isNotEmpty) buffer.writeln('✉️ Email: ${contact.email}');
    if (contact.instagram.isNotEmpty) buffer.writeln('📸 Instagram: ${contact.instagram}');
    if (contact.facebook.isNotEmpty) buffer.writeln('📘 Facebook: ${contact.facebook}');
    if (contact.notes.isNotEmpty) buffer.writeln('📝 Notes: ${contact.notes}');
    buffer.writeln('Shared via Dear Diary');

    await SharePlus.instance.share(
      ShareParams(
        text: buffer.toString(),
        subject: 'Contact: ${contact.name}',
      ),
    );
  }

  /// Opens phone dialer with phone number pre-filled.
  static Future<bool> dialPhoneNumber(String phone) async {
    final clean = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    final uri = Uri(scheme: 'tel', path: clean);
    if (await canLaunchUrl(uri)) {
      return await launchUrl(uri);
    }
    return false;
  }

  /// Opens WhatsApp chat with phone number.
  static Future<bool> openWhatsApp(String phone) async {
    final clean = phone.replaceAll(RegExp(r'[^0-9]'), '');
    final uri = Uri.parse('https://wa.me/$clean');
    if (await canLaunchUrl(uri)) {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
    return false;
  }

  /// Opens email app.
  static Future<bool> sendEmail(String email) async {
    final uri = Uri(scheme: 'mailto', path: email);
    if (await canLaunchUrl(uri)) {
      return await launchUrl(uri);
    }
    return false;
  }

  /// Opens Instagram profile page or app.
  static Future<bool> openInstagram(String handle) async {
    var clean = handle.trim().replaceAll('@', '');
    if (clean.isEmpty) return false;
    if (clean.startsWith('http://') || clean.startsWith('https://')) {
      final uri = Uri.parse(clean);
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
    final uri = Uri.parse('https://instagram.com/$clean');
    if (await canLaunchUrl(uri)) {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
    return false;
  }

  /// Opens Facebook profile or app.
  static Future<bool> openFacebook(String handle) async {
    var clean = handle.trim();
    if (clean.isEmpty) return false;
    if (clean.startsWith('http://') || clean.startsWith('https://')) {
      final uri = Uri.parse(clean);
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
    final uri = Uri.parse('https://facebook.com/$clean');
    if (await canLaunchUrl(uri)) {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
    return false;
  }
}
