#!/usr/bin/env python3
"""Converte map_data.gd + mapa_layout.json (Godot) em Assets/StreamingAssets/map.json (Unity, JsonUtility)."""
import json, re, sys, os
root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
t = open(os.path.join(root, "map_data.gd"), encoding="utf-8").read()

def block(name):
    i = t.index("const %s" % name)
    j = t.index("\n]", i)
    return t[i:j]

def nums(line):
    return [float(x) for x in re.findall(r"-?\d+\.?\d*(?:e-?\d+)?", line)]

out = {}
out["half"] = 168
out["regions"] = []
for m in re.finditer(r'\["([^"]+)",\s*(-?\d+),\s*(-?\d+),\s*(\d+)\]', block("REGIONS")):
    out["regions"].append({"name": m.group(1), "x": float(m.group(2)), "z": float(m.group(3)), "r": float(m.group(4))})
out["boxes"] = []
for m in re.finditer(r"^\s+\[([^\]]+)\]", block("BOXES"), re.M):
    v = nums(m.group(1))
    out["boxes"].append({"x": v[0], "y": v[1], "z": v[2], "sx": v[3], "sy": v[4], "sz": v[5], "ry": v[6]})
out["loot"] = [{"x": a, "y": b, "z": c} for a, b, c in (nums(x) for x in re.findall(r"Vector3\(([^)]*)\)", block("LOOT")))]
out["spawns"] = [{"x": a, "y": b, "z": c} for a, b, c in (nums(x) for x in re.findall(r"Vector3\(([^)]*)\)", block("SPAWNS")))]
out["cars"] = []
for m in re.finditer(r"^\s+\[([^\]]+)\]", block("CARS"), re.M):
    v = nums(m.group(1))
    out["cars"].append({"x": v[0], "y": v[1], "z": v[2], "ry": v[3]})
out["roadSegs"] = []
for m in re.finditer(r"^\s+\[([^\]]+)\]", block("ROAD_SEGS"), re.M):
    v = nums(m.group(1))
    out["roadSegs"].append({"x0": v[0], "z0": v[1], "x1": v[2], "z1": v[3], "hw": v[4]})
lay = json.load(open(os.path.join(root, "mapa_layout.json"), encoding="utf-8"))
out["ground"] = {"w": lay["chao"]["w"], "h": lay["chao"]["h"], "cell": lay["chao"]["cel"], "rows": lay["chao"]["d"]}
out["pieces"] = [{"id": a, "x": b, "y": c, "z": d, "ry": e} for a, b, c, d, e in lay["itens"]]
dst = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "Assets", "Resources", "map.json")
json.dump(out, open(dst, "w", encoding="utf-8"), separators=(",", ":"))
print({k: (len(v) if isinstance(v, list) else v if not isinstance(v, dict) else "dict") for k, v in out.items()})
