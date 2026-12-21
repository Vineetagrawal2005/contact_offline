import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/local/app_database.dart';
import '../../data/local/contact_local_datasource.dart';
import '../../data/local/sync_queue_local_datasource.dart';
import '../../data/remote/contact_remote_datasource.dart';
import '../../data/remote/dio_client.dart';
import '../../data/repositories/contact_repository_impl.dart';
import '../../data/sync/sync_service.dart';
import '../../domain/entities/contact.dart';
import '../../domain/repositories/contact_repository.dart';

/// Provides the opened Hive database.
/// This is overridden in main.dart after the database is opened.
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  throw UnimplementedError('appDatabaseProvider must be overridden in main.dart');
});

/// Provides the Dio HTTP client.
final dioProvider = Provider<Dio>((ref) {
  return createDioClient();
});

/// Provides the remote datasource (API).
final contactRemoteDataSourceProvider = Provider<ContactRemoteDataSource>((ref) {
  final dio = ref.watch(dioProvider);
  return ContactRemoteDataSource(dio);
});

/// Provides the local datasource (Hive).
final contactLocalDataSourceProvider = Provider<ContactLocalDataSource>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return ContactLocalDataSource(db);
});

/// Provides the sync queue local datasource (Hive).
final syncQueueLocalDataSourceProvider = Provider<SyncQueueLocalDataSource>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return SyncQueueLocalDataSource(db);
});

/// Provides the repository used by the UI.
/// Widgets should depend on this, not on datasources directly.
final contactRepositoryProvider = Provider<ContactRepository>((ref) {
  final remote = ref.watch(contactRemoteDataSourceProvider);
  final local = ref.watch(contactLocalDataSourceProvider);
  final queue = ref.watch(syncQueueLocalDataSourceProvider);
  return ContactRepositoryImpl(
    remoteDataSource: remote,
    localDataSource: local,
    queueDataSource: queue,
  );
});

/// Loads one contact by id from local DB.
final contactDetailProvider = FutureProvider.family<Contact?, int>((ref, id) async {
  final repo = ref.watch(contactRepositoryProvider);
  return repo.getLocalContactById(id);
});

/// Sync service that flushes queued jobs when connectivity returns.
final syncServiceProvider = Provider<SyncService>((ref) {
  final service = SyncService(
    remoteDataSource: ref.watch(contactRemoteDataSourceProvider),
    localDataSource: ref.watch(contactLocalDataSourceProvider),
    queueDataSource: ref.watch(syncQueueLocalDataSourceProvider),
  );
  service.start();
  ref.onDispose(() {
    service.dispose();
  });
  return service;
});
