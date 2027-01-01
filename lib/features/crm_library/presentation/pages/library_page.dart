import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_library/domain/entities/library.dart';
import 'package:leadtend_app/features/crm_library/domain/repositories/library_repository.dart';
import 'package:material_ui/material_ui.dart';

/// Tag management & global media library: one staff
/// destination, two independently permission-gated sections.
///
/// Tags: list/detail need `tags.view`; rename/recolor/delete need
/// `tags.manage`. Media: the global library needs `media.view`
/// with scope `all` (assigned-scope grants cover per-lead media
/// only, and the server answers 403 otherwise, so this page
/// fetches nothing for them); adding an asset needs
/// `media.manage` with scope `all`. Customers hold none of these
/// keys and see/fetch nothing. Media URLs render as copyable text
/// only — the app never fetches or renders the remote asset.
/// Server errors show verbatim; nothing is cached on device.
class LibraryPage extends ConsumerStatefulWidget {
  const LibraryPage({super.key});

  @override
  ConsumerState<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends ConsumerState<LibraryPage> {
  int _epoch = 0;

  @override
  Widget build(BuildContext context) {
    final caps = ref.watch(capabilitiesProvider);
    if (!caps.hasLibraryAccess) {
      return const EmptyState(
        icon: Icons.lock_outline,
        title: 'No access',
        message:
            'Your role does not include tag management or the '
            'media library. Ask a workspace admin if you need '
            'access.',
      );
    }
    final showTags = caps.hasAny(const [Perm.tagsView, Perm.tagsManage]);
    final showMedia = caps.hasAny(const [Perm.mediaView, Perm.mediaManage]);
    return RefreshIndicator(
      onRefresh: () async => setState(() => _epoch++),
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: PageBody(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const PageHeader(
                    title: 'Tags & media',
                    subtitle:
                        'Workspace tags and the global media '
                        'library — each section behind its own '
                        'permission.',
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (showTags) ...[
                          _TagsSection(
                            epoch: _epoch,
                            canView: caps.has(Perm.tagsView),
                            canManage: caps.has(Perm.tagsManage),
                          ),
                          const SizedBox(height: 16),
                        ],
                        if (showMedia)
                          _MediaSection(
                            epoch: _epoch,
                            canViewAll: caps.scopeOf(Perm.mediaView) == 'all',
                            hasView: caps.has(Perm.mediaView),
                            canManageAll:
                                caps.scopeOf(Perm.mediaManage) == 'all',
                            hasManage: caps.has(Perm.mediaManage),
                          ),
                      ],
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

Widget _errorRetry(Failure error, VoidCallback onRetry) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      NoticeBanner(message: error.message, isError: true),
      const SizedBox(height: 10),
      OutlinedButton.icon(
        onPressed: onRetry,
        icon: const Icon(Icons.refresh),
        label: const Text('Try again'),
      ),
    ],
  );
}

Widget _kvRow(BuildContext context, String label, String value) {
  final theme = Theme.of(context);
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 110,
          child: Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: SelectionArea(
            child: Text(value, style: theme.textTheme.bodyMedium),
          ),
        ),
      ],
    ),
  );
}

// ------------------------------------------------------------------ tags

class _TagsSection extends ConsumerStatefulWidget {
  const _TagsSection({
    required this.epoch,
    required this.canView,
    required this.canManage,
  });

  final int epoch;
  final bool canView;
  final bool canManage;

  @override
  ConsumerState<_TagsSection> createState() => _TagsSectionState();
}

