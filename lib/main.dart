import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'design.dart';
import 'journal.dart';
import 'home.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    for (final resource in ['MultiWordNet', 'WordNet', 'CC-BY-SA-4.0']) {
      yield LicenseEntryWithLineBreaks([
        resource,
      ], await rootBundle.loadString('assets/licenses/$resource.txt'));
    }
    for (final font in {
      'InstrumentSerif': 'Instrument Serif',
      'DMSans': 'DM Sans',
    }.entries) {
      yield LicenseEntryWithLineBreaks([
        font.value,
      ], await rootBundle.loadString('assets/fonts/${font.key}-OFL.txt'));
    }
  });
  runApp(const Verbario());
}

class Verbario extends StatefulWidget {
  const Verbario({super.key});
  @override
  State<Verbario> createState() => _VerbarioState();
}

class _VerbarioState extends State<Verbario> with WidgetsBindingObserver {
  late Future<Journal> ready;
  Journal? journal;
  Color? accent;
  Timer? timer;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ready = load();
  }

  Future<Journal> load() async {
    final j = await Journal.open();
    journal = j;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      final value = await Journal.channel.invokeMethod<int>('accent');
      if (value != null) accent = Color(value);
    }
    schedule();
    return j;
  }

  void schedule() {
    timer?.cancel();
    final now = DateTime.now();
    timer = Timer(
      DateTime(now.year, now.month, now.day + 1).difference(now) +
          const Duration(milliseconds: 100),
      refresh,
    );
  }

  void refresh() {
    journal?.visit(DateTime.now());
    schedule();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Journal>(
    future: ready,
    builder: (c, s) {
      if (!s.hasData) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: makeTheme('Salvia', false),
          home: Scaffold(
            body: Center(
              child: s.hasError
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('Apertura dell’almanacco non riuscita.'),
                        TextButton(
                          onPressed: () => setState(() => ready = load()),
                          child: const Text('Riprova'),
                        ),
                      ],
                    )
                  : const CircularProgressIndicator(),
            ),
          ),
        );
      }
      final j = s.requireData;
      return ListenableBuilder(
        listenable: j,
        builder: (c, _) => MaterialApp(
          title: 'Verbario',
          debugShowCheckedModeBanner: false,
          locale: const Locale('it'),
          supportedLocales: const [Locale('it')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: makeTheme(
            j.palette,
            j.sans,
            dynamicSeed: j.palette == 'Personalizzato'
                ? Color(j.data['customColor'] ?? 0xff244d40)
                : j.palette == 'Sistema'
                ? accent
                : null,
            brightness: MediaQuery.platformBrightnessOf(c),
          ),
          home: Home(j: j),
        ),
      );
    },
  );
}

Future<void> openPage(BuildContext c, Widget page) =>
    Navigator.of(c).push<void>(MaterialPageRoute(builder: (_) => page));
