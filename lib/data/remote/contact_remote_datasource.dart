import 'package:dio/dio.dart';

import '../../domain/errors/failures.dart';
import '../models/contact_model.dart';

/// Remote data source that talks to dummyjson.com.
///
/// This class only knows about HTTP and JSON.
/// It does NOT save anything locally.
class ContactRemoteDataSource {
  final Dio dio;

  ContactRemoteDataSource(this.dio);

  /// Fetches a page of users.
  Future<List<ContactModel>> fetchContacts({
    required int limit,
    required int skip,
  }) async {
    try {
      final response = await dio.get(
        '/users',
        queryParameters: {'limit': limit, 'skip': skip},
      );
      final data = response.data as Map<String, dynamic>;
      final users = (data['users'] as List<dynamic>? ?? []);
      return users
          .map((item) => ContactModel.fromJson(item as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw _mapDioException(e);
    }
  }

  /// Searches users by name/email text using the API.
  Future<List<ContactModel>> searchContacts({required String query}) async {
    try {
      final response = await dio.get(
        '/users/search',
        queryParameters: {'q': query},
      );
      final data = response.data as Map<String, dynamic>;
      final users = (data['users'] as List<dynamic>? ?? []);
      return users
          .map((item) => ContactModel.fromJson(item as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw _mapDioException(e);
    }
  }

  /// Fetches one user by id.
  Future<ContactModel> fetchContact(int id) async {
    try {
      final response = await dio.get('/users/$id');
      return ContactModel.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw _mapDioException(e);
    }
  }

  /// Simulates creating a contact on the server.
  /// dummyjson returns a fake success response (it does not really save).
  Future<ContactModel> createContact(ContactModel contact) async {
    try {
      final response = await dio.post('/users/add', data: {
        'firstName': contact.firstName,
        'lastName': contact.lastName,
        'email': contact.email,
        'phone': contact.phone,
        'image': contact.image,
      });
      return ContactModel.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw _mapDioException(e);
    }
  }

  /// Simulates updating a contact on the server.
  Future<ContactModel> updateContact(ContactModel contact) async {
    try {
      final response = await dio.put('/users/${contact.id}', data: {
        'firstName': contact.firstName,
        'lastName': contact.lastName,
        'email': contact.email,
        'phone': contact.phone,
        'image': contact.image,
      });
      return ContactModel.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw _mapDioException(e);
    }
  }

  /// Simulates deleting a contact on the server.
  Future<void> deleteContact(int id) async {
    try {
      await dio.delete('/users/$id');
    } on DioException catch (e) {
      throw _mapDioException(e);
    }
  }

  /// Converts Dio errors into typed failures.
  Failure _mapDioException(DioException e) {
    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.sendTimeout ||
        e.type == DioExceptionType.receiveTimeout) {
      return const TimeoutFailure();
    }

    if (e.type == DioExceptionType.badResponse) {
      return const ServerFailure();
    }

    // connectionError, unknown, cancel, etc. are treated as network problems.
    return const NetworkFailure();
  }
}
