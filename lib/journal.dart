import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'crossword.dart';
import 'lexicon.dart';
import 'reading_font.dart';

class Journal extends ChangeNotifier {
  Journal(this.lex, this.prefs, this.data);
  final Lexicon lex;
  int? systemAccent;
  final SharedPreferences prefs;
  final Map<String, dynamic> data;
  static const channel = MethodChannel('it.verbario/almanacco');
  static const key = 'journal.v1';
  Future<void> _pending = Future.value();
  Map<String, dynamic> get days => data['days'];
  List<MapEntry<String, dynamic>> get history =>
      days.entries
          .where(
            (e) => lex.ids.containsKey(e.value) && int.tryParse(e.key) != null,
          )
          .toList()
        ..sort((a, b) => int.parse(b.key).compareTo(int.parse(a.key)));
  Set<String> get collected =>
      days.values.whereType<String>().where(lex.ids.containsKey).toSet();
  String get palette => data['palette'] ?? 'Salvia';
  String get appearance => data['appearance'] ?? 'Chiaro';
  bool get dynamicColors => data['dynamicColors'] ?? false;
  double get contrast => (data['contrast'] as num? ?? 0).toDouble();
  double get radius => (data['radius'] as num? ?? 32).toDouble();
  bool get compact => data['compact'] ?? false;
  bool get clock24 => data['clock24'] ?? true;
  String get readingFont {
    final saved = data['readingFont'];
    if (saved is String && readingFonts.containsKey(saved)) return saved;
    return data['sans'] == true ? sans : serif;
  }

  int get completed => data['completed'] ?? 0;
  bool get reminder => data['reminder'] ?? false;
  int get minute => data['minute'] ?? 540;
  int get level => thresholds.lastIndexWhere((i) => collected.length >= i);
  int? get nextThreshold =>
      level + 1 < thresholds.length ? thresholds[level + 1] : null;
  String today = '';
  int day = 0;
  static Future<Journal> open({DateTime? at}) async {
    final lex = await Lexicon.open(),
        prefs = await SharedPreferences.getInstance();
    final now = at ?? DateTime.now(), old = prefs.getString(key);
    final data = old == null
        ? <String, dynamic>{
            'seed': Random.secure().nextInt(1 << 30),
            'anchor': civilDay(now),
            'days': <String, dynamic>{},
          }
        : Map<String, dynamic>.from(jsonDecode(old));
    if (!data.containsKey('appearance')) {
      final oldPalette = data['palette'];
      data['appearance'] = switch (oldPalette) {
        'Sistema' || 'Personalizzato' => 'Sistema',
        'Notte' => 'Scuro',
        'OLED' => 'OLED',
        _ => 'Chiaro',
      };
      data['dynamicColors'] = oldPalette == 'Sistema';
      if (['Sistema', 'Notte', 'OLED'].contains(oldPalette)) {
        data['palette'] = 'Salvia';
      }
    }
    final j = Journal(lex, prefs, data);
    await j.visit(now);
    return j;
  }

  Future<void> visit(DateTime date) async {
    final n = civilDay(date);
    if (today.isNotEmpty && n == day) return;
    day = n;
    final k = n.toString();
    var word = days[k] as String?;
    if (word == null || !lex.ids.containsKey(word)) {
      word = lex.scheduled(n, data['anchor'], data['seed']);
      final owned = collected;
      for (
        var d = 1;
        owned.contains(word) && d < lex.first.length + lex.pool.length;
        d++
      ) {
        word = lex.scheduled(n + d, data['anchor'], data['seed']);
      }
      days[k] = word;
    }
    today = word!;
    await save();
    if (!kIsWeb &&
        [
          TargetPlatform.android,
          TargetPlatform.iOS,
        ].contains(defaultTargetPlatform)) {
      await channel.invokeMethod('calendar', {
        'anchor': data['anchor'],
        'seed': data['seed'],
        'day': n,
        'word': today,
      });
    }
  }

  Future<void> save() {
    final snapshot = jsonEncode(data);
    notifyListeners();
    final write = _pending.then((_) async {
      if (!await prefs.setString(key, snapshot)) {
        throw StateError('Salvataggio locale non riuscito');
      }
    });
    _pending = write.catchError((Object _) {});
    return write;
  }

  Future<void> setting(String key, dynamic value) async {
    data[key] = value;
    await save();
  }

  Future<bool> setReminder(bool on, int at) async {
    final ok =
        await channel.invokeMethod<bool>('reminder', {
          'on': on,
          'minute': at,
        }) ??
        false;
    if (!ok) return false;
    data['reminder'] = on;
    data['minute'] = at;
    await save();
    return true;
  }

  Puzzle getOrCreate() {
    final active = data['puzzle'];
    if (active != null &&
        (active['slots'] as List).every((r) => lex.ids.containsKey(r[0]))) {
      return Puzzle(
        (active['slots'] as List).map((r) => Slot.read(r)).toList(),
      );
    }
    data.remove('puzzle');
    final puzzle = generatePuzzle(
      collected,
      targets[level],
      data['seed'] + completed * 733 + collected.length,
    );
    if (puzzle.slots.length >= 2) {
      data['puzzle'] = {
        'slots': puzzle.slots.map((s) => s.toJson()).toList(),
        'ink': <String, dynamic>{},
        'level': level,
        'hints': 0,
        'won': false,
      };
      save();
    }
    return puzzle;
  }

  Map<String, dynamic> get game => data['puzzle'];
  Future<void> finish() async {
    if (game['won'] == true) return;
    game['won'] = true;
    data['completed'] = completed + 1;
    await save();
  }
}
