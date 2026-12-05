extends Reference
# Gerador de personagens v3: UMA malha com pele ligada a um esqueleto de 25 ossos
# (clavículas, dedos, polegar e pontas dos pés, além da coluna e membros). A roupa vem do "outfit"
# (ver wardrobe.gd): cada peça (cabelo, chapéu, blusa, calça, calçado, luvas, mochila, rosto) é um estilo + cor.
# Nas articulações os vértices recebem peso de DOIS ossos (pele suave, sem "quebrar" a malha ao dobrar).

const BONES := [
    ["Hips", -1, Vector3(0, 0.842, 0)], ["Spine", 0, Vector3(0, 0.12, 0)], ["Chest", 1, Vector3(0, 0.175, 0)],
    ["Neck", 2, Vector3(0, 0.284, -0.011)], ["Head", 3, Vector3(0, 0.087, 0.011)],
    ["Clavicle_L", 2, Vector3(0.06, 0.20, 0)], ["UpperArm_L", 5, Vector3(0.148, 0.008, 0)], ["LowerArm_L", 6, Vector3(0.215, -0.022, 0)],
    ["Hand_L", 7, Vector3(0.225, -0.027, 0)], ["Fingers_L", 8, Vector3(0.05, -0.004, 0.004)], ["Thumb_L", 8, Vector3(0.012, 0.006, 0.03)],
    ["Clavicle_R", 2, Vector3(-0.06, 0.20, 0)], ["UpperArm_R", 11, Vector3(-0.148, 0.008, 0)], ["LowerArm_R", 12, Vector3(-0.215, -0.022, 0)],
    ["Hand_R", 13, Vector3(-0.225, -0.027, 0)], ["Fingers_R", 14, Vector3(-0.05, -0.004, 0.004)], ["Thumb_R", 14, Vector3(-0.012, 0.006, 0.03)],
    ["UpperLeg_L", 0, Vector3(0.109, -0.033, 0)], ["LowerLeg_L", 17, Vector3(0.005, -0.372, -0.011)], ["Foot_L", 18, Vector3(0, -0.328, -0.022)],
    ["Toes_L", 19, Vector3(0, -0.075, 0.078)],
    ["UpperLeg_R", 0, Vector3(-0.109, -0.033, 0)], ["LowerLeg_R", 21, Vector3(-0.005, -0.372, -0.011)], ["Foot_R", 22, Vector3(0, -0.328, -0.022)],
    ["Toes_R", 23, Vector3(0, -0.075, 0.078)]]

# articulações com mistura de pesos: [osso pai, osso filho, raio da mistura]
const JOINTS := [["Hips", "Spine", 0.075], ["Spine", "Chest", 0.08], ["Chest", "Neck", 0.05], ["Neck", "Head", 0.05],
    ["Chest", "Clavicle_L", 0.05, Vector3(1, 0, 0), 0.7], ["Clavicle_L", "UpperArm_L", 0.055], ["UpperArm_L", "LowerArm_L", 0.07], ["LowerArm_L", "Hand_L", 0.04],
    ["Hand_L", "Fingers_L", 0.02],
    ["Chest", "Clavicle_R", 0.05, Vector3(-1, 0, 0), 0.7], ["Clavicle_R", "UpperArm_R", 0.055], ["UpperArm_R", "LowerArm_R", 0.07], ["LowerArm_R", "Hand_R", 0.04],
    ["Hand_R", "Fingers_R", 0.02],
    ["Hips", "UpperLeg_L", 0.06, Vector3(0, -1, 0)], ["UpperLeg_L", "LowerLeg_L", 0.08], ["LowerLeg_L", "Foot_L", 0.045], ["Foot_L", "Toes_L", 0.025],
    ["Hips", "UpperLeg_R", 0.06, Vector3(0, -1, 0)], ["UpperLeg_R", "LowerLeg_R", 0.08], ["LowerLeg_R", "Foot_R", 0.045], ["Foot_R", "Toes_R", 0.025]]

