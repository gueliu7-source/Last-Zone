extends Reference
# Modelos procedurais das armas novas (mesmo estilo dos .glb: metal azulado, madeira laranja, prata,
# cor por vértice). Cano para -Z, origem na empunhadura, em metros.

const METAL := Color(0.17, 0.18, 0.22)
const MID := Color(0.34, 0.36, 0.42)
const LIGHT := Color(0.58, 0.61, 0.67)
const SILVER := Color(0.80, 0.82, 0.86)
const BLACK := Color(0.07, 0.07, 0.09)
const WOOD := Color(0.70, 0.38, 0.12)
const DWOOD := Color(0.40, 0.21, 0.09)
const BRASS := Color(0.86, 0.66, 0.22)
const LENS := Color(0.35, 0.65, 0.95)

# parâmetros das armas de cano longo
const LONG := {
    "ak": {"ay": 0.13, "rf": -0.17, "rb": 0.12, "rh": 0.08, "rcol": METAL, "hg": 0.20, "hgcol": WOOD, "bl": 0.22,
        "dev": 0.04, "stock": 0.26, "scol": WOOD, "sh": 0.085, "sdrop": 0.02, "grip": DWOOD,
        "mag": "curve", "ml": 0.15, "mang": 16.0, "mcol": MID, "sights": true},
    "smg": {"ay": 0.12, "rf": -0.12, "rb": 0.09, "rh": 0.07, "rcol": METAL, "hg": 0.09, "hgcol": MID, "bl": 0.08,
        "supp": 0.13, "stock": 0.20, "scol": BLACK, "sh": 0.05, "sdrop": 0.0, "grip": BLACK,
        "mag": "box", "ml": 0.15, "mang": 0.0, "mcol": METAL, "scope": "red"},
    "burst": {"ay": 0.13, "rf": -0.20, "rb": 0.27, "rh": 0.085, "rcol": MID, "hg": 0.08, "hgcol": METAL, "bl": 0.16,
        "dev": 0.03, "stock": 0.0, "scol": METAL, "sh": 0.07, "sdrop": 0.0, "grip": BLACK,
        "mag": "box", "ml": 0.12, "mang": 0.0, "mz": 0.14, "mcol": METAL, "scope": "red", "acc": WOOD, "foregrip": true},
    "dmr": {"ay": 0.13, "rf": -0.17, "rb": 0.12, "rh": 0.075, "rcol": METAL, "hg": 0.24, "hgcol": WOOD, "bl": 0.26,
        "dev": 0.04, "stock": 0.28, "scol": WOOD, "sh": 0.09, "sdrop": 0.025, "grip": DWOOD,
        "mag": "box", "ml": 0.10, "mang": 6.0, "mcol": MID, "scope": "mid"},
    "sniper": {"ay": 0.13, "rf": -0.17, "rb": 0.14, "rh": 0.07, "rcol": METAL, "hg": 0.12, "hgcol": DWOOD, "bl": 0.52,
        "br": 0.013, "dev": 0.05, "stock": 0.30, "scol": WOOD, "sh": 0.10, "sdrop": 0.03, "grip": DWOOD,
        "mag": "box", "ml": 0.05, "mang": 0.0, "mcol": MID, "scope": "long", "bolt": true, "bipod": true},
    "lmg": {"ay": 0.14, "rf": -0.18, "rb": 0.13, "rh": 0.09, "rcol": METAL, "hg": 0.14, "hgcol": BLACK, "bl": 0.22,
        "br": 0.017, "dev": 0.03, "stock": 0.22, "scol": BLACK, "sh": 0.09, "sdrop": 0.02, "grip": BLACK,
        "mag": "belt", "ml": 0.1, "mang": 0.0, "mcol": MID, "bipod": true, "acc": BRASS},
    "autosg": {"ay": 0.13, "rf": -0.16, "rb": 0.12, "rh": 0.08, "rcol": MID, "hg": 0.15, "hgcol": METAL, "bl": 0.26,
        "br": 0.021, "dev": 0.0, "stock": 0.22, "scol": BLACK, "sh": 0.08, "sdrop": 0.02, "grip": BLACK,
        "mag": "drum", "ml": 0.06, "mang": 0.0, "mcol": MID, "acc": Color(0.95, 0.45, 0.1), "foregrip": true},
}

