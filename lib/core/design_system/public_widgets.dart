import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/core/bookmarks/bookmarks.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/domain/bookmark.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// Shared public-surface widgets used by explore, services, support
/// and customer pages. They live in the design system so features
/// never import each other's presentation layer (architecture guard:
/// cross-feature imports use barrels, graph stays acyclic).

/// Seam over the platform share sheet (share_plus 13 API), injectable in
/// tests so share invocation is verified without a native dialog.
typedef ShareInvoker = Future<ShareResult> Function(ShareParams params);

/// Opens the native share sheet for [text] via share_plus 13
/// (`SharePlus.instance.share`). Returns the platform [ShareResult] —
/// including [ShareResultStatus.unavailable] on platforms with no share
/// dialog — instead of pretending the share happened.
Future<ShareResult> shareText(
  String text, {
  String? subject,
  ShareInvoker? share,
}) {
  final invoke = share ?? SharePlus.instance.share;
  return invoke(ShareParams(text: text, subject: subject));
}

Future<void> openExternal(String url) async {
  await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
}

/// Bookmark toggle backed by the shared device-local bookmarks.
class BookmarkButton extends ConsumerWidget {
  const BookmarkButton({super.key, required this.bookmark});
  final Bookmark bookmark;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = ref.watch(
      bookmarksProvider.select(
        (list) => list.any((b) => b.key == bookmark.key),
      ),
    );
    return IconButton(
      tooltip: saved ? 'Remove bookmark' : 'Bookmark',
      icon: Icon(saved ? Icons.bookmark : Icons.bookmark_border),
      onPressed: () async {
        try {
          await ref.read(bookmarksProvider.notifier).toggle(bookmark);
        } on Object {
          if (context.mounted) {
            showSnack(context, 'Could not save bookmark on this device');
          }
          return;
        }
        if (context.mounted) {
          showSnack(context, saved ? 'Bookmark removed' : 'Saved to bookmarks');
        }
      },
    );
  }
}

/// LeadTend's official social profiles (@leadtendtech). Public brand
/// links, shown in Explore, About, Support and More; they open
/// externally.
abstract final class LeadTendSocials {
  static const instagram = 'https://www.instagram.com/leadtendtech';
  static const facebook = 'https://www.facebook.com/leadtendtech';
  static const x = 'https://x.com/leadtendtech';
}

class LeadTendSocialsCard extends StatelessWidget {
  const LeadTendSocialsCard({super.key});

  @override
  Widget build(BuildContext context) {
    const links = <(IconData, String, String)>[
      (Icons.camera_alt_outlined, 'Instagram', LeadTendSocials.instagram),
      (Icons.thumb_up_alt_outlined, 'Facebook', LeadTendSocials.facebook),
      (Icons.alternate_email_outlined, 'X', LeadTendSocials.x),
    ];
    return SectionCard(
      title: 'LeadTend on social media',
      subtitle: '@leadtendtech — product news and guides',
      child: Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          for (final (icon, label, url) in links)
            ActionChip(
              avatar: Icon(icon, size: 18),
              label: Text(label),
              onPressed: () => openExternal(url),
            ),
        ],
      ),
    );
  }
}
