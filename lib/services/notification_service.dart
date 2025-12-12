import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/material.dart';
import 'api_service.dart';

// ✅ Handler pour les messages en arrière-plan (DOIT être top-level)
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  print('📩 Message reçu en arrière-plan: ${message.messageId}');

  final notificationService = NotificationService._();

  if (message.data['type'] == 'incoming_call') {
    await notificationService.showIncomingCallNotification(
      callerId: message.data['callerId'] ?? '',
      callerName: message.data['callerName'] ?? 'Inconnu',
      callerNumber: message.data['callerNumber'] ?? '',
    );
  }
}

class NotificationService {
  static final NotificationService _instance = NotificationService._();
  factory NotificationService() => _instance;
  NotificationService._();

  final FirebaseMessaging _fcm = FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _localNotifications =
  FlutterLocalNotificationsPlugin();

  // Callbacks pour les actions de notification
  Function(String callerId, String callerName, String callerNumber)? onAcceptCall;
  Function(String callerId)? onRejectCall;
  Function(int scheduleId)? onScheduleCreated;
  VoidCallback? onCallEndedFromNotification; // ✅ Callback pour fermer l'écran

  // ✅ Initialisation complète
  Future<void> initialize() async {
    print('🔔 Initialisation NotificationService...');

    // 1. Demander la permission
    final settings = await _fcm.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      criticalAlert: true,
    );

    if (settings.authorizationStatus == AuthorizationStatus.authorized) {
      print('✅ Permission notifications accordée');
    } else {
      print('⚠️ Permission notifications refusée');
      return;
    }

    // 2. Configuration notifications locales
    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    await _localNotifications.initialize(
      const InitializationSettings(
        android: androidSettings,
        iOS: iosSettings,
      ),
      onDidReceiveNotificationResponse: _handleNotificationTap,
    );

    // 3. Créer les canaux de notification
    await _createNotificationChannels();

    // 4. Obtenir et enregistrer le token FCM
    final token = await _fcm.getToken();
    if (token != null) {
      print('📲 FCM Token: ${token.substring(0, 20)}...');
      await _registerFcmToken(token);
    }

    // 5. Écouter les changements de token
    _fcm.onTokenRefresh.listen(_registerFcmToken);

    // 6. Écouter les messages en foreground
    FirebaseMessaging.onMessage.listen(_handleForegroundMessage);

    // 7. Handler pour les messages en arrière-plan
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

    // 8. Gérer les notifications qui ont lancé l'app
    final initialMessage = await _fcm.getInitialMessage();
    if (initialMessage != null) {
      _handleMessageTap(initialMessage);
    }

    // 9. Écouter les taps sur notifications
    FirebaseMessaging.onMessageOpenedApp.listen(_handleMessageTap);

