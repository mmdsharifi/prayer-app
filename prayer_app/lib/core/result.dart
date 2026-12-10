/// A value or a failure with a reason. Repositories return this instead of
/// throwing or silently swallowing errors (spec 000 §12.1).
sealed class Result<T> {
  const Result();

  /// The value, or null on failure.
  T? get valueOrNull => switch (this) {
    Ok<T>(:final value) => value,
    Failure<T>() => null,
  };

  bool get isOk => this is Ok<T>;
}

final class Ok<T> extends Result<T> {
  final T value;
  const Ok(this.value);
  @override
  String toString() => 'Ok($value)';
}

final class Failure<T> extends Result<T> {
  final String reason;
  final Object? error;
  const Failure(this.reason, [this.error]);
  @override
  String toString() => 'Failure($reason)';
}
