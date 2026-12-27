import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/services/domain/entities/service.dart';

abstract interface class ServicesRepository {
  Future<Result<Page<ServiceOffering>>> catalog({
    int limit = 200,
    int offset = 0,
  });
  Future<Result<ServicePlans>> plans(String serviceCode);
}
