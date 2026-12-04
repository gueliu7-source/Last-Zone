extends Reference
# Gerador de personagens em código: UMA malha com pele (skin) ligada a um esqueleto de 17 ossos.
# Formas arredondadas (low poly, normais suaves → contorno fino sem falhas), cores nos vértices.
# As animações-base (idle/run/shoot/death) vêm de base_anims.json; o resto é montado pelo anim_extra.gd.

const BONES := [
    ["Hips", -1, Vector3(0, 0.842, 0)], ["Spine", 0, Vector3(0, 0.12, 0)], ["Chest", 1, Vector3(0, 0.175, 0)],
    ["Neck", 2, Vector3(0, 0.284, -0.011)], ["Head", 3, Vector3(0, 0.087, 0.011)],
    ["UpperArm_L", 2, Vector3(0.208, 0.208, 0)], ["LowerArm_L", 5, Vector3(0.164, -0.022, 0)], ["Hand_L", 6, Vector3(0.175, -0.027, 0)],
    ["UpperArm_R", 2, Vector3(-0.208, 0.208, 0)], ["LowerArm_R", 8, Vector3(-0.164, -0.022, 0)], ["Hand_R", 9, Vector3(-0.175, -0.027, 0)],
    ["UpperLeg_L", 0, Vector3(0.109, -0.033, 0)], ["LowerLeg_L", 11, Vector3(0.005, -0.372, -0.011)], ["Foot_L", 12, Vector3(0, -0.328, -0.022)],
    ["UpperLeg_R", 0, Vector3(-0.109, -0.033, 0)], ["LowerLeg_R", 14, Vector3(-0.005, -0.372, -0.011)], ["Foot_R", 15, Vector3(0, -0.328, -0.022)]]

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


static func build(char_name: String) -> Spatial:
    var gen = load("res://char_gen.gd").new()
    return gen._make(char_name)


func _make(char_name: String) -> Spatial:
    var st: Dictionary = STYLES.get(char_name, STYLES["Kael"])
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
    _body(st)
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
    _anims(ap)
    return root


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
func blob(bone: String, c: Vector3, r: Vector3, col: Color, sq: float = 1.0, sides: int = 8, rings: int = 5) -> void:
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
            ids.append(p0); ids.append(p1); ids.append(p2)
            ids.append(p1); ids.append(p3); ids.append(p2)


