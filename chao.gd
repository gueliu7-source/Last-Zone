extends Reference
# Chão do mapa (grade de células com um tipo de textura cada) + estradas.
# Tipo 0 = vazio (água). O jogo e o editor usam este mesmo código.
# Texturas: coloque PNGs em res://texturas/<id>.png (ex.: areia.png, calcada.png, estrada.png) e elas
# substituem a textura provisória automaticamente.

const CELL := 2.0           # metros por célula
const CHUNK := 16           # células por pedaço de malha
const GROUND_Y := 0.5       # altura do topo do chão
const ROAD_Y := 0.04
const WALK_Y := 0.10
const MAX_CELLS := 320

# id, nome, cor provisória, arquivo de textura (vazio = res://texturas/<id>.png)
const TYPES = [
    ["vazio", "Vazio (água)", Color(0.18, 0.52, 0.78), ""],
    ["grama", "Grama", Color(0.36, 0.62, 0.25), "res://grass_ground.png"],
    ["areia", "Areia", Color(0.86, 0.78, 0.55), ""],
    ["terra", "Terra", Color(0.46, 0.34, 0.22), ""],
    ["pedra", "Pedra", Color(0.5, 0.5, 0.52), ""],
    ["calcada", "Calçada", Color(0.72, 0.72, 0.7), ""],
    ["concreto", "Concreto", Color(0.6, 0.6, 0.62), ""],
    ["asfalto", "Asfalto", Color(0.2, 0.2, 0.22), ""],
]
const CODES = "0123456789abcdefghijklmnopqrstuvwxyz"

var w := 168
var h := 168
var cells := PoolByteArray()
var roads: Array = []        # {"l": largura, "c": calçada, "p": [[x, z, tipo, raio], ...]}  tipo: 0 reta, 1 curva, 2 cruzamento
var root: Spatial = null
var road_root: Spatial = null
var chunks := {}
var tex_cache := {}
var mat_cache := {}
var shader = null


func _init() -> void:
    default_ground()


# ------------------------------------------------------------------ dados

func default_ground() -> void:
    w = 168
    h = 168
    cells = PoolByteArray()
    cells.resize(w * h)
    for iz in range(h):
        for ix in range(w):
            var edge: int = min(min(ix, w - 1 - ix), min(iz, h - 1 - iz))
            cells[iz * w + ix] = 2 if edge < 4 else 1
    roads = []


func from_dict(d) -> void:
    if typeof(d) != TYPE_DICTIONARY:
        return
    var cg = d.get("chao", null)
    if typeof(cg) == TYPE_DICTIONARY and cg.has("w") and cg.has("h") and cg.has("d"):
        var nw: int = int(clamp(int(cg["w"]), 8, MAX_CELLS))
        var nh: int = int(clamp(int(cg["h"]), 8, MAX_CELLS))
        var rows: Array = cg["d"]
        if rows.size() == nh:
            w = nw
            h = nh
            cells = PoolByteArray()
            cells.resize(w * h)
            for iz in range(h):
                var s: String = str(rows[iz])
                for ix in range(w):
                    var c: int = CODES.find(s[ix]) if ix < s.length() else 0
                    cells[iz * w + ix] = c if c >= 0 and c < TYPES.size() else 0
    roads = []
    var rd = d.get("estradas", [])
    if typeof(rd) == TYPE_ARRAY:
        for r in rd:
            if typeof(r) != TYPE_DICTIONARY or not r.has("p"):
                continue
            var pts := []
            for p in r["p"]:
                if typeof(p) == TYPE_ARRAY and p.size() >= 2:
                    pts.append([float(p[0]), float(p[1]), int(p[2]) if p.size() > 2 else 0, float(p[3]) if p.size() > 3 else 10.0])
            roads.append({"l": float(r.get("l", 8.0)), "c": float(r.get("c", 2.0)), "p": pts})


