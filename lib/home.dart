import 'package:material_ui/material_ui.dart';

import 'journal.dart';
import 'lexicon.dart';
import 'design.dart';
import 'main.dart';
import 'library.dart';
import 'settings.dart';
import 'game.dart';
import 'crossword.dart';

class Home extends StatefulWidget {
  const Home({super.key, required this.j});
  final Journal j;
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  bool menu = false;
  Journal get j => widget.j;
  void go(Widget page) {
    setState(() => menu = false);
    openPage(context, page);
  }

  @override
  Widget build(BuildContext context) {
    final c = colors(context);
    final date = fromDay(j.day);
    return PopScope(
      canPop: !menu,
      onPopInvokedWithResult: (did, _) {
        if (!did && menu) setState(() => menu = false);
      },
      child: Scaffold(
        body: SafeArea(
          child: Stack(
            children: [
              SingleChildScrollView(
                child: PageBody(
                  width: 1060,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(22, 16, 22, 110),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            const Mark(),
                            const SizedBox(width: 11),
                            Text('Verbario', style: display(context, 37)),
                            const Spacer(),
                            IconButton.filledTonal(
                              tooltip: 'Impostazioni',
                              onPressed: () => go(Settings(j: j)),
                              icon: const Icon(
                                Icons.settings_outlined,
                                size: 22,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 17),
                        const Divider(),
                        const SizedBox(height: 22),
                        LayoutBuilder(
                          builder: (ctx, b) {
                            final card = FutureBuilder<Entry>(
                              key: ValueKey(j.today),
                              future: j.lex.entry(j.today),
                              builder: (ctx, s) => s.hasData
                                  ? CalendarLeaf(
                                      entry: s.requireData,
                                      date: date,
                                      onTap: () =>
                                          go(Detail(j: j, word: j.today)),
                                    )
                                  : const SizedBox(
                                      height: 380,
                                      child: Center(
                                        child: CircularProgressIndicator(),
                                      ),
                                    ),
                            );
                            final archive = Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'La tua raccolta',
                                        style: display(ctx, 31),
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'Apri la raccolta',
                                      onPressed: () => go(Library(j: j)),
                                      icon: const Icon(Icons.arrow_forward),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 7),
                                const Divider(),
                                ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: Icon(
                                    Icons.collections_bookmark_outlined,
                                    color: c.primary,
                                  ),
                                  title: Text(
                                    '${j.collected.length} ${j.collected.length == 1 ? 'parola raccolta' : 'parole raccolte'}',
                                  ),
                                  subtitle: const Text(
                                    'Il tuo archivio di lettura',
                                  ),
                                  onTap: () => go(Library(j: j)),
                                ),
                                const Divider(),
                                const SizedBox(height: 19),
                                InkWell(
                                  borderRadius: BorderRadius.circular(15),
                                  onTap: () => go(Crosswords(j: j)),
                                  child: Ink(
                                    padding: const EdgeInsets.all(17),
                                    decoration: BoxDecoration(
                                      color: c.primary.withValues(alpha: .065),
                                      borderRadius: BorderRadius.circular(15),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Icon(
                                              Icons.grid_on_rounded,
                                              color: c.primary,
                                              size: 20,
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Text(
                                                'Cruciverba',
                                                style: display(ctx, 25),
                                              ),
                                            ),
                                            const Icon(Icons.chevron_right),
                                          ],
                                        ),
                                        const SizedBox(height: 12),
                                        LinearProgressIndicator(
                                          value: j.nextThreshold == null
                                              ? 1
                                              : j.collected.length /
                                                    j.nextThreshold!,
                                          borderRadius: BorderRadius.circular(
                                            4,
                                          ),
                                        ),
                                        const SizedBox(height: 9),
                                        Text(
                                          j.level < 0
                                              ? 'Il primo schema si apre a 5 parole.'
                                              : 'Livello ${j.level + 1} · ${levels[j.level]}',
                                          style: Theme.of(ctx)
                                              .textTheme
                                              .bodySmall,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            );
                            return b.maxWidth >= 740
                                ? Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(flex: 6, child: card),
                                      const SizedBox(width: 35),
                                      Expanded(flex: 4, child: archive),
                                    ],
                                  )
                                : Column(
                                    children: [
                                      card,
                                      const SizedBox(height: 23),
                                      archive,
                                    ],
                                  );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (menu)
                Positioned.fill(
                  child: Semantics(
                    label: 'Chiudi menu',
                    button: true,
                    child: GestureDetector(
                      onTap: () => setState(() => menu = false),
                      child: ColoredBox(
                        color: c.surface.withValues(alpha: .82),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        floatingActionButton: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            AnimatedSize(
              duration: const Duration(milliseconds: 170),
              child: menu
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        FloatingActionButton.extended(
                          heroTag: 'search',
                          onPressed: () => go(Library(j: j)),
                          icon: const Icon(Icons.search),
                          label: const Text('Dizionario'),
                        ),
                        const SizedBox(height: 10),
                        FloatingActionButton.extended(
                          heroTag: 'cross',
                          onPressed: () => go(Crosswords(j: j)),
                          icon: const Icon(Icons.grid_on_rounded),
                          label: const Text('Cruciverba'),
                        ),
                        const SizedBox(height: 14),
                      ],
                    )
                  : const SizedBox.shrink(),
            ),
            FloatingActionButton(
              heroTag: 'menu',
              tooltip: menu ? 'Chiudi menu' : 'Apri menu',
              backgroundColor: c.primary,
              foregroundColor: c.onPrimary,
              onPressed: () => setState(() => menu = !menu),
              child: AnimatedRotation(
                turns: menu ? 0.125 : 0,
                duration: const Duration(milliseconds: 170),
                child: const Icon(Icons.add, size: 30),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class CalendarLeaf extends StatelessWidget {
  const CalendarLeaf({
    super.key,
    required this.entry,
    required this.date,
    required this.onTap,
  });
  final Entry entry;
  final DateTime date;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext ctx) {
    final c = colors(ctx), dark = Theme.of(ctx).brightness == Brightness.dark;
    final ink = dark ? const Color(0xff283c31) : c.primary,
        paper = dark ? const Color(0xff202620) : const Color(0xfffffdf4);
    const cream = Color(0xfffaf7e3);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(21),
        boxShadow: [
          BoxShadow(
            color: c.shadow.withValues(alpha: .09),
            offset: const Offset(0, 5),
            blurRadius: 18,
          ),
        ],
      ),
      child: Material(
        color: paper,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: c.outlineVariant),
          borderRadius: BorderRadius.circular(21),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              color: ink,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: LayoutBuilder(
                      builder: (ctx, bounds) {
                        final textScale =
                            MediaQuery.textScalerOf(ctx).scale(30) / 30;
                        final width = (bounds.maxWidth - 235 * textScale).clamp(
                          0.0,
                          134.0,
                        );
                        return Align(
                          alignment: Alignment.bottomRight,
                          child: SizedBox(
                            width: width,
                            height: width * .92,
                            child: ExcludeSemantics(
                              child: CustomPaint(
                                painter: Sprig(cream.withValues(alpha: .52)),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 18, 24, 17),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'ALMANACCO',
                              style: smallCaps(ctx, color: cream),
                            ),
                            Text(
                              '${date.year}',
                              style: smallCaps(ctx, color: cream),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Divider(color: cream.withValues(alpha: .36)),
                        const SizedBox(height: 7),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  '${date.day}',
                                  style: TextStyle(
                                    fontFamily: serif,
                                    fontSize: 104,
                                    height: .98,
                                    color: cream,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 15),
                            Padding(
                              padding: const EdgeInsets.only(bottom: 7),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    titleCase(weekdays[date.weekday - 1]),
                                    style: const TextStyle(
                                      color: cream,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  Text(
                                    titleCase(months[date.month - 1]),
                                    style: TextStyle(
                                      fontFamily: serif,
                                      fontStyle: FontStyle.italic,
                                      fontSize: 30,
                                      color: cream,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(25, 23, 25, 19),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('PAROLA DEL GIORNO', style: smallCaps(ctx)),
                    const SizedBox(height: 9),
                    Text(titleCase(entry.word), style: display(ctx, 54)),
                    const SizedBox(height: 4),
                    Text(
                      entry.pos,
                      style: TextStyle(
                        fontFamily: serif,
                        fontSize: 20,
                        fontStyle: FontStyle.italic,
                        color: c.primary,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      entry.meaning,
                      style: const TextStyle(fontSize: 16, height: 1.55),
                    ),
                    const SizedBox(height: 18),
                    const Divider(),
                    const SizedBox(height: 13),
                    Row(
                      children: [
                        Icon(
                          Icons.menu_book_outlined,
                          color: c.primary,
                          size: 19,
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            'Leggi la voce',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: c.primary,
                            ),
                          ),
                        ),
                        Icon(Icons.arrow_forward, color: c.primary, size: 20),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
