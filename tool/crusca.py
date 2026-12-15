"""Reproduce the reviewed Crusca facsimiles with Poppler and Pillow."""

import argparse
import csv
import hashlib
import subprocess
from pathlib import Path
from tempfile import TemporaryDirectory

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
EDITION = "da0adab773a1063fc55641ada48a9974a1208298"


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("pdf", type=Path)
    args = parser.parse_args()
    with args.pdf.open("rb") as file:
        if hashlib.file_digest(file, "sha1").hexdigest() != EDITION:
            parser.error(
                "Il PDF deve essere il facsimile della prima Crusca conservato nell’archivio delle fonti."
            )
    target = ROOT / "assets/crusca"
    target.mkdir(parents=True, exist_ok=True)
    with (
        TemporaryDirectory() as tmp,
        (ROOT / "data/crusca.tsv").open(encoding="utf-8") as file,
    ):
        for record in csv.DictReader(file, delimiter="\t"):
            page = record["foglio"]
            base = Path(tmp) / page
            if not base.with_suffix(".png").exists():
                subprocess.run(
                    [
                        "pdftoppm",
                        "-f",
                        page,
                        "-l",
                        page,
                        "-scale-to",
                        "2000",
                        "-gray",
                        "-png",
                        "-singlefile",
                        str(args.pdf),
                        str(base),
                    ],
                    check=True,
                )
            with Image.open(base.with_suffix(".png")) as scan:
                box = tuple(
                    int(record[key]) for key in ("sinistra", "alto", "destra", "basso")
                )
                left, top, right, bottom = box
                assert (
                    0 <= left < right <= scan.width and 0 <= top < bottom <= scan.height
                )
                scan.crop(box).save(target / (record["lemma"] + ".png"), optimize=True)


if __name__ == "__main__":
    main()
