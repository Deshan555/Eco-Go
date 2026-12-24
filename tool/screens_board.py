"""Builds the showcase of the app from docs/screenshots: every screen in English, Sinhala and Tamil, light
and dark, on phone frames, with the words in docs/screenshots/board.json. There, a section's "lead" is the
line under its name, and "layout": "stage" shows its screens one at a time on a large phone, with a list to
choose from. Other sections are a row of phones to scroll; with three or fewer, they stand beside the words.

    python3 tool/screens_board.py docs/index.html           # links the screenshots: the repo and GitHub Pages (/docs)
    python3 tool/screens_board.py --embed <out.html>         # one self-contained file to share

The page itself is tool/screens_board.html. docs/index-old.html is the board as it was before this design, kept
for reference: it is not made again, but shows new captures of the same screens.

New captures come from tool/screens.sh, then tool/screens_export.py.
"""
import base64, html, io, json, os, re, sys
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
DOCS = ROOT / "docs" / "screenshots"
embed = "--embed" in sys.argv
out = Path([a for a in sys.argv[1:] if not a.startswith("--")][0]).resolve()
spec = json.loads((DOCS / "board.json").read_text())

def img(lang, theme, shot):
    p = DOCS / lang / theme / f"{shot}.webp"
    if not p.exists():
        return None
    if not embed:
        return os.path.relpath(p, out.parent).replace(os.sep, "/")
    im = Image.open(p).convert("RGB")
    w = 600
    im = im.resize((w, round(im.height * w / im.width)), Image.LANCZOS)
    buf = io.BytesIO()
    im.save(buf, "WEBP", quality=80, method=6)
    return "data:image/webp;base64," + base64.b64encode(buf.getvalue()).decode()

e = html.escape

LANGS = [("en", "English"), ("si", "සිංහල"), ("ta", "தமிழ்")]

