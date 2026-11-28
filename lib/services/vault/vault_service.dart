import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/utils/app_uuid.dart';
import '../../core/utils/letter_cipher.dart';
import '../../domain/entities/financial_record.dart';

class VaultService {
  static VaultService? _instance;
  static VaultService get instance => _instance ??= VaultService();

  File? _file;
  static const String _vaultSalt = 'dear_diary_vault_secure_key_v1';

  Future<File> _getFile() async {
    if (_file != null) return _file!;
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/vault_records.json');
    if (!file.existsSync()) {
      file.writeAsStringSync(jsonEncode([]));
    }
    _file = file;
    return file;
  }

  String encrypt(String plainText) {
    if (plainText.isEmpty) return '';
    return LetterCipher.encrypt(plainText, _vaultSalt);
  }

  String decrypt(String cipherText) {
    if (cipherText.isEmpty) return '';
    return LetterCipher.decrypt(cipherText, _vaultSalt) ?? _fallbackDecrypt(cipherText);
  }

  String _fallbackDecrypt(String cipher) {
    try {
      return utf8.decode(base64Decode(cipher));
    } catch (_) {
      return cipher;
    }
  }

  Future<List<FinancialRecord>> loadRecords() async {
    try {
      final file = await _getFile();
      final content = await file.readAsString();
      if (content.trim().isEmpty) return [];
      final List<dynamic> list = jsonDecode(content);
      return list.map((e) => FinancialRecord.fromJson(e as Map<String, dynamic>)).toList();
    } catch (e) {
      debugPrint('Error loading vault: $e');
      return [];
    }
  }

  Future<void> saveRecords(List<FinancialRecord> records) async {
    final file = await _getFile();
    final jsonList = records.map((r) => r.toJson()).toList();
    await file.writeAsString(jsonEncode(jsonList));
  }

  Future<FinancialRecord> addRecord({
    required String title,
    required String bankName,
    String accountNumber = '',
    String cardHolderName = '',
    String rawCardNumber = '',
    String expiryDate = '',
    String rawCvv = '',
    String username = '',
    String rawPassword = '',
    String amount = '',
    String notes = '',
    int cardColorIndex = 0,
    String cardType = 'Debit',
    String cardBrand = 'Visa',
  }) async {
    final records = await loadRecords();
    final now = DateTime.now();

    final cleanCard = rawCardNumber.replaceAll(' ', '');
    final maskedCard = cleanCard.length >= 4
        ? '•••• •••• •••• ${cleanCard.substring(cleanCard.length - 4)}'
        : cleanCard;

    final newRecord = FinancialRecord(
      id: AppUuid.generate(),
      title: title,
      bankName: bankName,
      accountNumber: accountNumber,
      cardHolderName: cardHolderName,
      maskedCardNumber: maskedCard,
      encryptedCardNumber: encrypt(cleanCard),
      expiryDate: expiryDate,
      encryptedCvv: encrypt(rawCvv),
      username: username,
      encryptedPassword: encrypt(rawPassword),
      amount: amount,
      notes: notes,
      cardColorIndex: cardColorIndex,
      cardType: cardType,
      cardBrand: cardBrand,
      createdAt: now,
      updatedAt: now,
    );

    records.insert(0, newRecord);
    await saveRecords(records);
    return newRecord;
  }

  Future<void> deleteRecord(String id) async {
    final records = await loadRecords();
    records.removeWhere((r) => r.id == id);
    await saveRecords(records);
  }
}
