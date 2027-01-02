import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/design_system.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/content_business/domain/content_business_repository.dart';
import 'package:material_ui/material_ui.dart';

/// Staff content management: articles (create/edit/publish/
/// moderate), RSS feeds (register/poll/health/runs) and content
/// statistics. Every action is permission-gated in the UI and
/// enforced again by the backend; server errors are shown.
class ContentAdminPage extends ConsumerStatefulWidget {
  const ContentAdminPage({super.key});

  @override
  ConsumerState<ContentAdminPage> createState() => _ContentAdminPageState();
}

class _ContentAdminPageState extends ConsumerState<ContentAdminPage> {
  List<JsonMap> _articles = const [];
  List<JsonMap> _feeds = const [];
  List<JsonMap> _verificationQueue = const [];
  JsonMap _stats = const {};
  String? _error;
  bool _loading = true;
  String _query = '';
  String? _statusFilter;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final ds = ref.read(contentBusinessRepositoryProvider);
    final articles = await ds.articles(
      q: _query.isEmpty ? null : _query,
      status: _statusFilter,
    );
    // Permission-gated fetches: without the dedicated view
    // permission the section is hidden, never a false empty state.
    final caps = ref.read(capabilitiesProvider);
    final feeds = caps.has(Perm.contentRssView) ? await ds.rssFeeds() : null;
    final stats = await ds.contentStats();
    final queue = caps.has(Perm.businessVerificationView)
        ? await ds.verificationQueue()
        : null;
    if (!mounted) return;
    setState(() {
      _loading = false;
      articles.fold(
        (body) => _articles = itemsOf(body),
        (failure) => _error = failure.message,
      );
      feeds?.fold(
        (body) => _feeds = itemsOf(body),
        (failure) => _error = failure.message,
      );
      stats.fold((body) => _stats = body, (_) => _stats = const {});
      queue?.fold(
        (body) => _verificationQueue = itemsOf(body),
        (failure) => _error = failure.message,
      );
    });
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final caps = ref.watch(capabilitiesProvider);
    final canManage = caps.has(Perm.contentArticlesManage);
    final canModerate = caps.has(Perm.contentArticlesModerate);
    final canRss = caps.has(Perm.contentRssManage);
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          PageHeader(
            title: 'Content',
            subtitle: 'Articles, RSS feeds and moderation',
            actions: [
              if (canManage)
                FilledButton.icon(
                  onPressed: () => _editArticle(null),
                  icon: const Icon(Icons.post_add_outlined),
                  label: const Text('New article'),
                ),
              if (canRss)
                OutlinedButton.icon(
                  onPressed: _addFeed,
                  icon: const Icon(Icons.rss_feed),
                  label: const Text('Add feed'),
                ),
            ],
          ),
          PageBody(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
              child: _body(canManage, canModerate, canRss, caps),
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(
    bool canManage,
    bool canModerate,
    bool canRss,
    Capabilities caps,
  ) {
    // Embedded in the page ListView, so the skeleton must
    // shrink-wrap instead of taking unbounded viewport height.
    if (_loading) return const SkeletonList(shrinkWrap: true);
    if (_error != null) {
      return SectionCard(
        title: 'Content unavailable',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_error!),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: _load, child: const Text('Retry')),
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionCard(
          title: 'Statistics',
          child: Wrap(
            spacing: 24,
            runSpacing: 8,
            children: [
              _stat('Articles', _stats.integer('articles_total')),
              _stat('Published', _stats.integer('articles_published')),
              _stat('Drafts', _stats.integer('articles_draft')),
              _stat(
                'Pending moderation',
                _stats.integer('articles_pending_moderation'),
              ),
              _stat('Views', _stats.integer('total_views')),
              _stat('Feeds', _stats.integer('feeds_total')),
              _stat('Feeds failing', _stats.integer('feeds_failing')),
              _stat('Ingested (7d)', _stats.integer('items_ingested_7d')),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Articles',
          subtitle: 'Search and filter managed articles',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      decoration: const InputDecoration(
                        labelText: 'Search',
                        prefixIcon: Icon(Icons.search),
                      ),
                      onSubmitted: (value) {
                        _query = value.trim();
                        _load();
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  DropdownButton<String?>(
                    value: _statusFilter,
                    hint: const Text('Status'),
                    items: const [
                      DropdownMenuItem(child: Text('All')),
                      DropdownMenuItem(value: 'draft', child: Text('Draft')),
                      DropdownMenuItem(
                        value: 'scheduled',
                        child: Text('Scheduled'),
                      ),
                      DropdownMenuItem(
                        value: 'published',
                        child: Text('Published'),
                      ),
                      DropdownMenuItem(
                        value: 'archived',
                        child: Text('Archived'),
                      ),
                    ],
                    onChanged: (value) {
                      _statusFilter = value;
                      _load();
                    },
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (_articles.isEmpty)
                const Text('No articles match.')
              else
                for (final article in _articles)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    // Detail is fetched fresh by id; without the
                    // view key the row is not tappable at all.
                    onTap: caps.has(Perm.contentArticlesView)
                        ? () => _viewArticle(article)
                        : null,
                    title: Text(article.str('title') ?? 'Untitled'),
                    subtitle: Text(
                      '${article.str('category') ?? ''} · '
                      '${article.str('status') ?? ''} · '
                      '${article.str('moderation_status') ?? ''} · '
                      '${article.str('source') ?? ''} · '
                      '${article.integer('view_count') ?? 0} views'
                      '${article.boolean('featured') == true ? ' · featured' : ''}',
                    ),
                    trailing: Wrap(
                      spacing: 4,
                      children: [
                        if (canModerate &&
                            article.str('moderation_status') == 'pending') ...[
                          IconButton(
                            tooltip: 'Approve',
                            icon: const Icon(Icons.check_circle_outline),
                            onPressed: () => _moderate(article, 'approved'),
                          ),
                          IconButton(
                            tooltip: 'Reject',
                            icon: const Icon(Icons.cancel_outlined),
                            onPressed: () => _moderate(article, 'rejected'),
                          ),
                        ],
                        if (canManage)
                          IconButton(
                            tooltip: 'Edit',
                            icon: const Icon(Icons.edit_outlined),
                            onPressed: () => _editArticle(article),
                          ),
                        if (canManage)
                          IconButton(
                            tooltip: 'Delete',
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () => _deleteArticle(article),
                          ),
                      ],
                    ),
                  ),
            ],
          ),
        ),
        if (caps.has(Perm.contentRssView)) ...[
          const SizedBox(height: 16),
          SectionCard(
            title: 'RSS feeds',
            subtitle: 'Health, polling and ingestion history',
            child: _feeds.isEmpty
                ? const Text('No feeds registered.')
                : Column(
                    children: [
                      for (final feed in _feeds)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          onTap: () => _viewFeed(feed),
                          leading: Icon(
                            feed.str('health_status') == 'healthy'
                                ? Icons.rss_feed
                                : Icons.error_outline,
                          ),
                          title: Text(feed.str('name') ?? 'Feed'),
                          subtitle: Text(
                            '${feed.str('health_status') ?? ''} · '
                            '${feed.integer('article_count') ?? 0} articles · '
                            'failures: ${feed.integer('consecutive_failures') ?? 0}'
                            '${feed.str('last_error') == null ? '' : '\n${feed.str('last_error')}'}',
                          ),
                          trailing: Wrap(
                            spacing: 4,
                            children: [
                              IconButton(
                                tooltip: 'Ingestion history',
                                icon: const Icon(Icons.history),
                                onPressed: () => _runs(feed),
                              ),
                              if (canRss)
                                IconButton(
                                  tooltip: 'Edit feed',
                                  icon: const Icon(Icons.edit_outlined),
                                  onPressed: () => _editFeed(feed),
                                ),
                              if (canRss)
                                IconButton(
                                  tooltip: 'Poll now',
                                  icon: const Icon(Icons.refresh),
                                  onPressed: () => _poll(feed),
                                ),
                              if (canRss)
                                IconButton(
                                  tooltip: 'Delete feed',
                                  icon: const Icon(Icons.delete_outline),
                                  onPressed: () => _deleteFeed(feed),
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
          ),
        ],
        if (caps.has(Perm.businessVerificationView)) ...[
          const SizedBox(height: 16),
          SectionCard(
            title: 'Business verification queue',
            subtitle: 'Pending registrations awaiting a staff decision',
            child: _verificationQueue.isEmpty
                ? const Text('No businesses pending verification.')
                : Column(
                    children: [
                      for (final business in _verificationQueue)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.storefront_outlined),
                          title: Text(business.str('name') ?? 'Business'),
                          subtitle: Text(
                            '${business.str('industry') ?? ''} · '
                            '${business.str('country') ?? ''} · '
                            '${business.integer('document_count') ?? 0} documents',
                          ),
                          trailing: Wrap(
                            spacing: 4,
                            children: [
                              IconButton(
                                tooltip: 'View detail',
                                icon: const Icon(Icons.visibility_outlined),
                                onPressed: () =>
                                    _viewVerificationBusiness(business),
                              ),
                              IconButton(
                                tooltip: 'Review documents',
                                icon: const Icon(Icons.folder_outlined),
                                onPressed: () => _reviewDocuments(business),
                              ),
                              if (caps.has(
                                Perm.businessVerificationManage,
                              )) ...[
                                IconButton(
                                  tooltip: 'Verify',
                                  icon: const Icon(Icons.verified_outlined),
                                  onPressed: () =>
                                      _decide(business, 'verified'),
                                ),
                                IconButton(
                                  tooltip: 'Reject',
                                  icon: const Icon(Icons.cancel_outlined),
                                  onPressed: () =>
                                      _decide(business, 'rejected'),
                                ),
                                IconButton(
                                  tooltip: 'Suspend',
                                  icon: const Icon(Icons.block_outlined),
                                  onPressed: () =>
                                      _decide(business, 'suspended'),
                                ),
                              ],
                            ],
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ],
    );
  }

  /// Fresh single-article fetch (`content.articles.view`); the
  /// list row is never treated as the detail record. A refusal
  /// (including 404) shows verbatim.
  Future<void> _viewArticle(JsonMap article) async {
    final id = article.str('id');
    if (id == null) return;
    final result = await ref
        .read(contentBusinessRepositoryProvider)
        .article(id);
    if (!mounted) return;
    result.fold(
      (detail) => _showRecordDetail(detail.str('title') ?? 'Article', [
        ('Status', detail.str('status')),
        ('Moderation', detail.str('moderation_status')),
        ('Moderation note', detail.str('moderation_note')),
        ('Category', detail.str('category')),
        ('Slug', detail.str('slug')),
        ('Source', detail.str('source')),
        ('Author', detail.str('author_name')),
        ('Featured', detail.boolean('featured')?.toString()),
        ('Views', detail.integer('view_count')?.toString()),
        ('Reading minutes', detail.integer('reading_minutes')?.toString()),
        ('Tags', detail.stringList('tags').join(', ')),
        ('Excerpt', detail.str('excerpt')),
        ('Body', detail.str('body')),
        ('SEO title', detail.str('seo_title')),
        ('SEO description', detail.str('seo_description')),
        ('Cover URL', detail.str('cover_url')),
        ('Scheduled at', detail.str('scheduled_at')),
        ('Published at', detail.str('published_at')),
        ('Created at', detail.str('created_at')),
        ('Updated at', detail.str('updated_at')),
        ('Article ID', detail.str('id')),
        ('Workspace ID', detail.str('workspace_id')),
      ]),
      (failure) => _snack(failure.message),
    );
  }

  /// Fresh single-feed fetch (`content.rss.view`); health and
  /// poll state come from the server record, not the list row.
  Future<void> _viewFeed(JsonMap feed) async {
    final id = feed.str('id');
    if (id == null) return;
    final result = await ref
        .read(contentBusinessRepositoryProvider)
        .rssFeed(id);
    if (!mounted) return;
    result.fold(
      (detail) => _showRecordDetail(detail.str('name') ?? 'Feed', [
        ('URL', detail.str('url')),
        ('Category', detail.str('category')),
        ('Enabled', detail.boolean('enabled')?.toString()),
        ('Auto-publish', detail.boolean('auto_publish')?.toString()),
        ('Health', detail.str('health_status')),
        (
          'Consecutive failures',
          detail.integer('consecutive_failures')?.toString(),
        ),
        ('Last error', detail.str('last_error')),
        ('Articles', detail.integer('article_count')?.toString()),
        (
          'Poll interval minutes',
          detail.integer('poll_interval_minutes')?.toString(),
        ),
        ('Last polled at', detail.str('last_polled_at')),
        ('Last success at', detail.str('last_success_at')),
        ('Next poll at', detail.str('next_poll_at')),
        ('ETag', detail.str('etag')),
        ('Last modified', detail.str('last_modified')),
        ('Created at', detail.str('created_at')),
        ('Updated at', detail.str('updated_at')),
        ('Feed ID', detail.str('id')),
        ('Workspace ID', detail.str('workspace_id')),
      ]),
      (failure) => _snack(failure.message),
    );
  }

  void _showRecordDetail(String title, List<(String, String?)> rows) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: SizedBox(
          width: 560,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final (label, value) in rows)
                  if (value != null && value.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: SelectableText('$label: $value'),
                    ),
              ],
            ),
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _decide(JsonMap business, String decision) async {
    final id = business.str('id');
    if (id == null) return;
    final controller = TextEditingController();
    final note = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Decision: $decision'),
        content: TextField(
          controller: controller,
          decoration: InputDecoration(
            labelText: decision == 'verified'
                ? 'Note (optional)'
                : 'Note (required)',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    if (note == null || !mounted) return;
    final result = await ref
        .read(contentBusinessRepositoryProvider)
        .verificationDecision(id, {
          'decision': decision,
          'note': note.isEmpty ? null : note,
        });
    if (!mounted) return;
    result.fold((_) {
      _snack('Business $decision.');
      _load();
    }, (failure) => _snack(failure.message));
  }

  /// Fresh single-business fetch (`business.verification.view`);
  /// the queue row is never treated as the detail record.
  Future<void> _viewVerificationBusiness(JsonMap business) async {
    final id = business.str('id');
    if (id == null) return;
    final result = await ref
        .read(contentBusinessRepositoryProvider)
        .verificationBusiness(id);
    if (!mounted) return;
    result.fold(
      (detail) => showDialog<void>(
        context: context,
        builder: (_) => AlertDialog(
          title: Text(detail.str('name') ?? 'Business'),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final (label, value) in <(String, String?)>[
                  ('Legal name', detail.str('legal_name')),
                  ('Status', detail.str('status')),
                  ('Industry', detail.str('industry')),
                  ('Category', detail.str('category')),
                  (
                    'Location',
                    [
                      detail.str('city'),
                      detail.str('country'),
                    ].whereType<String>().join(', '),
                  ),
                  ('Address', detail.str('address')),
                  ('Email', detail.str('email')),
                  ('Phone', detail.str('phone')),
                  ('Website', detail.str('website')),
                  ('Registration number', detail.str('registration_number')),
                  (
                    'Onboarding',
                    '${detail.integer('onboarding_percent') ?? 0}%'
                        '${detail.str('onboarding_step') == null ? '' : ' · ${detail.str('onboarding_step')}'}',
                  ),
                  (
                    'Missing steps',
                    detail.stringList('missing_steps').join(', '),
                  ),
                  ('Documents', '${detail.integer('document_count') ?? 0}'),
                  ('Members', '${detail.integer('member_count') ?? 0}'),
                  ('Verification note', detail.str('verification_note')),
                  ('Description', detail.str('description')),
                ])
                  if (value != null && value.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text('$label: $value'),
                    ),
              ],
            ),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        ),
      ),
      (failure) => _snack(failure.message),
    );
  }

  Future<void> _reviewDocuments(JsonMap business) async {
    final id = business.str('id');
    if (id == null) return;
    await showDialog<void>(
      context: context,
      builder: (_) => _DocumentReviewDialog(business: business),
    );
    if (mounted) unawaited(_load());
  }

  Future<void> _editFeed(JsonMap feed) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _FeedFormDialog(feed: feed),
    );
    if (saved == true && mounted) unawaited(_load());
  }

  Widget _stat(String label, int? value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text('${value ?? 0}', style: Theme.of(context).textTheme.titleLarge),
      Text(label),
    ],
  );

  Future<void> _moderate(JsonMap article, String decision) async {
    final id = article.str('id');
    if (id == null) return;
    final result = await ref
        .read(contentBusinessRepositoryProvider)
        .moderateArticle(id, decision);
    if (!mounted) return;
    result.fold((_) {
      _snack('Article $decision.');
      _load();
    }, (failure) => _snack(failure.message));
  }

  Future<void> _deleteArticle(JsonMap article) async {
    final id = article.str('id');
    if (id == null) return;
    final result = await ref
        .read(contentBusinessRepositoryProvider)
        .deleteArticle(id);
    if (!mounted) return;
    result.fold((_) {
      _snack('Article deleted.');
      _load();
    }, (failure) => _snack(failure.message));
  }

  Future<void> _editArticle(JsonMap? article) async {
    final canPublish = ref
        .read(capabilitiesProvider)
        .has(Perm.contentArticlesPublish);
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) =>
          _ArticleFormDialog(article: article, canPublish: canPublish),
    );
    if (saved == true && mounted) {
      _snack('Article saved.');
      unawaited(_load());
    }
  }

  Future<void> _addFeed() async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => const _FeedFormDialog(),
    );
    if (saved == true && mounted) {
      unawaited(_load());
    }
  }

  Future<void> _poll(JsonMap feed) async {
    final id = feed.str('id');
    if (id == null) return;
    _snack('Polling feed…');
    final result = await ref
        .read(contentBusinessRepositoryProvider)
        .pollFeed(id);
    if (!mounted) return;
    result.fold((body) {
      final run = body.nested('run');
      _snack(
        'Poll ${run.str('status') ?? ''}: '
        '${run.integer('items_inserted') ?? 0} new, '
        '${run.integer('items_updated') ?? 0} updated, '
        '${run.integer('items_skipped') ?? 0} unchanged'
        '${run.str('error') == null ? '' : ' — ${run.str('error')}'}',
      );
      _load();
    }, (failure) => _snack(failure.message));
  }

  Future<void> _deleteFeed(JsonMap feed) async {
    final id = feed.str('id');
    if (id == null) return;
    final result = await ref
        .read(contentBusinessRepositoryProvider)
        .deleteFeed(id);
    if (!mounted) return;
    result.fold((_) {
      _snack('Feed deleted. Ingested articles were kept.');
      _load();
    }, (failure) => _snack(failure.message));
  }

  Future<void> _runs(JsonMap feed) async {
    final id = feed.str('id');
    if (id == null) return;
    final result = await ref
        .read(contentBusinessRepositoryProvider)
        .feedRuns(id);
    if (!mounted) return;
    final text = result.fold((body) {
      final items = itemsOf(body);
      if (items.isEmpty) return 'No ingestion runs yet.';
      return items
          .map(
            (run) =>
                '${run.str('started_at') ?? ''} · ${run.str('trigger') ?? ''} · '
                '${run.str('status') ?? ''} · '
                '+${run.integer('items_inserted') ?? 0} '
                '~${run.integer('items_updated') ?? 0} '
                '=${run.integer('items_skipped') ?? 0}'
                '${run.str('error') == null ? '' : '\n  ${run.str('error')}'}',
          )
          .join('\n');
    }, (failure) => failure.message);
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('${feed.str('name') ?? 'Feed'} — history'),
        content: SingleChildScrollView(child: Text(text)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}

class _ArticleFormDialog extends ConsumerStatefulWidget {
  const _ArticleFormDialog({this.article, required this.canPublish});
  final JsonMap? article;

  /// Publishing transitions (published/scheduled/archived) need
  /// content.articles.publish on top of manage.
  final bool canPublish;

  @override
  ConsumerState<_ArticleFormDialog> createState() => _ArticleFormDialogState();
}

class _ArticleFormDialogState extends ConsumerState<_ArticleFormDialog> {
  late final _title = TextEditingController(
    text: widget.article?.str('title') ?? '',
  );
  late final _excerpt = TextEditingController(
    text: widget.article?.str('excerpt') ?? '',
  );
  late final _body = TextEditingController(
    text: widget.article?.str('body') ?? '',
  );
  late final _category = TextEditingController(
    text: widget.article?.str('category') ?? 'General',
  );
  late final _tags = TextEditingController(
    text: (widget.article?.stringList('tags') ?? const []).join(', '),
  );
  late final _author = TextEditingController(
    text: widget.article?.str('author_name') ?? '',
  );
  late final _cover = TextEditingController(
    text: widget.article?.str('cover_url') ?? '',
  );
  late final _seoTitle = TextEditingController(
    text: widget.article?.str('seo_title') ?? '',
  );
  late final _seoDescription = TextEditingController(
    text: widget.article?.str('seo_description') ?? '',
  );
  late String _status = widget.article?.str('status') ?? 'draft';
  late bool _featured = widget.article?.boolean('featured') ?? false;
  late DateTime? _scheduledAt = widget.article?.date('scheduled_at');
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [
      _title,
      _excerpt,
      _body,
      _category,
      _tags,
      _author,
      _cover,
      _seoTitle,
      _seoDescription,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _value(TextEditingController c) =>
      c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _save() async {
    if (_title.text.trim().isEmpty) {
      setState(() => _error = 'Title is required.');
      return;
    }
    if (!widget.canPublish &&
        const {'published', 'scheduled', 'archived'}.contains(_status)) {
      setState(
        () => _error =
            'You do not have the publish permission; save as draft or '
            'ask a publisher.',
      );
      return;
    }
    if (_status == 'scheduled' &&
        (_scheduledAt == null || !_scheduledAt!.isAfter(DateTime.now()))) {
      setState(() => _error = 'Scheduled articles need a future date/time.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final payload = <String, Object?>{
      'title': _title.text.trim(),
      'excerpt': _value(_excerpt),
      'body': _value(_body),
      'category': _value(_category),
      'tags': _tags.text
          .split(',')
          .map((t) => t.trim())
          .where((t) => t.isNotEmpty)
          .toList(),
      'author_name': _value(_author),
      'cover_url': _value(_cover),
      'seo_title': _value(_seoTitle),
      'seo_description': _value(_seoDescription),
      'status': _status,
      'featured': _featured,
      'scheduled_at': _status == 'scheduled'
          ? _scheduledAt?.toUtc().toIso8601String()
          : null,
    };
    final ds = ref.read(contentBusinessRepositoryProvider);
    final id = widget.article?.str('id');
    final result = id == null
        ? await ds.createArticle(payload)
        : await ds.updateArticle(id, payload);
    if (!mounted) return;
    result.fold(
      (_) => Navigator.pop(context, true),
      (failure) => setState(() {
        _saving = false;
        _error = failure.message;
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget field(TextEditingController c, String label, {int lines = 1}) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TextField(
            controller: c,
            maxLines: lines,
            decoration: InputDecoration(labelText: label),
          ),
        );
    return AlertDialog(
      title: Text(widget.article == null ? 'New article' : 'Edit article'),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              field(_title, 'Title *'),
              field(_excerpt, 'Excerpt', lines: 2),
              field(_body, 'Body (plain text / markdown)', lines: 8),
              field(_category, 'Category'),
              field(_tags, 'Tags (comma separated)'),
              field(_author, 'Author'),
              field(_cover, 'Cover image URL'),
              field(_seoTitle, 'SEO title'),
              field(_seoDescription, 'SEO description', lines: 2),
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: _status,
                decoration: const InputDecoration(labelText: 'Status'),
                items: [
                  const DropdownMenuItem(value: 'draft', child: Text('Draft')),
                  if (widget.canPublish) ...[
                    const DropdownMenuItem(
                      value: 'scheduled',
                      child: Text('Scheduled'),
                    ),
                    const DropdownMenuItem(
                      value: 'published',
                      child: Text('Published'),
                    ),
                    const DropdownMenuItem(
                      value: 'archived',
                      child: Text('Archived'),
                    ),
                  ] else if (_status != 'draft')
                    DropdownMenuItem(
                      value: _status,
                      child: Text('$_status (publish permission required)'),
                    ),
                ],
                onChanged: (value) =>
                    setState(() => _status = value ?? 'draft'),
              ),
              if (_status == 'scheduled')
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    _scheduledAt == null
                        ? 'Pick publish date/time'
                        : 'Publishes ${_scheduledAt!.toLocal()}',
                  ),
                  trailing: const Icon(Icons.schedule_outlined),
                  onTap: () async {
                    final now = DateTime.now();
                    final date = await showAccessibleDatePicker(
                      context: context,
                      initialDate:
                          _scheduledAt ?? now.add(const Duration(days: 1)),
                      firstDate: now,
                      lastDate: now.add(const Duration(days: 365)),
                    );
                    if (date == null || !context.mounted) return;
                    final time = await showTimePicker(
                      context: context,
                      initialTime: TimeOfDay.fromDateTime(
                        _scheduledAt ?? now.add(const Duration(hours: 1)),
                      ),
                    );
                    if (time == null) return;
                    setState(
                      () => _scheduledAt = DateTime(
                        date.year,
                        date.month,
                        date.day,
                        time.hour,
                        time.minute,
                      ),
                    );
                  },
                ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Featured'),
                subtitle: const Text('Featured articles lead the public list.'),
                value: _featured,
                onChanged: (v) => setState(() => _featured = v),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Saving…' : 'Save'),
        ),
      ],
    );
  }
}

class _FeedFormDialog extends ConsumerStatefulWidget {
  const _FeedFormDialog({this.feed});
  final JsonMap? feed;

  @override
  ConsumerState<_FeedFormDialog> createState() => _FeedFormDialogState();
}

class _FeedFormDialogState extends ConsumerState<_FeedFormDialog> {
  late final _name = TextEditingController(
    text: widget.feed?.str('name') ?? '',
  );
  late final _url = TextEditingController(text: widget.feed?.str('url') ?? '');
  late final _category = TextEditingController(
    text: widget.feed?.str('category') ?? 'General',
  );
  late final _interval = TextEditingController(
    text: '${widget.feed?.integer('poll_interval_minutes') ?? 60}',
  );
  late bool _autoPublish = widget.feed?.boolean('auto_publish') ?? false;
  late bool _enabled = widget.feed?.boolean('enabled') ?? true;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _url.dispose();
    _category.dispose();
    _interval.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    final payload = <String, Object?>{
      'name': _name.text.trim(),
      'url': _url.text.trim(),
      'category': _category.text.trim(),
      'poll_interval_minutes': int.tryParse(_interval.text.trim()) ?? 60,
      'enabled': _enabled,
      'auto_publish': _autoPublish,
    };
    final ds = ref.read(contentBusinessRepositoryProvider);
    final feedId = widget.feed?.str('id');
    if (feedId != null) {
      final updated = await ds.updateFeed(feedId, payload);
      if (!mounted) return;
      updated.fold(
        (_) => Navigator.pop(context, true),
        (failure) => setState(() {
          _saving = false;
          _error = failure.message;
        }),
      );
      return;
    }
    final result = await ds.createFeed(payload);
    if (!mounted) return;
    result.fold(
      (body) {
        final run = body.nested('run');
        final feed = body.nested('feed');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              run.str('status') == 'success'
                  ? 'Feed registered: ${run.integer('items_inserted') ?? 0} '
                        'articles ingested for moderation.'
                  : 'Feed registered but first poll failed: '
                        '${feed.str('last_error') ?? run.str('error') ?? ''}',
            ),
          ),
        );
        Navigator.pop(context, true);
      },
      (failure) => setState(() {
        _saving = false;
        _error = failure.message;
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.feed == null ? 'Add RSS feed' : 'Edit RSS feed'),
      // Scrollable like every sibling form dialog: at 2.0x text
      // on a narrow phone the fixed column overflowed the dialog.
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Name'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _url,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: 'Feed URL (https://…/feed.xml)',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _category,
              decoration: const InputDecoration(labelText: 'Category'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _interval,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Poll interval minutes (15-1440)',
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Enabled'),
              subtitle: const Text(
                'Re-enabling a dead-lettered feed clears its failure state.',
              ),
              value: _enabled,
              onChanged: (v) => setState(() => _enabled = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Auto-publish ingested articles'),
              subtitle: const Text(
                'Off: items wait in the moderation queue as drafts.',
              ),
              value: _autoPublish,
              onChanged: (v) => setState(() => _autoPublish = v),
            ),
            if (_error != null)
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(
            _saving
                ? 'Saving…'
                : (widget.feed == null ? 'Register feed' : 'Save feed'),
          ),
        ),
      ],
    );
  }
}

