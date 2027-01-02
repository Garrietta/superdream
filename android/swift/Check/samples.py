#!/usr/bin/env python3
"""Makes what the import test needs, all of it invented: a blank file the size of a cartridge with a made-up list of
names, and small coloured boxes as models. Usage: samples.py FOLDER"""
import json, struct, sys
from pathlib import Path
import numpy as np

out = Path(sys.argv[1]); (out / "models").mkdir(parents=True, exist_ok=True)
rom = bytearray(1 << 24); rom[3] = 0xEA; rom[0xB2] = 0x96   # The two bytes by which an emulator knows the format
for i in range(412):
    name = "TOY" + chr(65 + i // 26 % 26) + chr(65 + i % 26) + chr(65 + i // 676)
    b = bytes(0xBB + ord(c) - 65 for c in name) + b"\xff"; rom[0x3185C8 + 11 * i:0x3185C8 + 11 * i + len(b)] = b
(out / "blank.gba").write_bytes(rom)


def box(color, size):
    p, n, c, t = [], [], [], []
    for axis in range(3):
        for side in (-1, 1):
            k = len(p); u, v = [a for a in range(3) if a != axis]
            for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                q = [0.0] * 3; q[axis], q[u], q[v] = side, a, b; p.append([q[0] * size[0], (q[1] + 1) * size[1], q[2] * size[2]])
                m = [0.0] * 3; m[axis] = side; n.append(m); c.append([x * (0.6 + 0.13 * (axis + (side > 0))) for x in color] + [1.0])
            order = [0, 1, 2, 0, 2, 3]
            e1, e2 = np.subtract(p[k + 1], p[k]), np.subtract(p[k + 2], p[k])
            if np.dot(np.cross(e1, e2), n[k]) < 0: order = [0, 2, 1, 0, 3, 2]
            t += [k + o for o in order]
    return np.array(p, "<f4"), np.array(n, "<f4"), np.array(c, "<f4"), np.array(t, "<u4")


def glb(name, parts, draco=None, picture=None):
    p, n, c, t = parts; views, body = [], bytearray()
    def view(b):
        while len(body) % 4: body.append(0)
        views.append({"buffer": 0, "byteOffset": len(body), "byteLength": len(b)}); body.extend(b); return len(views) - 1
    at = [{"componentType": 5126, "count": len(p), "type": "VEC3", "min": p.min(0).tolist(), "max": p.max(0).tolist()}, {"componentType": 5126, "count": len(n), "type": "VEC3"}, {"componentType": 5126, "count": len(c), "type": "VEC4"}, {"componentType": 5125, "count": len(t), "type": "SCALAR"}]
    prim = {"attributes": {"POSITION": 0, "NORMAL": 1, "COLOR_0": 2}, "indices": 3, "material": 0}; doc = {"asset": {"version": "2.0"}}
    if draco:
        prim["extensions"] = {"KHR_draco_mesh_compression": {"bufferView": view(draco), "attributes": {"POSITION": 0, "NORMAL": 1}}}; del prim["attributes"]["COLOR_0"]; at[2] = at.pop(3); prim["indices"] = 2
        doc["extensionsUsed"] = doc["extensionsRequired"] = ["KHR_draco_mesh_compression"]
    else:
        for a, b in zip(at, (p, n, c, t)): a["bufferView"] = view(b.tobytes())
    doc |= {"buffers": [{"byteLength": 0}], "bufferViews": views, "accessors": at, "materials": [{"pbrMetallicRoughness": {"baseColorFactor": [1, 0.6, 0.3, 1]}}], "meshes": [{"primitives": [prim]}], "nodes": [{"mesh": 0}], "scenes": [{"nodes": [0]}], "scene": 0}
    if picture:
        mime, image = picture; at.append({"componentType": 5126, "count": len(p), "type": "VEC2", "bufferView": view(np.tile(np.array([[0, 1], [1, 1], [1, 0], [0, 0]], "<f4"), (len(p) // 4, 1)).tobytes())}); prim["attributes"]["TEXCOORD_0"] = len(at) - 1; prim["attributes"].pop("COLOR_0", None)
        doc["images"] = [{"bufferView": view(image), "mimeType": mime}]; doc["textures"] = [{"source": 0} if mime != "image/webp" else {"extensions": {"EXT_texture_webp": {"source": 0}}}]; doc["materials"] = [{"pbrMetallicRoughness": {"baseColorTexture": {"index": 0}}}]
        if mime == "image/webp": doc["extensionsUsed"] = doc["extensionsRequired"] = ["EXT_texture_webp"]
    while len(body) % 4: body.append(0)
    doc["buffers"][0]["byteLength"] = len(body); j = json.dumps(doc).encode(); j += b" " * (-len(j) % 4)
    data = struct.pack("<II", len(j), 0x4E4F534A) + j + struct.pack("<II", len(body), 0x004E4942) + bytes(body)
    (out / "models" / name).write_bytes(struct.pack("<III", 0x46546C67, 2, 12 + len(data)) + data)


glb("027.glb", box((0.9, 0.7, 0.3), (0.3, 0.5, 0.25))); glb("27-shiny.glb", box((0.5, 0.9, 0.4), (0.3, 0.5, 0.25))); glb("mystery.glb", box((0.5, 0.5, 0.9), (0.4, 0.3, 0.4)))
try:
    import io
    from PIL import Image, ImageDraw
    sheet = Image.new("RGB", (64, 64), (230, 60, 60)); d = ImageDraw.Draw(sheet); d.rectangle((32, 0, 63, 31), (60, 200, 90)); d.rectangle((0, 32, 31, 63), (70, 90, 230)); d.rectangle((32, 32, 63, 63), (240, 210, 60))
    for name, kind in (("060.glb", "webp"), ("063.glb", "png")): b = io.BytesIO(); sheet.save(b, kind, **({"quality": 95} if kind == "webp" else {})); glb(name, box((1, 1, 1), (0.4, 0.45, 0.4)), picture=("image/" + kind, b.getvalue()))
except ImportError as e: print("No pictures:", e)
try:
    import DracoPy
    p, n, c, t = box((1, 1, 1), (0.35, 0.4, 0.35)); glb("050.glb", (p, n, c, t), DracoPy.encode(p, t.reshape(-1, 3), normals=n))
except Exception as e: print("No compressed sample:", e)
print(sorted(f.name for f in (out / "models").iterdir()))
