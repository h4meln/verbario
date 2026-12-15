"""Select one automatically checked adaptation per lemma. Inputs and audit stay local."""

import argparse
import csv
import hashlib
import json
import re
import time
from pathlib import Path

import numpy as np
import onnxruntime as ort
from tokenizers import Tokenizer
from editorial_style import polished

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


def select(rows, audit, threshold):
    ranked = sorted(rows.items(), key=lambda item: (-audit[item[0]]["e"], item[1]["w"]))
    used_words, used_texts, selected = set(), set(), []
    for key, row in ranked:
        score = audit[key]
        if score["e"] < threshold or score["c"] >= 0.15 or not score["facts"]:
            continue
        gloss = " ".join(re.findall(r"\w+", row["d"].casefold()))
        if row["w"] not in used_words and gloss not in used_texts:
            selected.append(row)
            used_words.add(row["w"])
            used_texts.add(gloss)
    return selected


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
        "--editorial",
        action="store_true",
        help="Apply final Italian copy edits before the independent score.",
    )
    args = parser.parse_args()
    refs = json.loads((CACHE / "references.json").read_text(encoding="utf-8"))
    with (ROOT / "data/editorial.tsv").open(encoding="utf-8") as file:
        exclude = {row["lemma"] for row in csv.DictReader(file, delimiter="\t")}
    exclude.update({"bastardo", "testa", "capo", "tesoro", "gente"})
    overrides = {}
    if args.editorial:
        with (ROOT / "data/revisioni-verbario.tsv").open(encoding="utf-8") as file:
            overrides = {
                r["lemma"]: dict(
                    w=r["lemma"], d=r["definizione"], method="redazione-rivista"
                )
                for r in csv.DictReader(file, delimiter="\t")
            }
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
    with report.open("a", encoding="utf-8") as log:
        while True:
            if args.prior_audit:
                for r in jsonlines(args.prior_audit):
                    audit.setdefault(r["hash"], r)
            rows = {}
            for path in args.drafts:
                for r in jsonlines(path):
                    w = r["w"]
                    if args.editorial and w in refs:
                        r = polished(overrides.get(w, r), refs[w]["p"])
                    if r is None:
                        continue
                    d = r["d"]
                    if (
                        w not in refs
                        or w in exclude
                        or UNFIT.search(d)
                        or UNFIT.search(refs[w]["d"])
                    ):
                        continue
                    r.setdefault("method", "gemma")
                    rows[signature(r, refs[w]["d"])] = r
            for w, r in overrides.items():
                if w in refs and w not in exclude:
                    rows[signature(r, refs[w]["d"])] = r
            unseen = [key for key in rows if key not in audit]
            unseen.sort(key=lambda k: len(rows[k]["d"]) + len(refs[rows[k]["w"]]["d"]))
            for i in range(0, len(unseen), 24):
                keys = unseen[i : i + 24]
                pairs = [(refs[rows[key]["w"]]["d"], rows[key]["d"]) for key in keys]
                enc = tokenizer.encode_batch(pairs)
                vector = {
                    k: np.asarray([getattr(s, a) for s in enc], dtype=np.int64)
                    for k, a in inputs.items()
                }
                logits = session.run(None, vector)[0]
                scores = np.exp(logits - logits.max(axis=1, keepdims=True))
                scores /= scores.sum(axis=1, keepdims=True)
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
            accepted = select(rows, audit, args.min_entailment)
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
