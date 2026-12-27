"""Machine checks for the documentation site, its logo, the browser glue and the
docs workflow. Run from the repository root:

    python scripts/check_site.py

Every rule is checked against the committed files; the script exits non-zero and
lists each violation when anything is missing or diverges from the conventions.
"""

from __future__ import annotations

import html
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DOCS = ROOT / "docs"
SRC = ROOT / "src"

failures: list[str] = []
checks = 0


def check(condition: bool, message: str) -> None:
    global checks
    checks += 1
    if not condition:
        failures.append(message)


def text_of(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def strip_braced_block(css: str, marker: str) -> tuple[str, str]:
    """Remove the first @supports/rule block whose prelude contains marker; return (rest, block)."""
    idx = css.find(marker)
    if idx == -1:
        return css, ""
    open_at = css.find("{", idx)
    if open_at == -1:
        return css, ""
    depth = 0
    end = open_at
    for i in range(open_at, len(css)):
        if css[i] == "{":
            depth += 1
        elif css[i] == "}":
            depth -= 1
            if depth == 0:
                end = i
                break
    return css[:idx] + css[end + 1 :], css[idx : end + 1]


# ---------------------------------------------------------------------------
# Required files
# ---------------------------------------------------------------------------

REQUIRED = [
    "README.md",
    "moon.mod",
    ".gitignore",
    ".moonignore",
    "docs/index.html",
    "docs/guide.html",
    "docs/api.html",
    "docs/api.template.html",
    "docs/demo.html",
    "docs/assets/logo.svg",
    "docs/assets/logo-b1.svg",
    "docs/assets/logo-b2.svg",
    "docs/assets/logo-c1.svg",
    "docs/assets/logo-c3.svg",
    "docs/assets/logo-d1.svg",
    "docs/assets/logo-d2.svg",
    "docs/assets/base.css",
    "docs/assets/site.css",
    "docs/assets/home.css",
    "docs/assets/board.css",
    "docs/assets/bench.css",
    "docs/assets/api.css",
    "docs/assets/responsive.css",
    "docs/assets/site.js",
    "docs/assets/boot.js",
    "docs/assets/demo.js",
    "docs/assets/home.js",
    "docs/skills/moonreg/SKILL.md",
    "scripts/gen_api.py",
    "scripts/check_snippets.py",
    "scripts/check_site.py",
    "src/examples/browser/moon.pkg",
    "src/examples/browser/device.mbt",
    "src/examples/browser/ops.mbt",
    "src/examples/browser/exports.mbt",
    ".github/workflows/docs.yml",
    ".github/workflows/ci.yml",
]
for rel in REQUIRED:
    check((ROOT / rel).is_file(), f"missing required file: {rel}")

CSS_FILES = ("base.css", "site.css", "home.css", "board.css", "bench.css", "api.css", "responsive.css")
css = "\n".join(text_of(DOCS / "assets" / name) for name in CSS_FILES)
for css_name in CSS_FILES:
    check(len(text_of(DOCS / "assets" / css_name).splitlines()) <= 1000, f"assets/{css_name} exceeds 1000 lines")
index_html = text_of(DOCS / "index.html")
guide_html = text_of(DOCS / "guide.html")
demo_html = text_of(DOCS / "demo.html")
api_html = text_of(DOCS / "api.html")
api_template = text_of(DOCS / "api.template.html")
site_js = text_of(DOCS / "assets" / "site.js")
boot_js = text_of(DOCS / "assets" / "boot.js")
demo_js = text_of(DOCS / "assets" / "demo.js")
home_js = text_of(DOCS / "assets" / "home.js")
logo_svg = text_of(DOCS / "assets" / "logo.svg")
LOGO_ALTS = ("logo-b1.svg", "logo-b2.svg", "logo-c1.svg", "logo-c3.svg", "logo-d1.svg", "logo-d2.svg")
logo_texts = {name: text_of(DOCS / "assets" / name) for name in ("logo.svg",) + LOGO_ALTS}
readme = text_of(ROOT / "README.md")
skill = text_of(DOCS / "skills" / "moonreg" / "SKILL.md")
docs_yml = text_of(ROOT / ".github" / "workflows" / "docs.yml")
ci_yml = text_of(ROOT / ".github" / "workflows" / "ci.yml")
gitignore = text_of(ROOT / ".gitignore")
moonignore = text_of(ROOT / ".moonignore")
glue_pkg = text_of(SRC / "examples" / "browser" / "moon.pkg")
glue_mbt = "\n".join(text_of(path) for path in sorted((SRC / "examples" / "browser").glob("*.mbt")))
for glue_file in (SRC / "examples" / "browser").glob("*.mbt"):
    check(len(text_of(glue_file).splitlines()) <= 1000, f"browser glue file {glue_file.name} exceeds 1000 lines")
mod_text = text_of(ROOT / "moon.mod")
version = re.search(r'^version\s*=\s*"([^"]+)"', mod_text, re.M).group(1)

# ---------------------------------------------------------------------------
# Text hygiene: LF endings, no emoji in project pages/README/skill
# ---------------------------------------------------------------------------

text_files = [
    ROOT / "README.md",
    DOCS / "skills" / "moonreg" / "SKILL.md",
    DOCS / "index.html",
    DOCS / "guide.html",
    DOCS / "demo.html",
    DOCS / "api.html",
    DOCS / "api.template.html",
    DOCS / "assets" / "base.css",
    DOCS / "assets" / "site.css",
    DOCS / "assets" / "home.css",
    DOCS / "assets" / "board.css",
    DOCS / "assets" / "bench.css",
    DOCS / "assets" / "api.css",
    DOCS / "assets" / "responsive.css",
    DOCS / "assets" / "site.js",
    DOCS / "assets" / "boot.js",
    DOCS / "assets" / "demo.js",
    DOCS / "assets" / "home.js",
    DOCS / "assets" / "logo.svg",
] + [DOCS / "assets" / name for name in LOGO_ALTS]
EMOJI = re.compile("[\U0001F000-\U0001FAFF\u2600-\u27BF]")
for path in text_files:
    data = path.read_bytes()
    check(not data.startswith(b"\xef\xbb\xbf"), f"BOM found: {path.relative_to(ROOT)}")
    text = data.decode("utf-8")
    check("\r" not in text, f"CRLF found: {path.relative_to(ROOT)}")
    check(EMOJI.search(text) is None, f"emoji found in {path.relative_to(ROOT)}")
    check(text.endswith("\n"), f"no trailing newline: {path.relative_to(ROOT)}")

# ---------------------------------------------------------------------------
# Logo
# ---------------------------------------------------------------------------

check(len(logo_texts) == 7, "logo family should hold the main mark plus six alternates")
for name, src in logo_texts.items():
    check(src.lstrip().startswith("<svg"), f"{name} does not start with <svg")
    check('xmlns="http://www.w3.org/2000/svg"' in src, f"{name} lacks xmlns")
    check("viewBox=" in src, f"{name} lacks viewBox")
    check('id="gold"' in src and 'fill="url(#gold)"' in src, f"{name} lacks the gold gradient fill")
    check("<mask" in src and "mask=\"url(" in src, f"{name} does not cut its shape through a mask")
    check("var(--" not in src, f"{name} depends on page CSS; holes and hatch must be transparent cut-outs")
    check("opacity" not in src, f"{name} fakes transparency with opacity")
    check("<image" not in src and "<foreignObject" not in src and "<script" not in src, f"{name} embeds foreign content")
check('patternTransform="rotate(45)"' in logo_svg and 'fill="url(#hatch)"' in logo_svg, "logo.svg lacks the diagonal hatch mask")
check("M12 53 V24 L19 17 H26 L32 23 V53 M32 23 L38 17 H45 L52 24 V53" in logo_svg, "logo.svg lacks the meander m outline")

# ---------------------------------------------------------------------------
# CSS rules
# ---------------------------------------------------------------------------

css_no_comments = re.sub(r"/\*.*?\*/", "", css, flags=re.S)
check("border-left" not in css_no_comments, "CSS uses border-left (single-side bar)")
check("border-top" not in css_no_comments, "CSS uses border-top (single-side bar)")
rest, supports_not = strip_braced_block(css_no_comments, "@supports not selector(::-webkit-scrollbar)")
check(bool(supports_not), "CSS lacks @supports not selector(::-webkit-scrollbar)")
check("scrollbar-width" not in rest, "scrollbar-width appears outside the fallback @supports block")
check("scrollbar-color" not in rest, "scrollbar-color appears outside the fallback @supports block")
check("scrollbar-width" in supports_not and "scrollbar-color" in supports_not, "fallback block lacks standard scrollbar properties")
check("::-webkit-scrollbar" in css_no_comments, "CSS lacks custom webkit scrollbars")
check("html.at-top::-webkit-scrollbar-thumb" in css_no_comments, "CSS lacks at-top hidden page scrollbar rule")
check("::-webkit-scrollbar-thumb:hover" in css_no_comments, "CSS lacks scrollable-area hover scrollbar rule")
check("::-webkit-scrollbar-track" in css_no_comments, "CSS lacks scrollbar track styling")
check("user-select: none" in css and "-webkit-user-select: none" in css, "CSS lacks global user-select none")
check(all(token in css for token in ("-webkit-user-select: text", "user-select: text", "pre,", "textarea {")), "CSS lacks text selection allow-list")
check("-webkit-user-drag: none" in css, "CSS lacks drag suppression on media")
check("font-variant-ligatures: no-contextual" in css, "CSS lacks no-contextual ligatures")
check("prefers-reduced-motion: reduce" in css, "CSS lacks reduced motion media query")
check("width <= 390px" in css, "CSS lacks 390px breakpoint")
check("minmax(0, 1fr)" in css, "CSS lacks minmax(0, 1fr) columns")
check("overflow-wrap: anywhere" in css, "CSS lacks overflow-wrap anywhere")
check(".scroll:hover::-webkit-scrollbar-thumb" in css_no_comments, "CSS lacks hover-darken on inner scroll areas")
check(
    re.search(r'html\[data-theme="light"\] \.brand-logo,\s*html\[data-theme="light"\] \.foot-brand img \{', css_no_comments) is not None,
    "CSS lacks the light-theme logo tone-down for the brand and footer marks",
)
check("brightness(0.8) saturate(1.35) contrast(1.08)" in css_no_comments, "light-theme logo filter removed")
check("html[data-theme=\"light\"] .hv-chip" not in css_no_comments, "light-theme filter must not touch the dark chip's etched logo")

# ---------------------------------------------------------------------------
# JavaScript behaviour
# ---------------------------------------------------------------------------

for name, src in (("site.js", site_js), ("boot.js", boot_js), ("demo.js", demo_js), ("home.js", home_js)):
    check("localStorage" not in src, f"{name} uses localStorage instead of sessionStorage")
check("sessionStorage" in boot_js and "sessionStorage" in site_js, "sessionStorage not used for manual overrides")
for token in ("matchMedia", "scheduled", "Intl.DateTimeFormat", "hourCycle", "navigator.languages", "sessionStorage.removeItem", "performance.getEntriesByType"):
    check(token in boot_js, f"boot.js lacks {token}")
for token in ("Math.random()", "roll < 0.03", "roll < 0.04", '["b1", "b2", "d1", "d2"]', '["c1", "c3"]', "URLSearchParams", "logoAlt", "^(b1|b2|c1|c3|d1|d2)$"):
    check(token in boot_js, f"boot.js lacks alternate-logo token {token}")
check(boot_js.index("roll < 0.03") < boot_js.index("roll < 0.04"), "boot.js must roll the 3% pool before the 1% pool")
for token in ("dataset.logoAlt", '"assets/logo-" + alt', '.svg"', "svg.hero-art image", 'link[rel="icon"]', 'img[src$="assets/logo.svg"]'):
    check(token in site_js, f"site.js lacks alternate-logo token {token}")
for token in ("data-theme-mode", "data-lang-set", "timeZone", "Intl", "supportedValuesOf", "dragstart", "preventDefault", "ctrlKey", "metaKey", "data-tz", "at-top"):
    check(token in site_js, f"site.js lacks {token}")
check("timeZone" in site_js and "07:00" in site_js, "site.js lacks scheduled window detail")
check("data-theme-mode" in index_html, "pages lack the four-state theme controls")
check("data-lang-set" in index_html, "pages lack the language controls")
check("data-lang-set" in guide_html and "data-lang-set" in demo_html and "data-lang-set" in api_html, "language controls missing on a page")

exports = re.findall(r'#export_name\("([^"]+)"\)', glue_mbt)
for fn in (
    "demo_describe", "demo_reset", "demo_write", "demo_read", "demo_toggle",
    "demo_field", "demo_probe_read", "demo_probe_write", "demo_raw",
    "demo_bitflags", "demo_pac",
):
    check(fn in exports, f"browser glue lacks export {fn}")
check("engine/moonreg.js" in demo_js and "document.baseURI" in demo_js, "demo.js does not load docs/engine/moonreg.js")
used_engine = demo_js + "\n" + home_js
for fn in exports:
    check((fn + "(") in used_engine, f"export {fn} is never called by the site")
check("engine/moonreg.js" in home_js and "document.baseURI" in home_js, "home.js does not load the compiled engine")
check("BigInt" not in demo_js and "parseHexValue" not in demo_js, "demo.js performs bit/value math instead of using the engine")

# homepage hero board, timing capture and micro diagrams
check('class="hero-art"' in index_html, "index.html lacks the inline hero PCB artwork")
check('class="hv-trace"' in index_html and 'class="hv-pad"' in index_html, "hero PCB artwork lacks routed traces or pads")
check('class="hv-chip-body"' in index_html and 'class="hv-pulse"' in index_html, "hero PCB artwork lacks the chip package or pulse overlays")
for node in ('id="timing-canvas"', 'id="timing-notes"', 'id="timing-summary"', 'id="timing-scroll"'):
    check(node in index_html, f"index.html lacks timing diagram node {node}")
for call in ("demo_describe(", "demo_reset(", "demo_write(", "demo_raw(", "demo_probe_read("):
    check(call in home_js, f"home.js does not call {call}")
check("slots.push" in home_js and "trace.slice" in home_js, "home.js does not build timing slots from the engine trace")
check('class="flow-node"' in index_html and 'class="slot-map"' in index_html, "index.html lacks the SVD flow or slot map")
for token in (".timing-svg .tg-wave.clk", ".timing-svg .tg-bus", ".timing-svg .tg-cell", ".m-cells rect.on", ".slot-map", ".flow-node"):
    check(token in css_no_comments, f"CSS lacks homepage micro-diagram style {token}")
check("hv-route" in css_no_comments and "prefers-reduced-motion: reduce" in css_no_comments, "CSS lacks PCB pulse motion or its reduced-motion fallback")
check(logo_svg.count("<path") == 1, f"logo.svg should carry one meander path, found {logo_svg.count('<path')}")
check('fill="#fff"' in logo_svg and 'fill="#000"' in logo_svg, "logo.svg mask lacks solid pads or transparent drill holes")
fav = re.search(r'<link rel="icon" href="([^"]+)">', index_html)
check(fav is not None and "%23e8ae4c" in (fav.group(1) if fav else "") and "M12%2053%20V24" in (fav.group(1) if fav else ""), "index.html favicon is not the meander m mark")
for alt, src in logo_texts.items():
    if alt == "logo.svg":
        continue
    key = alt[len("logo-"):-len(".svg")]
    check(f'"{key}"' in boot_js, f"boot.js does not know alternate {key}")
    for token in ("<path", "<circle", "<rect"):
        check(token in src, f"{alt} lacks {token} geometry")
# hero PCB geometry: 48 leads rooted on the package edges, every fan-out aligned
hero_svg = re.search(r'<svg class="hero-art".*?</svg>', index_html, re.S)
check(hero_svg is not None, "index.html hero SVG block not found")
if hero_svg:
    hs = hero_svg.group(0)
    leads = re.findall(
        r'<rect class="hv-lead" x="([0-9.]+)" y="([0-9.]+)" width="([0-9.]+)" height="([0-9.]+)"',
        hs,
    )
    horiz = [(float(x), float(y), float(w), float(h)) for x, y, w, h in leads if float(w) > float(h)]
    vert = [(float(x), float(y), float(w), float(h)) for x, y, w, h in leads if float(w) < float(h)]
    check(len(leads) == 48 and len(horiz) == 24 and len(vert) == 24, f"hero leads: {len(leads)} total, {len(horiz)} horizontal, {len(vert)} vertical")
    left_y = sorted(round(y + h / 2, 2) for x, y, w, h in horiz if x < 280)
    right_y = sorted(round(y + h / 2, 2) for x, y, w, h in horiz if x > 280)
    top_x = sorted(round(x + w / 2, 2) for x, y, w, h in vert if y < 196)
    bot_x = sorted(round(x + w / 2, 2) for x, y, w, h in vert if y > 196)
    check(left_y == right_y and len(left_y) == 12, "left and right lead rows differ")
    check(top_x == bot_x and len(top_x) == 12, "top and bottom lead rows differ")
    check(round(left_y[0] + left_y[-1], 2) == 392.0, "left/right lead rows are not centred on the package")
    check(round(top_x[0] + top_x[-1], 2) == 560.0, "top/bottom lead rows are not centred on the package")
    check(all(214.0 <= x <= 346.0 - 4.2 for x, y, w, h in vert), "top/bottom leads do not span the package width")
    check(all(130.0 <= y <= 262.0 - 4.2 for x, y, w, h in horiz), "left/right leads do not span the package height")
    routes = re.findall(r'<path class="hv-trace" d="M([0-9.]+) ([0-9.]+) H([0-9.]+) L([0-9.]+) ([0-9.]+)"', hs)
    bad_routes = []
    for x0, y0, hx, ex, ey in (tuple(map(float, r)) for r in routes):
        if abs(hx - ex) != abs(ey - y0):
            bad_routes.append(("elbow-not-45", x0, y0))
        if (hx - ex) * (x0 - ex) < 0:
            bad_routes.append(("fold-back", x0, y0))
        if ex == 198.0 and round(ey, 2) not in left_y:
            bad_routes.append(("misses-left-lead", ey))
        if ex == 362.0 and round(ey, 2) not in right_y:
            bad_routes.append(("misses-right-lead", ey))
    tp_routes = re.findall(r'<path class="hv-trace" d="M([0-9.]+) 56 V62 H([0-9.]+) L([0-9.]+) 114"', hs)
    for tx, hx, ex in (tuple(map(float, r)) for r in tp_routes):
        if round(ex, 2) not in top_x:
            bad_routes.append(("misses-top-lead", ex))
        if abs(hx - ex) != 52.0 or (hx - ex) * (tx - ex) < 0:
            bad_routes.append(("tp-elbow-misaligned", ex))
    check(len(routes) == 11 and len(tp_routes) == 2, f"hero fan-out count {len(routes)} + {len(tp_routes)} test pad routes")
    check(not bad_routes, f"hero fan-out defects: {bad_routes[:3]}")

    def path_points(d: str) -> list[tuple[float, float]]:
        pts: list[tuple[float, float]] = []
        tokens = re.findall(r"[MLHV]|-?[0-9.]+", d)
        i = 0
        while i < len(tokens):
            t = tokens[i]
            if t in ("M", "L"):
                pts.append((float(tokens[i + 1]), float(tokens[i + 2])))
                i += 3
            elif t == "H":
                pts.append((float(tokens[i + 1]), pts[-1][1]))
                i += 2
            elif t == "V":
                pts.append((pts[-1][0], float(tokens[i + 1])))
                i += 2
            else:
                i += 1
        return pts

    stubs = re.findall(r'<path class="hv-trace dim" d="([^"]+)"/>', hs)
    stub_paths = [path_points(st) for st in stubs]
    stub_ends = [(round(p[-1][0], 2), round(p[-1][1], 2)) for p in stub_paths]
    for pts in stub_paths:
        sx, sy = round(pts[0][0], 2), round(pts[0][1], 2)
        on_pin = (sx in (198.0, 362.0) and sy in (left_y if sx == 198.0 else right_y)) or (sy in (114.0, 278.0) and sx in top_x)
        check(on_pin, f"stub {sx},{sy} does not start on a lead centre")
        aligned = all(
            abs(a[0] - b[0]) < 0.01 or abs(a[1] - b[1]) < 0.01 or abs(abs(a[0] - b[0]) - abs(a[1] - b[1])) < 0.01
            for a, b in zip(pts, pts[1:])
        )
        check(aligned, f"stub starting {sx},{sy} has a segment that is neither orthogonal nor 45 degrees")
    vias = [(round(float(x), 2), round(float(y), 2)) for x, y in re.findall(r'<g class="hv-via"><circle class="ring" cx="([0-9.]+)" cy="([0-9.]+)"', hs)]
    check(len(vias) >= 1 and all(v in stub_ends for v in vias), f"hero vias without a stub endpoint: {[v for v in vias if v not in stub_ends]}")
check("pkgtype(kind: \"foreign_library\")" in glue_pkg, "browser package is not a foreign_library")
check('supported_targets = "js"' in glue_pkg, "browser package is not limited to js")
check("docs/engine/" in gitignore.splitlines(), ".gitignore lacks docs/engine/")
check("src/examples/" in moonignore.splitlines(), ".moonignore lacks src/examples/")
check('"moonbitstack/moonreg"' in glue_pkg and "@moonreg." in glue_mbt, "browser glue does not import the library")

# ---------------------------------------------------------------------------
# Pages: structure, chrome, links, bilingual pairs, favicon
# ---------------------------------------------------------------------------

PAGES = {
    "index.html": ("home", "./"),
    "guide.html": ("guide", "guide.html"),
    "api.html": ("api", "api.html"),
    "demo.html": ("demo", "demo.html"),
}
ids_by_page: dict[str, set[str]] = {}
for name, html_text in (
    ("index.html", index_html),
    ("guide.html", guide_html),
    ("api.html", api_html),
    ("demo.html", demo_html),
):
    ids_by_page[name] = set(re.findall(r'\bid="([^"]+)"', html_text))

nav_sets = {}
for name, (key, current_href) in PAGES.items():
    text = text_of(DOCS / name)
    check(text.lstrip().lower().startswith("<!doctype html>"), f"{name}: missing doctype")
    check('<html lang="en">' in text, f"{name}: static html lang is not en")
    check('<meta charset="utf-8">' in text, f"{name}: missing charset")
    check('name="viewport"' in text and "width=device-width" in text, f"{name}: missing viewport")
    title = re.search(r"<title[^>]*>(.*?)</title>", text, re.S)
    check(title is not None and title.group(1).strip() != "", f"{name}: missing title")
    desc = re.search(r'<meta name="description" content="([^"]+)"', text)
    check(desc is not None and len(desc.group(1)) > 20, f"{name}: missing description")
    icon = re.search(r'<link rel="icon" href="(data:image/svg\+xml,[^"]+)">', text)
    check(icon is not None, f"{name}: missing data-URI favicon")
    if icon:
        uri = icon.group(1)
        check("xmlns='http://www.w3.org/2000/svg'" in uri, f"{name}: favicon lacks xmlns with single quotes")
        check("<svg" in uri or "%3Csvg" in uri, f"{name}: favicon lacks svg root")
        check('"' not in uri, f"{name}: favicon contains double quotes inside href")
        check("M12%2053%20V24" in uri, f"{name}: favicon is not the main meander m mark")
    css_positions = [text.find('href="assets/' + css_name + '"') for css_name in CSS_FILES if ('href="assets/' + css_name + '"') in text]
    for css_name in ("base.css", "site.css", "responsive.css"):
        check(('href="assets/' + css_name + '"') in text, f"{name}: missing stylesheet {css_name}")
    if name == "index.html":
        check('href="assets/home.css"' in text, f"{name}: missing home.css")
        check('href="assets/board.css"' in text, f"{name}: missing board.css")
    if name == "demo.html":
        check('href="assets/bench.css"' in text, f"{name}: missing bench.css")
    if name == "api.html":
        check('href="assets/api.css"' in text, f"{name}: missing api.css")
    check(text.index("assets/boot.js") < min(css_positions) and max(css_positions) < text.index("assets/site.js"), f"{name}: head order is not boot -> stylesheets -> site.js")
    check("assets/logo.svg" in text, f"{name}: page does not show the logo")
    check('<header class="board-head">' in text and '<footer class="board-foot">' in text, f"{name}: missing board header/footer")
    check("<main" in text and "</main>" in text, f"{name}: missing main landmark")
    check('id="main"' in text, f"{name}: main lacks id=main")
    gh_links = re.findall(r'href="https://github\.com/moonbitstack/moonreg[^"]*"', text)
    check(len(gh_links) >= 2, f"{name}: needs GitHub links in header and footer")
    check(len(re.findall(r'data-l="en"', text)) >= 5 and len(re.findall(r'data-l="zh"', text)) >= 5, f"{name}: missing bilingual pairs")
    check("<!-- api-nav -->" not in text and "<!-- api-body -->" not in text, f"{name}: leftover generator placeholder")
    # external resources
    for href in re.findall(r'<link[^>]+href="([^"]+)"', text):
        if href.startswith("http"):
            check("fonts.googleapis.com" in href or "fonts.gstatic.com" in href, f"{name}: non-font external stylesheet {href}")
        check(not href.startswith("http://"), f"{name}: insecure external link {href}")
    for src in re.findall(r'<script[^>]+src="([^"]+)"', text):
        check(not src.startswith("http"), f"{name}: external script {src}")
    # local links and assets
    for attr, value in re.findall(r'\b(href|src)="([^"]+)"', text):
        if value.startswith(("http://", "https://", "data:", "mailto:", "tel:")):
            continue
        target_part, _, frag = value.partition("#")
        if target_part == "":
            target = DOCS / name
            target_name = name
        elif target_part == "./":
            target = DOCS / "index.html"
            target_name = "index.html"
        else:
            target = (DOCS / target_part).resolve()
            target_name = target.name
        check(target.exists() or target.is_dir(), f"{name}: broken local {attr} {value}")
        if frag and target.exists():
            if target_name in ids_by_page:
                check(frag in ids_by_page[target_name], f"{name}: broken anchor {value}")
    # header navigation consistency
    header = re.search(r'<header class="board-head">(.*?)</header>', text, re.S)
    check(header is not None, f"{name}: header parse failed")
    if header:
        nav = re.search(r'<nav class="board-nav".*?</nav>', header.group(1), re.S)
        check(nav is not None, f"{name}: nav missing")
        if nav:
            hrefs = re.findall(r'href="([^"]+)"', nav.group(0))
            nav_sets[name] = [h for h in hrefs if h.startswith(("guide", "api", "demo", "./"))]
            check(current_href in hrefs, f"{name}: active nav link not present")
            current = re.findall(r'<a class="finger[^"]*" href="([^"]+)" aria-current="page"', nav.group(0))
            check(current == [current_href], f"{name}: aria-current points at {current}, expected {current_href}")
            check(any("github.com/moonbitstack/moonreg" in h for h in hrefs), f"{name}: header lacks GitHub entry")
check(len(set(tuple(v) for v in nav_sets.values())) == 1, f"page headers have different navigation sets: {nav_sets}")

# numbers filled by gen_api.py
api_count = re.search(r'class="api-count">([^<]+)<', api_html)
check(api_count is not None, "api.html lacks the generated count line")
if api_count:
    m = re.search(r"(\d+) packages · (\d+) public items · v([0-9.]+)", api_count.group(1))
    check(m is not None, f"api.html count line malformed: {api_count.group(1)}")
    if m:
        pkg_count, item_count, api_version = m.groups()
        expected = {
            "version": version,
            "packages": pkg_count,
            "items": item_count,
            "targets": "4",
            "laws": "9",
        }
        check(api_version == version, f"api.html version {api_version} != moon.mod {version}")
        for page_name, page_text in (("index.html", index_html), ("guide.html", guide_html), ("demo.html", demo_html), ("api.html", api_html)):
            for key, value in expected.items():
                for marker in re.finditer(rf"<!--\s*{key}\s*-->(.*?)<!--\s*/\s*{key}\s*-->", page_text, re.S):
                    check(marker.group(1) == value, f"{page_name}: marker {key} has {marker.group(1)!r}, expected {value!r}")

# no hand-typed version outside generated markers (allow code examples / workflows / template)
for page_name, page_text in (("index.html", index_html), ("guide.html", guide_html), ("demo.html", demo_html)):
    stripped = re.sub(r"<!--\s*version\s*-->.*?<!--\s*/\s*version\s*-->", "", page_text, flags=re.S)
    check(version not in stripped, f"{page_name}: hard-typed version {version} outside a generated marker")

# ---------------------------------------------------------------------------
# API reference completeness and coverage
# ---------------------------------------------------------------------------

api_anchors = ids_by_page["api.html"]
PKG_FOLDERS = [".", "spec", "native", "sim", "svd", "codegen", "laws", "cmd/svdgen"]
slug = {".": "moonreg", "spec": "spec", "native": "native", "sim": "sim", "svd": "svd", "codegen": "codegen", "laws": "laws", "cmd/svdgen": "cmd-svdgen"}
check(len(set(re.findall(r'\bid="([^"]+)"', api_html))) == len(re.findall(r'\bid="([^"]+)"', api_html)), "api.html has duplicate ids")
for folder in PKG_FOLDERS:
    mbti = (SRC / folder / "pkg.generated.mbti").read_text(encoding="utf-8")
    pkg = slug[folder]
    for line in mbti.splitlines():
        raw = line.strip()
        if not raw.startswith("pub "):
            continue
        using = re.match(r"^pub\s+using\s+@(\w+)\s+\{(?:type|trait)\s+([A-Za-z_]\w*)\}", raw)
        impl = re.match(r"^pub\s+impl\s+(.+?)\s+for\s+([A-Za-z_]\w*)", raw)
        decl = re.match(
            r"^pub(?:\((?:all|open)\))?\s+(?:fn|let|struct|enum|suberror|trait|type|typealias)\s*"
            r"(?:\[[^\]]*\])?\s*([A-Za-z_]\w*(?:::[A-Za-z_]\w*)?)",
            raw,
        )
        if using:
            name = using.group(2)
        elif impl:
            name = impl.group(2)
            if name in ("Byte", "UInt16", "UInt32", "UInt64"):
                continue
        elif decl:
            name = decl.group(1)
        else:
            check(False, f"API generator does not understand mbti line in {folder}: {raw}")
            continue
        anchor_id = f"{pkg}-{name}".replace("::", "-")
        check(anchor_id in api_anchors, f"api.html missing anchor {anchor_id} for {raw}")
# every api entry has a doc paragraph
for entry_id, block in re.findall(r'<div class="api-entry" id="([^"]+)">(.*?)</div>', api_html, re.S):
    check("<p>" in block, f"api entry {entry_id} lacks a description paragraph")
check("packages ·" in api_html and "public items · v" in api_html, "api.html count line missing")

# ---------------------------------------------------------------------------
# README and skill
# ---------------------------------------------------------------------------

check("docs/assets/logo.svg" in readme, "README does not show the logo")
for url in (
    "https://moonbitstack.github.io/moonreg/",
    "https://moonbitstack.github.io/moonreg/guide.html",
    "https://moonbitstack.github.io/moonreg/api.html",
    "https://mooncakes.io/docs/moonbitstack/moonreg",
):
    check(url in readme, f"README lacks entry {url}")
for banned in ("moonsmt", "moonxml", "mooncli", "moonast", "moonvar"):
    check(banned not in readme, f"README mentions internal dependency name {banned}")
    for page_name, page_text in (("index.html", index_html), ("guide.html", guide_html), ("demo.html", demo_html)):
        check(banned not in page_text, f"{page_name} mentions internal dependency name {banned}")
check("name: moonreg" in skill, "SKILL.md frontmatter lacks name: moonreg")
check("description:" in skill, "SKILL.md lacks description")
check("moon add moonbitstack/moonreg" in skill, "SKILL.md lacks install instruction")

# ---------------------------------------------------------------------------
# Workflows and repository hygiene
# ---------------------------------------------------------------------------

for token in (
    "name: Docs",
    "ubuntu-26.04",
    "actions/configure-pages@v6",
    "actions/upload-pages-artifact@v5",
    "actions/deploy-pages@v5",
    "enablement: true",
    "src/examples/browser",
    "docs/engine/moonreg.js",
    "scripts/gen_api.py",
    "scripts/check_snippets.py",
    "scripts/check_site.py",
    "git -c core.autocrlf=false diff --exit-code",
):
    check(token in docs_yml, f"docs.yml lacks {token}")
check("ubuntu-latest" not in docs_yml and "ubuntu-latest" not in ci_yml, "workflow uses ubuntu-latest")
check("gh-pages" not in docs_yml, "docs.yml references gh-pages")
check("actions/checkout@v7" in docs_yml and "persist-credentials: false" in docs_yml, "docs.yml checkout is not pinned/safe")
for token in ("--target all --deny-warn", "moon build --target all", "moon test --target all", "moon info --target all", "scripts/check_snippets.py", "scripts/check_site.py"):
    check(token in ci_yml, f"ci.yml lacks gate: {token}")
check("moon prove src/laws" in ci_yml, "ci.yml lacks the formal proof gate")
check("python3 scripts/verify_reg_ref.py" in ci_yml, "ci.yml lacks the reference check")
# shell snippets in workflows parse with bash -n
import subprocess


def run_blocks(workflow_text: str):
    lines = workflow_text.splitlines()
    i = 0
    while i < len(lines):
        match = re.match(r"^([ \t]*)(?:-[ \t]+)?run:[ \t]*(.*)$", lines[i])
        if match:
            indent = len(match.group(1))
            rest = match.group(2).strip()
            if rest in ("|", "|-", "|+"):
                block = []
                j = i + 1
                while j < len(lines):
                    line = lines[j]
                    if line.strip() and (len(line) - len(line.lstrip())) <= indent:
                        break
                    block.append(line)
                    j += 1
                yield "\n".join(block)
                i = j
                continue
            if rest:
                yield rest
        i += 1


import os


def bash_exe() -> str:
    if os.name == "nt":
        for candidate in (
            "C:/Program Files/Git/bin/bash.exe",
            "C:/Program Files/Git/usr/bin/bash.exe",
        ):
            if Path(candidate).exists():
                return candidate
    return "bash"


for wf in (ROOT / ".github" / "workflows" / "docs.yml", ROOT / ".github" / "workflows" / "ci.yml"):
    blocks = list(run_blocks(text_of(wf)))
    check(len(blocks) >= 3, f"{wf.name}: no run blocks found for shell syntax check")
    for idx, script in enumerate(blocks):
        if "Test-Path" in script or "irm https:" in script:
            continue
        proc = subprocess.run([bash_exe(), "-n"], input=script.encode("utf-8"), capture_output=True)
        check(proc.returncode == 0, f"{wf.name} run block {idx} fails bash -n: {proc.stderr.decode('utf-8', 'replace').strip()}")

# browser glue documentation comments and forbidden leftovers
check("TODO" not in glue_mbt, "browser glue contains TODO markers")
check("FIXME" not in css and "TODO" not in css, "site CSS contains TODO/FIXME markers")

print(f"site checks: {checks} checks, {len(failures)} failures")
for failure in failures:
    print("FAIL:", failure)
sys.exit(1 if failures else 0)
