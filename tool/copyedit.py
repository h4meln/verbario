"""Proofread Italian variants from open sources with a local instruction model."""

import argparse
import concurrent.futures
import csv
import hashlib
import json
import re
from difflib import SequenceMatcher

from draft_entries import CACHE, ROOT, WRITE, chat

PROOF = """Sei un redattore madrelingua di un vocabolario italiano. Controlla la bozza per il lemma e l'accezione della fonte. Scrivi solo OK se la bozza è una definizione naturale, completa e precisa che conserva il significato della fonte. Se è sbagliata, poco idiomatica o manca, scrivi direttamente una definizione italiana migliore, breve e riformulata. Rispetta la categoria: per i verbi comincia con un infinito; per gli aggettivi usa una locuzione aggettivale o «Che…». Evita il lemma, ambiguità, parole ripetute e nuovi dettagli. Se la fonte è incomprensibile rispondi SCARTA. Una sola riga.
Esempi:
lemma: risanare (verbo); fonte: Riportare in efficacia. Bozza: Ritorno all'efficacia.
Risposta: Restituire efficienza a qualcosa che l'aveva perduta.
lemma: perseverante (aggettivo); fonte: Che non rinuncia a perseguire un obiettivo. Bozza: Che prosegue con costanza verso una meta.
Risposta: OK
lemma: giaciglio (sostantivo); fonte: Letto povero e improvvisato. Bozza: Una stanza di lusso.
Risposta: Letto di fortuna sistemato con mezzi modesti."""
BAD = re.compile(
    r"[<>{}\[\]*#|]|\.{2}|^per .*ved|^vedasi|^vedere |^vedi |\b(?:summa|tassonomia|omissis|scarta|bozza|lemma|definizione mancante)\b|^(?:Il quale|La quale|I quali|Le quali|Questo|Questa|Questi|Queste|È quando|E' quando|In un modo|È un termine|Okay|Ok\b)|\b(?:the|which|something|usually|that|often|used to|someone|with)\b|[\u4e00-\u9fff]",
    re.I,
)
INFINITIVE = re.compile(
    r"^[A-Za-zÀ-ÿ]*(?:are|ere|ire|rre|rsi|rla|rlo|rle|rli|rne|rci|rsene|gliela|sene)\b",
    re.I,
)


def lines(path):
    if path.exists():
        return [
            json.loads(s)
            for s in path.read_text(encoding="utf-8").splitlines()
            if s.endswith("}")
        ]
    return []


def signature(w, d, source):
    return hashlib.sha256("\n".join((w, d, source)).encode()).hexdigest()


