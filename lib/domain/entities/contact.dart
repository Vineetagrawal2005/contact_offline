/// The sync state of a contact.
///
/// - [synced]: this contact matches the server.
/// - [pending]: local change is waiting to be sent.
/// - [failed]: sync was tried but failed (user can retry).
enum SyncStatus { synced, pending, failed }

/// Domain entity for a contact.
///
/// This is a plain Dart class (no Hive, no JSON, no Flutter).
/// It is immutable: to "change" it we create a new object with [copyWith].
class Contact {
  final int id;
  final String firstName;
  final String lastName;
  final String email;
  final String phone;
  final String image;
  final SyncStatus syncStatus;

  const Contact({
    required this.id,
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.phone,
    required this.image,
    required this.syncStatus,
  });

  /// Full name used by the UI.
  String get fullName {
    final name = '$firstName $lastName'.trim();
    return name.isEmpty ? 'Unknown' : name;
  }

  /// Returns a new [Contact] copying the current values,
  /// but replacing the fields you pass.
  Contact copyWith({
    int? id,
    String? firstName,
    String? lastName,
    String? email,
    String? phone,
    String? image,
    SyncStatus? syncStatus,
  }) {
    return Contact(
      id: id ?? this.id,
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      image: image ?? this.image,
      syncStatus: syncStatus ?? this.syncStatus,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is Contact &&
        other.id == id &&
        other.firstName == firstName &&
        other.lastName == lastName &&
        other.email == email &&
        other.phone == phone &&
        other.image == image &&
        other.syncStatus == syncStatus;
  }

  @override
  int get hashCode => Object.hash(
        id,
        firstName,
        lastName,
        email,
        phone,
        image,
        syncStatus,
      );
}
