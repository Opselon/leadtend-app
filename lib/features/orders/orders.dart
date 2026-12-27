// Public API of the `orders` bounded context.
// Cross-feature code imports this barrel only (domain-to-domain
// published-language imports are the documented exception).
export 'domain/entities/order.dart';
export 'domain/repositories/orders_repository.dart';
export 'domain/usecases/orders_usecases.dart';
export 'presentation/controllers/orders_controller.dart';
export 'presentation/pages/order_detail_page.dart';
export 'presentation/pages/orders_page.dart';
