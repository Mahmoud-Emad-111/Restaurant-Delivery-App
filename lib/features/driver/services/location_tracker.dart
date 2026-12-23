import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_exception.dart';
import 'background_location_service.dart';

enum LocationAccessState {
  unknown,
  enabled,
  permissionDenied,
  permissionPermanentlyDenied,
  backgroundPermissionRequired,
  servicesDisabled,
}

class LocationTracker {
  LocationTracker({
    required this.apiClient,
    required this.backgroundService,
    required this.onAccessChanged,
    required this.onError,
  });

  final ApiClient apiClient;
  final BackgroundLocationService backgroundService;
  final void Function(LocationAccessState) onAccessChanged;
  final void Function(String) onError;

  StreamSubscription<Position>? _iosPositionSubscription;
  int? _tripId;
  DateTime? _lastIosUpdateAttempt;
  bool _isSending = false;

  Future<LocationAccessState> checkAccess() async {
    final servicesEnabled = await Geolocator.isLocationServiceEnabled();
    if (!servicesEnabled) {
      onAccessChanged(LocationAccessState.servicesDisabled);
      return LocationAccessState.servicesDisabled;
    }

    final permission = await Geolocator.checkPermission();
    final state = _permissionState(permission);
    onAccessChanged(state);
    return state;
  }

  Future<LocationAccessState> requestAccess() async {
    final servicesEnabled = await Geolocator.isLocationServiceEnabled();
    if (!servicesEnabled) {
      onAccessChanged(LocationAccessState.servicesDisabled);
      return LocationAccessState.servicesDisabled;
    }

    final permission = await Geolocator.requestPermission();
    final state = _permissionState(permission);
    onAccessChanged(state);
    return state;
  }

  Future<LocationAccessState> openLocationSettings() async {
    await Geolocator.openAppSettings();
    return checkAccess();
  }

  Future<void> startTrip(int tripId) async {
    if (_tripId == tripId) {
      return;
    }

    await stop();
    final access = await checkAccess();
    if (access != LocationAccessState.enabled) {
      return;
    }

    if (Platform.isIOS) {
      _tripId = tripId;
      _startIosLocationStream();
      return;
    }

    if (await backgroundService.startTrip(tripId)) {
      _tripId = tripId;
    }
  }

  Future<void> stop() async {
    await _iosPositionSubscription?.cancel();
    _iosPositionSubscription = null;
    _tripId = null;
    _lastIosUpdateAttempt = null;
    await backgroundService.stop();
  }

  Future<void> dispose() async {
    await stop();
    await backgroundService.dispose();
  }

  void _startIosLocationStream() {
    _iosPositionSubscription =
        Geolocator.getPositionStream(
          locationSettings: AppleSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 50,
            activityType: ActivityType.automotiveNavigation,
            pauseLocationUpdatesAutomatically: false,
            showBackgroundLocationIndicator: true,
            allowBackgroundLocationUpdates: true,
          ),
        ).listen(
          (position) => unawaited(_sendIosLocation(position)),
          onError: (Object error) {
            onError('تعذر الحصول على تحديث الموقع أثناء الرحلة.');
          },
        );
  }

  Future<void> _sendIosLocation(Position position) async {
    final tripId = _tripId;
    final now = DateTime.now();
    if (tripId == null ||
        _isSending ||
        (_lastIosUpdateAttempt != null &&
            now.difference(_lastIosUpdateAttempt!) <
                const Duration(minutes: 1))) {
      return;
    }

    _isSending = true;
    _lastIosUpdateAttempt = now;
    try {
      await apiClient.post(
        'driver/location',
        body: {
          'latitude': position.latitude,
          'longitude': position.longitude,
          'accuracy': position.accuracy,
          'recorded_at': DateTime.now().toUtc().toIso8601String(),
          'delivery_trip_id': tripId,
        },
      );
    } on ApiException catch (error) {
      onError(error.userMessage);
    } on PlatformException {
      onError('تعذر إرسال تحديث الموقع.');
    } on TimeoutException {
      onError('انتهت مهلة تحديث الموقع. ستتم المحاولة مع التحديث التالي.');
    } finally {
      _isSending = false;
    }
  }

  LocationAccessState _permissionState(LocationPermission permission) {
    if (permission == LocationPermission.always) {
      return LocationAccessState.enabled;
    }
    if (permission == LocationPermission.deniedForever) {
      return LocationAccessState.permissionPermanentlyDenied;
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.unableToDetermine) {
      return LocationAccessState.permissionDenied;
    }
    return LocationAccessState.backgroundPermissionRequired;
  }
}
