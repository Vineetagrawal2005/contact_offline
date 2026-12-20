import 'package:dio/dio.dart';

/// Creates a Dio client with base URL and timeouts.
///
/// Timeouts make sure the app does not wait forever when the network is bad.
Dio createDioClient() {
  return Dio(
    BaseOptions(
      baseUrl: 'https://dummyjson.com',
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
      sendTimeout: const Duration(seconds: 10),
      headers: {'Content-Type': 'application/json'},
    ),
  );
}
