"""Minimal driver for the Slang compiler library (no GPU needed)."""
import ctypes, glob, os, site, sys

def _find():
    roots = [os.environ.get("SLANG_DIR", "")] + ["/opt/slang/slangpy"] + [os.path.join(p, "slangpy") for p in site.getsitepackages() + [site.getusersitepackages()]]
    for root in roots:
        hits = glob.glob(os.path.join(root, "libslang-compiler.so*")) if root else []
        if hits: return hits[0]
    sys.exit("Slang library not found. pip install slangpy==0.43.1 or set SLANG_DIR.")

_lib = ctypes.CDLL(_find())
_v, _c, _i, _z = ctypes.c_void_p, ctypes.c_char_p, ctypes.c_int, ctypes.c_size_t
for name, res, args in [("spCreateSession", _v, [_c]), ("spCreateCompileRequest", _v, [_v]), ("spDestroyCompileRequest", None, [_v]),
    ("spProcessCommandLineArguments", _i, [_v, ctypes.POINTER(_c), _i]), ("spCompile", _i, [_v]),
    ("spGetDiagnosticOutput", _c, [_v]), ("spGetCompileRequestCode", _v, [_v, ctypes.POINTER(_z)]), ("spGetEntryPointCode", _v, [_v, _i, ctypes.POINTER(_z)])]:
    f = getattr(_lib, name); f.restype, f.argtypes = res, args
_session = None

def compile(args, out=None):
    """Run with slangc arguments. Returns (ok, diagnostics)."""
    global _session
    _session = _session or _lib.spCreateSession(None)
    req = _lib.spCreateCompileRequest(_session)
    argv = (_c * len(args))(*[a.encode() for a in args])
    r = _lib.spProcessCommandLineArguments(req, argv, len(args))
    if r >= 0: r = _lib.spCompile(req)
    diag = (_lib.spGetDiagnosticOutput(req) or b"").decode(errors="replace")
    if r >= 0 and out:
        n = _z(0); p = _lib.spGetEntryPointCode(req, 0, ctypes.byref(n))
        if not p: p = _lib.spGetCompileRequestCode(req, ctypes.byref(n))
        open(out, "wb").write(ctypes.string_at(p, n.value) if p else b"")
    _lib.spDestroyCompileRequest(req)
    return r >= 0, diag
