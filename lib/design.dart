import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

const serif = 'Instrument Serif';
const sans = 'DM Sans';
const palettes = <String, (Color, Color, Color)>{
  'Salvia': (Color(0xff244d40), Color(0xfff5f4ec), Color(0xffb6c693)),
  'Carta': (Color(0xff604631), Color(0xfffaf3e6), Color(0xffdac699)),
  'Lavanda': (Color(0xff564567), Color(0xfff5f0f7), Color(0xffd5bddf)),
  'Notte': (Color(0xffc0cea7), Color(0xff161c19), Color(0xff9aa98e)),
  'OLED': (Color(0xffbfcca3), Color(0xff000000), Color(0xffa4b99e)),
};
ThemeData makeTheme(
  String name,
  bool simple, {
  Color? dynamicSeed,
  Brightness? brightness,
}) {
  final dark =
      name == 'Notte' ||
      name == 'OLED' ||
      ((name == 'Sistema' || name == 'Personalizzato') &&
          brightness == Brightness.dark);
  final pair = palettes[name] ?? palettes[dark ? 'Notte' : 'Salvia']!;
  final generated = ColorScheme.fromSeed(
    seedColor: dynamicSeed ?? pair.$1,
    brightness: dark ? Brightness.dark : Brightness.light,
  );
  final scheme = generated.copyWith(
    primary:
        (name == 'Sistema' || name == 'Personalizzato') && dynamicSeed != null
        ? generated.primary
        : pair.$1,
    surface: pair.$2,
    onSurface: dark ? const Color(0xffe6ebdf) : const Color(0xff222e28),
    outlineVariant: dark ? const Color(0xff414a43) : const Color(0xffd5d9cd),
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    fontFamily: sans,
    textTheme: TextTheme(
      displayLarge: TextStyle(fontFamily: simple ? sans : serif),
      headlineLarge: TextStyle(fontFamily: simple ? sans : serif),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
    ),
    dividerTheme: DividerThemeData(color: scheme.outlineVariant, space: 1),
  );
}

ColorScheme colors(BuildContext c) => Theme.of(c).colorScheme;
TextStyle display(
  BuildContext c,
  double size, {
  bool italic = false,
  Color? color,
}) => TextStyle(
  fontFamily: Theme.of(c).textTheme.headlineLarge?.fontFamily,
  fontSize: size,
  height: 1.04,
  fontStyle: italic ? FontStyle.italic : FontStyle.normal,
  color: color ?? colors(c).onSurface,
);
TextStyle smallCaps(BuildContext c, {Color? color}) => TextStyle(
  fontSize: 11.2,
  fontWeight: FontWeight.w700,
  letterSpacing: 1.65,
  color: color ?? colors(c).primary,
);

class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.child, this.width = 780});
  final Widget child;
  final double width;
  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: width),
      child: child,
    ),
  );
}

class Mark extends StatelessWidget {
  const Mark({super.key, this.size = 35});
  final double size;
  @override
  Widget build(BuildContext c) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: colors(c).primary,
      borderRadius: BorderRadius.circular(size * .28),
    ),
    child: Text(
      'V',
      style: TextStyle(
        fontFamily: serif,
        fontStyle: FontStyle.italic,
        fontSize: size * .84,
        height: 1,
        color: colors(c).onPrimary,
      ),
    ),
  );
}

/// A two-colour engraving drawn at the calendar's print size.
class Sprig extends CustomPainter {
  const Sprig(this.ink);
  final Color ink;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 210, size.height / 178);
    final line = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..strokeCap = StrokeCap.round;
    final stem = Path()
      ..moveTo(30, 183)
      ..cubicTo(62, 144, 109, 91, 168, 13);
    canvas.drawPath(stem, line);
    void leaf(double x, double y, double dx, double dy, double width) {
      final length = math.sqrt(dx * dx + dy * dy),
          nx = -dy / length,
          ny = dx / length;
      final tip = Offset(x + dx, y + dy), start = Offset(x, y);
      Offset p(double t, double off) =>
          Offset(x + dx * t + nx * off, y + dy * t + ny * off);
      final a = p(.48, width), b = p(.56, -width * .88);
      final path = Path()
        ..moveTo(x, y)
        ..quadraticBezierTo(a.dx, a.dy, tip.dx, tip.dy)
        ..quadraticBezierTo(b.dx, b.dy, x, y);
      canvas.drawPath(path, Paint()..color = ink.withValues(alpha: .09));
      canvas.drawPath(path, line);
      canvas.drawLine(start, tip, line);
      final fine = Paint()
        ..color = ink.withValues(alpha: .63)
        ..strokeWidth = .7;
      for (var i = 1; i <= 9; i++) {
        final t = i / 11, w = 2 * width * t * (1 - t);
        canvas.drawLine(p(t - .06, 0), p(t, w * .91), fine);
        canvas.drawLine(p(t - .08, 0), p(t, -w * .78), fine);
      }
    }

    leaf(52, 155, -29, -56, 16);
    leaf(56, 151, 66, -15, 21);
    leaf(75, 129, -17, -63, 19);
    leaf(85, 116, 75, -15, 21);
    leaf(103, 95, -7, -64, 17);
    leaf(118, 77, 65, -20, 17);
    leaf(136, 55, -1, -50, 13);
    leaf(149, 38, 44, -17, 13);
    leaf(160, 24, 16, -24, 8);
    canvas.restore();
  }

  @override
  bool shouldRepaint(Sprig old) => old.ink != ink;
}
