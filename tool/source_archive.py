"""Package the exact open inputs and their attribution for a reproducible release."""

import hashlib
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED, ZIP_STORED

ROOT = Path(__file__).resolve().parents[1]
CACHE = ROOT / ".source-cache"
OUT = ROOT / "build/distribuzione/verbario-fonti-aperte.zip"
SOURCES = {
    "itwiktionary.jsonl.gz": "Wikizionario in italiano, autori delle singole pagine e delle loro cronologie. Estrazione Kaikki tramite Wiktextract. CC BY-SA 4.0. https://kaikki.org/itwiktionary/rawdata.html · https://it.wiktionary.org/wiki/Aiuto:Copyright",
    "multiwordnet.tab": "MultiWordNet, Fondazione Bruno Kessler. Allineamento italiano distribuito da Open Multilingual WordNet. CC BY 3.0. https://github.com/omwn/omw-data/tree/main/wns/ita · https://creativecommons.org/licenses/by/3.0/",
    "wordnet.zip": "Princeton University, WordNet 3.0. Archivio distribuito da NLTK Data. Licenza Princeton inclusa. https://wordnet.princeton.edu/ · https://github.com/nltk/nltk_data/blob/gh-pages/packages/corpora/wordnet.zip",
    "frequency.txt": "FrequencyWords, Hermit Dave. Frequenze da OpenSubtitles 2018, CC BY-SA 4.0. https://github.com/hermitdave/FrequencyWords/tree/master/content/2018/it",
}


def main():
    OUT.parent.mkdir(parents=True, exist_ok=True)
    with ZipFile(OUT, "w", compression=ZIP_DEFLATED) as archive:
        readme = [
            "Fonti aperte di Verbario",
            "",
            "L’archivio conserva i quattro input usati per costruire il catalogo locale.",
            "",
        ]
        checksums = []
        for name, attribution in SOURCES.items():
            path = CACHE / name
            readme.extend([name, attribution, ""])
            with path.open("rb") as file:
                checksums.append(
                    f"{hashlib.file_digest(file, 'sha256').hexdigest()}  {name}"
                )
            archive.write(
                path,
                name,
                compress_type=ZIP_STORED
                if path.suffix in {".gz", ".zip"}
                else ZIP_DEFLATED,
            )
        for license in (ROOT / "assets/licenses").glob("*.txt"):
            archive.write(license, "licenze/" + license.name)
        archive.writestr("LEGGIMI.txt", "\n".join(readme))
        archive.writestr("SHA256SUMS.txt", "\n".join(checksums) + "\n")
    with ZipFile(OUT) as archive:
        assert archive.testzip() is None
    print(OUT)


if __name__ == "__main__":
    main()
