extends Control
# Barra de vida, 3 espaços de itens e barra de uso do kit médico.

var main = null
var font = null
var font_s = null
var shown := 100.0        # vida desenhada (suave)
var ghost := 100.0        # rastro branco do dano


func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    set_anchors_and_margins_preset(Control.PRESET_WIDE)


var upd_t := 0.0


func _process(delta: float) -> void:
    if main == null or main.player == null:
        return
    var h: float = max(main.player.health, 0.0)
    shown = lerp(shown, h, min(delta * 10.0, 1.0))
    if ghost > shown:
        ghost = max(shown, ghost - delta * 22.0)
    else:
        ghost = shown
    upd_t -= delta
    if upd_t <= 0.0:
        upd_t = 0.025
        update()


func _txt(f, pos: Vector2, s: String, col: Color = Color(1, 1, 1)) -> void:
    if f != null:
        draw_string(f, pos, s, col)


func _draw() -> void:
    if main == null or main.player == null:
        return
    var p = main.player
    var vs: Vector2 = get_viewport_rect().size
    var cx: float = vs.x * 0.5
    var x0 := 14.0
    var bw := 230.0
    var bh := 13.0
    var iy: float = vs.y - 14.0 - 34.0                 # linha dos itens (4/5/6)
    var wy: float = iy - 6.0 - 54.0                    # linha das armas (1/2/3)
    var by: float = wy - 10.0 - bh                     # barra de vida
    # ---- abates (em cima da barra de vida) ----
    _txt(font, Vector2(x0, by - 30), "ABATES: %d" % main.kills, Color(1, 1, 1, 0.95))
    if p.mode == "drive" and p.vehicle != null:
        _txt(font_s, Vector2(x0 + 118, by - 30), "CARRO %d%%  •  %d km/h" % [int(p.vehicle.hp / 3.0), int(abs(p.vehicle.speed) * 3.6)], Color(1, 0.9, 0.5))
    # ---- barra de vida ----
    draw_rect(Rect2(x0 - 2, by - 2, bw + 4, bh + 4), Color(0, 0, 0, 0.6))
    var pct: float = clamp(shown / 100.0, 0.0, 1.0)
    var gp: float = clamp(ghost / 100.0, 0.0, 1.0)
    draw_rect(Rect2(x0, by, bw * gp, bh), Color(1, 1, 1, 0.85))
    var col: Color = Color(0.25, 0.9, 0.3)
    if pct < 0.55:
        col = Color(0.95, 0.8, 0.2)
    if pct < 0.28:
        col = Color(0.95, 0.2, 0.15)
        col.a = 0.82 + 0.18 * sin(OS.get_ticks_msec() * 0.012)
    draw_rect(Rect2(x0, by, bw * pct, bh), col)
    draw_rect(Rect2(x0, by, bw * pct, bh * 0.4), Color(1, 1, 1, 0.18))
    for i in range(1, 4):
        draw_line(Vector2(x0 + bw * 0.25 * i, by), Vector2(x0 + bw * 0.25 * i, by + bh), Color(0, 0, 0, 0.35), 1.0)
    _txt(font_s, Vector2(x0 + bw * 0.5 - 10, by + 12), str(int(ceil(max(p.health, 0.0)))))
    # ---- carga da tempestade (V) ----
    var cy: float = by - 20.0
    var cp: float = clamp(p.charge / p.CHARGE_MAX, 0.0, 1.0)
    var rdy: bool = p.charge >= p.BOLT_COST
    draw_rect(Rect2(x0 - 2, cy - 2, bw + 4, 9), Color(0, 0, 0, 0.6))
    var cc: Color = Color(0.45, 0.6, 0.95)
    if rdy:
        cc = Color(0.75, 0.9, 1.0)
        cc.a = 0.8 + 0.2 * sin(OS.get_ticks_msec() * 0.015)
    draw_rect(Rect2(x0, cy, bw * cp, 5), cc)
    draw_line(Vector2(x0 + bw * p.BOLT_COST / p.CHARGE_MAX, cy), Vector2(x0 + bw * p.BOLT_COST / p.CHARGE_MAX, cy + 5), Color(1, 1, 1, 0.8), 1.0)
    _txt(font_s, Vector2(x0 + bw + 8, cy + 6), "V RAIO", Color(0.75, 0.9, 1.0) if rdy else Color(1, 1, 1, 0.5))
    # ---- uso do kit médico ----
    if p.use_i >= 0:
        var u: float = 1.0 - clamp(p.use_t / p.USE_TIME, 0.0, 1.0)
        draw_rect(Rect2(x0, by - 36, bw, 5), Color(0, 0, 0, 0.65))
        draw_rect(Rect2(x0, by - 36, bw * u, 5), Color(0.4, 1.0, 0.5))
        _txt(font_s, Vector2(x0, by - 40), "USANDO KIT MÉDICO...")
    # ---- espaços de arma (1/2/3) ----
    var ww := 108.0
    var wh := 54.0
    for i in range(3):
        var x: float = x0 + (ww + 6.0) * i
        var r := Rect2(x, wy, ww, wh)
        var id: String = str(p.wslots[i])
        var held: bool = id != "" and p.armed and p.wid == id
        draw_rect(r, Color(0.05, 0.07, 0.1, 0.72))
        draw_rect(r, Color(1.0, 0.9, 0.35, 1.0) if held else Color(1, 1, 1, 0.45), false, 2.0 if held else 1.0)
        _txt(font_s, Vector2(x + 4, wy + 13), str(1 + i), Color(1, 1, 0.6))
        if id == "":
            continue
        var nm: String = str(main.Weapons.get_data(id)["name"]).to_upper()
        if nm.length() > 10:
            nm = nm.substr(0, 10)
        _txt(font_s, Vector2(x + 16, wy + 13), nm, Color(1, 1, 1, 0.95 if held else 0.7))
        if main.icons != null and main.icons.tex.has(id):
            var ia: float = 1.0 if held else 0.7
            draw_texture_rect(main.icons.tex[id], Rect2(x + ww - 74, wy + 14, 72, 36), false, Color(1, 1, 1, ia))
        var am: String = ""
        var low := false
        if held:
            am = "%d / %d" % [p.ammo, p.reserve]
            low = (p.ammo + p.reserve) <= 0
            if p.reloading:
                am = "recarregando"
            if bool(main.Weapons.get_data(id).get("melee", false)):
                am = "CORPO A CORPO"
                low = false
        else:
            var st = p.wstate.get(id, [0, 0])
            am = "%d / %d" % [int(st[0]), int(st[1])]
            if bool(main.Weapons.get_data(id).get("melee", false)):
                am = "branca"
        _txt(font_s, Vector2(x + 6, wy + wh - 6), am, Color(1.0, 0.35, 0.3) if low else Color(0.85, 0.95, 1.0, 0.95 if held else 0.65))
    # ---- espaços de itens (4/5/6) ----
    var sz := 34.0
    var gap := 6.0
    for i in range(3):
        var x: float = x0 + (sz + gap) * i
        var r := Rect2(x, iy, sz, sz)
        var sl = p.slots[i]
        var using: bool = p.use_i == i
        draw_rect(r, Color(0.05, 0.07, 0.1, 0.72))
        draw_rect(r, Color(0.4, 1.0, 0.5, 0.95) if using else Color(1, 1, 1, 0.45), false, 1.5 if using else 1.0)
        _txt(font_s, Vector2(x + 3, iy + 11), str(4 + i), Color(1, 1, 0.6))
        if sl == null:
            continue
        var ic := Vector2(x + sz * 0.5, iy + sz * 0.56)
        if sl["kind"] == "health":
            draw_rect(Rect2(ic.x - 10, ic.y - 7, 20, 14), Color(0.95, 0.95, 0.95))
            draw_rect(Rect2(ic.x - 5, ic.y - 1, 10, 3), Color(0.9, 0.08, 0.1))
            draw_rect(Rect2(ic.x - 1.5, ic.y - 5, 3, 10), Color(0.9, 0.08, 0.1))
        else:
            var wc: Color = main.Items.AMMO_COLOR.get(sl["wid"], Color(1, 0.8, 0.2))
            var usable: bool = p.owned.has(str(sl["wid"]))
            var a: float = 1.0 if usable else 0.35
            draw_rect(Rect2(ic.x - 11, ic.y - 5, 22, 13), Color(0.3, 0.34, 0.22, a))
            draw_rect(Rect2(ic.x - 3, ic.y - 5, 6, 13), Color(wc.r, wc.g, wc.b, a))
            for k in range(3):
                draw_rect(Rect2(ic.x - 9 + k * 7, ic.y - 10, 4, 5), Color(0.92, 0.72, 0.22, a))
        _txt(font_s, Vector2(x + sz - 16, iy + sz - 3), "x%d" % int(sl["n"]))
    # ---- granada ----
    if p.mode == "ground" and p.gren_total() > 0:
        _txt(font_s, Vector2(x0 + (sz + gap) * 3 + 6, iy + 14), "GRANADA: %s x%d" % [main.Grenade.NAMES[p.gren_sel], int(p.gren[p.gren_sel])], Color(1, 1, 1, 0.9))
        _txt(font_s, Vector2(x0 + (sz + gap) * 3 + 6, iy + 30), "[Q] troca  [G] joga", Color(1, 1, 1, 0.55))
