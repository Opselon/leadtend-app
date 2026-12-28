import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/app/shell.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/domain/entities/session.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/crm_communication_templates/data/models/communication_template_models.dart';
import 'package:leadtend_app/features/crm_communication_templates/domain/entities/communication_template.dart';
import 'package:leadtend_app/features/crm_communication_templates/domain/repositories/communication_templates_repository.dart';
import 'package:leadtend_app/features/crm_communication_templates/domain/usecases/communication_template_usecases.dart';
import 'package:leadtend_app/features/crm_communication_templates/presentation/controllers/communication_templates_controller.dart';
import 'package:leadtend_app/features/crm_communication_templates/presentation/pages/communication_templates_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;

/// In-memory stand-in for the backend contract (test fixture
/// only): channel filter + pagination like the server, name
/// trimmed, empty subject stored as null, is_active true.
final class _FakeRepository implements CommunicationTemplatesRepository {
  _FakeRepository([List<CommunicationTemplate>? seed]) : templates = [...?seed];

  final List<CommunicationTemplate> templates;
  int listFetches = 0;
  int createCalls = 0;
  String? lastChannel;
  int? lastOffset;
  CommunicationTemplateInput? lastCreate;
  Failure? listFailure;
  Failure? createFailure;
  Completer<void>? firstListGate;
  List<CommunicationTemplate>? firstListResult;
  List<CommunicationTemplate>? listSnapshot;
  var _seq = 0;

  @override
  Future<Result<CommunicationTemplatePage>> list({
    String? channel,
    int limit = 50,
    int offset = 0,
  }) async {
    listFetches++;
    lastChannel = channel;
    lastOffset = offset;
    if (listFetches == 1 && firstListGate != null) {
      await firstListGate!.future;
      final items = firstListResult ?? const <CommunicationTemplate>[];
      return Ok(
        CommunicationTemplatePage(templates: items, total: items.length),
      );
    }
    if (listFailure != null) {
      final failure = listFailure!;
      listFailure = null;
      return Err(failure);
    }
    final all = listSnapshot ?? templates;
    final filtered = [
      for (final t in all)
        if (channel == null || t.channel == channel) t,
    ];
    return Ok(
      CommunicationTemplatePage(
        templates: filtered.skip(offset).take(limit).toList(),
        total: filtered.length,
      ),
    );
  }

  @override
  Future<Result<CommunicationTemplate>> create(
    CommunicationTemplateInput input,
  ) async {
    createCalls++;
    lastCreate = input;
    if (createFailure != null) return Err(createFailure!);
    final template = CommunicationTemplate(
      id: 'tpl-${++_seq}',
      workspaceId: 'ws-1',
      name: input.name.trim(),
      channel: input.channel,
      subject: (input.subject?.trim().isEmpty ?? true)
          ? null
          : input.subject!.trim(),
      body: input.body,
      isActive: true,
      updatedAt: DateTime.utc(2026, 12, 28),
    );
    templates.add(template);
    return Ok(template);
  }
}

CommunicationTemplate _template({
  String id = 'tpl-1',
  String name = 'Welcome message',
  String channel = 'whatsapp',
  String? subject,
  String body = 'Hi there, welcome aboard.',
  bool isActive = true,
}) => CommunicationTemplate(
  id: id,
  workspaceId: 'ws-1',
  name: name,
  channel: channel,
  subject: subject,
  body: body,
  isActive: isActive,
  updatedAt: DateTime.utc(2026, 12, 28),
);

Widget _harness(_FakeRepository repo, {required List<String> permissions}) {
  final router = GoRouter(
    initialLocation: '/crm/communication-templates',
    routes: [
      GoRoute(
        path: '/crm/communication-templates',
        builder: (_, _) => const Scaffold(body: CommunicationTemplatesPage()),
      ),
    ],
  );
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      communicationTemplatesRepositoryProvider.overrideWithValue(repo),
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
    child: MaterialApp.router(routerConfig: router),
  );
}

Finder _dialogField(int index) => find
    .descendant(of: find.byType(AlertDialog), matching: find.byType(TextField))
    .at(index);

