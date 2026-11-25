import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../firebase_options.dart';
import 'logger.dart';

/// Inicializa Firebase y App Check antes de cualquier llamada a Auth o
/// Firestore (OWASP M7).
///
/// - Debug: proveedor de depuración. El token se imprime en logcat la primera
///   vez y se registra a mano en la consola de Firebase.
/// - Release: Play Integrity. La app se distribuye como APK fuera de Google
///   Play, así que en la consola se desactiva el requisito de "reconocida por
///   Play" y se valida la integridad del dispositivo.
Future<void> inicializarFirebase() async {
  if (Firebase.apps.isEmpty) {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  }
  await FirebaseAppCheck.instance.activate(
    providerAndroid: kDebugMode
        ? const AndroidDebugProvider()
        : const AndroidPlayIntegrityProvider(),
  );
  await FirebaseAppCheck.instance.setTokenAutoRefreshEnabled(true);
  // Correos de verificación y recuperación en español (Latinoamérica).
  await FirebaseAuth.instance.setLanguageCode('es-419');
  logDebug('Firebase y App Check inicializados');
}
