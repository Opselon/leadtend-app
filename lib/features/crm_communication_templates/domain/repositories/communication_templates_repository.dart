import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/crm_communication_templates/domain/entities/communication_template.dart';

/// Staff communication-templates port (2 backend operations,
/// record-only: no update/delete exists). Exact rbac_guard
/// keys: list `templates.view`; create `templates.manage`. The
/// UI mirrors the keys and fetches nothing without
/// `templates.view`. Staff data is never cached offline.
abstract interface class CommunicationTemplatesRepository {
  /// One page of templates (`{items,total}` envelope), ordered
  /// by name server-side. [channel] filters server-side; null
  /// means all channels. (On the wire the channel filter rides
  /// the shared shared `status` query parameter: the repository
  /// SQL compares it against `t.channel`.)
  Future<Result<CommunicationTemplatePage>> list({
    String? channel,
    int limit = 50,
    int offset = 0,
  });

  /// Creates a template (201, `{data}` envelope). A name that
  /// already exists in the workspace (case-insensitive unique
  /// index), an empty name/body, or an unknown channel answers
  /// with the server message verbatim.
  Future<Result<CommunicationTemplate>> create(
    CommunicationTemplateInput input,
  );
}