void main() {
  group('models (backend contract)', () {
    test('page parses {items,total}, nullable subject/created_by', () {
      final page = CommunicationTemplateModels.page({
        'items': [
          {
            'id': 'tpl-1',
            'workspace_id': 'ws-1',
            'name': 'Welcome',
            'channel': 'whatsapp',
            'subject': null,
            'body': 'Hi',
            'is_active': true,
            'created_by': null,
            'created_at': '2026-12-27T10:00:00Z',
            'updated_at': '2026-12-28T10:00:00Z',
          },
        ],
        'total': 7,
      });
      expect(page.total, 7);
      expect(page.templates.single.channel, 'whatsapp');
      expect(page.templates.single.subject, isNull);
      expect(page.templates.single.createdBy, isNull);
      expect(page.templates.single.isActive, isTrue);
    });

    test('create response unwraps {data}', () {
      final template = CommunicationTemplateModels.dataTemplate({
        'data': {
          'id': 'tpl-9',
          'workspace_id': 'ws-1',
          'name': 'Promo',
          'channel': 'sms',
          'subject': 'Sale',
          'body': 'Body',
          'is_active': false,
        },
      });
      expect(template.id, 'tpl-9');
      expect(template.subject, 'Sale');
      expect(template.isActive, isFalse);
    });

    test('body sends exact keys, name trimmed, subject null empty', () {
      final body = CommunicationTemplateModels.body(
        const CommunicationTemplateInput(
          name: '  Welcome  ',
          channel: 'telegram',
          subject: '   ',
          body: '  keep my spacing  ',
        ),
      );
      expect(body.keys.toSet(), {'name', 'channel', 'subject', 'body'});
      expect(body, {
        'name': 'Welcome',
        'channel': 'telegram',
        'subject': null,
        'body': '  keep my spacing  ',
      });
    });
  });

  group('validation, labels and filtering mirror the contract', () {
    test('empty name/body and unknown channel use server messages', () {
      expect(
        validateCommunicationTemplateInput(
          const CommunicationTemplateInput(
            name: ' ',
            channel: 'email',
            body: 'Body',
          ),
        ),
        'name and body must not be empty',
      );
      expect(
        validateCommunicationTemplateInput(
          const CommunicationTemplateInput(
            name: 'Name',
            channel: 'email',
            body: '  ',
          ),
        ),
        'name and body must not be empty',
      );
      expect(
        validateCommunicationTemplateInput(
          const CommunicationTemplateInput(
            name: 'Name',
            channel: 'fax',
            body: 'Body',
          ),
        ),
        'channel must be one of: email, whatsapp, instagram, '
        'telegram, sms, other',
      );
      expect(
        validateCommunicationTemplateInput(
          const CommunicationTemplateInput(
            name: 'Name',
            channel: 'sms',
            body: 'Body',
          ),
        ),
        isNull,
      );
    });

    test('channel labels: known proper, unknown verbatim', () {
      expect(communicationChannelLabel('whatsapp'), 'WhatsApp');
      expect(communicationChannelLabel('sms'), 'SMS');
      expect(communicationChannelLabel('carrier_pigeon'), 'carrier_pigeon');
    });

    test('search matches name/channel label/subject/body', () {
      final templates = [
        _template(),
        _template(
          id: 'tpl-2',
          name: 'Sale alert',
          channel: 'sms',
          subject: 'Weekend sale',
          body: 'Plain',
        ),
      ];
      expect(filterCommunicationTemplates(templates, query: 'whatsapp'), [
        templates.first,
      ]);
      expect(filterCommunicationTemplates(templates, query: 'weekend'), [
        templates.last,
      ]);
      expect(filterCommunicationTemplates(templates, query: 'welcome'), [
        templates.first,
      ]);
    });

    test('capabilities gate access and shell destination', () {
      Capabilities caps(List<String> keys) => Capabilities(
        roleKey: 'staff',
        roleName: 'Staff',
        permissions: [
          for (final key in keys) GrantedPermission(key: key, scope: 'all'),
        ],
      );
      expect(caps(const []).hasCommunicationTemplatesAccess, isFalse);
      expect(
        caps(const [Perm.templatesView]).hasCommunicationTemplatesAccess,
        isTrue,
      );
      expect(
        caps(const [Perm.templatesManage]).hasCommunicationTemplatesAccess,
        isTrue,
      );
      expect(
        destinationsFor(caps(const [Perm.templatesView])).map((d) => d.path),
        contains('/crm/communication-templates'),
      );
      expect(
        destinationsFor(caps(const [])).map((d) => d.path),
        isNot(contains('/crm/communication-templates')),
      );
    });
  });

  testWidgets('no template keys: no-access, fetches nothing', (tester) async {
    final repo = _FakeRepository([_template()]);
    await tester.pumpWidget(_harness(repo, permissions: const []));
    await tester.pumpAndSettle();
    expect(find.text('No access'), findsOneWidget);
    expect(repo.listFetches, 0);
  });

  testWidgets('manage without view: notice, no fetch, can create', (
    tester,
  ) async {
    final repo = _FakeRepository([_template()]);
    await tester.pumpWidget(
      _harness(repo, permissions: const [Perm.templatesManage]),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('cannot view them'), findsOneWidget);
    expect(repo.listFetches, 0);

    await tester.tap(find.widgetWithText(FilledButton, 'New template'));
    await tester.pumpAndSettle();
    await tester.enterText(_dialogField(0), 'Onboarding note');
    await tester.enterText(_dialogField(2), 'Hello and welcome.');
    await tester.tap(find.widgetWithText(FilledButton, 'Create template').last);
    await tester.pumpAndSettle();
    expect(repo.createCalls, 1);
    expect(repo.lastCreate!.channel, 'email');
    // Creating must not trigger a list fetch without view.
    expect(repo.listFetches, 0);
    expect(find.textContaining('Created template'), findsOneWidget);
  });

  testWidgets('view-only: read-only list, channel filter, detail', (
    tester,
  ) async {
    final repo = _FakeRepository([
      _template(),
      _template(
        id: 'tpl-2',
        name: 'Sale alert',
        channel: 'sms',
        subject: 'Weekend sale',
        body: 'Plain body',
        isActive: false,
      ),
    ]);
    await tester.pumpWidget(
      _harness(repo, permissions: const [Perm.templatesView]),
    );
    await tester.pumpAndSettle();
    expect(repo.listFetches, 1);
    expect(find.text('Welcome message'), findsOneWidget);
    expect(find.text('WhatsApp'), findsWidgets);
    expect(find.text('No subject'), findsOneWidget);
    expect(find.text('Inactive'), findsOneWidget);
    expect(find.textContaining('cannot create'), findsOneWidget);
    expect(find.text('New template'), findsNothing);
    expect(find.text('Edit'), findsNothing);
    expect(find.text('Delete'), findsNothing);

    await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'SMS'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'SMS'));
    await tester.pumpAndSettle();
    expect(repo.lastChannel, 'sms');
    expect(find.text('Welcome message'), findsNothing);
    expect(find.text('Sale alert'), findsOneWidget);
    expect(find.textContaining('Showing 1 of 1'), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, 'All channels'));
    await tester.pumpAndSettle();
    expect(repo.lastChannel, isNull);
    await tester.ensureVisible(find.text('View').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('View').first);
    await tester.pumpAndSettle();
    expect(find.byType(SelectableText), findsWidgets);
    expect(find.text('Hi there, welcome aboard.'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(repo.createCalls, 0);
  });

  testWidgets('manage create flow with channel pick + validation', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repo = _FakeRepository();
    await tester.pumpWidget(
      _harness(
        repo,
        permissions: const [Perm.templatesView, Perm.templatesManage],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No communication templates yet'), findsOneWidget);

    await tester.ensureVisible(
      find.widgetWithText(FilledButton, 'Create template'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Create template'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.widgetWithText(FilledButton, 'Create template').last,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Create template').last);
    await tester.pumpAndSettle();
    expect(find.text('name and body must not be empty'), findsOneWidget);
    expect(repo.createCalls, 0);

    await tester.enterText(_dialogField(0), 'Welcome message');
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Telegram').last);
    await tester.pumpAndSettle();
    await tester.enterText(_dialogField(2), 'Hi there, welcome aboard.');
    await tester.tap(find.widgetWithText(FilledButton, 'Create template').last);
    await tester.pumpAndSettle();
    expect(repo.createCalls, 1);
    expect(repo.lastCreate!.channel, 'telegram');
    expect(repo.lastCreate!.subject!.trim(), isEmpty);
    // List reloads after create (server name order + total).
    expect(repo.listFetches, 2);
    expect(find.text('Welcome message'), findsOneWidget);
    expect(find.text('Telegram'), findsWidgets);
    expect(find.text('Active'), findsOneWidget);
  });

  testWidgets('409 duplicate name shown verbatim, dialog stays open', (
    tester,
  ) async {
    final repo = _FakeRepository()
      ..createFailure = const ValidationFailure(
        'A template with this name already exists in the workspace',
        code: 'conflict',
      );
    await tester.pumpWidget(
      _harness(
        repo,
        permissions: const [Perm.templatesView, Perm.templatesManage],
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'New template'));
    await tester.pumpAndSettle();
    await tester.enterText(_dialogField(0), 'Welcome message');
    await tester.enterText(_dialogField(2), 'Body');
    await tester.tap(find.widgetWithText(FilledButton, 'Create template').last);
    await tester.pumpAndSettle();
    expect(
      find.text('A template with this name already exists in the workspace'),
      findsOneWidget,
    );
    expect(find.byType(AlertDialog), findsOneWidget);
  });

  testWidgets('list error shown verbatim with retry', (tester) async {
    final repo = _FakeRepository([_template()])
      ..listFailure = const ServerFailure(
        'templates are temporarily unavailable',
        statusCode: 500,
      );
    await tester.pumpWidget(
      _harness(repo, permissions: const [Perm.templatesView]),
    );
    await tester.pumpAndSettle();
    expect(find.text('templates are temporarily unavailable'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome message'), findsOneWidget);
    expect(repo.listFetches, 2);
  });

  test('stale list response discarded after workspace switch', () async {
    final repo =
        _FakeRepository([
            _template(id: 'tpl-ws2', name: 'Workspace two template'),
          ])
          ..firstListGate = Completer<void>()
          ..firstListResult = [_template(name: 'Workspace one template')];
    final sessionState = NotifierProvider<_SessionNotifier, Session?>(
      () => _SessionNotifier(_session('ws-1')),
    );
    final container = ProviderContainer(
      overrides: [
        communicationTemplatesRepositoryProvider.overrideWithValue(repo),
        sessionProvider.overrideWith((ref) => ref.watch(sessionState)),
      ],
    );
    addTearDown(container.dispose);
    final subscription = container.listen(
      communicationTemplatesProvider,
      (_, _) {},
    );
    addTearDown(subscription.close);
    await Future<void>.delayed(Duration.zero);
    expect(repo.listFetches, 1);

    container.read(sessionState.notifier).set(_session('ws-2'));
    expect(container.read(communicationTemplatesProvider).templates, isEmpty);
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(
      container.read(communicationTemplatesProvider).templates.single.name,
      'Workspace two template',
    );

    repo.firstListGate!.complete();
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(
      container.read(communicationTemplatesProvider).templates.single.name,
      'Workspace two template',
    );
  });
}

Session _session(String ws) => Session(
  user: const AppUser(id: 'u1', email: 'a@b.c', displayName: 'A'),
  workspace: Workspace(id: ws, name: ws, slug: ws),
  role: 'admin',
  roleKey: 'admin',
  roleName: 'Admin',
  capabilities: const Capabilities.none(),
);

final class _SessionNotifier extends Notifier<Session?> {
  _SessionNotifier(this._initial);
  final Session? _initial;
  @override
  Session? build() => _initial;
  void set(Session? value) => state = value;
}
