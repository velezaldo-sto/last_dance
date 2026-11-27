# Last Dance — Matriz de pruebas

Cómo se comprueba cada caso de `resolver-jornada.md` y de la sección 12 de
`CLAUDE.md`. Las pruebas automáticas se corren con:

```powershell
flutter test
```

Estado al cierre de la fase 6: **131 pruebas, todas en verde**, y `flutter analyze` sin avisos.

La lógica de resolución vive en `lib/logic/resolucion.dart` como función pura
(sin Firestore). La transacción del admin (`lib/data/admin_repository.dart`)
llama exactamente a esa función con los datos leídos dentro de la
transacción, así que probar la función es probar la regla del juego.

---

## 1. Tabla de `resolver-jornada.md`

Archivo: `test/resolucion_test.dart`.

| # | Caso | Prueba automática | Resultado esperado |
|---|---|---|---|
| 1 | Normal | `Normal: Ana 2 pierde, Beto 1 gana → Ana 1, Beto 1` | Ana 1, Beto 1; el equipo de cada uno queda como usado |
| 2 | Sin pick | `Sin pick: Caro 2 no eligió → Caro 1` | Caro 1; no se marca equipo usado |
| 3 | Suspendido | `Suspendido: Dani 1 eligió partido suspendido → 1, no se marca usado` | Dani 1; el equipo **no** cuenta como usado |
| 4 | Revivida | `Revivida: Ana 1 y Beto 1 pierden → reviven con 1` | Ambos con 1 vida, `revivido = true` |
| 5 | Revivida parcial | `Revivida parcial: Ana 1, Beto 2 pierden → Ana eliminada, gana Beto` | Ana eliminada en la jornada; Beto gana |
| 6 | Campeón | `Campeón: Ana 2 empata, Beto 1 y Caro 1 pierden → gana Ana` | Liga finalizada, `ganadores = [Ana]` |
| 7 | Entrar a final | `Entrar a final: 7 vivos, 2 caen → 5 vivos, fase final y reinicio` | `fase = final`, equipos usados vacíos, vidas conservadas |
| 8 | Fin de temporada | `Fin de temporada (jornadaPL 38): Ana 2, Beto 1 ganan → gana Ana` | Gana quien tiene más vidas |
| 9 | Fin de temporada empatado | `Fin de temporada empatado: Ana 1, Beto 1 ganan → comparten` | `ganadores = [Ana, Beto]` |
| 10 | Liga a media temporada | `Liga a media temporada: decide jornadaPL 38, no el número de jornada` | Termina en la jornada 5 de la liga porque es la J38 de la Premier |
| 11 | Todos abandonan | `Todos abandonan: 0 vivos → jornada resuelta, liga sin ganador` | Jornada resuelta, liga finalizada sin ganadores (decisión acordada) |
| 12 | Reinicio por 20 equipos | `Reinicio por 20 equipos: Eli ya usó 19 y usa el 20.º → lista vacía` | `equiposUsados = []` |

Casos adicionales en el mismo archivo:

| Caso | Prueba |
|---|---|
| Ya en fase final no se vuelve a reiniciar | `Ya en fase final, con 5 o menos no se vuelve a reiniciar` |
| Abandono en plena jornada | `Abandona en plena jornada: no cuenta en la resolución` |
| Faltan resultados | `Falta un resultado: no se puede resolver` |
| Texto de la confirmación | `Resumen para la confirmación` |

---

## 2. Casos borde de la sección 12

| Caso | Cómo se cubre | Dónde |
|---|---|---|
| Un jugador abandona en plena jornada: no cuenta | Automática | `resolucion_test.dart` → `Abandona en plena jornada…` |
| Todos los vivos abandonan: jornada resuelta, liga sin ganador | Automática | `resolucion_test.dart` → `Todos abandonan…`; `cierre_test.dart` → `sin ganador (todos abandonaron)` |
| Liga a media temporada: fin por `jornadaPL == 38` | Automática | `resolucion_test.dart` → `Liga a media temporada…` |
| Solo le queda un equipo y no juega: no puede elegir y pierde vida; la UI lo explica | Automática | `logica_jornada_test.dart` → `sección 12: si su único equipo libre no juega…`; `jornada_test.dart` → `sin equipos disponibles explica que perderá una vida` |
| Se pierde la conexión al hacer el pick: nunca un pick fantasma | Automática + manual | `jornada_test.dart` → `sin conexión avisa que el pick NO está guardado` y `si el servidor rechaza, lo explica`. Manual: paso M3 |
| Cambia la zona horaria del celular | Manual | Paso M4 |
| Dos dispositivos del mismo admin resolviendo a la vez | Diseño + manual | La transacción lee la jornada y aborta si su estado no es `cerrada` (`MensajesAdmin.yaResuelta`). Manual: paso M5 |

