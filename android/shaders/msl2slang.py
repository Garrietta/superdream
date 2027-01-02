#!/usr/bin/env python3
"""Turn the project's Metal shaders into Slang, then SPIR-V. The .metal files stay untouched.

The input is a small, regular part of the Metal language. A light parser finds the
declarations, rewrites address spaces, references, attributes and samplers, and wraps
every entry point with Vulkan bindings. Struct layouts are computed by Metal's rules and
compared with the offsets in the finished SPIR-V, so the CPU side can stay as it is.

Bindings. Buffers are device addresses in push constants: vertex or compute slot n at 8n,
fragment slot n at 128+8n. Textures are set 0, binding n (vertex or compute) or 32+n
(fragment). Constant samplers are set 1. Function constant n is specialization constant n
and its "defined" flag is 64+n. Compute grids are push constants at 240.
"""
import json, os, re, subprocess, sys

KEYWORDS = {k: k + "_k" for k in """in out inout input output point line triangle linear sample shared precise
property func let var extension module import interface get set uniform row_major column_major texture pass where each
expand optional none public internal private override final is as groupshared nointerpolation noperspective centroid
export extern This global vector matrix snorm unorm triangleadj lineadj bits reflect_ lit mul degrees radians half_ tex dst
countbits log10 lerp frac noise asfloat asuint ldexp any_ defer throws throw try catch init layout buffer patch varying
attribute precision lowp mediump highp flat smooth discard associatedtype typealias implementing __generic no_diff
spirv_asm packoffset register dynamic some functype differentiable target cbuffer tbuffer technique Buffer Texture2D
Sampler Ptr Optional Array Atomic Input Output""".split()}
for k in ("init",): KEYWORDS[k] = k + "_k"
METHODS = {"sample", "read", "write", "gather", "sample_compare", "quick_compare", "tent", "get_width", "get_height", "get_num_mip_levels", "get_array_size", "get_depth"}
SCALARS = {"float": (4, 4), "half": (2, 2), "int": (4, 4), "uint": (4, 4), "short": (2, 2), "ushort": (2, 2), "char": (1, 1), "uchar": (1, 1), "bool": (1, 1)}
SLANG_SCALAR = dict(float="float", half="half", int="int", uint="uint", short="int16_t", ushort="uint16_t", char="int8_t", uchar="uint8_t", bool="bool")
VEC = re.compile(r"^(packed_)?(float|half|int|uint|short|ushort|char|uchar|bool)([234])$")
MAT = re.compile(r"^(float|half)([234])x([234])$")
TEX = {"texture2d", "depth2d", "texture2d_array", "texture3d", "depth2d_array", "texture2d_ms"}
RENAME = {"dfdx": "ddx", "dfdy": "ddy", "select": "msl_select", "rsqrt": "rsqrt_", "fract": "fract_", "mix": "mix_", "powr": "pow",
          "atomic_uint": "uint", "M_PI_F": "3.14159265358979f", "INFINITY": "(1.f/0.f)", "sampler": "SamplerState", "simd_float4": "float4"}
TOKEN = re.compile(r"""\s+|//[^\n]*|"[^"]*"|0[xX][0-9a-fA-F]+[uU]?|(?:\d+\.\d*|\.\d+|\d+)(?:[eE][+-]?\d+)?[fFhHuU]?|[A-Za-z_]\w*|\[\[|\]\]|::|->|\+\+|--|<<=|>>=|<<|>>|[-+*/%&|^=!<>]=|&&|\|\||.""", re.S)

class Tok(str):
    __slots__ = ("nl",)

def lex(text):
    out, nl = [], False
    for m in TOKEN.finditer(text):
        s = m.group()
        if s.isspace() or s.startswith("//"): nl = nl or "\n" in s; continue
        # ]] also closes nested subscripts: a[b[i]]
        t = Tok(s); t.nl = nl; nl = False; out.append(t)
    # Only keep [[ ]] as attribute brackets when they pair up as one.
    res, depth = [], []
    for i, t in enumerate(out):
        if t == "[[":
            j, d = i + 1, 0
            while j < len(out) and not (d == 0 and out[j] in ("]]", "]")):
                d += {"[": 1, "]": -1, "[[": 2, "]]": -2}.get(out[j], 0); j += 1
            prev = out[i - 1] if i else ""
            attr = j < len(out) and out[j] == "]]" and not (prev and (prev in (")", "]", "]]") and False))
            if attr: res.append(t); depth.append("a"); continue
            a = Tok("["); a.nl = t.nl; b = Tok("["); b.nl = False; res += [a, b]; depth += ["s", "s"]; continue
        if t == "]]":
            if depth and depth[-1] == "a": res.append(t); depth.pop(); continue
            a = Tok("]"); a.nl = t.nl; b = Tok("]"); b.nl = False; res += [a, b]; depth = depth[:-2]; continue
        if t == "[": depth.append("s")
        if t == "]" and depth: depth.pop()
        res.append(t)
    return res