/// Staff document review for one business in the verification
/// queue: approve/reject each registration document with a note.
class _DocumentReviewDialog extends ConsumerStatefulWidget {
  const _DocumentReviewDialog({required this.business});
  final JsonMap business;

  @override
  ConsumerState<_DocumentReviewDialog> createState() =>
      _DocumentReviewDialogState();
}

class _DocumentReviewDialogState extends ConsumerState<_DocumentReviewDialog> {
  List<JsonMap> _documents = const [];
  String? _error;
  bool _loading = true;

  String get _id => widget.business.str('id') ?? '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final result = await ref
        .read(contentBusinessRepositoryProvider)
        .businessDocuments(_id);
    if (!mounted) return;
    setState(() {
      _loading = false;
      result.fold(
        (body) => _documents = itemsOf(body),
        (failure) => _error = failure.message,
      );
    });
  }

  Future<void> _review(JsonMap document, String status) async {
    final documentId = document.str('id');
    if (documentId == null) return;
    final result = await ref
        .read(contentBusinessRepositoryProvider)
        .reviewDocument(_id, documentId, {'status': status, 'note': null});
    if (!mounted) return;
    result.fold(
      (_) => _load(),
      (failure) => setState(() => _error = failure.message),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('${widget.business.str('name') ?? 'Business'} — documents'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_loading)
                const LinearProgressIndicator()
              else if (_documents.isEmpty)
                const Text('No documents uploaded.')
              else
                for (final document in _documents)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.description_outlined),
                    title: Text(document.str('filename') ?? 'Document'),
                    subtitle: Text(
                      '${document.str('kind') ?? ''} · '
                      '${document.str('status') ?? ''}',
                    ),
                    trailing: Wrap(
                      spacing: 4,
                      children: [
                        IconButton(
                          tooltip: 'Approve document',
                          icon: const Icon(Icons.check_circle_outline),
                          onPressed: () => _review(document, 'approved'),
                        ),
                        IconButton(
                          tooltip: 'Reject document',
                          icon: const Icon(Icons.cancel_outlined),
                          onPressed: () => _review(document, 'rejected'),
                        ),
                      ],
                    ),
                  ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    );
  }
}
