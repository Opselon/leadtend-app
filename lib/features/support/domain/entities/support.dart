import 'package:leadtend_app/core/domain/json_record.dart';

/// Official support channels as published by the backend. Channels without
/// a configured official value stay null and render as unavailable.
final class SupportChannels {
  const SupportChannels(this.fields);
  final JsonMap fields;
  String? get operator => fields.str('operator');
  String? get supportHours => fields.str('support_hours');
  String? get note => fields.str('note');
  bool get humanSupport => fields.boolean('human_support') ?? false;
  String? get supportEmail => fields.str('support_email');
  String? get privacyEmail => fields.str('privacy_email');
  String? get supportPhone => fields.str('support_phone');
  String? get whatsappUrl => fields.str('whatsapp_url');
  String? get telegramUrl => fields.str('telegram_url');
  String? get instagramUrl => fields.str('instagram_url');
  String? get contactFormUrl => fields.str('contact_form_url');
  String? get bookingUrl => fields.str('booking_url');
  String? get helpUrl => fields.str('help_url');
}

/// One public contact submission (`POST /api/v1/public/contact`).
/// Limits mirror the backend contract exactly; the honeypot field is
/// never sent by the app.
final class ContactMessage {
  const ContactMessage({
    required this.name,
    required this.email,
    required this.message,
    required this.consent,
    this.company,
    this.serviceInterest,
  });
  final String name;
  final String email;
  final String message;
  final bool consent;
  final String? company;
  final String? serviceInterest;
}

/// Server acknowledgement: status is always `received` on the wire.
final class ContactSubmissionReceipt {
  const ContactSubmissionReceipt(this.fields);
  final JsonMap fields;
  String get id => fields.str('id') ?? '';
  String get status => fields.str('status') ?? '';
  DateTime? get receivedAt => fields.date('received_at');
}

final class LegalDocumentSummary {
  const LegalDocumentSummary(this.fields);
  final JsonMap fields;
  String get key => fields.str('key') ?? '';
  String get title => fields.str('title') ?? key;
  String? get version => fields.str('version');
  bool get mandatory => fields.boolean('mandatory') ?? false;
  String? get url => fields.str('url');
}

final class LegalDocument {
  const LegalDocument(this.fields);
  final JsonMap fields;
  String get key => fields.str('key') ?? '';
  String get title => fields.str('title') ?? key;
  String? get version => fields.str('version');
  String get bodyMarkdown => fields.str('body_markdown') ?? '';
}
