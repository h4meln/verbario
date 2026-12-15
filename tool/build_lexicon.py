"""Build the bundled Italian lexicon. Python 3, standard library only."""

import argparse
import csv
import gzip
import hashlib
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets/lexicon"
POS = {
    "noun": "sostantivo",
    "adj": "aggettivo",
    "verb": "verbo",
    "adv": "avverbio",
    "prep": "preposizione",
    "conj": "congiunzione",
    "intj": "interiezione",
    "pron": "pronome",
    "num": "numerale",
}
WORD = re.compile(r"[a-zàèéìòóù]{2,28}")
META = re.compile(
    r"approfondimento|citazioni\)|\bf sing\b|\bm sing\b|\{\{|\[\[|https?://|^femminile di |^plurale di |^participio |^variante di |^vedi |^forma |^prima persona |^seconda persona |^terza persona ",
    re.I,
)
UNSUITABLE = {
    "vulgar",
    "offensive",
    "derogatory",
    "slur",
    "pejorative",
    "obsolete",
    "form-of",
    "alt-of",
    "misspelling",
}
SHARD = 256


def dump(path, value):
    path.write_text(
        json.dumps(value, ensure_ascii=False, separators=(",", ":")) + "\n",
        encoding="utf-8",
    )


def usable(text, word):
    return (
        14 <= len(text) <= 460
        and not META.search(text)
        and not re.search(
            r"^per .*?ved|^vedere (?:anche|la) |^vedasi |definizione assente",
            text,
            re.I,
        )
        and not re.search(
            r"definizione mancante|da verificare|da controllare|puoi aggiunger|^femminile (?:singolare|plurale)|^maschile (?:singolare|plurale)|^coniugazione|^imperativo|^gerundio|^secondo participio|^superlativo|^voce verbale",
            text,
            re.I,
        )
        and not re.search(r"\b" + re.escape(word) + r"\b", text, re.I)
        and text.count("(") == text.count(")")
        and not text.endswith(":")
    )


def clean(text):
    text = " ".join(text.split())
    text = re.sub(
        r"\s*\(\s*(?:tassonomia|approfondimento|citazioni)\s*\)", "", text, flags=re.I
    )
    return text[:1].upper() + text[1:].rstrip(" .;") + "."


