import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:verbario/crossword.dart';
import 'package:verbario/design.dart';
import 'package:verbario/game.dart';
import 'package:verbario/home.dart';
import 'package:verbario/journal.dart';
import 'package:verbario/lexicon.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(Journal.channel, (_) async => null);
  });
  const examples = [
    'soglia',
    'trama',
    'rugiada',
    'argine',
    'radura',
    'nitore',
    'scorcio',
    'meriggio',
    'quiete',
    'riverbero',
  ];
  test('Gli incroci coincidono e ogni sequenza appartiene a un indizio', () {
    for (var seed = 0; seed < 70; seed++) {
      final p = generatePuzzle(examples, 7, seed);
      expect(p.slots.length, greaterThanOrEqualTo(5));
      final cells = <Cell, List<(Slot, String)>>{};
      for (final slot in p.slots) {
        expect(examples, contains(slot.word));
        for (var i = 0; i < slot.answer.length; i++) {
          (cells[slot.at(i)] ??= []).add((slot, slot.answer[i]));
        }
      }
      for (final cell in cells.values) {
        expect(cell.map((v) => v.$2).toSet().length, 1);
        expect(cell.map((v) => v.$1.vertical).toSet().length, cell.length);
      }
      for (final pos in cells.keys) {
        for (final v in [true, false]) {
          final dx = v ? 0 : 1, dy = v ? 1 : 0;
          if (cells.containsKey((pos.$1 - dx, pos.$2 - dy))) continue;
          var n = 1;
          while (cells.containsKey((pos.$1 + dx * n, pos.$2 + dy * n))) {
            n++;
          }
          if (n > 1) {
            expect(
              p.slots.any(
                (s) =>
                    s.at(0) == pos && s.vertical == v && s.answer.length == n,
              ),
              isTrue,
            );
          }
        }
      }
    }
  });
  test(
    'Il calendario non ripete le voci e usa il giorno civile locale',
    () async {
      final l = await Lexicon.open();
      final period = l.first.length + l.pool.length;
      expect(
        {for (var i = 0; i < period; i++) l.scheduled(i, 0, 3271)}.length,
        period,
      );
      expect(
        civilDay(DateTime(2026, 3, 30)) - civilDay(DateTime(2026, 3, 29)),
        1,
      );
      expect(l.words.length, 30000);
      expect(l.search('QUIE'), contains('quiete'));
      expect(l.search('È').first, 'è');
      expect(l.search('àncora').first, 'àncora');
      expect(l.search('ancora').take(2), ['ancora', 'àncora']);
      expect((await l.entry('casa')).source, 'original');
      expect((await l.entry('porta')).pos, 'sostantivo');
      final folded = generatePuzzle(['ancora', 'àncora', 'corona'], 3, 5);
      expect(
        folded.slots.map((s) => s.answer).toSet().length,
        folded.slots.length,
      );
    },
  );
  test('Visite, temi e schema persistono alla riapertura', () async {
    SharedPreferences.setMockInitialValues({});
    final j = await Journal.open(at: DateTime(2026, 6, 1));
    for (var i = 1; i <= 5; i++) {
      await j.visit(DateTime(2026, 6, i));
    }
    await j.setting('palette', 'Lavanda');
    expect(j.collected.length, 5);
    expect(j.level, 0);
    final slots = j.getOrCreate().slots;
    expect(slots.length, greaterThanOrEqualTo(2));
    j.game['ink']['0,0'] = 'S';
    await j.save();
    final again = await Journal.open(at: DateTime(2026, 6, 4));
    expect(again.collected.length, 5);
    expect(again.palette, 'Lavanda');
    expect(
      again.getOrCreate().slots.map((s) => s.word),
      slots.map((s) => s.word),
    );
    expect(again.game['ink']['0,0'], 'S');
    await again.finish();
    await again.finish();
    expect(again.completed, 1);
  });
  testWidgets(
    'Uno schema personale si completa da tastiera e propone il successivo',
    (t) async {
      SharedPreferences.setMockInitialValues({});
      final journal = await t.runAsync(() async {
        final j = await Journal.open(at: DateTime(2026, 9, 1));
        for (var day = 2; day <= 6; day++) {
          await j.visit(DateTime(2026, 9, day));
        }
        await Future.wait(j.collected.map(j.lex.entry));
        return j;
      });
      final j = journal!;
      final puzzle = j.getOrCreate();
      await t.binding.setSurfaceSize(const Size(800, 1400));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.pumpWidget(
        MaterialApp(
          theme: makeTheme('Salvia', false),
          home: Play(j: j, puzzle: puzzle, sample: false),
        ),
      );
      await t.pumpAndSettle();
      for (final entry in puzzle.letters.entries) {
        final (x, y) = entry.key;
        final label = 'Casella ${y + 1}, ${x + 1},';
        final tile = find.byWidgetPredicate(
          (w) => w is Semantics && (w.properties.label ?? '').startsWith(label),
        );
        await t.tap(tile);
        final letter = entry.value.toLowerCase();
        await t.sendKeyEvent(
          LogicalKeyboardKey.findKeyByKeyId(letter.codeUnitAt(0))!,
          character: letter,
        );
        await t.pump();
      }
      await t.tap(find.text('Verifica'));
      await t.pumpAndSettle();
      expect(find.text('Schema completato'), findsOneWidget);
      expect(j.completed, 1);
      await t.tap(find.text('Nuovo schema'));
      await t.pumpAndSettle();
      expect(find.text('Schema 2'), findsOneWidget);
      expect(j.game['ink'], isEmpty);
      expect(j.game['won'], isFalse);
    },
  );
  testWidgets('Dal calendario si consulta una voce futura senza sbloccarla', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final j = await t.runAsync(() => Journal.open(at: DateTime(2026, 12, 15)));
    final other = ['trama', 'quiete'].firstWhere((w) => w != j!.today);
    await t.runAsync(() async {
      await j!.lex.entry(j.today);
      await j.lex.entry(other);
    });
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('it'),
        supportedLocales: const [Locale('it')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: makeTheme('Salvia', false),
        home: Home(j: j!),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Verbario'), findsOneWidget);
    await t.tap(find.byTooltip('Apri menu'));
    await t.pumpAndSettle();
    await t.tap(find.text('Dizionario'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(EditableText), other);
    await t.pumpAndSettle();
    await t.tap(find.text(titleCase(other)).first);
    await t.pumpAndSettle();
    expect(find.text('Voce del dizionario'), findsOneWidget);
    expect(j.collected.length, 1);
  });
}
