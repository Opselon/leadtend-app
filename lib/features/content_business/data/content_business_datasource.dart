import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/features/content_business/domain/content_business_repository.dart';

/// Content engine + business registration endpoints (backend
/// ADR 0045). Permission-gated server-side; the UI only renders
/// what the session may use and surfaces real server errors.
final class ContentBusinessDataSource implements ContentBusinessRepository {
  const ContentBusinessDataSource(this._api);
  final ApiClient _api;

  // Businesses (customer, owner/member-scoped)
  @override
  Future<Result<JsonMap>> businesses({String? q, String? status}) =>
      _api.getMap(
        '/api/v1/customer/businesses',
        query: {'limit': 100, 'q': ?q, 'status': ?status},
      );
  @override
  Future<Result<JsonMap>> businessStats() =>
      _api.getMap('/api/v1/customer/businesses/stats');
  @override
  Future<Result<JsonMap>> createBusiness(JsonMap body) =>
      _api.postMap('/api/v1/customer/businesses', body: body);
  @override
  Future<Result<JsonMap>> business(String id) =>
      _api.getMap('/api/v1/customer/businesses/$id');
  @override
  Future<Result<JsonMap>> updateBusiness(String id, JsonMap body) =>
      _api.putMap('/api/v1/customer/businesses/$id', body: body);
  @override
  Future<Result<JsonMap>> updateBusinessSettings(String id, JsonMap body) =>
      _api.putMap('/api/v1/customer/businesses/$id/settings', body: body);
  @override
  Future<Result<JsonMap>> businessMembers(String id) =>
      _api.getMap('/api/v1/customer/businesses/$id/members');
  @override
  Future<Result<JsonMap>> businessInvitations(String id) =>
      _api.getMap('/api/v1/customer/businesses/$id/invitations');
  @override
  Future<Result<JsonMap>> inviteToBusiness(String id, JsonMap body) =>
      _api.postMap('/api/v1/customer/businesses/$id/invitations', body: body);
  @override
  Future<Result<void>> revokeInvitation(String id, String invitationId) => _api
      .deleteVoid('/api/v1/customer/businesses/$id/invitations/$invitationId');
  @override
  Future<Result<JsonMap>> myInvitations() =>
      _api.getMap('/api/v1/customer/business-invitations');
  @override
  Future<Result<JsonMap>> acceptInvitation(String invitationId) => _api.postMap(
    '/api/v1/customer/business-invitations/$invitationId/accept',
  );
  @override
  Future<Result<JsonMap>> businessDocuments(String id) =>
      _api.getMap('/api/v1/customer/businesses/$id/documents');
  @override
  Future<Result<JsonMap>> uploadDocument(String id, JsonMap body) =>
      _api.postMap('/api/v1/customer/businesses/$id/documents', body: body);
  @override
  Future<Result<void>> deleteDocument(String id, String documentId) =>
      _api.deleteVoid('/api/v1/customer/businesses/$id/documents/$documentId');
  @override
  Future<Result<JsonMap>> updateDirectoryProfile(String id, JsonMap body) =>
      _api.putMap('/api/v1/customer/businesses/$id/directory', body: body);
  @override
  Future<Result<List<int>>> downloadDocument(String id, String documentId) =>
      _api.getBytes(
        '/api/v1/customer/businesses/$id/documents/$documentId/download',
        accept: '*/*',
      );
  @override
  Future<Result<JsonMap>> updateMemberRole(
    String id,
    String memberId,
    String role,
  ) => _api.putMap(
    '/api/v1/customer/businesses/$id/members/$memberId/role',
    body: {'role': role},
  );
  @override
  Future<Result<void>> removeMember(String id, String memberId) =>
      _api.deleteVoid('/api/v1/customer/businesses/$id/members/$memberId');
  @override
  Future<Result<JsonMap>> submitVerification(String id) =>
      _api.postMap('/api/v1/customer/businesses/$id/submit-verification');
  @override
  Future<Result<JsonMap>> verificationEvents(String id) =>
      _api.getMap('/api/v1/customer/businesses/$id/verification-events');

  // Content management (staff, content.* permissions)
  @override
  Future<Result<JsonMap>> articles({
    String? q,
    String? status,
    String? moderationStatus,
  }) => _api.getMap(
    '/api/v1/content/articles',
    query: {
      'limit': 100,
      'q': ?q,
      'status': ?status,
      'moderation_status': ?moderationStatus,
    },
  );
  @override
  Future<Result<JsonMap>> article(String id) =>
      _api.getMap('/api/v1/content/articles/$id');
  @override
  Future<Result<JsonMap>> createArticle(JsonMap body) =>
      _api.postMap('/api/v1/content/articles', body: body);
  @override
  Future<Result<JsonMap>> updateArticle(String id, JsonMap body) =>
      _api.putMap('/api/v1/content/articles/$id', body: body);
  @override
  Future<Result<void>> deleteArticle(String id) =>
      _api.deleteVoid('/api/v1/content/articles/$id');
  @override
  Future<Result<JsonMap>> moderateArticle(String id, String decision) =>
      _api.postMap(
        '/api/v1/content/articles/$id/moderation',
        body: {'moderation_status': decision},
      );
  @override
  Future<Result<JsonMap>> contentStats() =>
      _api.getMap('/api/v1/content/stats');
  @override
  Future<Result<JsonMap>> rssFeeds() =>
      _api.getMap('/api/v1/content/rss/feeds', query: {'limit': 100});
  @override
  Future<Result<JsonMap>> rssFeed(String id) =>
      _api.getMap('/api/v1/content/rss/feeds/$id');
  @override
  Future<Result<JsonMap>> createFeed(JsonMap body) =>
      _api.postMap('/api/v1/content/rss/feeds', body: body);
  @override
  Future<Result<JsonMap>> updateFeed(String id, JsonMap body) =>
      _api.putMap('/api/v1/content/rss/feeds/$id', body: body);
  @override
  Future<Result<void>> deleteFeed(String id) =>
      _api.deleteVoid('/api/v1/content/rss/feeds/$id');
  @override
  Future<Result<JsonMap>> pollFeed(String id) =>
      _api.postMap('/api/v1/content/rss/feeds/$id/poll');
  @override
  Future<Result<JsonMap>> feedRuns(String id) =>
      _api.getMap('/api/v1/content/rss/feeds/$id/runs', query: {'limit': 20});

  // Staff verification queue
  @override
  Future<Result<JsonMap>> verificationQueue({String? status}) => _api.getMap(
    '/api/v1/business-verification/businesses',
    query: {'limit': 100, 'status': ?status},
  );
  @override
  Future<Result<JsonMap>> verificationBusiness(String id) =>
      _api.getMap('/api/v1/business-verification/businesses/$id');
  @override
  Future<Result<JsonMap>> verificationDecision(String id, JsonMap body) =>
      _api.postMap(
        '/api/v1/business-verification/businesses/$id/decision',
        body: body,
      );
  @override
  Future<Result<JsonMap>> reviewDocument(
    String id,
    String documentId,
    JsonMap body,
  ) => _api.postMap(
    '/api/v1/business-verification/businesses/$id/documents/$documentId/review',
    body: body,
  );
}
