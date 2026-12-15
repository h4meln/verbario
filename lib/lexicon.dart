import 'dart:convert';

import 'package:flutter/services.dart';

const months = [
  'gennaio',
  'febbraio',
  'marzo',
  'aprile',
  'maggio',
  'giugno',
  'luglio',
  'agosto',
  'settembre',
  'ottobre',
  'novembre',
  'dicembre',
];
const weekdays = [
  'lunedì',
  'martedì',
  'mercoledì',
  'giovedì',
  'venerdì',
  'sabato',
  'domenica',
];
String titleCase(String text) =>
    text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);
String fold(String text) {
  const accented = 'àáèéìíòóùú';
  const base = 'aaeeiioouu';
  return text.toLowerCase().replaceAllMapped(
    RegExp('[àáèéìíòóùú]'),
    (m) => base[accented.indexOf(m[0]!)],
  );
}

int civilDay(DateTime d) =>
    DateTime.utc(d.year, d.month, d.day).difference(DateTime.utc(1970)).inDays;
DateTime fromDay(int day) => DateTime.utc(1970).add(Duration(days: day));

class Entry {
  Entry(Map<String, dynamic> data)
    : word = data['w'],
      pos = data['p'],
      meaning = data['d'],
      source = data['s'],
      clue = data['c'] ?? data['d'],
      example = data['e'],
      etymology = data['ety'],
      wiki = data['wiki'],
      otherSenses = [
        for (final item in data['alt'] ?? [])
          (item['p'] as String, item['d'] as String),
      ],
      wordnet = data['wn'] as Map<String, dynamic>?,
      crusca = data['cr'] as Map<String, dynamic>?,
      historical = [
        for (final item in data['tom'] ?? [])
          (
            item[0] as int,
            List<String>.from(item[1]),
            item.length > 2 ? item[2] as String : null,
          ),
      ],
      ipa = data['ipa'];
  final String word, pos, meaning, source, clue;
  final String? example, ipa, etymology, wiki;
  final Map<String, dynamic>? wordnet, crusca;
  final List<(String, String)> otherSenses;
  final List<(int, List<String>, String?)> historical;
}

class Lexicon {
  Lexicon(this.words, this.first, this.pool, this.counts)
    : ids = {for (final (i, w) in words.indexed) w: i},
      folded = words.map(fold).toList(growable: false);
  final List<String> words, folded;
  final List<int> first, pool;
  final Map<String, int> ids, counts;
  final Map<int, List<Entry>> _parts = {};
  final Map<int, Future<List<Entry>>> _loading = {};
  static Future<Lexicon> open() async {
    final files = await Future.wait(
      [
        'index',
        'calendar',
        'manifest',
      ].map((f) => rootBundle.loadString('assets/lexicon/$f.json')),
    );
    final calendar = jsonDecode(files[1]);
    return Lexicon(
      List<String>.from(jsonDecode(files[0])),
      List<int>.from(calendar['first']),
      List<int>.from(calendar['pool']),
      Map<String, int>.from(jsonDecode(files[2])['sources']),
    );
  }

  Future<Entry> entry(String word) async {
    final id = ids[word]!;
    final part = id ~/ 256;
    final loaded = _parts[part];
    if (loaded != null) return loaded[id % 256];
    final page = await (_loading[part] ??= _loadPart(part));
    return page[id % 256];
  }

  Future<List<Entry>> _loadPart(int part) async {
    try {
      final text = await rootBundle.loadString(
        'assets/lexicon/part-$part.json',
      );
      return _parts[part] = (jsonDecode(text) as List)
          .map((r) => Entry(r))
          .toList(growable: false);
    } finally {
      _loading.remove(part);
    }
  }

  String scheduled(int day, int anchor, int seed) {
    final elapsed = (day - anchor) % (first.length + pool.length);
    final list = elapsed < first.length ? first : pool;
    final offset = elapsed < first.length ? elapsed : elapsed - first.length;
    return words[list[(seed + offset) % list.length]];
  }

  List<String> search(String query) {
    final spelling = query.trim().toLowerCase();
    final q = fold(spelling);
    if (q.isEmpty) return words;
    final same = <String>[], prefix = <String>[], rest = <String>[];
    for (var i = 0; i < words.length; i++) {
      if (words[i] == spelling) continue;
      if (folded[i] == q) {
        same.add(words[i]);
      } else if (folded[i].startsWith(q)) {
        prefix.add(words[i]);
      } else if (folded[i].contains(q)) {
        rest.add(words[i]);
      }
    }
    return [
      if (ids.containsKey(spelling)) spelling,
      ...same,
      ...prefix,
      ...rest,
    ];
  }
}
