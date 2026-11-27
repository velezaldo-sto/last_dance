# Last Dance — Revisión de seguridad final

Referencias: **OWASP Mobile Top 10 2024** y **OWASP MASVS v2.1.0**. Al cierre
del proyecto (noviembre de 2026) no existe una versión más nueva de ninguno
de los dos; la novedad de 2026 es la guía de pruebas MASTG v2.0, que no
cambia los controles.

Principio de la app: **la UI oculta, las reglas protegen.** Toda la
autorización está en `docs/firestore.rules`; ocultar un botón nunca es la
medida de seguridad.

---

## Mobile Top 10 2024

| Riesgo | Qué se hizo | Dónde |
|---|---|---|
| **M1** Uso indebido de credenciales | Sin secretos en el código. La API key está restringida en Google Cloud a la app Android `mx.lastdance.app` (SHA-1 de debug y release) y a 5 APIs: Identity Toolkit, Token Service, Cloud Firestore, App Check e Installations. El keystore y `key.properties` están fuera de git. No se guardan contraseñas: los campos no ofrecen sugerencias ni autocorrección. El token de depuración de App Check está solo en la consola de Firebase. | `android/app/build.gradle.kts`, `.gitignore`, `lib/widgets/formulario.dart` |
| **M2** Cadena de suministro | Solo paquetes de publicadores verificados (`firebase.google.com`, `dart.dev`, `fluttercommunity.dev`) más `flutter_localizations` del SDK. Versiones fijas sin `^`, y `pubspec.lock` en el repositorio. Ningún paquete se agregó sin aprobación. | `pubspec.yaml`, `pubspec.lock` |
| **M3** Autenticación/autorización | Correo verificado obligatorio: la app no entra sin verificar y las reglas exigen `email_verified` para crear ligas, unirse y hacer picks. Contraseña de mínimo 8 en la app y en la política de Firebase Auth en modo obligatorio. Protección contra enumeración activada. Mensajes genéricos en login, registro y recuperación. Toda la autorización en las reglas: solo el admin cambia vidas, estado y resultados; los picks se validan con la hora del servidor. | `lib/core/errores.dart`, `lib/features/auth/`, `docs/firestore.rules` |
| **M4** Validación de entradas y salidas | Longitud y formato de nombre, liga, premio, correo y código validados en la app; las reglas repiten nombre y premio con `exactKeys`. Catálogo cerrado de 20 equipos en la app y en `equiposPL()`. Los documentos de Firestore se validan antes de usarse (`Liga.desdeDoc`, etc.). Los nombres de otros usuarios se muestran como texto plano. | `lib/core/validadores.dart`, `lib/data/modelos.dart` |
| **M5** Comunicación insegura | Solo HTTPS (Firebase); `android:usesCleartextTraffic="false"`. | `AndroidManifest.xml` |
| **M6** Privacidad | Solo se recopilan nombre y correo. El correo **no** se copia a Firestore (`users/{uid}` solo tiene `nombre` y `createdAt`). Los picks ajenos solo se ven después del cierre. Los datos de una liga solo los ven sus miembros. | `docs/firestore.rules` |
| **M7** Protección del binario | Release con R8 (`isMinifyEnabled`, `isShrinkResources`) y `--obfuscate --split-debug-info`. App Check con Play Integrity en release y proveedor de depuración solo en debug, configurado para APK fuera de Google Play (integridad del dispositivo). | `lib/core/firebase_init.dart`, `build.gradle.kts` |
| **M8** Mala configuración | `allowBackup="false"` con reglas de respaldo que excluyen todo; `debuggable` falso en release; firma de release propia (Gradle se detiene si falta `key.properties`). Se quitó `GenericIdpActivity`. Solo `MainActivity` es actividad propia exportada. | `AndroidManifest.xml`, `res/xml/` |
| **M9** Almacenamiento inseguro | Nada en `SharedPreferences`. Al cerrar sesión: `terminate()` + `clearPersistence()` del caché de Firestore. Los logs solo salen con `kDebugMode` y nunca incluyen correos ni contraseñas. | `lib/data/auth_repository.dart`, `lib/core/logger.dart` |
| **M10** Criptografía insuficiente | Sin criptografía propia; todo lo delega Firebase. El código de invitación usa `Random.secure()`. | `lib/logic/codigo_invitacion.dart` |

