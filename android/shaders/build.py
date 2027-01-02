#!/usr/bin/env python3
"""build.py IOS_DIR OUT_DIR [filter]. Converts, compiles, validates and indexes every shader."""
import json, os, re, subprocess, sys
from concurrent.futures import ProcessPoolExecutor
here = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, here)
import msl2slang as M

# Without what Adreno needs, in the older package format: what the app falls back to if a driver crashes on the rest.
PLAIN = bool(os.environ.get("RV_PLAIN"))

RES = {"tex2": "Texture2D<float4>", "tex2a": "Texture2DArray<float4>", "tex3": "Texture3D<float4>", "dep2": "Texture2D<float>", "rwtex2": "RWTexture2D<float4>",
       "rwtex2a": "RWTexture2DArray<float4>", "rwtex3": "RWTexture3D<float4>", "rotex2a": "Texture2DArray<float4>", "rotex2": "Texture2D<float4>", "rodep2": "Texture2D<float>"}

def preprocess(ios, files, out):
    stub = os.path.join(out, "stub"); os.makedirs(stub, exist_ok=True)
    for n in ("metal_stdlib", "simd/simd.h", "metal_atomic"):
        p = os.path.join(stub, n); os.makedirs(os.path.dirname(p), exist_ok=True); open(p, "w").close()
    dirs = sorted({os.path.dirname(os.path.join(r, f)) for d in ("Packages/Emerald", "Rendering", "Console/Library", "Platform/Core") for r, _, fs in os.walk(os.path.join(ios, d)) for f in fs if f.endswith((".h", ".metal"))})
    unit = os.path.join(out, f"unit{os.getpid()}.cc")
    open(unit, "w").write("".join(f'#include "{f}"\n' for f in files))
    r = subprocess.run(["clang", "-E", "-x", "c++", "-nostdinc", "-D__METAL_VERSION__=320", "-D__METAL__", "-DMETAL_FUNC=inline", "-I", stub] + sum((["-I", d] for d in dirs), []) + [unit], capture_output=True, text=True)
    if r.returncode: sys.exit(r.stderr)
    parts, cur = [], None
    for line in r.stdout.splitlines():
        m = re.match(r'# \d+ "([^"]*)"', line)
        if m: cur = m[1]; continue
        if line.startswith("#"): continue
        if not parts or parts[-1][0] != cur: parts.append((cur, []))
        parts[-1][1].append(line)
    parts = [[f, re.sub(r'__attribute__\(\([\w, ()]*?\)\)', '', re.sub(r"\bmetal::", "", "\n".join(l)))] for f, l in parts]
    # Two structures are called Frame. Tell the shared one apart by name as well as by namespace.
    for p in parts:
        if p[0] and "/Rendering/Meadow/" in p[0]: p[1] = re.sub(r"\bFrame\b", "MeadowFrame", p[1])
        else: p[1] = re.sub(r"\bmeadow::Frame\b", "meadow::MeadowFrame", p[1])
    for f in {p[0] for p in parts if os.path.basename(p[0] or '') in PATCHES}:
        mine = [p for p in parts if p[0] == f]; mine[0][1] = patched(f, '\n'.join(p[1] for p in mine))
        for p in mine[1:]: p[1] = ''
    if len(files) > 1: separate(parts, files)
    return "\n".join(t for _, t in parts)

def declared(text):
    u = M.Unit.__new__(M.Unit); u.__init__(text, "", False); names, protos, statics = set(), set(), set()
    def walk(a, b):
        for kind, i, j, e in u.items(a, b):
            t = u.toks[(j if kind == "template" else i):e]
            if kind == "namespace": walk(j + 1, e - 1)
            elif kind in ("function", "template"):
                h = u.header(t); (protos if h["body"] and h["body"][0] == ";" else names).add(h["name"])
                if "static" in h["ret"]: statics.add(h["name"])
            elif kind == "const":
                f, _ = M.strip_attrs(t); f = f[:-1]
                for p in M.split(f):
                    k = next((n for n, x in enumerate(p) if x in ("=", "[")), len(p)); names.add(str(p[k - 1]))
            elif kind == "sampler": names.add(str(t[list(t).index("(") - 1]))
            elif kind in ("struct",) and "{" in t: names.add(str(t[1]))
            elif kind == "enum" and "{" in t:
                k = t.index("{"); names.update(str(x[0]) for x in M.split(t[k + 1:M.match(t, k)]) if x)
                if t[1] not in ("{", ":"): names.add(str(t[1]))
    walk(0, len(u.toks)); return names, protos, statics
