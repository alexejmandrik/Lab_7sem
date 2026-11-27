import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Обработчик фоновых push-уведомлений. ВАЖНО: это должна быть
/// top-level (или static) функция — такое требование у firebase_messaging,
/// так как она выполняется в отдельном фоновом изоляте Dart.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // Когда приложение свёрнуто или закрыто, системный трей на Android
  // показывает push сам — здесь достаточно просто залогировать получение.
  debugPrint('FCM (background): ${message.messageId} ${message.notification?.title}');
}

/// Сервис Firebase Cloud Messaging: запрашивает разрешение, получает
/// токен устройства (его нужно скопировать в консоль Firebase ->
/// Cloud Messaging -> "Отправить тестовое сообщение", чтобы прислать
/// push на конкретный физический телефон) и показывает уведомление
/// в системном трее, когда приложение открыто (foreground), через
/// flutter_local_notifications — Android не показывает foreground-push
/// в трее сам по себе.
class MessagingService {
  MessagingService({FirebaseMessaging? messaging})
      : _messaging = messaging ?? FirebaseMessaging.instance;

  final FirebaseMessaging _messaging;
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  static const _channel = AndroidNotificationChannel(
    'high_importance_channel',
    'Важные уведомления',
    description: 'Канал для push-уведомлений приложения',
    importance: Importance.high,
  );

  Future<String?> init() async {
    await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    await _localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(_channel);

    await _localNotifications.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
    );

    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    FirebaseMessaging.onMessage.listen((message) {
      final notification = message.notification;
      if (notification == null) return;

      _localNotifications.show(
        notification.hashCode,
        notification.title,
        notification.body,
        NotificationDetails(
          android: AndroidNotificationDetails(
            _channel.id,
            _channel.name,
            channelDescription: _channel.description,
            importance: Importance.high,
            priority: Priority.high,
            icon: '@mipmap/ic_launcher',
          ),
        ),
      );
    });

    // Токен нужно показать на экране профиля и вручную вставить в
    // Firebase Console -> Engage -> Messaging -> «Отправить тестовое
    // сообщение», чтобы продемонстрировать push на реальном телефоне.
    return _messaging.getToken();
  }

  Stream<String> get onTokenRefresh => _messaging.onTokenRefresh;
}
