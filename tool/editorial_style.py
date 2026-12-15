"""Italian typography and simple checks for the final adaptation, before semantic scoring."""

import re

ACCENTS = {
    "puo": "può",
    "piu": "più",
    "gia": "già",
    "cio": "ciò",
    "perche": "perché",
    "cosi": "così",
    "e": "è",
    "sara": "sarà",
}
APOSTROPHES = re.compile(
    r"\b(puo|piu|gia|cio|perche|cosi|e|sara)['’](?=[\s.,:;!?]|$)", re.I
)


def polished(row, pos):
    text = row["d"].strip()

    def accent(match):
        word = ACCENTS[match[1].casefold()]
        return word.capitalize() if match[1][0].isupper() else word

    text = APOSTROPHES.sub(accent, text).replace("'", "’")
    text = re.sub(r"(?<=\w)’ +(?=\w)", "’", text)
    if pos == "aggettivo":
        text = re.sub(r"^(?:Il che|Il quale|La quale) ", "Che ", text)
        text = re.sub(
            r"^(?:Ciò|Questo|Questa) (riguarda|serve|indica) ", r"Che \1 ", text
        )
        if text.startswith(("Può ", "Non può ")):
            text = "Che " + text[0].lower() + text[1:]
        text = re.sub(r"^(Che non può essere [a-z]+)(t|s)a\.$", r"\1\2o.", text)
    if re.search(
        r"\b(?:detta fonte|utile.*in modo utile|utilizzat\w* in modo utile|di male o di male|fuoco o da fuoco|in base ad una data|Questo,|Quello che è)\b",
        text,
        re.I,
    ):
        return None
    return dict(row, d=text)