class _TagsSectionState extends ConsumerState<_TagsSection> {
  List<WorkspaceTag> _items = const [];
  int _total = 0;
  bool _loading = true;
  bool _loadingMore = false;
  bool _loaded = false;
  Failure? _error;
  Failure? _actionError;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    if (widget.canView) _fetch(reset: true);
  }

  @override
  void didUpdateWidget(_TagsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.canView && oldWidget.epoch != widget.epoch) {
      _fetch(reset: true);
    }
  }

  Future<void> _fetch({required bool reset}) async {
    final generation = ++_generation;
    setState(() {
      if (reset) {
        _loading = true;
      } else {
        _loadingMore = true;
      }
      _error = null;
    });
    final result = await ref
        .read(libraryRepositoryProvider)
        .listTags(offset: reset ? 0 : _items.length);
    if (!mounted || generation != _generation) return;
    setState(() {
      _loading = false;
      _loadingMore = false;
      result.fold((page) {
        _loaded = true;
        _total = page.total;
        _items = reset ? page.items : [..._items, ...page.items];
      }, (failure) => _error = failure);
    });
  }

  void _mergeUpdated(WorkspaceTag updated) {
    setState(() {
      _items = [
        for (final tag in _items)
          if (tag.id == updated.id)
            // The PATCH response carries no lead_count (null =
            // not loaded); keep the count already known.
            WorkspaceTag({
              ...tag.fields,
              ...updated.fields,
              if (updated.leadCount == null)
                'lead_count': tag.fields['lead_count'],
            })
          else
            tag,
      ];
    });
  }

  Future<void> _openDetail(WorkspaceTag tag) async {
    final generation = ++_generation;
    final action = await showDialog<(String, WorkspaceTag)>(
      context: context,
      builder: (context) => _TagDetailDialog(
        repository: ref.read(libraryRepositoryProvider),
        tagId: tag.id,
        canManage: widget.canManage,
      ),
    );
    if (action == null || !mounted || generation != _generation) return;
    final (kind, detail) = action;
    if (kind == 'edit') {
      await _edit(detail);
    } else if (kind == 'delete') {
      await _delete(detail);
    }
  }

  Future<void> _edit(WorkspaceTag tag) async {
    final generation = ++_generation;
    final updated = await showDialog<WorkspaceTag>(
      context: context,
      builder: (context) => _TagEditDialog(
        repository: ref.read(libraryRepositoryProvider),
        tag: tag,
      ),
    );
    if (updated == null || !mounted || generation != _generation) return;
    _mergeUpdated(updated);
    showSnack(context, 'Tag “${updated.name}” updated.');
  }

  Future<void> _delete(WorkspaceTag tag) async {
    final generation = ++_generation;
    final confirmed = await confirmDialog(
      context,
      title: 'Delete tag “${tag.name}”?',
      message:
          'The tag is removed from every lead carrying it. '
          'This cannot be undone.',
      confirmLabel: 'Delete tag',
      destructive: true,
    );
    if (!confirmed || !mounted || generation != _generation) return;
    final result = await ref.read(libraryRepositoryProvider).deleteTag(tag.id);
    if (!mounted || generation != _generation) return;
    result.fold((_) {
      setState(() {
        _items = _items.where((item) => item.id != tag.id).toList();
        if (_total > 0) _total--;
        _actionError = null;
      });
      showSnack(context, 'Tag “${tag.name}” deleted.');
    }, (failure) => setState(() => _actionError = failure));
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.canView) {
      return const SectionCard(
        title: 'Tags',
        subtitle: 'Workspace labels assignable to leads',
        icon: Icons.label_outline,
        child: NoticeBanner(
          message:
              'Your role can manage tags but cannot view them, '
              'so there is nothing to browse here. Ask a '
              'workspace admin for tags.view.',
        ),
      );
    }
    final hasMore = _items.length < _total;
    return SectionCard(
      title: 'Tags',
      subtitle: _loaded
          ? '$_total tag(s)'
          : 'Workspace labels assignable to leads',
      icon: Icons.label_outline,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_actionError != null) ...[
            NoticeBanner(message: _actionError!.message, isError: true),
            const SizedBox(height: 12),
          ],
          if (_loading && !_loaded)
            const LinearProgressIndicator()
          else if (_error != null && !_loaded)
            _errorRetry(_error!, () => _fetch(reset: true))
          else if (_items.isEmpty)
            const Text(
              'No tags exist in this workspace yet. Tags are '
              'created from a lead when assigning them.',
            )
          else ...[
            for (final tag in _items)
              ListTile(
                key: Key('library-tag-${tag.id}'),
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.label_outline),
                title: Text(tag.name),
                subtitle: Text(
                  [
                    if (tag.color != null) 'Color ${tag.color}',
                    if (tag.leadCount != null) '${tag.leadCount} lead(s)',
                  ].join(' · '),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _openDetail(tag),
              ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              NoticeBanner(message: _error!.message, isError: true),
            ],
            if (hasMore)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  key: const Key('library-tags-load-more'),
                  onPressed: _loadingMore ? null : () => _fetch(reset: false),
                  icon: const Icon(Icons.expand_more),
                  label: Text(
                    _loadingMore
                        ? 'Loading…'
                        : 'Load more tags (${_items.length} of $_total)',
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _TagDetailDialog extends StatefulWidget {
  const _TagDetailDialog({
    required this.repository,
    required this.tagId,
    required this.canManage,
  });

  final LibraryRepository repository;
  final String tagId;
  final bool canManage;

  @override
  State<_TagDetailDialog> createState() => _TagDetailDialogState();
}

class _TagDetailDialogState extends State<_TagDetailDialog> {
  WorkspaceTag? _tag;
  Failure? _error;
  bool _loading = true;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Future<void> _fetch() async {
    final generation = ++_generation;
    setState(() {
      _loading = true;
      _error = null;
    });
    final result = await widget.repository.getTag(widget.tagId);
    if (!mounted || generation != _generation) return;
    setState(() {
      _loading = false;
      result.fold((tag) => _tag = tag, (failure) => _error = failure);
    });
  }

  @override
  Widget build(BuildContext context) {
    final tag = _tag;
    return AlertDialog(
      title: Text(tag?.name ?? 'Tag'),
      content: SizedBox(
        width: 420,
        child: _loading
            ? const LinearProgressIndicator()
            : _error != null
            ? _errorRetry(_error!, _fetch)
            : tag == null
            ? const Text('Tag not found.')
            : SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _kvRow(context, 'Name', tag.name),
                    _kvRow(context, 'Color', tag.color ?? '—'),
                    _kvRow(
                      context,
                      'Leads',
                      tag.leadCount == null ? '—' : '${tag.leadCount}',
                    ),
                    _kvRow(context, 'Created', Fmt.dateTime(tag.createdAt)),
                    _kvRow(context, 'Updated', Fmt.dateTime(tag.updatedAt)),
                    _kvRow(context, 'Tag ID', tag.id),
                  ],
                ),
              ),
      ),
      actions: [
        if (widget.canManage && tag != null) ...[
          TextButton.icon(
            key: const Key('library-tag-delete'),
            onPressed: () => Navigator.of(context).pop(('delete', tag)),
            icon: const Icon(Icons.delete_outline),
            label: const Text('Delete'),
          ),
          FilledButton.icon(
            key: const Key('library-tag-edit'),
            onPressed: () => Navigator.of(context).pop(('edit', tag)),
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Rename / recolor'),
          ),
        ],
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    );
  }
}

