import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'core/api/api_client.dart';
import 'core/api/api_exception.dart';
import 'core/storage/session_store.dart';
import 'features/driver/models/driver_models.dart';
import 'features/driver/services/location_tracker.dart';
import 'features/driver/services/reverb_client.dart';

class DriverAppController extends ChangeNotifier {
  DriverAppController({
    required this.apiClient,
    required SessionStore sessionStore,
    required LocationTracker locationTracker,
    required ReverbClient reverbClient,
  }) : _sessionStore = sessionStore, // ignore: prefer_initializing_formals
       // ignore: prefer_initializing_formals
       _locationTracker = locationTracker,
       _reverbClient = reverbClient; // ignore: prefer_initializing_formals

  final ApiClient apiClient;
  final SessionStore _sessionStore;
  final LocationTracker _locationTracker;
  final ReverbClient _reverbClient;

  bool isInitializing = true;
  bool isAuthenticated = false;
  bool onboardingPending = false;
  bool isWorking = false;
  bool isRefreshing = false;
  bool isReverbConnected = false;
  bool isLoadingNotifications = false;
  String? errorMessage;
  String? actionMessage;
  UserAccount? account;
  DriverProfile? driver;
  DeliveryTrip? activeTrip;
  List<DeliveryTrip> trips = const [];
  List<DriverDelivery> standaloneDeliveries = const [];
  List<DriverNotification> notifications = const [];
  int unreadNotificationCount = 0;
  LocationAccessState locationAccess = LocationAccessState.unknown;

  int _notificationPage = 1;
  bool _hasMoreNotifications = true;
  bool _notificationsUnreadOnly = false;
  bool _refreshPending = false;

  bool get hasMoreNotifications => _hasMoreNotifications;

  Future<void> initialize() async {
    try {
      final token = await _sessionStore.readToken();
      if (token == null || token.isEmpty) {
        return;
      }

      apiClient.token = token;
      await _restoreSession();
    } on PlatformException {
      errorMessage = 'تعذر فتح التخزين الآمن على هذا الجهاز.';
    } finally {
      isInitializing = false;
      notifyListeners();
    }
  }

  Future<void> login({required String email, required String password}) async {
    if (isWorking) {
      return;
    }

    isWorking = true;
    errorMessage = null;
    notifyListeners();

    try {
      final response = await apiClient.post(
        'auth/login',
        body: {'email': email.trim(), 'password': password},
      );
      final token = response['token']?.toString();
      final userJson = _map(response['user']);
      if (token == null || token.isEmpty || userJson == null) {
        throw const ApiException(
          message: 'استجابة تسجيل الدخول لا تحتوي بيانات جلسة صالحة.',
        );
      }

      apiClient.token = token;
      try {
        await _sessionStore.saveToken(token);
      } on PlatformException {
        apiClient.token = null;
        throw const ApiException(
          message: 'تعذر حفظ جلسة الدخول بأمان على هذا الجهاز.',
        );
      }

      account = UserAccount.fromJson(userJson);
      await _loadDriverProfile();
      isAuthenticated = true;
      onboardingPending = true;
      await _connectRealtime();
      await refreshOperationalData();
    } on ApiException catch (error) {
      if (apiClient.token != null && !isAuthenticated) {
        apiClient.token = null;
        await _sessionStore.clear();
      }
      errorMessage = error.userMessage;
    } finally {
      isWorking = false;
      notifyListeners();
    }
  }

  Future<void> _restoreSession() async {
    try {
      final userResponse = await apiClient.get('auth/me');
      final userJson = _data(userResponse);
      account = UserAccount.fromJson(userJson);
      await _loadDriverProfile();
      isAuthenticated = true;
      locationAccess = await _locationTracker.checkAccess();
      await _connectRealtime();
      await refreshOperationalData();
    } on ApiException catch (error) {
      if (error.statusCode == 401 || error.statusCode == 403) {
        await _clearLocalSession();
      } else {
        errorMessage = error.userMessage;
      }
    }
  }

