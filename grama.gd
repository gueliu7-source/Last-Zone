extends Reference
# Mato (touceiras de folhas) espalhado pelo chão de grama, com vento e pisoteio.
# A touceira é montada em código (low-poly, ~80 triângulos) a partir da forma do seu grass_clump.glb.

const GRID := 12                 # células (2 m) por pedaço = 24 m
const MAX_SLOTS := 16
const ACTOR_SLOTS := 6

var chao
var root: Spatial
var mat: ShaderMaterial
var chunk_nodes: Array = []      # [MultiMeshInstance, centro Vector3]
var range_m := 50.0
var enabled := true
var trail: Array = []           # pegadas: [x, z, tempo]
var last_pos := {}
var t_vis := 0.0
var t_clock := 0.0


func build(parent: Node, chao_ref, piece_list: Array, pdata) -> void:
    chao = chao_ref
    root = Spatial.new()
    root.name = "Mato"
    parent.add_child(root)
    mat = ShaderMaterial.new()
    mat.shader = load("res://grama.shader")
    var mesh = _make_clump()
    var blocked := _blocked_cells(piece_list, pdata)
    var rng := RandomNumberGenerator.new()
    rng.seed = 424242
    var gw: int = chao.w
    var gh: int = chao.h
    var hw: float = chao.half_w()
    var hh: float = chao.half_h()
    var total := 0
    for cj in range(0, int(ceil(float(gh) / GRID))):
        for ci in range(0, int(ceil(float(gw) / GRID))):
            var xf := []
            for j in range(cj * GRID, min((cj + 1) * GRID, gh)):
                for i in range(ci * GRID, min((ci + 1) * GRID, gw)):
                    if blocked[j * gw + i] != 0 or not _all_grass(i, j):
                        continue
                    var n: int = 2 if rng.randf() < 0.6 else 1
                    for k in range(n):
                        var x: float = (i + rng.randf()) * chao.CELL - hw
                        var z: float = (j + rng.randf()) * chao.CELL - hh
                        var sc: float = rng.randf_range(0.32, 0.52)
                        var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * rng.randf_range(0.85, 1.25), sc))
                        xf.append(Transform(b, Vector3(x, chao.GROUND_Y + 0.01, z)))
            if xf.empty():
                continue
            var mm := MultiMesh.new()
            mm.transform_format = MultiMesh.TRANSFORM_3D
            mm.instance_count = xf.size()
            mm.mesh = mesh
            for q in range(xf.size()):
                mm.set_instance_transform(q, xf[q])
            var mmi := MultiMeshInstance.new()
            mmi.multimesh = mm
            mmi.material_override = mat
            mmi.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
            root.add_child(mmi)
            var ctr := Vector3((ci + 0.5) * GRID * chao.CELL - hw, chao.GROUND_Y, (cj + 0.5) * GRID * chao.CELL - hh)
            chunk_nodes.append([mmi, ctr])
            total += xf.size()
    print("[mato] touceiras: ", total, " pedacos: ", chunk_nodes.size())
    set_range(50.0)


func _all_grass(i: int, j: int) -> bool:
    for dj in range(-1, 2):
        for di in range(-1, 2):
            if chao.get_type(i + di, j + dj) != 1:
                return false
    return true