func to_dict() -> Dictionary:
    var rows := []
    for iz in range(h):
        var s := ""
        for ix in range(w):
            s += CODES[cells[iz * w + ix]]
        rows.append(s)
    var rd := []
    for r in roads:
        var pts := []
        for p in r["p"]:
            pts.append([stepify(p[0], 0.01), stepify(p[1], 0.01), p[2], stepify(p[3], 0.1)])
        rd.append({"l": r["l"], "c": r["c"], "p": pts})
    return {"chao": {"w": w, "h": h, "cel": CELL, "d": rows}, "estradas": rd}


func half_w() -> float:
    return w * CELL * 0.5


func half_h() -> float:
    return h * CELL * 0.5


func get_type(ix: int, iz: int) -> int:
    if ix < 0 or iz < 0 or ix >= w or iz >= h:
        return 0
    return cells[iz * w + ix]


func set_type(ix: int, iz: int, t: int) -> void:
    if ix < 0 or iz < 0 or ix >= w or iz >= h:
        return
    cells[iz * w + ix] = t


func cell_ix(x: float) -> int:
    return int(floor((x + half_w()) / CELL))


func cell_iz(z: float) -> int:
    return int(floor((z + half_h()) / CELL))


func has_ground(x: float, z: float) -> bool:
    return get_type(cell_ix(x), cell_iz(z)) != 0


# pinta um pincel (círculo ou quadrado) em metros; devolve a área alterada (células) para atualizar a malha
func paint(x: float, z: float, size_m: float, square: bool, t: int) -> Rect2:
    var r: float = size_m * 0.5
    var i0: int = cell_ix(x - r)
    var i1: int = cell_ix(x + r)
    var j0: int = cell_iz(z - r)
    var j1: int = cell_iz(z + r)
    for j in range(j0, j1 + 1):
        for i in range(i0, i1 + 1):
            var cx: float = (i + 0.5) * CELL - half_w()
            var cz: float = (j + 0.5) * CELL - half_h()
            if square or Vector2(cx - x, cz - z).length() <= r + 0.01:
                set_type(i, j, t)
    return Rect2(i0, j0, i1 - i0 + 1, j1 - j0 + 1)


func fill_rect(x0: float, z0: float, x1: float, z1: float, t: int) -> Rect2:
    var i0: int = cell_ix(min(x0, x1))
    var i1: int = cell_ix(max(x0, x1))
    var j0: int = cell_iz(min(z0, z1))
    var j1: int = cell_iz(max(z0, z1))
    for j in range(j0, j1 + 1):
        for i in range(i0, i1 + 1):
            set_type(i, j, t)
    return Rect2(i0, j0, i1 - i0 + 1, j1 - j0 + 1)


func fill_all(t: int) -> void:
    for i in range(cells.size()):
        cells[i] = t


# muda o tamanho (em metros) mantendo o que já foi pintado no centro; área nova = fill_t
func resize(wm: float, hm: float, fill_t: int) -> void:
    var nw: int = int(clamp(round(wm / CELL), 8, MAX_CELLS))
    var nh: int = int(clamp(round(hm / CELL), 8, MAX_CELLS))
    var nc := PoolByteArray()
    nc.resize(nw * nh)
    var ox: int = (nw - w) / 2
    var oz: int = (nh - h) / 2
    for j in range(nh):
        for i in range(nw):
            var si: int = i - ox
            var sj: int = j - oz
            if si >= 0 and sj >= 0 and si < w and sj < h:
                nc[j * nw + i] = cells[sj * w + si]
            else:
                nc[j * nw + i] = fill_t
    w = nw
    h = nh
    cells = nc


