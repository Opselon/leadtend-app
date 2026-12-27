import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/core/config/app_config.dart';
import 'package:leadtend_app/core/design_system/design_system.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/support/domain/entities/support.dart';
import 'package:leadtend_app/features/support/domain/usecases/support_usecases.dart';
import 'package:leadtend_app/features/support/presentation/controllers/support_controller.dart';
import 'package:leadtend_app/features/support/presentation/widgets/contact_form.dart';
import 'package:leadtend_app/features/support/presentation/widgets/social_links.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// Public support + legal. Channels and documents are exactly what the
/// backend publishes; channels without an official value are grouped as
/// unavailable instead of pretending to exist.
class SupportPage extends ConsumerWidget {
  const SupportPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final channels = ref.watch(supportChannelsProvider);
    final legal = ref.watch(legalDocumentsProvider);
    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(supportChannelsProvider);
        ref.invalidate(legalDocumentsProvider);
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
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
                  FadeSlideIn(
                    child: channels.when(
                      data: (data) => _ChannelsCard(data: data),
                      loading: () => const SectionCard(
                        title: 'Contact',
                        child: SkeletonList(rows: 3, shrinkWrap: true),
                      ),
                      error: (error, _) => SectionCard(
                        title: 'Contact',
                        child: ErrorState(
                          failure: error is Failure
                              ? error
                              : UnknownFailure(error.toString()),
                          onRetry: () =>
                              ref.invalidate(supportChannelsProvider),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  FadeSlideIn(
                    index: 1,
                    child: SectionCard(
                      title: 'Online support chat',
                      subtitle: 'Message the LeadTend team in the app',
                      child: Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          FilledButton.icon(
                            onPressed: () => context.push('/support/chat'),
                            icon: const Icon(Icons.forum_outlined),
                            label: const Text('Open support chat'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const FadeSlideIn(index: 2, child: LeadTendSocialsCard()),
                  const SizedBox(height: 16),
                  const FadeSlideIn(index: 3, child: ContactForm()),
                  const SizedBox(height: 16),
                  FadeSlideIn(
                    index: 4,
                    child: SectionCard(
                      title: 'Legal documents',
                      subtitle: 'Published verbatim by LeadTend',
                      child: legal.when(
                        data: (data) => Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            StatusChip(status: 'Version ${data.version}'),
                            const SizedBox(height: 8),
                            for (final document in data.documents)
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: const Icon(Icons.description_outlined),
                                title: Text(document.title),
                                subtitle: Text(
                                  'Version ${document.version ?? '—'}'
                                  '${document.mandatory ? ' · Required' : ''}',
                                ),
                                trailing: const Icon(Icons.chevron_right),
                                onTap: () =>
                                    context.push('/legal/${document.key}'),
                              ),
                          ],
                        ),
                        loading: () =>
                            const SkeletonList(rows: 3, shrinkWrap: true),
                        error: (error, _) => ErrorState(
                          failure: error is Failure
                              ? error
                              : UnknownFailure(error.toString()),
                          onRetry: () => ref.invalidate(legalDocumentsProvider),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

typedef _Channel = ({
  IconData icon,
  String label,
  String? value,
  String? uri,
  String? route,
});

class _ChannelsCard extends StatelessWidget {
  const _ChannelsCard({required this.data});
  final SupportChannels data;

  String? _absolute(String? url) {
    if (url == null) return null;
    return url.startsWith('http') ? url : '${AppConfig.apiBaseUrl}$url';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final all = <_Channel>[
      (
        icon: Icons.mail_outline,
        label: 'Support email',
        value: data.supportEmail,
        uri: data.supportEmail == null ? null : 'mailto:${data.supportEmail}',
        route: null,
      ),
      (
        icon: Icons.privacy_tip_outlined,
        label: 'Privacy email',
        value: data.privacyEmail,
        uri: data.privacyEmail == null ? null : 'mailto:${data.privacyEmail}',
        route: null,
      ),
      (
        icon: Icons.phone_outlined,
        label: 'Phone',
        value: data.supportPhone,
        uri: data.supportPhone == null
            ? null
            : 'tel:${data.supportPhone!.replaceAll(' ', '')}',
        route: null,
      ),
      (
        icon: Icons.chat_outlined,
        label: 'WhatsApp',
        value: data.whatsappUrl,
        uri: data.whatsappUrl,
        route: null,
      ),
      (
        icon: Icons.send_outlined,
        label: 'Telegram',
        value: data.telegramUrl,
        uri: data.telegramUrl,
        route: null,
      ),
      (
        icon: Icons.camera_alt_outlined,
        label: 'Instagram',
        value: data.instagramUrl,
        uri: data.instagramUrl,
        route: null,
      ),
      (
        icon: Icons.schedule_outlined,
        label: 'Support hours',
        value: data.supportHours,
        uri: null,
        route: null,
      ),
      (
        icon: Icons.support_agent_outlined,
        label: 'Contact form',
        value: data.contactFormUrl,
        uri: _absolute(data.contactFormUrl),
        route: null,
      ),
      (
        icon: Icons.event_outlined,
        label: 'Book a meeting',
        value: data.bookingUrl,
        uri: null,
        route: '/book',
      ),
      (
        icon: Icons.help_outline,
        label: 'Help center',
        value: data.helpUrl,
        uri: _absolute(data.helpUrl),
        route: null,
      ),
    ];
    final available = [
      for (final c in all)
        if (c.value != null && c.value!.isNotEmpty) c,
    ];
    final unavailable = [
      for (final c in all)
        if (c.value == null || c.value!.isEmpty) c,
    ];
    return SectionCard(
      title: 'Contact',
      subtitle: data.operator,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (data.note != null) ...[
            Text(
              data.note!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
          ],
          for (final channel in available) _ChannelTile(channel: channel),
          if (unavailable.isNotEmpty) ...[
            const Divider(height: 28),
            Text(
              'Not available yet: '
              '${unavailable.map((c) => c.label).join(', ')}. '
              'LeadTend only publishes official channels.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ChannelTile extends StatelessWidget {
  const _ChannelTile({required this.channel});
  final _Channel channel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    void open() {
      if (channel.route != null) {
        context.push(channel.route!);
      } else if (channel.uri != null) {
        launchUrl(
          Uri.parse(channel.uri!),
          mode: LaunchMode.externalApplication,
        );
      }
    }

    final actionable = channel.route != null || channel.uri != null;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: theme.colorScheme.primary.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(LtRadius.control),
        ),
        child: Icon(channel.icon, color: theme.colorScheme.primary, size: 21),
      ),
      title: Text(channel.label),
      subtitle: Text(channel.value!, overflow: TextOverflow.ellipsis),
      trailing: actionable
          ? Icon(
              channel.route != null ? Icons.chevron_right : Icons.open_in_new,
              size: 19,
            )
          : null,
      onTap: actionable ? open : null,
    );
  }
}

class LegalDocumentPage extends ConsumerWidget {
  const LegalDocumentPage({super.key, required this.documentKey});
  final String documentKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final document = ref.watch(legalDocumentProvider(documentKey));
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Legal document')),
      body: document.when(
        data: (data) {
          final blocks = legalBlocks(data.bodyMarkdown);
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              PageBody(
                maxWidth: 820,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(data.title, style: theme.textTheme.headlineSmall),
                    const SizedBox(height: 10),
                    StatusChip(status: 'Version ${data.version ?? '—'}'),
                    const SizedBox(height: 22),
                    for (final block in blocks)
                      Padding(
                        padding: EdgeInsets.only(
                          bottom: switch (block.kind) {
                            LegalBlockKind.heading => 10,
                            LegalBlockKind.subheading => 8,
                            LegalBlockKind.bullet => 4,
                            LegalBlockKind.paragraph => 12,
                          },
                          top: block.kind == LegalBlockKind.subheading ? 14 : 0,
                          left: block.kind == LegalBlockKind.bullet ? 14 : 0,
                        ),
                        child: SelectableText(
                          block.kind == LegalBlockKind.bullet
                              ? '•  ${block.text}'
                              : block.text,
                          style: switch (block.kind) {
                            LegalBlockKind.heading =>
                              theme.textTheme.titleLarge,
                            LegalBlockKind.subheading =>
                              theme.textTheme.titleMedium,
                            _ => theme.textTheme.bodyLarge?.copyWith(
                              height: 1.6,
                            ),
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
        loading: () => const Padding(
          padding: EdgeInsets.all(20),
          child: PageBody(maxWidth: 820, child: SkeletonList(rows: 6)),
        ),
        error: (error, _) => ErrorState(
          failure: error is Failure ? error : UnknownFailure(error.toString()),
          onRetry: () => ref.invalidate(legalDocumentProvider(documentKey)),
        ),
      ),
    );
  }
}

/// Humanized group label helper for support screens.
String supportGroupLabel(String? group) => Fmt.humanize(group);
