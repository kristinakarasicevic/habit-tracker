import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class AppNotificationService {
  AppNotificationService._();

  static final AppNotificationService instance = AppNotificationService._();

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>?
  _notificationSubscription;
  StreamSubscription<String>? _tokenRefreshSubscription;
  bool _initialized = false;
  bool _seededSnapshot = false;
  String? _activeUserId;

  Future<void> initialize() async {
    if (_initialized) return;

    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    const settings = InitializationSettings(android: androidSettings);
    await _localNotifications.initialize(settings);

    await _localNotifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(
          const AndroidNotificationChannel(
            'habit_tracker_notifications',
            'Habit Tracker Notifications',
            description: 'Friend requests and habit activity updates.',
            importance: Importance.high,
          ),
        );

    await _messaging.requestPermission(alert: true, badge: true, sound: true);
    _initialized = true;
  }

  Future<void> bindToUser(String? userId) async {
    await initialize();

    await _notificationSubscription?.cancel();
    await _tokenRefreshSubscription?.cancel();
    _notificationSubscription = null;
    _tokenRefreshSubscription = null;
    _activeUserId = userId;
    _seededSnapshot = false;

    if (userId == null) return;

    await _saveToken(userId);
    _tokenRefreshSubscription = _messaging.onTokenRefresh.listen(
      (token) => _firestore.collection('Users').doc(userId).set({
        'fcmToken': token,
      }, SetOptions(merge: true)),
    );

    _notificationSubscription = _firestore
        .collection('Notifications')
        .where('targetUserId', isEqualTo: userId)
        .snapshots()
        .listen((snapshot) async {
          if (!_seededSnapshot) {
            _seededSnapshot = true;
            return;
          }

          for (final change in snapshot.docChanges) {
            if (change.type != DocumentChangeType.added) continue;
            final data = change.doc.data();
            if (data == null) continue;
            if (data['read'] == true) continue;

            final title = (data['title'] as String?)?.trim();
            final body = (data['body'] as String?)?.trim();
            await _showLocalNotification(
              id: change.doc.id.hashCode,
              title: title?.isNotEmpty == true ? title! : 'Habit Tracker',
              body: body?.isNotEmpty == true
                  ? body!
                  : 'You have a new notification.',
            );
          }
        });
  }

  Future<void> dispose() async {
    await _notificationSubscription?.cancel();
    await _tokenRefreshSubscription?.cancel();
    _notificationSubscription = null;
    _tokenRefreshSubscription = null;
    _activeUserId = null;
  }

  //?? nemam pojma sta je ovo
  Future<void> _saveToken(String userId) async {
    final token = await _messaging.getToken();
    if (token == null || userId != _activeUserId && _activeUserId != null) {
      return;
    }

    await _firestore.collection('Users').doc(userId).set({
      'fcmToken': token,
    }, SetOptions(merge: true));
  }

  Future<void> _showLocalNotification({
    required int id,
    required String title,
    required String body,
  }) async {
    await _localNotifications.show(
      id,
      title,
      body,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'habit_tracker_notifications',
          'Habit Tracker Notifications',
          channelDescription: 'Friend requests and habit activity updates.',
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
    );
  }
}