# Lucide icons (lucide.dev, ISC licence), inlined so the page works offline.
LUCIDE = {
    "log-in": '<path d="M15 3h4a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2h-4"/><polyline points="10 17 15 12 10 7"/><line x1="15" x2="3" y1="12" y2="12"/>',
    "compass": '<circle cx="12" cy="12" r="10"/><polygon points="16.24 7.76 14.12 14.12 7.76 16.24 9.88 9.88 16.24 7.76"/>',
    "house": '<path d="M15 21v-8a1 1 0 0 0-1-1h-4a1 1 0 0 0-1 1v8"/><path d="M3 10a2 2 0 0 1 .709-1.528l7-5.999a2 2 0 0 1 2.582 0l7 5.999A2 2 0 0 1 21 10v9a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z"/>',
    "truck": '<path d="M14 18V6a2 2 0 0 0-2-2H4a2 2 0 0 0-2 2v11a1 1 0 0 0 1 1h2"/><path d="M15 18H9"/><path d="M19 18h2a1 1 0 0 0 1-1v-3.65a1 1 0 0 0-.22-.624l-3.48-4.35A1 1 0 0 0 17.52 8H14"/><circle cx="17" cy="18" r="2"/><circle cx="7" cy="18" r="2"/>',
    "calendar": '<path d="M8 2v4"/><path d="M16 2v4"/><rect width="18" height="18" x="3" y="4" rx="2"/><path d="M3 10h18"/>',
    "flag": '<path d="M4 15s1-1 4-1 5 2 8 2 4-1 4-1V3s-1 1-4 1-5-2-8-2-4 1-4 1z"/><line x1="4" x2="4" y1="22" y2="15"/>',
    "bell": '<path d="M6 8a6 6 0 0 1 12 0c0 7 3 9 3 9H3s3-2 3-9"/><path d="M10.3 21a1.94 1.94 0 0 0 3.4 0"/>',
    "user": '<path d="M19 21v-2a4 4 0 0 0-4-4H9a4 4 0 0 0-4 4v2"/><circle cx="12" cy="7" r="4"/>',
    "map-pin": '<path d="M20 10c0 4.993-5.539 10.193-7.399 11.799a1 1 0 0 1-1.202 0C9.539 20.193 4 14.993 4 10a8 8 0 0 1 16 0"/><circle cx="12" cy="10" r="3"/>',
    "accessibility": '<circle cx="16" cy="4" r="1"/><path d="m18 19 1-7-6 1"/><path d="m5 8 3-3 5.5 3-2.36 3.5"/><path d="M4.24 14.5a5 5 0 0 0 6.88 6"/><path d="M13.76 17.5a5 5 0 0 0-6.88-6"/>',
    "route": '<circle cx="6" cy="19" r="3"/><path d="M9 19h8.5a3.5 3.5 0 0 0 0-7h-11a3.5 3.5 0 0 1 0-7H15"/><circle cx="18" cy="5" r="3"/>',
    "book-open": '<path d="M12 7v14"/><path d="M3 18a1 1 0 0 1-1-1V4a1 1 0 0 1 1-1h5a4 4 0 0 1 4 4 4 4 0 0 1 4-4h5a1 1 0 0 1 1 1v13a1 1 0 0 1-1 1h-6a3 3 0 0 0-3 3 3 3 0 0 0-3-3z"/>',
    "arrow-up-right": '<path d="M7 7h10v10"/><path d="M7 17 17 7"/>',
    "contrast": '<circle cx="12" cy="12" r="10"/><path d="M12 18a6 6 0 0 0 0-12v12z"/>',
    "sun": '<circle cx="12" cy="12" r="4"/><path d="M12 2v2"/><path d="M12 20v2"/><path d="m4.93 4.93 1.41 1.41"/><path d="m17.66 17.66 1.41 1.41"/><path d="M2 12h2"/><path d="M20 12h2"/><path d="m6.34 17.66-1.41 1.41"/><path d="m19.07 4.93-1.41 1.41"/>',
    "moon": '<path d="M12 3a6 6 0 0 0 9 9 9 9 0 1 1-9-9Z"/>',
    "x": '<path d="M18 6 6 18"/><path d="m6 6 12 12"/>',
    "chevron-left": '<path d="m15 18-6-6 6-6"/>',
    "chevron-right": '<path d="m9 18 6-6-6-6"/>',
    "smartphone": '<rect width="14" height="20" x="5" y="2" rx="2" ry="2"/><path d="M12 18h.01"/>',
    "package": '<path d="m7.5 4.27 9 5.15"/><path d="M21 8a2 2 0 0 0-1-1.73l-7-4a2 2 0 0 0-2 0l-7 4A2 2 0 0 0 3 8v8a2 2 0 0 0 1 1.73l7 4a2 2 0 0 0 2 0l7-4A2 2 0 0 0 21 16Z"/><path d="m3.3 7 8.7 5 8.7-5"/><path d="M12 22V12"/>',
    "map": '<path d="M14.106 5.553a2 2 0 0 0 1.788 0l3.659-1.83A1 1 0 0 1 21 4.619v12.764a1 1 0 0 1-.553.894l-4.553 2.277a2 2 0 0 1-1.788 0l-4.212-2.106a2 2 0 0 0-1.788 0l-3.659 1.83A1 1 0 0 1 3 19.381V6.618a1 1 0 0 1 .553-.894l4.553-2.277a2 2 0 0 1 1.788 0z"/><path d="M15 5.764v15"/><path d="M9 3.236v15"/>',
    "type": '<polyline points="4 7 4 4 20 4 20 7"/><line x1="9" x2="15" y1="20" y2="20"/><line x1="12" x2="12" y1="4" y2="20"/>',
    "images": '<path d="M18 22H4a2 2 0 0 1-2-2V6"/><path d="m22 13-1.296-1.296a2.41 2.41 0 0 0-3.408 0L11 18"/><circle cx="12" cy="8" r="2"/><rect width="16" height="16" x="6" y="2" rx="2"/>',
    "languages": '<path d="m5 8 6 6"/><path d="m4 14 6-6 2-3"/><path d="M2 5h12"/><path d="M7 2h1"/><path d="m22 22-5-10-5 10"/><path d="M14 18h6"/>',
    "link": '<path d="M10 13a5 5 0 0 0 7.54.54l3-3a5 5 0 0 0-7.07-7.07l-1.72 1.71"/><path d="M14 11a5 5 0 0 0-7.54-.54l-3 3a5 5 0 0 0 7.07 7.07l1.71-1.71"/>',
}

