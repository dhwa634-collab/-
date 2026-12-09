import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import 'notification_messages.dart';
import 'package:third_intermediate_iraq/academic_stages.dart';
import 'package:third_intermediate_iraq/student_tools.dart' show ExamDates;

/// تذكيرات محلية فقط؛ لا ترسل بيانات الطالب إلى أي خادم.
class StudyNotificationService {
  StudyNotificationService._();
  static final StudyNotificationService instance = StudyNotificationService._();
  static const _recentMessagesKey = 'smart_study_reminders_recent_messages_v1';
  static const _lastOpenedKey = 'smart_study_reminders_last_opened_v1';
  static const int _firstNotificationId = 4100;
  static const int _testNotificationId = 4199;
  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  bool _initialized = false;
  bool _permissionGranted = false;
  void Function(String?)? _onNotificationTapCallback;
  String? _initialNotificationPayload;
  set onNotificationTap(void Function(String?)? callback) {
    _onNotificationTapCallback = callback;
    final payload = _initialNotificationPayload;
    if (callback != null && payload != null) {
      _initialNotificationPayload = null;
      callback(payload);
    }
  }

  Future<void> initialize() async {
    if (_initialized) return;
    try {
      tz_data.initializeTimeZones();
      tz.setLocalLocation(tz.getLocation('Asia/Baghdad'));
      const settings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(),
      );
      await _plugin.initialize(settings,
        onDidReceiveNotificationResponse: _onNotificationTap);
      final launchDetails = await _plugin.getNotificationAppLaunchDetails();
      if (launchDetails?.didNotificationLaunchApp == true) {
        _initialNotificationPayload = launchDetails?.notificationResponse?.payload;
      }
      _initialized = true;
    } catch (error) {
      debugPrint('Study notifications initialization failed: $error');
    }
  }

  void _onNotificationTap(NotificationResponse response) {
    _onNotificationTapCallback?.call(response.payload);
  }

  /// إشعار محلي لحدث وصل عبر Supabase Realtime أثناء بقاء التطبيق قيد التشغيل.
  /// هذا لا يُعدّ Push عن بُعد ولا يعمل بعد إنهاء عملية التطبيق.
  Future<void> showRealtimeNotification({
    required int id,
    required String title,
    required String body,
    required String payload,
  }) async {
    if (!_initialized) await initialize();
    if (!_initialized) return;
    try {
      await _plugin.show(
        id, title, body,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'app_live_updates',
            'الرسائل والأخبار',
            channelDescription: 'تنبيهات الرسائل الخاصة والأخبار الجديدة',
            importance: Importance.high,
            priority: Priority.high,
            category: AndroidNotificationCategory.message,
            playSound: true,
            enableVibration: true,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        payload: payload,
      );
    } catch (error) {
      debugPrint('Realtime local notification failed: $error');
    }
  }

  Future<bool> requestPermission() async {
    if (!_initialized) await initialize();
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
      bool granted;
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        granted = await ios?.requestPermissions(
              alert: true, badge: true, sound: true) ??
            false;
      } else if (defaultTargetPlatform == TargetPlatform.android) {
        granted = await android?.requestNotificationsPermission() ?? true;
      } else {
        granted = false;
      }
      _permissionGranted = granted;
      return granted;
    } catch (error) {
      debugPrint('Notification permission request failed: $error');
      return false;
    }
  }

  Future<void> setEnabled(bool value) async {
    if (!value) {
      await cancelAll();
      return;
    }
    await requestPermission();
    await rescheduleFromNow();
  }

  Future<void> _cancelScheduledReminders() async {
    try {
      for (var i = 0; i < 5; i++) {
        await _plugin.cancel(_firstNotificationId + i);
      }
    } catch (error) {
      debugPrint('Cancel scheduled reminders failed: $error');
    }
  }

  Future<void> cancelAll() async {
    try { await _plugin.cancelAll(); }
    catch (error) { debugPrint('Cancel notifications failed: $error'); }
  }

  /// عند عودة الطالب للتطبيق نلغي كل المواعيد حتى لا تصله تذكيرات وهو يستخدمه.
  Future<void> onAppResumed() async {
    if (!_initialized) await initialize();
    if (!_initialized) return;
    // Android 13+ يعرض إذن النظام مباشرةً دون نافذة إعدادات داخل التطبيق.
    final granted = await requestPermission();
    _permissionGranted = granted;
    if (!granted) {
      await _cancelScheduledReminders();
      return;
    }
    await rescheduleFromNow();
  }

  /// إعادة ضبط دورة الغياب عند انتقال التطبيق إلى الخلفية.
  Future<void> onAppPaused() => rescheduleFromNow();

  int? get _daysUntilNextExam {
    final today = DateTime.now();
    final start = DateTime(today.year, today.month, today.day);
    final dates = <DateTime?>[ExamDates.preparatory, ExamDates.ministerial]
        .whereType<DateTime>()
        .map((date) => DateTime(date.year, date.month, date.day))
        .where((date) => !date.isBefore(start))
        .toList()..sort();
    return dates.isEmpty ? null : dates.first.difference(start).inDays;
  }

  String _renderText(String template) => template
      .replaceAll('{days}', _daysUntilNextExam?.toString() ?? 'لم يُعلن موعده بعد')
      .replaceAll('{stage}', AcademicStageController.current.value.label);

  Future<void> rescheduleFromNow() async {
    if (!_initialized) await initialize();
    if (!_initialized || !_permissionGranted) return;
    try {
      await _cancelScheduledReminders();
      await AcademicStageController.load();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_lastOpenedKey, DateTime.now().toIso8601String());
      final recent = (prefs.getStringList(_recentMessagesKey) ?? const <String>[])
          .map(int.tryParse).whereType<int>().toSet();
      var indices = List<int>.generate(studyReminderMessages.length, (i) => i)
          .where((index) => !recent.contains(index)).toList();
      if (indices.length < 4) {
        indices = List<int>.generate(studyReminderMessages.length, (i) => i);
      }
      indices.shuffle(Random());
      const intervals = <Duration>[Duration(hours: 12), Duration(hours: 24), Duration(hours: 48), Duration(days: 4), Duration(days: 7)];
      for (var i = 0; i < intervals.length; i++) {
        final messageIndex = indices[i];
        final message = studyReminderMessages[messageIndex];
        final scheduled = _nextAllowedTime(tz.TZDateTime.now(tz.local).add(intervals[i]));
        await _plugin.zonedSchedule(
          _firstNotificationId + i, _renderText(message.title), _renderText(message.body), scheduled,
          const NotificationDetails(
            android: AndroidNotificationDetails(
              'study_retention_reminders', 'تذكيرات السچ والدراسة',
              channelDescription: 'تذكيرات دراسية محلية خفيفة عند الغياب عن التطبيق',
              importance: Importance.defaultImportance,
              priority: Priority.defaultPriority,
              category: AndroidNotificationCategory.reminder,
              playSound: true, enableVibration: true,
            ),
            iOS: DarwinNotificationDetails(),
          ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          payload: 'study-reminder',
        );
      }
      await prefs.setStringList(_recentMessagesKey,
          indices.take(intervals.length).map((index) => index.toString()).toList());
    } catch (error) {
      debugPrint('Scheduling study reminders failed: $error');
    }
  }

  tz.TZDateTime _nextAllowedTime(tz.TZDateTime candidate) {
    final minutes = candidate.hour * 60 + candidate.minute;
    // نافذة هدوء الليل: لا نرسل قبل 08:30 أو بعد 21:30 بتوقيت بغداد.
    if (minutes < 510) {
      return tz.TZDateTime(tz.local, candidate.year, candidate.month, candidate.day, 8, 30);
    }
    if (minutes > 1290) {
      final tomorrow = candidate.add(const Duration(days: 1));
      return tz.TZDateTime(tz.local, tomorrow.year, tomorrow.month, tomorrow.day, 8, 30);
    }
    return candidate;
  }

  Future<void> showTestNotification() async {
    if (!_initialized) await initialize();
    if (!_initialized) return;
    await AcademicStageController.load();
    final message = studyReminderMessages[Random().nextInt(studyReminderMessages.length)];
    await _plugin.show(
      _testNotificationId, _renderText(message.title), _renderText(message.body),
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'study_retention_reminders', 'تذكيرات السچ والدراسة',
          channelDescription: 'تذكيرات دراسية محلية خفيفة عند الغياب عن التطبيق',
          importance: Importance.high, priority: Priority.high,
          category: AndroidNotificationCategory.reminder, playSound: true,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      payload: 'study-reminder-test',
    );
  }
}