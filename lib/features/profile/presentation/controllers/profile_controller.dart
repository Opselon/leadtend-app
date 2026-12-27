import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/features/profile/domain/entities/profile.dart';

final profileProvider = FutureProvider.autoDispose<CustomerProfile>((
  ref,
) async {
  final result = await ref.watch(profileRepositoryProvider).profile();
  final profile = result.valueOrNull;
  if (profile == null) throw result.failureOrNull!;
  return profile;
});
