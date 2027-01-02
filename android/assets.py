#!/usr/bin/env python3
"""Gather what the app reads at run time: shaders, fonts and the handheld's photographs.

assets.py IOS SHADERS.BIN OUT [LIBS]

Android and Linux cannot be relied on for HEIC pictures with transparency, so those become PNG. Needs pillow and pillow-heif.
"""
import shutil, sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

HERE = Path(__file__).resolve().parent


def picture(job):
    import numpy as np, pillow_heif
    from PIL import Image
    a, b = job; pillow_heif.register_heif_opener(); p = np.array(Image.open(a))
    if p.ndim == 3 and p.shape[2] == 4: p[p[..., 3] == 0] = 0   # Unseen colors only cost space
    b.parent.mkdir(parents=True, exist_ok=True); Image.fromarray(p).save(b, optimize=True)


def main():
    ios, shaders, out = map(Path, sys.argv[1:4]); out.mkdir(parents=True, exist_ok=True)
    shutil.copy(shaders, out / "shaders.bin"); plain = shaders.with_name("shaders-plain.bin")
    if plain.exists(): shutil.copy(plain, out)
    shutil.copytree(HERE / "fonts", out / "fonts", dirs_exist_ok=True)
    notes = out / "licenses"; notes.mkdir(exist_ok=True); root = ios.resolve().parent
    for f in [root / "LICENSING.md", root / "THIRD_PARTY_NOTICES.md", HERE / "NOTICES.md", root / "notices/draco-Apache-2.0.txt", *sorted((root / "LICENSES").iterdir())]: shutil.copy(f, notes)
    if len(sys.argv) > 4:
        for f in sorted([*Path(sys.argv[4]).glob("*/LICENSE*"), *Path(sys.argv[4]).glob("webp/COPYING")]): shutil.copy(f, notes / f"{f.parent.name}-{f.name}")
    deck = ios / "Console/Hardware/deck"; to = out / "Hardware/deck"; jobs = []
    for f in sorted(deck.rglob("*")):
        t = to / f.relative_to(deck)
        if f.suffix == ".heic": jobs.append((f, t.with_suffix(".png")))
        elif f.is_file(): t.parent.mkdir(parents=True, exist_ok=True); shutil.copy(f, t)
    with ProcessPoolExecutor() as pool: list(pool.map(picture, jobs))
    print(f"{sum(f.stat().st_size for f in out.rglob('*') if f.is_file()) / 1e6:.1f} MB of files for the app")


if __name__ == "__main__": main()
