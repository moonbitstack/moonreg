"""Write docs/api.html from every package's interface file and its `///` comments,
and fill the shared numbers (version, package count, item count, laws count) in
the hand-written pages. Run from the repository root:

    python scripts/gen_api.py

The output is committed; the docs workflow regenerates it and fails when the
result differs from the tree. The generator refuses to finish if any entry of an
interface file is missing from the page or lacks a doc comment.
"""

from __future__ import annotations

import html
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "src"
DOCS = ROOT / "docs"

# (slug, folder, route suffix, one-line introduction)
PACKAGES = [
    (
        "moonreg",
        ".",
        "",
        "Umbrella package: the four workflow functions in one import plus re-exports "
        "of every shared register, bus, field and SVD type.",
    ),
    (
        "spec",
        "spec",
        "/spec",
        "Core register vocabulary: the open MmioBus contract, phantom access markers, "
        "Reg handles, BitFlags, Field algebra, BoundedRegion and the SMT layout check.",
    ),
    (
        "native",
        "native",
        "/native",
        "Zero-overhead native bare-metal MMIO bus backed by C volatile loads/stores "
        "and cross-architecture hardware I/O memory barriers.",
    ),
    (
        "sim",
        "sim",
        "/sim",
        "Deterministic four-target SimBus: sparse memory, read-only guard, "
        "write-one-to-clear words and a complete transfer trace.",
    ),
    (
        "svd",
        "svd",
        "/svd",
        "CMSIS-SVD XML parsing into SvdDevice models and MoonBit PAC source generation "
        "with typed register constructors and field bindings.",
    ),
    (
        "codegen",
        "codegen",
        "/codegen",
        "Compile-time attribute generator for #reg.block, #reg.reg, #reg.bitflags, "
        "and #reg.pod built on moonast with bounds, alignment, overlap, and SMT validation.",
    ),
    (
        "laws",
        "laws",
        "/laws",
        "Formal invariants for bitfield bounds, alignment, disjoint layout, region "
        "containment and write-one-to-clear monotonicity.",
    ),
    (
        "cmd/svdgen",
        "cmd/svdgen",
        "/cmd/svdgen",
        "Command-line executable entry for the SVD workflow. It parses one required "
        "input path through svdgen_cli_spec and has no public library entries of its own.",
    ),
]

GROUP_ORDER = ["Types", "Errors", "Traits", "Values", "Methods", "Re-exports"]

DECL = re.compile(
    r"^pub(?:\((?:all|open)\))?\s+(fn|let|struct|enum|suberror|trait|type|typealias)\s*"
    r"(?:\[[^\]]*\])?\s*([A-Za-z_]\w*(?:::[A-Za-z_]\w*)?)"
)
USING = re.compile(r"^pub\s+using\s+@(\w+)\s+\{(type|trait)\s+([A-Za-z_]\w*)\}")
IMPL = re.compile(r"^pub\s+impl\s+(.+?)\s+for\s+([A-Za-z_]\w*)")


def sources(folder: str):
    base = SRC / folder
    for path in sorted(base.glob("*.mbt")):
        if path.name.endswith(("_test.mbt", "_wbtest.mbt")):
            continue
        yield path.read_text(encoding="utf-8").splitlines()


def docs_of(folder: str) -> dict[str, str]:
    out: dict[str, str] = {}
    for lines in sources(folder):
        pending: list[str] = []
        for line in lines:
            stripped = line.strip()
            if stripped == "///|":
                pending = []
                continue
            if stripped.startswith("///"):
                text = stripped[3:].strip()
                if text:
                    pending.append(text)
                continue
            if stripped.startswith("#") and not stripped.startswith("#|"):
                continue
            m = DECL.match(line)
            if m:
                if pending:
                    out[m.group(2)] = " ".join(pending)
                pending = []
                continue
            if stripped == "":
                continue
            pending = []
    return out


def parse_members(lines: list[str], start: int) -> tuple[list[str], int]:
    """Collect the balanced block that follows an opening line, returning its inner lines."""
    members: list[str] = []
    depth = 0
    i = start
    while i < len(lines):
        line = lines[i]
        depth += line.count("{") - line.count("}")
        if depth <= 0 and "}" in line:
            return members, i
        members.append(line.strip())
        i += 1
    return members, i