  Future<void> _loadDriverProfile() async {
    final response = await apiClient.get('driver/me');
    final payload = _data(response);
    final profile = DriverProfile.fromJson(payload);
    if (!profile.isActive) {
      throw const ApiException(
        statusCode: 403,
        message: 'حساب المندوب غير مفعل.',
      );
    }
    driver = profile;
  }

  Future<void> _connectRealtime() async {
    final currentAccount = account;
    if (currentAccount == null) {
      return;
    }

    await _reverbClient.connect(currentAccount.id);
  }

  Future<void> refreshOperationalData() async {
    final currentDriver = driver;
    if (currentDriver == null) {
      return;
    }

    if (isRefreshing) {
      _refreshPending = true;
      return;
    }

    isRefreshing = true;
    errorMessage = null;
    notifyListeners();

    try {
      await _refreshTripsAndActiveTrip();
      await loadUnreadCount();
      actionMessage = null;
    } on ApiException catch (error) {
      await _handleAuthorizationError(error);
      errorMessage = error.userMessage;
    } finally {
      isRefreshing = false;
      notifyListeners();
      if (_refreshPending) {
        _refreshPending = false;
        await refreshOperationalData();
      }
    }
  }

  Future<void> refreshProfile() async {
    if (driver == null) {
      return;
    }

    try {
      await _loadDriverProfile();
      notifyListeners();
    } on ApiException catch (error) {
      await _handleAuthorizationError(error);
      errorMessage = error.userMessage;
      notifyListeners();
    }
  }

  Future<DeliveryTrip> loadTrip(int tripId) async {
    final response = await apiClient.get('driver/trips/$tripId');
    return DeliveryTrip.fromJson(_data(response));
  }

  Future<DriverDelivery> loadDelivery(int deliveryId) async {
    final response = await apiClient.get('driver/deliveries/$deliveryId');
    return DriverDelivery.fromJson(_data(response));
  }

  Future<void> updateDeliveryStatus({
    required int deliveryId,
    required String status,
    String? reason,
  }) async {
    await _runAction(() async {
      final body = <String, dynamic>{'status': status};
      if (reason != null && reason.trim().isNotEmpty) {
        body['reason'] = reason.trim();
      }

      await apiClient.patch('driver/deliveries/$deliveryId/status', body: body);
      await _reloadOperationalData();
    });
  }

  Future<void> completeTripStop({
    required int tripId,
    required int stopId,
  }) async {
    await _runAction(() async {
      final response = await apiClient.post(
        'driver/trips/$tripId/stops/$stopId/complete',
      );
      activeTrip = DeliveryTrip.fromJson(_data(response));
      await _reloadOperationalData();
    });
  }

  Future<void> _runAction(Future<void> Function() action) async {
    if (isWorking) {
      return;
    }
    isWorking = true;
    errorMessage = null;
    actionMessage = null;
    notifyListeners();
    try {
      await action();
    } on ApiException catch (error) {
      await _handleAuthorizationError(error);
      errorMessage = error.userMessage;
      rethrow;
    } finally {
      isWorking = false;
      notifyListeners();
    }
  }

  Future<void> _reloadOperationalData() async {
    await _refreshTripsAndActiveTrip();
    await loadUnreadCount();
  }

  Future<void> _refreshTripsAndActiveTrip() async {
    final tripsResponse = await apiClient.get(
      'driver/trips',
      query: const {'page': '1'},
    );
    trips = _listData(tripsResponse).map(DeliveryTrip.fromJson).toList();

    try {
      final activeResponse = await apiClient.get('driver/trips/active');
      activeTrip = DeliveryTrip.fromJson(_data(activeResponse));
    } on ApiException catch (error) {
      if (error.statusCode != 404) {
        rethrow;
      }
      activeTrip = null;
    }

    final deliveriesResponse = await apiClient.get(
      'driver/deliveries',
      query: const {'page': '1'},
    );
    final tripDeliveryIds = trips
        .where(
          (trip) => trip.status == 'PLANNED' || trip.status == 'IN_PROGRESS',
        )
        .expand((trip) => trip.activeStops)
        .map((stop) => stop.deliveryId)
        .toSet();
    standaloneDeliveries = _listData(deliveriesResponse)
        .map(DriverDelivery.fromJson)
        .where((delivery) => !tripDeliveryIds.contains(delivery.id))
        .toList(growable: false);

    await _updateLocationTracking();
  }

