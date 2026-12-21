import 'package:contact_offline/data/local/contact_local_datasource.dart';
import 'package:contact_offline/data/local/sync_queue_local_datasource.dart';
import 'package:contact_offline/data/models/contact_model.dart';
import 'package:contact_offline/data/models/sync_job_model.dart';
import 'package:contact_offline/data/remote/contact_remote_datasource.dart';
import 'package:contact_offline/data/repositories/contact_repository_impl.dart';
import 'package:contact_offline/domain/entities/contact.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockRemoteDataSource extends Mock implements ContactRemoteDataSource {}

class MockLocalDataSource extends Mock implements ContactLocalDataSource {}

class MockQueueDataSource extends Mock implements SyncQueueLocalDataSource {}

void main() {
  late MockRemoteDataSource remote;
  late MockLocalDataSource local;
  late MockQueueDataSource queue;
  late ContactRepositoryImpl repository;

  setUpAll(() {
    registerFallbackValue(
      const ContactModel(
        id: 1,
        firstName: 'A',
        lastName: 'B',
        email: 'a@b.com',
        phone: '123',
        image: '',
        syncStatus: SyncStatus.synced,
      ),
    );
    registerFallbackValue(<ContactModel>[]);
    registerFallbackValue(
      SyncJobModel(
        id: 'job',
        contactId: 1,
        operation: SyncOperation.create,
        payload: const {},
        status: SyncJobStatus.pending,
        retryCount: 0,
        createdAtMs: 0,
      ),
    );
  });

  setUp(() {
    remote = MockRemoteDataSource();
    local = MockLocalDataSource();
    queue = MockQueueDataSource();
    repository = ContactRepositoryImpl(
      remoteDataSource: remote,
      localDataSource: local,
      queueDataSource: queue,
    );
  });

  test('getLocalContacts reads from local DB (source of truth)', () async {
    when(() => local.getContacts()).thenAnswer(
      (_) async => const [
        ContactModel(
          id: 1,
          firstName: 'John',
          lastName: 'Doe',
          email: 'john@example.com',
          phone: '123',
          image: '',
          syncStatus: SyncStatus.synced,
        ),
      ],
    );

    final result = await repository.getLocalContacts();

    expect(result.length, 1);
    expect(result.first.fullName, 'John Doe');
    verify(() => local.getContacts()).called(1);
    verifyNever(() => remote.fetchContacts(limit: any(named: 'limit'), skip: any(named: 'skip')));
  });

  test('syncContactsPage fetches from API and saves to local DB', () async {
    when(() => remote.fetchContacts(limit: 20, skip: 0)).thenAnswer(
      (_) async => const [
        ContactModel(
          id: 1,
          firstName: 'John',
          lastName: 'Doe',
          email: 'john@example.com',
          phone: '123',
          image: '',
          syncStatus: SyncStatus.synced,
        ),
      ],
    );
    when(() => local.getContacts()).thenAnswer((_) async => []);
    when(() => local.upsertContacts(any())).thenAnswer((_) async {});

    final count = await repository.syncContactsPage(limit: 20, skip: 0);

    expect(count, 1);
    verify(() => remote.fetchContacts(limit: 20, skip: 0)).called(1);
    verify(() => local.upsertContacts(any())).called(1);
  });

  test('createContact saves locally and adds pending create job (offline path)', () async {
    when(() => local.upsertContact(any())).thenAnswer((_) async {});
    when(() => queue.putJob(any())).thenAnswer((_) async {});

    final created = await repository.createContact(
      firstName: 'Jane',
      lastName: 'Doe',
      email: 'jane@example.com',
      phone: '999',
    );

    expect(created.firstName, 'Jane');
    expect(created.syncStatus, SyncStatus.pending);
    expect(created.id, isNegative); // local temp id

    verify(() => local.upsertContact(any())).called(1);
    verify(() => queue.putJob(any())).called(1);
    verifyNever(() => remote.createContact(any()));
  });

  test('conflict: create then edit keeps one create job with latest data', () async {
    when(() => local.upsertContact(any())).thenAnswer((_) async {});
    when(() => queue.getJobsForContact(1)).thenAnswer(
      (_) async => [
        SyncJobModel(
          id: 'job1',
          contactId: 1,
          operation: SyncOperation.create,
          payload: const {'id': 1, 'firstName': 'Old'},
          status: SyncJobStatus.pending,
          retryCount: 0,
          createdAtMs: 1,
        ),
      ],
    );
    when(() => queue.putJob(any())).thenAnswer((_) async {});

    final updated = await repository.updateContact(
      const Contact(
        id: 1,
        firstName: 'New',
        lastName: 'Name',
        email: 'new@example.com',
        phone: '555',
        image: '',
        syncStatus: SyncStatus.pending,
      ),
    );

    expect(updated.firstName, 'New');
    expect(updated.syncStatus, SyncStatus.pending);

    // Should update existing create job, not add a new update job.
    final captured = verify(() => queue.putJob(captureAny())).captured;
    expect(captured.length, 1);
    final savedJob = captured.first as SyncJobModel;
    expect(savedJob.operation, SyncOperation.create);
    expect(savedJob.payload?['firstName'], 'New');
    verifyNever(() => queue.deleteJob(any()));
  });

  test('conflict: create then delete drops jobs and deletes local contact', () async {
    when(() => local.deleteContact(1)).thenAnswer((_) async {});
    when(() => queue.getJobsForContact(1)).thenAnswer(
      (_) async => [
        SyncJobModel(
          id: 'job1',
          contactId: 1,
          operation: SyncOperation.create,
          payload: const {'id': 1},
          status: SyncJobStatus.pending,
          retryCount: 0,
          createdAtMs: 1,
        ),
      ],
    );
    when(() => queue.deleteJobsForContact(1)).thenAnswer((_) async {});

    await repository.deleteContact(1);

    verify(() => local.deleteContact(1)).called(1);
    verify(() => queue.deleteJobsForContact(1)).called(1);
    // No delete job should be added.
    verifyNever(() => queue.putJob(any()));
  });

  test('conflict: edit then delete keeps only delete job', () async {
    when(() => local.deleteContact(1)).thenAnswer((_) async {});
    when(() => queue.getJobsForContact(1)).thenAnswer(
      (_) async => [
        SyncJobModel(
          id: 'job-update',
          contactId: 1,
          operation: SyncOperation.update,
          payload: const {'id': 1},
          status: SyncJobStatus.pending,
          retryCount: 0,
          createdAtMs: 1,
        ),
      ],
    );
    when(() => queue.deleteJobsForContact(1)).thenAnswer((_) async {});
    when(() => queue.putJob(any())).thenAnswer((_) async {});

    await repository.deleteContact(1);

    verify(() => local.deleteContact(1)).called(1);
    verify(() => queue.deleteJobsForContact(1)).called(1);

    final captured = verify(() => queue.putJob(captureAny())).captured;
    expect(captured.length, 1);
    final savedJob = captured.first as SyncJobModel;
    expect(savedJob.operation, SyncOperation.delete);
    expect(savedJob.contactId, 1);
  });
}