class _TagEditDialog extends StatefulWidget {
  const _TagEditDialog({required this.repository, required this.tag});

  final LibraryRepository repository;
  final WorkspaceTag tag;

  @override
  State<_TagEditDialog> createState() => _TagEditDialogState();
}

class _TagEditDialogState extends State<_TagEditDialog> {
  late final _name = TextEditingController(text: widget.tag.name);
  late final _color = TextEditingController(text: widget.tag.color ?? '');
  Failure? _error;
  String? _localError;
  bool _saving = false;
  int _generation = 0;

  @override
  void dispose() {
    _name.dispose();
    _color.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _localError = 'Name must not be empty.');
      return;
    }
    final color = _color.text.trim();
    final generation = ++_generation;
    setState(() {
      _saving = true;
      _error = null;
      _localError = null;
    });
    final result = await widget.repository.patchTag(
      widget.tag.id,
      name: name,
      // Blank color is omitted: the server treats blank/null as
      // "unchanged" and cannot clear a color.
      color: color.isEmpty ? null : color,
    );
    if (!mounted || generation != _generation) return;
    result.fold(
      (tag) => Navigator.of(context).pop(tag),
      (failure) => setState(() {
        _saving = false;
        _error = failure;
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Rename / recolor tag'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                key: const Key('library-tag-name'),
                controller: _name,
                decoration: const InputDecoration(labelText: 'Name'),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('library-tag-color'),
                controller: _color,
                decoration: const InputDecoration(
                  labelText: 'Color',
                  hintText: 'e.g. #2563EB',
                  helperText:
                      'Leave blank to keep the current color — '
                      'the server cannot clear a color.',
                ),
              ),
              if (_localError != null || _error != null) ...[
                const SizedBox(height: 12),
                NoticeBanner(
                  message: _localError ?? _error!.message,
                  isError: true,
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('library-tag-save'),
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Saving…' : 'Save tag'),
        ),
      ],
    );
  }
}

