# Verbario

Un almanacco italiano in Flutter. Apri la pagina di oggi, leggi la definizione e ritrova la parola nei cruciverba della tua raccolta.

![Calendario di Verbario, scheda di una parola e cruciverba interattivo](docs/anteprima.png)

## L’app

- Il calendario segue la data locale e conserva una parola per giorno visitato. I primi cento giorni del ciclo attingono a schede con definizione, esempio e indizio scritti per Verbario. Il calendario mescola queste schede e prosegue attraverso le altre parole idonee.
- Tocca la definizione per leggere la scheda. Dal pulsante **+** si aprono dizionario e cruciverba. Una ricerca comprende anche le parole future e lascia intatto il progresso.
- Il primo schema personale si sblocca a cinque parole. I sei livelli si aprono a 5, 10, 20, 35, 50 e 100 parole. Gli incroci usano soltanto i lemmi raccolti e accettano le lettere senza accento. Celle condivise, aiuti e soluzione vengono salvati sul dispositivo.
- Nelle impostazioni puoi scegliere il tema e il carattere, vedere le statistiche e attivare un promemoria locale. Android e iOS comprendono un widget per la schermata Home.
- Il catalogo è incluso nell’app. Ogni scheda permette di consultare sul web Wikizionario, Treccani, Il Nuovo De Mauro e il Sabatini Coletti. La copertura lessicale varia tra i quattro dizionari.

## Download

La [release privata](https://github.com/h4meln/verbario/releases/latest) raccoglie l’APK installabile su Android, la versione web statica, il database SQLite e l’archivio delle fonti aperte. Le impronte dei quattro file sono in `SHA256SUMS.txt`. Per avviare la versione web, estrai lo ZIP e servi la cartella con `python -m http.server 8000`, quindi apri `http://localhost:8000`. La prima apertura prepara la copia offline.

## Avvio

Il progetto usa Flutter 3.50.3 e Dart 3.14. Per eseguire l’app su un emulatore o un telefono collegato:

```sh
flutter pub get
flutter run
```

Per eseguire le verifiche e compilare i target:

```sh
flutter analyze
flutter test
flutter build apk --release
flutter build web --release --no-web-resources-cdn
```

Su macOS, `flutter build ios --simulator --debug` compila l’app e il widget. Per installare su un iPhone fisico occorre configurare il proprio team Apple, gli identificatori di Runner e dell’estensione e il gruppo condiviso `group.it.verbario.verbario`. Per una pubblicazione su Google Play occorre configurare una chiave di distribuzione Android. L’APK di anteprima usa la firma di sviluppo.

## Dati e licenze

Il catalogo contiene 30.000 lemmi distinti. I conteggi per provenienza e l’impronta dell’estrazione lessicale sono in [manifest.json](assets/lexicon/manifest.json). Ogni scheda identifica la fonte della definizione. L’inventario alfabetico resta in memoria e le definizioni sono lette da blocchi locali di 256 voci.

- **Wikizionario in italiano**. Autori delle singole voci, estrazione Wiktextract distribuita da Kaikki. Selezione di un’accezione, normalizzazione di punteggiatura e conservazione dell’etimologia e dell’IPA quando disponibili. Ogni lemma rimanda alla pagina di origine con la cronologia degli autori. I testi di Wikizionario e i relativi adattamenti sono distribuiti con CC BY-SA 4.0. [Estrazione](https://kaikki.org/itwiktionary/rawdata.html) · [Copyright](https://it.wiktionary.org/wiki/Aiuto:Copyright) · [Licenza](https://creativecommons.org/licenses/by-sa/4.0/)
- **MultiWordNet**. Fondazione Bruno Kessler, Trento. Associazioni tra lemmi italiani, sinonimi e accezioni tramite Open Multilingual WordNet, CC BY 3.0. [Progetto](https://nlplab.fbk.eu/tools-and-resources/lexical-resources-and-corpora/multiwordnet) · [Fonte](https://github.com/omwn/omw-data/tree/main/wns/ita) · [Licenza](https://creativecommons.org/licenses/by/3.0/)
- **Princeton WordNet 3.0**. 10.000 glosse inglesi tradotte localmente con OPUS-MT inglese–italiano. La scheda mantiene la traduzione automatica, il testo di partenza e l’identificativo dell’accezione. [WordNet](https://wordnet.princeton.edu/) · [Licenza integrale](assets/licenses/WordNet.txt) · [Modello OPUS-MT](https://huggingface.co/Helsinki-NLP/opus-mt-tc-big-en-it)
- **Frequenze lessicali**. Le frequenze italiane di Hermit Dave per FrequencyWords, basate su OpenSubtitles 2018 e distribuite con CC BY-SA 4.0, contribuiscono alla selezione dei lemmi. [FrequencyWords](https://github.com/hermitdave/FrequencyWords)
- **Tipografia**. Instrument Serif e DM Sans sono incluse nel pacchetto con le rispettive licenze SIL Open Font License. [Licenze dei caratteri](assets/fonts)

## Preparazione del catalogo

Le risorse distribuite in `assets/lexicon` sono già pronte all’uso. Per ricostruire il catalogo occorrono Python 3.11+ e le fonti della release estratte in `.source-cache`. Le redazioni utilizzate dall’app sono conservate in `data`.

```sh
python tool/build_lexicon.py .source-cache/itwiktionary.jsonl.gz
python tool/export_sqlite.py build/distribuzione/verbario.sqlite
```

Il database SQLite esportato contiene lemmi, definizioni, accezioni aggiuntive, testi inglesi WordNet e una tabella di ricerca FTS5. L’app usa lo stesso catalogo in blocchi JSON indicizzati per Android, iOS e web.

Per la redazione delle voci, OPUS-MT genera varianti passando dall’italiano all’inglese e tornando all’italiano. Gemma propone o rivede la formulazione italiana rispetto all’accezione aperta di partenza. Un modello indipendente confronta il significato della proposta con la fonte. La selezione controlla anche duplicati, numeri e circolarità. I testi di Wikizionario adattati mantengono l’attribuzione e la licenza CC BY-SA 4.0. Le glosse aggiuntive da WordNet seguono un processo distinto di traduzione dall’inglese. La revisione diretta è a campione e possono restare imprecisioni. [OPUS-MT italiano–inglese](https://huggingface.co/Helsinki-NLP/opus-mt-tc-big-it-en) · [Gemma](https://ai.google.dev/gemma) · [Modello di confronto](https://huggingface.co/MoritzLaurer/mDeBERTa-v3-base-mnli-xnli)
