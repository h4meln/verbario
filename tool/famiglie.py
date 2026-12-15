"""Redact regular lexical families without translating Italian names or technical terms."""

import argparse
import json
import re
from functools import lru_cache
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def indirect(obj):
    for article, form in (
        ("l’", "all’"),
        ("il ", "al "),
        ("la ", "alla "),
        ("lo ", "allo "),
        ("le ", "alle "),
        ("gli ", "agli "),
        ("i ", "ai "),
    ):
        if obj.startswith(article):
            return form + obj[len(article) :]
    return ("ad " if obj.casefold().startswith("a") else "a ") + obj


def adverb(source, refs):
    match = re.fullmatch(r"In (?:modo|maniera) ([a-zàèéìòù]+)", source)
    if not match:
        return None
    word = match[1]
    alternatives = [word]
    if word.endswith("a"):
        alternatives.append(word[:-1] + "o")
    for form in alternatives:
        base = refs.get(form)
        if not base or base["p"] != "aggettivo":
            continue
        definition = base["d"].rstrip(".").replace("'", "’")
        if len(definition) > 125 or re.search(r"[;:()\[\]!?]|\. ", definition):
            continue
        if m := re.fullmatch(r"Che (?:riguarda|concerne) (.+)", definition):
            return "Con riferimento " + indirect(m[1]) + "."
        if m := re.fullmatch(
            r"(?:Che è )?(?:relativo|attinente|inerente) (a.+)", definition, re.I
        ):
            return "Per ciò che si riferisce " + m[1] + "."
        if m := re.fullmatch(
            r"Che (?:manifesta|dimostra|denota|esprime|rivela) (.+)", definition
        ):
            return "In modo tale da esprimere " + m[1] + "."
        if m := re.fullmatch(r"(?:Che è )?[Pp]rivo di (.+)", definition):
            items = re.sub(r", di |, d’", ", ", m[1])
            return "Senza " + items.replace(" e di ", " e ") + "."
    return None


REGULAR = {
    "sostantivo": [
        (
            r"Diminutivo di ([a-zàèéìòù]+)",
            "Forma che attribuisce valore diminutivo a «{}».",
        ),
        (
            r"Accrescitivo di ([a-zàèéìòù]+)",
            "Forma di «{}» che esprime aumento di dimensione o di intensità.",
        ),
        (
            r"Studioso (di .+|dell[aoe] .+|del .+|dell’.+|dei .+|degli .+)",
            "Persona che si dedica allo studio {}.",
        ),
        (
            r"(?:Caratteristica|Proprietà) di (chi .+|ciò che .+)",
            "Qualità che si riconosce in {}.",
        ),
        (r"Condizione (?:propria )?di (chi .+)", "Situazione in cui si trova {}."),
        (r"Mancanza di (.+)", "Condizione caratterizzata dall’assenza di {}."),
        (r"Avversione per (.+)", "Sentimento di forte rifiuto per {}."),
        (r"Tendenza (ad? .+)", "Inclinazione che porta {}."),
        (
            r"Capacità di ([a-zàèéìòù]+(?:are|ere|ire|rre|rsi)\b.*)",
            "Facoltà che consente di {}.",
        ),
        (r"Colui che (.+)", "Persona che {}."),
        (r"Abitante di (.+)", "Chi abita nel territorio di {}."),
        (r"Unità monetaria (.+)", "Moneta impiegata come unità di conto {}."),
        (r"Periodo di tempo (.+)", "Intervallo di tempo {}."),
        (
            r"Strumento (?:per|atto a) ([a-zàèéìòù]+(?:are|ere|ire|rre)\b.*)",
            "Strumento che consente di {}.",
        ),
        (r"Scienza che si occupa (d.+)", "Disciplina dedicata allo studio {}."),
        (r"Nome comune di (.+)", "Denominazione d’uso corrente riferita a {}."),
    ],
    "aggettivo": [
        (r"Che (?:è senza|è privo di) (.+)", "Che manca di {}."),
        (r"In grado di (.+)", "Che ha la capacità di {}."),
        (r"Che presenta la forma di (.+)", "Che ricorda per la forma {}."),
        (r"Riferito (a.+)", "Che si riferisce {}."),
        (r"Proprio di (.+)", "Caratteristico di {}."),
        (r"Che appartiene (a.+)", "Appartenente {}."),
        (r"Che ha la proprietà di (.+)", "Caratterizzato dalla capacità di {}."),
        (r"Che si oppone (a.+)", "Che si contrappone {}."),
    ],
    "verbo": [
        (r"Far diventare (.+)", "Rendere {}."),
        (r"Rendere più (.+)", "Far diventare più {}."),
        (r"Mettere in (.+)", "Porre in {}."),
    ],
    "avverbio": [
        (r"Dal punto di vista (d.+)", "Secondo la prospettiva {}."),
        (r"Dal punto di vista ([a-zàèéìòù]+)", "Considerando l’aspetto {}."),
    ],
}