# estilo de cada personagem
const STYLES := {
    "Kael": {"skin": Color(0.96, 0.80, 0.70), "hair": Color(0.93, 0.93, 0.96), "hs": "spiky", "suit": Color(0.10, 0.10, 0.12), "accent": Color(0.78, 0.10, 0.12), "pants": Color(0.12, 0.12, 0.14), "boot": Color(0.07, 0.07, 0.08), "glove": Color(0.75, 0.10, 0.12), "eye": Color(0.85, 0.15, 0.15), "pack": Color(0.60, 0.09, 0.10)},
    "Raven": {"skin": Color(0.84, 0.66, 0.55), "hair": Color(0.10, 0.08, 0.16), "hs": "long", "suit": Color(0.14, 0.17, 0.30), "accent": Color(0.50, 0.25, 0.72), "pants": Color(0.10, 0.11, 0.18), "boot": Color(0.06, 0.06, 0.10), "glove": Color(0.35, 0.18, 0.55), "eye": Color(0.70, 0.40, 0.95), "pack": Color(0.20, 0.14, 0.34)},
    "Rex": {"skin": Color(0.78, 0.58, 0.44), "hair": Color(0.20, 0.14, 0.09), "hs": "helmet", "suit": Color(0.30, 0.38, 0.22), "accent": Color(0.40, 0.33, 0.22), "pants": Color(0.34, 0.33, 0.22), "boot": Color(0.18, 0.14, 0.09), "glove": Color(0.22, 0.20, 0.14), "eye": Color(0.20, 0.14, 0.09), "pack": Color(0.42, 0.36, 0.24), "helm": Color(0.28, 0.34, 0.20)},
    "Nova": {"skin": Color(0.97, 0.82, 0.74), "hair": Color(0.96, 0.84, 0.42), "hs": "ponytail", "suit": Color(0.78, 0.82, 0.88), "accent": Color(0.20, 0.72, 0.88), "pants": Color(0.30, 0.34, 0.44), "boot": Color(0.18, 0.20, 0.28), "glove": Color(0.20, 0.62, 0.80), "eye": Color(0.15, 0.62, 0.90), "pack": Color(0.40, 0.46, 0.58)},
    "Blaze": {"skin": Color(0.90, 0.68, 0.52), "hair": Color(0.92, 0.38, 0.10), "hs": "spiky", "suit": Color(0.88, 0.40, 0.10), "accent": Color(0.20, 0.14, 0.12), "pants": Color(0.22, 0.17, 0.15), "boot": Color(0.10, 0.07, 0.06), "glove": Color(0.20, 0.14, 0.12), "eye": Color(0.98, 0.78, 0.15), "pack": Color(0.55, 0.22, 0.08)},
    "Jade": {"skin": Color(0.88, 0.70, 0.56), "hair": Color(0.07, 0.09, 0.08), "hs": "bun", "suit": Color(0.10, 0.45, 0.30), "accent": Color(0.85, 0.75, 0.30), "pants": Color(0.09, 0.14, 0.12), "boot": Color(0.06, 0.09, 0.08), "glove": Color(0.60, 0.50, 0.18), "eye": Color(0.20, 0.80, 0.50), "pack": Color(0.07, 0.28, 0.20)},
    "Neon": {"skin": Color(0.93, 0.77, 0.69), "hair": Color(0.15, 0.80, 0.95), "hs": "spiky", "suit": Color(0.14, 0.10, 0.22), "accent": Color(0.95, 0.20, 0.65), "pants": Color(0.10, 0.08, 0.16), "boot": Color(0.95, 0.20, 0.65), "glove": Color(0.15, 0.80, 0.95), "eye": Color(0.95, 0.20, 0.65), "pack": Color(0.30, 0.12, 0.45)}}

const NAMES := ["Kael", "Raven", "Rex", "Nova", "Blaze", "Jade", "Neon"]

var g := {}                     # osso → posição global de repouso
var idx := {}                   # osso → índice
var vs := PoolVector3Array()
var ns := PoolVector3Array()
var cs := PoolColorArray()
var bs := PoolIntArray()
var ws := PoolRealArray()
var ids := PoolIntArray()


# spec = "Nome" ou "Nome@chave=valor;chave=valor" (ver wardrobe.gd)
static func build(spec: String) -> Spatial:
    var gen = load("res://char_gen.gd").new()
    return gen._make(spec)


func _make(spec: String) -> Spatial:
    var W = load("res://wardrobe.gd")
    var parts: PoolStringArray = spec.split("@")
    var char_name: String = parts[0]
    var o: Dictionary = W.base_for(char_name)
    if parts.size() > 1:
        o = W.apply_code(o, parts[1])
    var root := Spatial.new()
    root.name = "Model"
    var sk := Skeleton.new()
    sk.name = "Skeleton"
    root.add_child(sk)
    for i in range(BONES.size()):
        var b: Array = BONES[i]
        sk.add_bone(b[0])
        sk.set_bone_parent(i, b[1])
        sk.set_bone_rest(i, Transform(Basis(), b[2]))
        idx[b[0]] = i
        g[b[0]] = b[2] + (g[BONES[b[1]][0]] if b[1] >= 0 else Vector3.ZERO)
    for i in range(BONES.size()):
        sk.set_bone_pose(i, Transform(Basis(), BONES[i][2]))
    _body(o)
    _smooth()
    var arr := []
    arr.resize(ArrayMesh.ARRAY_MAX)
    arr[ArrayMesh.ARRAY_VERTEX] = vs
    arr[ArrayMesh.ARRAY_NORMAL] = ns
    arr[ArrayMesh.ARRAY_COLOR] = cs
    arr[ArrayMesh.ARRAY_BONES] = bs
    arr[ArrayMesh.ARRAY_WEIGHTS] = ws
    arr[ArrayMesh.ARRAY_INDEX] = ids
    var mesh := ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
    var m := SpatialMaterial.new()
    m.vertex_color_use_as_albedo = true
    mesh.surface_set_material(0, m)
    var mi := MeshInstance.new()
    mi.name = "Body"
    mi.mesh = mesh
    sk.add_child(mi)
    var skin := Skin.new()
    for i in range(BONES.size()):
        skin.add_bind(i, Transform(Basis(), g[BONES[i][0]]).affine_inverse())
    mi.skin = skin
    mi.skeleton = NodePath("..")
    mi.extra_cull_margin = 0.5
    var ap := AnimationPlayer.new()
    ap.name = "AnimationPlayer"
    root.add_child(ap)
    _anims(ap, sk)
    return root


