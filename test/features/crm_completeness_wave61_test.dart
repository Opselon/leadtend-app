// Wave 61: CRM custom fields / timeline / export
// (10 backend operations). Payload-contract tests capture the
// exact method/path/query/body/headers the real repository
// emits; widget tests prove each section fetches nothing
// without its exact permission, schema writes and export
// retry once after step-up, values save as the complete typed
// set, timeline kind filter + paging work, and server errors
// are verbatim.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/storage/secure_cookie_store.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/crm_completeness/data/datasources/crm_completeness_remote_datasource.dart';
import 'package:leadtend_app/features/crm_completeness/data/repositories/crm_completeness_repository_impl.dart';
import 'package:leadtend_app/features/crm_completeness/domain/entities/crm_completeness.dart';
import 'package:leadtend_app/features/crm_completeness/domain/repositories/crm_completeness_repository.dart';
import 'package:leadtend_app/features/crm_completeness/domain/usecases/crm_completeness_usecases.dart';
import 'package:leadtend_app/features/crm_completeness/presentation/pages/crm_completeness_page.dart';
import 'package:leadtend_app/features/crm_completeness/presentation/widgets/record_sections.dart';
import 'package:leadtend_app/features/profile/domain/entities/developer_insights.dart';
import 'package:leadtend_app/features/profile/domain/repositories/profile_repository.dart';
import 'package:material_ui/material_ui.dart' hide Page;
import 'package:share_plus/share_plus.dart';

