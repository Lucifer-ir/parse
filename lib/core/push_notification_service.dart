import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'api_client.dart';

@pragma('vm:entry-point')
Future<void> parseFirebaseBackgroundHandler(RemoteMessage message) async {}

class ParsePushService {
  ParsePushService._();

  static final FlutterLocalNotificationsPlugin _local = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  static const _apiKey = String.fromEnvironment('PARSE_FIREBASE_API_KEY');
  static const _appId = String.fromEnvironment('PARSE_FIREBASE_APP_ID');
  static const _senderId = String.fromEnvironment('PARSE_FIREBASE_SENDER_ID');
  static const _projectId = String.fromEnvironment('PARSE_FIREBASE_PROJECT_ID');
  static const _storageBucket = String.fromEnvironment('PARSE_FIREBASE_STORAGE_BUCKET');

  static Future<void> initialize() async {
    if (kIsWeb || _ready) return;
    if (_apiKey.isEmpty || _appId.isEmpty || _senderId.isEmpty || _projectId.isEmpty) {
      debugPrint('Parse FCM: Firebase build-time options are not configured.');
      return;
    }
    try {
      await Firebase.initializeApp(options: FirebaseOptions(
        apiKey: _apiKey,
        appId: _appId,
        messagingSenderId: _senderId,
        projectId: _projectId,
        storageBucket: _storageBucket.isEmpty ? null : _storageBucket,
      ));
      FirebaseMessaging.onBackgroundMessage(parseFirebaseBackgroundHandler);
      await _local.initialize(const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ));
      const channel = AndroidNotificationChannel(
        'parse_notifications',
        'اعلان‌های پارسه',
        description: 'یادآوری آزمون‌ها، تمرین‌ها و نتایج آموزشی',
        importance: Importance.high,
      );
      await _local.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(channel);
      FirebaseMessaging.onMessage.listen(_showForeground);
      FirebaseMessaging.instance.onTokenRefresh.listen(_registerToken);
      _ready = true;
    } catch (error) {
      debugPrint('Parse FCM initialization failed: $error');
    }
  }

  static Future<void> _showForeground(RemoteMessage message) async {
    final title = message.notification?.title ?? message.data['title']?.toString();
    final body = message.notification?.body ?? message.data['body']?.toString();
    if (title == null || body == null) return;
    await _local.show(message.hashCode, title, body, const NotificationDetails(
      android: AndroidNotificationDetails(
        'parse_notifications',
        'اعلان‌های پارسه',
        channelDescription: 'یادآوری آزمون‌ها، تمرین‌ها و نتایج آموزشی',
        importance: Importance.high,
        priority: Priority.high,
      ),
    ));
  }

  static Future<void> syncToken() async {
    if (!_ready || kIsWeb) return;
    try {
      await FirebaseMessaging.instance.requestPermission(alert: true, badge: true, sound: true);
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && token.isNotEmpty) await _registerToken(token);
    } catch (error) {
      debugPrint('Parse FCM token sync failed: $error');
    }
  }

  static Future<void> unregisterToken() async {
    if (!_ready || kIsWeb) return;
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
    try {
      await ParseApi.post('student/push-token', {
        'token': token,
        'platform': defaultTargetPlatform.name,
      });
    } catch (error) {
      debugPrint('Parse FCM token registration deferred: $error');
    }
  }
}