# forma: 0 quadrado cheio, 1 elipse, 2 ilha irregular. Fora da forma vira vazio; dentro, vazio vira fill_t
func apply_shape(kind: int, fill_t: int) -> void:
    var rng := RandomNumberGenerator.new()
    rng.seed = 7
    var ph: Array = []
    for k in range(6):
        ph.append(rng.randf() * TAU)
    for j in range(h):
        for i in range(w):
            var nx: float = (i + 0.5) / w * 2.0 - 1.0
            var nz: float = (j + 0.5) / h * 2.0 - 1.0
            var inside := true
            if kind == 1:
                inside = nx * nx + nz * nz <= 1.0
            elif kind == 2:
                var a: float = atan2(nz, nx)
                var rr: float = 0.78 + 0.1 * sin(a * 3.0 + ph[0]) + 0.06 * sin(a * 5.0 + ph[1]) + 0.04 * sin(a * 9.0 + ph[2])
                inside = sqrt(nx * nx + nz * nz) <= rr
            if not inside:
                cells[j * w + i] = 0
            elif cells[j * w + i] == 0:
                cells[j * w + i] = fill_t


# ------------------------------------------------------------------ materiais

func _noise_tex(col: Color, seed_i: int) -> ImageTexture:
    var img := Image.new()
    img.create(64, 64, false, Image.FORMAT_RGB8)
    img.lock()
    var rng := RandomNumberGenerator.new()
    rng.seed = seed_i
    for y in range(64):
        for x in range(64):
            var k: float = 1.0 + (rng.randf() - 0.5) * 0.16 + sin(x * 0.4 + y * 0.23) * 0.02
            img.set_pixel(x, y, Color(clamp(col.r * k, 0, 1), clamp(col.g * k, 0, 1), clamp(col.b * k, 0, 1)))
    img.unlock()
    var t := ImageTexture.new()
    t.create_from_image(img, Texture.FLAG_MIPMAPS | Texture.FLAG_REPEAT | Texture.FLAG_FILTER)
    return t


func _load_tex(path: String):
    if not ResourceLoader.exists(path):
        return null
    var res = load(path)
    if res == null or not (res is Texture):
        return null
    var img: Image = res.get_data()
    if img == null:
        return null
    if img.is_compressed():
        img.decompress()
    var t := ImageTexture.new()
    t.create_from_image(img, Texture.FLAG_MIPMAPS | Texture.FLAG_REPEAT | Texture.FLAG_FILTER | Texture.FLAG_ANISOTROPIC_FILTER)
    return t


func type_texture(t: int):
    if tex_cache.has(t):
        return tex_cache[t]
    var d = TYPES[t]
    var path: String = d[3] if d[3] != "" else "res://texturas/" + str(d[0]) + ".png"
    var tx = _load_tex(path)
    if tx == null:
        tx = _noise_tex(d[2], 100 + t)
    tex_cache[t] = tx
    return tx


func _mk_mat(tx, tint: Color, use_uv: bool, tile: float):
    if shader == null:
        shader = load("res://chao.shader")
    var m := ShaderMaterial.new()
    m.shader = shader
    m.set_shader_param("tex", tx)
    m.set_shader_param("tint", tint)
    m.set_shader_param("use_uv", use_uv)
    m.set_shader_param("tile_size", tile)
    return m


func type_material(t: int):
    if mat_cache.has(t):
        return mat_cache[t]
    var m = _mk_mat(type_texture(t), Color(1, 1, 1), false, 8.0 if t == 1 else 4.0)
    mat_cache[t] = m
    return m


func type_icon(t: int) -> Texture:
    var img := Image.new()
    img.create(24, 24, false, Image.FORMAT_RGB8)
    var c: Color = TYPES[t][2]
    img.fill(c)
    var it := ImageTexture.new()
    it.create_from_image(img, 0)
    return it


# ------------------------------------------------------------------ malha do chão

func build(parent: Node) -> void:
    if root != null and is_instance_valid(root):
        root.queue_free()
    root = Spatial.new()
    root.name = "Chao"
    parent.add_child(root)
    chunks = {}
    for cj in range(int(ceil(float(h) / CHUNK))):
        for ci in range(int(ceil(float(w) / CHUNK))):
            rebuild_chunk(ci, cj)