def items_of(folder: str):
    lines = (SRC / folder / "pkg.generated.mbti").read_text(encoding="utf-8").splitlines()
    items: list[dict] = []
    impls: dict[str, set[str]] = {}
    i = 0
    while i < len(lines):
        line = lines[i]
        using = USING.match(line)
        if using:
            items.append(
                {
                    "kind": "using",
                    "name": using.group(3),
                    "sig": line,
                    "target": using.group(1),
                    "target_kind": using.group(2),
                }
            )
            i += 1
            continue
        impl = IMPL.match(line)
        if impl:
            impls.setdefault(impl.group(2), set()).add(impl.group(1))
            i += 1
            continue
        decl = re.match(
            r"^pub(?:\((?:all|open)\))?\s+(struct|enum|suberror|trait)\s+"
            r"([A-Za-z_]\w*)",
            line,
        )
        if decl:
            kind = decl.group(1)
            name = decl.group(2)
            item = {"kind": kind, "name": name, "sig": line.rstrip(), "members": []}
            if line.rstrip().endswith("{"):
                members, end = parse_members(lines, i + 1)
                item["members"] = members
                item["sig_block"] = "\n".join([line.rstrip()] + members + ["}"])
                i = end + 1
            else:
                i += 1
            items.append(item)
            continue
        fn = re.match(
            r"^pub\s+fn(?:\[[^\]]*\])?\s+([A-Za-z_]\w*)(?:::([A-Za-z_]\w*))?",
            line,
        )
        if fn:
            name = fn.group(1) + ("::" + fn.group(2) if fn.group(2) else "")
            items.append(
                {
                    "kind": "method" if fn.group(2) else "fn",
                    "name": name,
                    "sig": line.rstrip(),
                }
            )
            i += 1
            continue
        let = re.match(r"^pub\s+let\s+([A-Za-z_]\w*)", line)
        if let:
            items.append({"kind": "let", "name": let.group(1), "sig": line.rstrip()})
            i += 1
            continue
        i += 1
    return items, impls


def all_docs() -> dict[str, str]:
    merged: dict[str, str] = {}
    for _, folder, _, _ in PACKAGES:
        for name, text in docs_of(folder).items():
            merged.setdefault(name, text)
    return merged


def group_of(item: dict) -> str:
    kind = item["kind"]
    if kind in ("struct", "enum"):
        return "Types"
    if kind == "suberror":
        return "Errors"
    if kind == "trait":
        return "Traits"
    if kind == "method":
        return "Methods"
    if kind == "using":
        return "Re-exports"
    return "Values"


def anchor(pkg: str, name: str) -> str:
    return f"{pkg}-{name}".replace("::", "-").replace("/", "-")


def prose(text: str) -> str:
    if not text:
        return ""
    escaped = html.escape(text, quote=False)
    escaped = re.sub(r"`([^`]+)`", r"<code>\1</code>", escaped)
    return f"<p>{escaped}</p>"


def badge_for(kind: str) -> tuple[str, str]:
    return {
        "fn": ("fn", "kind"),
        "let": ("let", "kind"),
        "method": ("method", "kind"),
        "struct": ("type", "kind ty"),
        "enum": ("enum", "kind ty"),
        "suberror": ("error", "kind er"),
        "trait": ("trait", "kind trait"),
        "using": ("re-export", "kind using"),
    }.get(kind, (kind, "kind"))


def render_entry(pkg: str, item: dict, docs: dict[str, str], impls: dict[str, set[str]], body: str) -> None:
    name = item["name"]
    kind = item["kind"]
    label, badge_cls = badge_for(kind)
    doc = docs.get(name, "")
    if not doc:
        raise SystemExit(f"{pkg}: public entry {name} has no doc comment")
    body += f'<div class="api-entry" id="{anchor(pkg, name)}">\n'
    body += f'  <h3><span class="{badge_cls}">{label}</span>{html.escape(name)}</h3>\n'
    if kind == "struct":
        sig_text = item.get("sig_block", item["sig"])
        body += f'  <pre class="api-sig">{html.escape(sig_text, quote=False)}</pre>\n'
    elif kind == "enum":
        body += f'  <pre class="api-sig">{html.escape(item.get("sig_block", item["sig"]), quote=False)}</pre>\n'
    elif kind == "suberror":
        body += f'  <pre class="api-sig">{html.escape(item.get("sig_block", item["sig"]), quote=False)}</pre>\n'
    elif kind == "trait":
        body += f'  <pre class="api-sig">{html.escape(item["sig"], quote=False)}</pre>\n'
        members = item.get("members", [])
        if members:
            body += '  <ul class="api-members">\n'
            for member in members:
                if member:
                    body += f"    <li><code>{html.escape(member, quote=False)}</code></li>\n"
            body += "  </ul>\n"
    elif kind == "using":
        body += f'  <pre class="api-sig">{html.escape(item["sig"], quote=False)}</pre>\n'
    else:
        body += f'  <pre class="api-sig">{html.escape(item["sig"], quote=False)}</pre>\n'
    body += prose(doc)
    if kind == "using":
        target = item["target"]
        target_pkg = {"spec": "spec", "sim": "sim", "svd": "svd"}.get(target)
        if target_pkg and anchor(target_pkg, name) in ALL_ANCHORS:
            body += f'  <p class="api-impls">Defined in <a href="#{anchor(target_pkg, name)}">{target_pkg}.{html.escape(name)}</a>.</p>\n'
    if kind in ("struct", "enum", "suberror", "trait") and item["name"] in impls:
        impl_list = ", ".join(f"<code>{html.escape(t)}</code>" for t in sorted(impls[item["name"]]))
        body += f'  <p class="api-impls">Implements {impl_list}.</p>\n'
    body += "</div>\n"
    return body