# armas de mão
const PISTOL := {
    "deagle": {"ay": 0.075, "L": 0.23, "sh": 0.05, "slide": SILVER, "frame": MID, "grip": BLACK, "mag": 0.0, "comp": false},
    "mpistol": {"ay": 0.071, "L": 0.19, "sh": 0.042, "slide": BLACK, "frame": METAL, "grip": BLACK, "mag": 0.09, "comp": true},
}


# ---------------------------------------------------------------- primitivas
static func _box(st: SurfaceTool, c: Vector3, sz: Vector3, col: Color, pitch_deg: float = 0.0) -> void:
    var bs := Basis(Vector3(1, 0, 0), deg2rad(pitch_deg))
    var h: Vector3 = sz * 0.5
    var faces := [
        [Vector3(0, 1, 0), Vector3(-1, 1, -1), Vector3(1, 1, -1), Vector3(1, 1, 1), Vector3(-1, 1, 1)],
        [Vector3(0, -1, 0), Vector3(-1, -1, 1), Vector3(1, -1, 1), Vector3(1, -1, -1), Vector3(-1, -1, -1)],
        [Vector3(0, 0, 1), Vector3(-1, -1, 1), Vector3(-1, 1, 1), Vector3(1, 1, 1), Vector3(1, -1, 1)],
        [Vector3(0, 0, -1), Vector3(1, -1, -1), Vector3(1, 1, -1), Vector3(-1, 1, -1), Vector3(-1, -1, -1)],
        [Vector3(1, 0, 0), Vector3(1, -1, 1), Vector3(1, 1, 1), Vector3(1, 1, -1), Vector3(1, -1, -1)],
        [Vector3(-1, 0, 0), Vector3(-1, -1, -1), Vector3(-1, 1, -1), Vector3(-1, 1, 1), Vector3(-1, -1, 1)]]
    for f in faces:
        var n: Vector3 = bs.xform(f[0])
        var vs := []
        for i in range(1, 5):
            vs.append(c + bs.xform(Vector3(f[i].x * h.x, f[i].y * h.y, f[i].z * h.z)))
        for idx in [0, 1, 2, 0, 2, 3]:
            st.add_normal(n)
            st.add_color(col)
            st.add_vertex(vs[idx])


# cilindro (cônico) com eixo ao longo de Z (ou X se axis_x), centrado em c
static func _cyl(st: SurfaceTool, c: Vector3, ln: float, r0: float, r1: float, col: Color, axis_x: bool = false, seg: int = 10) -> void:
    # r0 na ponta -Z (frente), r1 na ponta +Z
    var bs := Basis.IDENTITY
    if axis_x:
        bs = Basis(Vector3(0, 1, 0), PI * 0.5)
    for i in range(seg):
        var a0: float = TAU * i / seg
        var a1: float = TAU * (i + 1) / seg
        var d0 := Vector3(cos(a0), sin(a0), 0)
        var d1 := Vector3(cos(a1), sin(a1), 0)
        var p00: Vector3 = c + bs.xform(d0 * r0 + Vector3(0, 0, -ln * 0.5))
        var p01: Vector3 = c + bs.xform(d0 * r1 + Vector3(0, 0, ln * 0.5))
        var p10: Vector3 = c + bs.xform(d1 * r0 + Vector3(0, 0, -ln * 0.5))
        var p11: Vector3 = c + bs.xform(d1 * r1 + Vector3(0, 0, ln * 0.5))
        var n0: Vector3 = bs.xform(d0)
        var n1: Vector3 = bs.xform(d1)
        for q in [[p00, p01, p11, n0, n0, n1], [p00, p11, p10, n0, n1, n1]]:
            var tri_n: Vector3 = (q[1] - q[0]).cross(q[2] - q[0])
            var mid: Vector3 = (n0 + n1)
            var vv: Array = [q[0], q[1], q[2]]
            var nn: Array = [q[3], q[4], q[5]]
            if tri_n.dot(mid) > 0.0:
                vv = [q[0], q[2], q[1]]
                nn = [q[3], q[5], q[4]]
            for k in range(3):
                st.add_normal(nn[k])
                st.add_color(col)
                st.add_vertex(vv[k])
        # tampas
        var cf: Vector3 = c + bs.xform(Vector3(0, 0, -ln * 0.5))
        var cb: Vector3 = c + bs.xform(Vector3(0, 0, ln * 0.5))
        var nf: Vector3 = bs.xform(Vector3(0, 0, -1))
        var nb: Vector3 = bs.xform(Vector3(0, 0, 1))
        _cap(st, cf, p00, p10, nf, col)
        _cap(st, cb, p01, p11, nb, col)


