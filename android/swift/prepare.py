#!/usr/bin/env python3
"""Lay out the Swift package for Android from the unmodified iPhone sources.

prepare.py IOS OUT LIBS NATIVE

The iPhone files stay as they are in Git. Copies get the few edits a compiler without Objective-C needs:
#selector becomes a method reference, @objc goes, and the C library is imported by name.
"""
import json, re, shutil, sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
CONSOLE = ["Package", "InstalledContent", "ContentStore", "PackDownload", "ModelSource", "PersonalArtwork", "Library/DeckShell"]
# Files of which only the first part is about data. The rest is iPhone screens.
CUT = {"Library/Library": "private let pearl", "Library/SaveBackup": "#if os(iOS)"}
# Exact edits where Linux spells or sizes something differently, or its compiler needs a type named.
EDITS = {
    "ContentStore.swift": [("info.st_size", "Int64(info.st_size)")],
    "ModelSource.swift": [("NSURLAuthenticationMethodServerTrust", '"NSURLAuthenticationMethodServerTrust"')],
    "PackDownload.swift": [("NSURLAuthenticationMethodServerTrust", '"NSURLAuthenticationMethodServerTrust"')]
        + [(f"{o}.allows{k}NetworkAccess = false", "") for o in ("request", "config") for k in ("Expensive", "Constrained")],
    "DeckShell.swift": [("0x190e2d].map { value in", "0x190e2d].map { (value: Int) -> CGColor in")],
}
AHEAD = ("var ahead = radvisory(ra_offset: 0, ra_count: Int32(clamping: bytes))\n    _ = fcntl(fd, F_RDADVISE, &ahead)", "_ = posix_fadvise(fd, 0, off_t(bytes), POSIX_FADV_WILLNEED)\n")
EDITS |= {
    "Region.swift": [AHEAD], "PackCache.swift": [AHEAD],
    "BerryBlenderHUD.swift": [(" as CTFont\n", ".ctFont\n")],
    "Market.swift": [("style.attributedTitle = AttributedString(\n        (step", "style.attributedTitle = NSAttributedString(\n        string: (step"),
                     ("attributes: AttributeContainer([.font: MartInk.digits(16)]))", "attributes: [.font: MartInk.digits(16)])")],
}
TYPE = re.compile(r"\b(?:class|extension|struct|enum|actor)\s+([A-Z][\w.]*)")


def blank(text):
    """The same text with comments and strings replaced by spaces, so that braces can be counted."""
    out, i, n = list(text), 0, len(text)
    while i < n:
        if text.startswith("//", i):
            j = text.find("\n", i); j = n if j < 0 else j
        elif text.startswith("/*", i):
            j = text.find("*/", i); j = n if j < 0 else j + 2
        elif text.startswith('"""', i):
            j = text.find('"""', i + 3); j = n if j < 0 else j + 3
        elif text[i] == '"':
            j = i + 1
            while j < n and text[j] not in '"\n':
                j += 2 if text[j] == "\\" else 1
            j += 1
        else:
            i += 1; continue
        for k in range(i, min(j, n)):
            if out[k] != "\n": out[k] = " "
        i = j
    return "".join(out)


def owner(code, at):
    """The type whose braces enclose a position."""
    depth, i = 0, at - 1
    while i >= 0:
        if code[i] == "}": depth += 1
        elif code[i] == "{":
            if depth: depth -= 1
            else:
                start = max(code.rfind(c, 0, i) for c in ";{}") + 1
                m = list(TYPE.finditer(code[start:i]))
                if m and not re.search(r"\bfunc\b", code[start + m[-1].end():i]): return m[-1][1]
        i -= 1
    raise SystemExit("no enclosing type for a selector")


