extends Control
# Minimapa: mostra o mapa (chão, estradas, construções), a zona segura e você.
# No chão o mapa gira com a câmera (frente = para cima). No avião/queda mostra o mapa inteiro.

const SIZE := 128.0
const WINDOW_M := 105.0        # metros visíveis (largura) quando está no chão

var main = null
var tex: ImageTexture = null
var hw := 168.0
var hh := 168.0
var font = null


func _ready() -> void:
    rect_size = Vector2(SIZE, SIZE)
    rect_clip_content = true
    mouse_filter = Control.MOUSE_FILTER_IGNORE


func build_map(chao, piece_nodes: Array, PData) -> void:
    if chao == null:
        return
    hw = chao.half_w()
    hh = chao.half_h()
    var W: int = int(chao.w * chao.CELL)
    var H: int = int(chao.h * chao.CELL)
    var img := Image.new()
    img.create(W, H, false, Image.FORMAT_RGBA8)
    var cols := []
    for t in chao.TYPES:
        cols.append(t[2])
    cols[1] = Color(0.30, 0.56, 0.22)
    cols[2] = Color(0.80, 0.72, 0.5)
    cols[0] = Color(0.16, 0.42, 0.66)
    var cs: int = int(chao.CELL)
    for cz in range(chao.h):
        for cx in range(chao.w):
            img.fill_rect(Rect2(cx * cs, cz * cs, cs, cs), cols[chao.get_type(cx, cz)])
    # estradas
    for r in chao.roads:
        if r["p"].size() < 2:
            continue
        var path: Array = chao.road_path(r["p"])
        var half: float = float(r["l"]) * 0.5 + float(r["c"]) * 0.4
        for q in path:
            var px: int = int(q.x + hw)
            var pz: int = int(q.y + hh)
            var rr: int = int(ceil(half))
            img.fill_rect(Rect2(px - rr, pz - rr, rr * 2 + 1, rr * 2 + 1).clip(Rect2(0, 0, W, H)), Color(0.33, 0.33, 0.36))
    # construções
    for inst in piece_nodes:
        if not is_instance_valid(inst) or not inst.has_meta("src"):
            continue
        var pd = PData.PIECES.get(str(inst.get_meta("src")))
        if pd == null:
            continue
        var k: int = int(pd["k"])
        if k > 3:
            continue
        var mn: Array = pd["mn"]
        var sz: Array = pd["sz"]
        var yaw: float = deg2rad(float(inst.get_meta("yaw")))
        var corners := []
        for cx in [0.0, 1.0]:
            for cz in [0.0, 1.0]:
                var lp := Vector3(float(mn[0]) + float(sz[0]) * cx, 0.0, float(mn[2]) + float(sz[2]) * cz)
                var wp: Vector3 = inst.translation + lp.rotated(Vector3.UP, yaw)
                corners.append(Vector2(wp.x + hw, wp.z + hh))
        var x0: float = 1e9
        var x1: float = -1e9
        var z0: float = 1e9
        var z1: float = -1e9
        for c2 in corners:
            x0 = min(x0, c2.x)
            x1 = max(x1, c2.x)
            z0 = min(z0, c2.y)
            z1 = max(z1, c2.y)
        var bc: Color = Color(0.78, 0.78, 0.8) if k == 3 else Color(0.62, 0.6, 0.62)
        if abs(sin(2.0 * yaw)) < 0.02:
            img.fill_rect(Rect2(x0, z0, x1 - x0, z1 - z0).clip(Rect2(0, 0, W, H)), bc)
            continue
        # preenche o retângulo girado (teste do ponto no espaço da peça)
        var inv: Basis = Basis(Vector3.UP, -yaw)
        img.lock()
        for zz in range(int(max(z0, 0.0)), int(min(z1 + 1.0, H))):
            for xx in range(int(max(x0, 0.0)), int(min(x1 + 1.0, W))):
                var lp2: Vector3 = inv.xform(Vector3(float(xx) - hw - inst.translation.x, 0.0, float(zz) - hh - inst.translation.z))
                if lp2.x >= float(mn[0]) and lp2.x <= float(mn[0]) + float(sz[0]) and lp2.z >= float(mn[2]) and lp2.z <= float(mn[2]) + float(sz[2]):
                    img.set_pixel(xx, zz, bc)
        img.unlock()
    tex = ImageTexture.new()
    tex.create_from_image(img, Texture.FLAG_FILTER)


