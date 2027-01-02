#!/usr/bin/env python3
"""Invented people and things for the import test, in the formats that Reverie reads. Usage: people.py FOLDER"""
import io, json, math, struct, sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

out = Path(sys.argv[1]) / "people"; out.mkdir(parents=True, exist_ok=True)
# A figure that faces +Z with its left at +X. Each place: its parent and where it is with the arms held out.
REST = {"hips": (None, (0, .86, 0)), "spine": ("hips", (0, .98, 0)), "chest": ("spine", (0, 1.1, 0)), "neck": ("chest", (0, 1.3, 0)), "head": ("neck", (0, 1.36, .01))}
for s, x in (("l", 1), ("r", -1)):
    REST |= {s + "collar": ("chest", (x * .04, 1.27, 0)), s + "arm": (s + "collar", (x * .15, 1.26, 0)), s + "fore": (s + "arm", (x * .38, 1.26, -.01)), s + "hand": (s + "fore", (x * .60, 1.26, 0)),
             s + "thigh": ("hips", (x * .085, .82, 0)), s + "shin": (s + "thigh", (x * .09, .46, .01)), s + "foot": (s + "shin", (x * .09, .08, -.02)), s + "toe": (s + "foot", (x * .09, .02, .09))}
KEYS = list(REST); SPOT = {"skin": (.125, .125), "shirt": (.375, .125), "trousers": (.625, .125), "shoe": (.875, .125), "hair": (.125, .375), "bag": (.375, .375)}


def picture(colors, face=True):
    """A sheet of plain squares, and a face in the lower half."""
    i = Image.new("RGBA", (256, 256), (255, 0, 255, 255)); d = ImageDraw.Draw(i)
    for k, c in colors.items(): u, v = SPOT[k]; d.rectangle((u * 256 - 32, v * 256 - 32, u * 256 + 31, v * 256 + 31), fill=c)
    d.rectangle((0, 128, 255, 255), fill=colors["skin"])
    if face:
        for x in (96, 160): d.ellipse((x - 11, 176, x + 11, 206), fill=(255, 255, 255, 255)); d.ellipse((x - 7, 180, x + 7, 204), fill=(60, 90, 170, 255)); d.ellipse((x - 3, 186, x + 3, 198), fill=(10, 10, 20, 255))
        d.arc((112, 205, 144, 228), 20, 160, fill=(160, 60, 60, 255), width=4)
    return i


class Shape:
    def __init__(s): s.p, s.n, s.uv, s.w, s.t = [], [], [], [], []
    def grid(s, rows, cols, at, uv, weight, wrap=True):
        base = len(s.p)
        for r in range(rows + 1):
            for c in range(cols + 1): p, n = at(r / rows, c / cols); s.p.append(p); s.n.append(n / (np.linalg.norm(n) or 1)); s.uv.append(uv(r / rows, c / cols, p)); s.w.append(weight(r / rows, p))
        for r in range(rows):
            for c in range(cols): a, b = base + r * (cols + 1) + c, base + (r + 1) * (cols + 1) + c; s.t += [(a, a + 1, b), (a + 1, b + 1, b)]
    def tube(s, a, b, ra, rb, spot, bones, flat=1.0):
        """From a to b. `bones`: the bone before, the bone itself and the bone after."""
        a, b = np.array(a, float), np.array(b, float); d = (b - a) / np.linalg.norm(b - a); u = np.cross(d, (0, 0, 1) if abs(d[2]) < .9 else (1, 0, 0)); u /= np.linalg.norm(u); v = np.cross(d, u)
        def at(r, c): k = 2 * math.pi * c; n = u * math.cos(k) + v * math.sin(k); q = ra + (rb - ra) * r; m = a + (b - a) * r + (u * math.cos(k) + v * math.sin(k) * 1) * q; m[2] = (a + (b - a) * r)[2] + (m[2] - (a + (b - a) * r)[2]) * flat; return m, n
        def weight(r, p): before, me, after = bones; return {before: .5 - r * 3, me: .5 + r * 3} if r < 1 / 6 and before else {after: .5 - (1 - r) * 3, me: .5 + (1 - r) * 3} if r > 5 / 6 and after else {me: 1}
        s.grid(10, 16, at, lambda r, c, p: SPOT[spot], weight)
    def ball(s, m, size, spot, bone, cut=0.0, face=False):
        m, size = np.array(m, float), np.array(size, float)
        def at(r, c): a, k = math.pi * (r * (1 - cut)), 2 * math.pi * c; n = np.array((math.sin(a) * math.sin(k), math.cos(a), math.sin(a) * math.cos(k))); return m + n * size, n / size
        def uv(r, c, p): return ((p - m)[0] / size[0] * .25 + .5, .75 - (p - m)[1] / size[1] * .25) if face and p[2] > m[2] else SPOT[spot]
        s.grid(12, 20, at, uv, lambda r, p: {bone: 1})
    def done(s): return np.array(s.p), np.array(s.n), np.array(s.uv), s.w, np.array(s.t)[:, ::-1]


