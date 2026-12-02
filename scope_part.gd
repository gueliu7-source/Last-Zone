extends Control
# Peças desenhadas da luneta: corpo escuro (embaixo da lente) e retículo (em cima da lente).

var kind := "housing"
var ui = null


func _draw() -> void:
    if ui == null or not ui.active:
        return
    var c: Vector2 = ui.center
    var r: float = ui.radius
    var vs: Vector2 = rect_size
    if kind == "housing":
        # tubo da luneta descendo até a borda da tela
        var body := Color(0.04, 0.04, 0.05, 1.0)
        var pts := PoolVector2Array([Vector2(c.x - r * 0.62, c.y + r * 0.8), Vector2(c.x + r * 0.62, c.y + r * 0.8),
            Vector2(c.x + r * 1.15, vs.y + 4.0), Vector2(c.x - r * 1.15, vs.y + 4.0)])
        draw_colored_polygon(pts, body)
        draw_rect(Rect2(c.x - r * 0.12, c.y + r * 0.9, r * 0.24, vs.y - c.y), Color(0.09, 0.09, 0.1, 1.0))
        # botões de ajuste nos lados do aro
        draw_circle(Vector2(c.x + r * 1.17, c.y), r * 0.075, body)
        draw_circle(Vector2(c.x, c.y - r * 1.17), r * 0.075, body)
        return
    # retículo
    var dark := Color(0.02, 0.02, 0.02, 0.92)
    var red := Color(1.0, 0.18, 0.08, 0.95)
    var orange := Color(1.0, 0.55, 0.1, 0.95)
    match ui.scope_type:
        "red":
            draw_circle(c, max(r * 0.02, 2.0), red)
            draw_arc(c, r * 0.12, 0.0, TAU, 40, Color(1.0, 0.2, 0.1, 0.7), 1.6)
            for i in range(4):
                var a: float = i * PI * 0.5
                draw_line(c + Vector2(cos(a), sin(a)) * r * 0.12, c + Vector2(cos(a), sin(a)) * r * 0.2, red, 1.6)
        "mid":
            draw_line(Vector2(c.x - r * 0.97, c.y), Vector2(c.x - r * 0.1, c.y), dark, 2.0)
            draw_line(Vector2(c.x + r * 0.1, c.y), Vector2(c.x + r * 0.97, c.y), dark, 2.0)
            draw_line(Vector2(c.x, c.y - r * 0.97), Vector2(c.x, c.y - r * 0.1), dark, 2.0)
            draw_line(Vector2(c.x, c.y + r * 0.1), Vector2(c.x, c.y + r * 0.97), dark, 2.0)
            draw_arc(c, r * 0.075, 0.0, TAU, 32, orange, 2.0)
            draw_circle(c, max(r * 0.014, 2.0), orange)
            for i in range(4):
                var yy: float = c.y + r * (0.22 + i * 0.16)
                draw_line(Vector2(c.x - r * (0.07 - i * 0.012), yy), Vector2(c.x + r * (0.07 - i * 0.012), yy), dark, 1.8)
        "long":
            draw_line(Vector2(c.x - r * 0.97, c.y), Vector2(c.x - r * 0.06, c.y), dark, 1.3)
            draw_line(Vector2(c.x + r * 0.06, c.y), Vector2(c.x + r * 0.97, c.y), dark, 1.3)
            draw_line(Vector2(c.x, c.y - r * 0.97), Vector2(c.x, c.y - r * 0.06), dark, 1.3)
            draw_line(Vector2(c.x, c.y + r * 0.06), Vector2(c.x, c.y + r * 0.97), dark, 1.3)
            for s in [-1.0, 1.0]:
                draw_line(Vector2(c.x + s * r * 0.4, c.y), Vector2(c.x + s * r * 0.97, c.y), dark, 5.0)
                draw_line(Vector2(c.x, c.y + s * r * 0.4), Vector2(c.x, c.y + s * r * 0.97), dark, 5.0)
            for i in range(1, 6):
                for s in [-1.0, 1.0]:
                    draw_circle(Vector2(c.x + s * r * 0.07 * i, c.y), 2.0, dark)
                    draw_circle(Vector2(c.x, c.y + s * r * 0.07 * i), 2.0, dark)
            draw_circle(c, 2.2, red)
    # zoom escrito no aro
    var font: Font = get_font("font", "Label")
    if font != null:
        draw_string(font, Vector2(c.x - 9.0, c.y + r + r * 0.12), "x" + str(ui.zoom_txt), Color(0.75, 0.78, 0.82, 0.85))
