import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:googleapis/gmail/v1.dart' as gmail;
import 'google_auth_service.dart';

class GmailService {
  GmailService._();
  static final GmailService instance = GmailService._();

  Future<gmail.GmailApi?> _getApi() async {
    final client = await GoogleAuthService.instance.getAuthClient(
      scopes: GoogleAuthService.gmailScopes,
    );
    if (client == null) return null;
    return gmail.GmailApi(client);
  }

  /// Sends an email message from the authenticated Google account.
  Future<bool> sendEmail({
    required String to,
    required String subject,
    required String body,
  }) async {
    try {
      final api = await _getApi();
      if (api == null) return false;

      // RFC 2822 format
      final rawEmail = 'To: $to\r\n'
          'Subject: =?utf-8?B?${base64.encode(utf8.encode(subject))}?=\r\n'
          'Content-Type: text/plain; charset="UTF-8"\r\n'
          'Content-Transfer-Encoding: base64\r\n\r\n'
          '${base64.encode(utf8.encode(body))}';

      final encoded = base64Url.encode(utf8.encode(rawEmail)).replaceAll('=', '');

      final message = gmail.Message(raw: encoded);
      await api.users.messages.send(message, 'me');
      return true;
    } catch (e) {
      debugPrint('[GmailService] sendEmail error: $e');
      return false;
    }
  }

  /// Retrieves unread message count or summary from the inbox.
  Future<int> getUnreadCount() async {
    try {
      final api = await _getApi();
      if (api == null) return 0;

      final profile = await api.users.getProfile('me');
      final threads = await api.users.messages.list('me', q: 'is:unread', maxResults: 1);
      return threads.resultSizeEstimate ?? (profile.messagesTotal ?? 0);
    } catch (e) {
      debugPrint('[GmailService] getUnreadCount error: $e');
      return 0;
    }
  }
}
