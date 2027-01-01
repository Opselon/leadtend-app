import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/features/explore/presentation/widgets/explore_widgets.dart';
import 'package:share_plus/share_plus.dart';

void main() {
  group('shareText (share_plus 13)', () {
    test('invokes share sheet with text and subject', () async {
      ShareParams? captured;
      final result = await shareText(
        'An article\nhttps://leadtend.tech/blog/example',
        subject: 'An article',
        share: (params) async {
          captured = params;
          return const ShareResult('ok', ShareResultStatus.success);
        },
      );

      expect(result.status, ShareResultStatus.success);
      expect(captured?.text, 'An article\nhttps://leadtend.tech/blog/example');
      expect(captured?.subject, 'An article');
      expect(captured?.uri, isNull);
      expect(captured?.files, isNull);
    });

    test('subject is optional and stays null when omitted', () async {
      ShareParams? captured;
      await shareText(
        'LeadTend',
        share: (params) async {
          captured = params;
          return const ShareResult('', ShareResultStatus.dismissed);
        },
      );

      expect(captured?.text, 'LeadTend');
      expect(captured?.subject, isNull);
    });

    test('unavailable platform result is surfaced honestly', () async {
      final result = await shareText(
        'LeadTend',
        share: (_) async =>
            const ShareResult('', ShareResultStatus.unavailable),
      );

      expect(result.status, ShareResultStatus.unavailable);
    });
  });
}
