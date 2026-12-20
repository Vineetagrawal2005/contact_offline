import '../../domain/entities/contact.dart';

/// Data model for a contact.
///
/// This knows how to convert between:
/// - API JSON (from dummyjson.com)
/// - local Hive map (saved on device)
/// - domain [Contact] entity (used by the rest of the app)
class ContactModel {
  final int id;
  final String firstName;
  final String lastName;
  final String email;
  final String phone;
  final String image;
  final SyncStatus syncStatus;

  const ContactModel({
    required this.id,
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.phone,
    required this.image,
    required this.syncStatus,
  });

  /// Creates a model from API JSON.
  /// Missing fields become empty strings so the app never crashes.
  factory ContactModel.fromJson(Map<String, dynamic> json) {
    return ContactModel(
      id: _toInt(json['id']),
      firstName: (json['firstName'] ?? '').toString(),
      lastName: (json['lastName'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      image: (json['image'] ?? '').toString(),
      syncStatus: SyncStatus.synced,
    );
  }

  /// Creates a model from a Hive map (local database).
  factory ContactModel.fromMap(Map<dynamic, dynamic> map) {
    return ContactModel(
      id: _toInt(map['id']),
      firstName: (map['firstName'] ?? '').toString(),
      lastName: (map['lastName'] ?? '').toString(),
      email: (map['email'] ?? '').toString(),
      phone: (map['phone'] ?? '').toString(),
      image: (map['image'] ?? '').toString(),
      syncStatus: _statusFromString((map['syncStatus'] ?? 'synced').toString()),
    );
  }

  /// Converts to a plain map for Hive storage.
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'firstName': firstName,
      'lastName': lastName,
      'email': email,
      'phone': phone,
      'image': image,
      'syncStatus': syncStatus.name,
    };
  }

  /// Converts this data model to a domain entity.
  Contact toEntity() {
    return Contact(
      id: id,
      firstName: firstName,
      lastName: lastName,
      email: email,
      phone: phone,
      image: image,
      syncStatus: syncStatus,
    );
  }

  /// Creates a data model from a domain entity.
  factory ContactModel.fromEntity(Contact contact) {
    return ContactModel(
      id: contact.id,
      firstName: contact.firstName,
      lastName: contact.lastName,
      email: contact.email,
      phone: contact.phone,
      image: contact.image,
      syncStatus: contact.syncStatus,
    );
  }

  static int _toInt(dynamic value) {
    if (value is int) return value;
    return int.tryParse(value.toString()) ?? 0;
  }

  static SyncStatus _statusFromString(String value) {
    switch (value) {
      case 'pending':
        return SyncStatus.pending;
      case 'failed':
        return SyncStatus.failed;
      default:
        return SyncStatus.synced;
    }
  }
}
