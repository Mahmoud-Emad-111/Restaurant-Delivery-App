import 'package:material_ui/material_ui.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'app_controller.dart';
import 'app_theme.dart';
import 'core/api/api_client.dart';
import 'core/storage/session_store.dart';
import 'features/driver/presentation/driver_app.dart';
import 'features/driver/services/background_location_service.dart';
import 'features/driver/services/location_tracker.dart';
import 'features/driver/services/reverb_client.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final apiClient = ApiClient(
    baseUrl: const String.fromEnvironment('API_BASE_URL'),
  );
  late final DriverAppController controller;
  final backgroundService = BackgroundLocationService(
    onError: (message) => controller.onLocationError(message),
  );
  await backgroundService.configure();
  final locationTracker = LocationTracker(
    apiClient: apiClient,
    backgroundService: backgroundService,
    onAccessChanged: (state) => controller.onLocationAccessChanged(state),
    onError: (message) => controller.onLocationError(message),
  );
  final reverbClient = ReverbClient(
    apiClient: apiClient,
    onNotification: (payload) => controller.onRealtimeNotification(payload),
    onConnectionChanged: (connected) =>
        controller.onRealtimeConnectionChanged(connected),
    onError: (message) => controller.onLocationError(message),
  );
  controller = DriverAppController(
    apiClient: apiClient,
    sessionStore: const SessionStore(FlutterSecureStorage()),
    locationTracker: locationTracker,
    reverbClient: reverbClient,
  );

  runApp(DeliveryDriverApp(controller: controller));
}

class DeliveryDriverApp extends StatelessWidget {
  const DeliveryDriverApp({required this.controller, super.key});

  final DriverAppController controller;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'مطبخ دارنا — تطبيق المناديب',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      builder: (context, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child ?? const SizedBox.shrink(),
      ),
      home: DriverApp(controller: controller),
    );
  }
}