// ----------------------------------------------------------------- media

class _MediaSection extends ConsumerStatefulWidget {
  const _MediaSection({
    required this.epoch,
    required this.canViewAll,
    required this.hasView,
    required this.canManageAll,
    required this.hasManage,
  });

  final int epoch;
  final bool canViewAll;
  final bool hasView;
  final bool canManageAll;
  final bool hasManage;

  @override
  ConsumerState<_MediaSection> createState() => _MediaSectionState();
}

class _MediaSectionState extends ConsumerState<_MediaSection> {
  List<MediaAsset> _items = const [];
  int _total = 0;
  String? _filter;
  bool _loading = true;
  bool _loadingMore = false;
  bool _loaded = false;
  Failure? _error;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    if (widget.canViewAll) _fetch(reset: true);
  }

  @override
  void didUpdateWidget(_MediaSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.canViewAll && oldWidget.epoch != widget.epoch) {
      _fetch(reset: true);
    }
  }

  Future<void> _fetch({required bool reset}) async {
    final generation = ++_generation;
    setState(() {
      if (reset) {
        _loading = true;
      } else {
        _loadingMore = true;
      }
      _error = null;
    });
    final result = await ref
        .read(libraryRepositoryProvider)
        .listMedia(offset: reset ? 0 : _items.length, status: _filter);
    if (!mounted || generation != _generation) return;
    setState(() {
      _loading = false;
      _loadingMore = false;
      result.fold((page) {
        _loaded = true;
        _total = page.total;
        _items = reset ? page.items : [..._items, ...page.items];
      }, (failure) => _error = failure);
    });
  }

  Future<void> _add() async {
    final generation = ++_generation;
    final asset = await showDialog<MediaAsset>(
      context: context,
      builder: (context) =>
          _MediaAddDialog(repository: ref.read(libraryRepositoryProvider)),
    );
    if (asset == null || !mounted || generation != _generation) return;
    showSnack(
      context,
      'Media asset “${asset.title ?? asset.url}” added to the library.',
    );
    // Refresh only for sessions that may view the library; an
    // add-only session fetches nothing extra.
    if (widget.canViewAll) await _fetch(reset: true);
  }

  IconData _iconFor(String? kind) => switch (kind) {
    'photo' => Icons.image_outlined,
    'video' => Icons.videocam_outlined,
    'document' => Icons.description_outlined,
    _ => Icons.perm_media_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final hasMore = _items.length < _total;
    return SectionCard(
      title: 'Media library',
      subtitle: widget.canViewAll && _loaded
          ? '$_total asset(s)'
          : 'Reference URLs with provenance and license status',
      icon: Icons.perm_media_outlined,
      trailing: widget.canManageAll
          ? FilledButton.icon(
              key: const Key('library-media-add'),
              onPressed: _add,
              icon: const Icon(Icons.add),
              label: const Text('Add asset'),
            )
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!widget.canViewAll)
            NoticeBanner(
              message: widget.hasView
                  ? 'The global media library needs media.view '
                        'with workspace-wide scope; your grant '
                        'covers per-lead media only, so nothing '
                        'is fetched here.'
                  : 'Your role can add media assets but cannot '
                        'view the library, so there is nothing '
                        'to browse here. Ask a workspace admin '
                        'for media.view.',
            )
          else ...[
            DropdownButtonFormField<String?>(
              isExpanded: true,
              key: const Key('library-media-filter'),
              initialValue: _filter,
              decoration: const InputDecoration(
                labelText: 'Filter by kind or license',
              ),
              items: [
                const DropdownMenuItem<String?>(child: Text('All assets')),
                for (final kind in LibraryMediaKinds.all)
                  DropdownMenuItem<String?>(
                    value: kind,
                    child: Text('Kind: ${Fmt.humanize(kind)}'),
                  ),
                for (final status in LicenseStatuses.all)
                  DropdownMenuItem<String?>(
                    value: status,
                    child: Text('License: ${Fmt.humanize(status)}'),
                  ),
              ],
              onChanged: (value) {
                setState(() => _filter = value);
                _fetch(reset: true);
              },
            ),
            const SizedBox(height: 12),
            if (_loading && !_loaded)
              const LinearProgressIndicator()
            else if (_error != null && !_loaded)
              _errorRetry(_error!, () => _fetch(reset: true))
            else if (_items.isEmpty)
              Text(
                _filter == null
                    ? 'No media assets in this workspace yet.'
                    : 'No media assets match this filter.',
              )
            else ...[
              for (final asset in _items) _mediaTile(context, asset),
              if (_error != null) ...[
                const SizedBox(height: 8),
                NoticeBanner(message: _error!.message, isError: true),
              ],
              if (hasMore)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    key: const Key('library-media-load-more'),
                    onPressed: _loadingMore ? null : () => _fetch(reset: false),
                    icon: const Icon(Icons.expand_more),
                    label: Text(
                      _loadingMore
                          ? 'Loading…'
                          : 'Load more assets (${_items.length} of $_total)',
                    ),
                  ),
                ),
            ],
          ],
          if (widget.hasManage && !widget.canManageAll) ...[
            const SizedBox(height: 12),
            const NoticeBanner(
              message:
                  'Adding library assets needs media.manage '
                  'with workspace-wide scope; your grant covers '
                  'per-lead media only.',
            ),
          ],
        ],
      ),
    );
  }

  Widget _mediaTile(BuildContext context, MediaAsset asset) {
    final theme = Theme.of(context);
    final heading = asset.title ?? asset.caption ?? asset.url;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(_iconFor(asset.mediaKind)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(heading, style: theme.textTheme.titleSmall),
                const SizedBox(height: 2),
                Text(
                  [
                    Fmt.humanize(asset.mediaKind),
                    'License ${Fmt.humanize(asset.licenseStatus)}',
                    if (asset.source != null)
                      'Source ${Fmt.humanize(asset.source)}',
                    if (asset.leadId != null) 'Lead linked',
                    if (asset.accountId != null) 'Account linked',
                  ].join(' · '),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                if (asset.caption != null && asset.title != null) ...[
                  const SizedBox(height: 2),
                  Text(asset.caption!),
                ],
                const SizedBox(height: 2),
                // One SelectionArea: individual SelectableText
                // fields are sub-48dp tap targets.
                SelectionArea(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        asset.url,
                        style: theme.textTheme.bodySmall,
                        maxLines: 2,
                      ),
                      if (asset.sourceUrl != null)
                        Text(
                          'Source URL: ${asset.sourceUrl}',
                          style: theme.textTheme.bodySmall,
                          maxLines: 2,
                        ),
                    ],
                  ),
                ),
                if (asset.licenseNotes != null)
                  Text(
                    'License notes: ${asset.licenseNotes}',
                    style: theme.textTheme.bodySmall,
                  ),
                Text(
                  [
                    if (asset.capturedAt != null)
                      'Captured ${Fmt.date(asset.capturedAt)}',
                    'Added ${Fmt.date(asset.createdAt)}',
                  ].join(' · '),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            key: Key('library-media-copy-${asset.id}'),
            tooltip: 'Copy media URL',
            icon: const Icon(Icons.copy_outlined),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: asset.url));
              if (context.mounted) showSnack(context, 'Media URL copied.');
            },
          ),
        ],
      ),
    );
  }
}

