# CONTEXTO — Last Dance (Survivor de la Premier League)

> Lee este documento completo **y los archivos adjuntos** antes de escribir una sola línea de código.

## 0. Tu rol y cómo vamos a trabajar

Actúa como **desarrollador senior de Flutter/Firebase y experto en UI/UX**. Vas a desarrollar una aplicación móvil sobre **el proyecto actual, que ya está configurado con Firebase**.

Reglas de trabajo (obligatorias):

1. **No desarrolles todo en un solo prompt.** Trabaja por fases (sección 14). Al terminar cada fase, detente, resume lo que hiciste y espera mi visto bueno antes de seguir.
2. **Pregúntame antes de construir.** Si algo es ambiguo, contradictorio o no está aquí, pregunta antes de suponer. Tu primera respuesta debe ser **solo preguntas y el plan**, sin código.
3. **Seguridad según OWASP**: aplica el OWASP Mobile Top 10 **2024** (la versión más reciente) y el OWASP MASVS **v2.1.0** (sección 11). Si encuentras una versión más nueva de cualquiera de los dos, dímelo antes de usarla.
4. **NO Docker.**
5. **NO MVPs.** Nada de pantallas de relleno, `TODO`, datos falsos en producción ni "esto lo dejamos para después". Cada fase se entrega terminada, con manejo de errores, estados de carga y estados vacíos. El alcance ya está recortado para una semana; lo que está dentro se hace completo.
6. Explica las decisiones importantes en 1–2 líneas. No me des solo código.

## 1. Qué es la app

**Last Dance** es un *Survivor* de fútbol de la Premier League para ligas privadas entre amigos. Cada jornada, cada jugador elige un equipo que cree que va a ganar. Si el equipo no gana, pierde una vida. Nadie puede repetir equipo. Gana el último que quede vivo. El premio se maneja fuera de la app (solo se guarda como texto).

Requisitos de la materia (Dispositivos Móviles):
- Firebase.
- Firebase Authentication con **correo y contraseña**.
- Cloud Firestore como base de datos **en tiempo real** (usar `snapshots()`/streams, no lecturas únicas, en todo lo que el usuario ve cambiar).
- Mínimo 3 pantallas: login, registro y la app.
- Plazo: **una semana**.

## 2. Stack

- **Flutter** (estable más reciente), desarrollado en **Android Studio**.
- **Solo Android** (sin iOS ni web).
- Paquetes: `firebase_core`, `firebase_auth`, `cloud_firestore`, `firebase_app_check`, `intl` (fechas en hora local). Cualquier otro paquete, **pregúntame primero** (OWASP M2).
- Manejo de estado: **propónme una opción y justifícala** antes de usarla.
- Interfaz 100 % en español (México).

## 2.1 Estado actual de Firebase (punto de partida)

- El proyecto de Flutter ya está conectado a Firebase (`firebase_options.dart`, `google-services.json`, `firebase.json`).
- En la consola **solo están activados Authentication y Cloud Firestore**. Nada más.
- **No hay colecciones ni datos.** No las crees a mano: Firestore crea cada colección cuando la app escribe el primer documento.
- **Las reglas de `docs/firestore.rules` NO están publicadas todavía.** Firestore tiene las reglas que vienen por defecto.
- **No existe todavía:** el proveedor de correo/contraseña confirmado en Auth, el índice collection group de `members.uid`, App Check (Play Integrity, que necesita las huellas SHA-256 registradas), la restricción de la API key, la política de contraseñas ni la protección contra enumeración de correos.
- Cuando una fase necesite algo de la consola de Firebase o de Google Cloud, **dame los pasos exactos para hacerlo a mano**, uno por uno, y espera a que te confirme. Pregúntame si tengo instalado el Firebase CLI antes de proponer comandos `firebase deploy`.

## 3. Archivos adjuntos y cuál manda

| Archivo | Qué es | Autoridad |
|---|---|---|
| `reglamento-survivor.md` | Reglas del juego (22 reglas) | Manda sobre las reglas del juego |
| `resolver-jornada.md` | Ciclo completo de una jornada y algoritmo de resolución con casos de prueba | Manda sobre la lógica |
| `firestore.rules` | Reglas de seguridad de Firestore ya escritas | Manda sobre permisos y forma de los datos |
| `LastDance_Logos/` | Logos, íconos y un README con colores y uso | Manda sobre la identidad visual |

