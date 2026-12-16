"""Offline Windows V4 receiver build and packaging verification. No device access."""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import struct
import subprocess

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
OUTPUT = Path("C:/ov/builds/OrisonReceiver52")
DLL = OUTPUT / "orison_voice_input.windows.x86_64.dll"
MANIFEST = HERE / "build_manifest.json"
SOURCES = ("build.py", "orison_voice_input.cpp", "orison_voice_input.gdextension",
           "pcm_window.hpp", "test_pcm.cpp")
SDK_SOURCE = Path("C:/ov/hose-godot-cpp")
SDK_BUILD = Path("C:/ov/v2-hose-sdk-28")
LIB = SDK_BUILD / "bin/libgodot-cpp.windows.template_release.x86_64.a"
ZIG = ROOT / "tmp/v2-fire-hand-20261019/zig_deps/ziglang/zig.exe"
SDK_COMMIT = "27d9dd23c83871e0619fca5dc2cddfbfd69e926a"
SDK_HASH = "59b8493474f9a5bac6760a5f59ef90ae2ab35edc35adce6cdb18e955a170c05e"
ZIG_HASH = "086ce9d47ba42f33a514e1a6e04eb1d4a8fa1d75e0868e0213caad447c91e864"


def digest(path: Path, text=False) -> str:
    data = path.read_bytes()
    return hashlib.sha256(data.replace(b"\r\n", b"\n") if text else data).hexdigest()


def inspect_pe(path):
    """Read x64 PE import names and entry points without loading native code."""
    data = path.read_bytes()
    pe = struct.unpack_from('<I', data, 60)[0]
    if data[pe:pe + 6] != b'PE\0\0\x64\x86' or data[pe + 24:pe + 26] != b'\x0b\x02':
        raise ValueError('Expected 64-bit Windows binary')
    num_sections = struct.unpack_from('<H', data, pe + 6)[0]
    sections = pe + 24 + struct.unpack_from('<H', data, pe + 20)[0]

    def offset(rva):
        for n in range(num_sections):
            base, size, start = struct.unpack_from('<III', data, sections + 40 * n + 12)
            if base <= rva < base + size:
                return rva - base + start
        raise ValueError('Missing PE section')

    def name(rva):
        pos = offset(rva)
        return data[pos:data.index(0, pos)].decode('ascii')

    exports, _, imports = struct.unpack_from('<III', data, pe + 136)
    libraries = set()
    pos = offset(imports)
    while (rva := struct.unpack_from('<I', data, pos + 12)[0]):
        libraries.add(name(rva).lower())
        pos += 20
    symbols = set()
    if exports:
        count, _, names = struct.unpack_from('<III', data, offset(exports) + 24)
        for n in range(count):
            symbols.add(name(struct.unpack_from('<I', data, offset(names) + 4 * n)[0]))
    return libraries, symbols


def inspect_native(path, test=False):
    libs, exports = inspect_pe(path)
    allowed = {"kernel32.dll"}
    expected = set()
    if not test:
        allowed.add("winmm.dll")
        expected.add("orison_voice_input_init")
    if (exports != expected or not allowed <= libs or
            any(not name.startswith("api-ms-win-crt-") for name in libs - allowed)):
        raise ValueError(f"Unexpected Windows imports/exports for {path}: {libs}, {exports}")
    return sorted(libs)


def receipt(path: Path) -> dict:
    return {
        "schema": "orison.voice-input.v1",
        "sdk_commit": SDK_COMMIT, "sdk_library_sha256": SDK_HASH,
        "zig_sha256": ZIG_HASH,
        "sources": {name: digest(HERE / name, True) for name in SOURCES},
        "binary_sha256": digest(path),
        "imports": inspect_native(path),
    }


def verify_dll() -> Path:
    if json.loads(MANIFEST.read_text(encoding="utf-8")) != receipt(DLL):
        raise ValueError("Stale V4 receiver. Rebuild with distribution/showcase/receiver/build.py --build")
    return DLL


def build():
    git = ["git", "--no-optional-locks", "-C", str(SDK_SOURCE)]
    if (subprocess.check_output([*git, "rev-parse", "HEAD"], text=True).strip() != SDK_COMMIT
            or subprocess.check_output([*git, "status", "--porcelain"])
            or digest(LIB) != SDK_HASH or digest(ZIG) != ZIG_HASH):
        raise ValueError("Expected the pinned Windows SDK and Zig compiler")
    OUTPUT.mkdir(parents=True, exist_ok=True)
    cc = [ZIG, "c++", "-target", "x86_64-windows-gnu", "-std=c++17", "-O2", "-s"]

    # This test executable only includes the PCM queue. Reject any dependency
    # on WinMM before running it. The extension itself is never loaded here.
    test = OUTPUT / "test_pcm.exe"
    subprocess.run([*cc, "test_pcm.cpp", "-o", test], cwd=HERE, check=True)
    inspect_native(test, test=True)
    subprocess.run([test], cwd=OUTPUT, check=True)
    candidate = OUTPUT / "receiver.candidate.dll"
    subprocess.run([*cc, "-shared", "-DNDEBUG", f"-I{SDK_SOURCE}/include",
                    f"-I{SDK_SOURCE}/gdextension", f"-I{SDK_BUILD}/gen/include",
                    "orison_voice_input.cpp", LIB, "-lwinmm", "-o", candidate],
                   cwd=HERE, check=True)
    data = receipt(candidate)
    candidate.replace(DLL)
    MANIFEST.write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8", newline="\n")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--build", action="store_true", help="Run synthetic tests and rebuild")
    if parser.parse_args().build:
        build()
    print(verify_dll(), digest(DLL))
