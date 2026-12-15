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


def polished(row, pos, source=""):
    text = row["d"].strip()

    def accent(match):
        word = ACCENTS[match[1].casefold()]
        return word.capitalize() if match[1][0].isupper() else word

    text = APOSTROPHES.sub(accent, text).replace("'", "’")
    text = re.sub(r"(?<=\w)’ +(?=\w)", "’", text)
    if pos == "aggettivo":
        if re.match(
            r"^(?:Egli|Ella|Essi|Esse|Coloro|Comunica(?:re)?|Descrivere|Raggiungere|Mostrare|Effettuare|Persone|Relazionato|Non assolutamente|Incita|Un tipo di)\b",
            text,
        ):
            return None
        if re.match(
            r"^(?:Si tratta di|Per quanto riguarda|Ciò |A destra di|Si può )",
            text,
            re.I,
        ):
            relation = re.fullmatch(r"Che riguarda (.+?)\.?", source, re.I)
            if relation:
                text = (
                    "Che ha attinenza con "
                    + relation[1].rstrip(".").replace("'", "’")
                    + "."
                )
            elif text.startswith("Si può "):
                text = "Che " + text[0].lower() + text[1:]
            else:
                return None
        text = re.sub(r"^(?:Il che|Il quale|La quale) ", "Che ", text)
        text = re.sub(
            r"^(?:Ciò|Questo|Questa) (riguarda|serve|indica) ", r"Che \1 ", text
        )
        if text.startswith(("Può ", "Non può ")):
            text = "Che " + text[0].lower() + text[1:]
        text = re.sub(r"^(Che non può essere [a-z]+)(t|s)a\.$", r"\1\2o.", text)
    if re.search(
        r"\b(?:Chee|Che puoi|Genus|subordine|ragioni ragionevoli|insito in|Spostamento parte|manca qualche attitudine|la si può essere|viene a essere quello|detta fonte|utile.*in modo utile|utilizzat\w* in modo utile|di male o di male|fuoco o da fuoco|in base ad una data|Questo,|Quello che è)\b",
        text,
        re.I,
    ):
        return None
    if pos == "sostantivo" and re.match(
        r"^(?:Raggiungere|Concludere|Passare|Fare|Portare|Agire|Avere|Andare|Trasformare|Spostare|Rendere|Ripetere|Rimuovere)\b",
        text,
    ):
        return None
    return dict(row, d=text)
