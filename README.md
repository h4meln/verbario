# Verbario

Un almanacco italiano in Flutter. Apri la pagina di oggi, leggi la definizione e ritrova la parola nei cruciverba della tua raccolta.

![Calendario di Verbario, scheda di una parola e cruciverba interattivo](docs/anteprima.png)

[Angoli delle schede, caratteri di lettura, temi e accesso al cruciverba](docs/impostazioni-e-cruciverba.png)

## L’app

- Il calendario segue la data locale e conserva una parola per giorno visitato. I primi cento giorni del ciclo attingono a schede con definizione, esempio e indizio scritti per Verbario. Il calendario mescola queste schede e prosegue attraverso le altre parole idonee.
- Tocca la definizione per leggere la scheda. Dal pulsante **+** si aprono dizionario e cruciverba. Una ricerca comprende anche le parole future e lascia intatto il progresso.
- Il primo schema personale si sblocca a cinque parole. I sei livelli si aprono a 5, 10, 20, 35, 50 e 100 parole. Gli incroci usano soltanto i lemmi raccolti e accettano le lettere senza accento. Celle condivise, aiuti e soluzione vengono salvati sul dispositivo. Verifica evidenzia le caselle vuote o da correggere. L’ultima lettera corretta completa lo schema e fa partire una breve animazione di coriandoli, se le animazioni sono abilitate sul dispositivo.
- Nelle impostazioni trovi Personalizza, Promemoria e widget, Statistiche, Informazioni e Contatti. Puoi provare le palette in anteprima, scegliere luminosità, contrasto e carattere e impostare l’orario del promemoria. Android e iOS comprendono un widget per la schermata Home.
- Il catalogo è incluso nell’app. Ogni scheda permette di consultare sul web Wikizionario, Treccani, Il Nuovo De Mauro e il Sabatini Coletti. La copertura lessicale varia tra i quattro dizionari.

## Download

