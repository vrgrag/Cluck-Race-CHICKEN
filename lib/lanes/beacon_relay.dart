import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'locker.dart';
import 'masked_client.dart';

// FCM channel constants — the id here MUST match the value referenced by
// the `default_notification_channel_id` meta-data in AndroidManifest.xml.
// The small icon points at res/drawable/ic_notification.xml (a flame
// vector; see .cursor/rules/gray_part_pitfalls.md §15).
const String kBeaconChannelId = 'coop_dispatch';
const String kBeaconChannelName = 'Cluck Race Updates';
// flutter_local_notifications takes a bare drawable resource NAME here,
// NOT the full "@drawable/..." path — the prefix causes initialization
// to throw and the FCM token is never fetched.
const String _smallIconRes = 'ic_notification';

@pragma('vm:entry-point')
Future<void> _backgroundSink(RemoteMessage message) async {
  // Background renders come from the OS; the tap payload is picked up on
  // resume (warm) or on next boot (cold) — nothing to do here.
}

class BeaconRelay {
  BeaconRelay(this._locker);

  final Locker _locker;
  final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();
  FirebaseMessaging? _fm;
  String? _token;
  bool _lit = false;

  /// Warm push → straight into the WebView.
  void Function(String link)? onTarget;

  /// Fired when FCM rotates the token → re-post the gate body.
  void Function(String token)? onTokenTurned;

  String? get token => _token;

  Future<void> kindle() async {
    if (_lit) return;
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      _fm = FirebaseMessaging.instance;
      FirebaseMessaging.onBackgroundMessage(_backgroundSink);

      await _wireLocal();

      _token = await _fm!.getToken();
      _fm!.onTokenRefresh.listen((String t) {
        _token = t;
        onTokenTurned?.call(t);
      });

      FirebaseMessaging.onMessage.listen(_receiveForeground);
      FirebaseMessaging.onMessageOpenedApp.listen(_receiveWarmTap);

      final RemoteMessage? boot = await _fm!.getInitialMessage();
      if (boot != null) _receiveColdTap(boot);

      _lit = true;
    } catch (_) {
      // Firebase not yet configured — the shell keeps running, push
      // stays dormant until google-services.json + credentials land.
    }
  }

  Future<void> _wireLocal() async {
    const AndroidInitializationSettings android =
        AndroidInitializationSettings(_smallIconRes);
    const DarwinInitializationSettings ios = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    await _local.initialize(
      InitializationSettings(android: android, iOS: ios),
      onDidReceiveNotificationResponse: (NotificationResponse r) {
        final String? payload = r.payload;
        if (payload == null || payload.isEmpty) return;
        try {
          final Map<String, dynamic> data =
              jsonDecode(payload) as Map<String, dynamic>;
          final String? link = data['url'] as String?;
          if (link != null && link.isNotEmpty) onTarget?.call(link);
        } catch (_) {}
      },
    );

    if (Platform.isAndroid) {
      final AndroidFlutterLocalNotificationsPlugin? plug =
          _local.resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      await plug?.createNotificationChannel(
        const AndroidNotificationChannel(
          kBeaconChannelId,
          kBeaconChannelName,
          description: 'Cluck Race announcements and offers',
          importance: Importance.high,
        ),
      );
    }
  }

  /// System permission dialog. Records an OS-denied flag so the invite
  /// screen doesn't loop after the user's one allowed prompt.
  Future<bool> askPermission() async {
    if (_fm == null) return false;
    final NotificationSettings settings = await _fm!.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    final AuthorizationStatus status = settings.authorizationStatus;
    final bool granted = status == AuthorizationStatus.authorized ||
        status == AuthorizationStatus.provisional;

    await _locker.markNudgeGranted(granted);
    if (status == AuthorizationStatus.denied) {
      await _locker.markNudgeHaltedByOs();
    }
    return granted;
  }

  Future<void> _receiveForeground(RemoteMessage message) async {
    final RemoteNotification? n = message.notification;
    if (n == null || !Platform.isAndroid) return;

    AndroidNotificationDetails? details;
    final String? imageUrl = n.android?.imageUrl;
    if (imageUrl != null && imageUrl.isNotEmpty) {
      final Uint8List? bytes = await _grabImage(imageUrl);
      if (bytes != null) {
        details = AndroidNotificationDetails(
          kBeaconChannelId,
          kBeaconChannelName,
          importance: Importance.high,
          priority: Priority.high,
          icon: _smallIconRes,
          styleInformation: BigPictureStyleInformation(
            ByteArrayAndroidBitmap(bytes),
            largeIcon:
                const DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
          ),
        );
      }
    }

    details ??= const AndroidNotificationDetails(
      kBeaconChannelId,
      kBeaconChannelName,
      importance: Importance.high,
      priority: Priority.high,
      icon: _smallIconRes,
    );

    await _local.show(
      n.hashCode,
      n.title,
      n.body,
      NotificationDetails(android: details),
      payload: message.data.isNotEmpty ? jsonEncode(message.data) : null,
    );
  }

  void _receiveColdTap(RemoteMessage message) {
    final String? link = message.data['url'] as String?;
    if (link != null && link.isNotEmpty) {
      _locker.stashPendingTarget(link);
    }
  }

  void _receiveWarmTap(RemoteMessage message) {
    final String? link = message.data['url'] as String?;
    if (link != null && link.isNotEmpty) {
      onTarget?.call(link);
    }
  }

  Future<Uint8List?> _grabImage(String url) async {
    try {
      final res = await coopHttp
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) return res.bodyBytes;
    } catch (_) {}
    return null;
  }
}