def separate(parts, files):
    own = {f: "\n".join(t for g, t in parts if g == f) for f in files}
    info = {f: declared(t) for f, t in own.items()}
    public = set().union(*(declared(t)[1] for g, t in parts if g not in files and t.strip()))
    shared = set().union(*(declared(t)[0] for g, t in parts if g not in files and t.strip()))
    for f in files:
        others = set().union(shared, *(info[g][0] for g in files if g != f))
        clash = (info[f][0] & others) - (public - info[f][2])
        if not clash: continue
        pat = re.compile(r"(?<![.\w])(?<!->)(?<!::)(" + "|".join(map(re.escape, sorted(clash))) + r")\b"); tag = "_" + re.sub(r"\W", "", os.path.basename(f)[:-6])
        for p in parts:
            if p[0] == f: p[1] = pat.sub(lambda m: m[1] + tag, p[1])

CACHE = {}
def symbols(ios, metal, out):
    """(declared only, defined, called) function names of one file with its headers, and its entries."""
    if metal in CACHE: return CACHE[metal]
    text = preprocess(ios, [metal], out); u = M.Unit.__new__(M.Unit)
    M.Unit.__init__(u, text, metal, False)
    protos, defs = set(), set()
    def walk(a, b):
        for kind, i, j, e in u.items(a, b):
            if kind == "namespace": walk(j + 1, e - 1)
            elif kind in ("function", "template"):
                t = u.toks[(j or i):e]; h = u.header(t)
                (protos if h["body"] and h["body"][0] == ";" else defs).add(h["name"])
    walk(0, len(u.toks))
    count = {}
    for i, x in enumerate(u.toks[:-1]):
        if u.toks[i + 1] == "(": count[str(x)] = count.get(str(x), 0) + 1
    entries = [str(u.toks[k]) for k in range(len(u.toks)) if u.toks[k + 1:k + 2] == ["("] and k > 1 and any(q in ("vertex", "fragment", "kernel") for q in u.toks[max(0, k - 4):k])]
    CACHE[metal] = dict(missing={p for p in protos - defs if count.get(p, 0) > 1}, defs=defs, entries=set(entries))
    return CACHE[metal]
def closure(ios, metal, files, out):
    need, have = [], {metal}
    queue = [metal]
    while queue:
        for name in sorted(symbols(ios, queue.pop(0), out)["missing"]):
            hit = next((f for f in files if f not in have and name in symbols(ios, f, out)["defs"] and name not in symbols(ios, f, out)["missing"]), None)
            if any(name in symbols(ios, f, out)["defs"] for f in have): continue
            if not hit: raise ValueError(f"{os.path.basename(metal)}: nobody defines {name}")
            have.add(hit); need.insert(0, hit); queue.append(hit)
    return need

# Exact replacements for the few things Vulkan does differently. A changed original stops the build.
PATCHES = json.load(open(os.path.join(here, "patches.json")))
def patched(metal, text):
    for p in PATCHES.get(os.path.basename(metal or ""), []):
        if PLAIN and p.get("adreno"): continue
        a, b = (re.sub(r"\s+", r"", x) for x in (p["find"], ""))
        pat = r"\s*".join(re.escape(c) for c in a)
        text, n = re.subn(pat, lambda m: p["use"], text)
        if n != 1: raise ValueError(f"patch matched {n} times: {p['why']}")
    return text

