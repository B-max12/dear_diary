/// Represents a private contact in the user's Contact Book.
class ContactEntry {
  const ContactEntry({
    required this.id,
    required this.name,
    required this.category,
    this.phone = '',
    this.whatsapp = '',
    this.email = '',
    this.instagram = '',
    this.facebook = '',
    this.photoPath,
    this.notes = '',
    this.isFavorite = false,
    this.cardColorIndex = 0,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final String category; // 'Phone' | 'WhatsApp' | 'Instagram' | 'Facebook' | 'Email' | 'Other'
  final String phone;
  final String whatsapp;
  final String email;
  final String instagram;
  final String facebook;
  final String? photoPath;
  final String notes;
  final bool isFavorite;
  final int cardColorIndex;
  final DateTime createdAt;
  final DateTime updatedAt;

  ContactEntry copyWith({
    String? id,
    String? name,
    String? category,
    String? phone,
    String? whatsapp,
    String? email,
    String? instagram,
    String? facebook,
    String? photoPath,
    String? notes,
    bool? isFavorite,
    int? cardColorIndex,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return ContactEntry(
      id: id ?? this.id,
      name: name ?? this.name,
      category: category ?? this.category,
      phone: phone ?? this.phone,
      whatsapp: whatsapp ?? this.whatsapp,
      email: email ?? this.email,
      instagram: instagram ?? this.instagram,
      facebook: facebook ?? this.facebook,
      photoPath: photoPath ?? this.photoPath,
      notes: notes ?? this.notes,
      isFavorite: isFavorite ?? this.isFavorite,
      cardColorIndex: cardColorIndex ?? this.cardColorIndex,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'category': category,
        'phone': phone,
        'whatsapp': whatsapp,
        'email': email,
        'instagram': instagram,
        'facebook': facebook,
        'photoPath': photoPath,
        'notes': notes,
        'isFavorite': isFavorite,
        'cardColorIndex': cardColorIndex,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory ContactEntry.fromJson(Map<String, dynamic> json) => ContactEntry(
        id: json['id'] as String,
        name: json['name'] as String? ?? 'Unnamed',
        category: json['category'] as String? ?? 'Phone',
        phone: json['phone'] as String? ?? '',
        whatsapp: json['whatsapp'] as String? ?? '',
        email: json['email'] as String? ?? '',
        instagram: json['instagram'] as String? ?? '',
        facebook: json['facebook'] as String? ?? '',
        photoPath: json['photoPath'] as String?,
        notes: json['notes'] as String? ?? '',
        isFavorite: json['isFavorite'] as bool? ?? false,
        cardColorIndex: json['cardColorIndex'] as int? ?? 0,
        createdAt: json['createdAt'] != null
            ? DateTime.parse(json['createdAt'] as String)
            : DateTime.now(),
        updatedAt: json['updatedAt'] != null
            ? DateTime.parse(json['updatedAt'] as String)
            : DateTime.now(),
      );
}