Si encuentras una contradicción entre ellos o con este documento, **detente y pregúntame**. No la resuelvas por tu cuenta.

**No relajes `firestore.rules`** para que algo funcione. Si una regla te bloquea, explícame por qué y propón el cambio mínimo.

## 4. Identidad visual

Usa los colores de `LastDance_Logos/README.md`:

| Token | Hex | Uso |
|---|---|---|
| fondo | `#080A16` | Fondo de la app |
| primario | `#50F91B` | Botones, acentos, vidas activas |
| dorado | `#FAD30A` | Ganador, revivida / "last dance" |
| texto | `#FFFFFF` | Texto |

- Tema oscuro único, centralizado en un `ThemeData`. Nada de colores sueltos en los widgets.
- Logos: `logo_sin_fondo.png` arriba de Login y Registro; `logo_last_dance.png` en el splash; el ícono adaptativo se genera con `flutter_launcher_icons` (ver `LastDance_Logos/README.md`).
- **Vidas** como corazones: verde = vida activa, gris = perdida, dorado = vida de revivida.
- Accesibilidad: contraste mínimo **WCAG AA (4.5:1)** para el texto, áreas táctiles de 48 dp, y el estado nunca se comunica solo con color (corazón + número, "Eliminado" con texto).

## 5. Diseño UI/UX esperado

- Antes de programar cada pantalla, descríbeme brevemente su jerarquía visual (qué es lo primero que ve el usuario).
- La pantalla más importante es **"Jornada actual"**. Debe dejar clarísimo:
  - cuánto falta para el cierre (cuenta regresiva en hora local);
  - qué equipos ya usé (deshabilitados y con el motivo);
  - mi pick actual y que lo puedo cambiar hasta el cierre;
  - mis vidas.
- Estados obligatorios en cada lista: cargando, vacío (con un mensaje útil) y error (con reintentar).
- Confirmación antes de acciones irreversibles: abandonar la liga, iniciar la liga, cerrar la jornada, resolver la jornada.

## 6. Catálogo de equipos — Premier League 2026-27

Los 20 equipos de la temporada 2026-27. Respecto a la 2025-26, descendieron Wolves, Burnley y West Ham, y subieron Coventry City, Ipswich Town y Hull City.

Va como **constante en el código** (`lib/data/equipos.dart`), no en Firestore. Los mismos 20 códigos están en `equiposPL()` dentro de `firestore.rules`, así que el servidor rechaza cualquier código fuera de la lista. **Las dos listas deben ser idénticas.**

| Código | Nombre | Primario | Secundario | Texto sobre primario |
|---|---|---|---|---|
| ARS | Arsenal | `#EF0107` | `#FFFFFF` | `#FFFFFF` |
| AVL | Aston Villa | `#670E36` | `#95BFE5` | `#FFFFFF` |
| BOU | Bournemouth | `#DA291C` | `#000000` | `#FFFFFF` |
| BRE | Brentford | `#E30613` | `#FFFFFF` | `#FFFFFF` |
| BHA | Brighton & Hove Albion | `#0057B8` | `#FFFFFF` | `#FFFFFF` |
| CHE | Chelsea | `#034694` | `#FFFFFF` | `#FFFFFF` |
| COV | Coventry City | `#59CBE8` | `#FFFFFF` | `#0B1F3A` |
| CRY | Crystal Palace | `#1B458F` | `#C4122E` | `#FFFFFF` |
| EVE | Everton | `#003399` | `#FFFFFF` | `#FFFFFF` |
| FUL | Fulham | `#FFFFFF` | `#000000` | `#000000` |
| HUL | Hull City | `#F18A01` | `#000000` | `#000000` |
| IPS | Ipswich Town | `#3A64A3` | `#FFFFFF` | `#FFFFFF` |
| LEE | Leeds United | `#FFFFFF` | `#1D428A` | `#1D428A` |
| LIV | Liverpool | `#C8102E` | `#F6EB61` | `#FFFFFF` |
| MCI | Manchester City | `#6CABDD` | `#1C2C5B` | `#1C2C5B` |
| MUN | Manchester United | `#DA291C` | `#FBE122` | `#FFFFFF` |
| NEW | Newcastle United | `#241F20` | `#FFFFFF` | `#FFFFFF` |
| NFO | Nottingham Forest | `#DD0000` | `#FFFFFF` | `#FFFFFF` |
| SUN | Sunderland | `#EB172B` | `#FFFFFF` | `#FFFFFF` |
| TOT | Tottenham Hotspur | `#132257` | `#FFFFFF` | `#FFFFFF` |

