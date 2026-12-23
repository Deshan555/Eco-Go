"""Builds the screens board from docs/screenshots: every screen in English, Sinhala and Tamil, light
and dark, on phone frames, with the notes in docs/screenshots/board.json.

    python3 tool/screens_board.py docs/index.html           # links the screenshots: the repo and GitHub Pages (/docs)
    python3 tool/screens_board.py --embed <out.html>         # one self-contained file to share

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
sections_html, index_html, count = [], [], 0
for si, sec in enumerate(spec["sections"], 1):
    opts = []
    for oi, o in enumerate(sec["screens"]):
        oid = f"{si}{chr(97 + oi)}"
        frames = []
        # A "single" screen is captured once (in the light app) and shows in every mode, with its own label.
        for theme in (("light",) if o.get("single") else ("light", "dark")):
            imgs, missing = [], []
            for code, lname in LANGS:
                src = img(code, theme, o["shot"])
                if not src:
                    missing.append(code)
                    continue
                count += 1
                imgs.append(
                    f'<img loading="lazy" decoding="async" src="{src}" data-lang="{code}" '
                    f'alt="{e(o["title"])}, {theme} mode, {lname}" data-title="{e(o["title"])} · {theme} · {lname}">'
                )
            if not imgs:
                continue
            # A language not captured for this screen shows the English one.
            nolang = " ".join(f"no-{c}" for c in missing)
            cls = "any" if o.get("single") else theme
            label = o.get("label") or ("Light" if theme == "light" else "Dark")
            frames.append(
                f'<figure class="ph {cls} {nolang}" data-theme="{theme}">'
                f'<div class="bezel"><div class="screen">{"".join(imgs)}</div>'
                f'<span class="cam"></span></div>'
                f'<figcaption>{e(label)}</figcaption></figure>'
            )
        if not frames:
            continue
        notes = "".join(f"<li>{e(n)}</li>" for n in o.get("notes", []))
        route = f'<code class="route">{ic("link")}{e(o["route"])}</code>' if o.get("route") else ""
        opts.append(
            f'<div class="dv-opt" id="{oid}">'
            f'<div class="dv-olabel"><a class="dv-oid" href="#{oid}">{oid}</a>'
            f'<div><strong>{e(o["title"])}</strong> {e(o["caption"])}{route}'
            f'{"<ul>" + notes + "</ul>" if notes else ""}</div></div>'
            f'<div class="frames">{"".join(frames)}</div></div>'
        )
    sid = f"s{si}"
    sic = ic(sec.get("icon", "compass"))
    index_html.append(f'<a href="#{sid}"><span>{si}</span>{sic}{e(sec["name"])}</a>')
    sections_html.append(
        f'<section class="dv-turn" id="{sid}"><div class="dv-thd"><a class="dv-tid" href="#{sid}">{si}</a><span class="dv-ic">{sic}</span>'
        f'<h2 class="dv-tname">{e(sec["name"])}</h2></div><p class="dv-sub">{e(sec["about"])}</p>'
        f'<div class="dv-opts">{"".join(opts)}</div></section>'
    )

meta = spec["meta"]
_icon = Image.open(ROOT / meta["icon"]).convert("RGBA").resize((132, 132), Image.LANCZOS)
_buf = io.BytesIO(); _icon.save(_buf, "PNG", optimize=True)
app_icon = "data:image/png;base64," + base64.b64encode(_buf.getvalue()).decode()
# The other pages of the docs, linked at the top of the board.
guides = "".join(
    f'<a class="guide" href="{e(os.path.relpath(ROOT / g["href"], out.parent).replace(os.sep, "/"))}" target="_blank" '
    f'rel="noopener">{ic(g.get("icon", "book-open"))}{e(g["label"])}{ic("arrow-up-right", "sm")}</a>'
    for g in meta["guides"]
)
page = f"""<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>CMC Citizen App screens</title>
<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link href="https://fonts.googleapis.com/css2?family=Poppins:wght@400;500;600;700&family=Noto+Sans+Sinhala:wght@500;600&family=Noto+Sans+Tamil:wght@500;600&display=swap" rel="stylesheet">
<style>
:root {{
  --bg: #e9e8e1; --ink: #13231c; --green: #0e3b2a; --green-2: #1b5640; --muted: #4a5a52; --faint: #6a776f;
  --line: rgba(0,0,0,.08); --chip: rgba(14,59,42,.1); --accent: #b4531a; --sw: 300px;
}}
* {{ box-sizing: border-box; }}
html {{ scroll-behavior: smooth; }}
body {{ margin: 0; background: var(--bg); color: var(--ink); font: 400 14px/1.5 'Poppins', system-ui, sans-serif; -webkit-font-smoothing: antialiased; }}
a {{ color: var(--green-2); }}
code {{ font: 500 11px 'Poppins', sans-serif; }}

