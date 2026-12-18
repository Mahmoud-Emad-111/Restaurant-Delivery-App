import 'dart:async';
import 'dart:io';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:geolocator/geolocator.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_exception.dart';
import '../../../core/storage/session_store.dart';

class BackgroundLocationService {
  BackgroundLocationService({required this.onError});

  static const _trackingErrorEvent = 'deliveryTrackingError';
  static const _readyEvent = 'deliveryTrackingReady';
  static const _readyCheckEvent = 'deliveryTrackingCheckReady';
  static const _startEvent = 'deliveryStartTracking';
  static const _stopEvent = 'deliveryStopTracking';
  static const _notificationId = 81204;

  final void Function(String) onError;
  final FlutterBackgroundService _service = FlutterBackgroundService();
  StreamSubscription<Map<String, dynamic>?>? _errorSubscription;
  StreamSubscription<Map<String, dynamic>?>? _readySubscription;
  int? _pendingTripId;
  int? _startedTripId;
  bool _isReady = false;

  Future<void> configure() async {
    await _service.configure(
      androidConfiguration: AndroidConfiguration(
        onStart: deliveryBackgroundEntry,
        autoStart: false,
        autoStartOnBoot: false,
        isForegroundMode: true,
        initialNotificationTitle: 'تتبع موقع المندوب',
        initialNotificationContent: 'سيتم مشاركة الموقع أثناء الرحلة النشطة.',
        foregroundServiceNotificationId: _notificationId,
        foregroundServiceTypes: const [AndroidForegroundType.location],
      ),
      iosConfiguration: IosConfiguration(
        autoStart: false,
        onForeground: deliveryBackgroundEntry,
        onBackground: deliveryBackgroundFetch,
      ),
    );

    await _errorSubscription?.cancel();
    _errorSubscription = _service.on(_trackingErrorEvent).listen((event) {
      final message = event?['message']?.toString();
      if (message != null && message.isNotEmpty) {
        onError(message);
      }
    });
    await _readySubscription?.cancel();
    _readySubscription = _service.on(_readyEvent).listen((_) {
      _isReady = true;
      if (kDebugMode) {
        debugPrint('Background location service is ready.');
      }
      _startPendingTrip();
    });
    _service.invoke(_readyCheckEvent);
  }

  Future<bool> startTrip(int tripId) async {
    _pendingTripId = tripId;
    if (!await _service.isRunning()) {
      _isReady = false;
      _startedTripId = null;
      if (kDebugMode) {
        debugPrint('Starting background location service.');
      }
      final started = await _service.startService();
      if (!started) {
        _pendingTripId = null;
        onError('تعذر تشغيل خدمة تتبع الموقع بالخلفية.');
        return false;
      }
    }

    if (_isReady) {
      _startPendingTrip();
    } else {
      _service.invoke(_readyCheckEvent);
    }
    return true;
  }

  Future<void> stop() async {
    _pendingTripId = null;
    _startedTripId = null;
    if (await _service.isRunning()) {
      _service.invoke(_stopEvent);
    }
  }

  Future<void> dispose() async {
    await stop();
    await _errorSubscription?.cancel();
    _errorSubscription = null;
    await _readySubscription?.cancel();
    _readySubscription = null;
  }

  void _startPendingTrip() {
    final tripId = _pendingTripId;
    if (!_isReady || tripId == null || _startedTripId == tripId) {
      return;
    }

    _startedTripId = tripId;
    _service.invoke(_startEvent, {'tripId': tripId});
    if (kDebugMode) {
      debugPrint('Sent background tracking start event.');
    }
  }
}

