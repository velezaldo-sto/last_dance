import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'app/app.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Fechas y horas con formato de México (siempre en la hora local del celular).
  Intl.defaultLocale = localeApp.toString();
  // Firebase se inicializa dentro de la app para poder mostrar un error con
  // "Reintentar" si falla, en lugar de cerrar la app.
  runApp(const LastDanceApp());
}