# ------------------------------------------------------------------ corpo
func _body(s: Dictionary) -> void:
    var skin: Color = s["skin"]
    var hair: Color = s["hair"]
    var suit: Color = (s["suit"] as Color).lightened(0.22)
    var acc: Color = s["accent"]
    var pants: Color = (s["pants"] as Color).lightened(0.22)
    var boot: Color = (s["boot"] as Color).lightened(0.15)
    var glove: Color = s["glove"]
    var dark := Color(0.17, 0.17, 0.20)
    # tronco
    blob("Hips", Vector3(0, 0.84, 0), Vector3(0.165, 0.10, 0.11), pants, 1.3)
    blob("Hips", Vector3(0, 0.905, 0), Vector3(0.17, 0.03, 0.115), dark, 1.5)
    capsule("Spine", Vector3(0, 0.90, 0), Vector3(0, 1.07, 0), 0.125, 0.13, suit)
    blob("Chest", Vector3(0, 1.27, 0), Vector3(0.20, 0.16, 0.12), suit, 1.5)
    blob("Chest", Vector3(0, 1.29, 0.04), Vector3(0.185, 0.145, 0.09), acc, 1.6)
    blob("Chest", Vector3(0.09, 1.16, 0.115), Vector3(0.05, 0.035, 0.03), dark, 1.5)
    blob("Chest", Vector3(-0.09, 1.16, 0.115), Vector3(0.05, 0.035, 0.03), dark, 1.5)
    blob("Chest", Vector3(0, 1.28, -0.14), Vector3(0.13, 0.16, 0.075), s["pack"], 1.5)
    blob("Chest", Vector3(0, 1.40, 0), Vector3(0.11, 0.04, 0.08), suit, 1.2)
    capsule("Neck", Vector3(0, 1.40, -0.011), Vector3(0, 1.47, 0), 0.048, 0.045, skin)
    # cabeça
    blob("Head", Vector3(0, 1.615, 0), Vector3(0.100, 0.118, 0.108), skin, 1.1, 10, 6)
    blob("Head", Vector3(0, 1.55, 0.025), Vector3(0.075, 0.05, 0.075), skin, 1.2)
    for sx in [-1.0, 1.0]:
        blob("Head", Vector3(sx * 0.042, 1.622, 0.100), Vector3(0.019, 0.027, 0.012), s["eye"], 1.0, 6, 4)
        blob("Head", Vector3(sx * 0.042, 1.626, 0.104), Vector3(0.007, 0.012, 0.01), Color(0.05, 0.05, 0.07), 1.0, 5, 3)
        blob("Head", Vector3(sx * 0.044, 1.662, 0.098), Vector3(0.027, 0.006, 0.012), hair.darkened(0.5), 1.2, 6, 3)
        blob("Head", Vector3(sx * 0.103, 1.605, 0.0), Vector3(0.012, 0.025, 0.02), skin, 1.0, 6, 3)
    match s["hs"]:
        "helmet":
            var hc: Color = s["helm"]
            blob("Head", Vector3(0, 1.665, -0.004), Vector3(0.118, 0.100, 0.125), hc, 1.15, 10, 6)
            blob("Head", Vector3(0, 1.69, 0.055), Vector3(0.115, 0.022, 0.07), hc.darkened(0.25), 1.4)
            blob("Head", Vector3(0, 1.600, -0.04), Vector3(0.115, 0.07, 0.1), hc, 1.2)
        "long":
            blob("Head", Vector3(0, 1.662, -0.014), Vector3(0.108, 0.092, 0.118), hair, 1.1, 10, 6)
            blob("Head", Vector3(0, 1.69, 0.055), Vector3(0.10, 0.035, 0.05), hair, 1.2)
            blob("Head", Vector3(0, 1.56, -0.075), Vector3(0.095, 0.15, 0.06), hair, 1.1)
            capsule("Head", Vector3(0, 1.50, -0.09), Vector3(0, 1.36, -0.10), 0.075, 0.045, hair)
        "ponytail":
            blob("Head", Vector3(0, 1.662, -0.014), Vector3(0.108, 0.092, 0.118), hair, 1.1, 10, 6)
            blob("Head", Vector3(0.02, 1.69, 0.055), Vector3(0.10, 0.035, 0.05), hair, 1.2)
            capsule("Head", Vector3(0, 1.69, -0.10), Vector3(0, 1.50, -0.19), 0.04, 0.03, hair)
            blob("Head", Vector3(0, 1.69, -0.10), Vector3(0.035, 0.035, 0.035), s["accent"], 1.0, 6, 4)
        "bun":
            blob("Head", Vector3(0, 1.662, -0.014), Vector3(0.108, 0.092, 0.118), hair, 1.1, 10, 6)
            blob("Head", Vector3(0, 1.69, 0.055), Vector3(0.10, 0.035, 0.05), hair, 1.2)
            blob("Head", Vector3(0, 1.79, -0.05), Vector3(0.052, 0.052, 0.052), hair, 1.0, 8, 5)
        _:
            blob("Head", Vector3(0, 1.662, -0.014), Vector3(0.108, 0.092, 0.118), hair, 1.1, 10, 6)
            blob("Head", Vector3(0, 1.69, 0.055), Vector3(0.10, 0.035, 0.05), hair, 1.2)
            for sp in [[0.0, 0.05, 0.0, 0.17], [0.07, 0.0, 0.1, 0.12], [-0.07, 0.0, -0.1, 0.12], [0.0, -0.07, 0.0, 0.12], [0.04, -0.05, 0.12, 0.1]]:
                var o := Vector3(sp[0], 1.73, sp[1] - 0.02)
                capsule("Head", o, o + Vector3(sp[0] * 1.2 + sp[2], sp[3], sp[1] * 1.0 - 0.02), 0.045, 0.006, hair)
    # braços e pernas (lado esquerdo = +X)
    for sd in [["L", 1.0], ["R", -1.0]]:
        var n: String = sd[0]
        var sx: float = sd[1]
        var sh := Vector3(sx * 0.208, 1.345, 0.0)
        var el := Vector3(sx * 0.372, 1.323, 0.0)
        var wr := Vector3(sx * 0.547, 1.296, 0.0)
        blob("UpperArm_" + n, sh + Vector3(sx * 0.012, 0.035, 0), Vector3(0.068, 0.052, 0.068), acc, 1.2)
        capsule("UpperArm_" + n, sh, el, 0.050, 0.046, suit)
        blob("LowerArm_" + n, el, Vector3(0.05, 0.05, 0.05), suit, 1.0, 8, 4)
        capsule("LowerArm_" + n, el, wr - Vector3(sx * 0.03, 0, 0), 0.045, 0.036, skin)
        blob("LowerArm_" + n, el + Vector3(sx * 0.08, -0.008, 0), Vector3(0.05, 0.05, 0.05), dark, 1.3)
        blob("Hand_" + n, wr + Vector3(sx * 0.03, -0.004, 0), Vector3(0.048, 0.04, 0.046), glove, 1.3)
        blob("Hand_" + n, wr + Vector3(sx * 0.075, -0.008, 0.012), Vector3(0.03, 0.026, 0.03), glove, 1.2, 6, 4)
        var hp := Vector3(sx * 0.109, 0.809, 0)
        var kn := Vector3(sx * 0.114, 0.437, -0.011)
        var an := Vector3(sx * 0.114, 0.109, -0.033)
        capsule("UpperLeg_" + n, hp, kn, 0.084, 0.063, pants)
        blob("LowerLeg_" + n, kn, Vector3(0.062, 0.062, 0.062), pants, 1.0, 8, 4)
        capsule("LowerLeg_" + n, kn, an + Vector3(0, 0.07, 0), 0.062, 0.05, pants)
        blob("LowerLeg_" + n, kn + Vector3(0, 0.01, 0.045), Vector3(0.05, 0.048, 0.035), acc, 1.4)
        capsule("LowerLeg_" + n, an + Vector3(0, 0.10, 0), an + Vector3(0, 0.0, 0), 0.058, 0.060, boot)
        blob("Foot_" + n, an + Vector3(0, -0.055, 0.045), Vector3(0.066, 0.056, 0.125), boot, 1.4)
        blob("Foot_" + n, an + Vector3(0, -0.098, 0.05), Vector3(0.068, 0.013, 0.135), dark, 1.6, 8, 3)


# ------------------------------------------------------------------ animações-base
func _anims(ap: AnimationPlayer) -> void:
    var f := File.new()
    if not f.file_exists("res://base_anims.json"):
        return
    f.open("res://base_anims.json", File.READ)
    var data = parse_json(f.get_as_text())
    f.close()
    for an in data:
        var d: Dictionary = data[an]
        var a := Animation.new()
        a.length = float(d["length"])
        var fps: float = float(d["fps"])
        for bone in d["tracks"]:
            var ti: int = a.add_track(Animation.TYPE_TRANSFORM)
            a.track_set_path(ti, NodePath("Skeleton:" + str(bone)))
            var keys: Array = d["tracks"][bone]
            for k in range(keys.size()):
                var e: Array = keys[k]
                var t: float = min(float(k) / fps, a.length)
                a.track_insert_key(ti, t, {"location": Vector3(e[0], e[1], e[2]), "rotation": Quat(e[3], e[4], e[5], e[6]), "scale": Vector3.ONE})
        ap.add_animation(an, a)