    print('✅ NotificationService initialisé');
  }

  // ✅ Créer les canaux de notification Android
  Future<void> _createNotificationChannels() async {
    // Canal pour les appels entrants
    const callChannel = AndroidNotificationChannel(
      'incoming_calls',
      'Appels entrants',
      description: 'Notifications pour les appels entrants',
      importance: Importance.max,
      playSound: true,
      enableVibration: true,
    );

    // Canal pour les schedules
    const scheduleChannel = AndroidNotificationChannel(
      'schedules',
      'Schedules',
      description: 'Notifications pour les nouveaux horaires',
      importance: Importance.high,
    );

    await _localNotifications
        .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(callChannel);

    await _localNotifications
        .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(scheduleChannel);
  }

  // ✅ Enregistrer le token FCM sur le serveur
  Future<void> _registerFcmToken(String token) async {
    try {
      await ApiService.registerFcmToken(token);
      print('✅ Token FCM enregistré sur le serveur');
    } catch (e) {
      print('❌ Erreur enregistrement token: $e');
    }
  }

  // ✅ Gérer les messages en foreground
  Future<void> _handleForegroundMessage(RemoteMessage message) async {
    print('📩 Message reçu en foreground: ${message.data}');

    if (message.data['type'] == 'incoming_call') {
      await showIncomingCallNotification(
        callerId: message.data['callerId'] ?? '',
        callerName: message.data['callerName'] ?? 'Inconnu',
        callerNumber: message.data['callerNumber'] ?? '',
      );
    } else if (message.data['type'] == 'schedule_created') {
      await showScheduleNotification(
        title: message.data['titre'] ?? 'Nouveau Schedule',
        description: message.data['description'] ?? '',
        dateDebut: message.data['date_debut'] ?? '',
        heureDebut: message.data['heure_debut'] ?? '',
      );
    }
  }

  // ✅ Afficher notification d'appel entrant avec boutons
  Future<void> showIncomingCallNotification({
    required String callerId,
    required String callerName,
    required String callerNumber,
  }) async {
    print('📞 Affichage notification appel: $callerName');

    const androidDetails = AndroidNotificationDetails(
      'incoming_calls',
      'Appels entrants',
      channelDescription: 'Notifications pour les appels entrants',
      importance: Importance.max,
      category: AndroidNotificationCategory.call,
      fullScreenIntent: true,
      ongoing: true,
      autoCancel: false,
      playSound: true,
      enableVibration: true,
      actions: <AndroidNotificationAction>[
        AndroidNotificationAction(
          'accept_call',
          '✅ Accepter',
          showsUserInterface: true,
          cancelNotification: true,
        ),
        AndroidNotificationAction(
          'reject_call',
          '❌ Rejeter',
          showsUserInterface: false,
          cancelNotification: true,
        ),
      ],
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
      categoryIdentifier: 'INCOMING_CALL',
    );

    await _localNotifications.show(
      callerId.hashCode,
      '📞 Appel entrant',
      '$callerName ($callerNumber)',
      const NotificationDetails(android: androidDetails, iOS: iosDetails),
      payload: 'call:$callerId:$callerName:$callerNumber',
    );
  }

  // ✅ Afficher notification pour nouveau schedule
  Future<void> showScheduleNotification({
    required String title,
    required String description,
    required String dateDebut,
    required String heureDebut,
  }) async {
    const androidDetails = AndroidNotificationDetails(
      'schedules',
      'Schedules',
      channelDescription: 'Notifications pour les nouveaux horaires',
      importance: Importance.high,
      icon: '@mipmap/ic_launcher',
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    await _localNotifications.show(
      DateTime.now().millisecondsSinceEpoch ~/ 1000,
      '📅 $title',
      '$dateDebut à $heureDebut${description.isNotEmpty ? ' - $description' : ''}',
      const NotificationDetails(android: androidDetails, iOS: iosDetails),
    );
  }

  // ✅ Gérer le tap sur une notification (callback)
  void _handleNotificationTap(NotificationResponse response) {
    print('👆 Notification tappée: ${response.payload}');

    if (response.payload == null) return;

    // Appel entrant
    if (response.payload!.startsWith('call:')) {
      final parts = response.payload!.split(':');
      if (parts.length >= 4) {
        final callerId = parts[1];
        final callerName = parts[2];
        final callerNumber = parts[3];

        if (response.actionId == 'accept_call') {
          onAcceptCall?.call(callerId, callerName, callerNumber);
        } else if (response.actionId == 'reject_call') {
          onRejectCall?.call(callerId);
          onCallEndedFromNotification?.call(); // ✅ Fermer l'écran
        } else {
          // Tap sur la notification (pas sur les boutons)
          onAcceptCall?.call(callerId, callerName, callerNumber);
        }
      }
    }
  }

  // ✅ Gérer le tap sur message (depuis Firebase)
  void _handleMessageTap(RemoteMessage message) {
    print('👆 Message tappé: ${message.data}');

    if (message.data['type'] == 'incoming_call') {
      onAcceptCall?.call(
        message.data['callerId'] ?? '',
        message.data['callerName'] ?? 'Inconnu',
        message.data['callerNumber'] ?? '',
      );
    } else if (message.data['type'] == 'schedule_created') {
      final scheduleId = int.tryParse(message.data['scheduleId'] ?? '0');
      if (scheduleId != null && scheduleId > 0) {
        onScheduleCreated?.call(scheduleId);
      }
    }
  }

  // Annuler la notification d'appel
  Future<void> cancelCallNotification() async {
    await _localNotifications.cancelAll();
  }
}
