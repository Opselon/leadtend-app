import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/crm_library/data/datasources/library_remote_datasource.dart';
import 'package:leadtend_app/features/crm_library/data/models/library_models.dart';
import 'package:leadtend_app/features/crm_library/domain/entities/library.dart';
import 'package:leadtend_app/features/crm_library/domain/repositories/library_repository.dart';

/// No offline cache: staff tag/media data is never stored on
/// device.
final class LibraryRepositoryImpl implements LibraryRepository {
  const LibraryRepositoryImpl(this._remote);
  final LibraryRemoteDataSource _remote;

  @override
  Future<Result<TagPage>> listTags({int limit = 50, int offset = 0}) async =>
      (await _remote.listTags(
        limit,
        offset,
      )).fold((json) => Ok(LibraryModels.tagPage(json)), Err.new);

  @override
  Future<Result<WorkspaceTag>> getTag(String id) async =>
      (await _remote.getTag(id))
          .fold((json) => Ok(LibraryModels.tag(json)), Err.new);

  @override
  Future<Result<WorkspaceTag>> patchTag(
    String id, {
    String? name,
    String? color,
  }) async {
    final result = await _remote.patchTag(id, {'name': ?name, 'color': ?color});
    return result.fold((json) => Ok(LibraryModels.tag(json)), Err.new);
  }

  @override
  Future<Result<void>> deleteTag(String id) => _remote.deleteTag(id);

  @override
  Future<Result<MediaPage>> listMedia({
    int limit = 50,
    int offset = 0,
    String? status,
    String? leadId,
    String? accountId,
  }) async {
    final result = await _remote.listMedia(
      limit: limit,
      offset: offset,
      status: status,
      leadId: leadId,
      accountId: accountId,
    );
    return result.fold(
      (json) => Ok(LibraryModels.mediaPage(json, limit: limit, offset: offset)),
      Err.new,
    );
  }

  @override
  Future<Result<MediaAsset>> createMedia({
    required String mediaKind,
    required String url,
    String? leadId,
    String? accountId,
    String? title,
    String? caption,
    String? source,
    String? sourceUrl,
    String? licenseStatus,
    String? licenseNotes,
    DateTime? capturedAt,
  }) async {
    final result = await _remote.createMedia({
      'media_kind': mediaKind,
      'url': url,
      'lead_id': ?leadId,
      'account_id': ?accountId,
      'title': ?title,
      'caption': ?caption,
      'source': ?source,
      'source_url': ?sourceUrl,
      'license_status': ?licenseStatus,
      'license_notes': ?licenseNotes,
      'captured_at': ?capturedAt?.toUtc().toIso8601String(),
    });
    return result.fold((json) => Ok(LibraryModels.mediaAsset(json)), Err.new);
  }
}