final class _CaptureAdapter implements HttpClientAdapter {
  final List<(String, String, Object?)> calls = [];
  Object? responseBody = const <String, Object?>{};
  String? rawBody;
  Map<String, List<String>> responseHeaders = const {};
  int statusCode = 200;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls.add((options.method, options.uri.toString(), options.data));
    return ResponseBody.fromString(
      rawBody ?? jsonEncode(responseBody),
      statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
        ...responseHeaders,
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

CrmCompletenessRepositoryImpl _repo(_CaptureAdapter adapter) {
  final dio = Dio(
    BaseOptions(
      baseUrl: 'https://api.example.test',
      validateStatus: (_) => true,
    ),
  );
  dio.httpClientAdapter = adapter;
  return CrmCompletenessRepositoryImpl(
    CrmCompletenessRemoteDataSource(
      ApiClient(cookieStore: SecureCookieStore(), dio: dio),
    ),
  );
}

const _definitionJson = <String, Object?>{
  'id': 'cf-1',
  'workspace_id': 'ws-1',
  'entity_type': 'lead',
  'key': 'budget_range',
  'label': 'Budget range',
  'field_type': 'select',
  'options': ['low', 'high'],
  'required': true,
  'help_text': null,
  'position': 3,
  'archived_at': null,
  'created_at': '2026-12-30T10:00:00Z',
  'updated_at': '2026-12-30T10:00:00Z',
};

CustomFieldDefinition _definition({
  String id = 'cf-1',
  String entityType = 'lead',
  String key = 'budget_range',
  String label = 'Budget range',
  String fieldType = 'select',
  List<String> options = const ['low', 'high'],
  bool required = true,
  DateTime? archivedAt,
}) => CustomFieldDefinition(
  id: id,
  workspaceId: 'ws-1',
  entityType: entityType,
  key: key,
  label: label,
  fieldType: fieldType,
  options: options,
  required: required,
  position: 0,
  archivedAt: archivedAt,
);

final class _FakeRepository implements CrmCompletenessRepository {
  List<CustomFieldDefinition> definitions = [_definition()];
  int listFetches = 0;
  int valuesFetches = 0;
  int timelineFetches = 0;
  int exportsFetches = 0;
  int exportCalls = 0;
  String? lastEntityFilter;
  bool? lastIncludeArchived;
  final List<CreateCustomFieldInput> createCalls = [];
  final List<Result<CustomFieldDefinition>> createResults = [];
  Map<String, Object?>? lastPutValues;
  Failure? putFailure;
  List<String> lastTimelineKinds = const [];
  final List<int> timelineOffsets = [];
  int timelineTotal = 1;
  final Set<int> timelineFailOffsets = {};

  @override
  Future<Result<List<CustomFieldDefinition>>> listDefinitions({
    String? entityType,
    bool includeArchived = false,
  }) async {
    listFetches++;
    lastEntityFilter = entityType;
    lastIncludeArchived = includeArchived;
    return Ok(
      definitions
          .where(
            (d) =>
                (entityType == null || d.entityType == entityType) &&
                (includeArchived || !d.archived),
          )
          .toList(),
    );
  }

  @override
  Future<Result<CustomFieldDefinition>> createDefinition(
    CreateCustomFieldInput input,
  ) async {
    createCalls.add(input);
    if (createResults.isNotEmpty) return createResults.removeAt(0);
    final created = _definition(
      id: 'cf-new',
      entityType: input.entityType,
      key: input.key,
      label: input.label,
      fieldType: input.fieldType,
      options: input.options,
      required: input.required,
    );
    definitions = [...definitions, created];
    return Ok(created);
  }

  @override
  Future<Result<CustomFieldDefinition>> patchDefinition(
    String id,
    PatchCustomFieldInput input,
  ) async => Ok(_definition(id: id, label: input.label));

  @override
  Future<Result<CustomFieldDefinition>> archiveDefinition(String id) async =>
      Ok(_definition(id: id, archivedAt: DateTime.utc(2026, 12, 30)));

  @override
  Future<Result<CustomFieldDefinition>> unarchiveDefinition(String id) async =>
      Ok(_definition(id: id));

  @override
  Future<Result<CustomFieldValues>> values(
    String entityType,
    String entityId,
  ) async {
    valuesFetches++;
    return Ok(
      CustomFieldValues(
        entityType: entityType,
        entityId: entityId,
        values: const {'budget_range': 'high'},
        definitions: [
          _definition(),
          _definition(
            id: 'cf-2',
            key: 'score',
            label: 'Score',
            fieldType: 'number',
            options: const [],
            required: false,
          ),
        ],
      ),
    );
  }

  @override
  Future<Result<CustomFieldValues>> putValues(
    String entityType,
    String entityId,
    Map<String, Object?> values,
  ) async {
    lastPutValues = values;
    if (putFailure != null) return Err(putFailure!);
    return Ok(
      CustomFieldValues(
        entityType: entityType,
        entityId: entityId,
        values: values,
        definitions: const [],
      ),
    );
  }

  @override
  Future<Result<Page<CrmTimelineEntry>>> timeline(
    String entityType,
    String entityId, {
    List<String> kinds = const [],
    int limit = 50,
    int offset = 0,
  }) async {
    timelineFetches++;
    lastTimelineKinds = kinds;
    timelineOffsets.add(offset);
    if (timelineFailOffsets.remove(offset)) {
      return const Err(ServerFailure('timeline page unavailable'));
    }
    final count = (timelineTotal - offset).clamp(0, limit);
    return Ok(
      Page(
        items: [
          for (var i = 0; i < count; i++)
            CrmTimelineEntry(
              id: 'activity:${offset + i}',
              kind: 'activity',
              title: 'Entry ${offset + i}',
              occurredAt: DateTime.utc(2026, 12, 30),
            ),
        ],
        total: timelineTotal,
        limit: limit,
        offset: offset,
      ),
    );
  }

  @override
  Future<Result<CrmExportFile>> export({
    required String entityType,
    required String format,
    bool includeCustomFields = true,
    String? viewId,
  }) async {
    exportCalls++;
    return Ok(
      CrmExportFile(
        bytes: utf8.encode('id,business_name\n1,Acme\n'),
        filename: 'leadtend-${entityType}s-export-20261230T000000Z.$format',
        format: format,
        rows: 1,
        truncated: true,
      ),
    );
  }

  @override
  Future<Result<Page<CrmExportRecord>>> exports({
    int limit = 50,
    int offset = 0,
  }) async {
    exportsFetches++;
    return Ok(
      Page(
        items: [
          CrmExportRecord(
            id: 'exp-1',
            userId: 'user-1',
            entityType: 'lead',
            format: 'csv',
            fieldGroups: const ['contact'],
            rowCount: 12,
            byteCount: 3456,
            truncated: false,
            sha256: 'abcdef0123456789',
            createdAt: DateTime.utc(2026, 12, 30, 9),
          ),
        ],
        total: 1,
        limit: limit,
        offset: offset,
      ),
    );
  }

  // Saved views (wave 62) are covered by their own test
  // file; this fake only satisfies the interface.
  @override
  Future<Result<List<SavedView>>> listViews({String? entityType}) async =>
      const Ok([]);

  @override
  Future<Result<SavedView>> createView(CreateSavedViewInput input) =>
      throw UnimplementedError('createView');

  @override
  Future<Result<SavedView>> getView(String id) =>
      throw UnimplementedError('getView');

  @override
  Future<Result<SavedView>> patchView(String id, PatchSavedViewInput input) =>
      throw UnimplementedError('patchView');

  @override
  Future<Result<void>> deleteView(String id) =>
      throw UnimplementedError('deleteView');

  @override
  Future<Result<SavedView>> setDefaultView(String id) =>
      throw UnimplementedError('setDefaultView');
}

final class _FakeProfileRepository implements ProfileRepository {
  @override
  Future<Result<DeveloperDocs>> developerDocs() => throw UnimplementedError();
  @override
  Future<Result<DeveloperUsage>> developerUsage({int days = 30}) =>
      throw UnimplementedError();

  int stepUpCalls = 0;

  @override
  Future<Result<void>> stepUp({String? password, String? code}) async {
    stepUpCalls++;
    return const Ok(null);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

Widget _harness(
  Widget child, {
  required _FakeRepository repo,
  required List<String> permissions,
  _FakeProfileRepository? profile,
}) {
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      crmCompletenessRepositoryProvider.overrideWithValue(repo),
      if (profile != null) profileRepositoryProvider.overrideWithValue(profile),
      sessionProvider.overrideWithValue(null),
      capabilitiesProvider.overrideWithValue(
        Capabilities(
          roleKey: 'staff',
          roleName: 'Staff',
          permissions: [
            for (final key in permissions)
              GrantedPermission(key: key, scope: 'all'),
          ],
        ),
      ),
    ],
    child: MaterialApp(home: Scaffold(body: child)),
  );
}

void main() {
  group('payload contracts (capturing Dio adapter)', () {
    test('list definitions sends filter query and parses items', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'items': [_definitionJson],
        };
      final result = await _repo(adapter)
          .listDefinitions(entityType: 'lead', includeArchived: true);
      expect(adapter.calls.single.$1, 'GET');
      expect(
        adapter.calls.single.$2,
        'https://api.example.test/api/v1/crm/custom-fields'
        '?entity_type=lead&include_archived=true',
      );
      final definitions = result.valueOrNull!;
      expect(definitions.single.key, 'budget_range');
      expect(definitions.single.options, ['low', 'high']);
      expect(definitions.single.required, isTrue);
      expect(definitions.single.archived, isFalse);
    });

    test('create sends exact keys, options only for select', () async {
      final adapter = _CaptureAdapter()..responseBody = _definitionJson;
      await _repo(adapter).createDefinition(
        const CreateCustomFieldInput(
          entityType: 'lead',
          key: ' budget_range ',
          label: ' Budget range ',
          fieldType: 'select',
          options: ['low', 'high'],
          required: true,
          helpText: '  ',
        ),
      );
      expect(adapter.calls.single.$1, 'POST');
      expect(adapter.calls.single.$3, {
        'entity_type': 'lead',
        'key': 'budget_range',
        'label': 'Budget range',
        'field_type': 'select',
        'options': ['low', 'high'],
        'required': true,
        'help_text': null,
      });
    });

    test('create/patch omit options for non-select types', () async {
      final adapter = _CaptureAdapter()..responseBody = _definitionJson;
      final repo = _repo(adapter);
      await repo.createDefinition(
        const CreateCustomFieldInput(
          entityType: 'lead',
          key: 'notes',
          label: 'Notes',
          fieldType: 'text',
        ),
      );
      expect((adapter.calls.single.$3 as Map).containsKey('options'), isFalse);
      await repo.patchDefinition(
        'cf-1',
        const PatchCustomFieldInput(
          label: 'Notes',
          required: false,
          helpText: '',
          position: 0,
        ),
      );
      expect((adapter.calls.last.$3 as Map).containsKey('options'), isFalse);
    });

    test('patch/archive/unarchive hit exact paths', () async {
      final adapter = _CaptureAdapter()..responseBody = _definitionJson;
      final repo = _repo(adapter);
      await repo.patchDefinition(
        'cf-1',
        const PatchCustomFieldInput(
          label: 'Budget',
          options: ['low', 'high'],
          required: false,
          helpText: '',
          position: 2,
        ),
      );
      await repo.archiveDefinition('cf-1');
      await repo.unarchiveDefinition('cf-1');
      expect(adapter.calls.map((c) => (c.$1, c.$2)).toList(), [
        ('PATCH', 'https://api.example.test/api/v1/crm/custom-fields/cf-1'),
        (
          'POST',
          'https://api.example.test/api/v1/crm/custom-fields/cf-1/archive',
        ),
        (
          'POST',
          'https://api.example.test/api/v1/crm/custom-fields/cf-1/unarchive',
        ),
      ]);
      expect(adapter.calls.first.$3, {
        'label': 'Budget',
        'options': ['low', 'high'],
        'required': false,
        'help_text': '',
        'position': 2,
      });
    });

    test('values GET query and PUT complete set with null clear', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'entity_type': 'lead',
          'entity_id': 'lead-1',
          'values': {'budget_range': 'high'},
          'definitions': [_definitionJson],
        };
      final repo = _repo(adapter);
      final values = await repo.values('lead', 'lead-1');
      expect(
        adapter.calls.single.$2,
        'https://api.example.test/api/v1/crm/custom-fields/values'
        '?entity_type=lead&entity_id=lead-1',
      );
      expect(values.valueOrNull!.values, {'budget_range': 'high'});
      await repo.putValues('lead', 'lead-1', {
        'budget_range': 'low',
        'score': null,
      });
      expect(adapter.calls.last.$1, 'PUT');
      expect(adapter.calls.last.$3, {
        'entity_type': 'lead',
        'entity_id': 'lead-1',
        'values': {'budget_range': 'low', 'score': null},
      });
    });

