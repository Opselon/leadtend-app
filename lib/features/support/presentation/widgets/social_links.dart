import 'package:leadtend_app/core/design_system/design_system.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// LeadTend's official social profiles (@leadtendtech). Public brand
/// links, shown in Support and More; they open externally.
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
              onPressed: () => launchUrl(
                Uri.parse(url),
                mode: LaunchMode.externalApplication,
              ),
            ),
        ],
      ),
    );
  }
}
