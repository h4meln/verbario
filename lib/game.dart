import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'crossword.dart';
import 'design.dart';
import 'journal.dart';
import 'lexicon.dart';
import 'puzzle_feedback.dart';
import 'main.dart';

class Crosswords extends StatelessWidget {
  const Crosswords({super.key, required this.j});
  final Journal j;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: j,
    builder: (ctx, _) {
      final level = j.level, next = j.nextThreshold;
      return Scaffold(
        appBar: AppBar(title: const Text('Cruciverba')),
        body: SafeArea(
          child: SingleChildScrollView(
            child: PageBody(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(23, 14, 23, 45),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('ENIGMISTICA', style: smallCaps(ctx)),
                    const SizedBox(height: 8),
                    Text('Incroci di parole', style: display(ctx, 45)),
                    const SizedBox(height: 14),
                    Text(
                      'Ritrova le parole del tuo almanacco attraverso le definizioni che hai letto.',
                      style: TextStyle(
                        height: 1.55,
                        fontSize: 16,
                        color: colors(ctx).onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 24),
                    Container(
                      padding: const EdgeInsets.all(21),
                      decoration: BoxDecoration(
                        color: colors(ctx).primary.withValues(alpha: .075),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Icon(
                            level < 0
                                ? Icons.grid_on_outlined
                                : Icons.edit_outlined,
                            color: colors(ctx).primary,
                            size: 35,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            level < 0 ? 'Il tuo primo schema' : levels[level],
                            textAlign: TextAlign.center,
                            style: display(ctx, 32),
                          ),
                          const SizedBox(height: 9),
                          Text(
                            level < 0
                                ? 'Raccogli 5 parole del giorno per giocare con il tuo vocabolario.'
                                : 'Livello ${level + 1} · Fino a ${targets[level]} parole per schema.',
                            textAlign: TextAlign.center,
                          ),
                          if (next != null) ...[
                            const SizedBox(height: 19),
                            LinearProgressIndicator(
                              value: j.collected.length / next,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '${j.collected.length} / $next parole',
                              textAlign: TextAlign.center,
                            ),
                          ],
                          const SizedBox(height: 14),
                          Align(
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                sizeVariant: ButtonSizeVariant.medium,
                                shapeVariant: ButtonShapeVariant.round,
                              ),
                              iconAlignment: IconAlignment.end,
                              onPressed: () async {
                                final sample = level < 0;
                                final puzzle = sample
                                    ? generatePuzzle(
                                        [
                                          'soglia',
                                          'trama',
                                          'rugiada',
                                          'argine',
                                          'radura',
                                        ],
                                        4,
                                        27,
                                      )
                                    : j.getOrCreate();
                                if (puzzle.slots.length < 2) {
                                  ScaffoldMessenger.of(ctx).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Servono altre parole con lettere in comune.',
                                      ),
                                    ),
                                  );
                                  return;
                                }
                                await openPage(
                                  ctx,
                                  Play(j: j, puzzle: puzzle, sample: sample),
                                );
                              },
                              icon: const Icon(Icons.arrow_forward_rounded),
                              label: Text(
                                level < 0
                                    ? 'Prova un esempio'
                                    : j.data['puzzle'] == null
                                    ? 'Inizia lo schema'
                                    : 'Apri il tuo schema',
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 28),
                    Text('I livelli', style: display(ctx, 31)),
                    const SizedBox(height: 8),
                    for (final (i, name) in levels.indexed)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          i <= level
                              ? Icons.check_circle_outline
                              : Icons.lock_outline,
                          size: 21,
                        ),
                        title: Text(name),
                        subtitle: Text('Da ${thresholds[i]} parole'),
                        trailing: Text('Livello ${i + 1}'),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

class Play extends StatefulWidget {
  const Play({
    super.key,
    required this.j,
    required this.puzzle,
    required this.sample,
  });
  final Journal j;
  final Puzzle puzzle;
  final bool sample;
  @override
  State<Play> createState() => _PlayState();
}

class _PlayState extends State<Play> with TickerProviderStateMixin {
  late Puzzle p;
  late Map<String, dynamic> ink;
  late Future<Map<String, Entry>> entries;
  int active = 0, position = 0, hints = 0;
  bool won = false;
  final invalid = <Cell>{};
  final scroll = ScrollController();
  late final pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 430),
  );
  late final confetti = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );
  bool get reducedMotion => MediaQuery.disableAnimationsOf(context);
  bool get solved =>
      p.letters.entries.every((e) => ink[cellKey(e.key)] == e.value);

  final focus = FocusNode();
  Slot get slot => p.slots[active];
  int get limit =>
      widget.sample ? 3 : math.max(1, 5 - (widget.j.game['level'] as int));
  @override
  void initState() {
    super.initState();
    load(widget.puzzle);
  }

  void load(Puzzle puzzle) {
    p = puzzle;
    ink = widget.sample ? <String, dynamic>{} : widget.j.game['ink'];
    won = !widget.sample && widget.j.game['won'] == true;
    hints = widget.sample ? 0 : widget.j.game['hints'];
    active = 0;
    position = 0;
    invalid.clear();
    pulse.reset();
    confetti.reset();
    entries = Future.wait(p.slots.map((s) => widget.j.lex.entry(s.word)))
        .then((all) => {for (final e in all) e.word: e});
  }

  @override
  void dispose() {
    pulse.dispose();
    confetti.dispose();
    scroll.dispose();
    focus.dispose();
    super.dispose();
  }

  void save() {
    if (!widget.sample) {
      widget.j.game['hints'] = hints;
      widget.j.save();
    }
  }

  void put(String ch) {
    if (won) return;
    setState(() {
      if (ch == '⌫') {
        if (!ink.containsKey(cellKey(slot.at(position))) && position > 0) {
          position--;
        }
        invalid.remove(slot.at(position));
        ink.remove(cellKey(slot.at(position)));
      } else {
        invalid.remove(slot.at(position));
        ink[cellKey(slot.at(position))] = ch;
        if (position < slot.answer.length - 1) position++;
      }
    });
    if (ink.length >= p.letters.length && solved) {
      finish();
    } else {
      save();
    }
  }

  void select(int i) {
    setState(() {
      active = i;
      position = 0;
      while (position < slot.answer.length - 1 &&
          ink.containsKey(cellKey(slot.at(position)))) {
        position++;
      }
    });
    focus.requestFocus();
  }

  void tapCell(Cell cell) {
    final list = p.slots
        .where((s) => List.generate(s.answer.length, s.at).contains(cell))
        .toList();
    var s = list.contains(slot) ? slot : list.first;
    if (cell == slot.at(position) && list.length > 1) {
      s = list.firstWhere((other) => other != slot);
    }
    setState(() {
      active = p.slots.indexOf(s);
      position = List.generate(s.answer.length, s.at).indexOf(cell);
    });
    focus.requestFocus();
  }

  void finish() {
    if (won) return;
    setState(() {
      won = true;
      invalid.clear();
    });
    pulse.stop();
    if (!widget.sample) {
      widget.j.game['hints'] = hints;
      widget.j.finish();
    }
    if (!reducedMotion) confetti.forward(from: 0);
    if (scroll.hasClients) {
      if (reducedMotion) {
        scroll.jumpTo(0);
      } else {
        scroll.animateTo(
          0,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOut,
        );
      }
    }
  }

  void check() {
    if (won) return;
    if (solved) {
      finish();
      return;
    }
    setState(() {
      invalid.clear();
      invalid.addAll(
        p.letters.keys.where((cell) => ink[cellKey(cell)] != p.letters[cell]),
      );
    });
    if (!reducedMotion) pulse.forward(from: 0);
  }

  void next() {
    if (widget.sample) {
      Navigator.pop(context);
      return;
    }
    final previous = widget.j.data.remove('puzzle');
    final puzzle = widget.j.getOrCreate();
    if (puzzle.slots.length < 2) {
      widget.j.data['puzzle'] = previous;
      return;
    }
    setState(() => load(puzzle));
    focus.requestFocus();
  }

  @override
  Widget build(BuildContext ctx) {
    final c = colors(ctx), current = slot.at(position);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.sample
              ? 'Schema di esempio'
              : 'Schema ${widget.j.completed + (won ? 0 : 1)}',
        ),
      ),
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: Focus(
                focusNode: focus,
                autofocus: true,
                onKeyEvent: (_, ev) {
                  if (won || ev is! KeyDownEvent) return KeyEventResult.ignored;
                  final ch = fold(ev.character ?? '').toUpperCase();
                  if (RegExp(r'^[A-Z]$').hasMatch(ch)) {
                    put(ch);
                    return KeyEventResult.handled;
                  }
                  if (ev.logicalKey == LogicalKeyboardKey.backspace) {
                    put('⌫');
                    return KeyEventResult.handled;
                  }
                  return KeyEventResult.ignored;
                },
                child: FutureBuilder<Map<String, Entry>>(
                  key: ObjectKey(p),
                  future: entries,
                  builder: (ctx, s) {
                    if (!s.hasData) {
                      return const Center(
                        child: LoadingIndicator(semanticsLabel: 'Caricamento'),
                      );
                    }
                    return SingleChildScrollView(
                      controller: scroll,
                      child: PageBody(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(14, 8, 14, 28),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (won)
                                WinCard(
                                  words: p.slots.length,
                                  sample: widget.sample,
                                  onNext: next,
                                ),
                              LayoutBuilder(
                                builder: (ctx, b) {
                                  final side = math.min(
                                    45.0,
                                    math.min(
                                      b.maxWidth / p.width,
                                      390 / p.height,
                                    ),
                                  );
                                  final height = side * p.height;
                                  return SizedBox(
                                    height: math.max(120.0, height),
                                    child: InteractiveViewer(
                                      minScale: 1,
                                      maxScale: math.max(3.0, 60 / side),
                                      constrained: false,
                                      alignment: Alignment.topLeft,
                                      boundaryMargin: const EdgeInsets.all(10),
                                      child: SizedBox(
                                        width: p.width * side,
                                        height: height,
                                        child: Stack(
                                          children: [
                                            for (final cell in p.letters.keys)
                                              Positioned(
                                                left: cell.$1 * side,
                                                top: cell.$2 * side,
                                                width: side,
                                                height: side,
                                                child: Semantics(
                                                  button: true,
                                                  label:
                                                      'Casella ${cell.$2 + 1}, ${cell.$1 + 1}, ${ink[cellKey(cell)] ?? "vuota"}${invalid.contains(cell) ? ", da rivedere" : ""}',
                                                  child: GestureDetector(
                                                    onTap: () => tapCell(cell),
                                                    child: CrosswordTile(
                                                      side: side,
                                                      active:
                                                          !won &&
                                                          cell == current,
                                                      inWord:
                                                          !won &&
                                                          List.generate(
                                                            slot.answer.length,
                                                            slot.at,
                                                          ).contains(cell),
                                                      invalid: invalid.contains(
                                                        cell,
                                                      ),
                                                      pulse: pulse,
                                                      number: p.numbers[cell],
                                                      letter:
                                                          ink[cellKey(cell)] ??
                                                          '',
                                                    ),
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  IconButton(
                                    tooltip: 'Indizio precedente',
                                    onPressed: () =>
                                        select((active - 1) % p.slots.length),
                                    icon: const Icon(Icons.chevron_left),
                                  ),
                                  Expanded(
                                    child: Text(
                                      '${p.numbers[slot.at(0)]} · ${slot.vertical ? 'VERTICALE' : 'ORIZZONTALE'} · ${slot.answer.length}',
                                      textAlign: TextAlign.center,
                                      style: smallCaps(ctx),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Indizio successivo',
                                    onPressed: () =>
                                        select((active + 1) % p.slots.length),
                                    icon: const Icon(Icons.chevron_right),
                                  ),
                                ],
                              ),
                              Text(
                                s.requireData[slot.word]!.clue,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 17,
                                  height: 1.4,
                                ),
                              ),
                              if (!won) ...[
                                const SizedBox(height: 14),
                                for (final line in [
                                  'QWERTYUIOP',
                                  'ASDFGHJKL',
                                  'ZXCVBNM⌫',
                                ])
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      for (final ch in line.split(''))
                                        Flexible(
                                          child: Padding(
                                            padding: const EdgeInsets.all(1.3),
                                            child: Material(
                                              color: c.surfaceContainerHighest,
                                              borderRadius:
                                                  BorderRadius.circular(5),
                                              child: InkWell(
                                                onTap: () => put(ch),
                                                child: ConstrainedBox(
                                                  constraints:
                                                      const BoxConstraints(
                                                        maxWidth: 47,
                                                        minHeight: 44,
                                                      ),
                                                  child: Center(
                                                    child: ch == '⌫'
                                                        ? const Icon(
                                                            Icons
                                                                .backspace_outlined,
                                                            size: 18,
                                                            semanticLabel: 'Cancella lettera',
                                                          )
                                                        : Text(
                                                            ch,
                                                            style:
                                                                const TextStyle(
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w600,
                                                                ),
                                                          ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                const SizedBox(height: 10),
                                Wrap(
                                  alignment: WrapAlignment.center,
                                  spacing: 9,
                                  children: [
                                    TextButton.icon(
                                      icon: const Icon(Icons.lightbulb_outline),
                                      label: Text('Aiuto ${limit - hints}'),
                                      onPressed: hints >= limit
                                          ? null
                                          : () {
                                              final i =
                                                  List.generate(
                                                    slot.answer.length,
                                                    (i) => i,
                                                  ).firstWhere(
                                                    (i) =>
                                                        ink[cellKey(
                                                          slot.at(i),
                                                        )] !=
                                                        slot.answer[i],
                                                    orElse: () => -1,
                                                  );
                                              if (i >= 0) {
                                                position = i;
                                                hints++;
                                                put(slot.answer[i]);
                                              }
                                            },
                                    ),
                                    FilledButton(
                                      onPressed: check,
                                      child: const Text('Verifica'),
                                    ),
                                  ],
                                ),
                              ],
                              const SizedBox(height: 15),
                              const Divider(),
                              ExpansionTile(
                                title: const Text('Tutte le definizioni'),
                                children: [
                                  for (final (i, slt) in p.slots.indexed)
                                    ListTile(
                                      selected: i == active,
                                      leading: Text(
                                        '${p.numbers[slt.at(0)]}${slt.vertical ? 'V' : 'O'}',
                                      ),
                                      title: Text(
                                        s.requireData[slt.word]!.clue,
                                      ),
                                      onTap: () => select(i),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: CustomPaint(
                    painter: ConfettiPainter(confetti, [
                      c.primary,
                      c.tertiary,
                      const Color(0xffedb439),
                      const Color(0xffe78191),
                      const Color(0xff71baba),
                    ]),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
