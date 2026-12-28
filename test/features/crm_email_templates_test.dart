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
import 'package:leadtend_app/features/crm_email_templates/data/models/email_template_models.dart';
import 'package:leadtend_app/features/crm_email_templates/domain/entities/email_template.dart';
import 'package:leadtend_app/features/crm_email_templates/domain/repositories/email_templates_repository.dart';
import 'package:leadtend_app/features/crm_email_templates/domain/usecases/email_template_usecases.dart';
import 'package:leadtend_app/features/crm_email_templates/presentation/controllers/email_templates_controller.dart';
import 'package:leadtend_app/features/crm_email_templates/presentation/pages/email_templates_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;

/// In-memory stand-in for the backend contract (test fixture
/// only). Like the server, it extracts `{{variable}}` names from
/// the body on save, deduped and sorted.
final class _FakeEmailTemplatesRepository implements EmailTemplatesRepository {
  _FakeEmailTemplatesRepository([List<EmailTemplate>? seed])
    : templates = [...?seed];

  final List<EmailTemplate> templates;
  int listFetches = 0;
  int createCalls = 0;
  int updateCalls = 0;
  int deleteCalls = 0;
  EmailTemplateInput? lastCreate;
  EmailTemplateInput? lastUpdate;
  String? lastDeletedId;
  Failure? listFailure;
  Failure? createFailure;
  Failure? updateFailure;
  Completer<void>? firstListGate;
  Completer<void>? createGate;
  List<EmailTemplate>? firstListResult;
  List<EmailTemplate>? listSnapshot;
  var _seq = 0;

  static List<String> _variables(String body) =>
      RegExp(r'\{\{\s*([A-Za-z0-9_]+)\s*\}\}')
          .allMatches(body)
          .map((m) => m.group(1)!)
          .toSet()
          .toList()
        ..sort();

  EmailTemplate _fromInput(String id, EmailTemplateInput input) =>
      EmailTemplate(
        id: id,
        workspaceId: 'ws-1',
        name: input.name.trim(),
        subject: (input.subject?.trim().isEmpty ?? true)
            ? null
            : input.subject!.trim(),
        body: input.body,
        variables: _variables(input.body),
        isActive: input.isActive,
        updatedAt: DateTime.utc(2026, 12, 28),
      );

  @override
  Future<Result<List<EmailTemplate>>> list() async {
    listFetches++;
    if (listFetches == 1 && firstListGate != null) {
      await firstListGate!.future;
      return Ok(firstListResult ?? const []);
    }
    if (listFailure != null) {
      final failure = listFailure!;
      listFailure = null;
      return Err(failure);
    }
    return Ok(listSnapshot ?? [...templates]);
  }

  @override
  Future<Result<EmailTemplate>> create(EmailTemplateInput input) async {
    createCalls++;
    lastCreate = input;
    await createGate?.future;
    if (createFailure != null) return Err(createFailure!);
    final template = _fromInput('tpl-${++_seq}', input);
    templates.add(template);
    return Ok(template);
  }

  @override
  Future<Result<EmailTemplate>> update(
    String id,
    EmailTemplateInput input,
  ) async {
    updateCalls++;
    lastUpdate = input;
    if (updateFailure != null) return Err(updateFailure!);
    final template = _fromInput(id, input);
    final index = templates.indexWhere((t) => t.id == id);
    if (index >= 0) templates[index] = template;
    return Ok(template);
  }

  @override
  Future<Result<void>> delete(String id) async {
    deleteCalls++;
    lastDeletedId = id;
    templates.removeWhere((t) => t.id == id);
    return const Ok(null);
  }
}

EmailTemplate _template({
  String id = 'tpl-1',
  String name = 'Welcome email',
  String? subject = 'Welcome to {{company}}',
  String body = 'Hi {{first_name}}, welcome to {{company}}.',
  List<String> variables = const ['company', 'first_name'],
  bool isActive = true,
}) => EmailTemplate(
  id: id,
  workspaceId: 'ws-1',
  name: name,
  subject: subject,
  body: body,
  variables: variables,
  isActive: isActive,
  updatedAt: DateTime.utc(2026, 12, 28),
);

