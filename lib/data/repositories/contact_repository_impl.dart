import '../../domain/entities/contact.dart';
import '../../domain/repositories/contact_repository.dart';
import '../local/contact_local_datasource.dart';
import '../models/contact_model.dart';
import '../remote/contact_remote_datasource.dart';

/// Real implementation of [ContactRepository].
///
/// Flow:
/// - API data is fetched by [remoteDataSource]
/// - data is saved into [localDataSource] (Hive)
/// - UI reads from local database only
class ContactRepositoryImpl implements ContactRepository {
  final ContactRemoteDataSource remoteDataSource;
  final ContactLocalDataSource localDataSource;

  ContactRepositoryImpl({
    required this.remoteDataSource,
    required this.localDataSource,
  });

  @override
  Future<List<Contact>> getLocalContacts() async {
    final models = await localDataSource.getContacts();
    return models.map((m) => m.toEntity()).toList();
  }

  @override
  Future<Contact?> getLocalContactById(int id) async {
    final model = await localDataSource.getContactById(id);
    return model?.toEntity();
  }

  @override
  Future<List<Contact>> searchLocalContacts(String query) async {
    final models = await localDataSource.searchContacts(query);
    return models.map((m) => m.toEntity()).toList();
  }

  @override
  Future<int> syncContactsPage({required int limit, required int skip}) async {
    final remoteContacts = await remoteDataSource.fetchContacts(
      limit: limit,
      skip: skip,
    );

    // Do not overwrite local contacts that have pending/failed changes.
    final localContacts = await localDataSource.getContacts();
    final pendingIds = localContacts
        .where((c) => c.syncStatus != SyncStatus.synced)
        .map((c) => c.id)
        .toSet();

    final contactsToSave = remoteContacts
        .where((c) => !pendingIds.contains(c.id))
        .toList();

    await localDataSource.upsertContacts(contactsToSave);
    return remoteContacts.length;
  }

  @override
  Future<void> refreshContacts({required int limit}) async {
    final remoteContacts = await remoteDataSource.fetchContacts(
      limit: limit,
      skip: 0,
    );

    // Keep local-only/pending changes so refresh does not delete offline work.
    final localContacts = await localDataSource.getContacts();
    final pendingContacts = localContacts
        .where((c) => c.syncStatus != SyncStatus.synced)
        .toList();

    await localDataSource.clearContacts();

    // Save pending local contacts first, then server page 1.
    // (Server data should not overwrite pending local changes.)
    await localDataSource.upsertContacts(pendingContacts);

    final pendingIds = pendingContacts.map((c) => c.id).toSet();
    final contactsToSave = remoteContacts
        .where((c) => !pendingIds.contains(c.id))
        .toList();
    await localDataSource.upsertContacts(contactsToSave);
  }
}
