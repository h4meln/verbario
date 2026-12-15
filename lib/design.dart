import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'reading_font.dart';
export 'reading_font.dart';

const palettes = <String, (Color, Color, Color)>{
  'Salvia': (Color(0xff244d40), Color(0xfff5f4ec), Color(0xffb6c693)),
  'Carta': (Color(0xff604631), Color(0xfffaf3e6), Color(0xffdac699)),
  'Lavanda': (Color(0xff564567), Color(0xfff5f0f7), Color(0xffd5bddf)),
  'Laguna': (Color(0xff066d6c), Color(0xffeff8f6), Color(0xffa8ccc6)),
  'Terracotta': (Color(0xff944f36), Color(0xfffbf3ee), Color(0xffddb69d)),
  'Indaco': (Color(0xff405d94), Color(0xfff3f4fa), Color(0xffb5c2e5)),
};

const appVersion = '1.1.2';
ThemeData makeTheme(
  String name,
  String readingFont, {
  Color? dynamicSeed,
  Brightness? brightness,
  String appearance = 'Chiaro',
  double contrast = 0,
  bool compact = false,
}) {
  final oled = appearance == 'OLED';
  final dark =
      oled ||
      appearance == 'Scuro' ||
      (appearance == 'Sistema' && brightness == Brightness.dark);
  final pair = palettes[name] ?? palettes['Salvia']!;
  final generated = ColorScheme.fromSeed(
    seedColor: dynamicSeed ?? pair.$1,
    brightness: dark ? Brightness.dark : Brightness.light,
    contrastLevel: contrast,
  );
  final scheme = generated.copyWith(
    primary: !dark && dynamicSeed == null && contrast == 0
        ? pair.$1
        : generated.primary,
    surface: oled
        ? Colors.black
        : !dark && dynamicSeed == null
        ? pair.$2
        : generated.surface,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    fontFamily: sans,
    filledButtonTheme: const FilledButtonThemeData(
      variant: StyleVariant.material3Expressive,
    ),
    visualDensity: compact ? VisualDensity.compact : VisualDensity.standard,
    textTheme: TextTheme(
      displayLarge: TextStyle(fontFamily: readingFont),
      headlineLarge: TextStyle(fontFamily: readingFont),
    ),
    appBarTheme: AppBarTheme(
      systemOverlayStyle: systemBarsFor(scheme),
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
    ),
    // material_ui 1.14 still defaults to the legacy 2023 slider tokens.
    sliderTheme: const SliderThemeData(
      // ignore: deprecated_member_use
      year2023: false,
      trackHeight: 16,
      trackGap: 5,
      thumbSize: WidgetStatePropertyAll(Size(4, 36)),
      tickMarkShape: RoundSliderTickMarkShape(tickMarkRadius: 2),
    ),
    switchTheme: SwitchThemeData(
      thumbIcon: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? const Icon(Icons.check, size: 16)
            : null,
      ),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    dividerTheme: DividerThemeData(color: scheme.outlineVariant, space: 1),
  );
}

SystemUiOverlayStyle systemBarsFor(ColorScheme scheme) {
  final surfaceBrightness = ThemeData.estimateBrightnessForColor(
    scheme.surface,
  );
  final icons = surfaceBrightness == Brightness.dark
      ? Brightness.light
      : Brightness.dark;
  return SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarBrightness: surfaceBrightness,
    statusBarIconBrightness: icons,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarDividerColor: Colors.transparent,
    systemNavigationBarIconBrightness: icons,
    systemNavigationBarContrastEnforced: false,
    systemStatusBarContrastEnforced: false,
  );
}

// Android draws its navigation controls over the app in edge-to-edge mode.
Widget themedSystemBars(BuildContext context, Widget? navigator) {
  final scheme = Theme.of(context).colorScheme;
  return AnnotatedRegion<SystemUiOverlayStyle>(
    value: systemBarsFor(scheme),
    child: ColoredBox(
      color: scheme.surface,
      child: navigator ?? const SizedBox.expand(),
    ),
  );
}

class SelectionButton extends StatelessWidget {
  const SelectionButton({
    super.key,
    required this.label,
    required this.selected,
    required this.onPressed,
    this.textStyle,
    this.icon,
    this.minimumSize,
    this.sizeVariant = ButtonSizeVariant.small,
    this.showCheck = true,
  });
  final String label;
  final bool selected;
  final VoidCallback onPressed;
  final TextStyle? textStyle;
  final IconData? icon;
  final Size? minimumSize;
  final ButtonSizeVariant sizeVariant;
  final bool showCheck;

  @override
  Widget build(BuildContext context) {
    final style = FilledButton.styleFrom(
      minimumSize: minimumSize,
      sizeVariant: sizeVariant,
      shapeVariant: ButtonShapeVariant.square,
    );
    final text = Text(label, style: textStyle, textAlign: TextAlign.start);
    final glyph = selected && showCheck ? Icons.check : icon;
    return glyph == null
        ? FilledButton.tonal(
            onPressed: onPressed,
            isSelected: selected,
            style: style,
            child: text,
          )
        : FilledButton.tonalIcon(
            onPressed: onPressed,
            isSelected: selected,
            style: style,
            icon: Icon(glyph),
            label: text,
          );
  }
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
  Widget build(BuildContext c) => Image.asset(
    'assets/brand/gattino.png',
    width: size,
    height: size,
    fit: BoxFit.contain,
    excludeFromSemantics: true,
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