def generate(ios, metal, support, out):
    """One Slang file for a .metal file plus the files that define what it calls."""
    text = preprocess(ios, support + [metal], out)
    unit = M.Unit(text, os.path.basename(metal))
    own = symbols(ios, metal, out)["entries"]
    entries = [e for e in unit.entries if e["name"] in own]
    # Which structs live in buffers, which between stages
    buffers, varyings = set(), set()
    def base(t):
        n = str(t[-1] if isinstance(t, (list, tuple)) else t)
        while n in unit.alias: n = str(unit.alias[n])
        return n
    def add(n):
        n = base(n)
        if n in unit.structs and n not in buffers:
            buffers.add(n)
            for f in unit.structs[n]: add(f["type"])
    for e in unit.entries:
        for p in e["params"]:
            at = " ".join(p.attrs)
            if p.kind in ("cref", "ptr"): add(p.type)
            if "stage_in" in at: varyings.add(base(p.type))
        r = base(e["ret"].split("::"))
        if r in unit.structs: varyings.add(r)
    both = buffers & varyings
    if both: raise ValueError(f"{metal}: in buffers and between stages: {both}")
    body = re.sub(r"@FIELDS:(\w+)@", lambda m: unit.fields(m[1], buffers, varyings), unit.out)
    layouts = {n: dict(size=unit.struct_layout(n)[0], fields=offsets(unit, n)) for n in buffers}
    return unit, entries, body, layouts

def offsets(unit, n):
    off, res = 0, {}
    for f in unit.structs[n]:
        size, a = unit.layout(f["type"]); c = 1
        for d in f["dims"]: c *= unit.const_int(d)
        off = (off + a - 1) // a * a; res[str(M.KEYWORDS.get(f["name"], f["name"]))] = off; off += size * c
    return res

# Metal gives the group size when it dispatches. Vulkan needs it in the shader. Every kernel reads only its
# position in the grid, so any size works and these repeat the sizes in the Swift code.
GROUP = {"grovePigments": [16, 16, 1], "flightWeather": [8, 8, 4], "flightSites": [32, 1, 1], "flightContour": [32, 4, 1], "surfSheet": [8, 8, 1],
         "windStep": [16, 16, 1], "stillCoverage": [32, 1, 1], "atmosphereFlow": [8, 4, 4], "legendSheet": [8, 8, 1], "legendSmoke": [4, 4, 4]}
def res(ty):
    return 'Texture2D<int4>' if ty == 'tex2_short' else RES[ty.rsplit('_', 1)[0]]
