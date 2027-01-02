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


def glb(name, parts, draco=None, picture=None, bones=None):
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
    if bones:   # (name, parent, place) for each, and the bone of each corner
        rows, owner = bones; n = len(p); weights = np.zeros((n, 4), "<f4"); weights[:, 0] = 1; ids = np.zeros((n, 4), "<u2"); ids[:, 0] = owner
        back = np.stack([np.eye(4) for _ in rows]).astype("<f4"); back[:, 3, :3] = [[-x for x in q] for _, _, q in rows]
        for a in ({"componentType": 5123, "count": n, "type": "VEC4", "bufferView": view(ids.tobytes())}, {"componentType": 5126, "count": n, "type": "VEC4", "bufferView": view(weights.tobytes())}, {"componentType": 5126, "count": len(rows), "type": "MAT4", "bufferView": view(back.tobytes())}): at.append(a)
        prim["attributes"] |= {"JOINTS_0": len(at) - 3, "WEIGHTS_0": len(at) - 2}; doc["skins"] = [{"joints": list(range(1, len(rows) + 1)), "inverseBindMatrices": len(at) - 1}]; doc["nodes"][0]["skin"] = 0
        for i, (name_, parent, q) in enumerate(rows): doc["nodes"].append({"name": name_, "translation": [float(a - b) for a, b in zip(q, rows[parent][2] if parent >= 0 else (0, 0, 0))], **({"children": [k + 1 for k, r in enumerate(rows) if r[1] == i]} if any(r[1] == i for r in rows) else {})})
        doc["scenes"][0]["nodes"] += [i + 1 for i, r in enumerate(rows) if r[1] < 0]
    while len(body) % 4: body.append(0)
    doc["buffers"][0]["byteLength"] = len(body); j = json.dumps(doc).encode(); j += b" " * (-len(j) % 4)
    data = struct.pack("<II", len(j), 0x4E4F534A) + j + struct.pack("<II", len(body), 0x004E4942) + bytes(body)
    (out / "models" / name).write_bytes(struct.pack("<III", 0x46546C67, 2, 12 + len(data)) + data)


glb("027.glb", box((0.9, 0.7, 0.3), (0.3, 0.5, 0.25))); glb("27-shiny.glb", box((0.5, 0.9, 0.4), (0.3, 0.5, 0.25))); glb("mystery.glb", box((0.5, 0.5, 0.9), (0.4, 0.3, 0.4)))
# A figure of boxes with arms held out, and with bones named as modelling tools do.
bones = [("001 Waist", -1, (0, .5, 0)), ("002 Spine1", 0, (0, .6, 0)), ("003 Head", 1, (0, 1.05, 0)), ("004 Hips", 0, (0, .5, 0))]; limbs = [((0, .75, 0), (.18, .22, .12), 1), ((0, 1.2, 0), (.17, .15, .15), 2)]
for side, s in (("L", 1), ("R", -1)):
    k = len(bones); bones += [(f"01{k} {side}Arm", 1, (s * .2, .9, 0)), (f"01{k} {side}ForeArm", k, (s * .45, .9, 0)), (f"01{k} {side}Hand", k + 1, (s * .7, .9, 0)), (f"02{k} {side}Thigh", 3, (s * .1, .5, 0)), (f"02{k} {side}Leg", k + 3, (s * .1, .28, 0)), (f"02{k} {side}Foot", k + 4, (s * .1, .06, 0))]
    limbs += [((s * .32, .9, 0), (.12, .05, .05), k), ((s * .57, .9, 0), (.12, .05, .05), k + 1), ((s * .76, .9, 0), (.06, .06, .06), k + 2), ((s * .1, .39, 0), (.07, .11, .07), k + 3), ((s * .1, .17, 0), (.06, .11, .06), k + 4), ((s * .1, .04, .04), (.07, .04, .12), k + 5)]
pieces, owner, count = [[], [], [], []], [], 0
for at_, size, bone in limbs:
    p, n, c, t = box((0.4, 0.6, 0.9) if bone > 3 else (0.9, 0.5, 0.4), size); p = p + np.array(at_, "<f4") - np.array([0, size[1], 0], "<f4"); owner += [bone] * len(p)
    for l, a in zip(pieces, (p, n, c, t + count)): l.append(a)
    count += len(p)
glb("094.glb", tuple(np.concatenate(a).astype(k) for a, k in zip(pieces, ("<f4", "<f4", "<f4", "<u4"))), bones=(bones, owner))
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