Widget _harness(
  _FakeEmailTemplatesRepository repo, {
  required List<String> permissions,
}) {
  final router = GoRouter(
    initialLocation: '/crm/email-templates',
    routes: [
      GoRoute(
        path: '/crm/email-templates',
        builder: (_, _) => const Scaffold(body: EmailTemplatesPage()),
      ),
    ],
  );
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      emailTemplatesRepositoryProvider.overrideWithValue(repo),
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
    test('list parses {items}, nullable subject/created_by, variables', () {
      final templates = EmailTemplateModels.list({
        'items': [
          {
            'id': 'tpl-1',
            'workspace_id': 'ws-1',
            'name': 'Welcome',
            'subject': null,
            'body': 'Hi {{first_name}}',
            'variables': ['first_name'],
            'is_active': false,
            'created_by': null,
            'created_at': '2026-12-27T10:00:00Z',
            'updated_at': '2026-12-28T10:00:00Z',
          },
          {
            'id': 'tpl-2',
            'workspace_id': 'ws-1',
            'name': 'Follow up',
            'subject': 'Checking in',
            'body': 'Hello',
            'variables': <String>[],
            'is_active': true,
            'created_by': 'user-1',
            'created_at': '2026-12-27T10:00:00Z',
            'updated_at': '2026-12-28T10:00:00Z',
          },
        ],
      });
      expect(templates, hasLength(2));
      expect(templates.first.subject, isNull);
      expect(templates.first.createdBy, isNull);
      expect(templates.first.isActive, isFalse);
      expect(templates.first.variables, ['first_name']);
      expect(templates.last.subject, 'Checking in');
      expect(templates.last.createdBy, 'user-1');
      expect(templates.last.updatedAt, isNotNull);
    });

    test('body sends exact keys, is_active always, subject null empty', () {
      final create = EmailTemplateModels.body(
        const EmailTemplateInput(
          name: '  Welcome  ',
          subject: '   ',
          body: 'Hi {{first_name}}',
          isActive: false,
        ),
      );
      expect(create.keys.toSet(), {'name', 'subject', 'body', 'is_active'});
      expect(create, {
        'name': 'Welcome',
        'subject': null,
        'body': 'Hi {{first_name}}',
        'is_active': false,
      });
      // Full-replace update of an inactive template must keep
      // is_active false explicitly, or the server reactivates it.
      final update = EmailTemplateModels.body(
        const EmailTemplateInput(
          name: 'Welcome',
          subject: 'Hello',
          body: 'Body',
          isActive: false,
        ),
      );
      expect(update['is_active'], isFalse);
      expect(update['subject'], 'Hello');
    });
  });

  group('validation and filtering mirror the contract', () {
    test('empty name or body rejected with the server message', () {
      expect(
        validateEmailTemplateInput(
          const EmailTemplateInput(name: ' ', body: 'Body'),
        ),
        'template name and body must not be empty',
      );
      expect(
        validateEmailTemplateInput(
          const EmailTemplateInput(name: 'Name', body: '  '),
        ),
        'template name and body must not be empty',
      );
      expect(
        validateEmailTemplateInput(
          const EmailTemplateInput(name: 'Name', body: 'Body'),
        ),
        isNull,
      );
    });

    test('filter matches name/subject/variable and status', () {
      final templates = [
        _template(),
        _template(
          id: 'tpl-2',
          name: 'Dormant',
          subject: null,
          body: 'Plain',
          variables: const [],
          isActive: false,
        ),
      ];
      expect(filterEmailTemplates(templates, query: 'first_name'), [
        templates.first,
      ]);
      expect(filterEmailTemplates(templates, inactiveOnly: true), [
        templates.last,
      ]);
      expect(filterEmailTemplates(templates, query: 'welcome'), [
        templates.first,
      ]);
    });

    test('capabilities gate access and CRM inclusion', () {
      Capabilities caps(List<String> keys) => Capabilities(
        roleKey: 'staff',
        roleName: 'Staff',
        permissions: [
          for (final key in keys) GrantedPermission(key: key, scope: 'all'),
        ],
      );
      expect(caps(const []).hasEmailTemplatesAccess, isFalse);
      expect(caps(const [Perm.templatesView]).hasEmailTemplatesAccess, isTrue);
      expect(
        caps(const [Perm.templatesManage]).hasEmailTemplatesAccess,
        isTrue,
      );
      expect(caps(const [Perm.templatesView]).hasCrmAccess, isTrue);
      expect(
        destinationsFor(caps(const [Perm.templatesView])).map((d) => d.path),
        contains('/crm/email-templates'),
      );
      expect(
        destinationsFor(caps(const [])).map((d) => d.path),
        isNot(contains('/crm/email-templates')),
      );
    });
  });

  testWidgets('no template keys: renders no-access, fetches nothing', (
    tester,
  ) async {
    final repo = _FakeEmailTemplatesRepository([_template()]);
    await tester.pumpWidget(_harness(repo, permissions: const []));
    await tester.pumpAndSettle();
    expect(find.text('No access'), findsOneWidget);
    expect(repo.listFetches, 0);
  });

  testWidgets('manage without view: honest notice, fetches nothing', (
    tester,
  ) async {
    final repo = _FakeEmailTemplatesRepository([_template()]);
    await tester.pumpWidget(
      _harness(repo, permissions: const [Perm.templatesManage]),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('cannot view them'), findsOneWidget);
    expect(find.text('New template'), findsNothing);
    expect(repo.listFetches, 0);
  });

  testWidgets('view-only: read-only list, search, detail, no writes', (
    tester,
  ) async {
    final repo = _FakeEmailTemplatesRepository([
      _template(),
      _template(
        id: 'tpl-2',
        name: 'Dormant note',
        subject: null,
        body: 'Plain body',
        variables: const [],
        isActive: false,
      ),
    ]);
    await tester.pumpWidget(
      _harness(repo, permissions: const [Perm.templatesView]),
    );
    await tester.pumpAndSettle();
    expect(repo.listFetches, 1);
    expect(find.text('Welcome email'), findsOneWidget);
    expect(find.text('No subject'), findsOneWidget);
    expect(find.text('{{first_name}}'), findsOneWidget);
    expect(find.text('Inactive'), findsNWidgets(2));
    expect(find.textContaining('cannot create'), findsOneWidget);
    expect(find.text('New template'), findsNothing);
    expect(find.text('Edit'), findsNothing);
    expect(find.text('Delete'), findsNothing);

    await tester.enterText(
      find.widgetWithText(TextField, 'Search templates'),
      'dormant',
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Showing 1 of 2'), findsOneWidget);
    expect(find.text('Welcome email'), findsNothing);
    expect(find.text('Dormant note'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextField, 'Search templates'),
      '',
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('View').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('View').first);
    await tester.pumpAndSettle();
    expect(find.byType(SelectableText), findsWidgets);
    expect(
      find.text('Hi {{first_name}}, welcome to {{company}}.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(repo.createCalls + repo.updateCalls + repo.deleteCalls, 0);
  });

  testWidgets('manage CRUD flow: create inactive, edit, delete', (
    tester,
  ) async {
    final repo = _FakeEmailTemplatesRepository();
    await tester.pumpWidget(
      _harness(
        repo,
        permissions: const [Perm.templatesView, Perm.templatesManage],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No email templates yet'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Create template'));
    await tester.pumpAndSettle();
    // Client validation mirrors the server message.
    await tester.tap(find.widgetWithText(FilledButton, 'Create template').last);
    await tester.pumpAndSettle();
    expect(
      find.text('template name and body must not be empty'),
      findsOneWidget,
    );
    expect(repo.createCalls, 0);

    await tester.enterText(_dialogField(0), 'Welcome email');
    await tester.enterText(
      _dialogField(2),
      'Hi {{first_name}}, welcome to {{company}}.',
    );
    await tester.ensureVisible(find.byType(Switch));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Create template').last);
    await tester.pumpAndSettle();
    expect(repo.createCalls, 1);
    expect(repo.lastCreate!.isActive, isFalse);
    expect(repo.lastCreate!.subject!.trim(), isEmpty);
    expect(find.text('Welcome email'), findsOneWidget);
    expect(find.text('Inactive'), findsNWidgets(2));
    expect(find.text('{{company}}'), findsOneWidget);
    expect(find.text('No subject'), findsOneWidget);

    await tester.ensureVisible(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(_dialogField(0), 'Welcome email v2');
    await tester.enterText(_dialogField(1), 'Welcome aboard');
    await tester.ensureVisible(find.byType(Switch));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Save changes'));
    await tester.pumpAndSettle();
    expect(repo.updateCalls, 1);
    expect(repo.lastUpdate!.isActive, isTrue);
    expect(repo.lastUpdate!.subject, 'Welcome aboard');
    expect(find.text('Welcome email v2'), findsOneWidget);
    expect(find.text('Active'), findsNWidgets(2));

    await tester.ensureVisible(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Delete email template?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Delete').last);
    await tester.pumpAndSettle();
    expect(repo.deleteCalls, 1);
    expect(find.text('No email templates yet'), findsOneWidget);
  });

  testWidgets('409 on create shown verbatim, dialog stays open', (
    tester,
  ) async {
    final repo = _FakeEmailTemplatesRepository()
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
    await tester.enterText(_dialogField(0), 'Welcome email');
    await tester.enterText(_dialogField(2), 'Body');
    await tester.tap(find.widgetWithText(FilledButton, 'Create template').last);
    await tester.pumpAndSettle();
    expect(
      find.text('A template with this name already exists in the workspace'),
      findsOneWidget,
    );
    expect(find.byType(AlertDialog), findsOneWidget);
  });

  testWidgets('422 on update shown verbatim, dialog stays open', (
    tester,
  ) async {
    final repo = _FakeEmailTemplatesRepository([_template()])
      ..updateFailure = const ValidationFailure(
        'template name and body must not be empty',
        code: 'validation',
      );
    await tester.pumpWidget(
      _harness(
        repo,
        permissions: const [Perm.templatesView, Perm.templatesManage],
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Save changes'));
    await tester.pumpAndSettle();
    expect(
      find.text('template name and body must not be empty'),
      findsOneWidget,
    );
    expect(find.byType(AlertDialog), findsOneWidget);
    // The inactive state was sent explicitly, not omitted.
    expect(repo.lastUpdate!.isActive, isTrue);
  });

  testWidgets('list error shown verbatim with retry', (tester) async {
    final repo = _FakeEmailTemplatesRepository([_template()])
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
    expect(find.text('Welcome email'), findsOneWidget);
    expect(repo.listFetches, 2);
  });

  test('stale list response discarded after workspace switch', () async {
    final repo =
        _FakeEmailTemplatesRepository([
            _template(id: 'tpl-ws2', name: 'Workspace two template'),
          ])
          ..firstListGate = Completer<void>()
          ..firstListResult = [_template(name: 'Workspace one template')];
    final sessionState = NotifierProvider<_SessionNotifier, Session?>(
      () => _SessionNotifier(_session('ws-1')),
    );
    final container = ProviderContainer(
      overrides: [
        emailTemplatesRepositoryProvider.overrideWithValue(repo),
        sessionProvider.overrideWith((ref) => ref.watch(sessionState)),
      ],
    );
    addTearDown(container.dispose);
    final subscription = container.listen(emailTemplatesProvider, (_, _) {});
    addTearDown(subscription.close);
    await Future<void>.delayed(Duration.zero);
    expect(repo.listFetches, 1);

    container.read(sessionState.notifier).set(_session('ws-2'));
    // Rebuilt for the new workspace: previous templates are gone
    // before the new load lands.
    expect(container.read(emailTemplatesProvider).templates, isEmpty);
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(
      container.read(emailTemplatesProvider).templates.single.name,
      'Workspace two template',
    );

    repo.firstListGate!.complete();
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(
      container.read(emailTemplatesProvider).templates.single.name,
      'Workspace two template',
    );
  });

  test('create continuation discarded after workspace switch', () async {
    final repo = _FakeEmailTemplatesRepository()
      ..createGate = Completer<void>();
    final sessionState = NotifierProvider<_SessionNotifier, Session?>(
      () => _SessionNotifier(_session('ws-1')),
    );
    final container = ProviderContainer(
      overrides: [
        emailTemplatesRepositoryProvider.overrideWithValue(repo),
        sessionProvider.overrideWith((ref) => ref.watch(sessionState)),
      ],
    );
    addTearDown(container.dispose);
    final subscription = container.listen(emailTemplatesProvider, (_, _) {});
    addTearDown(subscription.close);
    await Future<void>.delayed(Duration.zero);
    final pending = container
        .read(emailTemplatesProvider.notifier)
        .create(const EmailTemplateInput(name: 'Welcome', body: 'Body'));
    // The new workspace's list does not contain the template
    // being created in the previous workspace.
    repo.listSnapshot = const [];
    container.read(sessionState.notifier).set(_session('ws-2'));
    repo.createGate!.complete();
    await pending;
    await Future<void>.delayed(Duration.zero);
    expect(container.read(emailTemplatesProvider).templates, isEmpty);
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