def person(skirt=False, wide=1.0):
    s, J = Shape(), {k: np.array(v[1], float) for k, v in REST.items()}
    s.tube((0, .80, 0), (0, 1.1, 0), .135 * wide, .125 * wide, "shirt", (None, "spine", "chest"), .75); s.tube((0, 1.08, 0), (0, 1.3, 0), .13 * wide, .07, "shirt", ("spine", "chest", "neck"), .75)
    s.tube((0, 1.28, 0), (0, 1.38, .01), .045, .045, "skin", ("chest", "neck", "head")); s.ball((0, 1.46, .02), (.105, .125, .115), "skin", "head", face=True); s.ball((0, 1.50, -.005), (.125, .12, .13), "hair", "head", .5)
    for l in "lr":
        s.tube(J[l + "arm"], J[l + "fore"], .05, .042, "shirt", ("chest", l + "arm", l + "fore")); s.tube(J[l + "fore"], J[l + "hand"], .042, .03, "skin", (l + "arm", l + "fore", l + "hand")); x = 1 if l == "l" else -1; s.ball(J[l + "hand"] + (x * .05, 0, 0), (.06, .025, .04), "skin", l + "hand")
        s.tube(J[l + "thigh"], J[l + "shin"], .075, .055, "trousers", ("hips", l + "thigh", l + "shin")); s.tube(J[l + "shin"], J[l + "foot"], .055, .04, "trousers", (l + "thigh", l + "shin", l + "foot")); s.ball(J[l + "foot"] + (0, -.035, .05), (.05, .045, .11), "shoe", l + "foot")
    if skirt: s.tube((0, .9, 0), (0, .5, 0), .13, .24, "trousers", (None, "skirt", None), .8)
    return s.done()


def lower(p, n, w, angle, J):
    """Turns the arms down by some degrees, which gives the pose that other tools prefer."""
    p, n, J = p.copy(), n.copy(), {k: np.array(v) for k, v in J.items()}
    for l, x in (("l", 1), ("r", -1)):
        a = -x * math.radians(angle); m = np.array([[math.cos(a), -math.sin(a), 0], [math.sin(a), math.cos(a), 0], [0, 0, 1]]); c = J[l + "arm"].copy()
        for i, q in enumerate(w): k = sum(q.get(l + b, 0) for b in ("arm", "fore", "hand")); p[i] = p[i] * (1 - k) + (m @ (p[i] - c) + c) * k; n[i] = n[i] * (1 - k) + m @ n[i] * k
        for b in ("fore", "hand"): J[l + b] = m @ (J[l + b] - c) + c
    return p, n, J


