import 'package:hive/hive.dart';

import '../models/contact_model.dart';
import 'app_database.dart';

/// Local data source that reads/writes contacts in Hive.
///
/// This is the local source of truth for the UI.
class ContactLocalDataSource {
  final Box<dynamic> contactsBox;

  ContactLocalDataSource(AppDatabase database)
      : contactsBox = database.contactsBox;

  /// Returns all contacts saved locally, sorted by id.
  Future<List<ContactModel>> getContacts() async {
    final contacts = contactsBox.values
        .map((value) => ContactModel.fromMap(Map<dynamic, dynamic>.from(value as Map)))
        .toList();
    contacts.sort((a, b) => a.id.compareTo(b.id));
    return contacts;
  }

  /// Returns one contact by id, or null if not found.
  Future<ContactModel?> getContactById(int id) async {
    final value = contactsBox.get(id.toString());
    if (value == null) return null;
    return ContactModel.fromMap(Map<dynamic, dynamic>.from(value as Map));
  }

  /// Saves many contacts into local storage.
  /// Existing contacts with same id are replaced (upsert).
  Future<void> upsertContacts(List<ContactModel> contacts) async {
    final entries = <String, Map<String, dynamic>>{};
    for (final contact in contacts) {
      entries[contact.id.toString()] = contact.toMap();
    }
    await contactsBox.putAll(entries);
  }

  /// Saves one contact into local storage.
  Future<void> upsertContact(ContactModel contact) async {
    await contactsBox.put(contact.id.toString(), contact.toMap());
  }

  /// Deletes a contact from local storage.
  Future<void> deleteContact(int id) async {
    await contactsBox.delete(id.toString());
  }

  /// Searches locally by name or email (case-insensitive).
  Future<List<ContactModel>> searchContacts(String query) async {
    final lowerQuery = query.toLowerCase().trim();
    final all = await getContacts();
    if (lowerQuery.isEmpty) return all;

    return all.where((contact) {
      final fullName = '${contact.firstName} ${contact.lastName}'.toLowerCase();
      final email = contact.email.toLowerCase();
      return fullName.contains(lowerQuery) || email.contains(lowerQuery);
    }).toList();
  }

  /// Removes all contacts. Used when re-syncing page 1 from scratch.
  Future<void> clearContacts() async {
    await contactsBox.clear();
  }
}