def ic(name, cls=""):
    return (f'<svg class="ic {cls}" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" '
            f'stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">{LUCIDE[name]}</svg>')

def icons_in(text):
    """{icon:name} placeholders in spec text become Lucide icons."""
    return re.sub(r"\{icon:([a-z-]+)\}", lambda m: ic(m.group(1)), text)

THEMES = ("light", "dark")
items, files, only, count = [], {}, {}, 0  # screens in order; embedded pictures; shots that lack some versions

def add(sec_no, n, sec, o):
    """Notes a screen for the viewer; its number in [items], or None when it has no picture."""
    global count
    shot, have = o["shot"], {}
    for code, _ in LANGS:
        for theme in THEMES[:1] if o.get("single") else THEMES:
            src = img(code, theme, shot)
            if src:
                have[f"{code}/{theme}"] = src
    if "en/light" not in have:
        return None
    count += len(have)
    if len(have) < len(LANGS) * len(THEMES):
        only[shot] = list(have)
    if embed:
        files[shot] = have
    items.append({"id": f"{sec_no}{chr(97 + n)}", "shot": shot, "title": o["title"].rstrip("."), "text": o["caption"],
                  "route": o.get("route", ""), "notes": o.get("notes", []), "part": sec["name"]})
    return len(items) - 1

def picture(shot, alt="", lazy=True):
    src = "" if embed else f' src="{img("en", "light", shot)}"'
    return f'<img{src} data-shot="{shot}" alt="{e(alt)}" width="1080" height="2400"{" loading=lazy" if lazy else ""} decoding="async">'

def phone(i, tag_id=True):
    it = items[i]
    name = f' id="{it["id"]}"' if tag_id else ""
    return (f'<button class="phone" data-i="{i}"{name}><span class="bezel">{picture(it["shot"])}</span>'
            f'<span class="name">{e(it["title"])}</span></button>')