WARM = {"skin": (236, 190, 150, 255), "shirt": (200, 60, 50, 255), "trousers": (60, 70, 100, 255), "shoe": (70, 190, 110, 255), "hair": (80, 50, 40, 255), "bag": (200, 170, 40, 255)}
COOL = WARM | {"shirt": (240, 230, 190, 255), "trousers": (90, 130, 80, 255), "hair": (40, 40, 60, 255)}; PINK = WARM | {"shirt": (250, 240, 245, 255), "trousers": (240, 160, 180, 255), "hair": (230, 110, 140, 255)}
JOINTS = {k: np.array(v[1], float) for k, v in REST.items()}


def pmx(folder):
    """As MikuMikuDance has it: looking to -Z, Japanese names, and extra bones at the legs that carry the skin."""
    folder.mkdir(exist_ok=True); (folder / "tex").mkdir(exist_ok=True); picture(WARM).save(folder / "tex/体.png"); shine = Image.new("RGBA", (16, 16), (255, 255, 255, 0)); shine.save(folder / "tex/shine.png")
    p, n, uv, w, t = person(); p, n, J = lower(p, n, w, 38, JOINTS); k = 20 / 1.62; flip = np.array((1, 1, -1)); names = {"hips": "下半身", "spine": "上半身", "chest": "上半身2", "neck": "首", "head": "頭"}
    for s, a in (("l", "左"), ("r", "右")): names |= {s + b: a + c for b, c in (("collar", "肩"), ("arm", "腕"), ("fore", "ひじ"), ("hand", "手首"), ("thigh", "足"), ("shin", "ひざ"), ("foot", "足首"), ("toe", "つま先"))}
    order = [("全ての親", -1, (0, 0, 0)), ("センター", 0, (0, .8, 0))]; at = {}
    for b in KEYS: at[b] = len(order); order.append((names[b], at[REST[b][0]] if REST[b][0] not in (None, "hips") or b in ("lthigh", "rthigh") else 1, J[b]))
    for l, a in (("l", "左"), ("r", "右")):
        up = at["hips"]
        for b, c in (("thigh", "足D"), ("shin", "ひざD"), ("foot", "足首D")): order.append((a + c, up, J[l + b])); up = at[l + b] = len(order) - 1
        order.append((a + "足ＩＫ", 0, J[l + "foot"]))
    def text(s): b = s.encode("utf-16le"); return struct.pack("<i", len(b)) + b
    d = bytearray(b"PMX " + struct.pack("<f", 2.0) + bytes([8, 0, 0, 4, 1, 1, 2, 1, 1]) + text("試験") + text("test") + text("") + text("")); m = len(p); q = 4
    d += struct.pack("<i", m + q)
    for i in range(m):
        d += struct.pack("<8f", *(p[i] * k * flip), *(n[i] * flip), *uv[i]); b = sorted(w[i].items(), key=lambda a: -a[1])[:2]
        d += bytes([0]) + struct.pack("<h", at[b[0][0]]) if len(b) < 2 else bytes([1]) + struct.pack("<hhf", at[b[0][0]], at[b[1][0]], b[0][1]); d += struct.pack("<f", 1)
    for x, y in ((-.08, 1.4), (.08, 1.4), (.08, 1.5), (-.08, 1.5)): d += struct.pack("<8f", *(np.array((x, y, .16)) * k * flip), 0, 0, -1, .5, .5) + bytes([0]) + struct.pack("<hf", at["head"], 1)
    faces = [int(i) for i in t.reshape(-1)] + [m, m + 1, m + 2, m, m + 2, m + 3]; d += struct.pack("<i", len(faces)) + struct.pack(f"<{len(faces)}I", *faces)
    d += struct.pack("<i", 2) + text("tex\\体.png") + text("tex\\shine.png") + struct.pack("<i", 2)
    for name, tex, count in (("体", 0, len(faces) - 6), ("光", 1, 6)): d += text(name) + text("") + struct.pack("<4f3ff3f", 1, 1, 1, 1, 0, 0, 0, 5, .5, .5, .5) + bytes([1]) + struct.pack("<5f", 0, 0, 0, 1, 1) + struct.pack("<bb", tex, -1) + bytes([0, 1, 0]) + text("") + struct.pack("<i", count)
    d += struct.pack("<i", len(order))
    for name, up, q in order: d += text(name) + text("") + struct.pack("<3f", *(np.array(q) * k * flip)) + struct.pack("<hiH", up, 0, 0x1a | (0x20 if "ＩＫ" in name else 0)) + struct.pack("<3f", 0, 0, 0) + (struct.pack("<hifi", 0, 1, .1, 1) + struct.pack("<hb", 0, 0) if "ＩＫ" in name else b"")
    d += struct.pack("<iiii", 0, 0, 0, 0); (folder / "test.pmx").write_bytes(d)


