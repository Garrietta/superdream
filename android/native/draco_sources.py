#!/usr/bin/env python3
"""Lay out the sources of the glTF mesh decoder in FOLDER/draco, by the iPhone build's own recipe: the same checked
release, the same few files, and the same limits on what a model may ask for. Usage: draco_sources.py FOLDER"""
import shutil, sys
from pathlib import Path
from tempfile import TemporaryDirectory

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "ios/Tools"))
import draco

to = Path(sys.argv[1]).resolve() / "draco"
if not to.exists():
    draco.CACHE.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=draco.CACHE) as temp:
        work = Path(temp); draco.sources(draco.release(work), work); shutil.copytree(work / "draco", to.with_name("draco.part") / "draco", dirs_exist_ok=True)
    to.with_name("draco.part").rename(to)
