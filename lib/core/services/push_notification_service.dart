import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Handler de nivel superior obligatorio para FCM en segundo plano y app cerrada.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp();
    debugPrint(
      '[PushNotificationService] Mensaje background/cerrado recibido: ${message.notification?.title ?? message.data['title']}',
    );
  } catch (e) {
    debugPrint('[PushNotificationService] Error en background handler: $e');
  }
}

/// Servicio centralizado de notificaciones push vía Firebase Cloud Messaging (FCM).
///
/// Diseñado con tolerancia a fallos: si `google-services.json` no está presente
/// en el entorno local o si no se cuenta con Google Play Services, no bloquea
/// ni interrumpe la ejecución de la app.
class PushNotificationService {
  static final PushNotificationService instance =
      PushNotificationService._internal();

  PushNotificationService._internal();

  bool _isInitialized = false;
  bool get isInitialized => _isInitialized;

  /// Inicialización resiliente y segura
  Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      if (kIsWeb) return;

      // 1. Inicializar Firebase Core
      await Firebase.initializeApp();

      // 2. Registrar handler de segundo plano para app dormida o cerrada
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

      final messaging = FirebaseMessaging.instance;

      // 3. Configurar presentación visual de notificaciones
      await messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      // 4. Solicitar permisos de notificación (Android 13+ e iOS)
      final settings = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        provisional: false,
      );

      if (settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional) {
        // 5. Obtener token del dispositivo
        final token = await messaging.getToken();
        if (token != null) {
          await registerTokenInSupabase(token);
        }

        // 6. Escuchar renovaciones de token
        messaging.onTokenRefresh.listen((newToken) {
          registerTokenInSupabase(newToken);
        });

        // 7. Escuchar mensajes en primer plano (Foreground)
        FirebaseMessaging.onMessage.listen((RemoteMessage message) {
          debugPrint(
            '[PushNotificationService] Mensaje foreground recibido: ${message.notification?.title}',
          );
        });
      }

      _isInitialized = true;
      debugPrint('[PushNotificationService] Inicializado correctamente con FCM.');
    } catch (e) {
      debugPrint(
        '[PushNotificationService] Firebase no configurado en este dispositivo/entorno ($e). Operando en modo Realtime In-App.',
      );
    }
  }

  /// Registra o actualiza el token en public.user_fcm_tokens
  Future<void> registerTokenInSupabase(String token) async {
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) return;

      final platform = Platform.isAndroid
          ? 'android'
          : Platform.isIOS
              ? 'ios'
              : 'web';

      await Supabase.instance.client.from('user_fcm_tokens').upsert(
        {
          'user_id': user.id,
          'token': token,
          'platform': platform,
          'updated_at': DateTime.now().toIso8601String(),
        },
        onConflict: 'token',
      );
      debugPrint('[PushNotificationService] Token push sincronizado con Supabase.');
    } catch (e) {
      debugPrint('[PushNotificationService] Error al registrar token en Supabase: $e');
    }
  }

  /// Remueve el token al cerrar sesión
  Future<void> unregisterCurrentToken() async {
    try {
      if (!_isInitialized) return;
      final messaging = FirebaseMessaging.instance;
      final token = await messaging.getToken();
      if (token != null) {
        await Supabase.instance.client
            .from('user_fcm_tokens')
            .delete()
            .eq('token', token);
      }
    } catch (e) {
      debugPrint('[PushNotificationService] Error al desregistrar token: $e');
    }
  }
}
