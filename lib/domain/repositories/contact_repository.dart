import '../entities/contact.dart';

/// Contract for contact data.
///
/// The UI uses this interface (through Riverpod providers).
/// The data layer provides the real implementation.
abstract class ContactRepository {
  /// Reads contacts from local database (source of truth).
  Future<List<Contact>> getLocalContacts();

  /// Reads one contact from local database.
  Future<Contact?> getLocalContactById(int id);

  /// Searches contacts in local database by name/email.
  Future<List<Contact>> searchLocalContacts(String query);

  /// Fetches a page from the API and saves it into local database.
  /// Returns the number of contacts fetched from the API.
  Future<int> syncContactsPage({required int limit, required int skip});

  /// Clears local contacts and re-syncs the first page from the API.
  Future<void> refreshContacts({required int limit});
}
