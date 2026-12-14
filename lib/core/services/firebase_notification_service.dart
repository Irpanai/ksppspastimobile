import 'dart:convert';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../features/gadai/screens/gadai_screen.dart';
import '../../features/history/screens/transaction_history_screen.dart';
import '../../features/notification/screens/notification_screen.dart';
import '../../features/payment/screens/top_up_screen.dart';
import '../../features/promo/screens/promo_screen.dart';
import '../../features/sijaka/screens/sijaka_portfolio_screen.dart';
import '../constants/api_constants.dart';
import '../network/api_client.dart';
import 'storage_service.dart';

/// Top-level handler untuk notifikasi Firebase saat aplikasi di background/terminated.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
  } catch (e) {
    if (kDebugMode) {
      debugPrint('[FCM Background] Init skipped: $e');
    }
  }
}

/// Service terpusat untuk Firebase Cloud Messaging (FCM) & Local Notifications.
/// Mendukung notifikasi Info & Promo Koperasi, Tunggakan Simpanan Wajib,
/// Transaksi Pembayaran, Simpanan Pokok, Deposito SIJAKA, dan Keamanan/Akun.
class FirebaseNotificationService {
  FirebaseNotificationService._();

  static final FirebaseNotificationService instance =
      FirebaseNotificationService._();

  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();

  static const String channelPromoId = 'koperasi_promo_channel';
  static const String channelTunggakanId = 'koperasi_tunggakan_channel';
  static const String channelTransaksiId = 'koperasi_transaksi_channel';
  static const String channelGeneralId = 'koperasi_general_channel';

  static const String topicAllMembers = 'all_members';
  static const String topicPromoKoperasi = 'promo_koperasi';

  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  bool _isInitialized = false;
  bool get isInitialized => _isInitialized;

  String? _currentToken;
  String? get currentToken => _currentToken;

  VoidCallback? _onForegroundNotification;

