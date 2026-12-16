"""Rest-space measurements shared by the showroom and performance tailoring."""
import json
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
NAMES = ("adela_voss", "lily", "stacy")
COMPONENT = {5126: "<f4", 5123: "<u2", 5125: "<u4", 5121: "u1"}


class Reader:
    """Read-only access to the validated MPFB rig, in native glTF metres."""

    def __init__(self, name, seated=False):
        assert name in NAMES
        self.name = name
        self.seated = seated
        self.base = ROOT / "game/assets/characters" / ("cast" if name == "adela_voss" else "") / name
        self.sources = {}
        self.joints = []
        self.load("")

    def load(self, suffix):
        if suffix not in self.sources:
            path = self.base / (self.name + suffix + ".gltf")
            doc = json.loads(path.read_bytes())
            rig = [doc["nodes"][i]["name"] for i in doc["skins"][0]["joints"]]
            assert len(rig) == len(set(rig)) == 76 and (not self.joints or self.joints == rig)
            self.joints = rig
            self.sources[suffix] = doc, (self.base / doc["buffers"][0]["uri"]).read_bytes()
        return self.sources[suffix]

    def __call__(self, part):
        suffix = "__p_top_seated" if self.seated and part == "DressSkirt" else "__p_top"
        if part in ("Shoes", "ShoeStraps"):
            suffix = "__p_feet"
        doc, data = self.load("" if part.startswith("Skin_") else suffix)
        node = next(n for n in doc["nodes"] if n.get("name") == part)
        primitive, = doc["meshes"][node["mesh"]]["primitives"]

        def array(index):
            a = doc["accessors"][index]
            view = doc["bufferViews"][a["bufferView"]]
            dtype = np.dtype(COMPONENT[a["componentType"]])
            offset = view.get("byteOffset", 0) + a.get("byteOffset", 0)
            dim = 1 if a["type"] == "SCALAR" else int(a["type"][-1])
            stride = view.get("byteStride", dtype.itemsize * dim)
            values = np.ndarray((a["count"], dim), dtype, data, offset, (stride, dtype.itemsize))
            return values.astype(np.float64 if dtype.kind == "f" else np.int64)

        channels = ("POSITION", "NORMAL", "TEXCOORD_0", "JOINTS_0", "WEIGHTS_0")
        return (*(array(primitive["attributes"][key]) for key in channels),
                array(primitive["indices"]).reshape(-1, 3))