def load_source(path):
    words = {}
    with (ROOT / "data/letture-escluse.tsv").open(encoding="utf-8") as file:
        excluded = {
            (r["lemma"], r["definizione"]) for r in csv.DictReader(file, delimiter="\t")
        }
    with gzip.open(path, "rt", encoding="utf-8") as file:
        for line in file:
            entry = json.loads(line)
            word, pos = entry.get("word", ""), entry.get("pos", "")
            if (
                entry.get("lang_code") != "it"
                or pos not in POS
                or not WORD.fullmatch(word)
                or set(entry.get("tags", [])) & UNSUITABLE
                or "flessa" in entry.get("pos_title", "")
            ):
                continue
            for sense in entry.get("senses", []):
                if (
                    sense.get("form_of")
                    or sense.get("alt_of")
                    or set(sense.get("tags", [])) & UNSUITABLE
                ):
                    continue
                gloss = next(
                    (
                        g
                        for g in sense.get("glosses", [])
                        if usable(g, word) and (word, clean(g)) not in excluded
                    ),
                    "",
                )
                if not gloss:
                    continue
                # Preserve only lexical data, never quotations from external authors.
                row = {"w": word, "p": POS[pos], "d": clean(gloss), "s": "wiki"}
                sound = next(
                    (s["ipa"] for s in entry.get("sounds", []) if s.get("ipa")), ""
                )
                if sound:
                    row["ipa"] = sound
                ety = entry.get("etymology_texts", [])
                if (
                    len(ety) == 1
                    and 8 <= len(ety[0]) <= 230
                    and not META.search(ety[0])
                    and not re.search(r"^vedi |\(voce verbale\)|\{", ety[0], re.I)
                ):
                    row["ety"] = clean(ety[0])
                first = words.setdefault(word, row)
                if first is not row and row["d"] != first["d"]:
                    other = first.setdefault("alt", [])
                    if len(other) < 4 and all(s["d"] != row["d"] for s in other):
                        other.append({"p": row["p"], "d": row["d"]})
    return words


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("source", type=Path)
    parser.add_argument("--limit", type=int, default=30000)
    args = parser.parse_args()
    words = load_source(args.source)
    # The first snapshot stage also serves as the input for independent drafting.
    cache = ROOT / ".source-cache"
    cache.mkdir(exist_ok=True)
    dump(cache / "references.json", words)
    generated = ROOT / "data/verbario-it.jsonl"
    historical = ROOT / "data/tommaseo.tsv"
    if historical.exists():
        with historical.open(encoding="utf-8") as file:
            for record in csv.DictReader(file, delimiter="\t"):
                terms = record["parole"].split(", ")
                group = [int(record["articolo"]), terms]
                if record.get("estratto"):
                    group.append(record["estratto"])
                for term in terms:
                    if term in words:
                        words[term].setdefault("tom", []).append(group)
    if generated.exists():
        for line in generated.read_text(encoding="utf-8").splitlines():
            row = json.loads(line)
            if row["w"] in words:
                item = words[row["w"]]
                item.update(wiki=item["d"], d=row["d"], s="generated")
    with (ROOT / "data/uso-comune.tsv").open(encoding="utf-8") as file:
        for row in csv.DictReader(file, delimiter="\t"):
            word = row["lemma"]
            item = words.setdefault(word, {})
            if item.get("s") == "generated":
                raise ValueError(
                    f"{word} compare sia nella redazione originale sia negli adattamenti"
                )
            if "d" in item:
                item.setdefault("alt", []).insert(0, {"p": item["p"], "d": item["d"]})
                if item["p"] != row["categoria"]:
                    item.pop("ety", None)
                    item.pop("ipa", None)
            item.update(w=word, p=row["categoria"], d=row["definizione"], s="original")
    editorial = []
    with (ROOT / "data/editorial.tsv").open(encoding="utf-8") as file:
        for row in csv.DictReader(file, delimiter="\t"):
            word = row["lemma"]
            item = words.setdefault(word, {})
            if item.get("d"):
                item["wiki"] = item["d"]
            item.update(
                w=word,
                p=row["categoria"],
                d=row["definizione"],
                c=row["indizio"],
                e=row["esempio"],
                s="editorial",
            )
            editorial.append(word)
    edition = ROOT / "data/wordnet-it.jsonl"
    if edition.exists():
        for line in edition.read_text(encoding="utf-8").splitlines():
            r = json.loads(line)
            if r["w"] in words:
                words[r["w"]]["wn"] = {k: r[k] for k in ("id", "d", "en", "syn")}
    with (ROOT / "data/crusca.tsv").open(encoding="utf-8") as file:
        for row in csv.DictReader(file, delimiter="\t"):
            words[row["lemma"]]["cr"] = {
                "p": int(row["pagina"]),
                "n": int(row["foglio"]),
                "d": row["lettura"],
            }
    # Select across the alphabet; stable even when the dump is ordered by creation date.
    frequency_file = cache / "frequency.txt"
    frequency = (
        {
            line.split()[0]: i
            for i, line in enumerate(
                frequency_file.read_text(encoding="utf-8").splitlines()
            )
        }
        if frequency_file.exists()
        else {}
    )
    ordered = sorted(
        words.values(),
        key=lambda r: (
            r["s"] == "wiki",
            "wn" not in r,
            "tom" not in r,
            "cr" not in r,
            frequency.get(r["w"], 99999),
            hashlib.sha256(r["w"].encode()).digest(),
        ),
    )
    rows = sorted(ordered[: args.limit], key=lambda r: r["w"])
    OUT.mkdir(parents=True, exist_ok=True)
    for start in range(0, len(rows), SHARD):
        dump(OUT / f"part-{start // SHARD}.json", rows[start : start + SHARD])
    for path in OUT.glob("part-*.json"):
        if int(path.stem.split("-")[1]) * SHARD >= len(rows):
            path.unlink()
    index = [r["w"] for r in rows]
    dump(OUT / "index.json", index)
    indexes = {w: i for i, w in enumerate(index)}
    # The inaugural leaves are tailored to short, intersecting words.
    starters = [indexes[w] for w in editorial if 3 <= len(w) <= 12]
    starters.sort(
        key=lambda i: hashlib.sha256(("esordio:" + index[i]).encode()).digest()
    )
    starter_set = set(starters)
    eligible = [
        i
        for i, r in enumerate(rows)
        if 3 <= len(r["w"]) <= 15
        and len(r["d"]) < 190
        and i not in starter_set
        and r["w"] != "bastardo"
    ]
    # Fixed independent shuffle avoids coupling the calendar to alphabetical ordering.
    eligible.sort(
        key=lambda i: hashlib.sha256(("verbario:" + index[i]).encode()).digest()
    )
    dump(OUT / "calendar.json", {"first": starters, "pool": eligible})
    counts = {
        s: sum(r["s"] == s for r in rows)
        for s in ("wiki", "generated", "editorial", "original")
    }
    counts["wordnet"] = sum("wn" in r for r in rows)
    counts["tommaseo"] = sum("tom" in r for r in rows)
    counts["tommaseoPassi"] = len(
        {g[0] for r in rows for g in r.get("tom", []) if len(g) > 2}
    )
    facsimiles = [r["w"] for r in rows if "cr" in r]
    counts["crusca"] = len(facsimiles)
    counts["alt"] = sum(len(r.get("alt", [])) for r in rows)
    dump(
        OUT / "manifest.json",
        {
            "total": len(rows),
            "sources": counts,
            "shard": SHARD,
            "facsimiles": facsimiles,
            "sourceSha256": hashlib.file_digest(
                args.source.open("rb"), "sha256"
            ).hexdigest(),
            "source": "https://kaikki.org/itwiktionary/rawdata.html",
            "sourceLicense": "CC BY-SA 4.0",
        },
    )
    print(len(rows), counts, "daily", len(eligible) + len(starters))


if __name__ == "__main__":
    main()