@pragma('vm:entry-point')
void deliveryBackgroundEntry(ServiceInstance service) async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();

  const apiBaseUrl = String.fromEnvironment('API_BASE_URL');
  final apiClient = ApiClient(baseUrl: apiBaseUrl);
  const sessionStore = SessionStore(FlutterSecureStorage());
  Timer? trackingTimer;
  int? tripId;
  var isSending = false;

  Future<void> sendLocation() async {
    final activeTripId = tripId;
    if (activeTripId == null || isSending) {
      return;
    }

    isSending = true;
    try {
      if (kDebugMode) {
        debugPrint('Requesting current location for active trip.');
      }
      final accessToken = await sessionStore.readToken();
      if (accessToken == null || accessToken.isEmpty) {
        throw const ApiException(
          statusCode: 401,
          message: 'انتهت جلسة الدخول، تم إيقاف تتبع الموقع.',
        );
      }
      apiClient.token = accessToken;
      final locationSettings = Platform.isAndroid
          ? AndroidSettings(
              accuracy: LocationAccuracy.high,
              forceLocationManager: true,
              timeLimit: const Duration(seconds: 15),
            )
          : const LocationSettings(
              accuracy: LocationAccuracy.high,
              timeLimit: Duration(seconds: 15),
            );
      final position = await Geolocator.getCurrentPosition(
        locationSettings: locationSettings,
      );
      await apiClient.post(
        'driver/location',
        body: {
          'latitude': position.latitude,
          'longitude': position.longitude,
          'accuracy': position.accuracy,
          'recorded_at': DateTime.now().toUtc().toIso8601String(),
          'delivery_trip_id': activeTripId,
        },
      );
      if (kDebugMode) {
        debugPrint('Driver location request succeeded.');
      }

      if (service is AndroidServiceInstance &&
          await service.isForegroundService()) {
        await service.setForegroundNotificationInfo(
          title: 'مشاركة الموقع أثناء التوصيل',
          content: 'يتم تحديث الموقع للرحلة #$activeTripId.',
        );
      }
    } on ApiException catch (error) {
      if (kDebugMode) {
        debugPrint('Driver location request failed: HTTP ${error.statusCode}.');
      }
      service.invoke(BackgroundLocationService._trackingErrorEvent, {
        'message': error.userMessage,
      });
      if (error.statusCode == 401 ||
          error.statusCode == 403 ||
          error.statusCode == 404) {
        trackingTimer?.cancel();
        trackingTimer = null;
        tripId = null;
        await service.stopSelf();
      }
    } on LocationServiceDisabledException {
      if (kDebugMode) {
        debugPrint('Driver location services are disabled.');
      }
      service.invoke(BackgroundLocationService._trackingErrorEvent, {
        'message': 'خدمة GPS متوقفة. تم تعليق تحديث الموقع.',
      });
    } on PlatformException {
      if (kDebugMode) {
        debugPrint('Driver location permission was denied.');
      }
      service.invoke(BackgroundLocationService._trackingErrorEvent, {
        'message': 'تم إلغاء إذن الموقع. تم تعليق تحديث الموقع.',
      });
      trackingTimer?.cancel();
      trackingTimer = null;
      tripId = null;
      await service.stopSelf();
    } on TimeoutException {
      if (kDebugMode) {
        debugPrint('Driver location request timed out.');
      }
      service.invoke(BackgroundLocationService._trackingErrorEvent, {
        'message': 'تعذر تحديد الموقع حالياً. ستتم المحاولة لاحقاً.',
      });
    } on FormatException {
      service.invoke(BackgroundLocationService._trackingErrorEvent, {
        'message': 'تعذر قراءة استجابة تحديث الموقع.',
      });
    } finally {
      isSending = false;
    }
  }

  service.on(BackgroundLocationService._startEvent).listen((event) {
    final newTripId = int.tryParse(event?['tripId']?.toString() ?? '');
    if (newTripId == null) {
      return;
    }

    if (kDebugMode) {
      debugPrint('Background tracking start event received.');
    }
    tripId = newTripId;
    trackingTimer?.cancel();
    unawaited(sendLocation());
    trackingTimer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => unawaited(sendLocation()),
    );
  });

  service.on(BackgroundLocationService._readyCheckEvent).listen((_) {
    if (kDebugMode) {
      debugPrint('Background readiness check received.');
    }
    service.invoke(BackgroundLocationService._readyEvent);
  });

  service.on(BackgroundLocationService._stopEvent).listen((_) {
    trackingTimer?.cancel();
    trackingTimer = null;
    tripId = null;
    unawaited(service.stopSelf());
  });

  service.on('stopService').listen((_) {
    trackingTimer?.cancel();
    trackingTimer = null;
    tripId = null;
    unawaited(service.stopSelf());
  });

  if (kDebugMode) {
    debugPrint('Background location service initialized.');
  }
  service.invoke(BackgroundLocationService._readyEvent);
}

@pragma('vm:entry-point')
Future<bool> deliveryBackgroundFetch(ServiceInstance service) async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  return true;
}