def wrapper(unit, e, groups):
    stage = {"vertex": "vertex", "fragment": "fragment", "kernel": "compute"}[e["stage"]]
    bufs, texs, sig, args, decls, pre = [], [], [], [], [], []
    slots = []
    for p in e["params"]:
        m = re.search(r"buffer\((\d+)\)", " ".join(p.attrs))
        if m: slots.append(int(m[1]))
    frag = stage == "fragment"
    place = {s: (31 - i if frag else i) for i, s in enumerate(sorted(slots))}
    for p in e["params"]:
        at = " ".join(p.attrs); ty = unit.type(p.type, p)
        b, t = re.search(r"buffer\((\d+)\)", at), re.search(r"texture\((\d+)\)", at)
        rs = unit.structs.get(str(p.type[-1]))
        if p.kind == "value" and rs and any("texture(" in " ".join(f["attrs"]) for f in rs):
            pre.append(f"  {ty} g{len(args)};"); g0 = f"g{len(args)}"; args.append(g0)
            for f in rs:
                n = int(re.search(r"texture\((\d+)\)", " ".join(f["attrs"]))[1]); fty = unit.type(f["type"]); kind = fty.rsplit("_", 1)[0]; g = f"{e['name']}_t{n}"
                decls.append(f"[[vk::binding({n + (32 if frag else 0)}, 0)]] {res(fty)} {g};"); pre.append(f"  {g0}.{unit.name(f['name'])}.t = {g};"); texs.append([n, kind])
        elif b:
            n = int(b[1]); bufs.append([n, 8 * place[n]])
            addr = f"(({ty}*)pc.a[{place[n]}])"
            args.append(addr if p.kind in ("cref", "ptr") else f"*{addr}")
        elif t:
            n = int(t[1]); kind = ty.rsplit("_", 1)[0]; g = f"{e['name']}_t{n}"
            fmt = '[[vk::image_format("unknown")]] ' if False else ""
            decls.append(f"[[vk::binding({n + (32 if frag else 0)}, 0)]] {fmt}{RES[kind]} {g};"); pre.append(f"  {ty} w{n}; w{n}.t = {g};"); args.append(f"w{n}")
            texs.append([n, kind])
        elif at == "fetch":
            g = f"{e['name']}_old"; decls.append(f"[[vk::binding(48, 0)]] [[vk::input_attachment_index(0)]] SubpassInput<float4> {g};"); args.append(f"{ty}({g}.SubpassLoad())"); texs.append([48, "fetch"])
        elif "stage_in" in at: sig.append(f"{ty} stage"); args.append("stage")
        elif "vertex_id" in at: sig.append("uint vid : SV_VulkanVertexID"); args.append(f"{ty}(vid)")
        elif "instance_id" in at: sig.append("uint iid : SV_VulkanInstanceID"); args.append(f"{ty}(iid)")
        elif "front_facing" in at: sig.append("bool front : SV_IsFrontFace"); args.append("front")
        elif "position" in at and frag: sig.append("float4 at : SV_Position"); args.append(f"{ty}(at)")
        elif "thread_position_in_grid" in at: sig.append("uint3 gid : SV_DispatchThreadID"); args.append({"uint": "gid.x", "uint2": "gid.xy", "uint3": "gid", "uint16_t2": "uint16_t2(gid.xy)", "uint16_t": "uint16_t(gid.x)", "uint16_t3": "uint16_t3(gid)"}[ty])
        elif "threads_per_grid" in at: args.append({"uint": "pc.grid.x", "uint2": "pc.grid.xy", "uint3": "pc.grid"}[ty])
        elif "threadgroup_position_in_grid" in at: sig.append("uint3 tgp : SV_GroupID"); args.append({"uint": "tgp.x", "uint2": "tgp.xy", "uint3": "tgp"}[ty])
        elif "thread_index_in_threadgroup" in at: sig.append("uint tix : SV_GroupIndex"); args.append(f"{ty}(tix)")
        else: raise ValueError(f"{e['name']}: {p.name} {p.attrs}")
    ret, name = e["ret"], "e_" + e["name"]
    call = f"{unit.name(e['name'])}({', '.join(args)})"
    head = f'[shader("{stage}")]\n'
    if stage == "compute":
        g = groups.get(e["name"], [8, 8, 1]); head += f"[numthreads({','.join(map(str, g))})]\n"
        if not any("gid" in x for x in sig): sig.append("uint3 gid : SV_DispatchThreadID")
        code = f"{head}void {name}({', '.join(sig)}) {{\n  if (any(gid >= pc.grid)) return;\n" + "\n".join(pre) + f"\n  {call};\n}}"
    elif ret == "void": code = f"{head}void {name}({', '.join(sig)}) {{\n" + "\n".join(pre) + f"\n  {call};\n}}"
    elif ret in ("half", "float") and frag: code = f"{head}float4 {name}({', '.join(sig)}) : SV_Target0 {{\n" + "\n".join(pre) + f"\n  return float4({call}, 0, 0, 1);\n}}"
    elif ret in ("half4", "float4"): code = f"{head}float4 {name}({', '.join(sig)}) : {'SV_Target0' if frag else 'SV_Position'} {{\n" + "\n".join(pre) + f"\n  return float4({call});\n}}"
    else: code = f"{head}{ret} {name}({', '.join(sig)}) {{\n" + "\n".join(pre) + f"\n  return {call};\n}}"
    return "\n".join(decls) + "\n" + code, dict(stage=stage, buffers=bufs, textures=texs, group=groups.get(e["name"], [8, 8, 1]))


