import '../../app/dependencias.dart';
import '../../core/errores.dart';

/// Une al usuario a una liga con el nombre de su perfil.
///
/// Se usa al unirse con código, al crear una liga (el admin se une después
/// del batch) y desde "Unirme a mi liga".
Future<void> unirseALiga(
  Dependencias deps, {
  required String uid,
  required String leagueId,
  required String codigo,
}) async {
  final nombre = await deps.usuarios.nombreActual(uid);
  if (nombre == null) {
    throw const ErrorApp(
        'Primero elige tu nombre en tu perfil y vuelve a intentarlo.');
  }
  await deps.ligas.unirse(
    uid: uid,
    nombre: nombre,
    leagueId: leagueId,
    codigo: codigo,
  );
}
