/// The kind of change that needs to be sent to the server.
enum SyncOperation { create, update, delete }

/// The current state of a sync job.
enum SyncJobStatus { pending, failed }

/// A single job in the sync queue.
///
/// We store this in Hive so pending changes survive app restarts.
class SyncJobModel {
  final String id;
  final int contactId;
  final SyncOperation operation;
  final Map<String, dynamic>? payload;
  final SyncJobStatus status;
  final int retryCount;
  final int createdAtMs;

  const SyncJobModel({
    required this.id,
    required this.contactId,
    required this.operation,
    required this.payload,
    required this.status,
    required this.retryCount,
    required this.createdAtMs,
  });

  factory SyncJobModel.fromMap(Map<dynamic, dynamic> map) {
    return SyncJobModel(
      id: (map['id'] ?? '').toString(),
      contactId: _toInt(map['contactId']),
      operation: _operationFromString((map['operation'] ?? 'update').toString()),
      payload: map['payload'] == null
          ? null
          : Map<String, dynamic>.from(map['payload'] as Map),
      status: _statusFromString((map['status'] ?? 'pending').toString()),
      retryCount: _toInt(map['retryCount']),
      createdAtMs: _toInt(map['createdAtMs']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'contactId': contactId,
      'operation': operation.name,
      'payload': payload,
      'status': status.name,
      'retryCount': retryCount,
      'createdAtMs': createdAtMs,
    };
  }

  SyncJobModel copyWith({
    String? id,
    int? contactId,
    SyncOperation? operation,
    Map<String, dynamic>? payload,
    bool clearPayload = false,
    SyncJobStatus? status,
    int? retryCount,
    int? createdAtMs,
  }) {
    return SyncJobModel(
      id: id ?? this.id,
      contactId: contactId ?? this.contactId,
      operation: operation ?? this.operation,
      payload: clearPayload ? null : (payload ?? this.payload),
      status: status ?? this.status,
      retryCount: retryCount ?? this.retryCount,
      createdAtMs: createdAtMs ?? this.createdAtMs,
    );
  }

  static int _toInt(dynamic value) {
    if (value is int) return value;
    return int.tryParse(value.toString()) ?? 0;
  }

  static SyncOperation _operationFromString(String value) {
    switch (value) {
      case 'create':
        return SyncOperation.create;
      case 'delete':
        return SyncOperation.delete;
      default:
        return SyncOperation.update;
    }
  }

  static SyncJobStatus _statusFromString(String value) {
    switch (value) {
      case 'failed':
        return SyncJobStatus.failed;
      default:
        return SyncJobStatus.pending;
    }
  }
}
