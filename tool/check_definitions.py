"""Select one automatically checked adaptation per lemma. Inputs and audit stay local."""

import argparse
import csv
import gzip
import hashlib
import json
import re
import time
from functools import lru_cache
from pathlib import Path

import numpy as np
import onnxruntime as ort
from tokenizers import Tokenizer
from editorial_style import polished
from famiglie import exact_structure

ROOT = Path(__file__).resolve().parents[1]
CACHE = ROOT / ".source-cache"
UNFIT = re.compile(
    r"^per .*ved|^vedasi|^vedere |^vedi |\b(?:summa|tassonomia|omissis)\b|definizione (?:mancante|assente)|[<>{}\[\]]",
    re.I,
)


def jsonlines(path):
    if path.exists():
        for line in path.read_text(encoding="utf-8").splitlines():
            if line.endswith("}"):
                yield json.loads(line)


def signature(row, source):
    return hashlib.sha256("\n".join((row["w"], row["d"], source)).encode()).hexdigest()


def endorsed(row, score):
    return row.get("method") == "redazione-rivista" or (
        row.get("method") == "struttura-verificata"
        and score["c"] < 0.15
        and score.get("facts", True)
    )


def select(rows, audit, threshold, reverse=None):
    priority = {
        "redazione-rivista": 0,
        "struttura-verificata": 1,
        "redazione-strutturata": 2,
    }

    def rank(item):
        key, row = item
        score = audit[key]["e"]
        if reverse is not None:
            score = min(score, reverse[key]["e"])
        return priority.get(row.get("method"), 3), -score, row["w"]

    ranked = sorted(rows.items(), key=rank)
    used_words, used_texts, selected = set(), set(), []
    for key, row in ranked:
        score = audit[key]
        if not endorsed(row, score) and (
            score["e"] < threshold or score["c"] >= 0.15 or not score["facts"]
        ):
            continue
        gloss = " ".join(re.findall(r"\w+", row["d"].casefold()))
        if row["w"] not in used_words and gloss not in used_texts:
            selected.append(row)
            used_words.add(row["w"])
            used_texts.add(gloss)
    return selected


def italian_forms(refs):
    forms = set(refs) | {
        line.split()[0].casefold()
        for line in (CACHE / "frequency.txt").read_text(encoding="utf-8").splitlines()
    }
    with gzip.open(CACHE / "itwiktionary.jsonl.gz", "rt", encoding="utf-8") as file:
        for line in file:
            entry = json.loads(line)
            if entry.get("lang_code") == "it":
                forms.add(entry["word"].casefold())
    return forms


def editorial_revisions():
    with (ROOT / "data/revisioni-verbario.tsv").open(encoding="utf-8") as file:
        return {
            r["lemma"]: dict(
                w=r["lemma"], d=r["definizione"], method="redazione-rivista"
            )
            for r in csv.DictReader(file, delimiter="\t")
        }


@lru_cache(maxsize=180000)
def lexical_tokens(text):
    return frozenset(re.findall(r"[^\W\d_]{5,}", text.casefold()))


