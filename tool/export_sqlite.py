"""Export the shipped offline edition for desktop queries and editorial review."""

import argparse
import json
import sqlite3
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
ASSETS = ROOT / "assets/lexicon"


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("destination", type=Path)
    args = parser.parse_args()
    args.destination.parent.mkdir(parents=True, exist_ok=True)
    tmp = args.destination.with_suffix(".building.sqlite")
    if tmp.exists():
        tmp.unlink()
    with sqlite3.connect(tmp) as db:
        db.executescript("""
            CREATE TABLE voce(lemma TEXT PRIMARY KEY, categoria TEXT NOT NULL,
                definizione TEXT NOT NULL, fonte TEXT NOT NULL, indizio TEXT NOT NULL,
                esempio TEXT, ipa TEXT, etimologia_wikizionario TEXT,
                riferimento_wikizionario TEXT, url_wikizionario TEXT NOT NULL);
            CREATE TABLE accezione_wordnet(lemma TEXT NOT NULL REFERENCES voce(lemma),
                synset TEXT PRIMARY KEY, glossa_it TEXT NOT NULL, glossa_en TEXT NOT NULL,
                sinonimi_json TEXT NOT NULL);
            CREATE VIRTUAL TABLE ricerca USING fts5(lemma,definizione,indizio,
                tokenize='unicode61 remove_diacritics 2');
            CREATE TABLE attribuzione(risorsa TEXT PRIMARY KEY, testo TEXT NOT NULL);
            CREATE TABLE lettura_crusca(lemma TEXT PRIMARY KEY REFERENCES voce(lemma),
                pagina INTEGER NOT NULL, foglio_pdf INTEGER NOT NULL, lettura TEXT NOT NULL, ritaglio_png BLOB NOT NULL);
            CREATE TABLE confronto_tommaseo(lemma TEXT NOT NULL REFERENCES voce(lemma),
                articolo INTEGER NOT NULL, parole_json TEXT NOT NULL, PRIMARY KEY(lemma,articolo));
            CREATE TABLE estratto_tommaseo(articolo INTEGER PRIMARY KEY, testo TEXT NOT NULL);
            CREATE TABLE altra_accezione_wikizionario(lemma TEXT NOT NULL REFERENCES voce(lemma),
                categoria TEXT NOT NULL, definizione TEXT NOT NULL, PRIMARY KEY(lemma,definizione));
        """)
        count = 0
        for path in sorted(ASSETS.glob("part-*.json")):
            for r in json.loads(path.read_text(encoding="utf-8")):
                clue = r.get("c", r["d"])
                db.execute(
                    "INSERT INTO voce VALUES(?,?,?,?,?,?,?,?,?,?)",
                    (
                        r["w"],
                        r["p"],
                        r["d"],
                        r["s"],
                        clue,
                        r.get("e"),
                        r.get("ipa"),
                        r.get("ety"),
                        r.get("wiki"),
                        "https://it.wiktionary.org/wiki/" + r["w"],
                    ),
                )
                db.execute("INSERT INTO ricerca VALUES(?,?,?)", (r["w"], r["d"], clue))
                if cr := r.get("cr"):
                    image = ROOT / "assets/crusca" / (r["w"] + ".png")
                    db.execute(
                        "INSERT INTO lettura_crusca VALUES(?,?,?,?,?)",
                        (r["w"], cr["p"], cr["n"], cr["d"], image.read_bytes()),
                    )
                for number, terms, *excerpt in r.get("tom", []):
                    db.execute(
                        "INSERT INTO confronto_tommaseo VALUES(?,?,?)",
                        (r["w"], number, json.dumps(terms, ensure_ascii=False)),
                    )
                    if excerpt:
                        db.execute(
                            "INSERT OR IGNORE INTO estratto_tommaseo VALUES(?,?)",
                            (number, excerpt[0]),
                        )
                for other in r.get("alt", []):
                    db.execute(
                        "INSERT INTO altra_accezione_wikizionario VALUES(?,?,?)",
                        (r["w"], other["p"], other["d"]),
                    )
                if wn := r.get("wn"):
                    db.execute(
                        "INSERT INTO accezione_wordnet VALUES(?,?,?,?,?)",
                        (
                            r["w"],
                            wn["id"],
                            wn["d"],
                            wn["en"],
                            json.dumps(wn["syn"], ensure_ascii=False),
                        ),
                    )
                count += 1
        for path in (ROOT / "assets/licenses").glob("*.txt"):
            db.execute(
                "INSERT INTO attribuzione VALUES(?,?)",
                (path.stem, path.read_text(encoding="utf-8")),
            )
        db.execute(
            "INSERT INTO attribuzione VALUES(?,?)",
            (
                "Wikizionario",
                "Autori di Wikizionario in italiano. Testi e adattamenti CC BY-SA 4.0. Estrazione tramite Kaikki e Wiktextract. Autori e cronologia alla pagina di ciascun lemma.",
            ),
        )
        db.execute(
            "INSERT INTO attribuzione VALUES(?,?)",
            (
                "Edizione italiana WordNet",
                "Lemmi e accezioni MultiWordNet, Fondazione Bruno Kessler (CC BY 3.0). Glosse inglesi di Princeton WordNet 3.0, traduzioni con OPUS-MT.",
            ),
        )
        db.execute(
            "INSERT INTO attribuzione VALUES(?,?)",
            (
                "Niccolò Tommaseo",
                "Dizionario dei sinonimi della lingua italiana, Napoli, Pesole, 1892. Opera di pubblico dominio, copia della Robarts Library, University of Toronto, digitalizzata su Internet Archive. Gruppi di lemmi dagli articoli numerati. https://archive.org/details/dizionariodeisi00tomm",
            ),
        )
        db.execute("INSERT INTO ricerca(ricerca) VALUES('optimize')")
        db.execute(
            "INSERT INTO attribuzione VALUES(?,?)",
            (
                "Verbario",
                "Le voci contrassegnate come editorial o original sono redazioni originali di Verbario. Le prime comprendono anche un esempio e un indizio dedicato.",
            ),
        )
        db.execute(
            "INSERT INTO attribuzione VALUES(?,?)",
            (
                "Accademici della Crusca",
                "Vocabolario, prima impressione, Venezia, Giovanni Alberti, 1612. Pubblico dominio. Facsimile della Biblioteca Nazionale Centrale di Roma, digitalizzato da Google. Letture moderne di Verbario. https://archive.org/details/bub_gb_87RCOgpN-MUC",
            ),
        )
        assert db.execute("PRAGMA integrity_check").fetchone()[0] == "ok"
        assert not db.execute("PRAGMA foreign_key_check").fetchall()
    db.close()
    tmp.replace(args.destination)
    print(f"{count} lemmi in {args.destination}")


if __name__ == "__main__":
    main()