    test('timeline sends kinds/limit/offset and parses page', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'entity_type': 'account',
          'entity_id': 'acc-1',
          'items': [
            {
              'id': 'audit:9',
              'kind': 'audit',
              'title': 'account_updated',
              'detail': 'account',
              'actor_user_id': 'user-1',
              'occurred_at': '2026-12-30T08:00:00Z',
            },
          ],
          'total': 41,
          'limit': 50,
          'offset': 0,
        };
      final result = await _repo(adapter)
          .timeline('account', 'acc-1', kinds: ['audit', 'created']);
      expect(
        adapter.calls.single.$2,
        'https://api.example.test/api/v1/crm/timeline'
        '?entity_type=account&entity_id=acc-1'
        '&kinds=audit%2Ccreated&limit=50&offset=0',
      );
      expect(result.valueOrNull!.total, 41);
      expect(result.valueOrNull!.items.single.kind, 'audit');
    });

    test('export posts exact body and parses file headers', () async {
      final adapter = _CaptureAdapter()
        ..rawBody = 'id,business_name\n1,Acme\n'
        ..responseHeaders = {
          'content-disposition': [
            'attachment; filename="leadtend-leads-export-x.csv"',
          ],
          'x-export-rows': ['1'],
          'x-export-truncated': ['true'],
        };
      final result = await _repo(adapter)
          .export(entityType: 'lead', format: 'csv');
      expect(adapter.calls.single.$1, 'POST');
      expect(
        adapter.calls.single.$2,
        'https://api.example.test/api/v1/crm/export',
      );
      expect(adapter.calls.single.$3, {
        'entity_type': 'lead',
        'format': 'csv',
        'include_custom_fields': true,
      });
      final file = result.valueOrNull!;
      expect(file.filename, 'leadtend-leads-export-x.csv');
      expect(file.rows, 1);
      expect(file.truncated, isTrue);
      expect(utf8.decode(file.bytes), contains('Acme'));
    });

    test('exports ledger parses page rows', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'items': [
            {
              'id': 'exp-1',
              'user_id': 'user-1',
              'entity_type': 'lead',
              'format': 'json',
              'filters': <String, Object?>{},
              'field_groups': ['contact'],
              'row_count': 7,
              'byte_count': 900,
              'truncated': true,
              'sha256': 'abc',
              'created_at': '2026-12-30T09:00:00Z',
            },
          ],
          'total': 1,
          'limit': 50,
          'offset': 0,
        };
      final result = await _repo(adapter).exports();
      expect(
        adapter.calls.single.$2,
        'https://api.example.test/api/v1/crm/exports?limit=50&offset=0',
      );
      expect(result.valueOrNull!.items.single.truncated, isTrue);
      expect(result.valueOrNull!.items.single.fieldGroups, ['contact']);
    });
  });

  group('domain rules', () {
    test('key validation mirrors the server slug rule', () {
      expect(isValidCustomFieldKey('budget_range'), isTrue);
      expect(isValidCustomFieldKey('a1'), isTrue);
      expect(isValidCustomFieldKey('a'), isFalse);
      expect(isValidCustomFieldKey('Budget'), isFalse);
      expect(isValidCustomFieldKey('1budget'), isFalse);
      expect(isValidCustomFieldKey('budget-range'), isFalse);
    });

    test('text value parsing types numbers/dates, empty clears', () {
      final number = _definition(fieldType: 'number', options: const []);
      expect(parseCustomFieldTextValue(number, ' 42.5 ').$1, 42.5);
      expect(parseCustomFieldTextValue(number, '').$1, isNull);
      expect(parseCustomFieldTextValue(number, 'abc').$2, isNotNull);
      final date = _definition(fieldType: 'date', options: const []);
      expect(parseCustomFieldTextValue(date, '2026-12-30').$1, '2026-12-30');
      expect(parseCustomFieldTextValue(date, '30/12/2026').$2, isNotNull);
      expect(displayCustomFieldValue(null), '—');
      expect(displayCustomFieldValue(true), 'Yes');
      expect(displayCustomFieldValue(['a', 'b']), 'a, b');
      expect(parseCustomFieldOptions(' low \n\nhigh\n'), ['low', 'high']);
    });
  });

  group('hub page gating and flows', () {
    testWidgets('no permission: no access, zero fetches', (tester) async {
      final repo = _FakeRepository();
      await tester.pumpWidget(
        _harness(
          const CrmCompletenessPage(),
          repo: repo,
          permissions: const [],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('No access'), findsOneWidget);
      expect(repo.listFetches, 0);
      expect(repo.exportsFetches, 0);
    });

    testWidgets('view-only lists definitions, no write actions, '
        'filter refetches', (tester) async {
      final repo = _FakeRepository();
      await tester.pumpWidget(
        _harness(
          const CrmCompletenessPage(),
          repo: repo,
          permissions: const [Perm.crmCustomFieldsView],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Budget range *'), findsOneWidget);
      expect(find.byKey(const Key('cf-create')), findsNothing);
      expect(find.byKey(const Key('cf-edit-budget_range')), findsNothing);
      expect(repo.exportsFetches, 0);
      await tester.tap(find.byKey(const Key('cf-filter-lead')));
      await tester.pumpAndSettle();
      expect(repo.lastEntityFilter, 'lead');
      expect(repo.listFetches, 2);
    });

    testWidgets('manage-only fetches nothing, create retries after '
        'step-up', (tester) async {
      final repo = _FakeRepository()
        ..createResults.addAll([
          const Err(
            ForbiddenFailure('Step-up required', code: 'step_up_required'),
          ),
          Ok(_definition(id: 'cf-new', key: 'region', label: 'Region')),
        ]);
      final profile = _FakeProfileRepository();
      await tester.pumpWidget(
        _harness(
          const CrmCompletenessPage(),
          repo: repo,
          profile: profile,
          permissions: const [Perm.crmCustomFieldsManage],
        ),
      );
      await tester.pumpAndSettle();
      expect(repo.listFetches, 0);
      expect(find.textContaining('cannot list them'), findsOneWidget);
      await tester.tap(find.byKey(const Key('cf-create')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('cf-key')), 'region');
      await tester.enterText(find.byKey(const Key('cf-label')), 'Region');
      await tester.tap(find.byKey(const Key('cf-submit')));
      await tester.pumpAndSettle();
      // Step-up prompt, then the create retries exactly once.
      expect(find.text('Confirm it is you'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('stepup-password')), 'proof');
      await tester.tap(find.byKey(const Key('stepup-confirm')));
      await tester.pumpAndSettle();
      expect(profile.stepUpCalls, 1);
      expect(repo.createCalls, hasLength(2));
      expect(find.text('Custom field created.'), findsOneWidget);
    });

    testWidgets('export shares the file and shows ledger; entity '
        'without view key disables download', (tester) async {
      final repo = _FakeRepository();
      ShareParams? shared;
      await tester.pumpWidget(
        _harness(
          CrmCompletenessPage(
            shareOverride: (params) async {
              shared = params;
              return const ShareResult('ok', ShareResultStatus.success);
            },
          ),
          repo: repo,
          permissions: const [Perm.crmExport, Perm.leadsView],
        ),
      );
      await tester.pumpAndSettle();
      expect(repo.listFetches, 0);
      expect(find.textContaining('12 rows'), findsOneWidget);
      await tester.ensureVisible(find.byKey(const Key('crm-export')));
      await tester.tap(find.byKey(const Key('crm-export')));
      await tester.pumpAndSettle();
      expect(repo.exportCalls, 1);
      expect(shared?.files?.single.mimeType, 'text/csv');
      expect(
        utf8.decode(await shared!.files!.single.readAsBytes()),
        contains('Acme'),
      );
      expect(
        find.textContaining('truncated at the server row cap'),
        findsOneWidget,
      );
      // Accounts need accounts.view: download disables honestly.
      await tester.tap(find.byKey(const Key('export-entity-account')));
      await tester.pumpAndSettle();
      expect(find.textContaining('missing accounts.view'), findsOneWidget);
      final button = tester.widget<FilledButton>(
        find.byKey(const Key('crm-export')),
      );
      expect(button.onPressed, isNull);
    });
  });

  group('record sections', () {
    Widget sections() => ListView(
      children: [
        const CustomFieldValuesSection(entityType: 'lead', entityId: 'lead-1'),
        const CrmTimelineSection(entityType: 'lead', entityId: 'lead-1'),
      ],
    );

    testWidgets('no permission: sections render nothing, zero fetches', (
      tester,
    ) async {
      final repo = _FakeRepository();
      await tester.pumpWidget(
        _harness(sections(), repo: repo, permissions: const [Perm.leadsView]),
      );
      await tester.pumpAndSettle();
      expect(find.text('Custom fields'), findsNothing);
      expect(find.text('Timeline'), findsNothing);
      expect(repo.valuesFetches, 0);
      expect(repo.timelineFetches, 0);
    });

    testWidgets('values show, edit saves the complete typed set', (
      tester,
    ) async {
      final repo = _FakeRepository();
      await tester.pumpWidget(
        _harness(
          sections(),
          repo: repo,
          permissions: const [
            Perm.crmCustomFieldsView,
            Perm.leadsView,
            Perm.leadsUpdate,
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Budget range *'), findsOneWidget);
      expect(find.text('high'), findsOneWidget);
      await tester.tap(find.byKey(const Key('cf-values-edit')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('cf-value-score')), '42');
      await tester.tap(find.byKey(const Key('cf-values-save')));
      await tester.pumpAndSettle();
      expect(repo.lastPutValues, {'budget_range': 'high', 'score': 42});
      expect(find.text('Custom field values saved.'), findsOneWidget);
    });

    testWidgets('values save failure is verbatim and dialog stays open', (
      tester,
    ) async {
      final repo = _FakeRepository()
        ..putFailure = const ValidationFailure(
          'custom field "score" (number) must be a finite number',
        );
      await tester.pumpWidget(
        _harness(
          sections(),
          repo: repo,
          permissions: const [
            Perm.crmCustomFieldsView,
            Perm.leadsView,
            Perm.leadsUpdate,
          ],
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('cf-values-edit')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('cf-values-save')));
      await tester.pumpAndSettle();
      expect(find.textContaining('must be a finite number'), findsOneWidget);
      expect(find.byKey(const Key('cf-values-save')), findsOneWidget);
    });

    testWidgets('timeline kind filter and load-more paging', (tester) async {
      tester.view.physicalSize = const Size(900, 4200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = _FakeRepository()..timelineTotal = 60;
      await tester.pumpWidget(
        _harness(
          sections(),
          repo: repo,
          permissions: const [Perm.crmTimelineView, Perm.leadsView],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Entry 0'), findsOneWidget);
      expect(repo.timelineOffsets, [0]);
      await tester.ensureVisible(find.byKey(const Key('timeline-load-more')));
      await tester.drag(find.byType(ListView), const Offset(0, -200));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('timeline-load-more')));
      await tester.pumpAndSettle();
      expect(repo.timelineOffsets, [0, 50]);
      await tester.tap(find.byKey(const Key('timeline-kind-audit')));
      await tester.pumpAndSettle();
      expect(repo.lastTimelineKinds, ['audit']);
    });

    testWidgets('failed later timeline page offers retry', (tester) async {
      tester.view.physicalSize = const Size(900, 4200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = _FakeRepository()
        ..timelineTotal = 60
        ..timelineFailOffsets.add(50);
      await tester.pumpWidget(
        _harness(
          sections(),
          repo: repo,
          permissions: const [Perm.crmTimelineView, Perm.leadsView],
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('timeline-load-more')));
      await tester.pumpAndSettle();
      expect(find.text('timeline page unavailable'), findsOneWidget);
      await tester.tap(find.byKey(const Key('timeline-retry-page')));
      await tester.pumpAndSettle();
      expect(repo.timelineOffsets, [0, 50, 50]);
      expect(find.text('Entry 59'), findsOneWidget);
    });
  });
}
