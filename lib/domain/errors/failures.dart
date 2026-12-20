/// Base class for typed failures used by the app.
///
/// The repository catches low-level errors (like Dio exceptions)
/// and returns/throws these instead, so UI never sees raw exceptions.
abstract class Failure {
  final String message;

  const Failure(this.message);

  @override
  String toString() => '$runtimeType: $message';
}

/// No internet connection or socket/network problem.
class NetworkFailure extends Failure {
  const NetworkFailure([super.message = 'No internet connection.']);
}

/// Server responded with an error status (like 500).
class ServerFailure extends Failure {
  const ServerFailure([super.message = 'Server error. Please try again.']);
}

/// Request took too long.
class TimeoutFailure extends Failure {
  const TimeoutFailure([super.message = 'Request timed out. Please try again.']);
}