static func _cap(st: SurfaceTool, ctr: Vector3, a: Vector3, b: Vector3, n: Vector3, col: Color) -> void:
    var vv := [ctr, a, b]
    if (a - ctr).cross(b - ctr).dot(n) > 0.0:
        vv = [ctr, b, a]
    for v in vv:
        st.add_normal(n)
        st.add_color(col)
        st.add_vertex(v)


# ---------------------------------------------------------------- armas brancas (lâmina/ponta para -Z, origem na empunhadura)
const STEEL := Color(0.80, 0.82, 0.86)
const DSTEEL := Color(0.38, 0.40, 0.44)
const MWOOD := Color(0.55, 0.36, 0.18)
const MDWOOD := Color(0.36, 0.22, 0.11)
const GRIPB := Color(0.10, 0.10, 0.12)
const GOLD := Color(0.85, 0.68, 0.25)
const MELEE_IDS := ["knife", "machete", "bat", "axe", "katana", "hammer", "crowbar", "spear", "pan"]


static func _melee(st: SurfaceTool, id: String) -> Dictionary:
    match id:
        "knife":
            _cyl(st, Vector3(0, 0, 0.04), 0.11, 0.016, 0.016, GRIPB)
            _box(st, Vector3(0, 0, -0.02), Vector3(0.055, 0.016, 0.014), DSTEEL)
            _box(st, Vector3(0, 0, -0.125), Vector3(0.010, 0.034, 0.21), STEEL)
            _box(st, Vector3(0, 0.0, -0.24), Vector3(0.010, 0.020, 0.03), STEEL)
            _box(st, Vector3(0, 0.017, -0.12), Vector3(0.012, 0.006, 0.19), DSTEEL)
        "machete":
            _cyl(st, Vector3(0, 0, 0.06), 0.15, 0.018, 0.020, GRIPB)
            _box(st, Vector3(0, 0, -0.02), Vector3(0.045, 0.02, 0.014), DSTEEL)
            _box(st, Vector3(0, 0, -0.30), Vector3(0.009, 0.065, 0.52), STEEL)
            _box(st, Vector3(0, 0.034, -0.30), Vector3(0.012, 0.008, 0.52), DSTEEL)
            _box(st, Vector3(0, -0.005, -0.58), Vector3(0.009, 0.045, 0.06), STEEL)
        "bat":
            _cyl(st, Vector3(0, 0, 0.04), 0.30, 0.018, 0.020, GRIPB)
            _cyl(st, Vector3(0, 0, -0.36), 0.52, 0.042, 0.020, MWOOD)
            _cyl(st, Vector3(0, 0, -0.62), 0.04, 0.042, 0.042, MDWOOD)
            _cyl(st, Vector3(0, 0, 0.20), 0.02, 0.028, 0.028, MDWOOD)
        "axe":
            _cyl(st, Vector3(0, 0, -0.17), 0.74, 0.020, 0.022, MWOOD)
            _box(st, Vector3(0, 0.05, -0.50), Vector3(0.028, 0.13, 0.12), DSTEEL)
            _box(st, Vector3(0, 0.06, -0.575), Vector3(0.012, 0.17, 0.035), STEEL)
            _box(st, Vector3(0, -0.04, -0.47), Vector3(0.026, 0.06, 0.05), DSTEEL)
        "katana":
            _cyl(st, Vector3(0, 0, 0.10), 0.26, 0.017, 0.017, GRIPB)
            _box(st, Vector3(0, 0, 0.10), Vector3(0.020, 0.020, 0.26), Color(0.55, 0.1, 0.1))
            _box(st, Vector3(0, 0, -0.035), Vector3(0.075, 0.075, 0.012), GOLD)
            _box(st, Vector3(0, 0, -0.55), Vector3(0.007, 0.034, 1.0), STEEL)
            _box(st, Vector3(0, 0.0185, -0.55), Vector3(0.010, 0.006, 1.0), DSTEEL)
            _box(st, Vector3(0, 0.0, -1.07), Vector3(0.007, 0.022, 0.05), STEEL)
        "hammer":
            _cyl(st, Vector3(0, 0, -0.12), 0.58, 0.020, 0.024, MWOOD)
            _box(st, Vector3(0, 0, -0.46), Vector3(0.20, 0.095, 0.115), DSTEEL)
            _box(st, Vector3(0, 0, -0.46), Vector3(0.215, 0.080, 0.08), STEEL)
            _box(st, Vector3(0, 0, 0.17), Vector3(0.05, 0.05, 0.012), GRIPB)
        "crowbar":
            _cyl(st, Vector3(0, 0, -0.22), 0.64, 0.013, 0.013, Color(0.65, 0.12, 0.12))
            _box(st, Vector3(0, 0.02, -0.545), Vector3(0.014, 0.065, 0.016), Color(0.65, 0.12, 0.12))
            _box(st, Vector3(0, 0.05, -0.565), Vector3(0.014, 0.014, 0.055), Color(0.65, 0.12, 0.12))
            _box(st, Vector3(0, 0, 0.1), Vector3(0.016, 0.045, 0.025), Color(0.65, 0.12, 0.12))
        "spear":
            _cyl(st, Vector3(0, 0, -0.25), 1.25, 0.014, 0.016, MWOOD)
            _box(st, Vector3(0, 0, -0.92), Vector3(0.034, 0.010, 0.14), STEEL)
            _box(st, Vector3(0, 0, -1.01), Vector3(0.018, 0.010, 0.05), STEEL)
            _box(st, Vector3(0, 0, -0.84), Vector3(0.03, 0.03, 0.03), Color(0.7, 0.1, 0.1))
        "pan":
            _cyl(st, Vector3(0, 0, 0.05), 0.30, 0.013, 0.015, GRIPB)
            _box(st, Vector3(0, 0, -0.21), Vector3(0.24, 0.022, 0.14), DSTEEL)
            _box(st, Vector3(0, 0, -0.21), Vector3(0.14, 0.022, 0.24), DSTEEL)
            _box(st, Vector3(0, 0, -0.21), Vector3(0.20, 0.022, 0.20), DSTEEL)
            _box(st, Vector3(0, 0.012, -0.21), Vector3(0.17, 0.004, 0.17), Color(0.12, 0.12, 0.14))
    return {"muzzle": Vector3(0, 0, -0.3), "support": Vector3(-0.3, -0.3, 0.2)}


