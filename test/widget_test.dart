import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:verbario/crossword.dart';
import 'package:verbario/design.dart';
import 'package:verbario/game.dart';
import 'package:verbario/home.dart';
import 'package:verbario/puzzle_feedback.dart';
import 'package:verbario/reminder_clock.dart';
import 'package:verbario/settings.dart';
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
    await j.setting('sans', true); // Preference saved by versions up to 1.1.1.
    expect(j.readingFont, sans);
    await j.setting('readingFont', 'Lexend');
    expect(j.collected.length, 5);
    expect(j.level, 0);
    final slots = j.getOrCreate().slots;
    expect(slots.length, greaterThanOrEqualTo(2));
    j.game['ink']['0,0'] = 'S';
    await j.save();
    final again = await Journal.open(at: DateTime(2026, 6, 4));
    expect(again.collected.length, 5);
    expect(again.palette, 'Lavanda');
    expect(again.readingFont, 'Lexend');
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
          theme: makeTheme('Salvia', serif),
          home: Crosswords(j: j),
        ),
      );
      await t.pumpAndSettle();
      final open = find.widgetWithText(FilledButton, 'Apri il tuo schema');
      expect(t.getSize(open).height, greaterThanOrEqualTo(56));
      await t.tap(open);
      await t.pumpAndSettle();
      for (var i = 0; i < 6; i++) {
        await t.tap(find.text('Verifica'));
        await t.pump(const Duration(milliseconds: 40));
      }
      final tiles = find.byType(CrosswordTile);
      expect(
        t.widgetList<CrosswordTile>(tiles).where((tile) => tile.invalid).length,
        puzzle.letters.length,
      );
      expect(find.byType(SnackBar), findsNothing);
      final pos = puzzle.letters.keys.first;
      final selected = find.byWidgetPredicate(
        (w) =>
            w is Semantics &&
            (w.properties.label ?? '').startsWith(
              'Casella ${pos.$2 + 1}, ${pos.$1 + 1},',
            ),
      );
      await t.tap(selected);
      final wrong = puzzle.letters[pos] == 'X' ? 'z' : 'x';
      await t.sendKeyEvent(
        LogicalKeyboardKey.findKeyByKeyId(wrong.codeUnitAt(0))!,
        character: wrong,
      );
      await t.tap(find.text('Verifica'));
      await t.pumpAndSettle();
      expect(
        t
            .widgetList<CrosswordTile>(tiles)
            .where((tile) => tile.invalid && tile.letter.isNotEmpty)
            .length,
        1,
      );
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
      await t.pumpAndSettle();
      expect(find.text('Verifica'), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
      expect(find.text('Schema completato'), findsOneWidget);
      expect(j.completed, 1);
      await t.pump(const Duration(seconds: 12));
      expect(find.byType(SnackBar), findsNothing);
      await t.pumpWidget(const SizedBox.shrink());
      await t.pumpWidget(
        MaterialApp(
          home: Play(j: j, puzzle: j.getOrCreate(), sample: false),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('Schema completato'), findsOneWidget);
      final restored = t
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((w) => w.painter)
          .whereType<ConfettiPainter>()
          .single;
      expect(restored.progress.value, 0);
      expect(j.completed, 1);
      await t.tap(find.text('Nuovo schema'));
      await t.pumpAndSettle();
      expect(find.text('Schema 2'), findsOneWidget);
      expect(j.game['ink'], isEmpty);
      expect(j.game['won'], isFalse);
    },
  );
  testWidgets(
    'Personalizzazione, anteprima e fonti sono raggiungibili dalle impostazioni',
    (t) async {
      SharedPreferences.setMockInitialValues({});
      final j = (await t.runAsync(
        () => Journal.open(at: DateTime(2026, 12, 15)),
      ))!;
      await t.binding.setSurfaceSize(const Size(360, 780));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.pumpWidget(
        MaterialApp(
          theme: makeTheme('Salvia', serif),
          home: Settings(j: j),
        ),
      );
      await t.tap(find.text('Personalizza'));
      await t.pumpAndSettle();
      await t.tap(find.text('Temi'));
      await t.pumpAndSettle();
      expect(find.byType(SegmentedButton<double>), findsOneWidget);
      final segment = find.byType(SegmentedButton<double>);
      expect(
        t.widget<SegmentedButton<double>>(segment).expandedInsets,
        EdgeInsets.zero,
      );
      final oled = find.widgetWithText(FilledButton, 'OLED');
      expect(t.getSize(oled).height, greaterThanOrEqualTo(50));
      for (final mode in ['Sistema', 'Chiaro', 'Scuro']) {
        final iconButton = t.widget<IconButton>(
          find
              .widgetWithIcon(
                IconButton,
                {
                  'Sistema': Icons.brightness_auto,
                  'Chiaro': Icons.check,
                  'Scuro': Icons.dark_mode_outlined,
                }[mode]!,
              )
              .first,
        );
        expect(iconButton.style?.shape?.resolve({}), isA<CircleBorder>());
      }
      await t.tap(find.byTooltip('Scuro'));
      await t.pumpAndSettle();
      expect(j.appearance, 'Scuro');
      await t.ensureVisible(find.text('Alto'));
      await t.tap(find.text('Alto'));
      await t.pumpAndSettle();
      expect(j.contrast, 1);
      await t.pageBack();
      await t.pumpAndSettle();
      await t.tap(find.text('Angoli delle schede'));
      await t.pumpAndSettle();
      final slider = find.byType(Slider);
      expect(t.widget<Slider>(slider).divisions, 8);
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Temi'),
        ),
        findsNothing,
      );
      final previousRadius = j.radius;
      await t.drag(slider, const Offset(85, 0));
      await t.pumpAndSettle();
      await t.tap(find.text('Applica'));
      await t.pumpAndSettle();
      expect(j.radius, isNot(previousRadius));
      await t.tap(find.text('Carattere di lettura'));
      await t.pumpAndSettle();
      final dialog = find.byType(AlertDialog);
      expect(
        find.descendant(of: dialog, matching: find.byType(Icon)),
        findsNothing,
      );
      for (final family in readingFonts.keys) {
        expect(
          find.descendant(of: dialog, matching: find.text(family)),
          findsOneWidget,
        );
      }
      final chosen = find.widgetWithText(FilledButton, serif);
      final button = t.widget<FilledButton>(chosen);
      final style = button.defaultStyleOf(t.element(chosen));
      expect(button.isSelected, isTrue);
      expect(
        style.shape!.resolve({WidgetState.selected}),
        isA<StadiumBorder>(),
      );
      expect(style.shape!.resolve({}), isA<RoundedRectangleBorder>());
      await t.tap(find.text('Lora'));
      await t.pumpAndSettle();
      expect(j.readingFont, 'Lora');
      await t.pageBack();
      await t.pumpAndSettle();
      await t.tap(find.text('Informazioni'));
      await t.pumpAndSettle();
      await t.tap(find.text('Fonti e licenze'));
      await t.pumpAndSettle();
      expect(find.text('Wikizionario'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets('Il selettore orario rispetta 12 e 24 ore in italiano', (
    t,
  ) async {
    var use24 = false;
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('it'),
        supportedLocales: const [Locale('it')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => pickReminderTime(
                context,
                const TimeOfDay(hour: 15, minute: 12),
                use24Hours: use24,
              ),
              child: const Text('Orario'),
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    for (final value in [false, true]) {
      use24 = value;
      await t.tap(find.text('Orario'));
      await t.pumpAndSettle();
      expect(find.byType(TimePickerDialog), findsOneWidget);
      expect(find.text('PM'), value ? findsNothing : findsOneWidget);
      final dialogContext = t.element(find.byType(TimePickerDialog));
      final local = MaterialLocalizations.of(dialogContext);
      expect(
        local.formatTimeOfDay(
          const TimeOfDay(hour: 15, minute: 12),
          alwaysUse24HourFormat: value,
        ),
        value ? '15:12' : '3:12 PM',
      );
      await t.tap(find.text('Annulla'));
      await t.pumpAndSettle();
    }
  });
  test(
    'Le icone di sistema rimangono leggibili sulla superficie di ogni tema',
    () {
      for (final palette in palettes.keys) {
        for (final mode in ['Chiaro', 'Scuro', 'OLED']) {
          final colors = makeTheme(
            palette,
            serif,
            appearance: mode,
          ).colorScheme;
          final style = systemBarsFor(colors);
          expect(
            style.systemNavigationBarIconBrightness,
            mode == 'Chiaro' ? Brightness.dark : Brightness.light,
          );
          expect(style.systemNavigationBarContrastEnforced, false);
        }
      }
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
        theme: makeTheme('Salvia', serif),
        home: Home(j: j!),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Verbario'), findsOneWidget);
    await t.tap(find.byTooltip('Apri menu'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 35));
    final menuItem = find.widgetWithText(MenuItemButton, 'Dizionario');
    final entering = t.getCenter(menuItem);
    await t.pumpAndSettle();
    final landed = t.getCenter(menuItem);
    expect(entering.dx, greaterThan(landed.dx + 5));
    expect(entering.dy, closeTo(landed.dy, .1));
    expect(find.byType(MenuItemButton), findsNWidgets(2));
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.byTooltip('Apri menu'), findsOneWidget);
    expect(find.byType(MenuItemButton), findsNothing);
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