  Future<void> _updateLocationTracking() async {
    final trip = activeTrip;
    if (trip?.status == 'IN_PROGRESS') {
      await _locationTracker.startTrip(trip!.id);
    } else {
      await _locationTracker.stop();
    }
  }

  Future<void> loadNotifications({bool unreadOnly = false}) async {
    if (isLoadingNotifications) {
      return;
    }

    isLoadingNotifications = true;
    errorMessage = null;
    _notificationsUnreadOnly = unreadOnly;
    notifyListeners();

    try {
      final query = <String, String>{'page': '1', 'per_page': '50'};
      if (unreadOnly) {
        query['unread'] = '1';
      }
      final response = await apiClient.get('notifications', query: query);
      notifications = _listData(response)
          .map(DriverNotification.fromJson)
          .toList(growable: false);
      final meta = _map(response['meta']);
      _notificationPage =
          int.tryParse(meta?['current_page']?.toString() ?? '1') ?? 1;
      final lastPage = int.tryParse(meta?['last_page']?.toString() ?? '1') ?? 1;
      _hasMoreNotifications = _notificationPage < lastPage;
    } on ApiException catch (error) {
      await _handleAuthorizationError(error);
      errorMessage = error.userMessage;
      rethrow;
    } finally {
      isLoadingNotifications = false;
      notifyListeners();
    }
  }

  Future<void> loadMoreNotifications() async {
    if (!_hasMoreNotifications || isLoadingNotifications) {
      return;
    }

    isLoadingNotifications = true;
    notifyListeners();
    try {
      final nextPage = _notificationPage + 1;
      final query = <String, String>{'page': '$nextPage', 'per_page': '50'};
      if (_notificationsUnreadOnly) {
        query['unread'] = '1';
      }
      final response = await apiClient.get('notifications', query: query);
      final nextItems = _listData(response)
          .map(DriverNotification.fromJson)
          .toList(growable: false);
      notifications = [...notifications, ...nextItems];
      final meta = _map(response['meta']);
      _notificationPage =
          int.tryParse(meta?['current_page']?.toString() ?? '$nextPage') ??
          nextPage;
      final lastPage =
          int.tryParse(meta?['last_page']?.toString() ?? '$nextPage') ??
          nextPage;
      _hasMoreNotifications = _notificationPage < lastPage;
    } on ApiException catch (error) {
      await _handleAuthorizationError(error);
      errorMessage = error.userMessage;
      rethrow;
    } finally {
      isLoadingNotifications = false;
      notifyListeners();
    }
  }

  Future<void> loadUnreadCount() async {
    try {
      final response = await apiClient.get('notifications/unread-count');
      final data = _data(response);
      unreadNotificationCount =
          int.tryParse(data['count']?.toString() ?? '0') ?? 0;
    } on ApiException catch (error) {
      await _handleAuthorizationError(error);
      rethrow;
    }
  }

  Future<void> markNotificationRead(int notificationId) async {
    final response = await apiClient.patch(
      'notifications/$notificationId/read',
    );
    final updated = DriverNotification.fromJson(_data(response));
    notifications = notifications
        .map((item) => item.id == notificationId ? updated : item)
        .toList(growable: false);
    await loadUnreadCount();
    notifyListeners();
  }

  Future<void> markAllNotificationsRead() async {
    await apiClient.patch('notifications/read-all');
    notifications = notifications
        .map(
          (item) => DriverNotification(
            id: item.id,
            type: item.type,
            title: item.title,
            message: item.message,
            isRead: true,
            createdAt: item.createdAt,
            entity: item.entity,
          ),
        )
        .toList(growable: false);
    unreadNotificationCount = 0;
    notifyListeners();
  }

