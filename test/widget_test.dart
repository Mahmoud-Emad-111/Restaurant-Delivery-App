import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:delivery/app_controller.dart';
import 'package:delivery/core/api/api_client.dart';
import 'package:delivery/core/storage/session_store.dart';
import 'package:delivery/features/driver/models/driver_models.dart';
import 'package:delivery/features/driver/presentation/driver_app.dart';
import 'package:delivery/features/driver/services/background_location_service.dart';
import 'package:delivery/features/driver/services/location_tracker.dart';
import 'package:delivery/features/driver/services/reverb_client.dart';

void main() {
  test('trip stops are ordered and the next incomplete stop is selected', () {
    final trip = DeliveryTrip.fromJson({
      'id': 42,
      'branch_id': 3,
      'status': 'IN_PROGRESS',
      'stops': [
        {
          'id': 10,
          'delivery_id': 100,
          'sequence': 2,
          'completed_at': null,
          'removed_at': null,
        },
        {
          'id': 11,
          'delivery_id': 101,
          'sequence': 1,
          'completed_at': '2025-03-08T10:00:00Z',
          'removed_at': null,
        },
        {
          'id': 12,
          'delivery_id': 102,
          'sequence': 0,
          'completed_at': null,
          'removed_at': '2025-03-08T09:00:00Z',
        },
      ],
    });

    expect(trip.activeStops.map((stop) => stop.id), [11, 10]);
    expect(trip.completedStopCount, 1);
    expect(trip.nextStop?.id, 10);
  });

  test('delivery item modifiers accept list and map payloads', () {
    final listItem = DeliveryItem.fromJson({
      'name': 'وجبة',
      'quantity': 2,
      'modifiers': ['بدون بصل', 'إضافة جبن'],
    });
    final mapItem = DeliveryItem.fromJson({
      'name': 'مشروب',
      'modifiers': {'size': 'كبير', 'ice': 'بدون ثلج'},
    });

    expect(listItem.quantity, '2');
    expect(listItem.modifiers, 'بدون بصل • إضافة جبن');
    expect(mapItem.modifiers, 'كبير • بدون ثلج');
  });

  test('delivery assignment notifications are displayed in Arabic', () {
    final notification = DriverNotification.fromJson({
      'id': 8,
      'type': 'DELIVERY_ASSIGNED',
      'title': 'New delivery assigned',
      'message': 'A delivery has been assigned to you.',
      'is_read': false,
    });

    expect(notification.displayTitle, 'طلب جديد مسند إليك');
    expect(
      notification.displayMessage,
      'تم إسناد طلب جديد إليك. افتح الطلب لمراجعة التفاصيل والاستعداد للتوصيل.',
    );
  });

  testWidgets('login screen presents the supported email login form', (
    tester,
  ) async {
    final controller = _createController();
    addTearDown(controller.apiClient.close);

    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: LoginScreen(controller: controller),
        ),
      ),
    );

    expect(find.text('تسجيل الدخول'), findsOneWidget);
    expect(find.text('البريد الإلكتروني'), findsOneWidget);
    expect(find.byType(TextFormField), findsNWidgets(2));
    expect(find.text('name@example.com'), findsOneWidget);
  });

  testWidgets('home screen shows deliveries assigned outside a trip', (
    tester,
  ) async {
    final controller = _createController();
    controller.standaloneDeliveries = [
      DriverDelivery.fromJson({
        'id': 52,
        'order_id': 13,
        'order_number': 'DEL-1001',
        'status': 'ASSIGNED',
        'customer': {'name': 'عميل تجريبي', 'address': 'شارع النيل'},
        'order_items': [],
      }),
    ];
    addTearDown(controller.apiClient.close);

    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: HomeScreen(
            controller: controller,
            onOpenTrips: () {},
            onOpenNotifications: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('طلبات مسندة خارج رحلة'), findsOneWidget);
    expect(find.text('طلب #DEL-1001'), findsOneWidget);
    expect(find.text('عميل تجريبي'), findsOneWidget);
  });
}

DriverAppController _createController() {
  final apiClient = ApiClient(baseUrl: 'https://example.test/api');
  final backgroundService = BackgroundLocationService(onError: (_) {});
  final locationTracker = LocationTracker(
    apiClient: apiClient,
    backgroundService: backgroundService,
    onAccessChanged: (_) {},
    onError: (_) {},
  );
  final reverbClient = ReverbClient(
    apiClient: apiClient,
    onNotification: (_) {},
    onConnectionChanged: (_) {},
    onError: (_) {},
  );
  return DriverAppController(
    apiClient: apiClient,
    sessionStore: const SessionStore(FlutterSecureStorage()),
    locationTracker: locationTracker,
    reverbClient: reverbClient,
  );
}