def every_entry_listed(pkg: str, folder: str, page_body: str) -> list[str]:
    missing: list[str] = []
    for raw in (SRC / folder / "pkg.generated.mbti").read_text(encoding="utf-8").splitlines():
        line = raw.strip()
        if not line.startswith("pub "):
            continue
        using = USING.match(line)
        if using:
            if f'id="{anchor(pkg, using.group(3))}"' not in page_body:
                missing.append(line)
            continue
        impl = IMPL.match(line)
        if impl:
            owner = impl.group(2)
            if owner in ("Byte", "UInt16", "UInt32", "UInt64"):
                continue
            if f'id="{anchor(pkg, owner)}"' not in page_body:
                missing.append(line)
            continue
        decl = DECL.match(line)
        if not decl:
            missing.append(line)
            continue
        name = decl.group(2)
        if f'id="{anchor(pkg, name)}"' not in page_body:
            missing.append(line)
    return missing


def version() -> str:
    text = (ROOT / "moon.mod").read_text(encoding="utf-8")
    return re.search(r'^version\s*=\s*"([^"]+)"', text, re.M).group(1)


ALL_ANCHORS: set[str] = set()


def fill_numbers(numbers: dict[str, str]) -> None:
    for name in ("index.html", "guide.html", "demo.html", "api.html"):
        path = DOCS / name
        if not path.exists():
            continue
        text = path.read_text(encoding="utf-8")
        updated = text
        for key, value in numbers.items():
            updated = re.sub(
                rf"(<!--\s*{key}\s*-->).*?(<!--\s*/\s*{key}\s*-->)",
                lambda m, v=value: m.group(1) + v + m.group(2),
                updated,
                flags=re.S,
            )
        if updated != text:
            path.write_text(updated, encoding="utf-8", newline="\n")


def render() -> None:
    docs = all_docs()
    for pkg_slug, folder, _, _ in PACKAGES:
        all_items, _ = items_of(folder)
        for item in all_items:
            ALL_ANCHORS.add(anchor(pkg_slug, item["name"]))
        ALL_ANCHORS.add(anchor(pkg_slug, "top"))
    nav_parts: list[str] = []
    body_parts: list[str] = []
    total_entries = 0
    laws_count = 0

    for pkg, folder, suffix, intro in PACKAGES:
        items, impls = items_of(folder)
        entries = [i for i in items if i["kind"] != "impl"]
        if pkg == "moonreg":
            # root re-exports are links to canonical entries; do not double count them
            total_entries += len([e for e in entries if e["kind"] != "using"])
        else:
            total_entries += len(entries)
        if pkg == "laws":
            laws_count = len(entries)

        grouped: dict[str, list[dict]] = {}
        for item in entries:
            grouped.setdefault(group_of(item), []).append(item)
        groups = [g for g in GROUP_ORDER if g in grouped]

        nav_parts.append(f'<div class="pkg-group"><a class="pkg-link" href="#{anchor(pkg, "top")}">{html.escape(pkg)}</a><ol>')
        for group in groups:
            for item in sorted(grouped[group], key=lambda x: x["name"]):
                nav_parts.append(
                    f'<li><a href="#{anchor(pkg, item["name"])}">{html.escape(item["name"])}</a></li>'
                )
        nav_parts.append("</ol></div>")

        body = f'<section class="api-pkg" id="{anchor(pkg, "top")}">\n'
        route = "moonbitstack/moonreg" + suffix
        body += f'  <div class="api-pkg-head"><h2>{html.escape(pkg)}</h2><span class="api-route">{route}</span></div>\n'
        body += f'  <p class="api-intro-line">{html.escape(intro)}</p>\n'
        for group in groups:
            body += f'  <h4 class="api-group">{group}</h4>\n'
            for item in sorted(grouped[group], key=lambda x: x["name"]):
                body += render_entry(pkg, item, docs, impls, "")
        body += "</section>\n"
        missing = every_entry_listed(pkg, folder, body)
        if missing:
            raise SystemExit(f"{pkg}: entries missing from API page: {missing}")
        body_parts.append(body)

    template = (DOCS / "api.template.html").read_text(encoding="utf-8")
    count_line = f"{len(PACKAGES)} packages · {total_entries} public items · v{version()}"
    page = (
        template.replace("<!-- api-nav -->", "\n".join(nav_parts))
        .replace("<!-- api-body -->", "\n".join(body_parts))
        .replace("<!-- count -->", html.escape(count_line))
    )
    (DOCS / "api.html").write_text(page, encoding="utf-8", newline="\n")

    numbers = {
        "version": version(),
        "packages": str(len(PACKAGES)),
        "items": str(total_entries),
        "targets": "4",
        "laws": str(laws_count),
    }
    fill_numbers(numbers)
    print(
        f"docs: {len(PACKAGES)} packages, {total_entries} public items, "
        f"{laws_count} laws, version {numbers['version']}"
    )


if __name__ == "__main__":
    render()