def smd(folder):
    """As taken from handheld games: Z points up, arms out, and one half of the face painted and mirrored."""
    folder.mkdir(exist_ok=True); sheet = picture(COOL); half = Image.new("RGBA", (128, 256)); half.paste(sheet.crop((128, 0, 256, 256)))
    for name, (u, v) in SPOT.items(): ImageDraw.Draw(half).rectangle(((u * 128) - 16, v * 256 - 32, u * 128 + 15, v * 256 + 31), fill=COOL[name])
    b = np.array(half)[::-1, :, [2, 1, 0, 3]]; (folder / "Body_Tex.tga").write_bytes(struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, 128, 256, 32, 8) + b.tobytes())
    p, n, uv, w, t = person(wide=1.1); turn = np.array([[1, 0, 0], [0, 0, -1], [0, 1, 0]]); names = {"hips": "Hips", "spine": "Spine1", "chest": "Spine2", "neck": "Neck", "head": "Head"}
    for s, a in (("l", "L"), ("r", "R")): names |= {s + b: a + c for b, c in (("collar", "Shoulder"), ("arm", "Arm"), ("fore", "ForeArm"), ("hand", "Hand"), ("thigh", "Thigh"), ("shin", "Leg"), ("foot", "Foot"), ("toe", "Toe"))}
    o = ["version 1", "nodes", '0 "Waist" -1'] + [f'{i + 1} "{names[b]}" {KEYS.index(REST[b][0]) + 1 if REST[b][0] else 0}' for i, b in enumerate(KEYS)] + ["end", "skeleton", "time 0"]; J = {k: turn @ v * 100 for k, v in JOINTS.items()}
    o.append("0 " + " ".join(f"{x:.5f}" for x in J["hips"]) + " 0 0 0"); o += [f"{i + 1} " + " ".join(f"{x:.5f}" for x in J[b] - (J[REST[b][0]] if REST[b][0] else J["hips"])) + " 0 0 0" for i, b in enumerate(KEYS)] + ["end", "triangles"]
    for f in t:
        o.append("Body_Tex.png")
        for i in f:
            u, v = uv[i]; head = v >= .5; u = (u - .5) * 2 if head else u   # Goes below zero on one side: mirrored
            links = [(KEYS.index(b) + 1, a) for b, a in w[i].items() if a > 0]; o.append("0 " + " ".join(f"{x:.5f}" for x in [*(turn @ p[i] * 100), *(turn @ n[i]), u, 1 - v]) + f" {len(links)} " + " ".join(f"{b} {a:.5f}" for b, a in links))
    (folder / "model.smd").write_text("\n".join(o + ["end", ""]))