# ---------------------------------------------------------------- armas de cano longo
static func _long(st: SurfaceTool, p: Dictionary) -> Dictionary:
    var ay: float = p["ay"]
    var rf: float = p["rf"]
    var rb: float = p["rb"]
    var rh: float = p["rh"]
    var rcol: Color = p["rcol"]
    var rl: float = rb - rf
    var rc: float = (rf + rb) * 0.5
    # corpo
    _box(st, Vector3(0, ay, rc), Vector3(0.05, rh, rl), rcol)
    _box(st, Vector3(0, ay + rh * 0.5 + 0.007, rc), Vector3(0.028, 0.014, rl - 0.03), rcol.darkened(0.35))
    # porta de ejeção e detalhes
    _box(st, Vector3(0.026, ay + 0.012, rc - 0.02), Vector3(0.004, 0.026, 0.06), BLACK)
    _box(st, Vector3(0.026, ay - rh * 0.5 + 0.004, rc + 0.05), Vector3(0.005, 0.01, 0.05), MID)
    # empunhadura, gatilho e guarda-mato
    _box(st, Vector3(0, ay - rh * 0.5 - 0.055, 0.05), Vector3(0.034, 0.115, 0.045), p["grip"], -14.0)
    _box(st, Vector3(0, ay - rh * 0.5 - 0.006, -0.045), Vector3(0.016, 0.012, 0.10), rcol.darkened(0.2))
    _box(st, Vector3(0, ay - rh * 0.5 - 0.03, -0.01), Vector3(0.01, 0.04, 0.012), BLACK)
    # guarda-mão
    var hg: float = p["hg"]
    var zc: float = rf - hg * 0.5
    var hh: float = 0.062
    _box(st, Vector3(0, ay - 0.004, zc), Vector3(0.054, hh, hg), p["hgcol"])
    if hg >= 0.12:
        for i in range(4):
            for sx in [-1.0, 1.0]:
                _box(st, Vector3(0.028 * sx, ay - 0.004, zc + hg * (0.3 - 0.2 * i)), Vector3(0.004, 0.026, 0.022), BLACK)
    if p.has("acc"):
        _box(st, Vector3(0, ay - 0.004 + hh * 0.5 + 0.004, zc), Vector3(0.03, 0.008, hg * 0.8), p["acc"])
    # cano
    var br: float = p.get("br", 0.012)
    var bl: float = p["bl"]
    var zf: float = rf - hg - bl
    _cyl(st, Vector3(0, ay + 0.002, (rf - 0.02 + zf) * 0.5), (rf - 0.02) - zf, br, br, MID, false, 10)
    var muz: float = zf
    if p.has("dev"):
        var dv: float = p["dev"]
        if dv > 0.0:
            _cyl(st, Vector3(0, ay + 0.002, zf - dv * 0.5 + 0.004), dv, br * 1.45, br * 1.45, METAL, false, 8)
            muz = zf - dv + 0.004
    if p.has("supp"):
        var sp: float = p["supp"]
        _cyl(st, Vector3(0, ay + 0.002, zf - sp * 0.5 + 0.02), sp, 0.021, 0.021, METAL, false, 10)
        _cyl(st, Vector3(0, ay + 0.002, zf - sp + 0.022), 0.01, 0.023, 0.023, BLACK, false, 10)
        muz = zf - sp + 0.025
    # coronha
    var sl: float = p["stock"]
    var sh: float = p["sh"]
    if sl > 0.0:
        var sy: float = ay - 0.012 - float(p["sdrop"])
        _box(st, Vector3(0, sy, rb + sl * 0.5 - 0.005), Vector3(0.038, sh, sl), p["scol"], 3.0)
        _box(st, Vector3(0, sy - 0.004, rb + sl + 0.006), Vector3(0.042, sh + 0.02, 0.02), BLACK, 3.0)
    else:
        _box(st, Vector3(0, ay - 0.004, rb + 0.01), Vector3(0.044, rh + 0.015, 0.025), BLACK)
    # carregador
    var mk: String = p["mag"]
    var mz: float = p.get("mz", -0.06)
    var ml: float = p["ml"]
    var my: float = ay - rh * 0.5
    var mcol: Color = p["mcol"]
    if mk == "box":
        _box(st, Vector3(0, my - ml * 0.5 + 0.005, mz), Vector3(0.03, ml, 0.05), mcol, p["mang"])
        _box(st, Vector3(0, my - ml + 0.0, mz - sin(deg2rad(p["mang"])) * ml * 0.5), Vector3(0.034, 0.01, 0.054), BLACK)
    elif mk == "curve":
        var a: float = p["mang"]
        _box(st, Vector3(0, my - ml * 0.3, mz + 0.004), Vector3(0.03, ml * 0.6, 0.05), mcol, a * 0.3)
        _box(st, Vector3(0, my - ml * 0.78, mz - 0.026), Vector3(0.03, ml * 0.5, 0.05), mcol, a * 1.1)
    elif mk == "drum":
        _cyl(st, Vector3(0, my - 0.055, mz), 0.065, 0.062, 0.062, mcol, true, 14)
        _cyl(st, Vector3(0, my - 0.055, mz), 0.07, 0.03, 0.03, BLACK, true, 8)
        _box(st, Vector3(0, my - 0.012, mz), Vector3(0.03, 0.03, 0.05), mcol)
    elif mk == "belt":
        _box(st, Vector3(-0.065, my - 0.035, mz + 0.02), Vector3(0.07, 0.10, 0.11), mcol)
        _box(st, Vector3(-0.065, my - 0.035, mz + 0.02), Vector3(0.074, 0.03, 0.115), BLACK)
        for i in range(5):
            _box(st, Vector3(-0.045 + i * 0.0, my + 0.025 - i * 0.0, mz + 0.0 - i * 0.012 + 0.02), Vector3(0.05, 0.014, 0.01), BRASS)
    # miras
    if p.get("sights", false):
        _box(st, Vector3(0, ay + 0.032, zf + 0.04), Vector3(0.008, 0.035, 0.008), METAL)
        _box(st, Vector3(0, ay + rh * 0.5 + 0.022, rb - 0.05), Vector3(0.03, 0.024, 0.012), METAL)
    var sc: String = p.get("scope", "")
    var top: float = ay + rh * 0.5 + 0.014
    if sc == "red":
        _box(st, Vector3(0, top + 0.022, rc - 0.02), Vector3(0.034, 0.034, 0.07), BLACK)
        _box(st, Vector3(0, top + 0.024, rc - 0.057), Vector3(0.026, 0.026, 0.004), LENS)
        _box(st, Vector3(0, top + 0.004, rc - 0.02), Vector3(0.026, 0.012, 0.09), METAL)
    elif sc == "mid" or sc == "long":
        var sl2: float = 0.15 if sc == "mid" else 0.22
        var sr: float = 0.019 if sc == "mid" else 0.022
        _cyl(st, Vector3(0, top + 0.03, rc - 0.02), sl2, sr, sr, BLACK, false, 10)
        _cyl(st, Vector3(0, top + 0.03, rc - 0.02 - sl2 * 0.5 - 0.016), 0.034, sr * 1.35, sr * 1.15, METAL, false, 10)
        _cyl(st, Vector3(0, top + 0.03, rc - 0.02 + sl2 * 0.5 + 0.01), 0.02, sr * 1.15, sr * 1.05, METAL, false, 10)
        _cyl(st, Vector3(0, top + 0.03, rc - 0.02 - sl2 * 0.5 - 0.034), 0.004, sr * 1.15, sr * 1.15, LENS, false, 10)
        _box(st, Vector3(0, top + 0.008, rc - 0.02 - sl2 * 0.3), Vector3(0.018, 0.02, 0.014), METAL)
        _box(st, Vector3(0, top + 0.008, rc - 0.02 + sl2 * 0.3), Vector3(0.018, 0.02, 0.014), METAL)
    if p.get("bolt", false):
        _box(st, Vector3(0.036, ay + 0.012, rb - 0.03), Vector3(0.05, 0.012, 0.012), MID)
        _cyl(st, Vector3(0.066, ay + 0.012, rb - 0.03), 0.026, 0.011, 0.011, BLACK, true, 8)
    if p.get("bipod", false):
        var bz: float = rf - hg * 0.55
        for s in [-1.0, 1.0]:
            _box(st, Vector3(0.022 * s, ay - 0.085, bz - 0.02), Vector3(0.008, 0.10, 0.01), METAL, 18.0)
    if p.get("foregrip", false):
        _box(st, Vector3(0, ay - 0.075, rf - hg * 0.55), Vector3(0.026, 0.07, 0.03), BLACK, -8.0)
    return {"muzzle": Vector3(0, ay + 0.002, muz), "support": Vector3(0, ay - 0.18, rf - hg * 0.5)}


