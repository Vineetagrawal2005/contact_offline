import 'package:hive/hive.dart';

import '../models/sync_job_model.dart';
import 'app_database.dart';

/// Local datasource for the sync queue (Hive).
class SyncQueueLocalDataSource {
  final Box<dynamic> queueBox;

  SyncQueueLocalDataSource(AppDatabase database)
      : queueBox = database.syncQueueBox;

  Future<List<SyncJobModel>> getAllJobs() async {
    final jobs = queueBox.values
        .map((value) => SyncJobModel.fromMap(Map<dynamic, dynamic>.from(value as Map)))
        .toList();
    jobs.sort((a, b) => a.createdAtMs.compareTo(b.createdAtMs));
    return jobs;
  }

  Future<List<SyncJobModel>> getJobsForContact(int contactId) async {
    final all = await getAllJobs();
    return all.where((job) => job.contactId == contactId).toList();
  }

  Future<void> putJob(SyncJobModel job) async {
    await queueBox.put(job.id, job.toMap());
  }

  Future<void> deleteJob(String id) async {
    await queueBox.delete(id);
  }

  Future<void> deleteJobsForContact(int contactId) async {
    final jobs = await getJobsForContact(contactId);
    for (final job in jobs) {
      await queueBox.delete(job.id);
    }
  }
}
