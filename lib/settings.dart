import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'design.dart';
import 'journal.dart';
import 'lexicon.dart';
import 'library.dart';
import 'main.dart';
import 'reminder_clock.dart';

enum SettingsPage {
  home('Impostazioni'),
  customize('Personalizza'),
  theme('Temi'),
  daily('Promemoria e widget'),
  stats('Statistiche'),
  about('Informazioni'),
  sources('Fonti e licenze'),
  contact('Contatti');

  const SettingsPage(this.title);
  final String title;
}

class Settings extends StatefulWidget {
  const Settings({super.key, required this.j, this.page = SettingsPage.home});
  final Journal j;
  final SettingsPage page;
  @override
  State<Settings> createState() => _SettingsState();
}

class _SettingsState extends State<Settings> {
  Journal get j => widget.j;
  ColorScheme get c => colors(context);
  bool busy = false;
  bool get android =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  bool get native =>
      android || (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS);
  bool manualWidget = false;
  void go(SettingsPage page) => openPage(context, Settings(j: j, page: page));

  Widget group(List<Widget> rows, {Color? color, double? radius}) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: ListTileTheme(
      data: ListTileThemeData(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
        minTileHeight: j.compact ? 58 : 72,
        horizontalTitleGap: 12,
        titleTextStyle: Theme.of(context).textTheme.titleMedium
            ?.copyWith(color: c.onSurface, fontWeight: FontWeight.w600),
        subtitleTextStyle: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: c.primary),
      ),
      child: Column(
        children: [
          for (final (index, row) in rows.indexed) ...[
            if (index > 0) const SizedBox(height: 3),
            Card.filled(
              margin: EdgeInsets.zero,
              clipBehavior: Clip.antiAlias,
              color: color ?? c.surfaceContainer,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(index == 0 ? radius ?? j.radius : 5),
                  bottom: Radius.circular(
                    index == rows.length - 1 ? radius ?? j.radius : 5,
                  ),
                ),
              ),
              child: row,
            ),
          ],
        ],
      ),
    ),
  );

  Widget leading(IconData icon, {bool accent = false}) => CircleAvatar(
    radius: 22,
    backgroundColor: accent ? c.onPrimary : c.surface,
    foregroundColor: c.primary,
    child: Icon(icon, size: 22),
  );

  Widget tile(
    IconData icon,
    String title,
    String subtitle, {
    VoidCallback? tap,
    Widget? trailing,
    bool externalLink = false,
    bool accent = false,
    double? minHeight,
  }) => ListTile(
    onTap: tap,
    minTileHeight: minHeight,
    leading: leading(icon, accent: accent),
    title: Text(
      title,
      style: accent
          ? TextStyle(color: c.onPrimary, fontWeight: FontWeight.w700)
          : null,
    ),
    subtitle: subtitle.isEmpty
        ? null
        : Text(subtitle, style: accent ? TextStyle(color: c.onPrimary) : null),
    trailing:
        trailing ??
        (tap == null
            ? null
            : Icon(
                externalLink ? Icons.north_east : Icons.chevron_right,
                size: 21,
                color: accent ? c.onPrimary : null,
              )),
  );

  Widget nav(
    IconData icon,
    SettingsPage page,
    String sub, {
    bool accent = false,
  }) => tile(icon, page.title, sub, tap: () => go(page), accent: accent);
  Widget toggle(
    IconData icon,
    String title,
    String sub,
    bool value,
    ValueChanged<bool>? change,
  ) => SwitchListTile(
    secondary: leading(icon),
    title: Text(title),
    subtitle: Text(sub),
    value: value,
    onChanged: change,
  );
  Widget link(IconData icon, String title, String sub, String url) => tile(
    icon,
    title,
    sub,
    tap: () => external(context, Uri.parse(url)),
    externalLink: true,
  );
  Widget label(String text) => Padding(
    padding: const EdgeInsets.only(top: 5, bottom: 9, left: 4),
    child: Text(
      text,
      style: TextStyle(
        color: c.primary,
        fontSize: 14,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
  Widget intro() => Padding(
    padding: const EdgeInsets.only(bottom: 19),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      decoration: BoxDecoration(
        color: c.primaryContainer,
        borderRadius: BorderRadius.circular(j.radius),
      ),
      child: Row(
        children: [
          const Mark(size: 65),
          const SizedBox(width: 17),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Verbario',
                  style: display(context, 34, color: c.onPrimaryContainer),
                ),
                Text(
                  'Almanacco italiano',
                  style: TextStyle(color: c.onPrimaryContainer),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  Future<void> chooseFont() async {
    final selected = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        alignment: Alignment.center,
        icon: const Icon(Icons.font_download_outlined),
        title: const Text('Carattere di lettura'),
        content: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final name in [serif, sans])
              SelectionButton(
                label: name,
                textStyle: TextStyle(fontFamily: name, fontSize: 18),
                selected: j.sans == (name == sans),
                onPressed: () => Navigator.pop(ctx, name == sans),
              ),
          ],
        ),
      ),
    );
    if (selected != null) await j.setting('sans', selected);
  }

  Future<void> chooseRadius() async {
    var radius = j.radius;
    final selected = await showDialog<double>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => AlertDialog(
          scrollable: true,
          title: const Text('Angoli delle schede'),
          content: SizedBox(
            width: 340,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ExcludeSemantics(
                  child: group(
                    [
                      for (final (icon, name) in const [
                        (Icons.palette_outlined, 'Temi'),
                        (Icons.font_download_outlined, 'Carattere'),
                        (Icons.notifications_outlined, 'Promemoria'),
                      ])
                        ListTile(
                          minTileHeight: 60,
                          leading: Icon(icon, color: c.onSecondaryContainer),
                          title: Text(
                            name,
                            style: TextStyle(color: c.onSecondaryContainer),
                          ),
                        ),
                    ],
                    color: c.secondaryContainer,
                    radius: radius,
                  ),
                ),
                Slider(
                  value: radius,
                  min: 8,
                  max: 40,
                  semanticFormatterCallback: (v) => 'Raggio ${v.round()}',
                  onChanged: (v) => update(() => radius = v.roundToDouble()),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Annulla'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, radius),
              child: const Text('Applica'),
            ),
          ],
        ),
      ),
    );
    if (selected != null) await j.setting('radius', selected);
  }

  Future<void> chooseColor() async {
    var code = ((j.data['customColor'] as int? ?? 0xff244d40) & 0xffffff)
        .toRadixString(16)
        .padLeft(6, '0')
        .toUpperCase();
    final selected = await showDialog<int>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) {
          final valid = RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(code);
          return AlertDialog(
            title: const Text('Colore personale'),
            content: TextFormField(
              initialValue: code,
              maxLength: 6,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(
                labelText: 'Colore esadecimale',
                prefixText: '#',
                suffixIcon: Icon(
                  Icons.circle,
                  color: valid
                      ? Color(0xff000000 | int.parse(code, radix: 16))
                      : null,
                ),
              ),
              onChanged: (v) => update(() => code = v),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Annulla'),
              ),
              FilledButton(
                onPressed: valid
                    ? () => Navigator.pop(
                        ctx,
                        0xff000000 | int.parse(code, radix: 16),
                      )
                    : null,
                child: const Text('Applica'),
              ),
            ],
          );
        },
      ),
    );
    if (selected != null) {
      j.data['customColor'] = selected;
      pickPalette('Personalizzato');
    }
  }

  void pickPalette(String name) {
    j.data['dynamicColors'] = false;
    j.setting('palette', name);
  }

  Future<void> remind(bool on, int minute) async {
    if (busy) return;
    setState(() => busy = true);
    var ok = false;
    try {
      ok = await j.setReminder(on, minute);
    } on PlatformException {
      ok = false;
    } finally {
      if (mounted) setState(() => busy = false);
    }
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Consenti le notifiche nelle impostazioni del dispositivo.',
          ),
        ),
      );
    }
  }

  String get clock {
    final h = j.minute ~/ 60, m = (j.minute % 60).toString().padLeft(2, '0');
    return j.clock24
        ? '${h.toString().padLeft(2, "0")}:$m'
        : '${h % 12 == 0 ? 12 : h % 12}:$m ${h < 12 ? "AM" : "PM"}';
  }

  Future<void> pickTime() async {
    final t = await pickReminderTime(
      context,
      TimeOfDay(hour: j.minute ~/ 60, minute: j.minute % 60),
      use24Hours: j.clock24,
    );
    if (t != null && mounted) {
      final at = t.hour * 60 + t.minute;
      if (j.reminder) {
        await remind(true, at);
      } else {
        await j.setting('minute', at);
      }
    }
  }

  List<Widget> home() => [
    intro(),
    group([
      nav(
        Icons.palette_outlined,
        SettingsPage.customize,
        'Temi, colori e caratteri',
        accent: true,
      ),
    ], color: c.primary),
    group([
      nav(
        Icons.notifications_outlined,
        SettingsPage.daily,
        'Parola del giorno e schermata Home',
      ),
      nav(
        Icons.bar_chart_rounded,
        SettingsPage.stats,
        'La tua raccolta e i tuoi cruciverba',
      ),
    ]),
    group([
      nav(Icons.info_outline, SettingsPage.about, 'Versione, fonti e licenze'),
      nav(
        Icons.chat_bubble_outline,
        SettingsPage.contact,
        'Suggerimenti e segnalazioni',
      ),
    ]),
  ];
  List<Widget> customize() => [
    group([
      nav(
        Icons.wb_sunny_outlined,
        SettingsPage.theme,
        '${j.palette} · ${j.appearance}',
        accent: true,
      ),
    ], color: c.primary),
    if (android && j.systemAccent != null)
      group([
        toggle(
          Icons.colorize,
          'Tema dinamico',
          'Usa i colori del dispositivo quando disponibili',
          j.dynamicColors,
          (v) => j.setting('dynamicColors', v),
        ),
      ]),
    group([
      tile(
        Icons.rounded_corner,
        'Angoli delle schede',
        'Raggio ${j.radius.round()} · Anteprima delle forme',
        minHeight: 88,
        tap: chooseRadius,
      ),
      toggle(
        Icons.view_compact_outlined,
        'Modalità compatta',
        'Riduci lo spazio tra i controlli',
        j.compact,
        (v) => j.setting('compact', v),
      ),
    ]),
    group([
      tile(
        Icons.font_download_outlined,
        'Carattere di lettura',
        j.sans ? sans : serif,
        tap: chooseFont,
      ),
    ]),
  ];
  List<Widget> themes() => [
    Center(child: ExcludeSemantics(child: _ThemePreview())),
    const SizedBox(height: 18),
    DecoratedBox(
      decoration: BoxDecoration(
        color: c.surfaceContainer,
        borderRadius: BorderRadius.circular(j.radius),
      ),
      child: Padding(
        padding: const EdgeInsets.all(19),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            label('Modalità'),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 7,
              runSpacing: 6,
              children: [
                for (final (name, icon) in const [
                  ('Sistema', Icons.brightness_auto),
                  ('Chiaro', Icons.light_mode_outlined),
                  ('Scuro', Icons.dark_mode_outlined),
                ])
                  IconButton.filledTonal(
                    tooltip: name,
                    isSelected: j.appearance == name,
                    icon: Icon(icon),
                    selectedIcon: const Icon(Icons.check),
                    style: IconButton.styleFrom(
                      shape: const CircleBorder(),
                      fixedSize: const Size.square(50),
                      backgroundColor: j.appearance == name
                          ? c.primary
                          : c.surfaceContainerHighest,
                      foregroundColor: j.appearance == name
                          ? c.onPrimary
                          : c.onSurface,
                    ),
                    onPressed: () => j.setting('appearance', name),
                  ),
                SelectionButton(
                  label: 'OLED',
                  icon: Icons.contrast,
                  selected: j.appearance == 'OLED',
                  onPressed: () => j.setting('appearance', 'OLED'),
                ),
              ],
            ),
            const SizedBox(height: 17),
            label('Palette'),
            Wrap(
              spacing: 9,
              runSpacing: 9,
              children: [
                for (final item in palettes.entries)
                  _Swatch(
                    name: item.key,
                    values: item.value,
                    selected: !j.dynamicColors && j.palette == item.key,
                    onTap: () => pickPalette(item.key),
                  ),
                _Swatch(
                  name: 'Personalizzato',
                  values: (
                    Color(j.data['customColor'] ?? 0xff244d40),
                    c.surface,
                    c.secondaryContainer,
                  ),
                  selected: j.palette == 'Personalizzato' && !j.dynamicColors,
                  onTap: chooseColor,
                  custom: true,
                ),
              ],
            ),
            const SizedBox(height: 18),
            label('Contrasto'),
            LayoutBuilder(
              builder: (ctx, constraints) {
                final scaled = MediaQuery.textScalerOf(ctx).scale(14) / 14;
                return SegmentedButton<double>(
                  direction: constraints.maxWidth / scaled < 232
                      ? Axis.vertical
                      : Axis.horizontal,
                  showSelectedIcon: constraints.maxWidth / scaled >= 290,
                  segments: const [
                    ButtonSegment(value: 0, label: Text('Base')),
                    ButtonSegment(value: .5, label: Text('Medio')),
                    ButtonSegment(value: 1, label: Text('Alto')),
                  ],
                  selected: {j.contrast},
                  onSelectionChanged: (v) => j.setting('contrast', v.single),
                  style: SegmentedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    ),
  ];
  List<Widget> daily() => [
    if (native) ...[
      label('Notifica quotidiana'),
      group([
        toggle(
          Icons.notifications_active_outlined,
          'Parola del giorno',
          'Un invito ad aprire l’almanacco',
          j.reminder,
          busy ? null : (v) => remind(v, j.minute),
        ),
        tile(
          Icons.access_time,
          'Orario del promemoria',
          clock,
          tap: busy ? null : pickTime,
        ),
        toggle(
          Icons.schedule_outlined,
          'Formato 24 ore',
          'Orario mostrato nel promemoria',
          j.clock24,
          (v) => j.setting('clock24', v),
        ),
      ]),
    ] else
      group([
        tile(
          Icons.notifications_outlined,
          'Promemoria quotidiano',
          'Disponibile nelle app per Android e iPhone.',
        ),
      ]),
    label('Widget della parola del giorno'),
    FutureBuilder<Entry>(
      future: j.lex.entry(j.today),
      builder: (ctx, s) => group([
        Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              const Mark(size: 52),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('PAROLA DEL GIORNO', style: smallCaps(ctx)),
                    Text(titleCase(j.today), style: display(ctx, 31)),
                    if (s.hasData)
                      Text(
                        s.requireData.meaning,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        tile(
          Icons.widgets_outlined,
          'Aggiungi alla schermata Home',
          android
              ? (manualWidget
                    ? 'Tieni premuta la Home, apri Widget e scegli Verbario.'
                    : 'Apri la richiesta di aggiunta del launcher.')
              : !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS
              ? 'Tieni premuta la Home, scegli Aggiungi widget e cerca Verbario.'
              : 'Apri la galleria dei widget su Android o iPhone e cerca Verbario.',
          tap: android && !manualWidget
              ? () async {
                  final shown = await Journal.channel.invokeMethod<bool>(
                    'pinWidget',
                  );
                  if (mounted && shown != true) {
                    setState(() => manualWidget = true);
                  }
                }
              : null,
        ),
      ]),
    ),
  ];
  List<Widget> stats() => [
    group([
      tile(
        Icons.bookmarks_outlined,
        'Parole raccolte',
        grouped(j.collected.length),
      ),
      tile(
        Icons.grid_on_outlined,
        'Cruciverba completati',
        grouped(j.completed),
      ),
      tile(
        Icons.today_outlined,
        'Giorni di lettura',
        grouped(j.history.length),
      ),
    ]),
  ];
  List<Widget> about() => [
    intro(),
    group([
      tile(Icons.info_outline, 'Versione', appVersion),
      tile(
        Icons.menu_book_outlined,
        'Dizionario offline',
        '${grouped(j.lex.words.length)} voci',
      ),
      tile(
        Icons.phone_android,
        'Dati sul dispositivo',
        'Preferenze, raccolta e progressi sono salvati qui.',
      ),
    ]),
    group([
      nav(
        Icons.local_library_outlined,
        SettingsPage.sources,
        'Dizionari, attribuzioni e caratteri',
      ),
      link(
        Icons.code,
        'Codice sorgente',
        'Repository privato su GitHub',
        'https://github.com/h4meln/verbario',
      ),
    ]),
  ];
  List<Widget> sources() => [
    group([
      tile(
        Icons.auto_stories_outlined,
        'Redazione Verbario',
        '${grouped(j.lex.counts["editorial"] ?? 0)} schede del calendario e ${grouped(j.lex.counts["original"] ?? 0)} definizioni originali.',
      ),
      tile(
        Icons.library_books_outlined,
        'Catalogo italiano',
        '${grouped(j.lex.counts["generated"] ?? 0)} rielaborazioni assistite da IA e ${grouped(j.lex.counts["wiki"] ?? 0)} definizioni di Wikizionario. Le schede indicano la provenienza.',
      ),
    ]),
    group([
      link(
        Icons.menu_book_outlined,
        'Wikizionario',
        'Autori delle singole voci · CC BY-SA 4.0',
        'https://it.wiktionary.org/wiki/Aiuto:Copyright',
      ),
      link(
        Icons.dataset_outlined,
        'Kaikki e Wiktextract',
        'Estrazione del Wikizionario italiano',
        'https://kaikki.org/itwiktionary/rawdata.html',
      ),
      link(
        Icons.balance_outlined,
        'Creative Commons',
        'Testo della licenza CC BY-SA 4.0',
        'https://creativecommons.org/licenses/by-sa/4.0/deed.it',
      ),
      link(
        Icons.translate,
        'MultiWordNet · FBK',
        '${grouped(j.lex.counts["wordnet"] ?? 0)} accezioni aggiuntive · CC BY 3.0',
        'https://nlplab.fbk.eu/tools-and-resources/lexical-resources-and-corpora/multiwordnet',
      ),
      link(
        Icons.translate,
        'Princeton WordNet',
        'Glosse inglesi e licenza',
        'https://wordnet.princeton.edu/license-and-commercial-use',
      ),
    ]),
    group([
      link(
        Icons.history_edu,
        'Vocabolario della Crusca',
        '${j.lex.counts["crusca"]} voci in facsimile · Venezia, 1612 · Pubblico dominio',
        'https://archive.org/details/bub_gb_87RCOgpN-MUC',
      ),
      link(
        Icons.history_edu,
        'Tommaseo · Dizionario dei sinonimi',
        '${grouped(j.lex.counts["tommaseo"] ?? 0)} lemmi · Napoli, 1892 · Pubblico dominio',
        'https://archive.org/details/dizionariodeisi00tomm',
      ),
    ]),
    group([
      tile(
        Icons.description_outlined,
        'Caratteri e licenze software',
        'Licenze incluse sul dispositivo',
        tap: () => showLicensePage(
          context: context,
          applicationName: 'Verbario',
          applicationVersion: appVersion,
          applicationIcon: const Mark(size: 50),
        ),
      ),
    ]),
  ];
  List<Widget> contact() => [
    group([
      link(
        Icons.lightbulb_outline,
        'Proponi un’idea',
        'Apri una proposta nel repository privato',
        'https://github.com/h4meln/verbario/issues/new?title=Proposta%20per%20Verbario',
      ),
      link(
        Icons.bug_report_outlined,
        'Segnala un problema',
        'Descrivi cosa è successo su GitHub',
        'https://github.com/h4meln/verbario/issues/new?title=Segnalazione%20Verbario',
      ),
    ]),
  ];

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: j,
    builder: (ctx, _) => Scaffold(
      appBar: AppBar(
        title: Text(
          widget.page.title,
          style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
          children: [
            PageBody(
              width: 620,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: switch (widget.page) {
                  SettingsPage.home => home(),
                  SettingsPage.customize => customize(),
                  SettingsPage.theme => themes(),
                  SettingsPage.daily => daily(),
                  SettingsPage.stats => stats(),
                  SettingsPage.about => about(),
                  SettingsPage.sources => sources(),
                  SettingsPage.contact => contact(),
                },
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.name,
    required this.values,
    required this.selected,
    required this.onTap,
    this.custom = false,
  });
  final String name;
  final (Color, Color, Color) values;
  final bool selected, custom;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: name,
    isSelected: selected,
    onPressed: onTap,
    style: IconButton.styleFrom(
      fixedSize: const Size.square(48),
      padding: EdgeInsets.zero,
      shape: const CircleBorder(),
    ),
    icon: ClipOval(
      child: SizedBox.square(
        dimension: 48,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Column(
              children: [
                Expanded(
                  child: ColoredBox(
                    color: values.$1,
                    child: const SizedBox.expand(),
                  ),
                ),
                Expanded(
                  child: Row(
                    children: [
                      for (final color in [values.$3, values.$2])
                        Expanded(
                          child: ColoredBox(
                            color: color,
                            child: const SizedBox.expand(),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            if (selected || custom)
              CircleAvatar(
                radius: 12,
                backgroundColor: Colors.white,
                child: Icon(
                  selected ? Icons.check : Icons.colorize,
                  size: 16,
                  color: Colors.black,
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

class _ThemePreview extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final c = colors(context);
    Widget block(Color color, double h, {Widget? child}) => Container(
      height: h,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(9),
      ),
      child: child,
    );
    return Container(
      width: 154,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: c.outlineVariant, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            child: Container(
              width: 37,
              height: 4,
              decoration: BoxDecoration(
                color: c.outlineVariant,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          const SizedBox(height: 12),
          block(
            c.primary,
            52,
            child: Center(
              child: Icon(Icons.calendar_today_outlined, color: c.onPrimary),
            ),
          ),
          const SizedBox(height: 5),
          Row(
            children: [
              Expanded(child: block(c.secondaryContainer, 34)),
              const SizedBox(width: 5),
              Expanded(child: block(c.tertiaryContainer, 34)),
            ],
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: SizedBox(
              width: 22,
              child: block(
                c.primaryContainer,
                22,
                child: Icon(Icons.add, color: c.onPrimaryContainer, size: 16),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