# mistura os pesos de vértices perto de cada articulação entre o osso dono e o vizinho (50/50 na articulação)
func _smooth() -> void:
    var by_bone := {}
    for j in JOINTS:
        var pi: int = idx[j[0]]
        var ci: int = idx[j[1]]
        var a: Vector3 = (g[j[1]] - g[j[0]]).normalized()
        if j.size() > 3:
            a = j[3]
        var cap: float = 1.0
        if j.size() > 4:
            cap = j[4]
        var rec := [pi, ci, a, g[j[1]], float(j[2]), cap]
        by_bone[pi] = by_bone.get(pi, [])
        by_bone[pi].append(rec)
        by_bone[ci] = by_bone.get(ci, [])
        by_bone[ci].append(rec)
    for v in range(vs.size()):
        var b0: int = bs[v * 4]
        if not by_bone.has(b0):
            continue
        var best_u := 2.0
        var best: Array = []
        for jt in by_bone[b0]:
            var u: float = abs((vs[v] - jt[3]).dot(jt[2])) / jt[4]
            if u < 1.0 and u < best_u:
                best_u = u
                best = jt
        if best.empty():
            continue
        var x: float = 1.0 - best_u
        var other_w: float = 0.5 * x * x * (3.0 - 2.0 * x) * best[5]
        var other: int = best[1] if b0 == best[0] else best[0]
        bs[v * 4 + 1] = other
        ws[v * 4] = 1.0 - other_w
        ws[v * 4 + 1] = other_w


# ------------------------------------------------------------------ primitivas
func _push(pos: Vector3, n: Vector3, col: Color, bone: int) -> int:
    vs.append(pos)
    ns.append(n.normalized() if n.length() > 0.0001 else Vector3.UP)
    cs.append(col)
    bs.append(bone); bs.append(0); bs.append(0); bs.append(0)
    ws.append(1.0); ws.append(0.0); ws.append(0.0); ws.append(0.0)
    return vs.size() - 1


func _spow(v: float, p: float) -> float:
    return sign(v) * pow(abs(v), p)


# elipsoide arredondado; sq = 1 esfera, > 1 mais "quadrado"
func blob(bone: String, c: Vector3, r: Vector3, col: Color, sq: float = 1.0, sides: int = 10, rings: int = 6) -> void:
    var bi: int = idx[bone]
    var p: float = 1.0 / sq
    var base: int = vs.size()
    for i in range(rings + 1):
        var ph: float = -PI * 0.5 + PI * float(i) / float(rings)
        for j in range(sides):
            var th: float = TAU * float(j) / float(sides)
            var cp: float = _spow(cos(ph), p)
            var x: float = r.x * cp * _spow(cos(th), p)
            var y: float = r.y * _spow(sin(ph), p)
            var z: float = r.z * cp * _spow(sin(th), p)
            var shade: float = 0.9 + 0.1 * clamp(y / max(r.y, 0.001), -1.0, 1.0)
            _push(c + Vector3(x, y, z), Vector3(x / (r.x * r.x), y / (r.y * r.y), z / (r.z * r.z)), Color(col.r * shade, col.g * shade, col.b * shade), bi)
    for i in range(rings):
        for j in range(sides):
            var a: int = base + i * sides + j
            var b: int = base + i * sides + (j + 1) % sides
            var c2: int = base + (i + 1) * sides + j
            var d: int = base + (i + 1) * sides + (j + 1) % sides
            ids.append(a); ids.append(b); ids.append(c2)
            ids.append(b); ids.append(d); ids.append(c2)


# cápsula afunilada de a até b (raios ra → rb)
func capsule(bone: String, a: Vector3, b: Vector3, ra: float, rb: float, col: Color, sides: int = 8) -> void:
    var bi: int = idx[bone]
    var ax: Vector3 = b - a
    var ln: float = ax.length()
    var d: Vector3 = ax / ln
    var u: Vector3 = d.cross(Vector3(0, 0, 1))
    if u.length() < 0.1:
        u = d.cross(Vector3(1, 0, 0))
    u = u.normalized()
    var v: Vector3 = d.cross(u).normalized()
    # [distância ao longo do eixo, raio, normal axial]
    var rings := [[-ra, 0.0, -1.0], [-ra * 0.72, ra * 0.7, -0.7], [0.0, ra, 0.0], [ln, rb, 0.0], [ln + rb * 0.72, rb * 0.7, 0.7], [ln + rb, 0.0, 1.0]]
    var base: int = vs.size()
    for rg in rings:
        for j in range(sides):
            var th: float = TAU * float(j) / float(sides)
            var rad: Vector3 = u * cos(th) + v * sin(th)
            var pos: Vector3 = a + d * rg[0] + rad * rg[1]
            var shade: float = 0.92 + 0.08 * rad.y
            _push(pos, rad * (1.0 - abs(rg[2])) + d * rg[2], Color(col.r * shade, col.g * shade, col.b * shade), bi)
    for i in range(rings.size() - 1):
        for j in range(sides):
            var p0: int = base + i * sides + j
            var p1: int = base + i * sides + (j + 1) % sides
            var p2: int = base + (i + 1) * sides + j
            var p3: int = base + (i + 1) * sides + (j + 1) % sides
            ids.append(p0); ids.append(p2); ids.append(p1)
            ids.append(p1); ids.append(p2); ids.append(p3)