def port(text, imports, name=""):
    for old, new in EDITS.get(name, []):
        assert old in text, (name, old); text = text.replace(old, new)
    text = re.sub(r"\.st_([mca]tim)espec\b", r".st_\1", text)
    # Cells are made from their class, which needs an initializer that every subclass is known to have.
    text = text.replace("override init(style: UITableViewCell.CellStyle", "required init(style: UITableViewCell.CellStyle")
    text = re.sub(r"(?m)^(\s*#(?:if|elseif) .*)\bDEBUG\b", r"\1REVERIE_DEBUG", text)
    code = blank(text); edits = []
    for m in re.finditer(r"#selector\(", code):
        depth, j = 1, m.end()
        while depth: depth += {"(": 1, ")": -1}.get(code[j], 0); j += 1
        name = text[m.end():j - 1].strip()
        edits.append((m.start(), j, f"Selector({name if name[0].isupper() else owner(code, m.start()) + '.' + name})"))
    for m in re.finditer(r"@objc(?:\(\w*\))?[ \t]*|@objcMembers[ \t]*|@_implementationOnly[ \t]+", code): edits.append((m.start(), m.end(), ""))
    for m in re.finditer(r"\bos\(iOS\)", code): edits.append((m.start(), m.end(), "canImport(UIKit)"))
    for a, b, new in sorted(edits, reverse=True): text = text[:a] + new + text[b:]
    line = "".join(f"import {i}; " for i in imports)
    # On the first line, to keep the line numbers in compiler messages right.
    return line + text if not text.startswith("#") else line + "\n" + text


def write(path, text):
    path.parent.mkdir(parents=True, exist_ok=True)
    if not path.exists() or path.read_text() != text: path.write_text(text)


def main():
    ios, out, libs, native = (Path(a).resolve() for a in sys.argv[1:5])
    src = out / "Sources"; shutil.rmtree(src, ignore_errors=True)
    for d in sorted((HERE / "Shims").iterdir()):
        for f in sorted(d.glob("*.swift")): write(src / d.name / f.name, f.read_text())
    for name in ("Host", "Check"):
        for f in sorted((HERE / name).glob("*.swift")): write(src / ("Reverie" + name) / f.name, f.read_text())
    libc = ["Darwin"]
    for style in ("MetalCore", "Meadow"):
        for f in sorted((ios / "Rendering" / style).glob("*.swift")): write(src / style / f.name, port(f.read_text(), libc))
    web = libc + ["CartridgeCore", "FoundationNetworking"]
    for name in CONSOLE: write(src / "CartridgeUI" / (Path(name).name + ".swift"), port((ios / "Console" / (name + ".swift")).read_text(), web, Path(name).name + ".swift"))
    for name, mark in CUT.items():
        text = (ios / "Console" / (name + ".swift")).read_text(); assert mark in text, name
        write(src / "CartridgeUI" / (Path(name).name + ".swift"), port(text[:text.index(mark)], web, Path(name).name + ".swift"))
    for f in sorted((HERE / "Console").glob("*.swift")): write(src / "CartridgeUI" / f.name, f.read_text())
    game = ios / "Packages/Emerald"; listed = [n for n in (game / "Sources.txt").read_text().split() if n.endswith(".swift")]
    extra = json.loads((game / "package.json").read_text())["support"] + ["Package.swift"]
    for n in listed + extra:
        f = game / "Sources" / n if (game / "Sources" / n).exists() else game / n
        write(src / "Emerald" / n, port(f.read_text(), libc + ["EmeraldC"], n))
    for f in sorted((HERE / "Game").glob("*.swift")): write(src / "Emerald" / f.name, f.read_text())
    for f in sorted((ios / "Import/GLB").glob("*.swift")): write(src / "ModelImport" / f.name, port(f.read_text(), libc))
    core = ios / "Platform/Core"
    def module(name, *headers, link=""):
        write(src / name / "module.modulemap", f"module {name} [system] {{\n" + "".join(f'  header "{h}"\n' for h in headers) + (f'  link "{link}"\n' if link else "") + "  export *\n}\n")
    module("CReverie", HERE.parent / "native/support.h"); module("RvGPU", HERE.parent / "gpu/include/gpu.h"); module("CPlutoVG", libs / "plutovg/include/plutovg.h", HERE.parent / "native/vector_image.h")
    module("Compression", HERE.parent / "native/compression/compression.h"); module("CartridgeCore", core / "GameCore.h"); module("EmeraldC", game / "Sources/Game.h", game / "Sources/CartridgeText.h")
    module("DracoBridge", ios / "Import/GLB/DracoBridge.h")
    write(src / "zlib/shim.h", "#include <zlib.h>\n"); module("zlib", src / "zlib/shim.h", link="z")
    text = (HERE / "Package.swift").read_text()
    for k, v in {"CORE": core, "EMERALD": game / "Sources", "NATIVE": native}.items(): text = text.replace(f"@{k}@", str(v))
    write(out / "Package.swift", text)
    print(sum(1 for _ in src.rglob("*.swift")), "Swift files in", out)


if __name__ == "__main__": main()
