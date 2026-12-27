import 'package:material_ui/material_ui.dart';

ThemeData hydrateTheme([Brightness brightness = Brightness.light]) {
  final dark = brightness == Brightness.dark;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: const Color(0xff007c78),
        brightness: brightness,
      ).copyWith(
        primary: dark ? const Color(0xff70e3cf) : const Color(0xff006963),
        onPrimary: dark ? const Color(0xff003731) : Colors.white,
        secondaryContainer: dark
            ? const Color(0xff134a47)
            : const Color(0xffcaf3e8),
        onSecondaryContainer: dark
            ? const Color(0xff93efdb)
            : const Color(0xff00564f),
        surface: dark ? const Color(0xff15282e) : Colors.white,
        onSurface: dark ? const Color(0xffedf6f6) : const Color(0xff122f3a),
        onSurfaceVariant: dark
            ? const Color(0xffb7ccce)
            : const Color(0xff48616a),
      );
  final background = dark ? const Color(0xff0b191f) : const Color(0xfff1f6f6);
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: background,
  );
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(15),
    borderSide: BorderSide(color: scheme.outlineVariant),
  );
  return base.copyWith(
    textTheme: base.textTheme.copyWith(
      headlineMedium: base.textTheme.headlineMedium?.copyWith(
        fontSize: 26,
        fontWeight: FontWeight.w800,
        letterSpacing: -.85,
      ),
      titleSmall: base.textTheme.titleSmall?.copyWith(
        fontSize: 16,
        fontWeight: FontWeight.w700,
      ),
      headlineLarge: base.textTheme.headlineLarge?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -1,
      ),
      titleMedium: base.textTheme.titleMedium?.copyWith(
        fontSize: 17,
        fontWeight: FontWeight.w700,
        letterSpacing: -.35,
      ),
      bodyMedium: base.textTheme.bodyMedium?.copyWith(
        height: 1.42,
        fontSize: 14.5,
        color: scheme.onSurfaceVariant,
      ),
    ),
    appBarTheme: AppBarThemeData(
      backgroundColor: background,
      foregroundColor: scheme.onSurface,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleSpacing: 20,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: scheme.surface,
      indicatorColor: scheme.secondaryContainer,
      elevation: 0,
      height: 72,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontSize: 12,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
          color: states.contains(WidgetState.selected)
              ? scheme.primary
              : scheme.onSurfaceVariant,
        ),
      ),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: background,
      indicatorColor: scheme.secondaryContainer,
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: scheme.surface,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(23),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: .34)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: border,
      enabledBorder: border,
      filled: true,
      fillColor: background,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 17),
      floatingLabelBehavior: FloatingLabelBehavior.always,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      ),
    ),
  );
}

const sea = Color(0xff073542);
const mint = Color(0xff87f5d8);

class DropMark extends CustomPainter {
  const DropMark();
  @override
  void paint(Canvas c, Size size) {
    c.save();
    c.scale(size.width / 100, size.height / 100);
    final drop = Path()
      ..moveTo(50, 3)
      ..cubicTo(44, 12, 13, 42, 13, 61)
      ..cubicTo(13, 109, 87, 109, 87, 61)
      ..cubicTo(87, 42, 56, 12, 50, 3)
      ..close();
    c.clipPath(drop, doAntiAlias: true);
    c.drawColor(const Color(0xff10b8aa), BlendMode.srcOver);
    c.drawPath(
      Path()
        ..moveTo(0, 50)
        ..cubicTo(37, 21, 54, 86, 105, 36)
        ..lineTo(105, 105)
        ..lineTo(0, 105)
        ..close(),
      Paint()..color = mint,
    );
    c.drawPath(
      Path()
        ..moveTo(0, 72)
        ..cubicTo(42, 34, 57, 90, 105, 49)
        ..lineTo(105, 105)
        ..lineTo(0, 105)
        ..close(),
      Paint()..color = const Color(0xff007771),
    );
    c.restore();
  }

  @override
  bool shouldRepaint(DropMark oldDelegate) => false;
}

/// Original vector illustration of the removable bottle and weighing base.
class DockArt extends CustomPainter {
  const DockArt();
  @override
  void paint(Canvas c, Size size) {
    c.save();
    c.scale(size.width / 140, size.height / 176);
    final paint = Paint();
    for (final w in [128.0, 104.0, 82.0]) {
      c.drawOval(
        Rect.fromCenter(
          center: const Offset(70, 145),
          width: w,
          height: w * .32,
        ),
        Paint()
          ..color = const Color(0x5586e2d1)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.15,
      );
    }
    void block(Rect r, List<Color> colors, double radius) {
      paint.shader = LinearGradient(colors: colors).createShader(r);
      c.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(radius)), paint);
    }

    block(const Rect.fromLTWH(34, 125, 72, 23), const [
      Color(0xff182836),
      Color(0xff426377),
      Color(0xff122635),
    ], 8);
    block(const Rect.fromLTWH(34, 119, 72, 15), const [
      Color(0xff31adac),
      mint,
      Color(0xff2a999d),
    ], 6);
    block(const Rect.fromLTWH(60, 31, 20, 12), const [
      Colors.white,
      Color(0xff76a6a8),
    ], 2);
    block(const Rect.fromLTWH(41, 37, 58, 91), const [
      Color(0xffb8e1dd),
      Color(0xfffafff7),
      Color(0xffdeefeb),
      Color(0xff91c8cb),
    ], 15);
    block(const Rect.fromLTWH(49, 16, 42, 20), const [
      Color(0xff0b7b7f),
      Color(0xff47cec0),
      Color(0xff10797f),
    ], 6);
    paint.shader = null;
    c.drawCircle(const Offset(70, 141), 2.2, paint..color = mint);
    c.translate(59, 72);
    const DropMark().paint(c, const Size.square(22));
    c.restore();
  }

  @override
  bool shouldRepaint(DockArt oldDelegate) => false;
}