FLAGS = "-target spirv -profile spirv_1_5 -fvk-use-entrypoint-name -matrix-layout-row-major -O2 -ignore-capabilities -warnings-disable 30081,15205,30856,41012,41016".split()
def mend(spv, stage):
    """Rewrites a finished module in two ways that Adreno drivers need. Every picture is bound together with its sampler,
    as with separate ones the driver mixes them up (a creature's eyes, which repeat, came out clamped and so black). And
    vector clamp, min and max are done one component at a time, like in Chrome (crbug 407109052).
    Returns the joined bindings as [binding, Metal slot, sampler] and the Metal slots still bound alone."""
    run = lambda *a, **k: subprocess.run(a, capture_output=True, text=True, **k)
    lines = run("spirv-dis", "--raw-id", "--no-color", spv).stdout.split("\n"); text = "\n".join(lines)
    bound = int(re.search(r"; Bound: (\d+)", text)[1])
    def new():
        nonlocal bound; bound += 1; return f"%{bound - 1}"
    deco = lambda what: {m[1]: int(m[2]) for m in re.finditer(rf"OpDecorate (%\d+) {what} (\d+)", text)}
    group, place = deco("DescriptorSet"), deco("Binding"); base = 32 if stage == "fragment" else 0
    loads = {m[1]: m[2] for m in re.finditer(r"(%\d+) = OpLoad %\d+ (%\d+)", text) if m[2] in group}
    vectors = {m[1]: (m[2], int(m[3])) for m in re.finditer(r"(%\d+) = OpTypeVector (%\d+) (\d)", text)}
    joined, out = {}, []
    for l in lines:
        m = re.match(r"\s*(%\d+) = OpSampledImage (%\d+) (%\d+) (%\d+)", l)
        if m:
            key = (loads[m[3]], loads[m[4]], m[2]); v = joined.setdefault(key, (new(), 64 + base + len(joined)))[0]
            out.append(f"{m[1]} = OpLoad {m[2]} {v}"); continue
        m = re.match(r"\s*(%\d+) = OpExtInst (%\d+) (%\d+) ([FN](?:Clamp|Min|Max)) (.*)", l)
        if m and m[2] in vectors:
            one, n = vectors[m[2]]; parts = []
            for i in range(n):
                args = []
                for a in m[5].split(): args.append(new()); out.append(f"{args[-1]} = OpCompositeExtract {one} {a} {i}")
                parts.append(new()); out.append(f"{parts[-1]} = OpExtInst {one} {m[3]} {m[4]} " + " ".join(args))
            out.append(f"{m[1]} = OpCompositeConstruct {m[2]} " + " ".join(parts)); continue
        out.append(l)
    # Drop the loads nobody reads any more, then the variables nobody loads.
    body = "\n".join(out); idle = {r for r in loads if len(re.findall(rf"{r}\b", body)) == 1}
    out = [l for l in out if not ((m := re.match(r"\s*(%\d+) = OpLoad", l)) and m[1] in idle)]; body = "\n".join(out)
    gone = {v for v in group if not re.search(rf"= Op(?:Load|AccessChain|ImageTexelPointer) %\d+ {v}\b", body)}
    assert not any(group[v] == 1 for v in group if v not in gone), spv
    fresh = []
    for (_, _, kind), (v, _) in joined.items(): q = new(); fresh += [f"{q} = OpTypePointer UniformConstant {kind}", f"{v} = OpVariable {q} UniformConstant"]
    marks = [x for v, b in joined.values() for x in (f"OpDecorate {v} Binding {b}", f"OpDecorate {v} DescriptorSet 0")]
    final, typed = [], False
    last = next(i for i, l in enumerate(out) if " = OpType" in l) - 1   # Where the decorations end
    for i, l in enumerate(out):
        w = l.split()
        if w[:1] == ["OpEntryPoint"]: l = " ".join([x for x in w if x not in gone] + [v for v, _ in joined.values()])
        elif w and (w[0] in ("OpName", "OpDecorate") and w[1] in gone or len(w) > 2 and w[2] == "OpVariable" and w[0] in gone): l = ""
        if not typed and " = OpFunction " in l: final += fresh; typed = True
        final.append(l)
        if i == last: final += marks
    r = run("spirv-as", "--target-env", "vulkan1.3", "--preserve-numeric-ids", "-", "-o", spv, input="\n".join(l for l in final if not l.startswith("; Bound")))
    if r.returncode: raise RuntimeError(r.stderr)
    return [[b, place[i] - base, place[s]] for (i, s, _), (_, b) in joined.items()], sorted(place[v] - base for v in group if v not in gone)

def compile_one(job):
    src, name, stage, out = job
    import slangc
    spv = os.path.join(out, name + ".spv")
    ok, diag = slangc.compile([src] + FLAGS + ["-entry", "e_" + name, "-stage", stage], spv)
    if ok:
        if not PLAIN: json.dump(mend(spv, stage), open(spv + ".json", "w"))
        r = subprocess.run(["spirv-val", "--target-env", "vulkan1.3", "--scalar-block-layout", spv], capture_output=True, text=True)
        if r.returncode: return name, "invalid", r.stdout + r.stderr
    return name, "ok" if ok else "error", diag
