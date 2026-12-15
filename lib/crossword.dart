import 'dart:math';

import 'lexicon.dart';

const thresholds = [5, 10, 20, 35, 50, 100];
const targets = [4, 7, 10, 14, 20, 28];
const levels = [
  'Principiante',
  'Curioso',
  'Esploratore',
  'Esperto',
  'Erudito',
  'Maestro',
];
typedef Cell = (int, int);
String cellKey(Cell cell) => '${cell.$1},${cell.$2}';

class Slot {
  Slot(this.word, this.x, this.y, this.vertical);
  final String word;
  final int x, y;
  final bool vertical;
  String get answer => fold(word).toUpperCase();
  Cell at(int i) => (x + (vertical ? 0 : i), y + (vertical ? i : 0));
  List<dynamic> toJson() => [word, x, y, vertical];
  static Slot read(List row) => Slot(row[0], row[1], row[2], row[3]);
}

class Puzzle {
  Puzzle(this.slots) {
    for (final s in slots) {
      for (var i = 0; i < s.answer.length; i++) {
        letters[s.at(i)] = s.answer[i];
      }
    }
    final starts = slots.map((s) => s.at(0)).toSet().toList()
      ..sort(
        (a, b) => a.$2 != b.$2 ? a.$2.compareTo(b.$2) : a.$1.compareTo(b.$1),
      );
    for (final (i, c) in starts.indexed) {
      numbers[c] = i + 1;
    }
  }
  final List<Slot> slots;
  final Map<Cell, String> letters = {};
  final Map<Cell, int> numbers = {};
  int get width => letters.keys.map((c) => c.$1).reduce(max) + 1;
  int get height => letters.keys.map((c) => c.$2).reduce(max) + 1;
}

Puzzle generatePuzzle(Iterable<String> vocabulary, int target, int seed) {
  final random = Random(seed);
  final distinct = <String>{};
  final bank =
      vocabulary
          .where((w) {
            final answer = fold(w);
            return RegExp(r'^[a-z]{3,15}$').hasMatch(answer) &&
                distinct.add(answer);
          })
          .toSet()
          .toList()
        ..sort();
  if (bank.isEmpty) return Puzzle([]);
  List<Slot> best = [];
  for (var attempt = 0; attempt < 14; attempt++) {
    bank.shuffle(random);
    final candidates = bank.take(max(60, target * 4)).toList();
    final placed = [Slot(candidates.removeLast(), 0, 0, false)];
    final occupied = <Cell, String>{},
        horizontal = <Cell>{},
        vertical = <Cell>{};
    void mark(Slot s) {
      for (var i = 0; i < s.answer.length; i++) {
        final c = s.at(i);
        occupied[c] = s.answer[i];
        (s.vertical ? vertical : horizontal).add(c);
      }
    }

    mark(placed.first);
    while (placed.length < target) {
      Slot? choice;
      for (final word in candidates) {
        final answer = fold(word).toUpperCase();
        final anchors = placed.toList()..shuffle(random);
        for (final anchor in anchors) {
          for (var j = 0; j < anchor.answer.length && choice == null; j++) {
            final c = anchor.at(j);
            for (var k = 0; k < answer.length; k++) {
              if (answer[k] != anchor.answer[j]) continue;
              final v = !anchor.vertical;
              final s = Slot(word, c.$1 - (v ? 0 : k), c.$2 - (v ? k : 0), v);
              if (occupied.containsKey(s.at(-1)) ||
                  occupied.containsKey(s.at(answer.length))) {
                continue;
              }
              var valid = true;
              for (var n = 0; n < answer.length && valid; n++) {
                final p = s.at(n), old = occupied[p];
                if (old != null) {
                  valid =
                      old == answer[n] &&
                      !(v ? vertical : horizontal).contains(p);
                } else {
                  valid =
                      !occupied.containsKey((
                        p.$1 + (v ? 1 : 0),
                        p.$2 + (v ? 0 : 1),
                      )) &&
                      !occupied.containsKey((
                        p.$1 - (v ? 1 : 0),
                        p.$2 - (v ? 0 : 1),
                      ));
                }
              }
              if (valid) {
                choice = s;
                break;
              }
            }
          }
          if (choice != null) break;
        }
        if (choice != null) break;
      }
      if (choice == null) break;
      placed.add(choice);
      mark(choice);
      candidates.remove(choice.word);
    }
    if (placed.length > best.length) best = placed;
    if (best.length >= target) break;
  }
  final minX = best.map((s) => s.x).reduce(min),
      minY = best.map((s) => s.y).reduce(min);
  return Puzzle(
    best.map((s) => Slot(s.word, s.x - minX, s.y - minY, s.vertical)).toList(),
  );
}
