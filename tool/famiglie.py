"""Redact regular lexical families without translating Italian names or technical terms."""

import argparse
import json
import re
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


def draft(ref):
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


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("references", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    refs = json.loads(args.references.read_text(encoding="utf-8"))
    rows = []
    for w, ref in refs.items():
        d = draft(ref)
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