var upd_t := 0.0


func _process(d: float) -> void:
    upd_t -= d
    if upd_t > 0.0:
        return
    upd_t = 0.033            # 30 redesenhos por segundo bastam para um minimapa
    var vs: Vector2 = get_viewport_rect().size
    rect_position = Vector2(vs.x - SIZE - 12.0, 52.0)
    update()


func _draw() -> void:
    var c := Vector2(SIZE, SIZE) * 0.5
    draw_rect(Rect2(Vector2.ZERO, Vector2(SIZE, SIZE)), Color(0.05, 0.1, 0.16, 0.85))
    if main == null or main.player == null or tex == null:
        return
    var p = main.player
    var full: bool = p.mode == "plane" or p.mode == "fall" or p.mode == "chute"
    var psz: Vector2 = Vector2(hw * 2.0, hh * 2.0)
    var yaw: float = p.rotation.y
    if full:
        var s: float = SIZE / psz.x
        draw_set_transform(c, 0.0, Vector2(s, s))
        draw_texture(tex, Vector2(-hw, -hh))
        _zone_ring(0.0, 0.0, Vector2.ZERO)
        # rota do avião
        if main.plane != null and is_instance_valid(main.plane):
            var pl: Vector3 = main.plane.translation
            var d: Vector3 = main.plane_dir
            draw_line(Vector2(pl.x - d.x * 260.0, pl.z - d.z * 260.0), Vector2(pl.x + d.x * 260.0, pl.z + d.z * 260.0), Color(1, 1, 1, 0.55), 2.0)
            draw_set_transform(c, 0.0, Vector2.ONE)
            _arrow(Vector2(pl.x, pl.z) * s, Vector2(d.x, d.z), 7.0, Color(1, 1, 1))
        draw_set_transform(c, 0.0, Vector2.ONE)
        var pp: Vector2 = Vector2(p.translation.x, p.translation.z) * s
        _arrow(pp, Vector2(-sin(yaw), -cos(yaw)), 6.0, Color(1.0, 0.85, 0.2))
    else:
        var s2: float = SIZE / WINDOW_M
        var th: float = -PI * 0.5 - atan2(-cos(yaw), -sin(yaw))
        draw_set_transform(c, th, Vector2(s2, s2))
        var pos := Vector2(p.translation.x, p.translation.z)
        draw_texture(tex, Vector2(-hw, -hh) - pos)
        _zone_ring(pos.x, pos.y, pos)
        # outros jogadores muito perto aparecem como pontos vermelhos (perigo)
        for b in main.bots:
            if is_instance_valid(b) and b.alive and b.phase == "ground":
                var rel := Vector2(b.translation.x, b.translation.z) - pos
                if rel.length() < 22.0:
                    draw_circle(rel, 1.6, Color(1, 0.2, 0.2))
        draw_set_transform(c, 0.0, Vector2.ONE)
        _arrow(Vector2.ZERO, Vector2(0, -1), 6.0, Color(1.0, 0.85, 0.2))
    draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
    draw_rect(Rect2(Vector2.ZERO, Vector2(SIZE, SIZE)), Color(1, 1, 1, 0.85), false, 2.0)


func _zone_ring(px: float, pz: float, rel_to: Vector2) -> void:
    var z = main.zone
    if z == null:
        return
    var pts := PoolVector2Array()
    for i in range(49):
        var a: float = TAU * float(i) / 48.0
        pts.append(Vector2(z.center.x + cos(a) * z.radius, z.center.z + sin(a) * z.radius) - rel_to)
    draw_polyline(pts, Color(1.0, 1.0, 1.0, 0.9), 1.6)


func _arrow(pos: Vector2, dir: Vector2, sz: float, col: Color) -> void:
    var f: Vector2 = dir.normalized()
    var r := Vector2(-f.y, f.x)
    var pts := PoolVector2Array([pos + f * sz, pos - f * sz * 0.7 + r * sz * 0.6, pos - f * sz * 0.35, pos - f * sz * 0.7 - r * sz * 0.6])
    draw_colored_polygon(pts, col)
    var line := PoolVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]])
    draw_polyline(line, Color(0, 0, 0, 0.9), 1.2)
