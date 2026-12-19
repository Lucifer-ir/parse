import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'api_client.dart';
import 'notification_state.dart';

@pragma('vm:entry-point')
Future<void> parseFirebaseBackgroundHandler(RemoteMessage message) async {
  // Notification payloads are displayed by Android when the app is in background.
  // Keep this handler registered for data messages and future background work.
}

class ParsePushService {
  ParsePushService._();

  static final FlutterLocalNotificationsPlugin _local = FlutterLocalNotificationsPlugin();
  static bool _ready = false;
  static Future<void>? _initializing;

  static const _apiKey = String.fromEnvironment('PARSE_FIREBASE_API_KEY');
  static const _appId = String.fromEnvironment('PARSE_FIREBASE_APP_ID');
  static const _senderId = String.fromEnvironment('PARSE_FIREBASE_SENDER_ID');
  static const _projectId = String.fromEnvironment('PARSE_FIREBASE_PROJECT_ID');
  static const _storageBucket = String.fromEnvironment('PARSE_FIREBASE_STORAGE_BUCKET');

  static bool get _hasBuildOptions =>
      _apiKey.isNotEmpty &&
      _appId.isNotEmpty &&
      _senderId.isNotEmpty &&
      _projectId.isNotEmpty;

  static Future<void> initialize() {
    if (kIsWeb || _ready) return Future<void>.value();
    return _initializing ??= _initialize();
  }

  static Future<void> _initialize() async {
    try {
      // Android release builds already receive google-services.json through
      // the Google Services Gradle plugin. Prefer explicit Dart options only
      // when the complete set is present; otherwise use native Firebase config.
      if (Firebase.apps.isEmpty) {
        if (_hasBuildOptions) {
          await Firebase.initializeApp(
            options: FirebaseOptions(
              apiKey: _apiKey,
              appId: _appId,
              messagingSenderId: _senderId,
              projectId: _projectId,
              storageBucket: _storageBucket.isEmpty ? null : _storageBucket,
            ),
          );
        } else {
          await Firebase.initializeApp();
        }
      }

      FirebaseMessaging.onBackgroundMessage(parseFirebaseBackgroundHandler);

      await _local.initialize(
        const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        ),
      );

      const channel = AndroidNotificationChannel(
        'parse_notifications',
        'اعلان‌های پلاریس',
        description: 'یادآوری آزمون‌ها، تمرین‌ها و نتایج آموزشی',
        importance: Importance.high,
      );
      await _local
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(channel);

      FirebaseMessaging.onMessage.listen((message) {
        _showForeground(message);
        ParseNotificationState.refresh();
      });
      FirebaseMessaging.instance.onTokenRefresh.listen(_registerToken);

      _ready = true;
      debugPrint('Parse FCM initialized for project: ${Firebase.app().options.projectId}');
    } catch (error, stackTrace) {
      _initializing = null;
      debugPrint('Parse FCM initialization failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  static Future<void> _showForeground(RemoteMessage message) async {
    final title = message.notification?.title ?? message.data['title']?.toString();
    final body = message.notification?.body ?? message.data['body']?.toString();
    if (title == null || title.isEmpty || body == null || body.isEmpty) return;

    await _local.show(
      message.hashCode,
      title,
      body,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'parse_notifications',
          'اعلان‌های پلاریس',
          channelDescription: 'یادآوری آزمون‌ها، تمرین‌ها و نتایج آموزشی',
          importance: Importance.high,
          priority: Priority.high,
          playSound: true,
        ),
      ),
    );
  }

  /// Call only after a successful login/session restore, so the registration
  /// request always carries the user's current Bearer token.
  static Future<void> syncToken({bool requestPermission = true}) async {
    if (kIsWeb || !_ready || !await ParseApi.hasAuthToken()) return;

    try {
      if (requestPermission) {
        final settings = await FirebaseMessaging.instance.requestPermission(
          alert: true,
          badge: true,
          sound: true,
          provisional: false,
        );
        debugPrint('Parse notification permission: ${settings.authorizationStatus.name}');
      }

      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && token.isNotEmpty) {
        await _registerToken(token);
      } else {
        debugPrint('Parse FCM: getToken returned an empty token.');
      }
    } catch (error, stackTrace) {
      debugPrint('Parse FCM token sync failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  static Future<void> unregisterToken() async {
    if (!_ready || kIsWeb || !await ParseApi.hasAuthToken()) return;
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && token.isNotEmpty) {
        await ParseApi.request('DELETE', 'student/push-token', data: {'token': token});
      }
    } catch (error) {
      debugPrint('Parse FCM token unregister failed: $error');
    }
  }

  static Future<void> _registerToken(String token) async {
    if (kIsWeb || token.isEmpty || !await ParseApi.hasAuthToken()) return;
    try {
      await ParseApi.post('student/push-token', {
        'token': token,
        'platform': defaultTargetPlatform.name,
      });
      debugPrint('Parse FCM token registered with API.');
    } catch (error) {
      debugPrint('Parse FCM token registration deferred: $error');
    }
  }
}