func rebuild_rect(r: Rect2) -> void:
    var c0: int = int(max(0, floor(r.position.x / CHUNK) - 0))
    var c1: int = int(min(ceil(float(w) / CHUNK) - 1, floor((r.position.x + r.size.x) / CHUNK)))
    var d0: int = int(max(0, floor(r.position.y / CHUNK)))
    var d1: int = int(min(ceil(float(h) / CHUNK) - 1, floor((r.position.y + r.size.y) / CHUNK)))
    for cj in range(d0, d1 + 1):
        for ci in range(c0, c1 + 1):
            rebuild_chunk(ci, cj)


func rebuild_chunk(ci: int, cj: int) -> void:
    var key := Vector2(ci, cj)
    if chunks.has(key) and is_instance_valid(chunks[key]):
        chunks[key].queue_free()
    chunks.erase(key)
    var i0: int = ci * CHUNK
    var j0: int = cj * CHUNK
    var i1: int = int(min(i0 + CHUNK, w))
    var j1: int = int(min(j0 + CHUNK, h))
    if i0 >= w or j0 >= h:
        return
    var surf := {}      # tipo -> [verts, normals, uvs, idx]
    var seen := {}
    var hw: float = half_w()
    var hh: float = half_h()
    for j in range(j0, j1):
        for i in range(i0, i1):
            var t: int = cells[j * w + i]
            if t == 0 or seen.has(j * w + i):
                continue
            var ie: int = i
            while ie + 1 < i1 and cells[j * w + ie + 1] == t and not seen.has(j * w + ie + 1):
                ie += 1
            var je: int = j
            var go := true
            while go and je + 1 < j1:
                for k in range(i, ie + 1):
                    if cells[(je + 1) * w + k] != t or seen.has((je + 1) * w + k):
                        go = false
                        break
                if go:
                    je += 1
            for jj in range(j, je + 1):
                for kk in range(i, ie + 1):
                    seen[jj * w + kk] = true
            var s = _surf(surf, t)
            var x0: float = i * CELL - hw
            var x1: float = (ie + 1) * CELL - hw
            var z0: float = j * CELL - hh
            var z1: float = (je + 1) * CELL - hh
            _quad(s, Vector3(x0, GROUND_Y, z0), Vector3(x1, GROUND_Y, z0), Vector3(x1, GROUND_Y, z1), Vector3(x0, GROUND_Y, z1), Vector3.UP)
    # laterais nas bordas (para o chão não parecer uma folha)
    for j in range(j0, j1):
        for i in range(i0, i1):
            var t2: int = cells[j * w + i]
            if t2 == 0:
                continue
            var s2 = _surf(surf, t2)
            var x0b: float = i * CELL - hw
            var x1b: float = (i + 1) * CELL - hw
            var z0b: float = j * CELL - hh
            var z1b: float = (j + 1) * CELL - hh
            var yb: float = -0.4
            if get_type(i, j - 1) == 0:
                _quad(s2, Vector3(x0b, GROUND_Y, z0b), Vector3(x1b, GROUND_Y, z0b), Vector3(x1b, yb, z0b), Vector3(x0b, yb, z0b), Vector3(0, 0, -1))
            if get_type(i, j + 1) == 0:
                _quad(s2, Vector3(x0b, GROUND_Y, z1b), Vector3(x1b, GROUND_Y, z1b), Vector3(x1b, yb, z1b), Vector3(x0b, yb, z1b), Vector3(0, 0, 1))
            if get_type(i - 1, j) == 0:
                _quad(s2, Vector3(x0b, GROUND_Y, z0b), Vector3(x0b, GROUND_Y, z1b), Vector3(x0b, yb, z1b), Vector3(x0b, yb, z0b), Vector3(-1, 0, 0))
            if get_type(i + 1, j) == 0:
                _quad(s2, Vector3(x1b, GROUND_Y, z0b), Vector3(x1b, GROUND_Y, z1b), Vector3(x1b, yb, z1b), Vector3(x1b, yb, z0b), Vector3(1, 0, 0))
    if surf.empty():
        return
    var mesh := ArrayMesh.new()
    for t3 in surf.keys():
        var s3: Array = surf[t3]
        var arr := []
        arr.resize(Mesh.ARRAY_MAX)
        arr[Mesh.ARRAY_VERTEX] = PoolVector3Array(s3[0])
        arr[Mesh.ARRAY_NORMAL] = PoolVector3Array(s3[1])
        arr[Mesh.ARRAY_TEX_UV] = PoolVector2Array(s3[2])
        arr[Mesh.ARRAY_INDEX] = PoolIntArray(s3[3])
        mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
        mesh.surface_set_material(mesh.get_surface_count() - 1, type_material(t3))
    var mi := MeshInstance.new()
    mi.mesh = mesh
    mi.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
    root.add_child(mi)
    chunks[key] = mi


