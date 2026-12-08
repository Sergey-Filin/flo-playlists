/// What went wrong while loading from FLO. The UI maps each kind to a
/// localized message, so no user-facing text lives in the data layer.
enum FloErrorKind { network, timeout, notFound, badResponse }

class FloException implements Exception {
  const FloException(this.kind, [this.detail]);

  final FloErrorKind kind;

  /// Diagnostic detail for logs, never shown to the user.
  final String? detail;

  bool get notFound => kind == FloErrorKind.notFound;

  @override
  String toString() =>
      'FloException(${kind.name}${detail == null ? '' : ': $detail'})';
}
