import '../../domain/entities/contact.dart';
import '../../domain/repositories/contact_repository.dart';
import '../local/contact_local_datasource.dart';
import '../local/sync_queue_local_datasource.dart';
import '../models/contact_model.dart';
import '../models/sync_job_model.dart';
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
  final SyncQueueLocalDataSource queueDataSource;

  ContactRepositoryImpl({
    required this.remoteDataSource,
    required this.localDataSource,
    required this.queueDataSource,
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

    final contactsToSave =
        remoteContacts.where((c) => !pendingIds.contains(c.id)).toList();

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
    final pendingContacts =
        localContacts.where((c) => c.syncStatus != SyncStatus.synced).toList();

    await localDataSource.clearContacts();

    // Save pending local contacts first, then server page 1.
    // (Server data should not overwrite pending local changes.)
    await localDataSource.upsertContacts(pendingContacts);

    final pendingIds = pendingContacts.map((c) => c.id).toSet();
    final contactsToSave =
        remoteContacts.where((c) => !pendingIds.contains(c.id)).toList();
    await localDataSource.upsertContacts(contactsToSave);
  }

  @override
  Future<Contact> createContact({
    required String firstName,
    required String lastName,
    required String email,
    required String phone,
  }) async {
    // Negative id means it was created locally and not synced yet.
    final id = -DateTime.now().millisecondsSinceEpoch;
    final contact = Contact(
      id: id,
      firstName: firstName,
      lastName: lastName,
      email: email,
      phone: phone,
      image: '',
      syncStatus: SyncStatus.pending,
    );

    await localDataSource.upsertContact(ContactModel.fromEntity(contact));

    final job = SyncJobModel(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      contactId: id,
      operation: SyncOperation.create,
      payload: ContactModel.fromEntity(contact).toMap(),
      status: SyncJobStatus.pending,
      retryCount: 0,
      createdAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    await queueDataSource.putJob(job);

    return contact;
  }

  @override
  Future<Contact> updateContact(Contact contact) async {
    final updated = contact.copyWith(syncStatus: SyncStatus.pending);
    await localDataSource.upsertContact(ContactModel.fromEntity(updated));

    final existingJobs = await queueDataSource.getJobsForContact(contact.id);
    final createJob = existingJobs
        .where((j) => j.operation == SyncOperation.create)
        .toList();

    if (createJob.isNotEmpty) {
      // Conflict rule: create then edit = keep one create job with latest data.
      final job = createJob.first.copyWith(
        payload: ContactModel.fromEntity(updated).toMap(),
        status: SyncJobStatus.pending,
      );
      await queueDataSource.putJob(job);
      return updated;
    }

    // Remove old pending update jobs for same contact, then add one update job.
    for (final job in existingJobs) {
      if (job.operation == SyncOperation.update) {
        await queueDataSource.deleteJob(job.id);
      }
    }

    final job = SyncJobModel(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      contactId: contact.id,
      operation: SyncOperation.update,
      payload: ContactModel.fromEntity(updated).toMap(),
      status: SyncJobStatus.pending,
      retryCount: 0,
      createdAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    await queueDataSource.putJob(job);

    return updated;
  }

  @override
  Future<void> deleteContact(int id) async {
    final existingJobs = await queueDataSource.getJobsForContact(id);
    final hasCreateJob =
        existingJobs.any((j) => j.operation == SyncOperation.create);

    // Remove contact locally first (optimistic delete).
    await localDataSource.deleteContact(id);

    if (hasCreateJob) {
      // Conflict rule: create then delete = drop both jobs, nothing to sync.
      await queueDataSource.deleteJobsForContact(id);
      return;
    }

    // Conflict rule: edit then delete = keep only delete.
    await queueDataSource.deleteJobsForContact(id);

    final job = SyncJobModel(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      contactId: id,
      operation: SyncOperation.delete,
      payload: null,
      status: SyncJobStatus.pending,
      retryCount: 0,
      createdAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    await queueDataSource.putJob(job);
  }
}
