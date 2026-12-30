import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'reminder_planner.dart';

typedef NotificationRouteCallback = void Function(String route);

/// Wraps [FlutterLocalNotificationsPlugin] for on-device NextEp release reminders.
class NotificationService {
  NotificationService({FlutterLocalNotificationsPlugin? plugin})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static const String channelId = 'nextep_release_reminders';
  static const String channelName = 'Release Reminders';
  static const String channelDescription =
      'Local reminders for upcoming TV episodes and movie releases in your Watch List.';
  static const int testNotificationId = 999999;

  final FlutterLocalNotificationsPlugin _plugin;
  NotificationRouteCallback? _onRouteSelected;
  String? _pendingInitialRoute;
  bool _initialized = false;
  bool _tzInitialized = false;

  bool get _isSupportedPlatform {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  /// Initializes timezone data and local notification plugin safely.
  Future<void> initialize({NotificationRouteCallback? onRouteSelected}) async {
    _onRouteSelected = onRouteSelected;
    if (!_tzInitialized) {
      tz_data.initializeTimeZones();
      _tzInitialized = true;
    }

    if (!_isSupportedPlatform || _initialized) {
      _flushPendingRoute();
      return;
    }

    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: androidSettings,
          iOS: darwinSettings,
        ),
        onDidReceiveNotificationResponse: (response) {
          final payload = response.payload;
          if (payload != null && payload.isNotEmpty) {
            _handleRoute(payload);
          }
        },
      );

      final launchDetails = await _plugin.getNotificationAppLaunchDetails();
      final launchPayload = launchDetails?.notificationResponse?.payload;
      if ((launchDetails?.didNotificationLaunchApp ?? false) &&
          launchPayload != null &&
          launchPayload.isNotEmpty) {
        _pendingInitialRoute = launchPayload;
      }

      _initialized = true;
      _flushPendingRoute();
    } catch (e) {
      debugPrint('NotificationService.initialize skipped: $e');
    }
  }

  void setRouteHandler(NotificationRouteCallback handler) {
    _onRouteSelected = handler;
    _flushPendingRoute();
  }

  void _handleRoute(String route) {
    final handler = _onRouteSelected;
    if (handler != null) {
      handler(route);
    } else {
      _pendingInitialRoute = route;
    }
  }

  void _flushPendingRoute() {
    final route = _pendingInitialRoute;
    final handler = _onRouteSelected;
    if (route != null && handler != null) {
      _pendingInitialRoute = null;
      handler(route);
    }
  }

  /// Requests OS notification permission (Android 13+ & iOS).
  Future<bool> requestPermissions() async {
    if (!_isSupportedPlatform) return true;
    if (!_initialized) await initialize();

    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        final android = _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
        final granted = await android?.requestNotificationsPermission();
        return granted ?? true;
      }

      if (defaultTargetPlatform == TargetPlatform.iOS) {
        final ios = _plugin.resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>();
        final granted = await ios?.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
        return granted ?? false;
      }
    } catch (e) {
      debugPrint('NotificationService.requestPermissions failed: $e');
    }
    return false;
  }

  /// Replaces all currently scheduled local reminders with [reminders].
  Future<void> syncReminders(List<ScheduledReminder> reminders) async {
    if (!_isSupportedPlatform) return;
    if (!_initialized) await initialize();
    if (!_initialized) return;

    try {
      await _plugin.cancelAll();
      if (reminders.isEmpty) return;

      final details = _notificationDetails();
      for (final item in reminders) {
        final utc = item.scheduledAt.toUtc();
        final tzDate = tz.TZDateTime.utc(
          utc.year,
          utc.month,
          utc.day,
          utc.hour,
          utc.minute,
          utc.second,
        );

        await _plugin.zonedSchedule(
          id: item.id,
          title: item.title,
          body: item.body,
          scheduledDate: tzDate,
          notificationDetails: details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          payload: item.payloadRoute,
        );
      }
    } catch (e) {
      debugPrint('NotificationService.syncReminders failed: $e');
    }
  }

  /// Sends an immediate sample notification reflecting active reminder types.
  Future<void> sendTestNotification({
    String? customTitle,
    String? customBody,
  }) async {
    if (!_isSupportedPlatform) return;
    if (!_initialized) await initialize();
    if (!_initialized) return;

    await _plugin.show(
      id: testNotificationId,
      title: customTitle ?? 'NextEp Release Reminders Active',
      body: customBody ??
          'You will be notified for the reminder types you enabled on this device.',
      notificationDetails: _notificationDetails(),
    );
  }

  NotificationDetails _notificationDetails() {
    return const NotificationDetails(
      android: AndroidNotificationDetails(
        channelId,
        channelName,
        channelDescription: channelDescription,
        importance: Importance.high,
        priority: Priority.defaultPriority,
        icon: '@mipmap/ic_launcher',
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      ),
    );
  }
}