# tubo por seções: anéis = [posição, raio_u, raio_v, osso, cor]; hint define a direção do raio_v
func tube(rings: Array, hint: Vector3, sides: int = 10, sq: float = 1.0, cap0: bool = true, cap1: bool = true) -> void:
    var n: int = rings.size()
    var base: int = vs.size()
    var p: float = 1.0 / sq
    var tans := []
    for i in range(n):
        tans.append((rings[min(i + 1, n - 1)][0] - rings[max(i - 1, 0)][0]).normalized())
    for i in range(n):
        var r: Array = rings[i]
        var t: Vector3 = tans[i]
        var u: Vector3 = t.cross(hint)
        if u.length() < 0.1:
            u = t.cross(Vector3(1, 0, 0))
        u = u.normalized()
        var v: Vector3 = t.cross(u).normalized()
        var ru: float = r[1]
        var rv: float = r[2]
        var bi: int = idx[r[3]]
        var col: Color = r[4]
        var dr: float = 0.0
        if n > 1:
            var a: Array = rings[max(i - 1, 0)]
            var b: Array = rings[min(i + 1, n - 1)]
            var dl: float = max((b[0] - a[0]).length(), 0.0001)
            dr = ((b[1] + b[2]) - (a[1] + a[2])) * 0.5 / dl
        for j in range(sides):
            var th: float = TAU * float(j) / float(sides)
            var cx: float = _spow(cos(th), p)
            var sz: float = _spow(sin(th), p)
            var off: Vector3 = u * (cx * ru) + v * (sz * rv)
            var nr: Vector3 = (u * (cx / max(ru, 0.001)) + v * (sz / max(rv, 0.001))).normalized()
            var nn: Vector3 = nr - t * dr
            var shade: float = 0.9 + 0.1 * clamp(off.normalized().y, -1.0, 1.0)
            _push(r[0] + off, nn, Color(col.r * shade, col.g * shade, col.b * shade), bi)
    for i in range(n - 1):
        for j in range(sides):
            var p0: int = base + i * sides + j
            var p1: int = base + i * sides + (j + 1) % sides
            var p2: int = base + (i + 1) * sides + j
            var p3: int = base + (i + 1) * sides + (j + 1) % sides
            _tri(p0, p2, p1)
            _tri(p1, p2, p3)
    if cap0:
        _cap(rings[0], -tans[0], base, sides, true)
    if cap1:
        _cap(rings[n - 1], tans[n - 1], base + (n - 1) * sides, sides, false)


func _tri(a: int, b: int, c: int) -> void:
    ids.append(a)
    ids.append(b)
    ids.append(c)


func _cap(r: Array, nrm: Vector3, first: int, sides: int, start: bool) -> void:
    var bi: int = idx[r[3]]
    var c: int = _push(r[0], nrm, r[4], bi)
    for j in range(sides):
        var a: int = first + j
        var b: int = first + (j + 1) % sides
        # a ordem dos vértices é escolhida pela direção da normal
        var ta: Vector3 = vs[a] - vs[c]
        var tb: Vector3 = vs[b] - vs[c]
        if ta.cross(tb).dot(nrm) >= 0.0:
            _tri(c, a, b)
        else:
            _tri(c, b, a)


# ------------------------------------------------------------------ corpo
func _lc(c: Color, a: float = 0.22) -> Color:
    return c.lightened(a)


