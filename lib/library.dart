import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'journal.dart';
import 'lexicon.dart';
import 'design.dart';
import 'main.dart';

Future<void> external(BuildContext c, Uri uri) async {
  try {
    if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
  } catch (_) {}
  if (c.mounted) {
    ScaffoldMessenger.of(c).showSnackBar(
      const SnackBar(content: Text('Impossibile aprire il collegamento.')),
    );
  }
}

String grouped(int n) =>
    n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');

class Library extends StatefulWidget {
  const Library({super.key, required this.j});
  final Journal j;
  @override
  State<Library> createState() => _LibraryState();
}

class _LibraryState extends State<Library> {
  String query = '';
  int scope = 1;
  final input = TextEditingController();
  final scroll = ScrollController();
  void resetScroll() {
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  @override
  void dispose() {
    input.dispose();
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext ctx) {
    final j = widget.j;
    final owned = j.collected;
    final matches = query.trim().isEmpty ? j.lex.words : j.lex.search(query);
    final words = scope == 1 && query.trim().isEmpty
        ? j.history.map((e) => e.value as String).toSet().toList()
        : matches
              .where(
                (w) => scope == 2
                    ? !owned.contains(w)
                    : scope == 1
                    ? owned.contains(w)
                    : true,
              )
              .toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Dizionario')),
      body: SafeArea(
        child: PageBody(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Archivio delle parole', style: display(ctx, 38)),
                    const SizedBox(height: 14),
                    SearchBar(
                      controller: input,
                      elevation: const WidgetStatePropertyAll(0),
                      padding: const WidgetStatePropertyAll(
                        EdgeInsets.symmetric(horizontal: 16),
                      ),
                      leading: const Icon(Icons.search),
                      hintText: 'Cerca fra ${grouped(j.lex.words.length)} voci',
                      trailing: [
                        if (query.isNotEmpty)
                          IconButton(
                            tooltip: 'Cancella ricerca',
                            icon: const Icon(Icons.close),
                            onPressed: () {
                              input.clear();
                              setState(() {
                                query = '';
                                scope = 1;
                              });
                              resetScroll();
                            },
                          ),
                      ],
                      onChanged: (s) {
                        setState(() {
                          if (query.trim().isEmpty && s.trim().isNotEmpty) {
                            scope = 0;
                          }
                          if (s.trim().isEmpty) scope = 1;
                          query = s;
                        });
                        resetScroll();
                      },
                    ),
                    const SizedBox(height: 9),
                    Wrap(
                      spacing: 6,
                      children: [
                        for (final (i, label) in [
                          'Tutte',
                          'Raccolte',
                          'Da scoprire',
                        ].indexed)
                          ChoiceChip(
                            label: Text(label),
                            selected: scope == i,
                            onSelected: (_) {
                              setState(() => scope = i);
                              resetScroll();
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      scope == 1 && query.trim().isEmpty
                          ? 'LA TUA RACCOLTA'
                          : '${grouped(words.length)} RISULTATI',
                      style: smallCaps(ctx),
                    ),
                  ],
                ),
              ),
              const Divider(),
              Expanded(
                child: words.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(22),
                          child: Text(
                            'Nessuna parola trovata. Prova con altre lettere.',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      )
                    : ListView.separated(
                        controller: scroll,
                        itemCount: words.length,
                        separatorBuilder: (_, _) =>
                            const Divider(indent: 20, endIndent: 20),
                        itemBuilder: (c, i) {
                          final word = words[i];
                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 22,
                              vertical: 2,
                            ),
                            title: Text(titleCase(word), style: display(c, 29)),
                            subtitle: Text(
                              owned.contains(word) ? 'Raccolta' : 'Da scoprire',
                            ),
                            trailing: Icon(
                              owned.contains(word)
                                  ? Icons.bookmark
                                  : Icons.bookmark_border,
                              color: colors(c).primary,
                            ),
                            onTap: () {
                              FocusScope.of(c).unfocus();
                              openPage(c, Detail(j: j, word: word));
                            },
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class Detail extends StatelessWidget {
  const Detail({super.key, required this.j, required this.word});
  final Journal j;
  final String word;
  @override
  Widget build(BuildContext ctx) => Scaffold(
    appBar: AppBar(title: const Text('Voce del dizionario')),
    body: FutureBuilder<Entry>(
      future: j.lex.entry(word),
      builder: (ctx, s) {
        if (!s.hasData) return const Center(child: CircularProgressIndicator());
        final e = s.requireData;
        final wiki = Uri.https('it.wiktionary.org', '/wiki/$word');
        final found = j.days.entries.where((r) => r.value == word).firstOrNull;
        final date = found == null ? null : fromDay(int.parse(found.key));
        return SafeArea(
          child: SingleChildScrollView(
            child: PageBody(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 15, 24, 42),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      date == null
                          ? 'DA SCOPRIRE'
                          : 'RACCOLTA IL ${date.day} ${months[date.month - 1].toUpperCase()} ${date.year}',
                      style: smallCaps(ctx),
                    ),
                    const SizedBox(height: 14),
                    Text(titleCase(word), style: display(ctx, 57)),
                    const SizedBox(height: 5),
                    Text(
                      [e.pos, ?e.ipa].join('  ·  '),
                      style: display(
                        ctx,
                        24,
                        italic: true,
                        color: colors(ctx).primary,
                      ),
                    ),
                    const SizedBox(height: 23),
                    const Divider(),
                    const SizedBox(height: 22),
                    SelectableText(
                      e.meaning,
                      style: TextStyle(
                        fontFamily: j.sans ? sans : serif,
                        fontSize: j.sans ? 23 : 32,
                        height: 1.28,
                      ),
                    ),
                    if (e.example != null) ...[
                      const SizedBox(height: 21),
                      Text('IN UNA FRASE', style: smallCaps(ctx)),
                      const SizedBox(height: 7),
                      Text(
                        '«${e.example}»',
                        style: TextStyle(
                          fontSize: 18,
                          height: 1.5,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],
                    if (e.source == 'editorial') ...[
                      const SizedBox(height: 20),
                      Text('INDIZIO DEL CRUCIVERBA', style: smallCaps(ctx)),
                      const SizedBox(height: 7),
                      Text(e.clue),
                    ],
                    const SizedBox(height: 24),
                    Text(switch (e.source) {
                      'wiki' =>
                        'Testo degli autori di Wikizionario · CC BY-SA 4.0',
                      'generated' =>
                        'Rielaborazione IA da Wikizionario · CC BY-SA 4.0',
                      _ => 'Testo originale di Verbario',
                    }, style: Theme.of(ctx).textTheme.bodySmall),
                    const SizedBox(height: 23),
                    const Divider(),
                    const SizedBox(height: 18),
                    if (e.etymology != null)
                      ExpansionTile(
                        tilePadding: EdgeInsets.zero,
                        title: const Text('Etimologia'),
                        children: [
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(e.etymology!),
                            subtitle: const Text('Wikizionario · CC BY-SA 4.0'),
                          ),
                        ],
                      ),
                    if (e.wiki != null || e.otherSenses.isNotEmpty)
                      ExpansionTile(
                        tilePadding: EdgeInsets.zero,
                        title: const Text('Accezioni di Wikizionario'),
                        children: [
                          if (e.wiki != null)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(e.wiki!),
                              subtitle: const Text(
                                'Autori di Wikizionario · CC BY-SA 4.0',
                              ),
                            ),
                          for (final (category, gloss) in e.otherSenses)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(gloss),
                              subtitle: Text(
                                '$category · Wikizionario · CC BY-SA 4.0',
                              ),
                            ),
                        ],
                      ),
                    if (e.wordnet case final wn?)
                      ExpansionTile(
                        tilePadding: EdgeInsets.zero,
                        title: const Text('Accezione di MultiWordNet'),
                        children: [
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(wn['d']),
                            subtitle: Text(
                              'Traduzione automatica da WordNet 3.0 · ${wn['id']}',
                            ),
                          ),
                          if ((wn['syn'] as List).isNotEmpty)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('Sinonimi di questa accezione'),
                              subtitle: Text((wn['syn'] as List).join(' · ')),
                            ),
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Testo inglese di partenza'),
                            subtitle: Text(wn['en']),
                          ),
                          TextButton(
                            onPressed: () => external(
                              ctx,
                              Uri.parse(
                                'https://nlplab.fbk.eu/tools-and-resources/lexical-resources-and-corpora/multiwordnet',
                              ),
                            ),
                            child: const Text(
                              'MultiWordNet · Fondazione Bruno Kessler',
                            ),
                          ),
                        ],
                      ),
                    if (e.crusca case final cr?)
                      ExpansionTile(
                        tilePadding: EdgeInsets.zero,
                        title: const Text('Nella Crusca del 1612'),
                        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Lettura in italiano corrente · p. ${cr['p']}',
                            style: smallCaps(ctx),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            cr['d'],
                            style: const TextStyle(fontSize: 17, height: 1.45),
                          ),
                          const SizedBox(height: 14),
                          Image.asset(
                            'assets/crusca/$word.png',
                            fit: BoxFit.contain,
                            semanticLabel:
                                'Facsimile della voce $word nella prima Crusca',
                          ),
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            children: [
                              TextButton.icon(
                                icon: const Icon(Icons.zoom_in),
                                label: const Text('Ingrandisci'),
                                onPressed: () => showDialog<void>(
                                  context: ctx,
                                  builder: (context) => Dialog.fullscreen(
                                    child: Scaffold(
                                      appBar: AppBar(
                                        title: Text(titleCase(word)),
                                        leading: IconButton(
                                          tooltip: 'Chiudi',
                                          icon: const Icon(Icons.close),
                                          onPressed: () =>
                                              Navigator.pop(context),
                                        ),
                                      ),
                                      body: SafeArea(
                                        child: SizedBox.expand(
                                          child: InteractiveViewer(
                                            maxScale: 6,
                                            child: Image.asset(
                                              'assets/crusca/$word.png',
                                              fit: BoxFit.contain,
                                              semanticLabel:
                                                  'Facsimile di pagina ${cr['p']}',
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: () => external(
                                  ctx,
                                  Uri.https(
                                    'archive.org',
                                    '/details/bub_gb_87RCOgpN-MUC/page/n${(cr['n'] as int) - 1}/mode/1up',
                                  ),
                                ),
                                child: const Text('Sfoglia il volume'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    if (e.historical.isNotEmpty)
                      ExpansionTile(
                        tilePadding: EdgeInsets.zero,
                        title: const Text('Nel Tommaseo del 1892'),
                        children: [
                          for (final (number, terms, excerpt)
                              in e.historical) ...[
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(terms.map(titleCase).join(' · ')),
                              subtitle: Text(
                                'Parole messe a confronto nell’articolo $number',
                              ),
                            ),
                            if (excerpt != null)
                              Padding(
                                padding: const EdgeInsets.only(
                                  top: 4,
                                  bottom: 14,
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '«$excerpt»',
                                      style: const TextStyle(
                                        fontSize: 17,
                                        height: 1.45,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Trascrizione storica · articolo $number',
                                      style: Theme.of(ctx).textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                          ],
                          TextButton(
                            onPressed: () => external(
                              ctx,
                              Uri.https(
                                'archive.org',
                                '/details/dizionariodeisi00tomm/mode/2up',
                                {'q': word},
                              ),
                            ),
                            child: const Text(
                              'Sfoglia il Dizionario dei sinonimi',
                            ),
                          ),
                        ],
                      ),
                    const SizedBox(height: 12),
                    Text('Nei dizionari', style: display(ctx, 31)),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Wikizionario'),
                      subtitle: Text(
                        e.source == 'wiki'
                            ? 'Voce originale e cronologia degli autori'
                            : 'Consulta la voce',
                      ),
                      trailing: const Icon(Icons.north_east, size: 18),
                      onTap: () => external(ctx, wiki),
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Treccani'),
                      subtitle: const Text('Vocabolario della lingua italiana'),
                      trailing: const Icon(Icons.north_east, size: 18),
                      onTap: () => external(
                        ctx,
                        Uri.https('www.treccani.it', '/vocabolario/$word/'),
                      ),
                    ),
                    for (final (label, host, path) in [
                      (
                        'Il Nuovo De Mauro',
                        'dizionario.internazionale.it',
                        '/parola/${fold(word)}',
                      ),
                      (
                        'Sabatini Coletti',
                        'dizionari.corriere.it',
                        '/dizionario_italiano/${fold(word)[0].toUpperCase()}/${fold(word)}.shtml',
                      ),
                    ])
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(label),
                        trailing: const Icon(Icons.north_east, size: 18),
                        onTap: () => external(ctx, Uri.https(host, path)),
                      ),
                    if (e.source == 'wiki' || e.source == 'generated')
                      TextButton(
                        onPressed: () => external(
                          ctx,
                          Uri.parse(
                            'https://creativecommons.org/licenses/by-sa/4.0/deed.it',
                          ),
                        ),
                        child: const Text('Licenza della definizione'),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}
