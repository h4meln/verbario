"""Produce alternative Italian formulations of CC BY-SA Wikizionario senses with local OPUS-MT.

Back-translation produces candidates, never publication approval. Feed the output
to check_definitions.py before building the edition.
"""

import argparse
import hashlib
import json
import re
from difflib import SequenceMatcher
from pathlib import Path
import ctranslate2
import sentencepiece as spm

ROOT = Path(__file__).resolve().parents[1]
CACHE = ROOT / ".source-cache"
JUNK = re.compile(
    r"indicativo|seconda persona|terza persona|prima persona|forma flessa|plurale di|participio|definizione mancante|tassonomia|citazion|vedi |vedere anche|singolare femminile|femminile singolare|maschile singolare|^abbreviazione|^sigla|^sillaba|^grafia|^lezione alternativa|^variante di|^lettera |^pronuncia |^prefisso|^suffisso|vocabolo volgare|termine offensivo|^vedasi|^per .*?ved|^al plurale|https?:|[\[\]<>{}]",
    re.I,
)
BAD_OUTPUT = re.compile(
    r"\b(?:the|which|something|being|usually|that|often|used to|someone|with)\b|<unk>|[{}<>]|(.{7,})\1\1|\. \.|di o relativo|di o relativ|in un modo|di un modo|di pertinenza|di cui sopra|come segue",
    re.I,
)


class Engine:
    def __init__(self, path, device):
        self.source = spm.SentencePieceProcessor(model_file=str(path / "source.spm"))
        self.target = spm.SentencePieceProcessor(model_file=str(path / "target.spm"))
        self.net = ctranslate2.Translator(
            str(path),
            device=device,
            compute_type="int8_float16" if device == "cuda" else "int8",
            intra_threads=5,
        )

    def convert(self, texts, variants):
        tokens = [self.source.encode(t, out_type=str) + ["</s>"] for t in texts]
        out = self.net.translate_batch(
            tokens,
            beam_size=max(3, variants),
            num_hypotheses=variants,
            max_decoding_length=110,
            no_repeat_ngram_size=4,
        )
        return [
            [self.target.decode(option).strip() for option in result.hypotheses]
            for result in out
        ]


def candidates(row, glosses):
    source = row["d"].lower()
    out = []
    for d in glosses:
        d = d.strip(' "«».')
        if not 16 <= len(d) <= 265 or BAD_OUTPUT.search(d) or JUNK.search(d):
            continue
        d = d[:1].upper() + d[1:] + "."
        if re.search(r"\b" + re.escape(row["w"]) + r"\b", d, re.I):
            continue
        if d.count("(") != d.count(")") or d.count(",") > 4:
            continue
        a = set(re.findall(r"\w+", source))
        b = set(re.findall(r"\w+", d.lower()))
        sim = SequenceMatcher(None, source, d.lower()).ratio()
        if not 0.13 <= sim < 0.80 or len(a ^ b) < 3:
            continue
        if set(re.findall(r"\d+", source)) != set(re.findall(r"\d+", d)):
            continue
        if d not in out:
            out.append(d)
    return out


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--device", default="cuda")
    parser.add_argument("--batch", type=int, default=80)
    args = parser.parse_args()
    words = json.loads((CACHE / "references.json").read_text(encoding="utf-8"))
    freq = {
        s.split()[0]: i
        for i, s in enumerate(
            (CACHE / "frequency.txt").read_text(encoding="utf-8").splitlines()
        )
    }
    rows = [
        r
        for r in words.values()
        if 18 <= len(r["d"]) <= 220
        and not JUNK.search(r["d"])
        and r["p"] in {"sostantivo", "aggettivo", "avverbio", "verbo"}
        and (r["p"] != "verbo" or r["w"].endswith(("are", "ere", "ire", "rre", "rsi")))
    ]
    rows.sort(
        key=lambda r: (
            freq.get(r["w"], 99999),
            hashlib.sha256(r["w"].encode()).digest(),
        )
    )
    to_en = Engine(CACHE / "opus-it-en-v2", args.device)
    to_it = Engine(CACHE / "opus", args.device)
    path = CACHE / "pivot-candidates.jsonl"
    seen_path = CACHE / "pivot-seen.txt"
    seen = (
        set(seen_path.read_text(encoding="utf-8").splitlines())
        if seen_path.exists()
        else set()
    )
    rows = [r for r in rows if r["w"] not in seen]
    with (
        path.open("a", encoding="utf-8") as file,
        seen_path.open("a", encoding="utf-8") as done,
    ):
        for i in range(0, len(rows), args.batch):
            batch = rows[i : i + args.batch]
            english = to_en.convert([r["d"] for r in batch], 1)
            italian = to_it.convert([g[0] for g in english], 3)
            for row, variants in zip(batch, italian):
                for d in candidates(row, variants):
                    file.write(
                        json.dumps(
                            {"w": row["w"], "d": d, "method": "opus"},
                            ensure_ascii=False,
                            separators=(",", ":"),
                        )
                        + "\n"
                    )
                done.write(row["w"] + "\n")
            file.flush()
            done.flush()
            if i % (5 * args.batch) == 0:
                print("Accezioni elaborate", i + len(batch), "/", len(rows), flush=True)


if __name__ == "__main__":
    main()
