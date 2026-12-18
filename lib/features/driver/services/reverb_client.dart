import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_exception.dart';

class ReverbClient {
  ReverbClient({
    required this.apiClient,
    required this.onNotification,
    required this.onConnectionChanged,
    required this.onError,
  });

  final ApiClient apiClient;
  final void Function(Map<String, dynamic>) onNotification;
  final void Function(bool) onConnectionChanged;
  final void Function(String) onError;

  final String _host = const String.fromEnvironment('REVERB_HOST');
  final String _appKey = const String.fromEnvironment('REVERB_APP_KEY');
  final String _scheme = const String.fromEnvironment(
    'REVERB_SCHEME',
    defaultValue: 'https',
  );
  final int _port = int.parse(
    const String.fromEnvironment('REVERB_PORT', defaultValue: '443'),
  );
  final String _origin = const String.fromEnvironment('REVERB_ORIGIN');

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _subscription;
  Timer? _reconnectTimer;
  int? _userId;
  bool _closed = false;
  bool _subscribing = false;

  bool get isConfigured => _host.isNotEmpty && _appKey.isNotEmpty;

  Future<void> connect(int userId) async {
    if (!isConfigured || (_userId == userId && _channel != null)) {
      return;
    }

    _userId = userId;
    _closed = false;
    _reconnectTimer?.cancel();
    await _openSocket();
  }

  Future<void> _openSocket() async {
    final scheme = _scheme == 'https' ? 'wss' : 'ws';
    final socketUri = Uri(
      scheme: scheme,
      host: _host,
      port: _port,
      path: '/app/$_appKey',
      queryParameters: const {
        'protocol': '7',
        'client': 'js',
        'version': '8.4.0',
        'flash': 'false',
      },
    );

    try {
      if (kDebugMode) {
        debugPrint('Reverb WebSocket -> ${socketUri.host}:${socketUri.port}');
      }
      final channel = IOWebSocketChannel.connect(
        socketUri,
        headers: _origin.isEmpty ? null : {'Origin': _origin},
      );
      _channel = channel;
      await channel.ready.timeout(const Duration(seconds: 10));
      _subscription = channel.stream.listen(
        _handleFrame,
        onError: (Object error) {
          _markDisconnected();
        },
        onDone: _markDisconnected,
      );
    } on TimeoutException {
      onConnectionChanged(false);
      _scheduleReconnect();
    } on FormatException {
      onConnectionChanged(false);
      onError('إعداد اتصال Reverb غير صالح.');
      _scheduleReconnect();
    } on ApiException catch (error) {
      onConnectionChanged(false);
      onError(error.userMessage);
      _scheduleReconnect();
    } on WebSocketChannelException {
      onConnectionChanged(false);
      onError('تعذر الاتصال بخدمة الإشعارات اللحظية.');
      _scheduleReconnect();
    }
  }

  void _handleFrame(dynamic frame) {
    if (frame is! String) {
      return;
    }

    try {
      final decoded = jsonDecode(frame);
      if (decoded is! Map<String, dynamic>) {
        return;
      }

      final eventName = decoded['event']?.toString();
      final rawData = decoded['data'];
      final payload = rawData is String ? jsonDecode(rawData) : rawData;

      if (eventName == 'pusher:ping') {
        _channel?.sink.add(jsonEncode({'event': 'pusher:pong', 'data': {}}));
      } else if (eventName == 'pusher:connection_established' &&
          payload is Map<String, dynamic>) {
        unawaited(_subscribe(payload['socket_id']?.toString() ?? ''));
      } else if (eventName == 'pusher_internal:subscription_succeeded') {
        onConnectionChanged(true);
      } else if (eventName == 'operational.notification.created' &&
          payload is Map<String, dynamic>) {
        onNotification(payload);
      }
    } on FormatException {
      onError('وصلت رسالة Reverb بتنسيق غير صالح.');
    }
  }

  Future<void> _subscribe(String socketId) async {
    if (_subscribing || socketId.isEmpty || _userId == null) {
      return;
    }

    _subscribing = true;
    final channelName = 'private-users.$_userId.notifications';

    try {
      final response = await apiClient.post(
        'broadcasting/auth',
        body: {'socket_id': socketId, 'channel_name': channelName},
      );
      final authorization = response['auth']?.toString();
      if (authorization == null || authorization.isEmpty) {
        onError('تعذر التحقق من قناة الإشعارات.');
        return;
      }
      _channel?.sink.add(
        jsonEncode({
          'event': 'pusher:subscribe',
          'data': {'auth': authorization, 'channel': channelName},
        }),
      );
    } on ApiException catch (error) {
      onError(error.userMessage);
      if (error.statusCode == 401) {
        _markDisconnected();
      }
    } finally {
      _subscribing = false;
    }
  }

  void _markDisconnected() {
    onConnectionChanged(false);
    _scheduleReconnect();
  }

  void _scheduleReconnect() {
    if (_closed || !isConfigured || _reconnectTimer != null) {
      return;
    }
    _reconnectTimer = Timer(const Duration(seconds: 5), () {
      _reconnectTimer = null;
      _disposeSocket();
      if (!_closed) {
        unawaited(_openSocket());
      }
    });
  }

  Future<void> _disposeSocket() async {
    await _subscription?.cancel();
    _subscription = null;
    await _channel?.sink.close();
    _channel = null;
  }

  Future<void> close() async {
    _closed = true;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    await _disposeSocket();
    onConnectionChanged(false);
  }
}
