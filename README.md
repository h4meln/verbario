# Verbario

Un almanacco italiano in Flutter. Apri la pagina di oggi, leggi la definizione e ritrova la parola nei cruciverba della tua raccolta.

## L’app

- Il calendario segue la data locale e conserva una parola per giorno visitato. Il primo ciclo di lettura pesca fra le schede editoriali. Le estrazioni successive attraversano il catalogo in ordine mescolato.
- Tocca la definizione per leggere la scheda. Dal pulsante **+** si aprono dizionario e cruciverba. Una ricerca comprende anche le parole future e lascia intatto il progresso.
- Il primo schema personale si sblocca a cinque parole. I sei livelli si aprono a 5, 10, 20, 35, 50 e 100 parole. Gli incroci usano soltanto i lemmi raccolti e accettano le lettere senza accento. Celle condivise, aiuti e soluzione vengono salvati sul dispositivo.
- Nelle impostazioni puoi scegliere il tema e il carattere, vedere le statistiche e attivare un promemoria locale. Android e iOS comprendono un widget per la schermata Home.
- Il catalogo è incluso nell’app. I collegamenti a Treccani e Wikizionario aprono il browser.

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
- **Frequenze lessicali**. Le frequenze italiane di FrequencyWords, basate su OpenSubtitles, contribuiscono alla selezione dei lemmi. [FrequencyWords](https://github.com/hermitdave/FrequencyWords)
- **Tipografia**. Instrument Serif e DM Sans sono incluse nel pacchetto con le rispettive licenze SIL Open Font License. [Licenze dei caratteri](assets/fonts)

## Preparazione del catalogo

Le risorse distribuite in `assets/lexicon` sono già pronte all’uso. Per ricostruire il catalogo occorrono Python 3.11+, il file originale di Kaikki e il file delle frequenze in `.source-cache/frequency.txt`. Il compilatore usa le redazioni salvate in `data`. Il modello linguistico e i file sorgente completi rimangono sulla macchina di redazione.

```sh
python tool/build_lexicon.py .source-cache/itwiktionary.jsonl.gz
```

La pipeline di traduzione in `tool/wordnet_edition.py` allinea i lemmi italiani a identificatori WordNet, decodifica le glosse con CTranslate2 e salva le voci accettate in `data/wordnet-it.jsonl`. Il generatore di schede in `tool/draft_entries.py` usa un modello locale tramite llama.cpp, separa redazione e confronto con la fonte e scarta bozze incomplete, circolari o troppo simili. I controlli automatici e i controlli a campione lasciano possibile la presenza di errori lessicografici.
