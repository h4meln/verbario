import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'design.dart';

class CrosswordTile extends StatelessWidget {
  const CrosswordTile({
    super.key,
    required this.side,
    required this.active,
    required this.inWord,
    required this.invalid,
    required this.pulse,
    required this.number,
    required this.letter,
  });
  final double side;
  final bool active, inWord, invalid;
  final int? number;
  final String letter;
  final Animation<double> pulse;

  @override
  Widget build(BuildContext context) {
    final c = colors(context);
    Widget paint(double t) {
      final wave = invalid ? math.sin(t * math.pi) : 0.0;
      final fill = invalid
          ? Color.lerp(c.errorContainer, c.error, wave * .28)!
          : active
          ? c.primary
          : inWord
          ? Color.alphaBlend(c.primary.withValues(alpha: .16), c.surface)
          : c.surfaceContainerHighest;
      final fg = invalid
          ? c.onErrorContainer
          : active
          ? c.onPrimary
          : c.onSurface;
      return Transform.translate(
        offset: Offset(invalid ? math.sin(t * 2 * math.pi) * wave * 2 : 0, 0),
        child: Container(
          margin: const EdgeInsets.all(.7),
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(
              color: invalid ? c.error : c.outlineVariant,
              width: invalid ? 1.7 : 1,
            ),
          ),
          child: Stack(
            children: [
              if (number != null)
                Positioned(
                  left: 2,
                  top: 0,
                  child: Text(
                    '$number',
                    style: TextStyle(
                      fontSize: math.min(9, side * .26),
                      color: fg,
                    ),
                  ),
                ),
              Center(
                child: Text(
                  letter,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: side * .48,
                    color: fg,
                  ),
                ),
              ),
              if (invalid)
                Positioned(
                  bottom: 2,
                  left: side * .33,
                  right: side * .33,
                  child: Container(
                    height: 2,
                    decoration: BoxDecoration(
                      color: c.error,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    }

    return invalid
        ? AnimatedBuilder(
            animation: pulse,
            builder: (ctx, _) => paint(pulse.value),
          )
        : paint(0);
  }
}

class WinCard extends StatelessWidget {
  const WinCard({
    super.key,
    required this.words,
    required this.sample,
    required this.onNext,
  });
  final int words;
  final bool sample;
  final VoidCallback onNext;
  @override
  Widget build(BuildContext context) {
    final c = colors(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: c.primaryContainer,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 12),
          child: Column(
            children: [
              const Mark(size: 62),
              const SizedBox(height: 8),
              Semantics(
                liveRegion: true,
                header: true,
                child: Text(
                  'Schema completato',
                  textAlign: TextAlign.center,
                  style: display(context, 32, color: c.onPrimaryContainer),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '$words parole incrociate',
                style: TextStyle(color: c.onPrimaryContainer),
              ),
              const SizedBox(height: 10),
              FilledButton.icon(
                onPressed: onNext,
                icon: Icon(
                  sample ? Icons.grid_on_outlined : Icons.arrow_forward,
                ),
                label: Text(sample ? 'Torna ai cruciverba' : 'Nuovo schema'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Two short bursts of paper, drawn without intercepting touches on the board.
class ConfettiPainter extends CustomPainter {
  ConfettiPainter(this.progress, this.tones) : super(repaint: progress);
  final Animation<double> progress;
  final List<Color> tones;
  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.value;
    if (t <= 0 || t >= 1) return;
    final random = math.Random(1729);
    final brush = Paint();
    final travel = math.min(size.height, 550.0);
    for (var i = 0; i < 60; i++) {
      final left = i.isEven;
      final delay = random.nextDouble() * .16;
      final vx = (.18 + random.nextDouble() * .53) * (left ? 1 : -1);
      final lift = .2 + random.nextDouble() * .53;
      final phase = random.nextDouble() * 2 * math.pi;
      final spin = 2 + random.nextDouble() * 6;
      final width = 3 + random.nextDouble() * 4;
      final u = (t - delay) / (1 - delay);
      if (u < 0) continue;
      final x =
          size.width * ((left ? .04 : .96) + vx * u) +
          math.sin(phase + u * 5) * 8 * u;
      final y = travel * (.29 - lift * 2.5 * u + 1.65 * u * u);
      brush.color = tones[i % tones.length].withValues(
        alpha: ((1 - u) * 3).clamp(0, 1),
      );
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(phase + spin * u);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset.zero,
            width: width,
            height: width * (i % 3 == 0 ? 1 : 1.9),
          ),
          const Radius.circular(1.3),
        ),
        brush,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(ConfettiPainter old) =>
      old.progress != progress || old.tones.first != tones.first;
}
