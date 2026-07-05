import 'package:get_it/get_it.dart';
import '../services/auth_service.dart';
import '../services/exam_service.dart';
import '../services/exam_lifecycle_service.dart';
import '../services/session_service.dart';
import '../services/result_service.dart';
import '../services/notification_service.dart';
import '../services/integrity_service.dart';
import '../services/network_security_service.dart';

final GetIt locator = GetIt.instance;

void setupServiceLocator() {
  // Services
  locator.registerLazySingleton<AuthService>(() => AuthService());
  locator.registerLazySingleton<ExamService>(() => ExamService());
  locator.registerLazySingleton<ExamLifecycleService>(
    () => ExamLifecycleService(locator<ExamService>()),
  );
  locator.registerLazySingleton<SessionService>(() => SessionService());
  locator.registerLazySingleton<ResultService>(() => ResultService());
  locator.registerLazySingleton<NotificationService>(() => NotificationService());
  locator.registerLazySingleton<IntegrityService>(() => IntegrityService());
  locator.registerLazySingleton<NetworkSecurityService>(() => NetworkSecurityService());
}