---

## 3. Otras pruebas automáticas por pantalla

| Archivo | Qué cubre |
|---|---|
| `test/equipos_test.dart` | Catálogo idéntico a `equiposPL()` de las reglas; contraste 4.5:1 de chips y texto suelto |
| `test/contraste_test.dart` | Cálculo WCAG y tokens del tema |
| `test/validadores_test.dart` | Nombre, correo, contraseña y mensajes genéricos (OWASP M3) |
| `test/logica_ligas_test.dart` | Código de invitación, validación de partidos, nombre y premio |
| `test/logica_jornada_test.dart` | Desenlace del pick, disponibilidad, cuenta regresiva |
| `test/features/auth_flujo_test.dart` | Splash/raíz de sesión, login, registro, verificación de correo |
| `test/features/perfil_test.dart` | Perfil, cambio de nombre, sin conexión, cerrar sesión |
| `test/features/ligas_test.dart` | Mis ligas, crear, unirse, sala e iniciar liga |
| `test/features/jornada_test.dart` | Jornada actual, picks revelados, tabla, historial |
| `test/features/admin_test.dart` | Panel de admin: suspender, cerrar, resultados, resolver, abrir siguiente |
| `test/features/cierre_test.dart` | Abandonar (perfil y menú) y liga finalizada |
| `test/widgets/*` | `EquipoChip`, `VidasIndicator`, splash e idioma es-MX |

---

## 4. Pruebas manuales en el celular

Requieren Firebase real (reglas publicadas) y, para algunas, varias cuentas.
Con Gmail se pueden crear cuentas extra con `+`: `correo+2@gmail.com`.

| # | Prueba | Pasos | Esperado |
|---|---|---|---|
| M1 | Ciclo completo | Liga de 6 con el primer partido a 10 min → picks (uno sin pick) → cerrar → resultados → resolver → abrir jornada 2 | Vidas, eliminados, tabla, picks revelados e historial correctos |
| M2 | Revivida | Todos los vivos con 1 vida pierden | Reviven con 1 corazón **dorado** |
| M3 | Pick sin conexión | Modo avión → elegir → esperar 15 s → quitar modo avión | Primero "NO está guardado"; luego "✓ Guardado" solo |
| M4 | Zona horaria | Ajustes → Fecha y hora → con **hora automática activada**, cambiar solo la zona → volver a la app | Cierre y kickoffs recalculados desde UTC. **No cambiar la hora a mano:** con App Check aplicado, un reloj alterado hace que Firebase rechace los tokens y la app deja de conectarse hasta volver a la hora automática (comprobado el 27 de noviembre en las métricas de App Check). |
| M5 | Doble resolución | Mismo admin en dos celulares con la jornada lista → "Resolver" casi a la vez | Uno resuelve; el otro ve "Esta jornada ya se resolvió" |
| M6 | Reglas: picks ajenos | Antes del cierre, abrir picks revelados (no aparece el botón) | No se pueden ver hasta el cierre |
| M7 | Reglas: unirse tarde | Unirse con código a una liga ya iniciada | "Esta liga ya empezó y no acepta jugadores nuevos." |
| M8 | Fase final | Liga de 6, uno queda eliminado | Franja "Fase final", equipos usados en 0 |
| M9 | Liga finalizada | Resolver hasta que quede uno | Pestaña "Resultado" con el ganador en dorado y el premio |
| M10 | Abandonar | Perfil → Abandonar, y desde el menú ⋮ de la liga | Confirmación; queda "Abandonaste"; no puede volver a unirse |
