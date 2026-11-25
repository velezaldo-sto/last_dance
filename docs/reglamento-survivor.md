# Reglamento final — Survivor Premier League

## Base
1. Liga privada con código de invitación y premio en texto libre (el premio se maneja fuera de la app).
2. Mínimo 6 jugadores para arrancar. Inscripción solo antes de iniciar la liga.
3. Liga de referencia: Premier League 2026-27 (20 equipos, 38 jornadas; catálogo en CONTEXTO.md).
4. Cada jornada eliges un equipo que crees que va a ganar.
5. Fecha límite: inicio del primer partido de la jornada. Después no se elige ni se cambia.
6. Los picks de los demás se revelan al cierre de la jornada (también para el admin, que puede jugar).
7. Horarios guardados en UTC y mostrados en hora local del usuario.

## Vidas
8. Todos empiezan con 2 vidas.
9. Pierdes una vida si tu equipo empata, pierde o si no eliges equipo.
10. Con 0 vidas quedas eliminado.
11. Resultado válido: marcador final de los 90 minutos.

## Equipos usados
12. No puedes repetir equipo; cualquier pick cuenta como usado (ganes o pierdas vida).
13. Al usar los 20 equipos, tu lista de usados se reinicia.
14. Al entrar a la etapa final, la lista de usados se reinicia para todos los finalistas.
15. Partido suspendido/pospuesto: el admin lo marca, quien lo eligió no pierde vida y ese equipo NO cuenta como usado.

## Revividas y etapa final
16. Si todos los vivos pierden su última vida en la misma jornada, todos ellos reviven con 1 vida (aplica en cualquier fase).
17. La etapa final inicia cuando quedan 5 o menos jugadores vivos.
18. En la etapa final cada finalista conserva las vidas que traía.
19. Si todos los finalistas caen en la misma jornada, reviven con 1 vida para un "last dance", y así sucesivamente hasta que haya un solo ganador.

## Fin del juego
20. Gana el último jugador vivo.
21. Si termina la temporada con varios vivos: gana quien tenga más vidas; si empatan en vidas, comparten el premio en partes iguales.
22. Un jugador que abandona queda eliminado; su historial se conserva.

## Impacto en datos
- members: vidas, estado, equiposUsados (solo el admin los modifica).
- leagues: fase (normal | final).
- rounds: jornadaPL (jornada real de la Premier, 1-38; decide el fin de temporada), cierre (UTC), status, vivosAlInicio (para revividas).
- matches: local y visitante (códigos del catálogo de 20 equipos), resultado (local | visitante | empate | suspendido). Los captura el admin a mano.
