"""Create Italian glosses and crossword clues from aligned open sense IDs.

Install ctranslate2 and sentencepiece in a separate environment. This tool runs
offline once the three inputs (WordNet, MultiWordNet and OPUS-MT) are present.
"""

import argparse
import collections
import csv
import json
import re
import zipfile
from pathlib import Path
import ctranslate2
import sentencepiece as spm

ROOT = Path(__file__).resolve().parents[1]
CACHE = ROOT / ".source-cache"
POS = {"n": "sostantivo", "v": "verbo", "a": "aggettivo", "r": "avverbio"}
WORD = re.compile(r"[a-zàèéìòóù]{3,18}")
EXCLUDE = re.compile(
    r"offensive|vulgar|derogatory|racial slur|obscene|offensively|contemptuous|sexual|a unit of .* equal to|archaic|obsolete|a native or inhabitant of|the cardinal number|a terrorist|a drug used|United States [A-Z]|<|\\",
    re.I,
)


def synsets():
    concepts = {}
    with zipfile.ZipFile(CACHE / "wordnet.zip") as archive:
        for name in ("noun", "verb", "adj", "adv"):
            for line in archive.read("wordnet/data." + name).decode().splitlines():
                if not line[:1].isdigit():
                    continue
                spec, gloss = line.split(" | ", 1)
                tokens = spec.split()
                pos = tokens[2].replace("s", "a")
                gloss = gloss.split('; "')[0].strip().rstrip(";. ")
                start = 4 + 2 * int(tokens[3], 16)
                relations = [
                    tokens[i : i + 4]
                    for i in range(start + 1, start + 1 + int(tokens[start]) * 4, 4)
                ]
                parents = [
                    f"{target}-{part.replace('s', 'a')}"
                    for rel, target, part, _ in relations
                    if rel == "@"
                ]
                concepts[tokens[0] + "-" + pos] = {
                    "en": gloss,
                    "pos": pos,
                    "parents": parents,
                    "terms": [],
                }
    with (CACHE / "multiwordnet.tab").open(encoding="utf-8") as file:
        for line in file:
            parts = line.rstrip().split("\t")
            if len(parts) != 3 or parts[1] != "ita:lemma":
                continue
            sense, _, term = parts
            if (
                sense in concepts
                and WORD.fullmatch(term)
                and term not in concepts[sense]["terms"]
            ):
                concepts[sense]["terms"].append(term)
    return concepts


def candidates(preferred=None):
    preferred = preferred or {}
    concepts = synsets()
    refs = json.loads((CACHE / "references.json").read_text(encoding="utf-8"))
    freq = {
        line.split()[0]: i
        for i, line in enumerate(
            (CACHE / "frequency.txt").read_text(encoding="utf-8").splitlines()
        )
    }
    editorial = {
        l.split("\t")[0]
        for l in (ROOT / "data/editorial.tsv").read_text(encoding="utf-8").splitlines()
    }
    senses = collections.Counter(w for c in concepts.values() for w in c["terms"])
    result = []
    for syn, c in concepts.items():
        gloss = c["en"]
        if syn not in preferred.values() and not (
            20 <= len(gloss) <= 190
            and not EXCLUDE.search(gloss)
            and not re.search(r"\d{3}|[;:()]", gloss)
        ):
            continue
        for word in c["terms"]:
            if word in preferred and preferred[word] != syn:
                continue
            if syn in preferred.values() and preferred.get(word) != syn:
                continue
            if (
                word in editorial
                or word not in refs
                or refs[word]["p"] != POS[c["pos"]]
            ):
                continue
            if c["pos"] == "v" and not word.endswith(
                ("are", "ere", "ire", "rre", "rsi")
            ):
                continue
            synonyms = [
                w for w in c["terms"] if w != word and word not in w and w not in word
            ]
            synonyms.sort(key=lambda w: freq.get(w, 99999))
            parents = [
                t
                for parent in c["parents"]
                if parent in concepts
                for t in concepts[parent]["terms"]
                if t not in c["terms"]
            ]
            score = (
                word not in preferred,
                senses[word] > 2,
                not synonyms,
                freq.get(word, 90000),
                len(gloss),
                word,
            )
            result.append(
                (
                    score,
                    {
                        "w": word,
                        "p": POS[c["pos"]],
                        "en": gloss,
                        "id": syn,
                        "syn": synonyms[:3],
                        "parent": parents[:1],
                    },
                )
            )
    ordered = sorted(result, key=lambda r: r[0])
    used_words = set()
    used_senses = set()
    for _, row in ordered:
        if row["w"] not in used_words and row["id"] not in used_senses:
            used_words.add(row["w"])
            used_senses.add(row["id"])
            yield row