func _surf(d: Dictionary, t: int) -> Array:
    if not d.has(t):
        d[t] = [[], [], [], []]
    return d[t]


func _quad(s: Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
    var base: int = s[0].size()
    for p in [a, b, c, d]:
        s[0].append(p)
        s[1].append(n)
        s[2].append(Vector2(p.x, p.z))
    s[3].append_array([base, base + 1, base + 2, base, base + 2, base + 3])


# colisores do chão: retângulos grandes (só no jogo; o editor não precisa)
func build_collision(parent: Node) -> void:
    var body := StaticBody.new()
    body.name = "ChaoColisao"
    var seen := {}
    var hw: float = half_w()
    var hh: float = half_h()
    for j in range(h):
        for i in range(w):
            if cells[j * w + i] == 0 or seen.has(j * w + i):
                continue
            var ie: int = i
            while ie + 1 < w and cells[j * w + ie + 1] != 0 and not seen.has(j * w + ie + 1):
                ie += 1
            var je: int = j
            var go := true
            while go and je + 1 < h:
                for k in range(i, ie + 1):
                    if cells[(je + 1) * w + k] == 0 or seen.has((je + 1) * w + k):
                        go = false
                        break
                if go:
                    je += 1
            for jj in range(j, je + 1):
                for kk in range(i, ie + 1):
                    seen[jj * w + kk] = true
            var cs := CollisionShape.new()
            var bs := BoxShape.new()
            var sx: float = (ie - i + 1) * CELL
            var sz: float = (je - j + 1) * CELL
            bs.extents = Vector3(sx * 0.5, 0.5, sz * 0.5)
            cs.shape = bs
            cs.translation = Vector3(i * CELL - hw + sx * 0.5, GROUND_Y - 0.5, j * CELL - hh + sz * 0.5)
            body.add_child(cs)
    parent.add_child(body)


# ------------------------------------------------------------------ estradas

# Caminho da estrada com as curvas suavizadas. pts = [[x,z,tipo,raio],...]
static func road_path(pts: Array) -> Array:
    var out := []
    var n: int = pts.size()
    for i in range(n):
        var p: Array = pts[i]
        var cur := Vector2(p[0], p[1])
        if i == 0 or i == n - 1 or int(p[2]) != 1:
            out.append(cur)
            continue
        var a := Vector2(pts[i - 1][0], pts[i - 1][1])
        var b := Vector2(pts[i + 1][0], pts[i + 1][1])
        var d1: Vector2 = a - cur
        var d2: Vector2 = b - cur
        var l1: float = d1.length()
        var l2: float = d2.length()
        if l1 < 0.5 or l2 < 0.5:
            out.append(cur)
            continue
        d1 /= l1
        d2 /= l2
        var ang: float = acos(clamp(d1.dot(d2), -1.0, 1.0))      # ângulo entre os dois lados
        if ang > 3.0 or ang < 0.2:
            out.append(cur)
            continue
        var rad: float = max(float(p[3]), 1.0)
        var back: float = rad / tan(ang * 0.5)
        back = min(back, min(l1, l2) * 0.5)
        var s := cur + d1 * back
        var e := cur + d2 * back
        for k in range(11):
            var t: float = k / 10.0
            out.append(s.linear_interpolate(cur, t).linear_interpolate(cur.linear_interpolate(e, t), t))
    return out


func clear_roads() -> void:
    if road_root != null and is_instance_valid(road_root):
        road_root.queue_free()
    road_root = null


func build_roads(parent: Node) -> void:
    clear_roads()
    road_root = Spatial.new()
    road_root.name = "Estradas"
    parent.add_child(road_root)
    var road_tex = _load_tex("res://texturas/estrada.png")
    if road_tex == null:
        road_tex = _road_tex()
    var walk_tex = _load_tex("res://texturas/calcada.png")
    if walk_tex == null:
        walk_tex = type_texture(5)
    var rmat = _mk_mat(road_tex, Color(1, 1, 1), true, 4.0)
    var wmat = _mk_mat(walk_tex, Color(1, 1, 1), false, 3.0)
    for r in roads:
        if r["p"].size() < 2:
            continue
        var path: Array = road_path(r["p"])
        var half: float = float(r["l"]) * 0.5
        var walk: float = float(r["c"])
        var sr := _new_surf()
        var sw := _new_surf()
        _ribbon(sr, path, -half, half, ROAD_Y + GROUND_Y, true)
        if walk > 0.01:
            _ribbon(sw, path, half, half + walk, WALK_Y + GROUND_Y, false)
            _ribbon(sw, path, -half - walk, -half, WALK_Y + GROUND_Y, false)
            _curb(sw, path, half, ROAD_Y + GROUND_Y, WALK_Y + GROUND_Y)
            _curb(sw, path, -half, ROAD_Y + GROUND_Y, WALK_Y + GROUND_Y)
            _curb(sw, path, half + walk, GROUND_Y, WALK_Y + GROUND_Y)
            _curb(sw, path, -half - walk, GROUND_Y, WALK_Y + GROUND_Y)
        # cruzamentos: quadrado de asfalto liso
        for p in r["p"]:
            if int(p[2]) == 2:
                _patch(sr, Vector2(p[0], p[1]), path, half)
        _add_mesh(sr, rmat)
        _add_mesh(sw, wmat)


func _new_surf() -> Array:
    return [[], [], [], []]


func _add_mesh(s: Array, m) -> void:
    if s[0].empty():
        return
    var mesh := ArrayMesh.new()
    var arr := []
    arr.resize(Mesh.ARRAY_MAX)
    arr[Mesh.ARRAY_VERTEX] = PoolVector3Array(s[0])
    arr[Mesh.ARRAY_NORMAL] = PoolVector3Array(s[1])
    arr[Mesh.ARRAY_TEX_UV] = PoolVector2Array(s[2])
    arr[Mesh.ARRAY_INDEX] = PoolIntArray(s[3])
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
    mesh.surface_set_material(0, m)
    var mi := MeshInstance.new()
    mi.mesh = mesh
    mi.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
    road_root.add_child(mi)


# normais (esquerda) de cada ponto do caminho, com junta em esquadro suavizada
static func _offsets(path: Array) -> Array:
    var res := []
    var n: int = path.size()
    for i in range(n):
        var d := Vector2.ZERO
        if i > 0:
            d += (path[i] - path[i - 1]).normalized()
        if i < n - 1:
            d += (path[i + 1] - path[i]).normalized()
        if d.length() < 0.001:
            d = Vector2(1, 0)
        d = d.normalized()
        var nrm := Vector2(-d.y, d.x)
        var d0 := d
        if i > 0:
            d0 = (path[i] - path[i - 1]).normalized()
        var k: float = nrm.dot(Vector2(-d0.y, d0.x))
        res.append(nrm / max(k, 0.5))
    return res


func _ribbon(s: Array, path: Array, o0: float, o1: float, y: float, with_uv: bool) -> void:
    var offs: Array = _offsets(path)
    var dist := 0.0
    var width: float = o1 - o0
    var vbase: int = s[0].size()
    for i in range(path.size()):
        if i > 0:
            dist += (path[i] - path[i - 1]).length()
        var a: Vector2 = path[i] + offs[i] * o0
        var b: Vector2 = path[i] + offs[i] * o1
        s[0].append(Vector3(a.x, y, a.y))
        s[0].append(Vector3(b.x, y, b.y))
        s[1].append(Vector3.UP)
        s[1].append(Vector3.UP)
        if with_uv:
            s[2].append(Vector2(0.0, dist / 8.0))
            s[2].append(Vector2(1.0, dist / 8.0))
        else:
            s[2].append(Vector2(a.x, a.y))
            s[2].append(Vector2(b.x, b.y))
        if i > 0:
            var k: int = vbase + (i - 1) * 2
            s[3].append_array([k, k + 1, k + 3, k, k + 3, k + 2])


func _curb(s: Array, path: Array, off: float, y0: float, y1: float) -> void:
    var offs: Array = _offsets(path)
    var vbase: int = s[0].size()
    for i in range(path.size()):
        var a: Vector2 = path[i] + offs[i] * off
        s[0].append(Vector3(a.x, y0, a.y))
        s[0].append(Vector3(a.x, y1, a.y))
        s[1].append(Vector3.UP)
        s[1].append(Vector3.UP)
        s[2].append(Vector2(a.x, a.y))
        s[2].append(Vector2(a.x, a.y))
        if i > 0:
            var k: int = vbase + (i - 1) * 2
            s[3].append_array([k, k + 1, k + 3, k, k + 3, k + 2])


func _patch(s: Array, c: Vector2, path: Array, half: float) -> void:
    # orienta o quadrado pela direção do caminho mais próximo
    var best := 1e9
    var dir := Vector2(1, 0)
    for i in range(path.size() - 1):
        var m: Vector2 = (path[i] + path[i + 1]) * 0.5
        var dd: float = m.distance_to(c)
        if dd < best:
            best = dd
            dir = (path[i + 1] - path[i]).normalized()
    var nr := Vector2(-dir.y, dir.x)
    var y: float = GROUND_Y + ROAD_Y + 0.01
    var base: int = s[0].size()
    for q in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
        var p: Vector2 = c + dir * q[0] * half + nr * q[1] * half
        s[0].append(Vector3(p.x, y, p.y))
        s[1].append(Vector3.UP)
        s[2].append(Vector2(0.2, 0.3))
    s[3].append_array([base, base + 1, base + 2, base, base + 2, base + 3])


func _road_tex() -> ImageTexture:
    var img := Image.new()
    img.create(64, 64, false, Image.FORMAT_RGB8)
    img.lock()
    var rng := RandomNumberGenerator.new()
    rng.seed = 5
    for y in range(64):
        for x in range(64):
            var k: float = 1.0 + (rng.randf() - 0.5) * 0.12
            var c := Color(0.2 * k, 0.2 * k, 0.22 * k)
            var u: float = (x + 0.5) / 64.0
            if u < 0.035 or u > 0.965:
                c = Color(0.85, 0.85, 0.8)          # linha de borda
            elif abs(u - 0.5) < 0.02 and y < 36:
                c = Color(0.95, 0.8, 0.2)           # faixa central tracejada
            img.set_pixel(x, y, c)
    img.unlock()
    var t := ImageTexture.new()
    t.create_from_image(img, Texture.FLAG_MIPMAPS | Texture.FLAG_REPEAT | Texture.FLAG_FILTER)
    return t