# ---------------------------------------------------------------- pistolas
static func _pistol(st: SurfaceTool, p: Dictionary) -> Dictionary:
    var ay: float = p["ay"]
    var ln: float = p["L"]
    var sh: float = p["sh"]
    var zc: float = 0.045 - ln * 0.5
    _box(st, Vector3(0, ay, zc), Vector3(0.028, sh, ln), p["slide"])
    _box(st, Vector3(0, ay + sh * 0.5 + 0.004, zc), Vector3(0.012, 0.008, ln - 0.04), p["slide"].darkened(0.3))
    for i in range(4):
        for sx in [-1.0, 1.0]:
            _box(st, Vector3(0.015 * sx, ay, 0.03 - i * 0.012), Vector3(0.004, sh * 0.8, 0.005), BLACK)
    _box(st, Vector3(0, ay - sh * 0.5 - 0.012, zc + 0.01), Vector3(0.026, 0.022, ln - 0.03), p["frame"])
    _box(st, Vector3(0, ay - 0.075, 0.012), Vector3(0.03, 0.115, 0.042), p["grip"], -9.0)
    _box(st, Vector3(0, ay - sh * 0.5 - 0.035, -0.045), Vector3(0.012, 0.01, 0.055), p["frame"].darkened(0.2))
    _box(st, Vector3(0, ay - 0.03, 0.0), Vector3(0.01, 0.03, 0.01), BLACK)
    if float(p["mag"]) > 0.0:
        var mgl: float = float(p["mag"])
        _box(st, Vector3(0, ay - 0.135 - mgl * 0.5 + 0.02, 0.0), Vector3(0.03, 0.014 + mgl, 0.044), BLACK, -9.0)
    else:
        _box(st, Vector3(0, ay - 0.135, 0.0), Vector3(0.032, 0.012, 0.046), BLACK, -9.0)
    var zf: float = 0.045 - ln
    _box(st, Vector3(0, ay + sh * 0.5 + 0.008, zf + 0.012), Vector3(0.007, 0.012, 0.008), BLACK)
    _box(st, Vector3(0, ay + sh * 0.5 + 0.008, 0.03), Vector3(0.016, 0.012, 0.008), BLACK)
    var muz: float = zf
    if p.get("comp", false):
        _box(st, Vector3(0, ay + 0.0, zf - 0.012), Vector3(0.03, sh * 0.9, 0.026), METAL)
        muz = zf - 0.026
    else:
        _cyl(st, Vector3(0, ay, zf - 0.008), 0.02, 0.009, 0.009, METAL, false, 8)
        muz = zf - 0.018
    return {"muzzle": Vector3(0, ay, muz), "support": Vector3(-0.045, -0.035, -0.015)}


