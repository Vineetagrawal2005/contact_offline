import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:contact_offline/data/local/contact_local_datasource.dart';
import 'package:contact_offline/data/local/sync_queue_local_datasource.dart';
import 'package:contact_offline/data/models/contact_model.dart';
import 'package:contact_offline/data/models/sync_job_model.dart';
import 'package:contact_offline/data/remote/contact_remote_datasource.dart';
import 'package:contact_offline/data/sync/sync_service.dart';
import 'package:contact_offline/domain/entities/contact.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockRemoteDataSource extends Mock implements ContactRemoteDataSource {}

class MockLocalDataSource extends Mock implements ContactLocalDataSource {}

class MockQueueDataSource extends Mock implements SyncQueueLocalDataSource {}

class MockConnectivity extends Mock implements Connectivity {}

void main() {
  late MockRemoteDataSource remote;
  late MockLocalDataSource local;
  late MockQueueDataSource queue;
  late MockConnectivity connectivity;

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
    connectivity = MockConnectivity();

    when(() => connectivity.checkConnectivity())
        .thenAnswer((_) async => [ConnectivityResult.wifi]);
  });

  test('flushPending syncs a pending update job and marks contact synced', () async {
    final job = SyncJobModel(
      id: 'job1',
      contactId: 1,
      operation: SyncOperation.update,
      payload: const {
        'id': 1,
        'firstName': 'John',
        'lastName': 'Doe',
        'email': 'john@example.com',
        'phone': '123',
        'image': '',
        'syncStatus': 'pending',
      },
      status: SyncJobStatus.pending,
      retryCount: 0,
      createdAtMs: 1,
    );

    when(() => queue.getAllJobs()).thenAnswer((_) async => [job]);
    when(() => remote.updateContact(any())).thenAnswer(
      (_) async => const ContactModel(
        id: 1,
        firstName: 'John',
        lastName: 'Doe',
        email: 'john@example.com',
        phone: '123',
        image: '',
        syncStatus: SyncStatus.synced,
      ),
    );
    when(() => local.upsertContact(any())).thenAnswer((_) async {});
    when(() => queue.deleteJob('job1')).thenAnswer((_) async {});

    final service = SyncService(
      remoteDataSource: remote,
      localDataSource: local,
      queueDataSource: queue,
      connectivity: connectivity,
      wait: (_) async {},
    );

    await service.flushPending();

    verify(() => remote.updateContact(any())).called(1);
    verify(() => local.upsertContact(any())).called(1);
    verify(() => queue.deleteJob('job1')).called(1);
  });

  test('failure path: after 5 tries job becomes failed and contact marked failed',
      () async {
    // In-memory job that gets updated by putJob/getJobsForContact.
    SyncJobModel currentJob = SyncJobModel(
      id: 'job1',
      contactId: 1,
      operation: SyncOperation.update,
      payload: const {
        'id': 1,
        'firstName': 'John',
        'lastName': 'Doe',
        'email': 'john@example.com',
        'phone': '123',
        'image': '',
        'syncStatus': 'pending',
      },
      status: SyncJobStatus.pending,
      retryCount: 0,
      createdAtMs: 1,
    );

    when(() => queue.getAllJobs()).thenAnswer((_) async => [currentJob]);
    when(() => queue.getJobsForContact(1)).thenAnswer((_) async => [currentJob]);
    when(() => queue.putJob(any())).thenAnswer((invocation) async {
      currentJob = invocation.positionalArguments.first as SyncJobModel;
    });
    when(() => remote.updateContact(any())).thenThrow(Exception('network down'));
    when(() => local.getContactById(1)).thenAnswer(
      (_) async => const ContactModel(
        id: 1,
        firstName: 'John',
        lastName: 'Doe',
        email: 'john@example.com',
        phone: '123',
        image: '',
        syncStatus: SyncStatus.pending,
      ),
    );
    when(() => local.upsertContact(any())).thenAnswer((_) async {});

    final waits = <Duration>[];
    final service = SyncService(
      remoteDataSource: remote,
      localDataSource: local,
      queueDataSource: queue,
      connectivity: connectivity,
      wait: (duration) async {
        waits.add(duration);
      },
    );

    await service.flushPending();

    // Backoff delays used before retries: 2s, 4s, 8s, 16s (4 waits, 5 total attempts)
    expect(waits, const [
      Duration(seconds: 2),
      Duration(seconds: 4),
      Duration(seconds: 8),
      Duration(seconds: 16),
    ]);

    expect(currentJob.status, SyncJobStatus.failed);
    expect(currentJob.retryCount, 5);

    // Contact was marked failed for manual retry visibility.
    final captured = verify(() => local.upsertContact(captureAny())).captured;
    final lastSaved = captured.last as ContactModel;
    expect(lastSaved.syncStatus, SyncStatus.failed);
  });
}
