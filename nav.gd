extends Reference
# Navegação dos bots: grade de 2 m sobre o chão + A* (AStar2D, nativo = rápido).
# Células com água ou ocupadas por construções/árvores/muros ficam bloqueadas.

var w := 0
var h := 0
var cell := 2.0
var hw := 0.0
var hh := 0.0
var blocked := PoolByteArray()
var astar := AStar2D.new()
var ready := false


func build(chao, piece_nodes: Array, pieces_h, gy: float) -> void:
    if chao == null:
        return
    w = chao.w
    h = chao.h
    cell = chao.CELL
    hw = chao.half_w()
    hh = chao.half_h()
    blocked = PoolByteArray()
    blocked.resize(w * h)
    for i in range(w * h):
        blocked[i] = 0
    for iz in range(h):
        for ix in range(w):
            if chao.get_type(ix, iz) == 0:
                blocked[iz * w + ix] = 1
    for inst in piece_nodes:
        if not is_instance_valid(inst) or not inst.has_meta("src"):
            continue
        var yaw: float = deg2rad(float(inst.get_meta("yaw")))
        for b in pieces_h.boxes_of(str(inst.get_meta("src"))):
            _mark_box(inst, b, yaw, gy)
    # pontos e ligações
    for iz in range(h):
        for ix in range(w):
            if blocked[iz * w + ix] == 0:
                astar.add_point(iz * w + ix, Vector2(ix, iz))
    for iz in range(h):
        for ix in range(w):
            var id: int = iz * w + ix
            if blocked[id] != 0:
                continue
            if ix + 1 < w and blocked[id + 1] == 0:
                astar.connect_points(id, id + 1)
            if iz + 1 < h:
                if blocked[id + w] == 0:
                    astar.connect_points(id, id + w)
                if ix + 1 < w and blocked[id + w + 1] == 0 and blocked[id + 1] == 0 and blocked[id + w] == 0:
                    astar.connect_points(id, id + w + 1)
                if ix > 0 and blocked[id + w - 1] == 0 and blocked[id - 1] == 0 and blocked[id + w] == 0:
                    astar.connect_points(id, id + w - 1)
    ready = true


func _mark_box(inst: Spatial, b: Array, piece_yaw: float, gy: float) -> void:
    var cy: float = inst.translation.y + float(b[1])
    var sy: float = float(b[4])
    var bottom: float = cy - sy * 0.5
    var top: float = cy + sy * 0.5
    if bottom > gy + 1.5 or top < gy + 0.9:
        return                                    # só cobre embaixo/em cima: dá para passar
    var c: Vector3 = inst.translation + Vector3(float(b[0]), 0, float(b[2])).rotated(Vector3.UP, piece_yaw)
    var yaw: float = piece_yaw + float(b[6])
    var sx: float = float(b[3])
    var sz: float = float(b[5])
    var ax := Vector3(cos(yaw), 0, -sin(yaw))     # eixo x local do box no mundo
    var az := Vector3(sin(yaw), 0, cos(yaw))
    if min(sx, sz) < 1.2:
        # parede fina: marca a linha central
        var along: Vector3 = ax if sx >= sz else az
        var wl: float = max(sx, sz)
        var n: int = int(ceil(wl / 0.5)) + 1
        for i in range(n):
            var p: Vector3 = c + along * (-wl * 0.5 + wl * float(i) / float(max(n - 1, 1)))
            _mark(p.x, p.z)
        return
    # bloco grosso: marca células cujo centro cai dentro do box (+folga do corpo)
    var r: float = max(sx, sz) * 0.75 + 1.0
    var ix0: int = int(floor((c.x - r + hw) / cell))
    var ix1: int = int(floor((c.x + r + hw) / cell))
    var iz0: int = int(floor((c.z - r + hh) / cell))
    var iz1: int = int(floor((c.z + r + hh) / cell))
    for iz in range(max(iz0, 0), min(iz1 + 1, h)):
        for ix in range(max(ix0, 0), min(ix1 + 1, w)):
            var wp := Vector3((float(ix) + 0.5) * cell - hw - c.x, 0, (float(iz) + 0.5) * cell - hh - c.z)
            var lx: float = wp.dot(ax)
            var lz: float = wp.dot(az)
            if abs(lx) <= sx * 0.5 + 0.7 and abs(lz) <= sz * 0.5 + 0.7:
                blocked[iz * w + ix] = 1


func _mark(x: float, z: float) -> void:
    var ix: int = int(floor((x + hw) / cell))
    var iz: int = int(floor((z + hh) / cell))
    if ix >= 0 and iz >= 0 and ix < w and iz < h:
        blocked[iz * w + ix] = 1


func cell_of(p: Vector3) -> Vector2:
    return Vector2(floor((p.x + hw) / cell), floor((p.z + hh) / cell))


func is_free(ix: int, iz: int) -> bool:
    return ix >= 0 and iz >= 0 and ix < w and iz < h and blocked[iz * w + ix] == 0


# célula livre mais próxima (espiral)
func _nearest_free(c: Vector2) -> int:
    var ix: int = int(c.x)
    var iz: int = int(c.y)
    if is_free(ix, iz):
        return iz * w + ix
    for r in range(1, 9):
        for dz in range(-r, r + 1):
            for dx in range(-r, r + 1):
                if max(abs(dx), abs(dz)) == r and is_free(ix + dx, iz + dz):
                    return (iz + dz) * w + (ix + dx)
    return -1


func _center(id: int) -> Vector3:
    var ix: int = id % w
    var iz: int = id / w
    return Vector3((float(ix) + 0.5) * cell - hw, 0.0, (float(iz) + 0.5) * cell - hh)


# Caminho em pontos do mundo (y=0). Vazio = sem rota (use movimento direto).
func find_path(from: Vector3, to: Vector3) -> Array:
    var out: Array = []
    if not ready:
        return out
    var a: int = _nearest_free(cell_of(from))
    var b: int = _nearest_free(cell_of(to))
    if a < 0 or b < 0:
        return out
    var ids: PoolIntArray = astar.get_id_path(a, b)
    if ids.size() == 0:
        return out
    var pts: Array = []
    for id in ids:
        pts.append(_center(id))
    # remove pontos do meio quando dá para ir em linha reta
    var res: Array = []
    var i := 0
    while i < pts.size() - 1:
        var j: int = int(min(pts.size() - 1, i + 12))
        while j > i + 1 and not _clear(pts[i], pts[j]):
            j -= 1
        res.append(pts[j])
        i = j
    if res.empty():
        res.append(pts[pts.size() - 1])
    return res


func _clear(a: Vector3, b: Vector3) -> bool:
    var d: Vector3 = b - a
    var n: int = int(ceil(d.length() / (cell * 0.5)))
    for i in range(1, n):
        var p: Vector3 = a + d * (float(i) / float(n))
        var ix: int = int(floor((p.x + hw) / cell))
        var iz: int = int(floor((p.z + hh) / cell))
        if not is_free(ix, iz):
            return false
    return true


# ponto livre aleatório perto de p (para fugas/emboscadas)
func random_free_near(p: Vector3, rmin: float, rmax: float, rng: RandomNumberGenerator) -> Vector3:
    for t in range(12):
        var a: float = rng.randf() * TAU
        var r: float = rng.randf_range(rmin, rmax)
        var q: Vector3 = p + Vector3(cos(a) * r, 0, sin(a) * r)
        var c: Vector2 = cell_of(q)
        if is_free(int(c.x), int(c.y)):
            return q
    return p
