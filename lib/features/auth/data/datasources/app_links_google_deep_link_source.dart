import 'package:app_links/app_links.dart';
import 'package:leadtend_app/features/auth/domain/repositories/google_deep_link_source.dart';

/// [GoogleDeepLinkSource] over the app_links plugin. Android needs
/// the intent-filter plus `flutter_deeplinking_enabled=false` in the
/// manifest (so Flutter's default deep linking does not also try to
/// route the custom scheme through go_router); iOS needs the
/// CFBundleURLTypes scheme in Info.plist.
final class AppLinksGoogleDeepLinkSource implements GoogleDeepLinkSource {
  AppLinksGoogleDeepLinkSource([AppLinks? appLinks])
    : _appLinks = appLinks ?? AppLinks();
  final AppLinks _appLinks;

  @override
  Future<Uri?> initialLink() => _appLinks.getInitialLink();

  @override
  Stream<Uri> get links => _appLinks.uriLinkStream;
}