**Cómo usar los colores de cada equipo:**
- Crea un widget reutilizable `EquipoChip` (o `EquipoBadge`). Fondo = primario, texto = "texto sobre primario", borde de 1–2 px = secundario. Se usa en todas partes donde aparezca un equipo: partidos, mi pick, picks revelados, equipos usados e historial.
- Cuando el nombre del equipo va como **texto suelto sobre el fondo oscuro** (sin chip), coloréalo con su primario solo si cumple contraste 4.5:1 contra `#080A16`. Si no cumple (por ejemplo TOT, NEW o CHE), aclara el color automáticamente hasta cumplir, o usa el secundario. Calcula la relación de contraste en código; no adivines.
- Si el primario es casi igual al fondo de la app (TOT, NEW), el borde secundario es obligatorio para que el chip no se pierda.
- **No uses escudos ni logos oficiales** de los clubes (son marcas registradas). Solo nombre, código y colores.
- Los hex son aproximaciones de los colores de cada club. Si quieres ajustar alguno, dímelo.

## 7. De dónde salen los partidos

- **Los partidos los captura el admin a mano** cada jornada. No hay ninguna API externa de calendario ni de resultados. No propongas una.
- Formulario del admin: local y visitante con **selector del catálogo** (nunca texto libre), y fecha y hora del kickoff con selector en hora local que se guarda en UTC.
- La app valida: local ≠ visitante, un equipo no se repite en la jornada, máximo 10 partidos, y ningún kickoff en el pasado.
- `cierre` de la jornada = el kickoff más temprano (lo calcula la app).
- Cada jornada guarda `jornadaPL` (1–38), la jornada **real** de la Premier. El fin de temporada se decide con `jornadaPL == 38`, **no** con el número de ronda de la liga, porque una liga puede empezar a media temporada.
- Los resultados también los captura el admin: `local`, `visitante`, `empate` o `suspendido`.

## 8. Pantallas y flujos

**Autenticación**
1. **Splash**: decide a dónde mandar al usuario según la sesión y si su correo está verificado.
2. **Login**: correo y contraseña, "¿Olvidaste tu contraseña?" (`sendPasswordResetEmail`) e ir a Registro.
3. **Registro**: nombre (1–30 caracteres), correo, contraseña y confirmación. Al crear la cuenta: crea `users/{uid}`, envía el correo de verificación y lleva a la pantalla 4.
4. **Verifica tu correo**: botones "Ya verifiqué" (hace `user.reload()` y refresca el token con `getIdToken(true)`), "Reenviar correo" (con espera de 60 s) y "Cerrar sesión". **Importante:** las reglas exigen `email_verified` para crear ligas, unirse y hacer picks. Sin esta pantalla todo falla con `permission-denied`.