OPEN, CLOSE = {"(": ")", "{": "}", "[": "]", "[[": "]]"}, {")", "}", "]", "]]"}
def match(t, i):
    d = 0
    while i < len(t):
        if t[i] in OPEN: d += 1
        elif t[i] in CLOSE:
            d -= 1
            if d == 0: return i
        i += 1
    raise SyntaxError("unbalanced near " + " ".join(t[max(0, i - 30):i]))

def split(t, sep=","):
    out, cur, d, angle = [], [], 0, 0
    for k, x in enumerate(t):
        if x in OPEN: d += 1
        elif x in CLOSE: d -= 1
        elif x == "<" and k and re.match(r"^(texture|depth|vec|array|as_type|static_cast)", t[k - 1]): angle += 1
        elif x == ">" and angle: angle -= 1
        if x == sep and d == 0 and angle == 0: out.append(cur); cur = []
        else: cur.append(x)
    if cur or out: out.append(cur)
    return out

def join(t):
    s, prev = [], ""
    for x in t:
        if getattr(x, "nl", False): s.append("\n")
        elif prev and (re.match(r"\w", x[0]) and re.match(r"\w", prev[-1]) or prev[-1] in "-+&|<>=*/" or x[0] in "-+&|<>=*/"): s.append(" ")
        s.append(x); prev = x
    return "".join(s)

def strip_attrs(t):
    out, attrs, i = [], [], 0
    while i < len(t):
        if t[i] == "[[":
            j = match(t, i); attrs += [join(a) for a in split(t[i + 1:j])]; i = j + 1
        else: out.append(t[i]); i += 1
    return out, attrs

def unqualify(t):
    out, i = [], 0
    while i < len(t):
        if t[i] == "metal" and t[i + 1:i + 2] == ["::"]: i += 2; continue
        if t[i] not in ("const", "struct", "volatile"): out.append(t[i])
        i += 1
    return out

SPACES = {"constant", "device", "thread", "threadgroup"}
class Param:
    """kind: value, ref (inout), cref (struct pointer), ptr, tex, sampler"""
    def __init__(s, toks, unit):
        t, s.attrs = strip_attrs(toks)
        s.default = None
        if "=" in t: k = t.index("="); s.default = t[k + 1:]; t = t[:k]
        s.space = next((x for x in t if x in SPACES), None)
        t = unqualify([x for x in t if x not in SPACES])
        s.array = None
        if "[" in t: k = t.index("["); s.array = t[k:]; t = t[:k]
        s.mark = "&" if "&" in t else "*" if "*" in t else ""
        t = [x for x in t if x not in "&*"]
        if t and t[0] in TEX | {"array"}:
            e = len(t) - 1 - t[::-1].index(">")
            s.type, s.name = t[:e + 1], "".join(t[e + 1:])
        else:
            named = len(t) > 1 and t[-2] != "::"
            s.type, s.name = (t[:-1], t[-1]) if named else (t, "")
        base = s.type[0]
        s.tname = s.type[-1]
        if base in TEX: s.kind = "tex"
        elif base == "sampler": s.kind = "sampler"
        elif s.mark == "*": s.kind = "ptr"
        elif s.mark == "&" and s.space in ("constant", "device"): s.kind = "cref" if unit.is_struct(s.tname) else "value"
        elif s.mark == "&": s.kind = "ref"
        else: s.kind = "value"
        if s.mark == "&" and s.space == "device" and s.kind == "value": s.kind = "cref"
    def decl(s, unit):
        ty = unit.type(s.type, s)
        a = join(unit.names(s.array)) if s.array else ""
        n = unit.name(s.name)
        d = " = " + join(unit.expr(s.default)) if s.default else ""
        return {"value": f"{ty} {n}{a}", "ref": f"inout {ty} {n}{a}", "cref": f"{ty}* {n}", "ptr": f"{ty}* {n}", "tex": f"{ty} {n}", "sampler": f"{ty} {n}"}[s.kind] + d

