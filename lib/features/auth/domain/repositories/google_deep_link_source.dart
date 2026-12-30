/// Port for incoming deep links (cold-start initial link + warm
/// stream). The data layer adapts the platform plugin; tests fake it.
abstract interface class GoogleDeepLinkSource {
  /// Link that cold-started the app, if any. Throws when the
  /// platform implementation is unavailable (widget tests,
  /// unsupported desktop) — callers probe with this before
  /// subscribing to [links], whose activation errors are reported
  /// through FlutterError and cannot be caught.
  Future<Uri?> initialLink();

  /// Links delivered while the app is running.
  Stream<Uri> get links;
}