## MASVS v2.1.0

| Categoría | Riesgos | Estado |
|---|---|---|
| MASVS-AUTH | M1, M3 | Cubierto |
| MASVS-NETWORK | M5 | Cubierto |
| MASVS-STORAGE | M9 | Cubierto |
| MASVS-CRYPTO | M10 | Cubierto |
| MASVS-CODE | M2, M4 | Cubierto |
| MASVS-RESILIENCE | M7 | Cubierto. App Check **aplicado** en Cloud Firestore y Authentication el 28 de noviembre de 2026, después de revisar las métricas. |
| MASVS-PLATFORM | M8 | Cubierto, con las excepciones justificadas de abajo |
| MASVS-PRIVACY | M6 | Cubierto, con el riesgo aceptado de abajo |

---

## Cambios a `firestore.rules` durante el proyecto

Todos fueron mínimos, aprobados antes de aplicarse, y ninguno relaja una
protección existente:

1. **Fase 3:** `members` acepta que el propio jugador cambie **solo** su
   `nombre` (con `validName`), para copiar el nombre del perfil a sus ligas.
2. **Fase 5:** el admin puede escribir `revivido` en `members` (solo
   booleano), para pintar en dorado las vidas de revivida.

---

## Excepciones justificadas y riesgos aceptados

| Tema | Decisión | Motivo |
|---|---|---|
| `RecaptchaActivity` exportada (Firebase Auth) | Se conserva | Auth la abre si pide reCAPTCHA al registrarse o iniciar sesión. Solo acepta enlaces propios de Firebase. |
| `RevocationBoundService` y `ProfileInstallReceiver` exportados | Se conservan | Protegidos por permisos de firma o de sistema. |
| Permisos `ACCESS_NETWORK_STATE`, `READ_GSERVICES` y uno interno de AndroidX | Se conservan | Los agregan Firestore, Play Services y AndroidX; son permisos normales o internos, sin datos personales. Firestore los usa para detectar la conexión. |
| Cuentas que nunca verifican su correo | Se conservan | Es el comportamiento normal de Firebase; no dan acceso a nada. Borrarlas automáticamente requeriría Cloud Functions (fuera de alcance). Se pueden borrar a mano en Authentication. |
| Eliminación de cuenta habilitada en Auth | Se conserva | Solo permite borrar la propia cuenta; la app no lo ofrece. |
| Jugador que se une en los segundos entre leer la lista y el batch de inicio | Riesgo aceptado | Las reglas no pueden contar documentos. La app relee la lista del servidor justo antes del batch y cancela si cambió, lo que reduce la ventana a milisegundos. |
| Cuenta regresiva con el reloj del celular | Riesgo aceptado | La cuenta regresiva es informativa; las reglas usan la hora del servidor, así que nunca se acepta un pick después del cierre real. |
| App Check y emuladores | Esperado | Con App Check aplicado, los emuladores y los celulares con root no pasan Play Integrity. En debug se usa el token registrado. |
| Apps viejas en Firebase (`com.example.last_dance` y la de iOS) | Se conservan sin registrar en App Check | No se usan; con App Check aplicado y la API key restringida, sus solicitudes se rechazan. |
| Reloj del celular alterado a mano | Esperado | App Check rechaza los tokens mientras el reloj está descuadrado (se vio en las métricas del 27 de noviembre). Con la hora automática todo vuelve a funcionar. |

## Pendiente fuera del código

- Revocar el token de depuración de App Check cuando termine el desarrollo
  (consola de Firebase → App Check → Apps → Administrar tokens de depuración).
- Guardar respaldo del keystore de release y su contraseña.
