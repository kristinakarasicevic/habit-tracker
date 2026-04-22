import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

class AppNotificationService {
  AppNotificationService._();

  static final AppNotificationService instance = AppNotificationService._();
  static const int _dailyHabitReminderId = 700;
  static const String _activityChannelId = 'habit_tracker_notifications';
  static const String _reminderChannelId = 'habit_tracker_daily_reminders';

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
    const darwinSettings = DarwinInitializationSettings();
    const settings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
      macOS: darwinSettings,
    );
    await _localNotifications.initialize(settings);

    await _localNotifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(
          const AndroidNotificationChannel(
            _activityChannelId,
            'Habit Tracker Notifications',
            description: 'Friend requests and habit activity updates.',
            importance: Importance.high,
          ),
        );
    await _localNotifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(
          const AndroidNotificationChannel(
            _reminderChannelId,
            'Habit Tracker Reminders',
            description: 'Daily reminders to log completed habits.',
            importance: Importance.defaultImportance,
          ),
        );

    await _messaging.requestPermission(alert: true, badge: true, sound: true);
    await _localNotifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestNotificationsPermission();
    await _localNotifications
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >()
        ?.requestPermissions(alert: true, badge: true, sound: true);
    await _localNotifications
        .resolvePlatformSpecificImplementation<
          MacOSFlutterLocalNotificationsPlugin
        >()
        ?.requestPermissions(alert: true, badge: true, sound: true);
    await _configureLocalTimezone();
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

    await _cancelDailyHabitReminder();

    if (userId == null) return;

    await _saveToken(userId);
    await _scheduleDailyHabitReminder();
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
          _activityChannelId,
          'Habit Tracker Notifications',
          channelDescription: 'Friend requests and habit activity updates.',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
        macOS: DarwinNotificationDetails(),
      ),
    );
  }

  Future<void> _configureLocalTimezone() async {
    tz.initializeTimeZones();
    try {
      final timezoneInfo = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(timezoneInfo.identifier));
    } catch (_) {
      tz.setLocalLocation(tz.getLocation('UTC'));
    }
  }

  Future<void> _scheduleDailyHabitReminder() async {
    final scheduledDate = _nextInstanceOfSevenPm();
    await _localNotifications.zonedSchedule(
      _dailyHabitReminderId,
      'Log today\'s habits',
      'It\'s around 7 PM. Take a moment to mark the habits you completed today.',
      scheduledDate,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          _reminderChannelId,
          'Habit Tracker Reminders',
          channelDescription: 'Daily reminders to log completed habits.',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
        iOS: DarwinNotificationDetails(),
        macOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  Future<void> _cancelDailyHabitReminder() async {
    await _localNotifications.cancel(_dailyHabitReminderId);
  }

  tz.TZDateTime _nextInstanceOfSevenPm() {
    final now = tz.TZDateTime.now(tz.local);
    var scheduledDate = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      19,
    );

    if (!scheduledDate.isAfter(now)) {
      scheduledDate = scheduledDate.add(const Duration(days: 1));
    }

    return scheduledDate;
  }
}