class Unit:
    def __init__(s, text, label, convert=True):
        s.label, s.toks = label, lex(text)
        s.structs, s.alias, s.funcs, s.entries, s.consts = {}, {}, {}, [], {}
        s.array_fields, s.global_arrays, s.samplers, s.enums = set(), set(), {}, set()
        s.compare = set()
        if not convert: return
        s.scan(0, len(s.toks))
        s.scope = {}
        s.out = s.emit(0, len(s.toks))

    # ---- names and types
    def name(s, n): return Tok(KEYWORDS.get(n, n))
    def names(s, t): return s.expr(t)
    def is_struct(s, n):
        while n in s.alias: n = s.alias[n]
        return n in s.structs
    def type(s, t, param=None):
        t0 = t
        t = unqualify(t)
        if not t: raise ValueError(f'no type: {join(t0)} {param and param.name}')
        if t[0] in TEX:
            k = {"texture2d": "tex2", "depth2d": "dep2", "texture2d_array": "tex2a", "texture3d": "tex3", "depth2d_array": "dep2a", "texture2d_ms": "tex2ms"}[t[0]]
            args = split(t[2:-1]); el = args[0][0]
            acc = "".join(args[1]) if len(args) > 1 else ""
            if "write" in acc: k = "rw" + k
            elif "read" in acc and "sample" not in acc: k = "ro" + k
            return f"{k}_{el}"
        if t[0] == "sampler": return "SamplerComparisonState" if param is not None and param.name in s.compare else "SamplerState"
        return s.tword(t[-1]) if len(t) == 1 else join([s.name(x) if x != "::" else x for x in t])
    def tword(s, w):
        m = VEC.match(w)
        if m: return f"{SLANG_SCALAR[m[2]]}{m[3]}"
        m = MAT.match(w)
        if m: return ("m" if m[1] == "float" else "mh") + m[2] + m[3]
        if w in SLANG_SCALAR: return SLANG_SCALAR[w]
        return RENAME.get(w, KEYWORDS.get(w, w))

    # ---- first pass: what exists
    def items(s, a, b):
        t, i = s.toks, a
        while i < b:
            x = t[i]
            if x == ";": i += 1; continue
            if x == "namespace":
                j = t.index("{", i); e = match(t, j); yield "namespace", i, j, e + 1; i = e + 1; continue
            if x == "template":
                d, j = 0, i + 1
                while True:
                    d += {"<": 1, ">": -1}.get(t[j], 0); j += 1
                    if d == 0: break
                k = j
                while t[k] != "{": k += 1
                e = match(t, k); yield "template", i, j, e + 1; i = e + 1; continue
            # To the ; or the end of a body
            j, seen = i, False
            while j < b and t[j] != ";":
                if t[j] in OPEN:
                    if t[j] == "(": seen = True
                    e = match(t, j)
                    if t[j] == "{" and seen and "=" not in t[i:j] : j = e; break
                    if t[j] == "{" and seen and x not in ("constant", "constexpr", "struct", "typedef", "enum"): j = e; break
                    j = e
                j += 1
            if x == "constexpr" or x == "static" and "constexpr" in t[i:i+3]: kind = "sampler" if "sampler" in t[i:i + 4] else "const"
            elif x in ("struct", "using", "typedef", "enum", "static_assert"): kind = x
            elif x == "constant" and "=" not in t[i:j] and t[j] == ";" and "(" in t[i:j] and "[[" not in t[i:j]: kind = "const"
            elif "(" in t[i:j] and "=" not in t[i:i + t[i:j].index("(")] and not (x == "constant" and "[[" in t[i:j]): kind = "function"
            else: kind = "const"
            yield kind, i, None, j + 1; i = j + 1
    def scan(s, a, b):
        t = s.toks
        for kind, i, j, e in s.items(a, b):
            if kind == "namespace": s.scan(j + 1, e - 1)
            elif kind == "struct" or kind == "typedef" and t[i + 1] == "struct":
                k = t.index("{", i) if "{" in t[i:e] else None
                if k is None: continue
                z = match(t, k); name = t[i + 1] if kind == "struct" else t[z + 1]
                s.structs[name] = s.parse_fields(t[k + 1:z])
            elif kind == "using" and "=" in t[i:e]: s.alias[t[i + 1]] = t[e - 2]
            elif kind == "using" and "namespace" not in t[i:e] and t[e - 2] != t[i + 1]: pass
            elif kind == "sampler": s.add_sampler(t[i:e])
            elif kind == "const" and "[" in t[i:e] and ("=" in t[i:e] and t.index("[", i) < t.index("=", i)): s.global_arrays.add(t[t.index("[", i) - 1])
            if kind in ("function", "template"):
                body = t[i:e]
                for m in range(len(body) - 2):
                    if body[m] in ("sample_compare", "quick_compare") and body[m + 1] == "(": s.compare.add(body[m + 2])
        for kind, i, j, e in s.items(a, b):
            if kind == "function" or kind == "template":
                q = s.header(t[(j or i):e])
                if q: s.funcs.setdefault(q["name"], []).append([Param(p, s) for p in q["params"]])
    def parse_fields(s, t):
        out = []
        for line in split(t, ";"):
            if not line or "(" in strip_attrs(line)[0]: continue
            parts = split(line); first, attrs = strip_attrs(parts[0])
            first = [x for x in first if x != "const"]
            k = first.index("[") if "[" in first else len(first)
            ty = first[:k - 1]
            for n, p in enumerate(parts):
                q, at = (first[k - 1:], attrs) if n == 0 else strip_attrs(p)
                dims = []
                r = q[1:]
                while r and r[0] == "[": z = match(r, 0); dims.append(join(r[1:z])); r = r[z + 1:]
                if dims: s.array_fields.add(q[0])
                out.append(dict(name=str(q[0]), type=[str(x) for x in ty], dims=dims, attrs=at))
        return out
    def header(s, t):
        k = t.index("("); 
        # skip attribute before the name
        e = match(t, k); pre = t[:k]
        return dict(name=str(pre[-1]), ret=pre[:-1], params=split(t[k + 1:e]) if e > k + 1 else [], body=t[e + 1:])
    def add_sampler(s, t):
        k = t.index("("); z = match(t, k); name = t[k - 1]
        opts = dict(coord="normalized", filter="nearest", mag_filter=None, min_filter=None, mip_filter="none", address="clamp_to_edge", compare_func=None, max_anisotropy="1")
        for a in split(t[k + 1:z]):
            if "::" in a: opts[str(a[0])] = str(a[2])
            else: opts[str(a[0])] = str(a[2])
        key = json.dumps(opts, sort_keys=True)
        return str(name), key

    # ---- second pass: text
    def emit(s, a, b, path=""):
        t, out = s.toks, []
        for kind, i, j, e in s.items(a, b):
            if kind == "namespace":
                head = join(t[i:j + 1]); out.append(head + "\n" + s.emit(j + 1, e - 1, path + "/" + join(t[i + 1:j])) + "\n}\n")
            elif kind == "using":
                line = s.using(t[i:e]); s.seen = getattr(s, "seen", set())
                if (path, line) not in s.seen: out.append(line); s.seen.add((path, line))
            elif kind in ("struct", "typedef"): out.append(s.struct(t[i:e]))
            elif kind == "enum": out.append(s.enum(t[i:e]))
            elif kind == "static_assert": pass
            elif kind == "sampler": n, key = s.add_sampler(t[i:e]); s.scope_sampler(n, key)
            elif kind == "const": out.append(s.const(t[i:e]))
            elif kind == "template": out.append(s.template(t[i:j], t[j:e]))
            else: out.append(s.function(t[i:e]))
        return "\n".join(x for x in out if x)
    def scope_sampler(s, n, key): s.samplers[n] = key
    def using(s, t):
        if t[1] == "namespace": return "" if "metal" in t else join(t)
        if "=" in t: k = t.index("="); return f"typealias {s.name(t[1])} = {s.type(t[k + 1:-1])};"
        if "metal" in t: return ""
        return f"typealias {t[-2]} = {join(t[1:-1])};"
    def enum(s, t, name=None):
        if "{" not in t: return ""
        k = t.index("{"); z = match(t, k); head = [x for x in t[1:k]]
        nm = head[0] if head and head[0] not in (":", "{") else None
        base = s.type(head[head.index(":") + 1:]) if ":" in head else "int"
        if t[0] == "typedef": nm = t[z + 1]; 
        out, prev = [], None
        if nm: out.append(f"typealias {s.name(nm)} = {base};")
        for item in split(t[k + 1:z]):
            if not item: continue
            n = s.name(item[0]); v = join(s.expr(item[2:])) if len(item) > 1 else (f"{prev}+1" if prev else "0")
            out.append(f"static const {base} {n} = {v};"); prev = n
        return "\n".join(out)
    def struct(s, t):
        if t[0] == "typedef" and t[1] == "enum": return s.enum(t[:1] + t[2:])
        if "{" not in t: return ""
        k = t.index("{"); z = match(t, k); name = t[z + 1] if t[0] == "typedef" else t[1]
        return f"struct {s.name(name)} {{\n@FIELDS:{name}@\n}};"
    def fields(s, name, buffers, varyings):
        out = []; pad = 0
        vary = name in varyings
        off = 0
        for n, f in enumerate(s.structs[name]):
            ty = f["type"]
            word = ty[-1]
            decl = s.type(ty)
            dims = "".join(f"[{join(s.expr(lex(d)))}]" for d in f["dims"])
            if vary:
                decl = decl.replace("half", "float").replace("uint8_t", "uint").replace("uint16_t", "uint").replace("int16_t", "int")
                at = " ".join(f["attrs"])
                sem = ""
                if "position" in at: sem = " : SV_Position"
                elif re.match(r"color", at): 
                    idx = re.search(r"index\((\d)\)", at); c = re.search(r"color\((\d)\)", at)[1]
                    sem = f" : SV_Target{c}"
                    if idx: out.append(f"[[vk::location({c}), vk::index({idx[1]})]]"); sem = f" : SV_Target{int(c) + int(idx[1])}"
                elif "depth(" in at: sem = " : SV_Depth"
                elif "sample_mask" in at: sem = " : SV_Coverage"
                else: sem = f" : V_{f['name']}"
                q = "nointerpolation " if "flat" in at or re.match(r"u?int|bool", decl) and not sem.startswith(" : SV") else "centroid " if "centroid" in at else ""
                out.append(f"{q}{decl} {s.name(f['name'])}{dims}{sem};")
                continue
            if name in buffers:
                size, align = s.layout(ty)
                want = (off + align - 1) // align * align
                sa = s.scalar_align(ty)
                cur = (s.cursor + sa - 1) // sa * sa if n else 0
                if n == 0: s.cursor = 0; cur = 0
                if want != cur:
                    gap = want - s.cursor
                    out.append(f"uint8_t _pad{pad}[{gap}];" if gap % 4 else f"uint _pad{pad}[{gap // 4}];"); pad += 1
                    if gap % 4 == 0 and s.cursor % 4: raise ValueError("pad")
                    s.cursor = want
                else: s.cursor = cur
                count = 1
                for d in f["dims"]: count *= s.const_int(d)
                packed = s.scalar_size(ty)
                if count > 1 and packed != size: raise ValueError(f"{name}.{f['name']}: array stride {packed} != {size}")
                s.cursor += packed * count
                off = want + size * count
            out.append(f"{decl} {s.name(f['name'])}{dims};")
        if name in buffers:
            size, align = s.struct_layout(name)
            gap = size - s.cursor
            if gap: out.append(f"uint8_t _pad{pad}[{gap}];" if gap % 4 or s.cursor % 4 else f"uint _pad{pad}[{gap // 4}];")
        return "\n".join(out)
    def const_int(s, d):
        d = str(d)
        for k, v in s.consts.items(): d = re.sub(rf"\b{k}\b", str(v), d)
        return int(eval(d.replace("u", "")))
    def layout(s, ty):
        w = ty[-1]
        while w in s.alias: w = s.alias[w]
        if w in s.structs: return s.struct_layout(w)
        if w in SCALARS: return SCALARS[w]
        m = VEC.match(w)
        if m:
            e = SCALARS[m[2]][0]; n = int(m[3])
            if m[1]: return e * n, e
            k = 4 if n == 3 else n; return e * k, e * k
        m = MAT.match(w)
        if m:
            e = SCALARS[m[1]][0]; r = 4 if m[3] == "3" else int(m[3]); return e * r * int(m[2]), e * r
        if w in s.enums_types(): return 4, 4
        raise KeyError(w)
    def enums_types(s): return s.enums
    def scalar_align(s, ty):
        w = ty[-1]
        while w in s.alias: w = s.alias[w]
        if w in s.structs: return max([s.scalar_align(f["type"]) for f in s.structs[w]] + [4 if s.struct_layout(w)[0] % 4 == 0 and False else 1])
        m = VEC.match(w) or MAT.match(w)
        if m: return SCALARS[m[2] if VEC.match(w) else m[1]][1]
        return SCALARS.get(w, (4, 4))[1]
    def scalar_size(s, ty):
        w = ty[-1]
        while w in s.alias: w = s.alias[w]
        m = VEC.match(w)
        if m: return SCALARS[m[2]][0] * int(m[3])
        return s.layout(ty)[0]
    def struct_layout(s, name):
        off, al = 0, 1
        for f in s.structs[name]:
            size, a = s.layout(f["type"]); n = 1
            for d in f["dims"]: n *= s.const_int(d)
            off = (off + a - 1) // a * a + size * n; al = max(al, a)
        return (off + al - 1) // al * al, al
    def const(s, t):
        u, attrs = strip_attrs(t)
        fc = next((a for a in attrs if a.startswith("function_constant")), None)
        u = [x for x in u if x not in ("constant", "static", "const", "constexpr", "inline")]
        if fc:
            n = int(re.search(r"\d+", fc)[0]); ty = s.type(u[:-2]); nm = s.name(u[-2])
            return f"[[vk::constant_id({n})]] const {ty} {nm} = {'false' if ty == 'bool' else '0'};\n[[vk::constant_id({64 + n})]] const bool {nm}_defined = false;"
        if "=" not in u:   # constant float3 gold(1,.6,.2);
            z = u.index("("); ty = s.type(u[:z - 1])
            return "\n".join(f"static const {ty} {s.name(q[0])} = {ty}({join(s.expr(q[2:-1]))});" for q in split(u[z - 1:-1]))
        k = next(i for i, x in enumerate(u) if x in ("=", "[", ","))
        ty = s.type(u[:k - 1]); out = []
        for part in split(u[k - 1:-1]):
            nm = s.name(part[0])
            if "=" in part and len(part) == 3 and re.match(r"^[\d.]+u?$", part[2]): s.consts[str(part[0])] = part[2]
            eq = part.index("=")
            text = join(s.expr(part[eq:]))
            dyn = "_defined" in text or any(re.search(rf"\b{c}\b", text) for c in s.spec_names())
            dims = join(s.expr(part[1:eq]))
            out.append(f"#define {nm} ({join(s.expr(part[eq + 1:]))})" if dyn else f"static const {ty} {nm}{dims} {text};")
            if dyn: s.derived = getattr(s, "derived", set()) | {nm}
        return "\n".join(out)
    def spec_names(s): return getattr(s, "derived", set()) | s.spec
    @property
    def spec(s):
        if not hasattr(s, "_spec"):
            s._spec = {str(s.toks[i - 1]) for i, x in enumerate(s.toks) if x == "[[" and s.toks[i + 1] == "function_constant" and s.toks[i - 2] != ">" and s.toks[i - 2] in ("bool", "uint", "int", "float")}
        return s._spec
    def template(s, head, body):
        arg = [x for x in head if x not in ("template", "<", ">", "typename", "class")]
        pieces = []
        if "bool" in arg:
            names = [x for x in arg if x not in ("bool", ",")]
            h = s.header(body)
            for bitsv in range(1 << len(names)):
                vals = [bool(bitsv >> i & 1) for i in range(len(names))]
                sub = []
                for x in body:
                    y = Tok({n: str(v).lower() for n, v in zip(names, vals)}.get(x, x)); y.nl = x.nl
                    if x == h["name"]: y = Tok(h["name"] + "".join("TF"[not v] for v in vals)); y.nl = x.nl
                    sub.append(y)
                s.funcs.setdefault(h["name"] + "".join("TF"[not v] for v in vals), s.funcs[h["name"]])
                pieces.append(s.function(sub))
            return "\n".join(pieces)
        if len(arg) == 1:   # One type argument: the mesh vertex is the only one in use.
            sub = []
            for x in body:
                for y in (("geometry", "::", "Vertex") if x == arg[0] else (x,)):
                    y = Tok(y); y.nl = x.nl and not sub[-1:] == ["geometry"]; sub.append(y)
            return s.function(sub)
        raise NotImplementedError("template " + join(head))

    def function(s, t):
        q0 = list(t)
        stage = next((x for x in t[:3] if x in ("vertex", "fragment", "kernel")), None)
        k = t.index("(")
        t = [x for x in t[:k] if x not in ("vertex", "fragment", "kernel", "static", "inline")] + t[k:]
        h = s.header(t); params = [Param(p, s) for p in h["params"]]
        ret = s.type(h["ret"]); s.ret = ret
        proto = f"{ret} {s.name(h['name'])}(" + ", ".join(p.decl(s) for p in params) + ")"
        if h["body"] and h["body"][0] == ";": return ""
        outer, s.scope = s.scope, {p.name: p.kind for p in params}
        saved = dict(s.samplers)
        body = s.body(h["body"])
        s.samplers = saved
        s.scope = outer
        if stage: s.entries.append(dict(name=h["name"], stage=stage, params=params, ret=ret))
        return proto + " " + body

    def body(s, t):
        """Rewrite statements that depend on address spaces or local samplers."""
        out, i = [], 0
        while i < len(t):
            x = t[i]
            if x == "constexpr" and t[i + 1] == "sampler":
                e = i
                while t[e] != ";": e += 1
                n, key = s.add_sampler(t[i:e + 1]); s.samplers[n] = key; i = e + 1; continue
            if x == "(" and t[i + 1:i + 3] == ["void", ")"]:   # (void)unused;
                while t[i] != ";": i += 1
                i += 1; continue
            k = i + (x == "const")
            if (not out or out[-1][-1:] in "{;}") and k + 1 < len(t) and (VEC.match(t[k]) or MAT.match(t[k]) or t[k] in SCALARS) and re.match(r"[A-Za-z_]", t[k + 1]):
                e = i   # One declaration per name: a later one may use an earlier one.
                while t[e] != ";": e = match(t, e) + 1 if t[e] in OPEN else e + 1
                names = split(t[k + 1:e])
                if len(names) > 1:
                    for n, part in enumerate(names):
                        ty = Tok(t[k]); ty.nl = n == 0 and x.nl
                        if k > i: c = Tok("const"); c.nl = ty.nl; ty.nl = False; out.append(c)
                        out += [ty] + part
                        if n + 1 < len(names): z = Tok(";"); z.nl = False; out.append(z)
                    i = e; continue
            start = x in SPACES or x == "const" and t[i + 1] in SPACES
            if start and out and out[-1][-1:] in "{;})" or start and not out:
                e = i
                while t[e] != ";":
                    e = match(t, e) + 1 if t[e] in OPEN else e + 1
                out.append(s.local(t[i:e], x)); i = e; continue
            out.append(x); i += 1
        return join(s.expr(out))
    def local(s, t, first):
        eq = t.index("="); pieces = []
        p = Param(t[:eq], s); s.scope[p.name] = p.kind
        val = t[eq + 1:]
        if p.kind == "cref" : rhs = s.address(val)
        elif p.kind == "ptr": rhs = s.pointer(val)
        else: rhs = s.expr(val)
        ty = s.type(p.type)
        star = "*" if p.kind in ("cref", "ptr") else ""
        r = Raw(f"{ty}{star} {s.name(p.name)} = {join(rhs)}".replace("nullptr", f"(({ty}*)0)")); r.nl = getattr(first, "nl", False)
        return r

    def address(s, t):
        """A value of struct type in device memory, as a pointer."""
        if len(t) == 1 and s.scope.get(t[0]) == "cref": return s.expr(t)
        if t[0] == "*": return s.expr(t[1:])
        if "?" in t and s.top(t, "?"):
            q = s.top(t, "?"); c = s.top(t, ":")
            return [Raw("(")] + s.expr(t[:q]) + [Raw(" ? ")] + s.address(t[q + 1:c]) + [Raw(" : ")] + s.address(t[c + 1:]) + [Raw(")")]
        return [Raw("&(")] + s.expr(t) + [Raw(")")]
    def top(s, t, sym):
        d = 0
        for i, x in enumerate(t):
            if x in OPEN: d += 1
            elif x in CLOSE: d -= 1
            elif x == sym and d == 0: return i
        return 0
    def pointer(s, t):
        """Arrays in device memory decay to a pointer to their first element."""
        if "?" in t and s.top(t, "?"):
            q = s.top(t, "?"); c = s.top(t, ":")
            return [Raw("(")] + s.expr(t[:q]) + [Raw(" ? ")] + s.pointer(t[q + 1:c]) + [Raw(" : ")] + s.pointer(t[c + 1:]) + [Raw(")")]
        plus = s.top(t, "+")
        head, tail = (t[:plus], t[plus:]) if plus else (t, [])
        if head[-1] in s.array_fields and len(head) > 2 and head[-2] in (".", "->") and "&" != head[0]:
            return [Raw("(&")] + s.expr(head) + [Raw("[0])")] + s.expr(tail)
        return s.expr(t)

    def expr(s, t):
        out, i = [], 0
        while i < len(t):
            x = t[i]; nl = getattr(x, "nl", False)
            def put(y, n=nl):
                y = y if isinstance(y, Raw) else Tok(y); y.nl = n; out.append(y)
            if isinstance(x, Raw): out.append(x); i += 1; continue
            prev = t[i - 1] if i else ""
            nxt = t[i + 1] if i + 1 < len(t) else ""
            member = prev in (".", "->")
            if x == "metal" and nxt == "::": i += 2; continue
            if x in ("precise", "fast") and nxt == "::": i += 2; continue
            if x == "const" and t[i + 1:i + 2] and t[i + 1] in SPACES: i += 1; continue
            if x in SPACES and not member: i += 1; continue
            if x == "as_type": put("as_" + s.tword(t[i + 2])); i += 4; continue
            if x == "static_cast": put(s.tword(t[i + 2])); i += 4; continue
            if x == "is_function_constant_defined": put(t[i + 2] + "_defined"); i += 4; continue
            if x == "discard_fragment": put("discard"); i += 3; continue
            if x == "return" and nxt == "{":
                e = match(t, i + 1); put(Raw(f"{{ {s.ret} _r = {join(s.expr(t[i + 1:e + 1]))}; return _r; }}")); i = e + 1
                if i < len(t) and t[i] == ";": i += 1
                continue
            if x == "[" and nxt == "&":   # [&](float w) { return e; }
                p = i + 3; z = match(t, p); e = match(t, z + 1)
                args = ", ".join(Param(a, s).decl(s) for a in split(t[p + 1:z]))
                put(Raw(f"({args}) => {join(s.expr(t[z + 1:e + 1]))}")); i = e + 1; continue
            if x == "auto": put("let"); i += 1; continue
            if x in s.structs and nxt == "{" and prev != "struct":
                e = match(t, i + 1); put(s.name(x)); put(Raw("(" + join(s.expr(t[i + 2:e])) + ")"), False); i = e + 1; continue
            if re.match(r"[A-Za-z_]", x):
                if nxt == "::" and t[i + 2] in s.samplers: put(s.sampler_name(t[i + 2])); i += 3; continue
                if x in s.samplers and x not in s.scope and nxt in ("=", ";", ",") and re.match(r"[A-Za-z_]\w*$", prev) and prev != "return": s.scope[x] = "value"
                if nxt == "<" and x in s.funcs and "template" and t[i + 2] in ("true", "false", "background", "foreground") or x in s.funcs and nxt == "<" and t[i + 2] in ("true", "false"):
                    z = t.index(">", i); put(x + "".join("TF"[v == "false"] for v in t[i + 2:z] if v != ",")); i = z + 1; continue
                if not member and nxt == "(" and x in s.funcs and prev != "::" or nxt == "(" and prev == "::" and x in s.funcs:
                    e = match(t, i + 1); args = split(t[i + 2:e])
                    sig = next((f for f in s.funcs[x] if len(f) >= len(args) and all(p.default for p in f[len(args):]) and s.fits(f, args)), None)
                    done = []
                    for n, a in enumerate(args):
                        kind = sig[n].kind if sig and n < len(sig) else "value"
                        done.append(join(s.address(a) if kind == "cref" else s.pointer(a) if kind == "ptr" else s.expr(a)))
                    put(s.name(x)); put(Raw("(" + ", ".join(done) + ")"), False); i = e + 1; continue
                if member: put(x if x in METHODS and nxt == "(" else KEYWORDS.get(x, x)); i += 1; continue
                if x in s.samplers and x not in s.scope and not (member): put(s.sampler_name(x)); i += 1; continue
                if x in s.scope: put(KEYWORDS.get(x, x)); i += 1; continue
                if x in s.funcs or x in s.structs or x in s.alias: put(KEYWORDS.get(x, x)); i += 1; continue
                put(s.tword(x)); i += 1; continue
            put(x); i += 1
        return out
    def fits(s, f, args):
        """Enough overload resolution to tell textures, structures and plain values apart."""
        for p, a in zip(f, args):
            k = s.scope.get(a[0]) if len(a) == 1 else None
            if len(a) == 1 and k is None: k = "value" if not re.match(r"[A-Za-z_]", a[0]) else None
            if p.kind == "tex" and k not in ("tex", None): return False
            if k in ("tex", "sampler", "ptr", "cref") and p.kind != k and not (k == "cref" and p.kind == "value"): return False
            if p.kind in ("cref", "ptr") and k in ("value", "ref") and p.kind == "cref": return False
        return True
    used = {}
    def sampler_name(s, n):
        key = s.samplers[n]
        return "smp%d" % Unit.used.setdefault(key, len(Unit.used))

class Raw(Tok):
    """Finished text that no later step may touch."""
    __slots__ = ()