def valid(text, row):
    if not 12 <= len(text) <= 270 or not re.search(r"[a-zàèéìòù]", text):
        return False
    if text.lower() == row["en"].lower() or len(set(text.lower().split())) < 3:
        return False
    if re.search(
        r"\b(?:the|which|something|being|usually|that|often|used to|someone|with)\b|<unk>|[{}<>]|(.{7,})\1\1",
        text,
        re.I,
    ):
        return False
    return not re.search(r"\b" + re.escape(row["w"]) + r"\b", text, re.I)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--target", type=int, default=10000)
    parser.add_argument("--device", default="cpu")
    parser.add_argument("--batch", type=int, default=64)
    args = parser.parse_args()
    model = CACHE / "opus"
    source = spm.SentencePieceProcessor(model_file=str(model / "source.spm"))
    target = spm.SentencePieceProcessor(model_file=str(model / "target.spm"))
    translator = ctranslate2.Translator(
        str(model),
        device=args.device,
        compute_type="int8" if args.device == "cpu" else "int8_float16",
        intra_threads=6,
    )
    path = ROOT / "data/wordnet-it.jsonl"
    with (ROOT / "data/wordnet-revisioni.tsv").open(encoding="utf-8") as file:
        edits = list(csv.DictReader(file, delimiter="\t"))
    revisions = {r["lemma"]: r["definizione"] for r in edits}
    preferred = {r["lemma"]: r["synset"] for r in edits if r.get("synset")}
    available = list(candidates(preferred))
    replacements = {r["w"]: r for r in available if r["w"] in preferred}
    if set(replacements) != set(preferred):
        raise ValueError("Identificatore MultiWordNet assente per una voce revisionata")
    if path.exists():
        existing = [
            json.loads(line) for line in path.read_text(encoding="utf-8").splitlines()
        ]
        for r in existing:
            if r["w"] in replacements:
                r.update(replacements[r["w"]])
            if r["w"] in revisions:
                r["d"] = revisions[r["w"]]
        assert len({r["id"] for r in existing}) == len(existing)
        temp = path.with_suffix(".tmp")
        temp.write_text(
            "".join(
                json.dumps(r, ensure_ascii=False, separators=(",", ":")) + "\n"
                for r in existing
            ),
            encoding="utf-8",
        )
        temp.replace(path)
    have = (
        {json.loads(l)["w"] for l in path.read_text(encoding="utf-8").splitlines()}
        if path.exists()
        else set()
    )
    rows = [r for r in available if r["w"] not in have]
    print("Candidati", len(rows), "già pronti", len(have), flush=True)
    with path.open("a", encoding="utf-8") as file:
        for offset in range(0, len(rows), args.batch):
            if len(have) >= args.target:
                break
            batch = rows[offset : offset + args.batch]
            inputs = [
                source.encode(r["en"][:1].upper() + r["en"][1:] + ".", out_type=str)
                + ["</s>"]
                for r in batch
            ]
            translations = translator.translate_batch(
                inputs, beam_size=3, max_decoding_length=100, no_repeat_ngram_size=4
            )
            for row, t in zip(batch, translations):
                d = target.decode(t.hypotheses[0]).strip().strip('"').strip(" .")
                if not valid(d, row):
                    continue
                row["d"] = revisions.get(row["w"], d[:1].upper() + d[1:] + ".")
                file.write(
                    json.dumps(row, ensure_ascii=False, separators=(",", ":")) + "\n"
                )
                have.add(row["w"])
                if len(have) >= args.target:
                    break
            file.flush()
            if offset % (args.batch * 5) == 0:
                print("Voci", len(have), flush=True)
    print("Totale", len(have), flush=True)


if __name__ == "__main__":
    main()
