"""Redazione locale e controllo sul significato. Nessuna chiamata a servizi IA esterni.

Il redattore riceve il lemma, la categoria e un'accezione con licenza aperta. Un secondo
passaggio confronta la bozza con l'accezione completa della fonte aperta.
L'output è una rielaborazione assistita da IA attribuita a Wikizionario.
"""

import argparse
import concurrent.futures
import csv
import hashlib
import json
import re
import time
import urllib.request
from difflib import SequenceMatcher
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CACHE = ROOT / ".source-cache"
TOKENS = re.compile(r"[a-zàèéìòóù]{3,}", re.I)
STOP = set(
    """della dello delle degli nella nello nelle negli dallo dalla dalle dagli dagli sulla sullo sulle sugli che per del con come una uno dei cui tra nel dal alla agli alle sua suo sue suoi loro anche viene essere sono della della qualche qualcosa qualcuno proprio propria forma fatto parte molto modo persona cose quella quello questo questa ogni spesso usato usata capace grado avere quando quale quali modo maniera detto detta senso termine chi hanno sua più può mediante tale""".split()
)
BAD = re.compile(
    r"[<>{}\[\]*#|]|\b(?:lemma|sostantivo italiano|aggettivo italiano|prima persona|fonte|Wikizionario|termine indica|non conosco|traduzione)\b|\b(?:the|which|something)\b|[\u4e00-\u9fff]",
    re.I,
)
WRITE = """Sei il redattore di un almanacco italiano. Scrivi UNA definizione breve e concreta del lemma nel senso precisato dalla fonte. Usa parole tue, conservando i tratti che distinguono questo significato. Non aggiungere supposizioni né esempi. Non elencare sinonimi e non ripetere il lemma. Un verbo si definisce con un infinito, un nome con un sintagma nominale. Basta una frase semplice, anche corta.
Esempio: 'argine', sostantivo. Fonte: rialzo artificiale edificato per impedire ai fiumi di straripare. Risposta: Terrapieno che trattiene le acque di un fiume durante le piene.
Esempio: 'socchiudere', verbo. Fonte: chiudere lasciando una stretta apertura. Risposta: Accostare i battenti senza farli combaciare del tutto.
Restituisci soltanto la definizione italiana."""
VERIFY = """Sei il revisore di un dizionario italiano. Devi verificare una definizione nuova (B) confrontandola con il significato documentato (A) per il lemma e la categoria indicati. Rispondi S solo se B è naturale, grammaticalmente corretta e semanticamente precisa in questa accezione. Rispondi N se introduce particolari infondati, è vaga, circolare, confonde l'azione con chi la compie, ha un altro significato, contiene errori o è incompleta. Le due frasi possono usare parole diverse. Rispondi solo S o N."""


def chat(instruction, prompt, limit, verify=False):
    data = {
        "messages": [{"role": "user", "content": instruction + "\n\n" + prompt}],
        "max_tokens": limit,
        "temperature": 0.0 if verify else 0.24,
        "stop": ["\n"],
        "seed": 82,
    }
    if verify:
        data["grammar"] = 'root ::= "S" | "N"'
    req = urllib.request.Request(
        "http://127.0.0.1:18479/v1/chat/completions",
        json.dumps(data).encode(),
        {"Content-Type": "application/json"},
    )
    for n in range(3):
        try:
            with urllib.request.urlopen(req, timeout=240) as r:
                choice = json.load(r)["choices"][0]
            return (
                ""
                if choice["finish_reason"] == "length" and not verify
                else choice["message"]["content"].strip()
            )
        except OSError:
            if n == 2:
                raise
            time.sleep(2**n)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--target", type=int, default=10000)
    parser.add_argument("--workers", type=int, default=12)
    args = parser.parse_args()
    refs = json.loads((CACHE / "references.json").read_text(encoding="utf-8"))
    freq = {
        l.split()[0]: i
        for i, l in enumerate(
            (CACHE / "frequency.txt").read_text(encoding="utf-8").splitlines()
        )
    }
    excluded = {
        r["lemma"]
        for r in csv.DictReader(
            (ROOT / "data/editorial.tsv").open(encoding="utf-8"), delimiter="\t"
        )
    }
    path = CACHE / "gemma-candidates.jsonl"
    have = (
        {json.loads(l)["w"] for l in path.read_text(encoding="utf-8").splitlines()}
        if path.exists()
        else set()
    )
    seen_path = CACHE / "editor-reviewed.txt"
    seen = (
        set(seen_path.read_text(encoding="utf-8").splitlines())
        if seen_path.exists()
        else set()
    )

    def process(r):
        word, pos, original = r["w"], r["p"], r["d"]
        prompt = f"Lemma: {word}. Categoria: {pos}. Fonte: {original}\nRisposta:"
        d = chat(WRITE, prompt, 88).strip('"«» ')
        if (
            not 18 <= len(d) <= 200
            or d[-1:] not in ".!"
            or ". ." in d
            or d.count(",") > 3
        ):
            return None
        if BAD.search(d) or re.search(r"\b" + re.escape(word) + r"\b", d, re.I):
            return None
        if SequenceMatcher(None, d.lower(), original.lower()).ratio() > 0.77:
            return None
        verdict = chat(VERIFY, f"Lemma: {word} ({pos})\nA: {original}\nB: {d}", 3, True)
        return {"w": word, "d": d} if verdict == "S" else None

    def eligible(r):
        if r["w"] in excluded or r["w"] in have or r["w"] in seen:
            return False
        return (
            freq.get(r["w"], 99999) >= 230
            and r["p"] in {"sostantivo", "aggettivo", "avverbio", "verbo"}
            and 24 <= len(r["d"]) <= 210
            and not re.search(
                r"tassonomia|citazion|femminile di|maschile di|prima persona|seconda persona|terza persona|^participio|^variante|^forma flessa|^plurale|^grafia|^femminile|^maschile|^abbreviazione|^sigla|definizione mancante|\bvolgare\b|\bvulg\b",
                r["d"],
                re.I,
            )
            and (
                r["p"] != "verbo"
                or r["w"].endswith(("are", "ere", "ire", "rre", "rsi"))
            )
            and len(r["w"]) >= 3
        )

    queue = iter(
        sorted(
            (r for r in refs.values() if eligible(r)),
            key=lambda r: (
                freq.get(r["w"], 99999),
                hashlib.sha256(r["w"].encode()).digest(),
            ),
        )
    )
    count = len(have)
    with (
        path.open("a", encoding="utf-8") as file,
        seen_path.open("a", encoding="utf-8") as reviewed,
        concurrent.futures.ThreadPoolExecutor(args.workers) as pool,
    ):
        pending = {}

        def add():
            r = next(queue, None)
            if r:
                pending[pool.submit(process, r)] = r["w"]

        for _ in range(args.workers):
            add()
        while pending and count < args.target:
            done, _ = concurrent.futures.wait(
                pending, return_when=concurrent.futures.FIRST_COMPLETED
            )
            for future in done:
                word = pending.pop(future)
                row = future.result()
                if row and count < args.target:
                    file.write(
                        json.dumps(row, ensure_ascii=False, separators=(",", ":"))
                        + "\n"
                    )
                    file.flush()
                    count += 1
                    if count % 100 == 0:
                        print("Voci accolte:", count, flush=True)
                reviewed.write(word + "\n")
                reviewed.flush()
                if count < args.target:
                    add()
    print("Voci redatte e verificate automaticamente:", count, flush=True)


if __name__ == "__main__":
    main()