static func _revolver(st: SurfaceTool) -> Dictionary:
    var ay := 0.075
    _box(st, Vector3(0, ay - 0.012, 0.0), Vector3(0.028, 0.06, 0.1), SILVER)                   # armação
    _cyl(st, Vector3(0, ay, -0.045), 0.062, 0.031, 0.031, LIGHT, false, 12)                   # tambor
    for i in range(6):
        var a: float = TAU * i / 6.0
        _cyl(st, Vector3(cos(a) * 0.019, ay + sin(a) * 0.019, -0.078), 0.008, 0.006, 0.006, METAL, false, 6)
    _cyl(st, Vector3(0, ay + 0.012, -0.145), 0.14, 0.0125, 0.0125, SILVER, false, 10)          # cano
    _box(st, Vector3(0, ay - 0.012, -0.135), Vector3(0.022, 0.026, 0.12), SILVER.darkened(0.12))  # luva inferior
    _box(st, Vector3(0, ay + 0.027, -0.145), Vector3(0.012, 0.008, 0.13), METAL)               # alça de mira
    _box(st, Vector3(0, ay + 0.036, -0.205), Vector3(0.008, 0.014, 0.01), METAL)
    _box(st, Vector3(0, ay + 0.034, 0.045), Vector3(0.012, 0.03, 0.022), METAL, 25.0)          # cão
    _box(st, Vector3(0, ay - 0.082, 0.025), Vector3(0.03, 0.12, 0.042), WOOD, -12.0)           # cabo
    _box(st, Vector3(0, ay - 0.145, 0.032), Vector3(0.034, 0.012, 0.046), DWOOD, -12.0)
    _box(st, Vector3(0, ay - 0.05, -0.03), Vector3(0.012, 0.01, 0.06), SILVER)
    return {"muzzle": Vector3(0, ay + 0.012, -0.218), "support": Vector3(-0.045, -0.035, -0.015)}


