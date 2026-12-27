// Wave 14: booking .ics download, public contact form, invitation
// acceptance. Payload contracts capture the exact method/path/body
// the real repositories emit (verified against the backend OpenAPI);
// widget tests prove consent gating and honest success/error states.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/core/storage/secure_cookie_store.dart';
import 'package:leadtend_app/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:leadtend_app/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:leadtend_app/features/auth/domain/entities/session.dart';
import 'package:leadtend_app/features/auth/domain/repositories/auth_repository.dart';
import 'package:leadtend_app/features/auth/presentation/pages/invitation_page.dart';
import 'package:leadtend_app/features/bookings/data/datasources/bookings_remote_datasource.dart';
import 'package:leadtend_app/features/bookings/data/repositories/bookings_repository_impl.dart';
import 'package:leadtend_app/features/support/data/datasources/support_remote_datasource.dart';
import 'package:leadtend_app/features/support/data/repositories/support_repository_impl.dart';
import 'package:leadtend_app/features/support/domain/entities/support.dart';
import 'package:leadtend_app/features/support/domain/repositories/support_repository.dart';
import 'package:leadtend_app/features/support/presentation/widgets/contact_form.dart';
import 'package:material_ui/material_ui.dart';

final class _CaptureAdapter implements HttpClientAdapter {
  final List<(String, String, Object?)> calls = [];
  final Map<String, (int, String, String)> responses = {};

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls.add((options.method, options.path, options.data));
    final (status, body, contentType) =
        responses[options.path] ?? (200, '{}', Headers.jsonContentType);
    return ResponseBody.fromString(
      body,
      status,
      headers: {
        Headers.contentTypeHeader: [contentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

ApiClient _client(_CaptureAdapter adapter) => ApiClient(
  cookieStore: SecureCookieStore(),
  dio: Dio(
    BaseOptions(baseUrl: 'https://leadtend.tech', validateStatus: (_) => true),
  )..httpClientAdapter = adapter,
);

final class _FakeSupport implements SupportRepository {
  int submitCalls = 0;
  ContactMessage? last;
  Result<ContactSubmissionReceipt> outcome = const Ok(
    ContactSubmissionReceipt({
      'id': 'sub-1',
      'status': 'received',
      'received_at': '2026-12-27T00:00:00Z',
    }),
  );

  @override
  Future<Result<SupportChannels>> channels() => throw UnimplementedError();
  @override
  Future<Result<ContactSubmissionReceipt>> submitContact(
    ContactMessage message,
  ) async {
    submitCalls++;
    last = message;
    return outcome;
  }

  @override
  Future<Result<({String version, List<LegalDocumentSummary> documents})>>
  legalDocuments() => throw UnimplementedError();
  @override
  Future<Result<LegalDocument>> legalDocument(String key) =>
      throw UnimplementedError();
}

final class _FakeAuth implements AuthRepository {
  int acceptCalls = 0;
  Map<String, Object?>? lastArgs;

  @override
  Future<Result<Session>> acceptInvitation({
    required String token,
    String? displayName,
    String? password,
    required bool acceptTerms,
    required bool acceptPrivacy,
    required bool acceptLicense,
    required bool acceptMarketing,
  }) async {
    acceptCalls++;
    lastArgs = {
      'token': token,
      'acceptTerms': acceptTerms,
      'acceptMarketing': acceptMarketing,
    };
    return const Err(
      ValidationFailure('Invitation token is invalid or expired.', code: 'x'),
    );
  }

  @override
  Future<Result<Session>> currentSession() async =>
      const Err(UnauthorizedFailure('Signed out.'));

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

void main() {
  group('payload contracts', () {
    test('ics download hits own-bookings endpoint, bytes verbatim', () async {
      final adapter = _CaptureAdapter()
        ..responses['/api/v1/customer/bookings/b-123456789/ics'] = (
          200,
          'BEGIN:VCALENDAR\r\nEND:VCALENDAR\r\n',
          'text/calendar; charset=utf-8',
        );
      final repo = BookingsRepositoryImpl(
        BookingsRemoteDataSource(_client(adapter)),
      );
      final result = await repo.calendarFile('b-123456789');
      expect(adapter.calls.single.$1, 'GET');
      expect(
        adapter.calls.single.$2,
        '/api/v1/customer/bookings/b-123456789/ics',
      );
      final file = result.valueOrNull!;
      expect(utf8.decode(file.bytes), contains('BEGIN:VCALENDAR'));
      expect(file.fileName, 'leadtend-booking-b-123456.ics');
    });

    test('ics error envelope is surfaced verbatim', () async {
      final adapter = _CaptureAdapter()
        ..responses['/api/v1/customer/bookings/nope/ics'] = (
          404,
          jsonEncode({
            'error': {'code': 'not_found', 'message': 'Booking not found.'},
          }),
          Headers.jsonContentType,
        );
      final repo = BookingsRepositoryImpl(
        BookingsRemoteDataSource(_client(adapter)),
      );
      final result = await repo.calendarFile('nope');
      expect(result.failureOrNull?.message, 'Booking not found.');
    });

    test('contact submit trims, omits blanks, never sends honeypot', () async {
      final adapter = _CaptureAdapter()
        ..responses['/api/v1/public/contact'] = (
          201,
          jsonEncode({
            'id': 'sub-1',
            'status': 'received',
            'received_at': '2026-12-27T00:00:00Z',
          }),
          Headers.jsonContentType,
        );
      final repo = SupportRepositoryImpl(
        SupportRemoteDataSource(_client(adapter)),
      );
      final result = await repo.submitContact(
        const ContactMessage(
          name: '  Jane Example ',
          email: ' jane@example.com ',
          message: '  Hello, we need a quote please. ',
          consent: true,
          company: '   ',
        ),
      );
      expect(result.valueOrNull?.status, 'received');
      final body = adapter.calls.single.$3! as Map<String, Object?>;
      expect(body['name'], 'Jane Example');
      expect(body['email'], 'jane@example.com');
      expect(body['consent'], isTrue);
      expect(body.containsKey('company'), isFalse);
      expect(body.containsKey('website'), isFalse);
      expect(body['source_page'], '/support');
    });

    test(
      'invitation accept posts granular consent, then permissions',
      () async {
        final adapter = _CaptureAdapter()
          ..responses['/api/v1/auth/invitations/accept'] = (
            200,
            jsonEncode({
              'user': {'id': 'u1', 'email': 'jane@example.com'},
              'workspace': {'id': 'w1', 'name': 'Acme'},
              'role': 'sales_member',
              'role_key': 'sales',
              'role_name': 'Sales',
            }),
            Headers.jsonContentType,
          )
          ..responses['/api/v1/permissions/me'] = (
            200,
            jsonEncode({'permissions': <Object?>[]}),
            Headers.jsonContentType,
          );
        final repo = AuthRepositoryImpl(AuthRemoteDataSource(_client(adapter)));
        final result = await repo.acceptInvitation(
          token: ' tok ',
          acceptTerms: true,
          acceptPrivacy: true,
          acceptLicense: true,
          acceptMarketing: false,
        );
        expect(result.valueOrNull, isNotNull);
        final body = adapter.calls.first.$3! as Map<String, Object?>;
        expect(body['token'], 'tok');
        expect(body['accept_terms'], isTrue);
        expect(body['accept_marketing'], isFalse);
        expect(body.containsKey('password'), isFalse);
        expect(body.containsKey('display_name'), isFalse);
        expect(adapter.calls[1].$2, '/api/v1/permissions/me');
      },
    );
  });

  group('contact form widget', () {
    Future<_FakeSupport> pump(WidgetTester tester) async {
      final fake = _FakeSupport();
      await tester.pumpWidget(
        ProviderScope(
          retry: noProviderRetry,
          overrides: [supportRepositoryProvider.overrideWithValue(fake)],
          child: MaterialApp(
            theme: LtTheme.light(),
            home: const Scaffold(
              body: SingleChildScrollView(child: ContactForm()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return fake;
    }

    Future<void> fill(WidgetTester tester) async {
      await tester.enterText(find.byKey(const Key('contact-name')), 'Jane');
      await tester.enterText(
        find.byKey(const Key('contact-email')),
        'jane@example.com',
      );
      await tester.enterText(
        find.byKey(const Key('contact-message')),
        'Hello, we would like a quote.',
      );
    }

    testWidgets('consent is required before any submit', (tester) async {
      final fake = await pump(tester);
      await fill(tester);
      await tester.ensureVisible(find.byKey(const Key('contact-submit')));
      await tester.tap(find.byKey(const Key('contact-submit')));
      await tester.pumpAndSettle();
      expect(fake.submitCalls, 0);
      expect(find.textContaining('consent'), findsWidgets);
    });

    testWidgets('valid submit shows received state', (tester) async {
      final fake = await pump(tester);
      await fill(tester);
      await tester.ensureVisible(find.byKey(const Key('contact-consent')));
      await tester.tap(find.byKey(const Key('contact-consent')));
      await tester.ensureVisible(find.byKey(const Key('contact-submit')));
      await tester.tap(find.byKey(const Key('contact-submit')));
      await tester.pumpAndSettle();
      expect(fake.submitCalls, 1);
      expect(fake.last?.consent, isTrue);
      expect(find.textContaining('Message received'), findsOneWidget);
    });

    testWidgets('short message never reaches the server', (tester) async {
      final fake = await pump(tester);
      await tester.enterText(find.byKey(const Key('contact-name')), 'Jane');
      await tester.enterText(
        find.byKey(const Key('contact-email')),
        'jane@example.com',
      );
      await tester.enterText(find.byKey(const Key('contact-message')), 'hi');
      await tester.ensureVisible(find.byKey(const Key('contact-consent')));
      await tester.tap(find.byKey(const Key('contact-consent')));
      await tester.ensureVisible(find.byKey(const Key('contact-submit')));
      await tester.tap(find.byKey(const Key('contact-submit')));
      await tester.pumpAndSettle();
      expect(fake.submitCalls, 0);
    });
  });

  group('invitation page widget', () {
    testWidgets('mandatory consent gates submit; error verbatim', (
      tester,
    ) async {
      final fake = _FakeAuth();
      await tester.pumpWidget(
        ProviderScope(
          retry: noProviderRetry,
          overrides: [authRepositoryProvider.overrideWithValue(fake)],
          child: MaterialApp(
            theme: LtTheme.light(),
            home: const AcceptInvitationPage(initialToken: 'tok-1'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('tok-1'), findsOneWidget);
      await tester.ensureVisible(find.byKey(const Key('invitation-submit')));
      await tester.tap(find.byKey(const Key('invitation-submit')));
      await tester.pumpAndSettle();
      expect(fake.acceptCalls, 0);
      for (final label in <String>[
        'I accept the Terms of Service',
        'I accept the Privacy Policy',
        'I accept the Service Agreement and License Terms',
      ]) {
        await tester.ensureVisible(find.text(label));
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
      }
      await tester.ensureVisible(find.byKey(const Key('invitation-submit')));
      await tester.tap(find.byKey(const Key('invitation-submit')));
      await tester.pumpAndSettle();
      expect(fake.acceptCalls, 1);
      expect(fake.lastArgs?['acceptMarketing'], isFalse);
      expect(find.textContaining('invalid or expired'), findsOneWidget);
    });
  });
}
