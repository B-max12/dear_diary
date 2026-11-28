import 'package:flutter/foundation.dart';
import 'package:googleapis/people/v1.dart' as people;
import 'google_auth_service.dart';

class GoogleContact {
  const GoogleContact({
    required this.resourceName,
    required this.name,
    this.email,
    this.phoneNumber,
    this.photoUrl,
  });

  final String resourceName;
  final String name;
  final String? email;
  final String? phoneNumber;
  final String? photoUrl;
}

class GooglePeopleService {
  GooglePeopleService._();
  static final GooglePeopleService instance = GooglePeopleService._();

  Future<people.PeopleServiceApi?> _getApi() async {
    final client = await GoogleAuthService.instance.getAuthClient(
      scopes: GoogleAuthService.peopleScopes,
    );
    if (client == null) return null;
    return people.PeopleServiceApi(client);
  }

  /// Lists the user's contacts from Google People API.
  Future<List<GoogleContact>> getContacts({int pageSize = 100}) async {
    try {
      final api = await _getApi();
      if (api == null) return [];

      final response = await api.people.connections.list(
        'people/me',
        pageSize: pageSize,
        personFields: 'names,emailAddresses,photos,phoneNumbers',
      );

      final connections = response.connections ?? [];
      final List<GoogleContact> results = [];

      for (final person in connections) {
        final name = person.names?.firstOrNull?.displayName ??
            person.names?.firstOrNull?.givenName ??
            '';
        if (name.isEmpty) continue;

        final email = person.emailAddresses?.firstOrNull?.value;
        final phone = person.phoneNumbers?.firstOrNull?.value;
        final photo = person.photos?.firstOrNull?.url;

        results.add(
          GoogleContact(
            resourceName: person.resourceName ?? '',
            name: name,
            email: email,
            phoneNumber: phone,
            photoUrl: photo,
          ),
        );
      }

      return results;
    } catch (e) {
      debugPrint('[GooglePeopleService] getContacts error: $e');
      return [];
    }
  }
}