def glb(path, rig, colors, skirt=False, angle=45):
    p, n, uv, w, t = person(skirt); J = JOINTS | {"skirt": np.array((0, .88, 0))}; p, n, J = lower(p, n, w, angle, J); body, views, at = bytearray(), [], []
    def put(a, kind, **more):
        b = a.tobytes(); views.append({"buffer": 0, "byteOffset": len(body), "byteLength": len(b)}); body.extend(b + b"\0" * (-len(b) % 4))
        if kind: at.append({"bufferView": len(views) - 1, "componentType": {"<f4": 5126, "<u2": 5123, "<u4": 5125}[a.dtype.str], "count": len(a), "type": kind, **more}); return len(at) - 1
        return len(views) - 1
    prim = {"attributes": {"POSITION": put(p.astype("<f4"), "VEC3", min=p.min(0).tolist(), max=p.max(0).tolist()), "NORMAL": put(n.astype("<f4"), "VEC3"), "TEXCOORD_0": put(uv.astype("<f4"), "VEC2")}, "indices": put(t.reshape(-1).astype("<u4"), "SCALAR"), "material": 0}
    b = io.BytesIO(); picture(colors).save(b, "png"); doc = {"asset": {"version": "2.0"}, "images": [{"bufferView": put(np.frombuffer(b.getvalue(), "u1"), None), "mimeType": "image/png"}], "textures": [{"source": 0}], "materials": [{"pbrMetallicRoughness": {"baseColorTexture": {"index": 0}}}], "nodes": [{"mesh": 0}], "scenes": [{"nodes": [0]}], "scene": 0}
    if rig:
        names = {"hips": "J_Bip_C_Hips", "spine": "J_Bip_C_Spine", "chest": "J_Bip_C_UpperChest", "neck": "J_Bip_C_Neck", "head": "J_Bip_C_Head", "skirt": "J_Sec_Skirt_01"}
        for s, a in (("l", "L"), ("r", "R")): names |= {s + x: f"J_Bip_{a}_{c}" for x, c in (("collar", "Shoulder"), ("arm", "UpperArm"), ("fore", "LowerArm"), ("hand", "Hand"), ("thigh", "UpperLeg"), ("shin", "LowerLeg"), ("foot", "Foot"), ("toe", "ToeBase"))}
        keys = KEYS + ["skirt"]; up = {k: REST[k][0] for k in KEYS} | {"skirt": "hips"}; ids, ws = np.zeros((len(p), 4), "<u2"), np.zeros((len(p), 4), "<f4")
        for i, q in enumerate(w):
            for c, (k, v) in enumerate([x for x in q.items() if x[1] > 0][:4]): ids[i, c], ws[i, c] = keys.index(k), v
        back = np.stack([np.eye(4)] * len(keys)).astype("<f4"); back[:, 3, :3] = [-J[k] for k in keys]; prim["attributes"] |= {"JOINTS_0": put(ids, "VEC4"), "WEIGHTS_0": put(ws, "VEC4")}
        doc["skins"] = [{"joints": list(range(1, len(keys) + 1)), "inverseBindMatrices": put(back.reshape(-1, 16), "MAT4")}]; doc["nodes"][0]["skin"] = 0; doc["scenes"][0]["nodes"].append(1)
        for k in keys: kids = [keys.index(c) + 1 for c in keys if up[c] == k]; doc["nodes"].append({"name": names[k], "translation": (J[k] - (J[up[k]] if up[k] else 0)).tolist(), **({"children": kids} if kids else {})})
    doc |= {"meshes": [{"primitives": [prim]}], "bufferViews": views, "accessors": at, "buffers": [{"byteLength": len(body)}]}; j = json.dumps(doc).encode(); j += b" " * (-len(j) % 4)
    path.write_bytes(struct.pack("<III", 0x46546C67, 2, 28 + len(j) + len(body)) + struct.pack("<II", len(j), 0x4E4F534A) + j + struct.pack("<II", len(body), 0x004E4942) + bytes(body))