  /// Inisialisasi Firebase, Local Notification Channels, Permission, dan Listener FCM.
  Future<void> init({VoidCallback? onForegroundNotification}) async {
    _onForegroundNotification = onForegroundNotification;
    if (_isInitialized || kIsWeb) return;

    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint(
          '[FirebaseNotificationService] Firebase belum terkonfigurasi '
          '(pastikan google-services.json / GoogleService-Info.plist sudah dipasang): $e',
        );
      }
      return;
    }

    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    await _initLocalNotifications();
    await _requestPermissions();

    // Foreground presentation options (khusus iOS)
    await FirebaseMessaging.instance
        .setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );

    // Subscribe topic broadcast default (Info & Promo Koperasi + pengumuman umum)
    await subscribeDefaultTopics();

    // Dengarkan token FCM (awal & refresh) dari Firebase Messaging
    FirebaseMessaging.instance.onRegistered.listen((newToken) {
      _currentToken = newToken;
      if (kDebugMode) {
        debugPrint('[FirebaseNotificationService] FCM Token: $newToken');
      }
      _sendTokenToBackend(newToken);
    });

    // Daftarkan perangkat untuk mendapatkan FCM token
    await syncTokenToServer();

    // Notifikasi masuk saat aplikasi sedang terbuka (foreground)
    FirebaseMessaging.onMessage.listen(_handleForegroundMessage);

    // User mengetuk notifikasi saat aplikasi di background
    FirebaseMessaging.onMessageOpenedApp.listen((message) {
      _handleNotificationNavigation(message.data);
    });

    // User membuka aplikasi dari notifikasi saat aplikasi dalam kondisi terminated
    final initialMessage = await FirebaseMessaging.instance.getInitialMessage();
    if (initialMessage != null) {
      Future.delayed(const Duration(milliseconds: 600), () {
        _handleNotificationNavigation(initialMessage.data);
      });
    }

    _isInitialized = true;
    if (kDebugMode) {
      debugPrint('[FirebaseNotificationService] Berhasil diinisialisasi.');
    }
  }

  Future<void> _initLocalNotifications() async {
    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _localNotifications.initialize(
      settings: initSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        if (response.payload != null && response.payload!.isNotEmpty) {
          try {
            final data = jsonDecode(response.payload!) as Map<String, dynamic>;
            _handleNotificationNavigation(data);
          } catch (_) {
            _handleNotificationNavigation({});
          }
        }
      },
    );

    if (Platform.isAndroid) {
      final androidPlugin =
          _localNotifications.resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      if (androidPlugin != null) {
        for (final channel in _androidChannels) {
          await androidPlugin.createNotificationChannel(channel);
        }
      }
    }
  }

  List<AndroidNotificationChannel> get _androidChannels => const [
        AndroidNotificationChannel(
          channelTunggakanId,
          'Tunggakan Simpanan Wajib',
          description:
              'Pengingat dan peringatan tunggakan Simpanan Wajib anggota.',
          importance: Importance.max,
          playSound: true,
          enableVibration: true,
        ),
        AndroidNotificationChannel(
          channelPromoId,
          'Info & Promo Koperasi',
          description: 'Informasi terbaru, pengumuman, dan promo KSPPS.',
          importance: Importance.high,
          playSound: true,
        ),
        AndroidNotificationChannel(
          channelTransaksiId,
          'Transaksi & Simpanan',
          description:
              'Notifikasi pembayaran, Simpanan Pokok, dan Deposito SIJAKA.',
          importance: Importance.high,
          playSound: true,
        ),
        AndroidNotificationChannel(
          channelGeneralId,
          'Notifikasi Umum & Keamanan',
          description: 'Aktivasi akun, keamanan PIN/password, dan sistem.',
          importance: Importance.defaultImportance,
        ),
      ];

  Future<void> _requestPermissions() async {
    final messaging = FirebaseMessaging.instance;
    final settings = await messaging.requestPermission(
      alert: true,
      announcement: false,
      badge: true,
      carPlay: false,
      criticalAlert: false,
      provisional: false,
      sound: true,
    );

    if (Platform.isAndroid) {
      final androidPlugin =
          _localNotifications.resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      await androidPlugin?.requestNotificationsPermission();
    }

    if (kDebugMode) {
      debugPrint(
        '[FirebaseNotificationService] Permission status: ${settings.authorizationStatus}',
      );
    }
  }

  /// Subscribe ke topic broadcast default koperasi.
  Future<void> subscribeDefaultTopics() async {
    try {
      await FirebaseMessaging.instance.subscribeToTopic(topicAllMembers);
      await FirebaseMessaging.instance.subscribeToTopic(topicPromoKoperasi);
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[FirebaseNotificationService] Gagal subscribe topic: $e');
      }
    }
  }

  /// Subscribe ke topic kustom (misal per cabang: `cabang_1`).
  Future<void> subscribeToTopic(String topic) async {
    if (!_isInitialized) return;
    try {
      await FirebaseMessaging.instance.subscribeToTopic(topic);
    } catch (_) {}
  }

  /// Unsubscribe dari topic kustom.
  Future<void> unsubscribeFromTopic(String topic) async {
    if (!_isInitialized) return;
    try {
      await FirebaseMessaging.instance.unsubscribeFromTopic(topic);
    } catch (_) {}
  }

  /// Ambil FCM token perangkat dan kirim ke backend jika user sudah terautentikasi.
  Future<void> syncTokenToServer() async {
    if (kIsWeb) return;
    try {
      if (Firebase.apps.isEmpty) return;
      if (_currentToken == null || _currentToken!.isEmpty) {
        // ignore: deprecated_member_use
        final token = await FirebaseMessaging.instance.getToken();
        if (token != null && token.isNotEmpty) {
          _currentToken = token;
        } else {
          await FirebaseMessaging.instance.register();
        }
      }

      if (_currentToken != null && _currentToken!.isNotEmpty) {
        if (kDebugMode) {
          debugPrint('[FirebaseNotificationService] FCM Token: $_currentToken');
        }
        await _sendTokenToBackend(_currentToken!);
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[FirebaseNotificationService] Gagal ambil FCM token: $e');
      }
    }
  }

  Future<void> _sendTokenToBackend(String fcmToken) async {
    final authToken = await StorageService.getToken();
    if (authToken == null || authToken.isEmpty) return;

    try {
      await ApiClient.post<dynamic>(
        ApiConstants.memberFcmToken,
        body: {
          'fcm_token': fcmToken,
          'platform': Platform.isAndroid ? 'android' : 'ios',
        },
      );
    } catch (e) {
      // Jangan mengganggu flow login/startup jika endpoint backend belum siap
      if (kDebugMode) {
        debugPrint(
          '[FirebaseNotificationService] Sinkronisasi token ke server dilewati: $e',
        );
      }
    }
  }

  /// Hapus FCM token dari backend saat user logout agar tidak menerima notifikasi privat.
  Future<void> removeTokenFromServer() async {
    if (!_isInitialized || _currentToken == null || _currentToken!.isEmpty) {
      return;
    }
    try {
      await ApiClient.post<dynamic>(
        ApiConstants.memberFcmTokenDelete,
        body: {'fcm_token': _currentToken},
      );
    } catch (_) {}
  }

  void _handleForegroundMessage(RemoteMessage message) {
    final notification = message.notification;
    final data = message.data;

    final title = notification?.title ?? data['title']?.toString() ?? 'Si Hijau KSPPS';
    final body = notification?.body ?? data['message']?.toString() ?? '';
    final type = data['type']?.toString() ?? 'system';

    if (body.isNotEmpty || title.isNotEmpty) {
      _showLocalNotification(
        id: message.messageId?.hashCode ??
            DateTime.now().millisecondsSinceEpoch.remainder(100000),
        title: title,
        body: body,
        type: type,
        payload: jsonEncode(data),
      );
    }

    _onForegroundNotification?.call();
  }

  Future<void> _showLocalNotification({
    required int id,
    required String title,
    required String body,
    required String type,
    String? payload,
  }) async {
    final channel = _resolveChannel(type);

    final androidDetails = AndroidNotificationDetails(
      channel.id,
      channel.name,
      channelDescription: channel.description,
      importance: channel.importance,
      priority:
          (type == 'tunggakan' || type == 'akad_japo') ? Priority.max : Priority.high,
      icon: '@mipmap/ic_launcher',
      styleInformation: BigTextStyleInformation(body),
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    await _localNotifications.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: NotificationDetails(
        android: androidDetails,
        iOS: iosDetails,
      ),
      payload: payload,
    );
  }

  AndroidNotificationChannel _resolveChannel(String type) {
    switch (type) {
      case 'tunggakan':
      case 'akad_japo':
        return _androidChannels[0];
      case 'promo':
        return _androidChannels[1];
      case 'pokok':
      case 'payment':
      case 'sijaka':
        return _androidChannels[2];
      case 'account':
      case 'system':
      default:
        return _androidChannels[3];
    }
  }

  /// Navigasi otomatis saat pengguna mengetuk push notification berdasarkan `type`.
  void _handleNotificationNavigation(Map<String, dynamic> data) {
    final navigator = navigatorKey.currentState;
    if (navigator == null) return;

    final type = data['type']?.toString() ?? '';

    switch (type) {
      case 'promo':
        navigator.push(
          MaterialPageRoute(builder: (_) => const PromoScreen()),
        );
        break;
      case 'pokok':
        navigator.push(
          MaterialPageRoute(
            builder: (_) => const TopUpScreen(initialType: 'pokok'),
          ),
        );
        break;
      case 'payment':
        navigator.push(
          MaterialPageRoute(builder: (_) => const TransactionHistoryScreen()),
        );
        break;
      case 'sijaka':
        navigator.push(
          MaterialPageRoute(builder: (_) => const SijakaPortfolioScreen()),
        );
        break;
      case 'akad_japo':
        navigator.push(
          MaterialPageRoute(
            builder: (_) => const GadaiScreen(showBackButton: true),
          ),
        );
        break;
      case 'tunggakan':
      case 'account':
      case 'system':
      default:
        navigator.push(
          MaterialPageRoute(builder: (_) => const NotificationScreen()),
        );
        break;
    }
  }
}
