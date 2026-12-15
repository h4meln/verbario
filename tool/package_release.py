"""Assemble the private release after the Android and web release builds succeed."""

import hashlib
import json
import shutil
import sqlite3
import subprocess
import sys
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/distribuzione"
LEX = ROOT / "assets/lexicon"
WEB = ROOT / "build/web"


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    words = json.loads((LEX / "index.json").read_text(encoding="utf-8"))
    cards = [
        r
        for i in range((len(words) + 255) // 256)
        for r in json.loads((LEX / f"part-{i}.json").read_text(encoding="utf-8"))
    ]
    assert [r["w"] for r in cards] == words == sorted(set(words))
    manifest = json.loads((LEX / "manifest.json").read_text(encoding="utf-8"))
    assert manifest["total"] == len(words)
    assert sum(
        manifest["sources"][s] for s in ("wiki", "editorial", "generated", "original")
    ) == len(cards)
    calendar = json.loads((LEX / "calendar.json").read_text(encoding="utf-8"))
    schedule = calendar["first"] + calendar["pool"]
    assert len(set(schedule)) == len(schedule) and all(
        0 <= i < len(words) for i in schedule
    )
    apk = ROOT / "build/app/outputs/flutter-apk/app-release.apk"
    with ZipFile(apk) as native:
        for word in manifest["facsimiles"]:
            relative = "assets/crusca/" + word + ".png"
            original = (ROOT / relative).read_bytes()
            assert native.read("assets/flutter_assets/" + relative) == original
            assert (WEB / "assets" / relative).read_bytes() == original
        for path in LEX.glob("*.json"):
            original = path.read_bytes()
            assert (
                native.read("assets/flutter_assets/assets/lexicon/" + path.name)
                == original
            ), path.name
            assert (
                WEB / "assets/assets/lexicon" / path.name
            ).read_bytes() == original, path.name
    version_line = next(
        line
        for line in (ROOT / "pubspec.yaml").read_text(encoding="utf-8").splitlines()
        if line.startswith("version:")
    )
    version = version_line.split(":", 1)[1].strip().split("+")[0]
    android = OUT / f"verbario-{version}.apk"
    shutil.copyfile(apk, android)
    web = OUT / "verbario-web.zip"
    with ZipFile(web, "w", compression=ZIP_DEFLATED, compresslevel=5) as archive:
        for path in sorted(WEB.rglob("*")):
            if path.is_file():
                archive.write(path, path.relative_to(WEB).as_posix())
    with ZipFile(web) as archive:
        assert archive.testzip() is None
        assert {
            "index.html",
            "flutter_bootstrap.js",
            "verbario-worker.js",
            "main.dart.js",
        } <= set(archive.namelist())
    dbfile = OUT / "verbario.sqlite"
    subprocess.run(
        [sys.executable, str(ROOT / "tool/export_sqlite.py"), str(dbfile)], check=True
    )
    with sqlite3.connect(dbfile) as db:
        assert (
            db.execute("SELECT COUNT(*) FROM estratto_tommaseo").fetchone()[0]
            == manifest["sources"]["tommaseoPassi"]
        )
        assert (
            db.execute("SELECT COUNT(*) FROM lettura_crusca").fetchone()[0]
            == manifest["sources"]["crusca"]
            > 0
        )
        assert (
            db.execute(
                "SELECT COUNT(DISTINCT lemma) FROM confronto_tommaseo"
            ).fetchone()[0]
            == manifest["sources"]["tommaseo"]
            > 0
        )
        assert db.execute("SELECT COUNT(*) FROM voce").fetchone()[0] == len(words)
        assert (
            db.execute("SELECT COUNT(*) FROM accezione_wordnet").fetchone()[0]
            == manifest["sources"]["wordnet"]
        )
        assert (
            db.execute("SELECT COUNT(*) FROM altra_accezione_wikizionario").fetchone()[
                0
            ]
            == manifest["sources"]["alt"]
        )
        assert db.execute(
            "SELECT lemma FROM ricerca WHERE ricerca MATCH 'rugiada' AND lemma='rugiada'"
        ).fetchone()
    subprocess.run([sys.executable, str(ROOT / "tool/source_archive.py")], check=True)
    sums = []
    for path in (android, web, dbfile, OUT / "verbario-fonti-aperte.zip"):
        with path.open("rb") as file:
            sums.append(
                f"{hashlib.file_digest(file, 'sha256').hexdigest()}  {path.name}"
            )
    (OUT / "SHA256SUMS.txt").write_text("\n".join(sums) + "\n", encoding="utf-8")
    print(manifest["sources"])
    print("\n".join(sums))


if __name__ == "__main__":
    main()
