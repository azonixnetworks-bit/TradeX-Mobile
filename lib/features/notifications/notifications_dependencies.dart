import '../../core/network/tradex_api_client.dart';
import 'data/datasources/android_push_alert_registration.dart';
import 'data/datasources/notification_permission_service.dart';
import 'data/repositories/notification_repository_impl.dart';
import 'domain/repositories/notification_repository.dart';

class NotificationDependencies {
  NotificationDependencies(TradeXApiClient apiClient)
    : repository = NotificationRepositoryImpl(apiClient),
      pushAlerts = AndroidPushAlertRegistration(apiClient);

  final NotificationRepository repository;
  final PushAlertRegistration pushAlerts;
  late final NotificationPermissionRepository permissionRepository =
      NotificationPermissionService(onGranted: pushAlerts.registerIfAvailable);
}
