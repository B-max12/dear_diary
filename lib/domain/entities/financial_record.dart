/// A secure financial or bank card record.
class FinancialRecord {
  const FinancialRecord({
    required this.id,
    required this.title,
    required this.bankName,
    this.accountNumber = '',
    this.cardHolderName = '',
    this.maskedCardNumber = '',
    this.encryptedCardNumber = '',
    this.expiryDate = '',
    this.encryptedCvv = '',
    this.username = '',
    this.encryptedPassword = '',
    this.amount = '',
    this.notes = '',
    this.cardColorIndex = 0,
    this.cardType = 'Debit',
    this.cardBrand = 'Visa',
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String title;
  final String bankName;
  final String accountNumber;
  final String cardHolderName;
  final String maskedCardNumber;
  final String encryptedCardNumber;
  final String expiryDate; // MM/YY
  final String encryptedCvv;
  final String username;
  final String encryptedPassword;
  final String amount;
  final String notes;
  final int cardColorIndex;
  final String cardType;
  final String cardBrand;
  final DateTime createdAt;
  final DateTime updatedAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'bankName': bankName,
        'accountNumber': accountNumber,
        'cardHolderName': cardHolderName,
        'maskedCardNumber': maskedCardNumber,
        'encryptedCardNumber': encryptedCardNumber,
        'expiryDate': expiryDate,
        'encryptedCvv': encryptedCvv,
        'username': username,
        'encryptedPassword': encryptedPassword,
        'amount': amount,
        'notes': notes,
        'cardColorIndex': cardColorIndex,
        'cardType': cardType,
        'cardBrand': cardBrand,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory FinancialRecord.fromJson(Map<String, dynamic> json) => FinancialRecord(
        id: json['id'] as String,
        title: json['title'] as String? ?? 'Bank Account',
        bankName: json['bankName'] as String? ?? 'Bank',
        accountNumber: json['accountNumber'] as String? ?? '',
        cardHolderName: json['cardHolderName'] as String? ?? '',
        maskedCardNumber: json['maskedCardNumber'] as String? ?? '',
        encryptedCardNumber: json['encryptedCardNumber'] as String? ?? '',
        expiryDate: json['expiryDate'] as String? ?? '',
        encryptedCvv: json['encryptedCvv'] as String? ?? '',
        username: json['username'] as String? ?? '',
        encryptedPassword: json['encryptedPassword'] as String? ?? '',
        amount: json['amount'] as String? ?? '',
        notes: json['notes'] as String? ?? '',
        cardColorIndex: json['cardColorIndex'] as int? ?? 0,
        cardType: json['cardType'] as String? ?? 'Debit',
        cardBrand: json['cardBrand'] as String? ?? 'Visa',
        createdAt: json['createdAt'] != null
            ? DateTime.parse(json['createdAt'] as String)
            : DateTime.now(),
        updatedAt: json['updatedAt'] != null
            ? DateTime.parse(json['updatedAt'] as String)
            : DateTime.now(),
      );
}
