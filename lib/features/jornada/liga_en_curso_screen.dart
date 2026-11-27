import 'package:flutter/material.dart';

import '../../data/modelos.dart';
import '../admin/panel_admin_screen.dart';
import '../ligas/abandonar.dart';
import 'historial_tab.dart';
import 'jornada_tab.dart';
import 'resultado_tab.dart';
import 'tabla_tab.dart';

/// Liga iniciada: pestañas Jornada (principal), Tabla e Historial.
///
/// Recibe la liga y sus miembros en tiempo real desde la Sala, así que todo
/// se actualiza solo cuando el admin abre, cierra o resuelve una jornada.
class LigaEnCursoScreen extends StatefulWidget {
  const LigaEnCursoScreen({
    super.key,
    required this.liga,
    required this.miembros,
    required this.uid,
  });

  final Liga liga;
  final List<Miembro> miembros;
  final String uid;

  @override
  State<LigaEnCursoScreen> createState() => _LigaEnCursoScreenState();
}

class _LigaEnCursoScreenState extends State<LigaEnCursoScreen> {
  int _pestana = 0;

  Miembro? get _yo {
    for (final m in widget.miembros) {
      if (m.uid == widget.uid) return m;
    }
    return null;
  }

  bool get _finalizada => widget.liga.status == EstadoLiga.finalizada;

  @override
  Widget build(BuildContext context) {
    final yo = _yo;
    final cuerpo = switch (_pestana) {
      0 when _finalizada => ResultadoTab(
          liga: widget.liga,
          miembros: widget.miembros,
          uid: widget.uid,
          onVerTabla: () => setState(() => _pestana = 1),
          onVerHistorial: () => setState(() => _pestana = 2),
        ),
      0 => JornadaTab(
          // La llave cambia con la jornada: al abrirse la siguiente, la
          // pestaña se vuelve a suscribir a la jornada nueva.
          key: ValueKey('jornada-${widget.liga.jornadaActual}'),
          liga: widget.liga,
          yo: _yo,
          miembros: widget.miembros,
        ),
      1 => TablaTab(
          liga: widget.liga,
          miembros: widget.miembros,
          uid: widget.uid,
        ),
      _ => HistorialTab(
          liga: widget.liga,
          miembros: widget.miembros,
          uid: widget.uid,
        ),
    };
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.liga.nombre),
        actions: [
          // Solo el admin ve el panel; las reglas son las que protegen.
          if (widget.liga.esAdmin(widget.uid))
            TextButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => PanelAdminScreen(leagueId: widget.liga.id),
                ),
              ),
              icon: const Icon(Icons.admin_panel_settings_outlined),
              label: const Text('Admin'),
            ),
          if (yo != null && yo.vivo && !_finalizada)
            PopupMenuButton<String>(
              tooltip: 'Más opciones',
              onSelected: (_) => confirmarYAbandonar(context,
                  liga: widget.liga, uid: widget.uid),
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'abandonar',
                  child: ListTile(
                    leading: Icon(Icons.logout),
                    title: Text('Abandonar liga'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ],
            ),
        ],
      ),
      body: SafeArea(child: cuerpo),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _pestana,
        onDestinationSelected: (i) => setState(() => _pestana = i),
        destinations: [
          _finalizada
              ? const NavigationDestination(
                  icon: Icon(Icons.emoji_events_outlined),
                  selectedIcon: Icon(Icons.emoji_events),
                  label: 'Resultado',
                )
              : const NavigationDestination(
                  icon: Icon(Icons.sports_soccer_outlined),
                  selectedIcon: Icon(Icons.sports_soccer),
                  label: 'Jornada',
                ),
          const NavigationDestination(
            icon: Icon(Icons.leaderboard_outlined),
            selectedIcon: Icon(Icons.leaderboard),
            label: 'Tabla',
          ),
          const NavigationDestination(
            icon: Icon(Icons.history),
            label: 'Historial',
          ),
        ],
      ),
    );
  }
}