# células onde NÃO nasce mato: estradas/calçadas e construções (com folga)
func _blocked_cells(piece_list: Array, pdata) -> PoolByteArray:
    var bl := PoolByteArray()
    bl.resize(chao.w * chao.h)
    for r in chao.roads:
        var pts: Array = r["p"]
        if pts.size() < 2:
            continue
        var path: Array = chao.road_path(pts)
        var rad: float = float(r["l"]) * 0.5 + float(r["c"]) + 1.2
        for i in range(path.size() - 1):
            var a: Vector2 = path[i]
            var b: Vector2 = path[i + 1]
            var steps: int = int(max(1.0, ceil(a.distance_to(b) / 1.0)))
            for s in range(steps + 1):
                var p: Vector2 = a.linear_interpolate(b, float(s) / steps)
                _stamp(bl, p.x, p.y, rad)
    for it in piece_list:
        var id: String = str(it[0])
        if not pdata.PIECES.has(id):
            continue
        var pc = pdata.PIECES[id]
        var yaw: float = deg2rad(float(it[4]))
        var mn = pc["mn"]
        var sz = pc["sz"]
        var lc := Vector2(mn[0] + sz[0] * 0.5, mn[2] + sz[2] * 0.5)
        var hx: float = sz[0] * 0.5 + 1.0
        var hz: float = sz[2] * 0.5 + 1.0
        var cy: float = cos(yaw)
        var sy: float = sin(yaw)
        # centro no mundo (rotação em Y: x' = x*cos + z*sin ; z' = -x*sin + z*cos)
        var cx: float = it[1] + lc.x * cy + lc.y * sy
        var cz: float = it[3] - lc.x * sy + lc.y * cy
        var ex: float = abs(cy) * hx + abs(sy) * hz
        var ez: float = abs(sy) * hx + abs(cy) * hz
        var i0: int = chao.cell_ix(cx - ex)
        var i1: int = chao.cell_ix(cx + ex)
        var j0: int = chao.cell_iz(cz - ez)
        var j1: int = chao.cell_iz(cz + ez)
        for j in range(max(j0, 0), min(j1, chao.h - 1) + 1):
            for i in range(max(i0, 0), min(i1, chao.w - 1) + 1):
                bl[j * chao.w + i] = 1
    return bl


func _stamp(bl: PoolByteArray, x: float, z: float, rad: float) -> void:
    var i0: int = chao.cell_ix(x - rad)
    var i1: int = chao.cell_ix(x + rad)
    var j0: int = chao.cell_iz(z - rad)
    var j1: int = chao.cell_iz(z + rad)
    for j in range(max(j0, 0), min(j1, chao.h - 1) + 1):
        for i in range(max(i0, 0), min(i1, chao.w - 1) + 1):
            bl[j * chao.w + i] = 1


# touceira low-poly: 16 folhas finas e curvadas, mais altas no centro, coloridas da raiz (escura) à ponta (clara)
func _make_clump() -> ArrayMesh:
    var rng := RandomNumberGenerator.new()
    rng.seed = 99
    var verts := PoolVector3Array()
    var norms := PoolVector3Array()
    var uvs := PoolVector2Array()
    var cols := PoolColorArray()
    var idx := PoolIntArray()
    var blades := 16
    for b in range(blades):
        var ang: float = TAU * (b + rng.randf() * 0.6) / blades
        var rr: float = rng.randf_range(0.0, 0.32)
        var base := Vector3(cos(ang) * rr, 0.0, sin(ang) * rr)
        var out := Vector3(cos(ang), 0.0, sin(ang))
        var centre: float = 1.0 - rr / 0.5
        var ht: float = rng.randf_range(0.8, 1.2) * (0.75 + 0.5 * centre) * 1.6
        var lean: float = rng.randf_range(0.15, 0.6)
        var wid: float = rng.randf_range(0.10, 0.17)
        var side := Vector3(-out.z, 0.0, out.x) * (cos(rng.randf() * 1.2)) + out * 0.3
        side = side.normalized()
        var tone: float = rng.randf_range(-0.06, 0.06)
        var seg := 3
        var start: int = verts.size()
        for s in range(seg + 1):
            var t: float = float(s) / seg
            var centre_p: Vector3 = base + out * (lean * t * t * ht * 0.6) + Vector3(0, ht * (t - 0.12 * t * t), 0)
            var wd: float = wid * (1.0 - pow(t, 1.4)) * 0.5
            var c := Color(0.12 + tone, 0.28 + tone, 0.05).linear_interpolate(Color(0.55 + tone, 0.74 + tone, 0.20), pow(t, 0.8))
            if s < seg:
                for sgn in [-1.0, 1.0]:
                    verts.append(centre_p + side * wd * sgn)
                    norms.append(Vector3.UP)
                    uvs.append(Vector2(0.5 + 0.5 * sgn, t))
                    cols.append(c)
            else:
                verts.append(centre_p)
                norms.append(Vector3.UP)
                uvs.append(Vector2(0.5, 1.0))
                cols.append(c)
        for s in range(seg):
            var a0: int = start + s * 2
            if s < seg - 1:
                idx.append_array([a0, a0 + 1, a0 + 3, a0, a0 + 3, a0 + 2])
            else:
                idx.append_array([a0, a0 + 1, a0 + 2])
    var arr := []
    arr.resize(Mesh.ARRAY_MAX)
    arr[Mesh.ARRAY_VERTEX] = verts
    arr[Mesh.ARRAY_NORMAL] = norms
    arr[Mesh.ARRAY_TEX_UV] = uvs
    arr[Mesh.ARRAY_COLOR] = cols
    arr[Mesh.ARRAY_INDEX] = idx
    var m := ArrayMesh.new()
    m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
    return m