def clean(row, text):
    text = text.strip().strip('«»"').strip().removeprefix("Risposta:").strip()
    if (
        not 14 <= len(text) <= 250
        or BAD.search(text)
        or not re.search("[a-zàèìòùé]", text)
    ):
        return None
    if row["p"] == "verbo" and not INFINITIVE.match(text):
        return None
    if row["p"] == "aggettivo" and re.match(
        r"^(?:Chi |Persona |Una persona |Colui |Un individuo )", text, re.I
    ):
        return None
    if re.search(r"\b" + re.escape(row["w"]) + r"\b", text, re.I):
        return None
    if re.search(r"\b(\w+(?: \w+)?)\s+(?:o |e )?(?:da )?\1\b", text, re.I):
        return None
    if set(re.findall(r"\d+", text)) != set(re.findall(r"\d+", row["d"])):
        return None
    text = text[:1].upper() + text[1:].rstrip(" .") + "."
    if SequenceMatcher(None, row["d"].casefold(), text.casefold()).ratio() > 0.82:
        return None
    return text


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--target", type=int, default=20000)
    parser.add_argument("--workers", type=int, default=12)
    parser.add_argument(
        "--fresh",
        action="store_true",
        help="Write directly from an open sense without a translation proposal.",
    )
    args = parser.parse_args()
    words = json.loads((CACHE / "references.json").read_text(encoding="utf-8"))
    freq = {
        s.split()[0]: i
        for i, s in enumerate(
            (CACHE / "frequency.txt").read_text(encoding="utf-8").splitlines()
        )
    }
    with (ROOT / "data/editorial.tsv").open(encoding="utf-8") as file:
        exclude = {r["lemma"] for r in csv.DictReader(file, delimiter="\t")}
    for path in ("data/uso-comune.tsv", "data/revisioni-verbario.tsv"):
        with (ROOT / path).open(encoding="utf-8") as file:
            exclude.update(r["lemma"] for r in csv.DictReader(file, delimiter="\t"))
    if args.fresh:
        exclude.update(r["w"] for r in lines(CACHE / "famiglie.jsonl"))
    exclude.update({"bastardo", "testa", "capo", "tesoro", "gente"})
    proposals = {}
    for name in (
        () if args.fresh else ("gemma-candidates.jsonl", "pivot-candidates.jsonl")
    ):
        for r in lines(CACHE / name):
            if r["w"] in words and r["w"] not in exclude:
                proposals.setdefault(r["w"], []).append(r)
    log = CACHE / "copyedit-out.jsonl"
    seen_path = CACHE / "copyedit-seen.txt"
    seen = (
        set(seen_path.read_text(encoding="utf-8").splitlines())
        if seen_path.exists()
        else set()
    )
    seen.update(r["w"] for r in lines(log))
    count = len(lines(log))
    with (
        log.open("a", encoding="utf-8") as file,
        seen_path.open("a", encoding="utf-8") as completed,
        concurrent.futures.ThreadPoolExecutor(args.workers) as pool,
    ):
        while count < args.target:
            audit = (
                {}
                if args.fresh
                else {r["hash"]: r for r in lines(CACHE / "quality.jsonl")}
            )
            offered = []
            for w, variants in proposals.items():
                if w in seen:
                    continue
                source = words[w]["d"]
                best = None
                for candidate in variants:
                    d = candidate["d"]
                    record = audit.get(signature(w, d, source))
                    if record is None:
                        continue
                    score = record["e"] if record["facts"] and record["c"] < 0.15 else 0
                    if clean(words[w], d) is None:
                        score -= 0.23
                    if best is None or score > best[0]:
                        best = (score, candidate)
                if best:
                    offered.append((best[0], w, best[1]))
            offered.sort(key=lambda t: (-t[0], freq.get(t[1], 99999), t[1]))
            if not offered:
                remaining = [
                    w
                    for w, row in words.items()
                    if w not in seen
                    and w not in exclude
                    and row["p"] in {"sostantivo", "aggettivo", "avverbio", "verbo"}
                    and 30 <= len(row["d"]) <= 190
                    and not BAD.search(row["d"])
                    and not re.search(
                        r"\.\.\.|\[|\]|vedi |\(di\)|contrazione di|participio passato|in modo [a-z]+\.$",
                        row["d"],
                        re.I,
                    )
                ]
                remaining.sort(key=lambda w: (freq.get(w, 99999), w))
                offered = [(0, w, {"w": w, "d": ""}) for w in remaining[:400]]
            if not offered:
                break

            def edit(item):
                _, w, candidate = item
                row = words[w]
                d = candidate["d"]
                if not d:
                    reply = chat(
                        WRITE,
                        f"Lemma: {w}. Categoria: {row['p']}. Fonte: {row['d']}\nRisposta:",
                        88,
                    )
                else:
                    reply = chat(
                        PROOF,
                        f"lemma: {w} ({row['p']}); fonte: {row['d']} Bozza: {d}\nRisposta:",
                        95,
                    )
                same = reply.strip(" .!").casefold() == "ok"
                edited = clean(row, d if same else reply)
                if not edited:
                    return w, None
                method = (
                    "gemma-redazione"
                    if not d
                    else (
                        candidate.get("method", "gemma") if same else "gemma-revisione"
                    )
                )
                return w, {"w": w, "d": edited, "method": method}

            jobs = [pool.submit(edit, item) for item in offered[:240]]
            for task in concurrent.futures.as_completed(jobs):
                w, record = task.result()
                if record:
                    file.write(
                        json.dumps(record, ensure_ascii=False, separators=(",", ":"))
                        + "\n"
                    )
                    file.flush()
                    count += 1
                seen.add(w)
                completed.write(w + "\n")
                completed.flush()
            print(
                "Esaminate",
                len(seen),
                "proposte in revisione,",
                count,
                "testi pronti al controllo semantico.",
                flush=True,
            )
    print("Totale", count, flush=True)


if __name__ == "__main__":
    main()
