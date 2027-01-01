#!/usr/bin/env python3
"""Print small previews of test pictures into a build log, as base64 JPEG between markers."""
import base64, io, sys
from pathlib import Path
from PIL import Image

for f in sorted(Path(sys.argv[1]).glob("*.png")):
    i = Image.open(f).convert("RGB"); i.thumbnail((1100, 1100)); b = io.BytesIO(); i.save(b, "JPEG", quality=72)
    t = base64.b64encode(b.getvalue()).decode(); print(f"PREVIEW {f.stem}"); [print("P:" + t[k:k + 4000]) for k in range(0, len(t), 4000)]; print("END")
