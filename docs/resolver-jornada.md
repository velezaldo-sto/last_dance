# Ciclo de una jornada — Last Dance (Survivor Premier League)

Todo lo ejecuta el celular del admin. Cada paso que escribe varios documentos usa un **batch** o una **transacción** de Firestore para que todo se guarde junto o nada.

## Resumen del ciclo

```
Iniciar liga ─► Jornada abierta ─► (pasa la hora de cierre) ─► Cerrar jornada
      ▲                                                            │
      │                                              Capturar resultados
      │                                                            │
      └──── Abrir siguiente jornada ◄──── Resolver jornada ◄───────┘
```

## 0. Iniciar la liga (una sola vez)
Precondición en la app: **mínimo 6 miembros** con `estado == 'vivo'`. Las reglas de Firestore no pueden contar documentos, así que esto se valida **solo en el cliente** (el botón queda deshabilitado y se explica por qué).

En un solo batch:
1. `liga.status: 'inscripcion' → 'en_curso'` y `liga.jornadaActual: 0 → 1`.
2. Crear `rounds/1` con `numero = 1`, `jornadaPL` (la jornada real de la Premier que elige el admin, 1–38), `cierre`, `status = 'abierta'` y `vivosAlInicio` = uids de los miembros vivos.
3. Crear los partidos de esa jornada (ver "Capturar partidos").

## 1. Capturar partidos (dentro del batch de abrir jornada)
- Los partidos **los captura el admin a mano**. No hay API externa de resultados ni de calendario.
- Formulario: elegir local y visitante del catálogo de 20 equipos (selector, nunca texto libre) y fecha/hora del kickoff en hora local. Se guarda en UTC.
- Validaciones en la app: local ≠ visitante; un equipo no puede aparecer dos veces en la misma jornada; máximo 10 partidos por jornada; ningún kickoff en el pasado.
- `rounds/{n}.cierre` = **el kickoff más temprano** de los partidos capturados (lo calcula la app).
- Si después de abrir la jornada se pospone un partido, el admin lo marca `suspendido`.

## 2. Cerrar jornada (paso aparte)
Cuando `ahora >= cierre`, el admin pulsa "Cerrar jornada": `ronda.status: 'abierta' → 'cerrada'`. Las reglas rechazan cerrarla antes de la hora del servidor.
Nota: los picks ajenos se revelan solos al llegar la hora de cierre, aunque el admin todavía no la cierre.

## 3. Capturar resultados
Por cada partido: `local`, `visitante`, `empate` o `suspendido`. Solo se permite después del kickoff (o `suspendido` en cualquier momento). Resultado válido = marcador final de los 90 minutos.

## 4. Resolver la jornada

### Precondiciones (antes de la transacción)
1. La jornada está en `cerrada`.
2. Todos los partidos tienen `resultado`.
3. Se leen todos los partidos y todos los picks de la jornada (consultas normales, fuera de la transacción).

### Pseudocódigo