def ball(folder):
    """A closed ball that lies on its side in the file, as OBJ with its paint in a second file."""
    folder.mkdir(exist_ok=True); rows, cols = 24, 48; o = ["mtllib ball.mtl"]; faces = {"Upper": [], "Lower": [], "Band": [], "Button": []}; turn = np.array([[0, 0, 1], [1, 0, 0], [0, 1, 0]]); k = 0
    def patch(name, at, rows, cols):
        nonlocal k
        for r in range(rows + 1):
            for c in range(cols + 1): p = turn @ np.array(at(r / rows, c / cols)) * 7 + (3, -2, 5); o.append("v " + " ".join(f"{x:.5f}" for x in p))
        for r in range(rows):
            for c in range(cols): a = k + r * (cols + 1) + c + 1; b = a + cols + 1; faces[name].append(f"f {a} {a + 1} {b + 1} {b}")
        k += (rows + 1) * (cols + 1)
    def zone(a, b, size=1.0): return lambda r, c: (size * math.sin(a + (b - a) * r) * math.sin(2 * math.pi * c), size * math.cos(a + (b - a) * r), size * math.sin(a + (b - a) * r) * math.cos(2 * math.pi * c))
    h = math.pi / 2; patch("Upper", zone(0, h - .08), rows // 2, cols); patch("Band", zone(h - .08, h + .08, .985), 3, cols); patch("Lower", zone(h + .08, math.pi), rows // 2, cols)
    patch("Button", lambda r, c: (.16 * r * math.cos(2 * math.pi * c), .16 * r * math.sin(2 * math.pi * c), 1.03 - .05 * r * r), 4, 20)
    for name, l in faces.items(): o += ["usemtl " + name] + l
    (folder / "ball.obj").write_text("\n".join(o) + "\n"); (folder / "ball.mtl").write_text("newmtl Upper\nKd 0.05 0.62 0.60\nnewmtl Lower\nKd 0.95 0.95 0.95\nnewmtl Band\nKd 0.06 0.06 0.08\nnewmtl Button\nKd 0.97 0.97 0.97\n")


def berry(folder):
    """As glTF, with the numbers and the picture in files beside it."""
    (folder / "textures").mkdir(parents=True, exist_ok=True); Image.fromarray(np.dstack([np.tile(np.linspace(a, b, 64)[:, None], (1, 64)) for a, b in ((60, 40), (110, 70), (230, 190))]).astype("u1")).save(folder / "textures/skin 1.png")
    s = Shape(); s.ball((0, .5, 0), (.5, .45, .5), "skin", "x"); p, n, uv, _, t = s.done(); uv = np.stack([uv[:, 0], 1 - p[:, 1]], 1); blobs = [p.astype("<f4"), n.astype("<f4"), uv.astype("<f4"), t.reshape(-1).astype("<u4")]; at, views = 0, []
    for b in blobs: views.append({"buffer": 0, "byteOffset": at, "byteLength": b.nbytes}); at += b.nbytes
    (folder / "scene.bin").write_bytes(b"".join(b.tobytes() for b in blobs)); doc = {"asset": {"version": "2.0"}, "buffers": [{"uri": "scene.bin", "byteLength": at}], "bufferViews": views, "images": [{"uri": "textures/skin%201.png"}], "textures": [{"source": 0}],
        "materials": [{"extensions": {"KHR_materials_pbrSpecularGlossiness": {"diffuseFactor": [1, 1, 1, 1], "diffuseTexture": {"index": 0}}}}], "extensionsUsed": ["KHR_materials_pbrSpecularGlossiness"], "nodes": [{"mesh": 0}], "scenes": [{"nodes": [0]}], "scene": 0,
        "accessors": [{"bufferView": 0, "componentType": 5126, "count": len(p), "type": "VEC3", "min": p.min(0).tolist(), "max": p.max(0).tolist()}, {"bufferView": 1, "componentType": 5126, "count": len(p), "type": "VEC3"}, {"bufferView": 2, "componentType": 5126, "count": len(p), "type": "VEC2"}, {"bufferView": 3, "componentType": 5125, "count": t.size, "type": "SCALAR"}],
        "meshes": [{"primitives": [{"attributes": {"POSITION": 0, "NORMAL": 1, "TEXCOORD_0": 2}, "indices": 3, "material": 0}]}]}
    (folder / "scene.gltf").write_text(json.dumps(doc))


pmx(out / "Brendan"); smd(out / "Bug Catcher"); glb(out / "nurse.glb", True, PINK, True); glb(out / "Professor Birch.glb", False, COOL, angle=10); ball(out / "Poke Ball"); berry(out / "Oran Berry")
print(sorted(str(f.relative_to(out)) for f in out.rglob("*") if f.is_file()))
