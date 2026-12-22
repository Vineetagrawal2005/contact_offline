import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';

import '../../domain/entities/contact.dart';
import '../local/contact_local_datasource.dart';
import '../local/sync_queue_local_datasource.dart';
import '../models/contact_model.dart';
import '../models/sync_job_model.dart';
import '../remote/contact_remote_datasource.dart';

/// Flushes queued offline changes when internet is available.
///
/// Backoff: 2s, 4s, 8s, 16s, 32s (max 5 tries).
class SyncService {
  final ContactRemoteDataSource remoteDataSource;
  final ContactLocalDataSource localDataSource;
  final SyncQueueLocalDataSource queueDataSource;
  final Connectivity connectivity;
  Future<void> Function()? onSyncFinished;
  final Future<void> Function(Duration duration) _wait;

  StreamSubscription<List<ConnectivityResult>>? _subscription;
  bool _isFlushing = false;

  SyncService({
    required this.remoteDataSource,
    required this.localDataSource,
    required this.queueDataSource,
    this.onSyncFinished,
    Connectivity? connectivity,
    Future<void> Function(Duration duration)? wait,
  })  : connectivity = connectivity ?? Connectivity(),
        _wait = wait ?? Future.delayed;

  void start() {
    // Listen for connectivity changes and flush when online.
    _subscription = connectivity.onConnectivityChanged.listen((results) {
      final isOnline = results.any((r) => r != ConnectivityResult.none);
      if (isOnline) {
        flushPending();
      }
    });

    // Also try once at startup.
    flushPending();
  }

  Future<void> dispose() async {
    await _subscription?.cancel();
  }

  /// Retries jobs that were marked as failed.
  Future<void> retryFailed() async {
    final jobs = await queueDataSource.getAllJobs();
    for (final job in jobs) {
      if (job.status == SyncJobStatus.failed) {
        await queueDataSource.putJob(
          job.copyWith(status: SyncJobStatus.pending, retryCount: 0),
        );
      }
    }
    await flushPending();
  }

  /// Processes pending jobs in order.
  Future<void> flushPending() async {
    if (_isFlushing) return;
    _isFlushing = true;
    var changed = false;
    try {
      final online = await _hasInternet();
      if (!online) return;

      final jobs = await queueDataSource.getAllJobs();
      for (final job in jobs) {
        if (job.status == SyncJobStatus.failed) continue;
        final didSync = await _processJob(job);
        if (didSync) changed = true;
      }
    } catch (_) {
      // Ignore sync errors here; jobs stay pending/failed for retry.
    } finally {
      _isFlushing = false;
    }

    if (changed && onSyncFinished != null) {
      await onSyncFinished!();
    }
  }

  Future<bool> _hasInternet() async {
    final results = await connectivity.checkConnectivity();
    return results.any((r) => r != ConnectivityResult.none);
  }

  Future<bool> _processJob(SyncJobModel job) async {
    try {
      if (job.operation == SyncOperation.create) {
        final payload = job.payload ?? {};
        final model = ContactModel.fromMap(payload);
        final created = await remoteDataSource.createContact(model);

        // Replace local temp contact with server contact (keep synced).
        await localDataSource.deleteContact(job.contactId);
        await localDataSource.upsertContact(
          ContactModel(
            id: created.id,
            firstName: created.firstName,
            lastName: created.lastName,
            email: created.email,
            phone: created.phone,
            image: created.image.isNotEmpty ? created.image : model.image,
            syncStatus: SyncStatus.synced,
          ),
        );
        await queueDataSource.deleteJob(job.id);
        return true;
      }

      if (job.operation == SyncOperation.update) {
        final payload = job.payload ?? {};
        final model = ContactModel.fromMap(payload);
        await remoteDataSource.updateContact(model);
        await localDataSource.upsertContact(
          ContactModel(
            id: model.id,
            firstName: model.firstName,
            lastName: model.lastName,
            email: model.email,
            phone: model.phone,
            image: model.image,
            syncStatus: SyncStatus.synced,
          ),
        );
        await queueDataSource.deleteJob(job.id);
        return true;
      }

      if (job.operation == SyncOperation.delete) {
        await remoteDataSource.deleteContact(job.contactId);
        await queueDataSource.deleteJob(job.id);
        return true;
      }

      return false;
    } catch (_) {
      return await _handleFailure(job);
    }
  }

  Future<bool> _handleFailure(SyncJobModel job) async {
    final newRetryCount = job.retryCount + 1;

    if (newRetryCount >= 5) {
      // Max tries reached: mark job failed and mark contact failed (if exists).
      await queueDataSource.putJob(
        job.copyWith(status: SyncJobStatus.failed, retryCount: newRetryCount),
      );
      final contact = await localDataSource.getContactById(job.contactId);
      if (contact != null) {
        await localDataSource.upsertContact(
          ContactModel.fromEntity(
            contact.toEntity().copyWith(syncStatus: SyncStatus.failed),
          ),
        );
      }
      return true; // status changed
    }

    // Save retry count and wait with exponential backoff: 2s,4s,8s,16s...
    await queueDataSource.putJob(
      job.copyWith(status: SyncJobStatus.pending, retryCount: newRetryCount),
    );

    final delaySeconds = _backoffSeconds(newRetryCount);
    await _wait(Duration(seconds: delaySeconds));

    // Try again only if still online.
    final online = await _hasInternet();
    if (!online) return false;

    final latest = (await queueDataSource.getJobsForContact(job.contactId))
        .where((j) => j.id == job.id)
        .toList();
    if (latest.isEmpty) return false; // job was removed/replaced
    return await _processJob(latest.first);
  }

  int _backoffSeconds(int retryCount) {
    // retryCount 1 -> 2s, 2 -> 4s, 3 -> 8s, 4 -> 16s
    switch (retryCount) {
      case 1:
        return 2;
      case 2:
        return 4;
      case 3:
        return 8;
      case 4:
        return 16;
      default:
        return 16;
    }
  }
}