# ---------------------------------------------------------------- escopeta de dois canos
static func _double(st: SurfaceTool) -> Dictionary:
    var ay := 0.099
    for s in [-1.0, 1.0]:
        _cyl(st, Vector3(0.0135 * s, ay, -0.30), 0.55, 0.0135, 0.0135, MID, false, 10)
        _cyl(st, Vector3(0.0135 * s, ay, -0.585), 0.014, 0.0155, 0.0155, METAL, false, 10)
    _box(st, Vector3(0, ay + 0.014, -0.30), Vector3(0.012, 0.008, 0.52), SILVER)             # ventilação
    _box(st, Vector3(0, ay, 0.0), Vector3(0.056, 0.07, 0.15), SILVER.darkened(0.15))          # caixa
    _box(st, Vector3(0, ay + 0.04, 0.04), Vector3(0.012, 0.016, 0.03), METAL)                  # alavanca
    _box(st, Vector3(0, ay - 0.03, -0.20), Vector3(0.05, 0.05, 0.19), WOOD)                    # antebraço
    _box(st, Vector3(0, ay - 0.065, 0.02), Vector3(0.034, 0.11, 0.04), DWOOD, -14.0)           # empunhadura
    _box(st, Vector3(0, ay - 0.04, -0.045), Vector3(0.016, 0.012, 0.09), METAL)
    _box(st, Vector3(0, ay - 0.012, 0.21), Vector3(0.04, 0.085, 0.22), WOOD, 5.0)              # coronha
    _box(st, Vector3(0, ay - 0.02, 0.33), Vector3(0.044, 0.11, 0.02), BLACK, 5.0)
    _cyl(st, Vector3(0, ay + 0.032, -0.57), 0.01, 0.007, 0.007, BRASS, false, 6)                # massa de mira
    return {"muzzle": Vector3(0, ay, -0.595), "support": Vector3(0.0, -0.045, -0.16)}


