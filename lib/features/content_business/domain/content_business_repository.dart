import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';

/// Port for content-engine + business-registration data.
/// Presentation depends on this only; the data layer implements it.
abstract interface class ContentBusinessRepository {
  Future<Result<JsonMap>> businesses({String? q, String? status});

  /// `GET /api/v1/customer/businesses/stats`
  /// (`customer.businesses.view`): caller's own business counts
  /// by verification state, onboarding, pending documents and
  /// invitations. Live-only, never cached.
  Future<Result<JsonMap>> businessStats();
  Future<Result<JsonMap>> createBusiness(JsonMap body);
  Future<Result<JsonMap>> business(String id);
  Future<Result<JsonMap>> updateBusiness(String id, JsonMap body);
  Future<Result<JsonMap>> updateBusinessSettings(String id, JsonMap body);
  Future<Result<JsonMap>> businessMembers(String id);
  Future<Result<JsonMap>> businessInvitations(String id);
  Future<Result<JsonMap>> inviteToBusiness(String id, JsonMap body);
  Future<Result<void>> revokeInvitation(String id, String invitationId);
  Future<Result<JsonMap>> myInvitations();
  Future<Result<JsonMap>> acceptInvitation(String invitationId);
  Future<Result<JsonMap>> businessDocuments(String id);
  Future<Result<JsonMap>> uploadDocument(String id, JsonMap body);
  Future<Result<void>> deleteDocument(String id, String documentId);

  /// `PUT /api/v1/customer/businesses/{id}/directory`
  /// (`customer.b2b.manage` + business owner/admin server-side;
  /// no step-up): partial upsert of the B2B directory profile —
  /// only fields present in [body] change. There is no GET for
  /// the own profile; the response carries the stored profile
  /// plus `business_status` (public listing needs verified +
  /// is_public). Live-only, never cached.
  Future<Result<JsonMap>> updateDirectoryProfile(String id, JsonMap body);

  /// `GET /api/v1/customer/businesses/{id}/documents/{document_id}/download`
  /// (`customer.businesses.view` member, or staff
  /// `business.verification.view` in the platform workspace):
  /// document bytes as an attachment with `no-store`. Bytes go
  /// straight to the share sheet; never cached or persisted.
  Future<Result<List<int>>> downloadDocument(String id, String documentId);
  Future<Result<JsonMap>> updateMemberRole(
    String id,
    String memberId,
    String role,
  );
  Future<Result<void>> removeMember(String id, String memberId);
  Future<Result<JsonMap>> submitVerification(String id);
  Future<Result<JsonMap>> verificationEvents(String id);
  Future<Result<JsonMap>> articles({
    String? q,
    String? status,
    String? moderationStatus,
  });

  /// `GET /api/v1/content/articles/{id}`
  /// (`content.articles.view`): one managed article fetched
  /// fresh, workspace-scoped; 404 when missing. Live-only.
  Future<Result<JsonMap>> article(String id);
  Future<Result<JsonMap>> createArticle(JsonMap body);
  Future<Result<JsonMap>> updateArticle(String id, JsonMap body);
  Future<Result<void>> deleteArticle(String id);
  Future<Result<JsonMap>> moderateArticle(String id, String decision);
  Future<Result<JsonMap>> contentStats();
  Future<Result<JsonMap>> rssFeeds();

  /// `GET /api/v1/content/rss/feeds/{id}` (`content.rss.view`):
  /// one feed with its health/poll state, fetched fresh.
  Future<Result<JsonMap>> rssFeed(String id);
  Future<Result<JsonMap>> createFeed(JsonMap body);
  Future<Result<JsonMap>> updateFeed(String id, JsonMap body);
  Future<Result<void>> deleteFeed(String id);
  Future<Result<JsonMap>> pollFeed(String id);
  Future<Result<JsonMap>> feedRuns(String id);
  Future<Result<JsonMap>> verificationQueue({String? status});

  /// `GET /api/v1/business-verification/businesses/{id}`
  /// (`business.verification.view`): one business under staff
  /// verification review, fetched fresh on demand.
  Future<Result<JsonMap>> verificationBusiness(String id);
  Future<Result<JsonMap>> verificationDecision(String id, JsonMap body);
  Future<Result<JsonMap>> reviewDocument(
    String id,
    String documentId,
    JsonMap body,
  );
}

/// Items of a `{items, total, ...}` list response.
List<JsonMap> itemsOf(JsonMap body) => asJsonMapList(body['items']);
