import 'package:hive_flutter/hive_flutter.dart';

/// Local database using Hive.
///
/// Hive stores data in small "boxes" (like named shelves) on the device.
/// We use two boxes:
/// - [contactsBoxName]: stores contact records (the UI reads from here)
/// - [syncQueueBoxName]: stores pending sync jobs (survives app close)
class AppDatabase {
  static const String contactsBoxName = 'contacts';
  static const String syncQueueBoxName = 'sync_queue';

  final Box<dynamic> contactsBox;
  final Box<dynamic> syncQueueBox;

  AppDatabase({
    required this.contactsBox,
    required this.syncQueueBox,
  });

  /// Opens Hive and both boxes.
  /// Call this once when the app starts.
  static Future<AppDatabase> open() async {
    await Hive.initFlutter();
    final contactsBox = await Hive.openBox<dynamic>(contactsBoxName);
    final syncQueueBox = await Hive.openBox<dynamic>(syncQueueBoxName);
    return AppDatabase(
      contactsBox: contactsBox,
      syncQueueBox: syncQueueBox,
    );
  }

  /// Closes the boxes (useful in tests).
  Future<void> close() async {
    await contactsBox.close();
    await syncQueueBox.close();
  }
}