# ---------------------------------------------------------------- API
const IDS := ["knife", "machete", "bat", "axe", "katana", "hammer", "crowbar", "spear", "pan", "revolver", "deagle", "mpistol", "smg", "ak", "burst", "dmr", "sniper", "lmg", "autosg", "doublesg"]


static func has_model(id: String) -> bool:
    return id in IDS


# devolve {"mesh": ArrayMesh, "muzzle": Vector3, "support": Vector3}
static func build_data(id: String) -> Dictionary:
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var geo := {}
    if LONG.has(id):
        geo = _long(st, LONG[id])
    elif PISTOL.has(id):
        geo = _pistol(st, PISTOL[id])
    elif id == "revolver":
        geo = _revolver(st)
    elif id == "doublesg":
        geo = _double(st)
    elif id in MELEE_IDS:
        geo = _melee(st, id)
    else:
        return {}
    geo["mesh"] = st.commit()
    return geo


static func _material() -> SpatialMaterial:
    var m := SpatialMaterial.new()
    m.vertex_color_use_as_albedo = true
    m.roughness = 0.55
    m.metallic = 0.25
    m.params_cull_mode = SpatialMaterial.CULL_BACK
    return m


# nó pronto (Spatial > MeshInstance); malha e material são compartilhados entre as instâncias
static func build(id: String) -> Spatial:
    var cache: Dictionary
    if Engine.has_meta("wm_cache"):
        cache = Engine.get_meta("wm_cache")
    else:
        cache = {}
        Engine.set_meta("wm_cache", cache)
    if not cache.has(id):
        var d: Dictionary = build_data(id)
        if d.empty():
            return null
        cache[id] = [d["mesh"], _material()]
    var root := Spatial.new()
    var mi := MeshInstance.new()
    mi.mesh = cache[id][0]
    mi.material_override = cache[id][1]
    root.add_child(mi)
    return root