def draft(ref, refs):
    s = ref["d"].rstrip(".").replace("'", "’")
    if ref["p"] == "sostantivo" and (
        m := re.fullmatch(
            r"Pianta della famiglia (.+?); la sua classificazione scientifica è ([A-Z][a-z]+ [a-z]+)",
            s,
        )
    ):
        return (
            "Pianta denominata "
            + m[2]
            + " nella classificazione scientifica e appartenente alla famiglia "
            + m[1]
            + "."
        )
    # Keep one complete sense; compound definitions and citations remain untouched.
    if len(s) > 220 or re.search(r"[;!?]|\. ", s):
        return None
    if ref["p"] == "avverbio":
        derived = adverb(s, refs)
        if derived:
            return derived
    if ref["p"] == "sostantivo":
        m = re.fullmatch(
            r"Elemento chimico (.+?), avente numero atomico (\d+), peso atomico ([\d,]+) e simbolo chimico ([A-Z][a-z]?)",
            s,
        )
        if m:
            return f"Elemento di simbolo {m[4]} e numero atomico {m[2]}, {m[1]}. Il peso atomico indicato è {m[3]}."
    for pattern, phrasing in REGULAR.get(ref["p"], ()):
        if m := re.fullmatch(pattern, s):
            if pattern.startswith("Abitante di") and (
                not m[1][0].isupper() or " " in m[1]
            ):
                continue
            return phrasing.format(m[1])
    if ref["p"] == "aggettivo":
        if m := re.fullmatch(r"Che (?:riguarda|concerne) (.+)", s):
            if m[1].startswith(("sia ", "o ", "e ", "non ")):
                return None
            return "Relativo " + indirect(m[1]) + "."
        if m := re.fullmatch(
            r"(?:Che è |Che risulta )?(?:attinente|inerente|relativo) (a.+)", s, re.I
        ):
            return "Che si riferisce " + m[1] + "."
        if m := re.fullmatch(r"Che (non )?(?:si può|è possibile) (.+)", s):
            return (
                "Che "
                + ("non " if m[1] else "")
                + ("è possibile " if "si può" in s else "si può ")
                + m[2]
                + "."
            )
        if m := re.fullmatch(
            r"Attributo araldico che si (?:applica|attribuisce) (a.+)", s
        ):
            return (
                "In araldica, qualifica " + to_object(m[1]) + "."
                if to_object(m[1])
                else None
            )
        if m := re.fullmatch(
            r"Di (persona|sostanza|soluzione|pianta|parola|voce|grandezza) (che .+)", s
        ):
            return "Detto di una " + m[1] + " " + m[2] + "."
    if ref["p"] == "sostantivo":
        if m := re.fullmatch(
            r"Ciascun([ao]?) (uccello|insetto|mammifero|pianta|pesce|rettile|anfibio|animale|felce) (della famiglia|dell’ordine|del sottordine|del genere) (.+)",
            s,
        ):
            return (
                m[2].capitalize()
                + " appartenente "
                + {
                    "della famiglia": "alla famiglia",
                    "dell’ordine": "all’ordine",
                    "del sottordine": "al sottordine",
                    "del genere": "al genere",
                }[m[3]]
                + " "
                + m[4]
                + "."
            )
        if m := re.fullmatch(r"Scienza che studia (.+)", s):
            return "Disciplina scientifica che ha per oggetto " + m[1] + "."
        if m := re.fullmatch(r"Ramo (della [a-z]+|dell’[a-z]+) che studia (.+)", s):
            return "Settore " + m[1] + " che ha per oggetto " + m[2] + "."
        if m := re.fullmatch(r"Infiammazione acuta o cronica (d.+)", s):
            return (
                "Processo infiammatorio "
                + m[1]
                + ", che può avere un decorso acuto o cronico."
            )
        if m := re.fullmatch(r"Parola o locuzione tipica (.+)", s):
            return "Voce o espressione caratteristica " + m[1] + "."
        if m := re.fullmatch(
            r"Figura araldica convenzionale (?:che (?:di norma )?rappresenta|rappresentante) (.+)",
            s,
        ):
            return (
                "In araldica, raffigurazione convenzionale che riproduce " + m[1] + "."
            )
        if m := re.fullmatch(r"Unità di misura (.+?), pari ad? (.+)", s):
            return "Unità " + m[1] + " che equivale a " + m[2] + "."
    return None