**Juego**
5. **Mis ligas**: stream de `collectionGroup('members').where('uid', isEqualTo: miUid)`. Botones "Crear liga" y "Unirme con código".
6. **Crear liga**: nombre y premio (texto, máximo 120). Un batch crea la liga y `invites/{código}`. Genera el código de 6 caracteres `A-Z0-9` con un generador seguro (`Random.secure()`). Si el código ya existe, el batch falla: reintenta con otro código (máximo 3 intentos). El creador se une como jugador después.
7. **Unirme con código**: hace `get` de `invites/{código}` y muestra "¿Unirte a **{leagueNombre}**?". Confirmar crea `members/{miUid}`.
8. **Sala de la liga (inscripción)**: lista de inscritos en tiempo real, código para compartir y, solo para el admin, "Iniciar liga" (deshabilitado con menos de 6 jugadores, explicando por qué).
9. **Jornada actual**: partidos de la jornada, hacer o cambiar el pick, cuenta regresiva, mis vidas y equipos usados.
10. **Tabla de la liga**: jugadores con vidas, estado, fase (normal/final) y quién eliminó a quién en qué ronda.
11. **Picks revelados**: después del cierre, qué eligió cada quien y si sobrevivió.
12. **Historial**: jornadas pasadas con mi pick y su resultado.
13. **Panel de admin** (solo el dueño): capturar partidos, cerrar jornada, capturar resultados, resolver jornada y abrir la siguiente jornada. Cada acción se habilita solo cuando corresponde según el estado.
14. **Liga finalizada**: ganador o ganadores en dorado y el premio.
15. **Perfil**: cambiar nombre, cerrar sesión y abandonar una liga (con confirmación).

## 9. Modelo de datos (Firestore)

Las reglas usan `exactKeys`, así que **cualquier campo extra o faltante se rechaza**. Respeta los nombres exactamente.

| Ruta | Campos |
|---|---|
| `users/{uid}` | `nombre` string, `createdAt` timestamp (serverTimestamp) |
| `invites/{codigo}` | `leagueId` string, `leagueNombre` string, `createdBy` uid |
| `leagues/{L}` | `nombre`, `ownerId`, `premio`, `status` (`inscripcion`/`en_curso`/`finalizada`), `fase` (`normal`/`final`), `jornadaActual` int, `inviteCode`, `createdAt`; al final, `ganadores` (lista de uids) |
| `leagues/{L}/members/{uid}` | `uid`, `nombre`, `estado` (`vivo`/`eliminado`), `vidas` int 0–2, `equiposUsados` lista de códigos, `inviteCode`, `joinedAt`; opcional `eliminadoEn` int |
| `leagues/{L}/rounds/{n}` | `numero` int, `jornadaPL` int 1–38, `cierre` timestamp UTC, `status` (`abierta`/`cerrada`/`resuelta`), `vivosAlInicio` lista de uids |
| `.../rounds/{n}/matches/{M}` | `local`, `visitante` (códigos), `kickoff` timestamp, `resultado` (null/`local`/`visitante`/`empate`/`suspendido`) |
| `.../rounds/{n}/picks/{uid}` | `uid`, `equipo`, `matchId`, `updatedAt` (serverTimestamp) |

**Índice requerido:** un índice de campo único para `uid` con alcance **collection group** en `members`. Si no existe, "Mis ligas" falla. Dime cómo crearlo o déjalo en `firestore.indexes.json`.

## 10. Validaciones: dónde va cada una

| Validación | Cliente | Servidor (rules) |
|---|---|---|
| Formato de nombre, premio, correo y contraseña | ✅ | ✅ (nombre, premio) |
| Equipo dentro del catálogo de 20 | ✅ | ✅ |
| Equipo no usado / pick antes del cierre / solo jornada actual | ✅ (deshabilitar en la UI) | ✅ (hora del servidor) |
| Mínimo 6 jugadores para iniciar | ✅ | ❌ (las rules no pueden contar) |
| Un equipo no se repite en la jornada / máximo 10 partidos | ✅ | ❌ |
| No abrir la jornada N si la N-1 no está resuelta | ✅ | ✅ |
| Solo el admin modifica vidas, estado y resultados | Ocultar la UI | ✅ (esto es lo que protege) |

Regla de oro: **la UI oculta, las reglas protegen.** Nunca dependas de esconder un botón como medida de seguridad.

## 11. Seguridad — OWASP Mobile Top 10 2024 + MASVS v2.1.0

Para cada fase, dime qué puntos de esta tabla aplicaste.

