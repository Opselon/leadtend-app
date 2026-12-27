import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/core/config/app_config.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/support/presentation/controllers/support_controller.dart';
import 'package:url_launcher/url_launcher.dart';

class SupportPage extends ConsumerWidget {
  const SupportPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final channels = ref.watch(supportChannelsProvider);
    final legal = ref.watch(legalDocumentsProvider);
    return ListView(
      padding: const EdgeInsets.only(bottom: 28),
      children: [
        const PageHeader(
          title: 'Support',
          subtitle: 'Official LeadTend channels and legal documents',
        ),
        PageBody(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                channels.when(
                  data: (data) => SectionCard(
                    title: 'Contact',
                    subtitle: data.operator,
                    child: Column(
                      children: [
                        if (data.note != null) ...[
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(data.note!),
                          ),
                          const SizedBox(height: 12),
                        ],
                        _ChannelTile(
                          icon: Icons.mail_outline,
                          label: 'Support email',
                          value: data.supportEmail,
                          uri: data.supportEmail == null
                              ? null
                              : 'mailto:${data.supportEmail}',
                        ),
                        _ChannelTile(
                          icon: Icons.privacy_tip_outlined,
                          label: 'Privacy email',
                          value: data.privacyEmail,
                          uri: data.privacyEmail == null
                              ? null
                              : 'mailto:${data.privacyEmail}',
                        ),
                        _ChannelTile(
                          icon: Icons.phone_outlined,
                          label: 'Phone',
                          value: data.supportPhone,
                          uri: data.supportPhone == null
                              ? null
                              : 'tel:${data.supportPhone!.replaceAll(' ', '')}',
                        ),
                        _ChannelTile(
                          icon: Icons.chat_outlined,
                          label: 'WhatsApp',
                          value: data.whatsappUrl,
                          uri: data.whatsappUrl,
                        ),
                        _ChannelTile(
                          icon: Icons.send_outlined,
                          label: 'Telegram',
                          value: data.telegramUrl,
                          uri: data.telegramUrl,
                        ),
                        _ChannelTile(
                          icon: Icons.camera_alt_outlined,
                          label: 'Instagram',
                          value: data.instagramUrl,
                          uri: data.instagramUrl,
                        ),
                        _ChannelTile(
                          icon: Icons.schedule_outlined,
                          label: 'Support hours',
                          value: data.supportHours,
                        ),
                        _ChannelTile(
                          icon: Icons.support_agent_outlined,
                          label: 'Contact form',
                          value: data.contactFormUrl,
                          uri: _absolute(data.contactFormUrl),
                        ),
                        _ChannelTile(
                          icon: Icons.event_outlined,
                          label: 'Book a meeting',
                          value: data.bookingUrl,
                          uri: _absolute(data.bookingUrl),
                        ),
                        _ChannelTile(
                          icon: Icons.help_outline,
                          label: 'Help center',
                          value: data.helpUrl,
                          uri: _absolute(data.helpUrl),
                        ),
                      ],
                    ),
                  ),
                  loading: () => const SectionCard(
                    title: 'Contact',
                    child: LoadingState(),
                  ),
                  error: (error, _) => SectionCard(
                    title: 'Contact',
                    child: ErrorState(
                      failure: error is Failure
                          ? error
                          : UnknownFailure(error.toString()),
                      onRetry: () => ref.invalidate(supportChannelsProvider),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                SectionCard(
                  title: 'Legal documents',
                  child: legal.when(
                    data: (data) => Column(
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text('Version ${data.version}'),
                        ),
                        const SizedBox(height: 8),
                        for (final document in data.documents)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(
                              Icons.description_outlined,
                            ),
                            title: Text(document.title),
                            subtitle: Text(
                              'Version ${document.version ?? '—'}'
                              '${document.mandatory ? ' · Required' : ''}',
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => context.push('/legal/${document.key}'),
                          ),
                      ],
                    ),
                    loading: () => const LoadingState(),
                    error: (error, _) => ErrorState(
                      failure: error is Failure
                          ? error
                          : UnknownFailure(error.toString()),
                      onRetry: () => ref.invalidate(legalDocumentsProvider),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  String? _absolute(String? url) {
    if (url == null) return null;
    return url.startsWith('http') ? url : '${AppConfig.apiBaseUrl}$url';
  }
}

class _ChannelTile extends StatelessWidget {
  const _ChannelTile({
    required this.icon,
    required this.label,
    required this.value,
    this.uri,
  });
  final IconData icon;
  final String label;
  final String? value;
  final String? uri;

  @override
  Widget build(BuildContext context) {
    final available = value != null && value!.isNotEmpty;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon),
      title: Text(label),
      subtitle: Text(available ? value! : 'Unavailable'),
      trailing: uri == null
          ? null
          : IconButton(
              tooltip: 'Open $label',
              icon: const Icon(Icons.open_in_new),
              onPressed: () => launchUrl(
                Uri.parse(uri!),
                mode: LaunchMode.externalApplication,
              ),
            ),
      onTap: uri == null
          ? null
          : () => launchUrl(
                Uri.parse(uri!),
                mode: LaunchMode.externalApplication,
              ),
    );
  }
}

class LegalDocumentPage extends ConsumerWidget {
  const LegalDocumentPage({super.key, required this.documentKey});
  final String documentKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final document = ref.watch(legalDocumentProvider(documentKey));
    return Scaffold(
      appBar: AppBar(title: const Text('Legal document')),
      body: document.when(
        data: (data) {
          final lines = _plainLines(data.bodyMarkdown);
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              PageBody(
                maxWidth: 860,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      data.title,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 6),
                    Text('Version ${data.version ?? '—'}'),
                    const SizedBox(height: 18),
                    for (final line in lines)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: SelectableText(line),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
        loading: () => const LoadingState(),
        error: (error, _) => ErrorState(
          failure: error is Failure ? error : UnknownFailure(error.toString()),
          onRetry: () => ref.invalidate(legalDocumentProvider(documentKey)),
        ),
      ),
    );
  }

  List<String> _plainLines(String markdown) {
    // Imported lazily through a tiny local copy to keep the page simple;
    // the canonical implementation is legalPlainLines in the domain layer.
    return markdown
        .split('\n')
        .map(
          (line) => line
              .trim()
              .replaceAll(RegExp(r'^#{1,6}\s*'), '')
              .replaceAll(RegExp(r'^[-*]\s+'), '• ')
              .replaceAll('**', '')
              .replaceAll('`', ''),
        )
        .where((line) => line.isNotEmpty)
        .toList();
  }
}

/// Humanized group label helper for support screens.
String supportGroupLabel(String? group) => Fmt.humanize(group);