/* top bar */
.top {{ position: sticky; top: 0; z-index: 20; background: rgba(233,232,225,.92); backdrop-filter: blur(12px); -webkit-backdrop-filter: blur(12px); border-bottom: 1px solid var(--line); }}
.top-in {{ display: flex; align-items: center; gap: 16px; flex-wrap: wrap; padding: 14px 48px; }}
.brand {{ display: flex; align-items: center; gap: 10px; margin-right: auto; }}
.appicon {{ width: 44px; height: 44px; border-radius: 12px; display: block; box-shadow: 0 1px 3px rgba(14,59,42,.18), 0 0 0 1px rgba(14,59,42,.06); background: #fff; }}
.brand em {{ font-style: normal; font-weight: 500; color: var(--faint); }}
.guide {{ display: inline-flex; align-items: center; gap: 6px; padding: 8px 14px; border-radius: 999px; background: #fff; color: var(--green); font: 600 12.5px 'Poppins', sans-serif; text-decoration: none; box-shadow: 0 0 0 1px rgba(14,59,42,.12); transition: background .2s, box-shadow .2s; }}
.guide:hover {{ background: var(--green); color: #fff; }}
.brand b {{ font: 700 19px/1.15 'Poppins', sans-serif; color: var(--green); display: block; }}
.brand small {{ font-size: 12px; color: var(--faint); }}
.seg {{ display: inline-flex; padding: 3px; border-radius: 999px; background: rgba(14,59,42,.08); }}
.seg + .seg {{ margin-left: 4px; }}
.seg button {{ border: 0; background: none; font: 600 12.5px 'Poppins', sans-serif; color: var(--muted); padding: 7px 16px; border-radius: 999px; cursor: pointer; transition: background .25s, color .25s; }}
.seg button[aria-pressed="true"] {{ background: var(--green); color: #fff; }}
.index {{ display: flex; gap: 6px; overflow-x: auto; padding: 0 48px 12px; scrollbar-width: none; }}
.index::-webkit-scrollbar {{ display: none; }}
.index a {{ flex: none; display: inline-flex; align-items: center; gap: 7px; padding: 6px 12px 6px 6px; border-radius: 999px; background: rgba(255,255,255,.6); font: 500 12.5px 'Poppins', sans-serif; color: var(--ink); text-decoration: none; transition: background .2s; }}
.index a:hover {{ background: #fff; }}
.index a span {{ font: 600 10px 'Poppins', sans-serif; background: var(--green); color: #fff; border-radius: 999px; min-width: 20px; height: 20px; display: grid; place-items: center; }}

/* intro */
.intro {{ padding: 40px 48px 8px; max-width: 1100px; }}
.intro h1 {{ font: 700 34px/1.15 'Poppins', sans-serif; color: var(--green); margin: 0 0 10px; letter-spacing: -.5px; }}
.intro p {{ color: var(--muted); max-width: 900px; margin: 0 0 14px; }}
.facts {{ display: flex; flex-wrap: wrap; gap: 8px; margin: 0; padding: 0; list-style: none; }}
.facts li {{ font: 500 12px 'Poppins', sans-serif; padding: 5px 11px; border-radius: 999px; background: rgba(255,255,255,.65); color: var(--muted); }}
.facts b {{ color: var(--ink); font-weight: 600; }}

/* sections, after the reference board */
.dv-turn {{ padding: 44px 48px 40px; border-bottom: 1px solid var(--line); scroll-margin-top: 110px; }}
.dv-thd {{ display: flex; align-items: baseline; gap: 10px; margin: 0 0 8px; }}
.dv-tid {{ font: 600 10px 'Poppins', sans-serif; padding: 3px 7px; background: var(--green); color: #fff; border-radius: 4px; text-decoration: none; }}
.dv-tname {{ font: 700 22px/1.2 'Poppins', sans-serif; color: var(--green); margin: 0; }}
.dv-sub {{ font: 400 14px/1.5 'Poppins', sans-serif; color: var(--muted); max-width: 900px; margin: 0 0 24px; }}
.dv-opts {{ display: flex; flex-wrap: wrap; gap: 40px 36px; align-items: flex-start; }}
.dv-opt {{ flex: none; display: flex; flex-direction: column; gap: 12px; scroll-margin-top: 110px; max-width: calc(var(--sw) * 2 + 60px); }}
.dv-oid {{ flex: none; font: 600 10.5px 'Poppins', sans-serif; padding: 3px 7px; background: var(--chip); color: var(--green); border-radius: 5px; text-decoration: none; transition: background .2s, color .2s; }}
.dv-opt:target .dv-oid {{ background: var(--accent); color: #fff; }}
.dv-olabel {{ display: flex; align-items: baseline; gap: 8px; font: 500 12px/1.45 'Poppins', sans-serif; color: var(--muted); max-width: calc(var(--sw) * 2 + 24px); }}
.dv-olabel strong {{ color: var(--ink); font-weight: 600; }}
.dv-olabel ul {{ margin: 6px 0 0; padding-left: 16px; }}
.dv-olabel li {{ margin: 2px 0; }}
.route {{ display: inline-block; margin-left: 6px; padding: 1px 6px; border-radius: 4px; background: rgba(255,255,255,.7); color: var(--green-2); }}
.frames {{ display: flex; gap: 20px; }}

/* phone */
.ph {{ margin: 0; display: flex; flex-direction: column; align-items: center; gap: 8px; animation: rise .5s cubic-bezier(.33,1,.68,1) both; }}
.ph figcaption {{ font: 600 10.5px/1 'Poppins', sans-serif; letter-spacing: .8px; text-transform: uppercase; color: var(--faint); }}
.bezel {{ position: relative; width: calc(var(--sw) + 16px); padding: 8px; border-radius: 44px; background: #0b0f0d; box-shadow: 0 30px 60px rgba(14,59,42,.18), inset 0 0 0 1.5px #2a302c; transition: transform .3s cubic-bezier(.33,1,.68,1), box-shadow .3s; }}
.bezel:hover {{ transform: translateY(-4px); box-shadow: 0 40px 70px rgba(14,59,42,.24), inset 0 0 0 1.5px #2a302c; }}
.screen {{ width: var(--sw); aspect-ratio: 1080 / 2400; border-radius: 36px; overflow: hidden; background: #000; cursor: zoom-in; }}
.screen img {{ display: block; width: 100%; height: 100%; object-fit: cover; }}
.cam {{ position: absolute; top: 18px; left: 50%; width: 11px; height: 11px; margin-left: -5.5px; border-radius: 50%; background: #050706; box-shadow: inset 0 0 0 2px #1b211e; }}
body[data-show="light"] .ph.dark, body[data-show="dark"] .ph.light {{ display: none; }}
body[data-show="both"] {{ --sw: 260px; }}
body[data-show="both"] .dv-opt {{ max-width: calc(var(--sw) * 2 + 60px); }}
body:not([data-show="both"]) .dv-olabel {{ max-width: calc(var(--sw) + 16px); }}

/* lightbox */
.lb {{ position: fixed; inset: 0; z-index: 50; display: grid; place-items: center; background: rgba(10,20,15,.82); opacity: 0; visibility: hidden; transition: opacity .25s, visibility 0s linear .25s; }}
.lb.open {{ opacity: 1; visibility: visible; transition: opacity .25s; }}
.lb img {{ max-height: 90vh; max-width: 92vw; border-radius: 28px; box-shadow: 0 30px 80px rgba(0,0,0,.5); transform: scale(.96); transition: transform .3s cubic-bezier(.33,1,.68,1); }}
.lb.open img {{ transform: none; }}
.lb p {{ position: absolute; bottom: 18px; left: 0; right: 0; text-align: center; color: #fff; font: 500 13px 'Poppins', sans-serif; margin: 0; }}
.lb button {{ position: absolute; top: 50%; width: 48px; height: 48px; margin-top: -24px; border: 0; border-radius: 50%; background: rgba(255,255,255,.14); color: #fff; font-size: 22px; cursor: pointer; }}
.lb .prev {{ left: 20px; }} .lb .next {{ right: 20px; }}
.lb .x {{ top: 40px; right: 20px; margin: 0; }}

/* Lucide icons and Poppins */
.ic {{ width: 16px; height: 16px; flex: none; }}
.ic.sm {{ width: 14px; height: 14px; }}
.dv-tname {{ font-weight: 600 !important; letter-spacing: -.3px; }}
.intro h1 {{ font-weight: 600 !important; letter-spacing: -.8px; }}
.brand b {{ font-weight: 600 !important; letter-spacing: -.3px; }}
.dv-thd {{ align-items: center !important; }}
.dv-ic {{ display: grid; place-items: center; width: 30px; height: 30px; border-radius: 10px; background: rgba(14,59,42,.1); color: var(--green); }}
.dv-ic .ic {{ width: 17px; height: 17px; }}
.index a .ic {{ width: 15px; height: 15px; color: var(--green); }}
.seg button {{ display: inline-flex; align-items: center; gap: 6px; }}
.seg button .ic {{ width: 15px; height: 15px; }}
.guide .ic {{ width: 16px; height: 16px; }}
.facts li {{ display: inline-flex; align-items: center; gap: 6px; }}
.facts li .ic {{ width: 14px; height: 14px; color: var(--green); }}
.route {{ display: inline-flex !important; align-items: center; gap: 4px; vertical-align: middle; }}
.route .ic {{ width: 11px; height: 11px; }}
.lb button {{ display: grid; place-items: center; }}
.lb button .ic {{ width: 22px; height: 22px; }}
.dv-tid, .dv-oid, .index a span {{ font-weight: 600 !important; }}
/* languages: one image per phone at a time */
.screen img[data-lang] {{ display: none; }}
body[data-lang="en"] .screen img[data-lang="en"],
body[data-lang="si"] .screen img[data-lang="si"],
body[data-lang="ta"] .screen img[data-lang="ta"],
body[data-lang="si"] .no-si .screen img[data-lang="en"],
body[data-lang="ta"] .no-ta .screen img[data-lang="en"] {{ display: block; }}
.seg.lang {{ align-items: center; }}
.seg-ic {{ display: grid; place-items: center; padding: 0 4px 0 8px; color: var(--green); }}
.seg button[lang="si"] {{ font-family: 'Noto Sans Sinhala', 'Poppins', sans-serif; }}
.seg button[lang="ta"] {{ font-family: 'Noto Sans Tamil', 'Poppins', sans-serif; }}
footer {{ padding: 28px 48px 48px; font-size: 12.5px; color: var(--faint); }}
@keyframes rise {{ from {{ opacity: 0; transform: translateY(14px); }} }}
@media (max-width: 720px) {{
  .top-in, .intro, .dv-turn, footer {{ padding-left: 16px; padding-right: 16px; }}
  .index {{ padding: 0 16px 12px; }}
  :root, body[data-show="both"] {{ --sw: min(42vw, 260px); }}
  body:not([data-show="both"]) {{ --sw: min(78vw, 300px); }}
  .frames {{ gap: 10px; }}
  .bezel {{ border-radius: 30px; padding: 5px; width: calc(var(--sw) + 10px); }}
  .screen {{ border-radius: 25px; }}
  .cam {{ top: 12px; width: 8px; height: 8px; margin-left: -4px; }}
}}
@media (prefers-reduced-motion: reduce) {{ * {{ animation: none !important; transition: none !important; }} html {{ scroll-behavior: auto; }} }}
</style>
</head>
<body data-show="both" data-lang="en">
<header class="top">
  <div class="top-in">
    <div class="brand"><img class="appicon" src="{app_icon}" alt="CMC: Eco Track app icon" width="44" height="44">
      <span><b>{e(meta["app"])} <em>Screens</em></b><small>{e(meta["subtitle"])}</small></span></div>
    {guides}
    <div class="seg" role="group" aria-label="Show">
      <button data-show="both" aria-pressed="true">{ic("contrast")}Light + Dark</button>
      <button data-show="light" aria-pressed="false">{ic("sun")}Light</button>
      <button data-show="dark" aria-pressed="false">{ic("moon")}Dark</button>
    </div>
    <div class="seg lang" role="group" aria-label="Language">
      <span class="seg-ic">{ic("languages")}</span>
      <button data-lang="en" aria-pressed="true">English</button>
      <button data-lang="si" aria-pressed="false" lang="si">සිංහල</button>
      <button data-lang="ta" aria-pressed="false" lang="ta">தமிழ்</button>
    </div>
  </div>
  <nav class="index">{"".join(index_html)}</nav>
</header>
<div class="intro">
  <h1>{e(meta["title"])}</h1>
  <p>{e(meta["about"])}</p>
  <ul class="facts">{"".join(f"<li>{icons_in(f)}</li>" for f in meta["facts"])}<li>{ic("images")}<b>{count}</b> screenshots</li></ul>
</div>
{"".join(sections_html)}
<footer>{e(meta["footer"])}</footer>
<div class="lb" id="lb" role="dialog" aria-modal="true" aria-label="Screenshot">
  <button class="x" aria-label="Close">{ic("x")}</button><button class="prev" aria-label="Previous">{ic("chevron-left")}</button><button class="next" aria-label="Next">{ic("chevron-right")}</button>
  <img alt=""><p></p>
</div>
<script>
(() => {{
  const body = document.body;
  const btns = document.querySelectorAll('.seg button');
  const setShow = (v) => {{
    body.dataset.show = v;
    btns.forEach((b) => b.setAttribute('aria-pressed', b.dataset.show === v));
    try {{ localStorage.setItem('show', v); }} catch (e) {{}}
  }};
  btns.forEach((b) => b.addEventListener('click', () => setShow(b.dataset.show)));
  try {{ const v = localStorage.getItem('show'); if (v) setShow(v); }} catch (e) {{}}

  const langBtns = document.querySelectorAll('.seg.lang button');
  const setLang = (v) => {{
    body.dataset.lang = v;
    langBtns.forEach((b) => b.setAttribute('aria-pressed', b.dataset.lang === v));
    try {{ localStorage.setItem('lang', v); }} catch (e) {{}}
  }};
  langBtns.forEach((b) => b.addEventListener('click', () => setLang(b.dataset.lang)));
  try {{ const v = localStorage.getItem('lang'); if (v) setLang(v); }} catch (e) {{}}

  const lb = document.getElementById('lb'), big = lb.querySelector('img'), cap = lb.querySelector('p');
  let list = [], at = 0;
  const show = (i) => {{ at = (i + list.length) % list.length; big.src = list[at].src; cap.textContent = list[at].dataset.title; }};
  document.addEventListener('click', (ev) => {{
    const im = ev.target.closest('.screen img');
    if (!im) return;
    list = [...document.querySelectorAll('.ph')].filter((f) => getComputedStyle(f).display !== 'none')
      .map((f) => [...f.querySelectorAll('img')].find((i) => getComputedStyle(i).display !== 'none')).filter(Boolean);
    show(list.indexOf(im));
    lb.classList.add('open');
  }});
  const close = () => lb.classList.remove('open');
  lb.querySelector('.x').onclick = close;
  lb.querySelector('.prev').onclick = () => show(at - 1);
  lb.querySelector('.next').onclick = () => show(at + 1);
  lb.addEventListener('click', (ev) => {{ if (ev.target === lb) close(); }});
  addEventListener('keydown', (ev) => {{
    if (!lb.classList.contains('open')) return;
    if (ev.key === 'Escape') close();
    if (ev.key === 'ArrowLeft') show(at - 1);
    if (ev.key === 'ArrowRight') show(at + 1);
  }});
}})();
</script>
</body>
</html>
"""
out.write_text(page)
print(f"{out}: {count} screenshots, {out.stat().st_size / 1e6:.1f} MB")
