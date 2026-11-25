# Last Dance — Logos e íconos

Todos los archivos son PNG de 1024×1024.

Colores de la marca:

| Color | Hex | Uso |
|---|---|---|
| Azul marino | `#080A16` | Fondo principal de la app y del ícono |
| Verde neón | `#50F91B` | Acento principal, botones, vidas activas |
| Dorado | `#FAD30A` | Detalles, ganador, "last dance" |
| Blanco | `#FFFFFF` | Texto |

---

## Archivos y cuándo usarlos

### `icono_app_1024.png`
El corazón con fondo azul marino sólido y sin texto.
- **Úsalo para:** el ícono de la app (launcher) en Android y la imagen para Play Store si algún día la publican.
- **No lo uses:** dentro de las pantallas de la app, porque ahí se ve como un cuadro pegado.

### `icono_foreground_1024.png`
El corazón solo, con fondo transparente y margen extra.
- **Úsalo para:** la capa frontal del ícono adaptativo de Android (Android 8 o superior). Android recorta el ícono en círculo, gota o cuadro según el celular, y el margen evita que se corte el corazón.
- **Va junto con:** el color de fondo `#080A16`.

### `logo_last_dance.png`
Corazón y texto "LAST DANCE" dentro del cuadro azul marino con esquinas redondeadas transparentes.
- **Úsalo para:** el splash screen, la portada de la presentación o la documentación del proyecto, y en general sobre fondos claros, donde el cuadro le da contraste.

### `logo_sin_fondo.png`
Corazón y texto sin cuadro de fondo.
- **Úsalo para:** la parte de arriba de las pantallas de Login y Registro, sobre el fondo oscuro de la app.
- **Ojo:** solo sobre fondos oscuros. Sobre blanco se nota un filito oscuro en los bordes.

---

## Cómo meterlos en Flutter

1. Copia los PNG a `assets/icon/` en tu proyecto.

2. En `pubspec.yaml`:

```yaml
dev_dependencies:
  flutter_launcher_icons: ^0.14.0

flutter:
  assets:
    - assets/icon/

flutter_launcher_icons:
  android: true
  ios: false
  image_path: "assets/icon/icono_app_1024.png"
  adaptive_icon_background: "#080A16"
  adaptive_icon_foreground: "assets/icon/icono_foreground_1024.png"
```

3. Genera los íconos:

```bash
flutter pub get
dart run flutter_launcher_icons
```

4. Para mostrar el logo en una pantalla (por ejemplo, el Login):

```dart
Image.asset(
  'assets/icon/logo_sin_fondo.png',
  width: 180,
)
```

5. Para que todo combine, pon el fondo de la app en el tema:

```dart
ThemeData(
  scaffoldBackgroundColor: const Color(0xFF080A16),
  colorScheme: ColorScheme.dark(
    primary: const Color(0xFF50F91B),
    secondary: const Color(0xFFFAD30A),
    surface: const Color(0xFF080A16),
  ),
)
```

---

## Idea extra: el corazón como indicador de vidas

Usa el mismo corazón (en chico, o un ícono de corazón de Material) para mostrar las vidas del jugador:
- Verde `#50F91B`: vida activa
- Gris: vida perdida
- Dorado `#FAD30A`: vida de revivida ("last dance")

Así el logo y el juego quedan conectados.