| OWASP | Qué hacer en esta app |
|---|---|
| **M1** Uso indebido de credenciales | Nada de secretos en el código. `google-services.json` no es secreto, pero restringe la API key en Google Cloud Console (solo la app Android con su package y SHA-1/SHA-256). No guardar contraseñas en el dispositivo. |
| **M2** Cadena de suministro | Solo paquetes oficiales de Firebase o de publicadores verificados en pub.dev; versiones fijas; `pubspec.lock` en el repo; nada de paquetes nuevos sin preguntarme. |
| **M3** Autenticación/autorización insegura | Verificación de correo obligatoria. Contraseña de mínimo 8 caracteres, validada en la app y configurada en la política de contraseñas de Firebase Auth. Protección contra enumeración de correos activada. Mensajes genéricos ("Correo o contraseña incorrectos"). Toda la autorización en `firestore.rules`. |
| **M4** Validación de entradas y salidas | Validar longitud y formato de todo lo que se escribe. `exactKeys` en las reglas. Catálogo cerrado de equipos. Mostrar datos de otros usuarios como texto plano. |
| **M5** Comunicación insegura | Solo HTTPS (Firebase ya lo usa). `android:usesCleartextTraffic="false"`. |
| **M6** Privacidad | Solo se recopilan nombre y correo. El correo no se copia a Firestore. Los picks ajenos solo se ven después del cierre. Los datos de una liga solo los ven sus miembros. |
| **M7** Protección del binario | Build de release con `--obfuscate --split-debug-info` y R8/minify activado. **Firebase App Check con Play Integrity** (debug provider solo en debug). |
| **M8** Mala configuración | `android:allowBackup="false"`, `debuggable` falso en release, actividades no exportadas salvo la principal, permisos mínimos (solo `INTERNET`). |
| **M9** Almacenamiento inseguro | No guardar datos sensibles en `SharedPreferences`. Al cerrar sesión, limpiar el caché local de Firestore (`terminate()` + `clearPersistence()`). Nada de `print` con datos personales; logs solo con `kDebugMode`. |
| **M10** Criptografía insuficiente | No implementar criptografía propia; delegar en Firebase. El código de invitación usa `Random.secure()`. |

Mapeo MASVS v2.1.0: AUTH (M1, M3), NETWORK (M5), STORAGE (M9), CRYPTO (M10), CODE (M2, M4), RESILIENCE (M7), PLATFORM (M8) y PRIVACY (M6).

## 12. Casos borde que deben funcionar

Además de la tabla de pruebas de `resolver-jornada.md`:
- Si un jugador abandona en plena jornada, no cuenta en la resolución.
- Si todos los vivos abandonan, la jornada se resuelve y la liga queda sin ganador.
- Liga que empieza a media temporada: el fin de temporada se decide por `jornadaPL == 38`.
- Un jugador al que solo le queda un equipo disponible y ese equipo no juega esa jornada: no puede elegir y pierde una vida (es la regla). La UI se lo debe explicar.
- Si se pierde la conexión mientras se hace el pick: mostrar si se guardó o no; nunca un pick "fantasma".
- Si se cambia la zona horaria del celular: las horas se recalculan desde UTC.
- Dos dispositivos del mismo admin resolviendo a la vez: el chequeo `status != 'cerrada'` evita resolver dos veces.

## 13. Fuera de alcance

Notificaciones push, API de resultados o calendario, pagos o manejo del premio, chat, iOS, web, escudos oficiales, Cloud Functions (todo corre en el cliente con las reglas como defensa) y Docker.

## 14. Fases propuestas

Puedes proponer otro orden, pero justifícalo.

1. **Base**: tema, `equipos.dart` con `EquipoChip`, estructura de carpetas, App Check, configuración de Android para release (M5, M7, M8).
2. **Autenticación**: splash, login, registro, verificación de correo, recuperar contraseña.
3. **Ligas**: mis ligas, crear liga, unirme con código, sala de inscripción, iniciar liga.
4. **Jornada (jugador)**: jornada actual con pick, picks revelados, tabla, historial.
5. **Admin**: capturar partidos, cerrar jornada, resultados, resolver (transacción del pseudocódigo) y abrir la siguiente jornada.
6. **Cierre**: liga finalizada, perfil, abandonar, prueba de todos los casos de `resolver-jornada.md` y de la sección 12, y revisión OWASP final.

**Tu primer mensaje:** confirma que leíste todo, lista tus dudas y presenta el plan de la fase 1. **Sin código todavía.**
