/// Base class for all expected errors in the app.
///
/// UI layers show [message] to the user - never raw exceptions.
sealed class Failure {
  final String message;
  const Failure(this.message);

  @override
  String toString() => '$runtimeType: $message';
}

/// Local database errors.
class DatabaseFailure extends Failure {
  const DatabaseFailure(super.message);
}

/// Network / cloud (Supabase) errors.
class NetworkFailure extends Failure {
  const NetworkFailure(super.message);
}

/// Missing or invalid configuration (e.g. absent .env values).
class ConfigFailure extends Failure {
  const ConfigFailure(super.message);
}

/// Anything unexpected.
class UnknownFailure extends Failure {
  const UnknownFailure(super.message);
}

/// Authentication / account errors.
class AuthFailure extends Failure {
  const AuthFailure(super.message);
}

/// Requested record does not exist (or is soft-deleted).
class NotFoundFailure extends Failure {
  const NotFoundFailure(super.message);
}

/// User-fixable input validation errors (e.g. duplicate names).
class ValidationFailure extends Failure {
  const ValidationFailure(super.message);
}



