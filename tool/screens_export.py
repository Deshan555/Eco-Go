"""Copies the screenshots the screens board uses from a tool/screens.sh capture folder into
docs/screenshots/<language>/<theme>/<screen>.webp (WebP, full resolution).

Captures are named <theme>-<screen>.png (English) or <language>-<theme>-<screen>.png. Only screens listed
in docs/screenshots/board.json are copied, so stray or failed captures never reach the docs.

    python3 tool/screens_export.py <capture folder>
"""
import json
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
DOCS = ROOT / "docs" / "screenshots"
LANGS = ("en", "si", "ta")


def save(png: Path, out: Path) -> None:
    out.parent.mkdir(parents=True, exist_ok=True)
    Image.open(png).convert("RGB").save(out, "WEBP", quality=88, method=6)


def main(captures: Path) -> None:
    board = json.loads((DOCS / "board.json").read_text())
    jobs = []
    for section in board["sections"]:
        for screen in section["screens"]:
            themes = ("light",) if screen.get("single") else ("light", "dark")
            for lang in LANGS:
                for theme in themes:
                    name = f"{theme}-{screen['shot']}" if lang == "en" else f"{lang}-{theme}-{screen['shot']}"
                    png = captures / f"{name}.png"
                    if not png.exists():
                        continue
                    out = DOCS / lang / theme / f"{screen['shot']}.webp"
                    jobs.append((png, out))
    with ProcessPoolExecutor(4) as pool:
        list(pool.map(save, *zip(*jobs)))
    print(f"{len(jobs)} screenshots in {DOCS.relative_to(ROOT)}")


if __name__ == "__main__":
    main(Path(sys.argv[1]))