class _MediaAddDialog extends StatefulWidget {
  const _MediaAddDialog({required this.repository});

  final LibraryRepository repository;

  @override
  State<_MediaAddDialog> createState() => _MediaAddDialogState();
}

class _MediaAddDialogState extends State<_MediaAddDialog> {
  final _url = TextEditingController();
  final _title = TextEditingController();
  final _caption = TextEditingController();
  final _source = TextEditingController();
  final _sourceUrl = TextEditingController();
  final _licenseNotes = TextEditingController();
  final _leadId = TextEditingController();
  final _accountId = TextEditingController();
  final _capturedAt = TextEditingController();
  String _kind = LibraryMediaKinds.all.first;
  String _license = LicenseStatuses.all.first;
  Failure? _error;
  String? _localError;
  bool _saving = false;
  int _generation = 0;

  @override
  void dispose() {
    for (final controller in [
      _url,
      _title,
      _caption,
      _source,
      _sourceUrl,
      _licenseNotes,
      _leadId,
      _accountId,
      _capturedAt,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  String? _blankToNull(TextEditingController controller) {
    final value = controller.text.trim();
    return value.isEmpty ? null : value;
  }

  bool _isHttpUrl(String value) =>
      value.startsWith('https://') || value.startsWith('http://');

  Future<void> _save() async {
    final url = _url.text.trim();
    if (!_isHttpUrl(url)) {
      setState(() => _localError = 'URL must start with http:// or https://.');
      return;
    }
    final sourceUrl = _blankToNull(_sourceUrl);
    if (sourceUrl != null && !_isHttpUrl(sourceUrl)) {
      setState(
        () => _localError = 'Source URL must start with http:// or https://.',
      );
      return;
    }
    DateTime? capturedAt;
    final capturedText = _capturedAt.text.trim();
    if (capturedText.isNotEmpty) {
      capturedAt = DateTime.tryParse(capturedText);
      if (capturedAt == null) {
        setState(
          () => _localError =
              'Captured at must be an ISO 8601 date/time, '
              'e.g. 2026-12-29T10:00:00Z.',
        );
        return;
      }
    }
    final generation = ++_generation;
    setState(() {
      _saving = true;
      _error = null;
      _localError = null;
    });
    final result = await widget.repository.createMedia(
      mediaKind: _kind,
      url: url,
      leadId: _blankToNull(_leadId),
      accountId: _blankToNull(_accountId),
      title: _blankToNull(_title),
      caption: _blankToNull(_caption),
      source: _blankToNull(_source),
      sourceUrl: sourceUrl,
      licenseStatus: _license,
      licenseNotes: _blankToNull(_licenseNotes),
      capturedAt: capturedAt,
    );
    if (!mounted || generation != _generation) return;
    result.fold(
      (asset) => Navigator.of(context).pop(asset),
      (failure) => setState(() {
        _saving = false;
        _error = failure;
      }),
    );
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    String? keyName,
    String? hint,
    String? helper,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        key: keyName == null ? null : Key(keyName),
        controller: controller,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          helperText: helper,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add media asset'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'A reference only: the URL is stored with its '
                'provenance and license status; the app never '
                'fetches the remote asset.',
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                isExpanded: true,
                key: const Key('library-media-kind'),
                initialValue: _kind,
                decoration: const InputDecoration(labelText: 'Media kind'),
                items: [
                  for (final kind in LibraryMediaKinds.all)
                    DropdownMenuItem(
                      value: kind,
                      child: Text(Fmt.humanize(kind)),
                    ),
                ],
                onChanged: (value) => setState(() => _kind = value ?? _kind),
              ),
              const SizedBox(height: 12),
              _field(
                _url,
                'URL',
                keyName: 'library-media-url',
                hint: 'https://…',
              ),
              _field(_title, 'Title (optional)'),
              _field(_caption, 'Caption (optional)'),
              _field(
                _source,
                'Source (optional)',
                helper: 'Defaults to “manual” on the server.',
              ),
              _field(_sourceUrl, 'Source URL (optional)', hint: 'https://…'),
              DropdownButtonFormField<String>(
                isExpanded: true,
                key: const Key('library-media-license'),
                initialValue: _license,
                decoration: const InputDecoration(labelText: 'License status'),
                items: [
                  for (final status in LicenseStatuses.all)
                    DropdownMenuItem(
                      value: status,
                      child: Text(Fmt.humanize(status)),
                    ),
                ],
                onChanged: (value) =>
                    setState(() => _license = value ?? _license),
              ),
              const SizedBox(height: 12),
              _field(_licenseNotes, 'License notes (optional)'),
              _field(
                _leadId,
                'Lead ID (optional)',
                helper: 'Link this asset to a lead in this workspace.',
              ),
              _field(
                _accountId,
                'Account ID (optional)',
                helper: 'Link this asset to an account in this workspace.',
              ),
              _field(
                _capturedAt,
                'Captured at (optional)',
                hint: '2026-12-29T10:00:00Z',
                helper: 'ISO 8601 date/time.',
              ),
              if (_localError != null || _error != null)
                NoticeBanner(
                  message: _localError ?? _error!.message,
                  isError: true,
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('library-media-save'),
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Adding…' : 'Add asset'),
        ),
      ],
    );
  }
}