func _body(o: Dictionary) -> void:
    var skin: Color = o["skin"]
    var hair: Color = o["hairc"]
    var top: Color = _lc(o["topc"])
    var acc: Color = o["accent"]
    var pants: Color = _lc(o["pantsc"])
    var boot: Color = _lc(o["bootc"], 0.15)
    var glove: Color = o["glovec"]
    var packc: Color = o["packc"]
    var hatc: Color = o["hatc"]
    var dark := Color(0.17, 0.17, 0.20)
    var tk: String = o["top"]
    var pk: String = o["pants"]
    var bk: String = o["boots"]
    var gk: String = o["gloves"]
    # ---- tronco (modelado em seções: quadril, cintura fina, peito largo, ombros inclinados)
    var tl: Array = [[Vector3(0, 0.735, 0), 0.122, 0.092, "Hips", pants], [Vector3(0, 0.80, 0), 0.172, 0.108, "Hips", pants],
        [Vector3(0, 0.875, 0), 0.165, 0.106, "Hips", pants], [Vector3(0, 0.908, 0), 0.160, 0.102, "Hips", pants]]
    tube(tl, Vector3(0, 0, 1), 12, 1.0, true, false)
    tube([[Vector3(0, 0.893, 0), 0.169, 0.110, "Hips", dark], [Vector3(0, 0.93, 0), 0.164, 0.106, "Spine", dark]], Vector3(0, 0, 1), 12, 1.0, false, false)
    var tu: Array = [[Vector3(0, 0.928, 0), 0.157, 0.101, "Spine", top], [Vector3(0, 0.98, 0), 0.142, 0.093, "Spine", top],
        [Vector3(0, 1.06, 0), 0.148, 0.097, "Spine", top], [Vector3(0, 1.14, 0.004), 0.170, 0.107, "Chest", top],
        [Vector3(0, 1.22, 0.008), 0.190, 0.115, "Chest", top], [Vector3(0, 1.29, 0.008), 0.200, 0.119, "Chest", top],
        [Vector3(0, 1.355, 0.002), 0.190, 0.108, "Chest", top], [Vector3(0, 1.40, -0.004), 0.150, 0.088, "Chest", top],
        [Vector3(0, 1.43, -0.008), 0.085, 0.062, "Chest", top]]
    tube(tu, Vector3(0, 0, 1), 12, 1.0, false, true)
    match tk:
        "tactical":
            blob("Chest", Vector3(0, 1.29, 0.066), Vector3(0.18, 0.14, 0.076), acc, 1.6)
            blob("Chest", Vector3(0.09, 1.16, 0.115), Vector3(0.05, 0.035, 0.03), dark, 1.5)
            blob("Chest", Vector3(-0.09, 1.16, 0.115), Vector3(0.05, 0.035, 0.03), dark, 1.5)
        "jacket":
            blob("Chest", Vector3(0, 1.26, 0.09), Vector3(0.012, 0.15, 0.05), dark, 1.3, 6, 4)       # zíper
            blob("Chest", Vector3(0, 1.405, 0.0), Vector3(0.115, 0.04, 0.09), acc, 1.3)               # gola
            blob("Chest", Vector3(0.1, 1.13, 0.1), Vector3(0.05, 0.04, 0.03), acc, 1.4)               # bolsos
            blob("Chest", Vector3(-0.1, 1.13, 0.1), Vector3(0.05, 0.04, 0.03), acc, 1.4)
        "hoodie":
            blob("Chest", Vector3(0, 1.42, -0.065), Vector3(0.105, 0.06, 0.075), top.darkened(0.12), 1.2)   # capuz
            blob("Chest", Vector3(0, 1.405, 0.03), Vector3(0.10, 0.03, 0.07), top.darkened(0.12), 1.2)
            blob("Chest", Vector3(0, 1.15, 0.1), Vector3(0.13, 0.05, 0.035), acc, 1.5)                # bolso canguru
        "tshirt":
            blob("Chest", Vector3(0, 1.30, 0.125), Vector3(0.07, 0.07, 0.022), acc, 1.2)                 # estampa
        _:
            pass
    if tk != "hoodie":
        blob("Chest", Vector3(0, 1.40, 0), Vector3(0.11, 0.04, 0.08), top if tk != "jacket" else acc, 1.2)
    if o["pack"] != "none":
        var big: bool = o["pack"] == "big"
        blob("Chest", Vector3(0, 1.28, -0.14), Vector3(0.15 if big else 0.13, 0.19 if big else 0.16, 0.09 if big else 0.075), packc, 1.5)
        if big:
            blob("Chest", Vector3(0.14, 1.2, -0.13), Vector3(0.04, 0.08, 0.05), packc.lightened(0.1), 1.4)
            blob("Chest", Vector3(-0.14, 1.2, -0.13), Vector3(0.04, 0.08, 0.05), packc.lightened(0.1), 1.4)
    tube([[Vector3(0, 1.395, -0.011), 0.054, 0.052, "Neck", skin], [Vector3(0, 1.45, -0.005), 0.046, 0.046, "Neck", skin],
        [Vector3(0, 1.50, 0.004), 0.044, 0.046, "Head", skin], [Vector3(0, 1.55, 0.02), 0.040, 0.044, "Head", skin]], Vector3(0, 0, 1), 10, 1.0, false, false)
    if o["scarf"] == "scarf":
        blob("Neck", Vector3(0, 1.43, 0.0), Vector3(0.082, 0.045, 0.08), acc, 1.2)
        blob("Chest", Vector3(0.05, 1.3, 0.1), Vector3(0.035, 0.1, 0.02), acc, 1.2)
    # ---- cabeça (crânio com queixo e maxilar)
    tube([[Vector3(0, 1.498, 0.036), 0.034, 0.042, "Head", skin], [Vector3(0, 1.522, 0.026), 0.066, 0.074, "Head", skin],
        [Vector3(0, 1.558, 0.010), 0.092, 0.097, "Head", skin], [Vector3(0, 1.61, 0.0), 0.104, 0.108, "Head", skin],
        [Vector3(0, 1.662, -0.004), 0.103, 0.108, "Head", skin], [Vector3(0, 1.706, -0.009), 0.088, 0.094, "Head", skin],
        [Vector3(0, 1.737, -0.012), 0.048, 0.056, "Head", skin]], Vector3(0, 0, 1), 14, 1.0, true, true)
    blob("Head", Vector3(0, 1.598, 0.106), Vector3(0.013, 0.016, 0.014), skin.darkened(0.07), 1.0, 6, 4)
    blob("Head", Vector3(0, 1.557, 0.094), Vector3(0.024, 0.0045, 0.006), Color(0.5, 0.22, 0.22), 1.2, 6, 3)
    for sx in [-1.0, 1.0]:
        blob("Head", Vector3(sx * 0.044, 1.626, 0.100), Vector3(0.022, 0.030, 0.013), Color(0.96, 0.96, 0.98), 1.0, 8, 4)
        blob("Head", Vector3(sx * 0.044, 1.626, 0.108), Vector3(0.0155, 0.022, 0.008), o["eyec"], 1.0, 8, 4)
        blob("Head", Vector3(sx * 0.044, 1.626, 0.112), Vector3(0.008, 0.013, 0.005), Color(0.05, 0.05, 0.07), 1.0, 6, 3)
        blob("Head", Vector3(sx * 0.046, 1.668, 0.099), Vector3(0.031, 0.006, 0.012), hair.darkened(0.5), 1.2, 6, 3)
        blob("Head", Vector3(sx * 0.105, 1.605, 0.0), Vector3(0.012, 0.027, 0.021), skin, 1.0, 8, 4)
    match o["hair"]:
        "bald":
            pass
        "short":
            blob("Head", Vector3(0, 1.662, -0.014), Vector3(0.106, 0.088, 0.116), hair, 1.1, 10, 6)
            blob("Head", Vector3(0, 1.69, 0.05), Vector3(0.098, 0.03, 0.05), hair, 1.2)
        "long":
            blob("Head", Vector3(0, 1.662, -0.014), Vector3(0.108, 0.092, 0.118), hair, 1.1, 10, 6)
            blob("Head", Vector3(0, 1.69, 0.055), Vector3(0.10, 0.035, 0.05), hair, 1.2)
            blob("Head", Vector3(0, 1.56, -0.075), Vector3(0.095, 0.15, 0.06), hair, 1.1)
            capsule("Head", Vector3(0, 1.50, -0.09), Vector3(0, 1.36, -0.10), 0.075, 0.045, hair)
        "ponytail":
            blob("Head", Vector3(0, 1.662, -0.014), Vector3(0.108, 0.092, 0.118), hair, 1.1, 10, 6)
            blob("Head", Vector3(0.02, 1.69, 0.055), Vector3(0.10, 0.035, 0.05), hair, 1.2)
            capsule("Head", Vector3(0, 1.69, -0.10), Vector3(0, 1.50, -0.19), 0.04, 0.03, hair)
            blob("Head", Vector3(0, 1.69, -0.10), Vector3(0.035, 0.035, 0.035), acc, 1.0, 6, 4)
        "bun":
            blob("Head", Vector3(0, 1.662, -0.014), Vector3(0.108, 0.092, 0.118), hair, 1.1, 10, 6)
            blob("Head", Vector3(0, 1.69, 0.055), Vector3(0.10, 0.035, 0.05), hair, 1.2)
            blob("Head", Vector3(0, 1.79, -0.05), Vector3(0.052, 0.052, 0.052), hair, 1.0, 8, 5)
        "afro":
            blob("Head", Vector3(0, 1.69, -0.02), Vector3(0.155, 0.135, 0.15), hair, 1.0, 10, 6)
        "mohawk":
            blob("Head", Vector3(0, 1.655, -0.014), Vector3(0.104, 0.082, 0.114), hair.darkened(0.35), 1.1, 10, 6)
            for k in range(5):
                var zz: float = 0.07 - k * 0.055
                blob("Head", Vector3(0, 1.735 + 0.012 * (2 - abs(k - 2)), zz), Vector3(0.022, 0.05, 0.034), hair, 1.2, 6, 4)
        _:
            blob("Head", Vector3(0, 1.662, -0.014), Vector3(0.108, 0.092, 0.118), hair, 1.1, 10, 6)
            blob("Head", Vector3(0, 1.69, 0.055), Vector3(0.10, 0.035, 0.05), hair, 1.2)
            for sp in [[0.0, 0.05, 0.0, 0.17], [0.07, 0.0, 0.1, 0.12], [-0.07, 0.0, -0.1, 0.12], [0.0, -0.07, 0.0, 0.12], [0.04, -0.05, 0.12, 0.1]]:
                var so := Vector3(sp[0], 1.73, sp[1] - 0.02)
                capsule("Head", so, so + Vector3(sp[0] * 1.2 + sp[2], sp[3], sp[1] * 1.0 - 0.02), 0.045, 0.006, hair)
    match o["hat"]:
        "helmet":
            blob("Head", Vector3(0, 1.665, -0.004), Vector3(0.118, 0.100, 0.125), hatc, 1.15, 10, 6)
            blob("Head", Vector3(0, 1.69, 0.055), Vector3(0.115, 0.022, 0.07), hatc.darkened(0.25), 1.4)
            blob("Head", Vector3(0, 1.600, -0.04), Vector3(0.115, 0.07, 0.1), hatc, 1.2)
        "cap":
            blob("Head", Vector3(0, 1.672, -0.006), Vector3(0.112, 0.088, 0.12), hatc, 1.1, 10, 6)
            blob("Head", Vector3(0, 1.668, 0.105), Vector3(0.095, 0.011, 0.07), hatc.darkened(0.2), 1.4, 8, 3)
        "beanie":
            blob("Head", Vector3(0, 1.668, -0.005), Vector3(0.116, 0.098, 0.124), hatc, 1.1, 10, 6)
            blob("Head", Vector3(0, 1.64, -0.005), Vector3(0.12, 0.022, 0.128), acc, 1.2, 10, 3)
            blob("Head", Vector3(0, 1.765, -0.005), Vector3(0.03, 0.03, 0.03), acc, 1.0, 6, 4)
        "headband":
            blob("Head", Vector3(0, 1.668, -0.002), Vector3(0.108, 0.016, 0.116), hatc, 1.2, 10, 3)
        "bandana":
            blob("Head", Vector3(0, 1.668, -0.002), Vector3(0.109, 0.02, 0.117), hatc, 1.2, 10, 3)
            blob("Head", Vector3(0, 1.66, -0.125), Vector3(0.035, 0.04, 0.02), hatc, 1.1, 6, 3)
        _:
            pass
    match o["face"]:
        "shades":
            blob("Head", Vector3(0, 1.625, 0.098), Vector3(0.088, 0.02, 0.022), Color(0.05, 0.05, 0.08), 1.5, 10, 3)
        "mask":
            blob("Head", Vector3(0, 1.572, 0.068), Vector3(0.082, 0.05, 0.065), _lc(o["topc"], 0.1), 1.3)
        "goggles":
            blob("Head", Vector3(0, 1.675, 0.0), Vector3(0.11, 0.014, 0.118), dark, 1.2, 10, 3)
            blob("Head", Vector3(0.042, 1.68, 0.104), Vector3(0.036, 0.026, 0.014), acc, 1.3, 8, 3)
            blob("Head", Vector3(-0.042, 1.68, 0.104), Vector3(0.036, 0.026, 0.014), acc, 1.3, 8, 3)
        _:
            pass
    # ---- braços e pernas (lado esquerdo = +X)
    var sleeve: float = 1.0                  # fração do braço coberta pela manga
    var long_fore := false                    # antebraço coberto
    match tk:
        "tshirt":
            sleeve = 0.42
        "tank":
            sleeve = 0.0
        "jacket", "hoodie":
            long_fore = true
    for sd in [["L", 1.0], ["R", -1.0]]:
        var n: String = sd[0]
        var sx: float = sd[1]
        var sh := Vector3(sx * 0.208, 1.345, 0.0)
        var el := Vector3(sx * 0.423, 1.323, 0.0)
        var wr := Vector3(sx * 0.648, 1.296, 0.0)
        var armc: Color = top if sleeve > 0.0 else skin
        if tk == "tactical":
            blob("Clavicle_" + n, sh + Vector3(sx * 0.012, 0.03, 0), Vector3(0.072, 0.052, 0.07), acc, 1.2)
        else:
            blob("Clavicle_" + n, sh + Vector3(sx * 0.004, 0.026, 0), Vector3(0.066, 0.05, 0.064), armc, 1.2)
        # braço (ombro → cotovelo), eixo X do lado; u = profundidade (Z), v = altura (Y)
        var ua: Array = [[sh + Vector3(-sx * 0.02, 0.0, 0), 0.058, 0.058], [sh.linear_interpolate(el, 0.28), 0.058, 0.056],
            [sh.linear_interpolate(el, 0.62), 0.051, 0.050], [el, 0.046, 0.046]]
        var cut: float = clamp(sleeve, 0.0, 1.0)
        var rings_a := []
        var rings_b := []
        for r in ua:
            var tpos: float = clamp((abs((r[0] as Vector3).x) - 0.188) / 0.235, 0.0, 1.0)
            var ring_a: Array = [r[0], r[1], r[2], "UpperArm_" + n, armc]
            rings_a.append(ring_a)
        if sleeve > 0.0 and sleeve < 0.99:
            # camiseta: manga curta, o resto do braço é pele
            var bp: Vector3 = sh.linear_interpolate(el, sleeve)
            tube([[sh + Vector3(-sx * 0.02, 0.0, 0), 0.058, 0.058, "UpperArm_" + n, top], [sh.linear_interpolate(el, sleeve * 0.55), 0.058, 0.056, "UpperArm_" + n, top],
                [bp, 0.054, 0.053, "UpperArm_" + n, top]], Vector3(0, 1, 0), 10, 1.0, true, false)
            tube([[bp, 0.050, 0.050, "UpperArm_" + n, skin], [sh.linear_interpolate(el, 0.7), 0.049, 0.048, "UpperArm_" + n, skin], [el, 0.045, 0.045, "UpperArm_" + n, skin]],
                Vector3(0, 1, 0), 10, 1.0, true, false)
        else:
            tube(rings_a, Vector3(0, 1, 0), 10, 1.0, true, false)
        blob("LowerArm_" + n, el, Vector3(0.042, 0.042, 0.042), top if sleeve >= 0.99 else skin, 1.0, 8, 4)
        # antebraço (cotovelo → punho): mais grosso perto do cotovelo
        var fc: Color = top if long_fore else skin
        var wr2: Vector3 = wr - Vector3(sx * 0.035, 0, 0)
        tube([[el, 0.046, 0.046, "LowerArm_" + n, fc], [el.linear_interpolate(wr2, 0.3), 0.048, 0.047, "LowerArm_" + n, fc],
            [el.linear_interpolate(wr2, 0.7), 0.040, 0.038, "LowerArm_" + n, fc], [wr2, 0.034, 0.033, "LowerArm_" + n, fc]], Vector3(0, 1, 0), 10, 1.0, false, true)
        if long_fore:
            tube([[wr2 - Vector3(sx * 0.03, 0, 0), 0.040, 0.040, "LowerArm_" + n, acc], [wr2 + Vector3(sx * 0.005, 0, 0), 0.040, 0.040, "LowerArm_" + n, acc]],
                Vector3(0, 1, 0), 10, 1.0, true, true)
        elif tk == "tactical":
            var b0: Vector3 = el.linear_interpolate(wr2, 0.22)
            var b1: Vector3 = el.linear_interpolate(wr2, 0.62)
            tube([[b0, 0.053, 0.052, "LowerArm_" + n, dark], [b0.linear_interpolate(b1, 0.5), 0.054, 0.053, "LowerArm_" + n, dark], [b1, 0.046, 0.045, "LowerArm_" + n, dark]],
                Vector3(0, 1, 0), 10, 1.0, true, true)
        # mão: palma + dedos + polegar
        var palm: Color = glove if gk != "none" else skin
        var fing: Color = glove if gk == "gloves" else skin
        blob("Hand_" + n, wr + Vector3(sx * 0.03, -0.004, 0), Vector3(0.05, 0.04, 0.046), palm, 1.3)
        var fg := wr + Vector3(sx * 0.05, -0.004, 0.004)
        blob("Fingers_" + n, fg + Vector3(sx * 0.03, -0.002, 0.004), Vector3(0.036, 0.027, 0.032), fing, 1.2, 8, 4)
        var th := wr + Vector3(sx * 0.012, 0.006, 0.03)
        capsule("Thumb_" + n, th, th + Vector3(sx * 0.03, -0.012, 0.018), 0.014, 0.011, palm if gk == "gloves" else skin, 6)
        # pernas
        var hp := Vector3(sx * 0.109, 0.809, 0)
        var kn := Vector3(sx * 0.114, 0.437, -0.011)
        var an := Vector3(sx * 0.114, 0.109, -0.033)
        var sl: float = 1.0
        var wid: float = 1.0
        if pk == "shorts":
            sl = 0.74
        elif pk == "jeans":
            wid = 0.93
        elif pk == "cargo":
            wid = 1.06
        var topy := Vector3(sx * 0.109, 0.83, 0)
        var tr_pants: Array = [[topy, 0.074, 0.08, "UpperLeg_" + n, pants], [hp.linear_interpolate(kn, 0.3), 0.088 * wid, 0.088 * wid, "UpperLeg_" + n, pants],
            [hp.linear_interpolate(kn, 0.7), 0.072 * wid, 0.07 * wid, "UpperLeg_" + n, pants], [kn, 0.063 * wid, 0.062 * wid, "UpperLeg_" + n, pants]]
        var low: Color = pants
        if pk == "shorts":
            var by: Vector3 = hp.linear_interpolate(kn, sl)
            tube([[topy, 0.074, 0.08, "UpperLeg_" + n, pants], [hp.linear_interpolate(kn, 0.3), 0.088, 0.088, "UpperLeg_" + n, pants], [by, 0.082, 0.082, "UpperLeg_" + n, pants]],
                Vector3(0, 0, 1), 10, 1.0, true, false)
            tube([[by, 0.07, 0.07, "UpperLeg_" + n, skin], [kn, 0.060, 0.06, "UpperLeg_" + n, skin]], Vector3(0, 0, 1), 10, 1.0, true, false)
            low = skin
        else:
            tube(tr_pants, Vector3(0, 0, 1), 10, 1.0, true, false)
        blob("LowerLeg_" + n, kn, Vector3(0.062, 0.062, 0.062) * (wid if pk != "shorts" else 0.96), low, 1.0, 8, 4)
        # canela com panturrilha atrás
        var sneak: bool = bk == "sneakers"
        var lend: Vector3 = an + Vector3(0, 0.07 if not sneak else 0.05, 0.0)
        var cw: float = wid if pk != "shorts" else 0.95
        tube([[kn, 0.062 * cw, 0.061 * cw, "LowerLeg_" + n, low], [kn.linear_interpolate(lend, 0.25) + Vector3(0, 0, -0.012), 0.064 * cw, 0.068 * cw, "LowerLeg_" + n, low],
            [kn.linear_interpolate(lend, 0.7), 0.054 * cw, 0.052 * cw, "LowerLeg_" + n, low], [lend, 0.05 * cw, 0.05 * cw, "LowerLeg_" + n, low]], Vector3(0, 0, 1), 10, 1.0, false, true)
        if pk == "cargo":
            blob("LowerLeg_" + n, kn + Vector3(0, 0.012, 0.052), Vector3(0.052, 0.05, 0.03), acc, 1.4)
        if pk == "jeans":
            blob("LowerLeg_" + n, an + Vector3(0, 0.075, 0), Vector3(0.056, 0.012, 0.056), pants.darkened(0.15), 1.4, 8, 3)
        var heavy: bool = bk == "heavy"
        var sole: Color = dark
        if sneak:
            sole = Color(0.93, 0.93, 0.96)
        if not sneak:
            var bw: float = 0.066 if heavy else 0.059
            tube([[an + Vector3(0, 0.115, 0), bw, bw + 0.002, "LowerLeg_" + n, boot], [an + Vector3(0, 0.06, 0), bw + 0.002, bw + 0.004, "LowerLeg_" + n, boot],
                [an + Vector3(0, 0.0, 0), bw + 0.002, bw + 0.006, "LowerLeg_" + n, boot]], Vector3(0, 0, 1), 10, 1.0, true, false)
            tube([[an + Vector3(0, 0.115, 0), bw + 0.006, bw + 0.008, "LowerLeg_" + n, boot.darkened(0.15)], [an + Vector3(0, 0.1, 0), bw + 0.006, bw + 0.008, "LowerLeg_" + n, boot.darkened(0.15)]],
                Vector3(0, 0, 1), 10, 1.0, false, false)
        elif pk != "shorts":
            tube([[an + Vector3(0, 0.05, 0), 0.05, 0.05, "LowerLeg_" + n, pants], [an, 0.052, 0.054, "LowerLeg_" + n, pants]], Vector3(0, 0, 1), 10, 1.0, false, false)
        else:
            tube([[an + Vector3(0, 0.05, 0), 0.05, 0.05, "LowerLeg_" + n, Color(0.93, 0.93, 0.96)], [an, 0.052, 0.054, "LowerLeg_" + n, Color(0.93, 0.93, 0.96)]],
                Vector3(0, 0, 1), 10, 1.0, false, false)
        var fw: float = 0.072 if heavy else 0.064
        var fh: float = 0.05 if sneak else 0.054
        blob("Foot_" + n, an + Vector3(0, -0.052, 0.028), Vector3(fw, fh, 0.098), boot, 1.4, 10, 5)
        blob("Foot_" + n, an + Vector3(0, -0.098, 0.022), Vector3(fw + 0.003, 0.014 if heavy or sneak else 0.012, 0.102), sole, 1.6, 10, 3)
        var tp := an + Vector3(0, -0.075, 0.078)
        blob("Toes_" + n, tp + Vector3(0, 0.008, 0.03), Vector3(fw - 0.002, fh - 0.018, 0.05), boot, 1.4, 10, 5)
        blob("Toes_" + n, tp + Vector3(0, -0.023, 0.03), Vector3(fw, 0.012 if not sneak and not heavy else 0.014, 0.052), sole, 1.6, 10, 3)
        if sneak:
            blob("Foot_" + n, an + Vector3(sx * 0.062, -0.05, 0.03), Vector3(0.008, 0.02, 0.055), acc, 1.3, 6, 3)


# ------------------------------------------------------------------ animações
func _anims(ap: AnimationPlayer, sk: Skeleton) -> void:
    load("res://anim_gen.gd").install(ap, sk)