```
resolverJornada(L, R):

  // 1. Precondiciones
  partidos = leer matches de la jornada        // mapa matchId -> partido
  si algún partido.resultado == null:
      error "Faltan resultados por capturar"
  picks = leer picks de la jornada             // mapa uid -> pick

  transacción:
    // --- TODAS las lecturas primero (Firestore exige leer antes de escribir) ---
    ronda = tx.get(rounds/R)
    si ronda.status != 'cerrada':
        abortar                                // evita resolver dos veces
    liga  = tx.get(leagues/L)
    vivos = [ tx.get(members/uid) para uid en ronda.vivosAlInicio ]
            filtrando estado == 'vivo'         // quien abandonó ya no cuenta

    // Caso borde: todos abandonaron
    si vivos está vacío:
        tx.update ronda.status = 'resuelta'
        // la liga queda en_curso sin ganador; el admin decide fuera de la app
        terminar

    // 2. Evaluar a cada jugador
    para cada j en vivos:
      pick = picks[j.uid]
      si pick no existe:
          j.vidas -= 1                         // no eligió = pierde vida
      sino:
          p = partidos[pick.matchId]
          si p.resultado == 'suspendido':
              // sobrevive y el equipo NO cuenta como usado
          sino:
              j.equiposUsados.agregar(pick.equipo)
              ganó = (p.resultado == 'local'     y pick.equipo == p.local)
                  o (p.resultado == 'visitante' y pick.equipo == p.visitante)
              si no ganó:
                  j.vidas -= 1                 // empate o derrota
      si j.equiposUsados.tamaño == 20:
          j.equiposUsados = []                 // regla 13

    // 3. Revivida / last dance: todos perdieron su última vida
    si todos los j en vivos tienen vidas == 0:
        para cada j en vivos: j.vidas = 1

    // 4. Estados
    para cada j en vivos:
        si j.vidas == 0:
            j.estado = 'eliminado'
            j.eliminadoEn = ronda.numero
    sobrevivientes = vivos con vidas > 0

    // 5. ¿Terminó el juego o empieza la etapa final?
    si sobrevivientes.tamaño == 1:
        liga.status = 'finalizada'
        liga.ganadores = [uid de ese jugador]
    sino si ronda.jornadaPL == 38:             // fin de temporada REAL de la Premier
        maxVidas = máximo de vidas entre sobrevivientes
        liga.ganadores = uids de sobrevivientes con vidas == maxVidas
        liga.status = 'finalizada'             // si son varios, comparten
    sino si sobrevivientes.tamaño <= 5 y liga.fase == 'normal':
        liga.fase = 'final'
        para cada s en sobrevivientes:
            s.equiposUsados = []               // regla 14, vidas se conservan

    // 6. Guardar todo
    tx.update cada miembro (vidas, estado, equiposUsados, eliminadoEn)
    tx.update ronda.status = 'resuelta'
    tx.update liga (fase, status, ganadores)
```

## 5. Abrir la siguiente jornada
Solo si `liga.status == 'en_curso'`. Las reglas rechazan abrir la jornada N si la N-1 no está `resuelta`.

En un solo batch:
1. `liga.jornadaActual += 1`
2. Crear `rounds/{n}` con `numero = n`, `jornadaPL` (por defecto la anterior + 1, editable por si la Premier se saltó una fecha), `cierre` = kickoff más temprano, `status = 'abierta'` y `vivosAlInicio` = uids de los jugadores vivos.
3. Crear los partidos de esa jornada (códigos del catálogo de 20 equipos).

## Ejemplos para probar

| Caso | Antes | Resultado de picks | Después |
|---|---|---|---|
| Normal | Ana 2, Beto 1 | Ana pierde, Beto gana | Ana 1, Beto 1 |
| Sin pick | Caro 2 | No eligió | Caro 1 |
| Suspendido | Dani 1, eligió LIV | Partido suspendido | Dani 1, LIV no se marca usado |
| Revivida | Ana 1, Beto 1 | Los dos pierden | Ana 1, Beto 1 (reviven) |
| Revivida parcial | Ana 1, Beto 2 | Los dos pierden | Ana eliminada, Beto 1 → gana Beto |
| Campeón | Ana 2, Beto 1, Caro 1 | Ana empata, Beto y Caro pierden | Ana 1 → gana |
| Entrar a final | 7 vivos | 2 caen | 5 vivos → fase final, equipos reiniciados |
| Fin de temporada (`jornadaPL` 38) | Ana 2, Beto 1 | Los dos ganan | Gana Ana por vidas |
| Fin de temporada empatado | Ana 1, Beto 1 | Los dos ganan | Comparten el premio |
| Liga empezada a media temporada | Ronda 5 de la liga con `jornadaPL` 38 | Varios vivos | Termina por fin de temporada aunque sea la ronda 5 |
| Todos abandonan | 0 vivos | — | Ronda resuelta, sin ganador |
| Reinicio por 20 equipos | Eli ya usó 19 | Usa el 20.º | `equiposUsados = []` |

## Notas técnicas
- En Android/iOS las transacciones solo leen documentos por ID, no consultas. Por eso picks y partidos se leen antes, y dentro de la transacción solo se leen ronda, liga y miembros.
- Dentro de la transacción **todas las lecturas van antes de cualquier escritura**.
- Límite: 500 escrituras por transacción. Sobra para una liga de amigos.
- Si la transacción falla (otro admin o la red), se reintenta sola. El chequeo `status != 'cerrada'` evita resolver dos veces.
- `ganadores` es una lista de **uids**. La app obtiene los nombres desde `members`.
