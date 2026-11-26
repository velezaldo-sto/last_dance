import 'package:flutter/material.dart';

import 'colores.dart';

/// Tema oscuro único de la app. Los widgets toman todo de aquí.
abstract final class AppTheme {
  /// Área táctil mínima (accesibilidad, 48 dp).
  static const double minTactil = 48;

  static const _radio = 12.0;

  static ThemeData get oscuro {
    const scheme = ColorScheme(
      brightness: Brightness.dark,
      primary: AppColores.primario,
      onPrimary: AppColores.textoSobrePrimario,
      secondary: AppColores.dorado,
      onSecondary: AppColores.textoSobrePrimario,
      tertiary: AppColores.dorado,
      onTertiary: AppColores.textoSobrePrimario,
      error: AppColores.error,
      onError: AppColores.fondo,
      surface: AppColores.fondo,
      onSurface: AppColores.texto,
      onSurfaceVariant: AppColores.textoSecundario,
      surfaceContainerLowest: AppColores.fondo,
      surfaceContainerLow: AppColores.superficie,
      surfaceContainer: AppColores.superficie,
      surfaceContainerHigh: AppColores.superficieAlta,
      surfaceContainerHighest: AppColores.superficieAlta,
      outline: AppColores.borde,
      outlineVariant: AppColores.borde,
    );

    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      brightness: Brightness.dark,
    );

    final textTheme = base.textTheme.apply(
      bodyColor: AppColores.texto,
      displayColor: AppColores.texto,
    );

    final forma = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(_radio),
    );
    const tamMin = Size(minTactil, minTactil);
    final etiquetaBoton = textTheme.labelLarge?.copyWith(
      fontWeight: FontWeight.w700,
      letterSpacing: 0.3,
    );

    return base.copyWith(
      scaffoldBackgroundColor: AppColores.fondo,
      textTheme: textTheme,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      appBarTheme: AppBarTheme(
        backgroundColor: AppColores.fondo,
        foregroundColor: AppColores.texto,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w700,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColores.primario,
          foregroundColor: AppColores.textoSobrePrimario,
          disabledBackgroundColor: AppColores.superficieAlta,
          disabledForegroundColor: AppColores.textoSecundario,
          minimumSize: tamMin,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: forma,
          textStyle: etiquetaBoton,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColores.primario,
          disabledForegroundColor: AppColores.textoSecundario,
          minimumSize: tamMin,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          side: const BorderSide(color: AppColores.primario, width: 1.5),
          shape: forma,
          textStyle: etiquetaBoton,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColores.primario,
          disabledForegroundColor: AppColores.textoSecundario,
          minimumSize: tamMin,
          shape: forma,
          textStyle: etiquetaBoton,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(minimumSize: tamMin),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColores.superficie,
        labelStyle: const TextStyle(color: AppColores.textoSecundario),
        floatingLabelStyle: const TextStyle(color: AppColores.primario),
        hintStyle: const TextStyle(color: AppColores.textoSecundario),
        helperStyle: const TextStyle(color: AppColores.textoSecundario),
        errorStyle: const TextStyle(color: AppColores.error),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(_radio),
          borderSide: const BorderSide(color: AppColores.borde),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(_radio),
          borderSide: const BorderSide(color: AppColores.borde),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(_radio),
          borderSide: const BorderSide(color: AppColores.primario, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(_radio),
          borderSide: const BorderSide(color: AppColores.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(_radio),
          borderSide: const BorderSide(color: AppColores.error, width: 2),
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColores.superficie,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(_radio),
          side: const BorderSide(color: AppColores.borde),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColores.superficie,
        shape: forma,
        titleTextStyle: textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w700,
        ),
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: AppColores.textoSecundario,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColores.superficieAlta,
        contentTextStyle: textTheme.bodyMedium,
        actionTextColor: AppColores.primario,
        behavior: SnackBarBehavior.floating,
        shape: forma,
      ),
      dividerTheme: const DividerThemeData(
        color: AppColores.borde,
        thickness: 1,
        space: 1,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColores.primario,
        linearTrackColor: AppColores.superficieAlta,
      ),
      // Pestañas: indicador verde (el dorado se reserva para ganador/revivida).
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColores.superficie,
        indicatorColor: AppColores.primario,
        height: 72,
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(
            color: s.contains(WidgetState.selected)
                ? AppColores.textoSobrePrimario
                : AppColores.textoSecundario,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => textTheme.labelMedium?.copyWith(
            color: s.contains(WidgetState.selected)
                ? AppColores.texto
                : AppColores.textoSecundario,
            fontWeight: s.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
          ),
        ),
      ),
      // Chips de opción (resultados del admin): seleccionado en verde.
      chipTheme: ChipThemeData(
        backgroundColor: AppColores.superficieAlta,
        selectedColor: AppColores.primario,
        disabledColor: AppColores.superficie,
        checkmarkColor: AppColores.textoSobrePrimario,
        // Texto oscuro sobre verde (14:1) y blanco sobre gris; nunca blanco
        // sobre verde, que no cumple contraste.
        labelStyle: textTheme.labelLarge?.copyWith(
          color: WidgetStateColor.resolveWith(
            (s) => s.contains(WidgetState.selected)
                ? AppColores.textoSobrePrimario
                : s.contains(WidgetState.disabled)
                    ? AppColores.textoSecundario
                    : AppColores.texto,
          ),
        ),
        side: const BorderSide(color: AppColores.borde),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      listTileTheme: const ListTileThemeData(
        iconColor: AppColores.textoSecundario,
        minTileHeight: minTactil,
      ),
    );
  }
}