NEAREST = M.Unit.add_sampler(None, M.lex("sampler near(filter::nearest)"))[1]   # What the shadow test gathers with
def main(ios, out, only=None):
    ios, out = os.path.abspath(ios), os.path.abspath(out)
    os.makedirs(out, exist_ok=True)
    files = [os.path.join(ios, f) for f in subprocess.run(["git", "ls-files", "*.metal"], cwd=ios, capture_output=True, text=True).stdout.split()] + [os.path.join(here, "compositor.metal")]
    # One set of shaders is compiled from a string at run time. Vulkan needs it ahead of time.
    for f in subprocess.run(["git", "grep", "-l", "makeLibrary(source:", "--", "*.swift"], cwd=ios, capture_output=True, text=True).stdout.split():
        code = open(os.path.join(ios, f)).read()
        for name in re.findall(r"makeLibrary\(source: (\w+)", code):
            text = re.search(rf'let {name}[^=]*= """\n(.*?)\n\s*"""', code, re.S)
            if not text: sys.exit(f"{f}: no source for {name}")
            p = os.path.join(out, name + ".metal"); open(p, "w").write(text[1] + "\n"); files.append(p)
    prelude = open(os.path.join(here, "prelude.slang")).read(); M.Unit.used.setdefault(NEAREST, 0)
    index, jobs, layouts, fails = {}, [], {}, {}
    for f in files:
        if only and not re.search(only, os.path.basename(f)): continue
        try:
            if not symbols(ios, f, out)["entries"]: continue
            unit, entries, body, lay = generate(ios, f, closure(ios, f, files, out), out)
            wraps = []
            for e in entries:
                code, meta = wrapper(unit, e, GROUP); wraps.append(code); meta["file"] = os.path.basename(f); index[e["name"]] = meta
            src = os.path.join(out, os.path.basename(f)[:-6] + ".slang")
            samplers = "\n".join(f"[[vk::binding({i}, 1)]] {'SamplerComparisonState' if json.loads(k)['compare_func'] else 'SamplerState'} smp{i};" for k, i in M.Unit.used.items())
            body = body.replace("@", ""); samplers += f"\n#define NEAREST smp{M.Unit.used[NEAREST]}\n"
            open(src, "w").write("\n".join(["#define PLAIN" if PLAIN else "", samplers, prelude, "struct Args { uint64_t a[32]; property uint3 grid { get { return uint3(uint(a[30]), uint(a[30] >> 32), uint(a[31])); } } }\n[[vk::push_constant]] Args pc;", body] + wraps))
            jobs += [(src, e["name"], index[e["name"]]["stage"], out) for e in entries]; layouts.update({(os.path.basename(f), k): v for k, v in lay.items()})
        except Exception as x:
            import traceback
            fails[os.path.basename(f)] = f"{type(x).__name__}: {x} " + traceback.format_exc(limit=-2)
    with ProcessPoolExecutor(max(1, os.cpu_count())) as pool: results = list(pool.map(compile_one, jobs))
    return index, results, layouts, fails

def reflect(spv):
    """Interface names and locations, and specialization constants, read back from the finished module."""
    d = subprocess.run(["spirv-dis", "--no-color", spv], capture_output=True, text=True).stdout
    loc = {m[1]: int(m[2]) for m in re.finditer(r"OpDecorate (%\S+) Location (\d+)", d)}
    cls = {m[1]: m[2] for m in re.finditer(r"(%\S+) = OpVariable \S+ (Input|Output)", d)}
    spec = {m[1]: int(m[2]) for m in re.finditer(r"OpDecorate (%\S+) SpecId (\d+)", d)}
    kinds = {}
    for m in re.finditer(r"(%\S+) = OpSpecConstant(True|False)? (%\w+)", d): kinds[m[1]] = {"%bool": 0, "%uint": 1, "%float": 2, "%int": 3}[m[3]]
    def short(n): return re.sub(r"_\d+$", "", n).split("_", 1)[-1] if "entryPointParam" not in n else n.split("_", 2)[-1]
    names = {m[1]: m[2] for m in re.finditer(r'OpName (%\S+) "([^"]+)"', d)}
    io = {k: [[names.get(n, n).split(".")[-1], l] for n, l in sorted(loc.items(), key=lambda x: x[1]) if cls.get(n) == k] for k in ("Input", "Output")}
    return io, [[i, kinds[n]] for n, i in sorted(spec.items(), key=lambda x: x[1]) if n in kinds]

