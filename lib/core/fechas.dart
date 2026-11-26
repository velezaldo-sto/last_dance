import 'package:intl/intl.dart';

/// Fechas en la hora local del celular. En Firestore todo va en UTC; aquí
/// solo se convierte para mostrar (si cambia la zona horaria del celular,
/// las horas se recalculan solas).
abstract final class Fechas {
  static String _local(String patron, DateTime fecha) =>
      DateFormat(patron, 'es_MX').format(fecha.toLocal());

  /// "sáb 12 sep, 6:30 a. m."
  static String diaYHora(DateTime fecha) => _local('EEE d MMM, h:mm a', fecha);

  /// "sábado 12 de septiembre"
  static String diaLargo(DateTime fecha) =>
      _local("EEEE d 'de' MMMM", fecha);

  /// "6:30 a. m."
  static String hora(DateTime fecha) => _local('h:mm a', fecha);
}