func set_range(r: float) -> void:
    range_m = r
    mat.set_shader_param("fade_start", max(r - 12.0, 10.0))
    mat.set_shader_param("fade_len", 12.0)


# chamado todo quadro: atores = lista de nós (jogador e bots) com .translation global
func update(delta: float, cam_pos: Vector3, actors: Array) -> void:
    if root == null:
        return
    root.visible = enabled
    if not enabled:
        return
    t_clock += delta
    t_vis -= delta
    if t_vis <= 0.0:
        t_vis = 0.4
        for e in chunk_nodes:
            e[0].visible = Vector2(e[1].x - cam_pos.x, e[1].z - cam_pos.z).length() < range_m + 24.0
    # atores perto da câmera, mais próximos primeiro
    var near := []
    for a in actors:
        if a == null or not is_instance_valid(a):
            continue
        var p: Vector3 = a.global_transform.origin
        var dd: float = Vector2(p.x - cam_pos.x, p.z - cam_pos.z).length()
        if dd < range_m + 6.0:
            near.append([dd, a, p])
    near.sort_custom(self, "_cmp")
    var slots := []
    for k in range(min(near.size(), ACTOR_SLOTS)):
        var p2: Vector3 = near[k][2]
        var on_ground: bool = p2.y < chao.GROUND_Y + 2.2
        if on_ground:
            slots.append(Color(p2.x, p2.z, 1.25, 1.0))
            var key: int = near[k][1].get_instance_id()
            var lp = last_pos.get(key, null)
            if lp == null or Vector2(lp.x - p2.x, lp.y - p2.z).length() > 0.7:
                trail.append([p2.x, p2.z, t_clock])
                last_pos[key] = Vector2(p2.x, p2.z)
    # pegadas: o mato volta a levantar devagar (2,5 s)
    var keep := []
    for pr in trail:
        if t_clock - pr[2] < 2.5:
            keep.append(pr)
    trail = keep
    if trail.size() > 80:
        trail = trail.slice(trail.size() - 80, trail.size() - 1)
    var cand := []
    for pr in trail:
        var d2: float = Vector2(pr[0] - cam_pos.x, pr[1] - cam_pos.z).length()
        if d2 < range_m + 6.0:
            cand.append([-pr[2], pr])
    cand.sort_custom(self, "_cmp")
    for k in range(cand.size()):
        if slots.size() >= MAX_SLOTS:
            break
        var pr2 = cand[k][1]
        var age: float = (t_clock - pr2[2]) / 2.5
        slots.append(Color(pr2[0], pr2[1], 1.0, clamp(1.0 - age, 0.0, 1.0) * 0.95))
    while slots.size() < MAX_SLOTS:
        slots.append(Color(0, 0, 1, 0))
    for q in range(MAX_SLOTS):
        mat.set_shader_param("a" + str(q), slots[q])


func _cmp(a, b) -> bool:
    return a[0] < b[0]
