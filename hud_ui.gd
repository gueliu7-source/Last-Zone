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
    # ---- barra de vida ----
    var bw := 360.0
    var bh := 20.0
    var bx: float = cx - bw * 0.5
    var by: float = vs.y - 124.0
    draw_rect(Rect2(bx - 3, by - 3, bw + 6, bh + 6), Color(0, 0, 0, 0.65))
    var pct: float = clamp(shown / 100.0, 0.0, 1.0)
    var gp: float = clamp(ghost / 100.0, 0.0, 1.0)
    draw_rect(Rect2(bx, by, bw * gp, bh), Color(1, 1, 1, 0.85))
    var col: Color = Color(0.25, 0.9, 0.3)
    if pct < 0.55:
        col = Color(0.95, 0.8, 0.2)
    if pct < 0.28:
        col = Color(0.95, 0.2, 0.15)
        col.a = 0.82 + 0.18 * sin(OS.get_ticks_msec() * 0.012)
    draw_rect(Rect2(bx, by, bw * pct, bh), col)
    draw_rect(Rect2(bx, by, bw * pct, bh * 0.4), Color(1, 1, 1, 0.18))
    for i in range(1, 4):
        draw_line(Vector2(bx + bw * 0.25 * i, by), Vector2(bx + bw * 0.25 * i, by + bh), Color(0, 0, 0, 0.35), 1.0)
    _txt(font_s, Vector2(bx + bw * 0.5 - 14, by + 16), str(int(ceil(max(p.health, 0.0)))))
    # ---- uso do kit médico ----
    if p.use_i >= 0:
        var u: float = 1.0 - clamp(p.use_t / p.USE_TIME, 0.0, 1.0)
        draw_rect(Rect2(bx, by - 14, bw, 7), Color(0, 0, 0, 0.65))
        draw_rect(Rect2(bx, by - 14, bw * u, 7), Color(0.4, 1.0, 0.5))
        _txt(font_s, Vector2(bx, by - 18), "USANDO KIT MÉDICO...")
    # ---- espaços de itens ----
    var sz := 60.0
    var gap := 10.0
    var sx: float = cx - (sz * 3.0 + gap * 2.0) * 0.5
    var sy: float = vs.y - 96.0
    for i in range(3):
        var x: float = sx + (sz + gap) * i
        var r := Rect2(x, sy, sz, sz)
        var sl = p.slots[i]
        var using: bool = p.use_i == i
        draw_rect(r, Color(0.05, 0.07, 0.1, 0.72))
        draw_rect(r, Color(0.4, 1.0, 0.5, 0.95) if using else Color(1, 1, 1, 0.55), false, 2.0)
        _txt(font_s, Vector2(x + 5, sy + 15), str(4 + i), Color(1, 1, 0.6))
        if sl == null:
            continue
        var ic := Vector2(x + sz * 0.5, sy + sz * 0.52)
        if sl["kind"] == "health":
            draw_rect(Rect2(ic.x - 17, ic.y - 12, 34, 24), Color(0.95, 0.95, 0.95))
            draw_rect(Rect2(ic.x - 17, ic.y - 12, 34, 5), Color(0.75, 0.78, 0.8))
            draw_rect(Rect2(ic.x - 9, ic.y - 2, 18, 5), Color(0.9, 0.08, 0.1))
            draw_rect(Rect2(ic.x - 2.5, ic.y - 8, 5, 17), Color(0.9, 0.08, 0.1))
        else:
            var wc: Color = main.Items.AMMO_COLOR.get(sl["wid"], Color(1, 0.8, 0.2))
            draw_rect(Rect2(ic.x - 19, ic.y - 8, 38, 22), Color(0.3, 0.34, 0.22))
            draw_rect(Rect2(ic.x - 5, ic.y - 8, 10, 22), wc)
            for k in range(3):
                draw_rect(Rect2(ic.x - 15 + k * 12, ic.y - 17, 6, 9), Color(0.92, 0.72, 0.22))
        _txt(font_s, Vector2(x + sz - 24, sy + sz - 6), "x%d" % int(sl["n"]))
    _txt(font_s, Vector2(cx - 150, sy + sz + 18), "4/5/6 usar   •   7/8/9 soltar", Color(1, 1, 1, 0.7))
