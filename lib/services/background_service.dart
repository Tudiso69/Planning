import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:socket_io_client/socket_io_client.dart' as IO;
import 'api_service.dart';

// Instance de notifications
final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
FlutterLocalNotificationsPlugin();

// ID du canal de notification
const String notificationChannelId = 'schedule_service_channel';
const int serviceNotificationId = 888;
const int scheduleNotificationId = 999;

/// Initialiser et démarrer le service d'arrière-plan
Future<void> initializeBackgroundService() async {
  final service = FlutterBackgroundService();

  // Créer le canal de notification
  const AndroidNotificationChannel channel = AndroidNotificationChannel(
    notificationChannelId,
    'Service DRSP Actif',
    description: 'Maintient la connexion pour recevoir les notifications',
    importance: Importance.low, // Faible importance pour moins déranger
  );

  await flutterLocalNotificationsPlugin
      .resolvePlatformSpecificImplementation<
      AndroidFlutterLocalNotificationsPlugin>()
      ?.createNotificationChannel(channel);

  // Configurer le service
  await service.configure(
    iosConfiguration: IosConfiguration(
      autoStart: true,
      onForeground: onStart,
      onBackground: onIosBackground,
    ),
    androidConfiguration: AndroidConfiguration(
      autoStart: true,
      onStart: onStart,
      isForegroundMode: true, // Mode foreground obligatoire
      autoStartOnBoot: true,  // Redémarre au reboot du téléphone
      initialNotificationTitle: 'Service DRSP',
      initialNotificationContent: 'Initialisation...',
      foregroundServiceNotificationId: serviceNotificationId,
    ),
  );

  // Démarrer le service
  service.startService();
}

/// Point d'entrée iOS (si besoin)
@pragma('vm:entry-point')
Future<bool> onIosBackground(ServiceInstance service) async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  return true;
}

/// Point d'entrée principal du service d'arrière-plan
@pragma('vm:entry-point')
void onStart(ServiceInstance service) async {
  DartPluginRegistrant.ensureInitialized();

  print('🔥 Background Service démarré');

  // Récupérer les infos utilisateur et serveur
  final user = await ApiService.getUser();
  final token = await ApiService.getToken();

  if (user == null || token == null) {
    print('❌ Pas d\'utilisateur connecté, arrêt du service');
    service.stopSelf();
    return;
  }

  // Obtenir l'URL du serveur
  final config = await ApiService.getCurrentServerConfig();
  String ip = config['ip'] ?? "192.168.46.79";
  final port = config['port'] ?? "3000";
  final serverUrl = "http://$ip:$port";

  print('📡 Connexion à: $serverUrl');
  print('👤 User: ${user['id']} - ${user['nom']}');

  // Initialiser Socket.IO
  IO.Socket? socket;

  try {
    socket = IO.io(
      serverUrl,
      IO.OptionBuilder()
          .setTransports(['websocket'])
          .disableAutoConnect()
          .build(),
    );

    // Connexion établie
    socket.onConnect((_) {
      print('✅ Socket connecté en arrière-plan: ${socket!.id}');

      // S'enregistrer auprès du serveur
      socket!.emit('register', {
        'userId': user['id'],
        'token': token,
      });

      // Mettre à jour la notification persistante
      if (service is AndroidServiceInstance) {
        flutterLocalNotificationsPlugin.show(
          serviceNotificationId,
          '🟢 Service DRSP Actif',
          'Connecté - Vous recevrez les notifications',
          const NotificationDetails(
            android: AndroidNotificationDetails(
              notificationChannelId,
              'Service DRSP Actif',
              icon: 'ic_bg_service_small',
              ongoing: true, // Ne peut pas être swipée
              autoCancel: false,
            ),
          ),
        );
      }
    });

    // Déconnexion
    socket.onDisconnect((_) {
      print('📴 Socket déconnecté en arrière-plan');

      // Notification de déconnexion
      if (service is AndroidServiceInstance) {
        flutterLocalNotificationsPlugin.show(
          serviceNotificationId,
          '🔴 Service DRSP',
          'Déconnecté - Tentative de reconnexion...',
          const NotificationDetails(
            android: AndroidNotificationDetails(
              notificationChannelId,
              'Service DRSP Actif',
              icon: 'ic_bg_service_small',
              ongoing: true,
              autoCancel: false,
            ),
          ),
        );
      }
    });

    // 🔔 ÉVÉNEMENT: Nouveau schedule créé
    socket.on('schedule_created', (data) {
      print('📅 BACKGROUND: Nouveau schedule - ${data['titre']}');

      // Afficher notification push
      flutterLocalNotificationsPlugin.show(
        scheduleNotificationId,
        '📅 Nouveau Schedule',
        '${data['titre']} créé par ${data['creatorName']}',
        const NotificationDetails(
          android: AndroidNotificationDetails(
            notificationChannelId,
            'Notifications Schedules',
            importance: Importance.high,
            priority: Priority.high,
            icon: 'ic_bg_service_small',
          ),
        ),
      );
    });

    // 🔔 ÉVÉNEMENT: Schedule modifié (optionnel)
    socket.on('schedule_updated', (data) {
      print('📝 BACKGROUND: Schedule modifié - ${data['titre']}');

      flutterLocalNotificationsPlugin.show(
        scheduleNotificationId + 1,
        '📝 Schedule Modifié',
        '${data['titre']} a été mis à jour',
        const NotificationDetails(
          android: AndroidNotificationDetails(
            notificationChannelId,
            'Notifications Schedules',
            importance: Importance.high,
            priority: Priority.high,
            icon: 'ic_bg_service_small',
          ),
        ),
      );
    });

    // Connecter le socket
    socket.connect();

    // Écouter la commande d'arrêt du service
    service.on('stop').listen((event) {
      print('🛑 Arrêt du service demandé');
      socket?.disconnect();
      socket?.dispose();
      service.stopSelf();
    });

    // Heartbeat pour maintenir le service actif
    Timer.periodic(const Duration(seconds: 30), (timer) async {
      if (service is AndroidServiceInstance) {
        if (await service.isForegroundService()) {
          print('💓 Service actif - ${DateTime.now()}');
        }
      }
    });

  } catch (e) {
    print('❌ Erreur service: $e');
    service.stopSelf();
  }
}

/// Arrêter le service
void stopBackgroundService() {
  final service = FlutterBackgroundService();
  service.invoke("stop");
}