La [release privata](https://github.com/h4meln/verbario/releases/latest) raccoglie l’APK installabile su Android, la versione web statica e i collegamenti al database SQLite e all’archivio delle fonti aperte. Ogni release include le impronte dei propri allegati. Per avviare la versione web, estrai lo ZIP e servi la cartella con `python -m http.server 8000`, quindi apri `http://localhost:8000`. La prima apertura prepara la copia offline.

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

Verbario ha 100 schede originali per i primi giorni del calendario e 310 ulteriori definizioni originali dedicate all’italiano di tutti i giorni. Per esempio, cercando «porta» si incontra prima l’oggetto che apre o chiude un passaggio. Le altre accezioni disponibili si possono leggere nella stessa scheda. [Schede del calendario](data/editorial.tsv) · [Parole d’uso comune](data/uso-comune.tsv)

- **Wikizionario in italiano**. Autori delle singole voci, estrazione Wiktextract distribuita da Kaikki. Selezione di un’accezione, normalizzazione di punteggiatura e conservazione dell’etimologia e dell’IPA quando disponibili. Ogni lemma rimanda alla pagina di origine con la cronologia degli autori. I testi di Wikizionario e i relativi adattamenti sono distribuiti con CC BY-SA 4.0. [Estrazione](https://kaikki.org/itwiktionary/rawdata.html) · [Copyright](https://it.wiktionary.org/wiki/Aiuto:Copyright) · [Licenza](https://creativecommons.org/licenses/by-sa/4.0/)
- **MultiWordNet**. Fondazione Bruno Kessler, Trento. Associazioni tra lemmi italiani, sinonimi e accezioni tramite Open Multilingual WordNet, CC BY 3.0. [Progetto](https://nlplab.fbk.eu/tools-and-resources/lexical-resources-and-corpora/multiwordnet) · [Fonte](https://github.com/omwn/omw-data/tree/main/wns/ita) · [Licenza](https://creativecommons.org/licenses/by/3.0/)
- **Princeton WordNet 3.0**. 10.000 glosse inglesi tradotte localmente con OPUS-MT inglese–italiano. La scheda mantiene la traduzione automatica, il testo di partenza e l’identificativo dell’accezione. [WordNet](https://wordnet.princeton.edu/) · [Licenza integrale](assets/licenses/WordNet.txt) · [Modello OPUS-MT](https://huggingface.co/Helsinki-NLP/opus-mt-tc-big-en-it)
- **Frequenze lessicali**. Le frequenze italiane di Hermit Dave per FrequencyWords, basate su OpenSubtitles 2018 e distribuite con CC BY-SA 4.0, contribuiscono alla selezione dei lemmi. [FrequencyWords](https://github.com/hermitdave/FrequencyWords)
- **Niccolò Tommaseo**. Il *Dizionario dei sinonimi della lingua italiana*, Napoli, Pesole, 1892, accosta parole di significato affine per discuterne le differenze. Verbario collega 1.368 lemmi a 638 articoli numerati. Per 119 articoli si possono leggere anche i passaggi iniziali ricavati dalla trascrizione OCR. La copia digitalizzata appartiene alla Robarts Library dell’Università di Toronto. L’archivio delle fonti comprende il testo OCR integrale. [Volume](https://archive.org/details/dizionariodeisi00tomm) · [Scheda di pubblico dominio](https://commons.wikimedia.org/wiki/File:Dizionario_dei_sinonimi_della_lingua_italiana_(IA_dizionariodeisi00tomm).pdf)
- **Accademia della Crusca**. Del *Vocabolario degli Accademici della Crusca*, prima impressione, Venezia, Giovanni Alberti, 1612, alcune schede mostrano il ritaglio originale ingrandibile e una lettura in italiano corrente. L’archivio delle fonti conserva il facsimile integrale della copia della Biblioteca Nazionale Centrale di Roma. [Volume di pubblico dominio](https://archive.org/details/bub_gb_87RCOgpN-MUC)
- **Tipografia**. Instrument Serif, DM Sans, Lora e Lexend sono inclusi nell’app con le rispettive licenze SIL Open Font License. Puoi scegliere il carattere di lettura anche offline. [Licenze dei caratteri](assets/fonts)

## Preparazione del catalogo

Le risorse distribuite in `assets/lexicon` sono già pronte all’uso. Per ricostruire il catalogo occorrono Python 3.11+ e le fonti della release estratte in `.source-cache`. Le redazioni utilizzate dall’app sono conservate in `data`.

```sh
python tool/build_lexicon.py .source-cache/itwiktionary.jsonl.gz
python tool/export_sqlite.py build/distribuzione/verbario.sqlite
```

Il database SQLite esportato contiene lemmi, definizioni, accezioni aggiuntive, testi inglesi WordNet, confronti del Tommaseo, facsimili della Crusca e una tabella di ricerca FTS5. L’app usa lo stesso catalogo in blocchi JSON indicizzati per Android, iOS e web. Per rigenerare i ritagli a partire dal volume digitalizzato, installa Poppler e Pillow ed esegui `python tool/crusca.py .source-cache/crusca-1612.pdf`.

Per la redazione delle voci, OPUS-MT genera varianti passando dall’italiano all’inglese e tornando all’italiano. Gemma propone o rivede la formulazione italiana rispetto all’accezione aperta di partenza. Per alcune famiglie lessicali, regole redazionali preservano i nomi scientifici, gli oggetti di studio delle discipline e le relazioni indicate dagli aggettivi. Un modello indipendente confronta proposta e fonte in entrambe le direzioni. Per le costruzioni regolari si verifica anche che sia possibile rigenerare la frase esatta conservando il complemento della fonte. Le correzioni redatte direttamente hanno precedenza sulle proposte automatiche. La selezione controlla anche forme italiane, duplicati, numeri e circolarità. I testi di Wikizionario adattati mantengono l’attribuzione e la licenza CC BY-SA 4.0. Le glosse aggiuntive da WordNet seguono un processo distinto di traduzione dall’inglese. La revisione diretta è a campione e possono restare imprecisioni. [OPUS-MT italiano–inglese](https://huggingface.co/Helsinki-NLP/opus-mt-tc-big-it-en) · [Gemma](https://ai.google.dev/gemma) · [Modello di confronto](https://huggingface.co/MoritzLaurer/mDeBERTa-v3-base-mnli-xnli)