def compare(pairs, tokenizer, session, inputs):
    enc = tokenizer.encode_batch(pairs)
    vector = {
        k: np.asarray([getattr(s, a) for s in enc], dtype=np.int64)
        for k, a in inputs.items()
    }
    logits = session.run(None, vector)[0]
    scores = np.exp(logits - logits.max(axis=1, keepdims=True))
    return scores / scores.sum(axis=1, keepdims=True)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("drafts", type=Path, nargs="+")
    parser.add_argument("--target", type=int, default=10000)
    parser.add_argument("--watch", action="store_true")
    parser.add_argument("--min-entailment", type=float, default=0.70)
    parser.add_argument("--publish", type=Path)
    parser.add_argument("--audit", type=Path, default=CACHE / "quality.jsonl")
    parser.add_argument("--prior-audit", type=Path)
    parser.add_argument(
        "--reverse-audit",
        type=Path,
        help="Also require the adaptation to support the original sense.",
    )
    parser.add_argument(
        "--editorial",
        action="store_true",
        help="Apply final Italian copy edits before the independent score.",
    )
    args = parser.parse_args()
    refs = json.loads((CACHE / "references.json").read_text(encoding="utf-8"))
    with (ROOT / "data/editorial.tsv").open(encoding="utf-8") as file:
        exclude = {row["lemma"] for row in csv.DictReader(file, delimiter="\t")}
    with (ROOT / "data/uso-comune.tsv").open(encoding="utf-8") as file:
        exclude.update(row["lemma"] for row in csv.DictReader(file, delimiter="\t"))
    exclude.update({"bastardo", "testa", "capo", "tesoro", "gente"})
    if args.editorial:
        forms = italian_forms(refs)
    model = CACHE / "nli"
    tokenizer = Tokenizer.from_file(str(model / "tokenizer.json"))
    tokenizer.enable_padding(pad_id=0, pad_token="[PAD]")
    tokenizer.enable_truncation(256)
    opts = ort.SessionOptions()
    opts.intra_op_num_threads = 5
    opts.inter_op_num_threads = 1
    session = ort.InferenceSession(
        str(model / "model_quantized.onnx"),
        sess_options=opts,
        providers=["CPUExecutionProvider"],
    )
    attrs = {
        "input_ids": "ids",
        "attention_mask": "attention_mask",
        "token_type_ids": "type_ids",
    }
    inputs = {i.name: attrs[i.name] for i in session.get_inputs()}
    report = args.audit
    audit = {r["hash"]: r for r in jsonlines(report)}
    reverse = (
        {r["hash"]: r for r in jsonlines(args.reverse_audit)}
        if args.reverse_audit
        else {}
    )
    with report.open("a", encoding="utf-8") as log:
        while True:
            overrides = editorial_revisions() if args.editorial else {}
            if args.prior_audit:
                for r in jsonlines(args.prior_audit):
                    audit.setdefault(r["hash"], r)
            rows = {}
            for path in args.drafts:
                for r in jsonlines(path):
                    w = r["w"]
                    if args.editorial and w in refs:
                        r = polished(overrides.get(w, r), refs[w]["p"], refs[w]["d"])
                    if r is None:
                        continue
                    d = r["d"]
                    if (
                        args.editorial
                        and w in refs
                        and lexical_tokens(d).difference(
                            forms, lexical_tokens(refs[w]["d"])
                        )
                    ):
                        continue
                    if (
                        w not in refs
                        or w in exclude
                        or UNFIT.search(d)
                        or UNFIT.search(refs[w]["d"])
                    ):
                        continue
                    r.setdefault("method", "gemma")
                    if r["method"] == "redazione-strutturata" and exact_structure(
                        refs[w]["p"], refs[w]["d"], d
                    ):
                        r = dict(r, method="struttura-verificata")
                    rows[signature(r, refs[w]["d"])] = r
            for w, r in overrides.items():
                if w in refs and w not in exclude:
                    rows[signature(r, refs[w]["d"])] = r
            unseen = [key for key in rows if key not in audit]
            unseen.sort(key=lambda k: len(rows[k]["d"]) + len(refs[rows[k]["w"]]["d"]))
            for i in range(0, len(unseen), 24):
                keys = unseen[i : i + 24]
                pairs = [(refs[rows[key]["w"]]["d"], rows[key]["d"]) for key in keys]
                scores = compare(pairs, tokenizer, session, inputs)
                for key, (source, text), (entail, _, contra) in zip(
                    keys, pairs, scores
                ):
                    nums = lambda s: set(re.findall(r"\d+(?:[,.]\d+)?", s))
                    rec = dict(
                        w=rows[key]["w"],
                        hash=key,
                        e=round(float(entail), 4),
                        c=round(float(contra), 4),
                        facts=nums(source) == nums(text),
                    )
                    audit[key] = rec
                    log.write(json.dumps(rec, separators=(",", ":")) + "\n")
                log.flush()
            eligible = rows
            if args.reverse_audit:
                eligible = {
                    k: row
                    for k, row in rows.items()
                    if endorsed(row, audit[k])
                    or (
                        audit[k]["e"] >= args.min_entailment
                        and audit[k]["c"] < 0.15
                        and audit[k]["facts"]
                    )
                }
                pending = sorted(
                    (k for k in eligible if k not in reverse),
                    key=lambda k: len(refs[rows[k]["w"]]["d"]) + len(rows[k]["d"]),
                )
                with args.reverse_audit.open("a", encoding="utf-8") as file:
                    for start in range(0, len(pending), 24):
                        keys = pending[start : start + 24]
                        pairs = [(rows[k]["d"], refs[rows[k]["w"]]["d"]) for k in keys]
                        for k, (entail, _, contra) in zip(
                            keys, compare(pairs, tokenizer, session, inputs)
                        ):
                            rec = dict(
                                hash=k,
                                e=round(float(entail), 4),
                                c=round(float(contra), 4),
                            )
                            reverse[k] = rec
                            file.write(json.dumps(rec, separators=(",", ":")) + "\n")
                        file.flush()
                eligible = {
                    k: row
                    for k, row in eligible.items()
                    if endorsed(row, reverse[k])
                    or (reverse[k]["e"] >= 0.50 and reverse[k]["c"] < 0.15)
                }
            accepted = select(
                eligible,
                audit,
                args.min_entailment,
                reverse if args.reverse_audit else None,
            )
            print(
                len(rows),
                "proposte esaminate,",
                len(accepted),
                "lemmi distinti ammessi",
                flush=True,
            )
            if args.publish and (len(accepted) >= args.target or not args.watch):
                if len(accepted) < args.target:
                    raise SystemExit("Voci verificate insufficienti")
                selected = sorted(accepted[: args.target], key=lambda r: r["w"])
                args.publish.write_text(
                    "".join(
                        json.dumps(r, ensure_ascii=False, separators=(",", ":")) + "\n"
                        for r in selected
                    ),
                    encoding="utf-8",
                )
                break
            if len(accepted) >= args.target or not args.watch:
                break
            time.sleep(12)


if __name__ == "__main__":
    main()