  Future<void> updatePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await apiClient.put(
      'auth/password',
      body: {
        'current_password': currentPassword,
        'password': newPassword,
        'password_confirmation': newPassword,
      },
    );
    await _clearLocalSession();
  }

  Future<LocationAccessState> requestLocationAccess() async {
    locationAccess = await _locationTracker.requestAccess();
    await _updateLocationTracking();
    notifyListeners();
    return locationAccess;
  }

  Future<LocationAccessState> checkLocationAccess() async {
    locationAccess = await _locationTracker.checkAccess();
    notifyListeners();
    return locationAccess;
  }

  Future<LocationAccessState> openLocationSettings() async {
    locationAccess = await _locationTracker.openLocationSettings();
    await _updateLocationTracking();
    notifyListeners();
    return locationAccess;
  }

  void finishOnboarding() {
    onboardingPending = false;
    notifyListeners();
  }

  Future<void> onAppResumed() async {
    if (!isAuthenticated) {
      return;
    }
    locationAccess = await _locationTracker.checkAccess();
    await refreshOperationalData();
  }

  void onRealtimeNotification(Map<String, dynamic> payload) {
    unawaited(_refreshFromRealtime());
  }

  Future<void> _refreshFromRealtime() async {
    try {
      await loadNotifications();
      await refreshOperationalData();
    } on ApiException catch (error) {
      await _handleAuthorizationError(error);
      errorMessage = error.userMessage;
      notifyListeners();
    }
  }

  void onRealtimeConnectionChanged(bool connected) {
    isReverbConnected = connected;
    notifyListeners();
  }

  void onLocationAccessChanged(LocationAccessState state) {
    locationAccess = state;
    notifyListeners();
  }

  void onLocationError(String message) {
    actionMessage = message;
    notifyListeners();
  }

  Future<void> logout() async {
    ApiException? logoutError;
    if (apiClient.token != null) {
      try {
        await apiClient.post('auth/logout');
      } on ApiException catch (error) {
        logoutError = error;
      }
    }

    await _clearLocalSession();
    if (logoutError != null) {
      throw logoutError;
    }
  }

  Future<void> _handleAuthorizationError(ApiException error) async {
    if (error.statusCode == 401 || error.statusCode == 403) {
      await _clearLocalSession();
    }
  }

  Future<void> _clearLocalSession() async {
    await _reverbClient.close();
    await _locationTracker.stop();
    await _sessionStore.clear();
    apiClient.token = null;
    account = null;
    driver = null;
    activeTrip = null;
    trips = const [];
    standaloneDeliveries = const [];
    notifications = const [];
    unreadNotificationCount = 0;
    isAuthenticated = false;
    onboardingPending = false;
    isReverbConnected = false;
    notifyListeners();
  }

  static JsonMap _data(Map<String, dynamic> response) {
    final data = response['data'];
    if (data is Map<String, dynamic>) {
      return data;
    }
    if (data is Map) {
      return data.map((key, value) => MapEntry(key.toString(), value));
    }
    return response;
  }

  static List<JsonMap> _listData(Map<String, dynamic> response) {
    final data = response['data'];
    if (data is! List) {
      return const [];
    }
    return data
        .whereType<Map>()
        .map(
          (item) => item.map((key, value) => MapEntry(key.toString(), value)),
        )
        .toList(growable: false);
  }

  static JsonMap? _map(Object? value) {
    if (value is Map<String, dynamic>) {
      return value;
    }
    if (value is Map) {
      return value.map((key, item) => MapEntry(key.toString(), item));
    }
    if (value is String) {
      try {
        final decoded = jsonDecode(value);
        if (decoded is Map<String, dynamic>) {
          return decoded;
        }
      } on FormatException {
        return null;
      }
    }
    return null;
  }

  @override
  void dispose() {
    apiClient.close();
    unawaited(_reverbClient.close());
    unawaited(_locationTracker.dispose());
    super.dispose();
  }
}