def package(index, out, path):
    """One file the app maps at launch. Little endian, strings have a length byte."""
    import struct
    u8 = lambda v: struct.pack("<B", v); u32 = lambda v: struct.pack("<I", v); text = lambda t: u8(len(t)) + t.encode()
    kinds = ["tex2", "tex2a", "tex3", "dep2", "rwtex2", "rwtex2a", "rwtex3", "rotex2a", "rotex2", "rodep2", "fetch"]
    blob = b"RVSH" + u32(1 if PLAIN else 2) + u32(len(M.Unit.used)) + u32(len(index))
    flag = lambda o, k, v: int(o.get(k) == v)
    for key, _ in sorted(M.Unit.used.items(), key=lambda x: x[1]):
        o = json.loads(key); mag = o["mag_filter"] or o["filter"]; mn = o["min_filter"] or o["filter"]
        edge = ["clamp_to_edge", "repeat", "clamp_to_zero", "mirrored_repeat"].index(o["address"])
        comp = [None, "less_equal"].index(o["compare_func"])   # The shadow test in the prelude knows no other
        mip = ["none", "nearest", "linear"].index(o["mip_filter"])
        assert o["coord"] == "normalized"
        blob += bytes([int(mag == "linear"), int(mn == "linear"), mip, edge, comp, int(float(o["max_anisotropy"]))])
    for name, e in sorted(index.items()):
        spv = os.path.join(out, name + ".spv"); io, spec = reflect(spv); code = open(spv, "rb").read()
        pairs, alone = ([], None) if PLAIN else json.load(open(spv + ".json"))
        link = io["Output" if e["stage"] == "vertex" else "Input"]
        blob += text(name) + u8(["vertex", "fragment", "compute"].index(e["stage"])) + bytes(e["group"])
        blob += u8(len(e["buffers"])) + b"".join(bytes([a, b // 8]) for a, b in e["buffers"])
        kind = dict(e["textures"]); own = [(a, k) for a, k in e["textures"] if alone is None or k == "fetch" or a in alone]
        blob += u8(len(own)) + b"".join(bytes([a, kinds.index(k)]) for a, k in own)
        if not PLAIN: blob += u8(len(pairs)) + b"".join(bytes([b, a, kinds.index(kind[a]), s]) for b, a, s in pairs)
        blob += u8(len(spec)) + b"".join(bytes(x) for x in spec)
        blob += u8(len(link)) + b"".join(text(n) + u8(l) for n, l in link)
        blob += u32(len(code)) + code
    open(path, "wb").write(blob); return len(blob)

if __name__ == "__main__":
    index, results, layouts, fails = main(*sys.argv[1:4])
    for k, v in fails.items(): print("CONVERT", k, v[:600])
    good = [r for r in results if r[1] == "ok"]
    import collections
    per, seen = collections.Counter(), collections.defaultdict(list)
    for n, st, d in results:
        if st == "ok": continue
        per[index[n]["file"]] += 1
        ls = d.splitlines(); lines = []
        for i, l in enumerate(ls):
            if not l.startswith("error"): continue
            mark = next((ls[k] for k in range(i + 1, min(i + 9, len(ls))) if "^" in ls[k]), ""); code = next((ls[k] for k in range(i + 1, min(i + 9, len(ls))) if re.match(r"^\s*\d+ \|", ls[k])), "")
            at = mark.find("^"); lines.append(f"{l[6:]} ## {mark[mark.find('^'):].strip('^ ')} ## {code[max(0, at - 50):at + 90].strip()}")
        for l in (lines or ls[:2])[:40]:
            key = f"{index[n]['file']}: {l}"
            if n not in seen[key]: seen[key].append(n)
    for k, v in sorted(seen.items(), key=lambda x: -len(x[1]))[:int(os.environ.get("N", 40))]: print(len(v), k[:230])
    print(dict(per)); print(f"{len(good)} of {len(results)} entry points compiled and valid")
    if fails or len(good) != len(results): sys.exit(1)
    size = package(index, sys.argv[2], os.path.join(sys.argv[2], "shaders.bin")); print(f"shaders.bin {size} bytes, {len(M.Unit.used)} samplers")
