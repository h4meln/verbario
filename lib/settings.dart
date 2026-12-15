import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'journal.dart';
import 'design.dart';
import 'library.dart';

class Settings extends StatefulWidget {
  const Settings({super.key, required this.j});
  final Journal j;
  @override
  State<Settings> createState() => _SettingsState();
}

class _SettingsState extends State<Settings> {
  bool busy = false;
  Future<void> chooseColor() async {
    final j = widget.j;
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
      await j.setting('palette', 'Personalizzato');
    }
  }

  Future<void> remind(bool on, int minute) async {
    setState(() => busy = true);
    var ok = false;
    try {
      ok = await widget.j.setReminder(on, minute);
    } on PlatformException {
      ok = false;
    }
    if (!mounted) return;
    setState(() => busy = false);
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Consenti le notifiche nelle impostazioni del dispositivo.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final j = widget.j;
    return ListenableBuilder(
      listenable: j,
      builder: (ctx, _) => Scaffold(
        appBar: AppBar(title: const Text('Impostazioni')),
        body: SafeArea(
          child: SingleChildScrollView(
            child: PageBody(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 12, 22, 36),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Aspetto', style: display(ctx, 36)),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final name in [
                          ...palettes.keys,
                          'Sistema',
                          'Personalizzato',
                        ])
                          ChoiceChip(
                            label: Text(name),
                            avatar: CircleAvatar(
                              radius: 8,
                              backgroundColor: name == 'Personalizzato'
                                  ? Color(j.data['customColor'] ?? 0xff244d40)
                                  : palettes[name]?.$1 ?? colors(ctx).secondary,
                            ),
                            selected: j.palette == name,
                            onSelected: (_) => name == 'Personalizzato'
                                ? chooseColor()
                                : j.setting('palette', name),
                          ),
                      ],
                    ),
                    const SizedBox(height: 11),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Carattere senza grazie'),
                      subtitle: const Text(
                        'Usa DM Sans anche per titoli e definizioni.',
                      ),
                      value: j.sans,
                      onChanged: (v) => j.setting('sans', v),
                    ),
                    const Divider(),
                    const SizedBox(height: 20),
                    if (!kIsWeb &&
                        [
                          TargetPlatform.android,
                          TargetPlatform.iOS,
                        ].contains(defaultTargetPlatform)) ...[
                      Text('Promemoria', style: display(ctx, 31)),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('La parola del giorno'),
                        subtitle: const Text(
                          'Un invito quotidiano ad aprire l’almanacco.',
                        ),
                        value: j.reminder,
                        onChanged: busy ? null : (v) => remind(v, j.minute),
                      ),
                      if (j.reminder)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Orario'),
                          trailing: Text(
                            TimeOfDay(
                              hour: j.minute ~/ 60,
                              minute: j.minute % 60,
                            ).format(ctx),
                          ),
                          onTap: busy
                              ? null
                              : () async {
                                  final t = await showTimePicker(
                                    context: ctx,
                                    initialTime: TimeOfDay(
                                      hour: j.minute ~/ 60,
                                      minute: j.minute % 60,
                                    ),
                                  );
                                  if (t != null) {
                                    await remind(true, t.hour * 60 + t.minute);
                                  }
                                },
                        ),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.widgets_outlined),
                        title: const Text('Widget per la schermata Home'),
                        subtitle: Text(
                          defaultTargetPlatform == TargetPlatform.iOS
                              ? 'Tieni premuta la Home, scegli Aggiungi widget e cerca Verbario.'
                              : 'Tieni premuta la Home, apri Widget e scegli Verbario.',
                        ),
                      ),
                      const Divider(),
                      const SizedBox(height: 20),
                    ],
                    Text('Il tuo almanacco', style: display(ctx, 31)),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.bookmarks_outlined),
                      title: Text(
                        '${j.collected.length} ${j.collected.length == 1 ? 'parola raccolta' : 'parole raccolte'}',
                      ),
                      subtitle: Text(
                        '${j.completed} ${j.completed == 1 ? 'cruciverba completato' : 'cruciverba completati'}',
                      ),
                    ),
                    const Divider(),
                    const SizedBox(height: 20),
                    Text('Informazioni', style: display(ctx, 31)),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const Mark(),
                        const SizedBox(width: 12),
                        Text('Verbario', style: display(ctx, 28)),
                        const Spacer(),
                        const Text('1.0.0'),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      '${grouped(j.lex.words.length)} voci consultabili offline. La raccolta, le preferenze e gli schemi sono salvati su questo dispositivo.',
                      style: const TextStyle(height: 1.55),
                    ),
                    const SizedBox(height: 12),
                    ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      title: const Text('Fonti e attribuzioni'),
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'Verbario ha ${grouped(j.lex.counts['editorial'] ?? 0)} schede originali per il calendario e ${grouped(j.lex.counts['original'] ?? 0)} definizioni originali di parole d’uso comune. Il catalogo comprende ${grouped(j.lex.counts['generated'] ?? 0)} rielaborazioni assistite da IA e ${grouped(j.lex.counts['wiki'] ?? 0)} definizioni degli autori di Wikizionario. L’estrazione lessicale è di Wiktextract tramite Kaikki. A queste voci si affiancano ${grouped(j.lex.counts['wordnet'] ?? 0)} accezioni MultiWordNet con glosse di Princeton WordNet tradotte dall’inglese. Le rispettive schede riportano le fonti e i testi di partenza.',
                            style: const TextStyle(height: 1.5),
                          ),
                        ),
                        ListTile(
                          title: const Text(
                            'Vocabolario degli Accademici della Crusca',
                          ),
                          subtitle: Text(
                            '${grouped(j.lex.counts['crusca'] ?? 0)} voci in facsimile · Venezia, 1612 · Pubblico dominio',
                          ),
                          trailing: const Icon(Icons.north_east),
                          onTap: () => external(
                            ctx,
                            Uri.parse(
                              'https://archive.org/details/bub_gb_87RCOgpN-MUC',
                            ),
                          ),
                        ),
                        ListTile(
                          title: const Text(
                            'Tommaseo · Dizionario dei sinonimi',
                          ),
                          subtitle: Text(
                            'Confronti storici per ${grouped(j.lex.counts['tommaseo'] ?? 0)} lemmi · Napoli, 1892 · Pubblico dominio',
                          ),
                          trailing: const Icon(Icons.north_east),
                          onTap: () => external(
                            ctx,
                            Uri.https(
                              'archive.org',
                              '/details/dizionariodeisi00tomm',
                            ),
                          ),
                        ),
                        ListTile(
                          title: const Text('MultiWordNet · FBK · CC BY 3.0'),
                          trailing: const Icon(Icons.north_east),
                          onTap: () => external(
                            ctx,
                            Uri.parse(
                              'https://nlplab.fbk.eu/tools-and-resources/lexical-resources-and-corpora/multiwordnet',
                            ),
                          ),
                        ),
                        ListTile(
                          title: const Text('Princeton WordNet · Licenza'),
                          trailing: const Icon(Icons.north_east),
                          onTap: () => external(
                            ctx,
                            Uri.parse(
                              'https://wordnet.princeton.edu/license-and-commercial-use',
                            ),
                          ),
                        ),
                        ListTile(
                          title: const Text('Wikizionario · CC BY-SA 4.0'),
                          trailing: const Icon(Icons.north_east),
                          onTap: () => external(
                            ctx,
                            Uri.parse(
                              'https://it.wiktionary.org/wiki/Aiuto:Copyright',
                            ),
                          ),
                        ),
                        ListTile(
                          title: const Text('Licenza CC BY-SA 4.0'),
                          trailing: const Icon(Icons.north_east),
                          onTap: () => external(
                            ctx,
                            Uri.parse(
                              'https://creativecommons.org/licenses/by-sa/4.0/deed.it',
                            ),
                          ),
                        ),
                        ListTile(
                          title: const Text('Kaikki · Estrazione italiana'),
                          trailing: const Icon(Icons.north_east),
                          onTap: () => external(
                            ctx,
                            Uri.parse(
                              'https://kaikki.org/itwiktionary/rawdata.html',
                            ),
                          ),
                        ),
                        ListTile(
                          title: const Text('Caratteri e licenze software'),
                          onTap: () => showLicensePage(
                            context: ctx,
                            applicationName: 'Verbario',
                            applicationVersion: '1.0.0',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