parts, menu = [], []
for si, sec in enumerate(spec["sections"], 1):
    ids = [i for i in (add(si, n, sec, o) for n, o in enumerate(sec["screens"])) if i is not None]
    if not ids:
        continue
    many = f'{len(ids)} screens' if len(ids) > 1 else "1 screen"
    menu.append(f'<li><a href="#s{si}">{ic(sec.get("icon", "compass"))}{e(sec["name"])}<span>{len(ids)}</span></a></li>')
    words = (f'<div class="words"><h2>{e(sec["name"])}</h2><p class="lead">{e(sec.get("lead", ""))}</p>'
             f'<details><summary>About these {many}</summary><p>{e(sec["about"])}</p></details></div>' if len(ids) > 1 else
             f'<div class="words"><h2>{e(sec["name"])}</h2><p class="lead">{e(sec.get("lead", ""))}</p></div>')
    if sec.get("layout") == "stage":
        first = items[ids[0]]
        picks = "".join(f'<li><button id="{items[i]["id"]}" data-pick="{i}" aria-pressed="{"true" if i == ids[0] else "false"}">{e(items[i]["title"])}</button></li>' for i in ids)
        parts.append(f'<section class="part stage" id="s{si}" data-name="{e(sec["name"])}"><div class="panel"><div>{words}<ul class="picks">{picks}</ul></div>'
                     f'<div class="show">{phone(ids[0], False)}<p class="say" aria-live="polite">{e(first["text"])}</p></div></div></section>')
    else:
        few = len(ids) <= 3
        arrows = "" if few else (f'<div class="arrows"><button data-go="-1" aria-label="Back in {e(sec["name"])}">{ic("chevron-left")}</button>'
                                 f'<button data-go="1" aria-label="Forward in {e(sec["name"])}">{ic("chevron-right")}</button></div>')
        parts.append(f'<section class="part {"few" if few else "row"}" id="s{si}" data-name="{e(sec["name"])}"><div class="head">{words}{arrows}</div>'
                     f'<div class="strip">{"".join(phone(i) for i in ids)}</div></section>')
    if sec["name"] == "Home":  # the same screen in every language, and in light and dark
        langs = "".join(f'<figure><span class="bezel">{picture_in}</span><figcaption lang="{code}">{lname}</figcaption></figure>'
                        for code, lname in LANGS for picture_in in [picture("home", f"Home in {lname}").replace("data-shot", f'data-lang="{code}" data-shot')])
        parts.append(f'''<section class="part both" id="versions" data-name="Languages and looks">
  <div class="words"><h2>Three languages, light and dark</h2><p class="lead">Every screen is made for each of them. Drag across the last phone to compare the two looks.</p></div>
  <div class="versions">{langs}<figure class="split"><span class="bezel">{picture("home", "Home, light").replace("data-shot", 'data-theme="light" data-shot')}{picture("home", "Home, dark").replace("data-shot", 'data-theme="dark" data-shot')}<i></i>
    <input type="range" min="0" max="100" value="50" aria-label="How much of the light look to show"></span><figcaption>Light and dark</figcaption></figure></div>
</section>''')

meta = spec["meta"]
_icon = Image.open(ROOT / meta["icon"]).convert("RGBA").resize((132, 132), Image.LANCZOS)
_buf = io.BytesIO(); _icon.save(_buf, "PNG", optimize=True)
app_icon = "data:image/png;base64," + base64.b64encode(_buf.getvalue()).decode()
# The other pages of the docs.
def guide(g, cls=""):
    href = os.path.relpath(ROOT / g["href"], out.parent).replace(os.sep, "/")
    return f'<a class="{cls}" href="{e(href)}">{ic(g.get("icon", "book-open"))}{e(g["label"])}</a>'

data = json.dumps({"items": items, "only": only, "files": files, "base": "" if embed else os.path.relpath(DOCS, out.parent).replace(os.sep, "/")},
                  ensure_ascii=False).replace("</", "<\\/")
fill = {
    "APP": e(meta["app"]), "OLD": e(os.path.relpath(ROOT / "docs/index-old.html", out.parent).replace(os.sep, "/")), "ICON": app_icon, "HEADLINE": e(meta["headline"]), "LEAD": e(meta["lead"]),
    "TRY": guide(meta["guides"][0], "go"), "GUIDES": "".join(f"<li>{guide(g)}</li>" for g in meta["guides"]),
    "MENU": "".join(menu), "PARTS": "\n".join(parts), "SCREENS": str(len(items)), "COUNT": str(count),
    "HERO": "".join(f'<span class="bezel">{picture(s, "", False)}</span>' for s in meta["hero"]),
    "LANGS": "".join(f'<option value="{c}">{n}</option>' for c, n in LANGS),
    "FACTS": "".join(f"<li>{icons_in(f)}</li>" for f in meta["facts"]), "ABOUT": e(meta["about"]), "FOOT": e(meta["footer"]), "DATA": data,
}
for name in ("chevron-left", "chevron-right", "x", "sun", "moon", "languages"):
    fill["I-" + name] = ic(name)
template = (Path(__file__).parent / "screens_board.html").read_text(encoding="utf-8")
page = re.sub(r"@@([A-Za-z-]+)@@", lambda m: fill[m.group(1)], template)
out.write_text(page, encoding="utf-8")
print(f"{out}: {len(items)} screens, {count} screenshots, {out.stat().st_size / 1e6:.1f} MB")
