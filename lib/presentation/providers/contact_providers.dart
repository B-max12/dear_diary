import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/contact_entry.dart';
import '../../services/contacts/contacts_service.dart';

final contactsServiceProvider = Provider<ContactsService>((ref) {
  return ContactsService.instance;
});

class ContactsNotifier extends AsyncNotifier<List<ContactEntry>> {
  @override
  Future<List<ContactEntry>> build() async {
    return ref.watch(contactsServiceProvider).loadContacts();
  }

  Future<void> addContact({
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
    await ref.read(contactsServiceProvider).addContact(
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
    );
    ref.invalidateSelf();
  }

  Future<void> updateContact(ContactEntry contact) async {
    await ref.read(contactsServiceProvider).updateContact(contact);
    ref.invalidateSelf();
  }

  Future<void> deleteContact(String id) async {
    await ref.read(contactsServiceProvider).deleteContact(id);
    ref.invalidateSelf();
  }
}

final contactsProvider =
    AsyncNotifierProvider<ContactsNotifier, List<ContactEntry>>(ContactsNotifier.new);

class ContactCategoryNotifier extends Notifier<String> {
  @override
  String build() => 'All';

  @override
  set state(String value) => super.state = value;
}

final selectedContactCategoryProvider =
    NotifierProvider<ContactCategoryNotifier, String>(ContactCategoryNotifier.new);

class ContactSearchQueryNotifier extends Notifier<String> {
  @override
  String build() => '';

  @override
  set state(String value) => super.state = value;
}

final contactSearchQueryProvider =
    NotifierProvider<ContactSearchQueryNotifier, String>(ContactSearchQueryNotifier.new);

final filteredContactsProvider = Provider<List<ContactEntry>>((ref) {
  final contactsAsync = ref.watch(contactsProvider);
  final category = ref.watch(selectedContactCategoryProvider);
  final query = ref.watch(contactSearchQueryProvider).toLowerCase().trim();

  return contactsAsync.maybeWhen(
    data: (contacts) {
      return contacts.where((c) {
        final catLower = category.toLowerCase();
        final bool matchesCategory;
        if (catLower == 'all') {
          matchesCategory = true;
        } else if (catLower == 'whatsapp') {
          matchesCategory = c.whatsapp.trim().isNotEmpty || c.category.toLowerCase() == 'whatsapp';
        } else if (catLower == 'email') {
          matchesCategory = c.email.trim().isNotEmpty || c.category.toLowerCase() == 'email';
        } else if (catLower == 'phone') {
          matchesCategory = c.phone.trim().isNotEmpty || c.category.toLowerCase() == 'phone';
        } else if (catLower == 'instagram') {
          matchesCategory = c.instagram.trim().isNotEmpty || c.category.toLowerCase() == 'instagram';
        } else if (catLower == 'facebook') {
          matchesCategory = c.facebook.trim().isNotEmpty || c.category.toLowerCase() == 'facebook';
        } else {
          matchesCategory = c.category.toLowerCase() == catLower;
        }
        final matchesQuery = query.isEmpty ||
            c.name.toLowerCase().contains(query) ||
            c.phone.toLowerCase().contains(query) ||
            c.email.toLowerCase().contains(query) ||
            c.whatsapp.toLowerCase().contains(query) ||
            c.instagram.toLowerCase().contains(query) ||
            c.facebook.toLowerCase().contains(query) ||
            c.notes.toLowerCase().contains(query);
        return matchesCategory && matchesQuery;
      }).toList();
    },
    orElse: () => [],
  );
});
