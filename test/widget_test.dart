import 'dart:async';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:delivery/app_controller.dart';
import 'package:delivery/core/api/api_client.dart';
import 'package:delivery/core/api/api_exception.dart';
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

  test(
    'refreshes assigned deliveries when an assignment arrives mid-refresh',
    () async {
      final apiClient = _QueuedRefreshApiClient();
      final controller = _createController(
        apiClient: apiClient,
        locationTracker: _NoopLocationTracker(apiClient),
      );
      controller.driver = DriverProfile.fromJson({
        'id': 1,
        'user_id': 30,
        'name': 'سائق',
        'email': 'driver@example.com',
        'is_active': true,
        'availability_status': 'AVAILABLE',
      });
      addTearDown(apiClient.close);

      final initialRefresh = controller.refreshOperationalData();
      expect(apiClient.tripRequests, 1);

      await controller.refreshOperationalData();
      apiClient.releaseInitialTripsRequest();
      await initialRefresh;

      expect(apiClient.deliveryRequests, 2);
      expect(controller.standaloneDeliveries.map((delivery) => delivery.id), [
        52,
      ]);
    },
  );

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
    controller.driver = DriverProfile.fromJson({
      'id': 1,
      'user_id': 30,
      'name': 'سائق تجريبي',
      'email': 'driver@example.com',
      'is_active': true,
      'availability_status': 'AVAILABLE',
      'branches': [
        {'id': 2, 'name': 'فرع وسط البلد'},
      ],
    });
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
          child: HomeScreen(controller: controller, onOpenTrips: () {}),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('أهلاً، سائق تجريبي'), findsOneWidget);
    expect(find.text('فرع وسط البلد'), findsOneWidget);
    expect(find.text('متاح'), findsOneWidget);
    expect(find.text('المهام المسندة إليك'), findsOneWidget);
    expect(find.text('الطلبات المسندة'), findsOneWidget);
    expect(find.text('طلب #DEL-1001'), findsOneWidget);
    expect(find.text('عميل تجريبي'), findsOneWidget);
    expect(find.text('GPS مفعل'), findsNothing);
    expect(find.text('الرحلة القادمة'), findsNothing);
    expect(find.text('آخر تنبيه'), findsNothing);
  });

  testWidgets('trips screen shows deliveries assigned outside a trip', (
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
          child: TripsScreen(controller: controller),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('طلبات مسندة خارج رحلة'), findsOneWidget);
    expect(find.text('طلب #DEL-1001'), findsOneWidget);
    expect(find.text('عميل تجريبي'), findsOneWidget);
  });

  testWidgets('home screen does not repeat the active planned trip', (
    tester,
  ) async {
    final controller = _createController();
    final trip = DeliveryTrip.fromJson({
      'id': 42,
      'branch_id': 2,
      'status': 'PLANNED',
      'stops': [],
    });
    controller.activeTrip = trip;
    controller.trips = [trip];
    addTearDown(controller.apiClient.close);

    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: HomeScreen(controller: controller, onOpenTrips: () {}),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('رحلتك'), findsOneWidget);
    expect(find.text('رحلة مجدولة'), findsNothing);
    expect(find.text('#42'), findsOneWidget);
  });
}

DriverAppController _createController({
  ApiClient? apiClient,
  LocationTracker? locationTracker,
}) {
  final client = apiClient ?? ApiClient(baseUrl: 'https://example.test/api');
  final backgroundService = BackgroundLocationService(onError: (_) {});
  final tracker =
      locationTracker ??
      LocationTracker(
        apiClient: client,
        backgroundService: backgroundService,
        onAccessChanged: (_) {},
        onError: (_) {},
      );
  final reverbClient = ReverbClient(
    apiClient: client,
    onNotification: (_) {},
    onConnectionChanged: (_) {},
    onError: (_) {},
  );
  return DriverAppController(
    apiClient: client,
    sessionStore: const SessionStore(FlutterSecureStorage()),
    locationTracker: tracker,
    reverbClient: reverbClient,
  );
}

class _QueuedRefreshApiClient extends ApiClient {
  _QueuedRefreshApiClient() : super(baseUrl: 'https://example.test/api');

  final Completer<void> _initialTripsRequest = Completer<void>();
  int tripRequests = 0;
  int deliveryRequests = 0;

  void releaseInitialTripsRequest() {
    _initialTripsRequest.complete();
  }

  @override
  Future<Map<String, dynamic>> get(
    String endpoint, {
    Map<String, String> query = const {},
  }) async {
    if (endpoint == 'driver/trips') {
      tripRequests++;
      if (tripRequests == 1) {
        await _initialTripsRequest.future;
      }
      return {'data': []};
    }

    if (endpoint == 'driver/trips/active') {
      throw const ApiException(message: 'No active trip', statusCode: 404);
    }

    if (endpoint == 'driver/deliveries') {
      deliveryRequests++;
      return {
        'data': deliveryRequests == 1
            ? []
            : [
                {
                  'id': 52,
                  'order_id': 13,
                  'order_number': 'DEL-1001',
                  'status': 'ASSIGNED',
                  'customer': {'name': 'عميل', 'address': 'شارع النيل'},
                  'order_items': [],
                },
              ],
      };
    }

    if (endpoint == 'notifications/unread-count') {
      return {
        'data': {'count': 0},
      };
    }

    throw StateError('Unexpected API endpoint: $endpoint');
  }

  @override
  void close() {}
}

class _NoopLocationTracker extends LocationTracker {
  _NoopLocationTracker(ApiClient apiClient)
    : super(
        apiClient: apiClient,
        backgroundService: BackgroundLocationService(onError: (_) {}),
        onAccessChanged: (_) {},
        onError: (_) {},
      );

  @override
  Future<void> stop() async {}
}