def to_object(complement):
    for prefix, article in (
        ("all’", "l’"),
        ("alla ", "la "),
        ("allo ", "lo "),
        ("alle ", "le "),
        ("agli ", "gli "),
        ("ai ", "i "),
        ("al ", "il "),
        ("a ", ""),
        ("ad ", ""),
    ):
        if complement.startswith(prefix):
            return article + complement[len(prefix) :]
    return None


@lru_cache(maxsize=16000)
def exact_structure(pos, source, candidate):
    """Verify equivalent constructions with the same full complement.

    Applied to a single, uncomplicated clause. Regeneration checks the actual
    phrase and its preposition, not just a shared lemma or similar keywords.
    """
    s = source.rstrip(".").replace("'", "’")
    if not 8 <= len(s) <= 165 or re.search(
        r"[,;:!?()\[\]{}\"/]|\. |\b(\w+)\s+\1\b|\bregnò di\b", s, re.I
    ):
        return False
    starts = {
        "aggettivo": r"(?:Che (?:riguarda |concerne |(?:è )?(?:attinente|inerente|relativo) |(?:non )?(?:si può|è possibile) )|(?:Relativo|Attinente|Inerente|Riferito) |Di (?:persona|sostanza|soluzione|pianta|parola|voce|grandezza) che |In grado di )",
        "sostantivo": r"(?:Ciascun[ao]? (?:uccello|insetto|mammifero|pianta|pesce|rettile|anfibio|animale|felce) (?:della famiglia|dell’ordine|del sottordine|del genere) |Diminutivo di |Accrescitivo di |Scienza che studia |Ramo dell|Infiammazione acuta o cronica |Parola o locuzione tipica |Colui che |Studioso d)",
    }
    if pos not in starts or not re.match(starts[pos], s):
        return False
    return draft({"p": pos, "d": source}, {}) == candidate


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("references", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    refs = json.loads(args.references.read_text(encoding="utf-8"))
    rows = []
    for w, ref in refs.items():
        d = draft(ref, refs)
        if (
            d
            and d.casefold().replace("’", "'") != ref["d"].casefold().replace("’", "'")
            and not re.search(r"\b" + re.escape(w) + r"\b", d, re.I)
        ):
            rows.append(dict(w=w, d=d, method="redazione-strutturata"))
    args.output.write_text(
        "".join(json.dumps(r, ensure_ascii=False) + "\n" for r in rows),
        encoding="utf-8",
    )
    print(len(rows), "formulazioni strutturate da confrontare con la fonte")


if __name__ == "__main__":
    main()
