"""Extract traceable word groups from Tommaseo's public-domain 1892 edition."""

import csv
import hashlib
import json
import re
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CACHE = ROOT / ".source-cache"
# Only complete, one-line headings made of attested Italian lemmas.
TERM = r"[A-ZÀÈÉÌÒÙ][a-zàèéìòóù]{2,}"
HEADING = re.compile(
    rf"^[ \t]*(\d{{1,4}})\.[ \t]*\n[ \t]*(({TERM})(?:[ \t]*,[ \t]+{TERM}){{1,7}})\.[ \t]*$",
    re.M,
)


def opening(discussion, terms, vocabulary):
    """Keep opening sentences only when the OCR tokens can be read as Italian."""
    first = re.split(r"\n\s*\n", discussion.strip(), maxsplit=1)[0].strip(" \t—-")
    first = re.sub(r"(?<=[a-zàèéìòù])-[ \t]*\n\s*(?=[a-zàèéìòù])", "", first)
    first = re.sub(r"\(\d{1,2}\)", "", first)
    first = re.sub(r"\s+", " ", first).strip()
    sentences = []
    for match in re.finditer(r"[^.!?]+[.!?]", first):
        sentence = match.group().strip()
        if (
            not sentence
            or not sentence[0].isupper()
            or not re.fullmatch(r"[A-Za-zÀ-ÖØ-öø-ÿ ’',:;—-]+[.!?]", sentence)
        ):
            break
        words = re.findall(r"[a-zàèéìòù]+", sentence.lower())
        if len(words) < 4 or any(len(w) > 2 and w not in vocabulary for w in words):
            break
        sentence = re.sub(r"\s+([,;:.!?])", r"\1", sentence).replace("'", "’")
        if len(" ".join([*sentences, sentence])) > 420:
            break
        sentences.append(sentence)
        if len(sentences) >= 2:
            break
    result = " ".join(sentences)
    if len(result) >= 45 and any(
        re.search(r"\b" + t + r"\b", result, re.I) for t in terms
    ):
        return result
    return ""


def extract(text, words, vocabulary):
    raw = []
    matches = list(HEADING.finditer(text))
    for i, match in enumerate(matches):
        terms = [s.strip().lower() for s in match[2].split(",")]
        if len(set(terms)) != len(terms) or any(t not in words for t in terms):
            continue
        end = min(
            matches[i + 1].start() if i + 1 < len(matches) else len(text),
            match.end() + 4200,
        )
        discussion = text[match.end() : end]
        if not all(
            re.search(r"\b" + re.escape(t) + r"\b", discussion, re.I) for t in terms
        ):
            continue
        raw.append((int(match[1]), terms, opening(discussion, terms, vocabulary)))
    # Erroneous OCR numerals are common; retain an article number only when it
    # falls between both adjacent identified numbers in the printed sequence.
    counts = Counter(row[0] for row in raw)
    for i in range(1, len(raw) - 1):
        n, terms, excerpt = raw[i]
        if counts[n] == 1 and 0 < n - raw[i - 1][0] < 65 and 0 < raw[i + 1][0] - n < 65:
            yield n, terms, excerpt


def main():
    refs = json.loads((CACHE / "references.json").read_text(encoding="utf-8"))
    source = CACHE / "tommaseo-1892.txt"
    with source.open("rb") as f:
        if (
            hashlib.file_digest(f, "sha1").hexdigest()
            != "a600b3167d223f349cc3fcac0c40e89c06665c62"
        ):
            raise SystemExit(
                "La trascrizione non corrisponde al volume di Internet Archive."
            )
    text = source.read_text(encoding="utf-8-sig")
    vocabulary = set(refs) | {
        line.split()[0].casefold()
        for line in (CACHE / "frequency.txt").read_text(encoding="utf-8").splitlines()
    }
    groups = list(extract(text, refs, vocabulary))
    with (ROOT / "data/tommaseo.tsv").open("w", encoding="utf-8", newline="") as file:
        writer = csv.writer(file, delimiter="\t", lineterminator="\n")
        writer.writerow(["articolo", "parole", "estratto"])
        for n, terms, excerpt in groups:
            row = [n, ", ".join(terms)]
            if excerpt:
                row.append(excerpt)
            writer.writerow(row)
    print(
        len(groups),
        "gruppi storici,",
        len({w for _, terms, _ in groups for w in terms}),
        "lemmi,",
        sum(bool(row[2]) for row in groups),
        "passi leggibili",
    )


if __name__ == "__main__":
    main()
