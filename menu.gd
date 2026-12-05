extends Control
# Lobby estilo Free Fire + tela de carregamento. Personagem 3D no centro (gira ao arrastar),
# seleção de personagem, gráficos, editor de mapa e botão INICIAR.

const CharacterScript = preload("res://character.gd")
const CharGen = preload("res://char_gen.gd")
const SETTINGS := "user://settings.cfg"
const Wardrobe = preload("res://wardrobe.gd")

var lbl_err: Label
var gfx_btn: Button
var pix_btn: Button
var pixel := false
var hint_lbl: Label
var gfx := 2
const GFX_NAMES := ["MUITO BAIXO", "BAIXO", "ALTO", "ULTRA"]
const GFX_INFO := [
    "Muito baixo: o mais leve — sem sombras e sem mato, pouca distância de visão.",
    "Baixo: leve — sem sombras e com mato curto.",
    "Alto (padrão): sombras, mato, árvores ao vento e água animada. Cai sozinho para o leve se o FPS ficar baixo.",
    "Ultra: antisserrilhado FXAA, sombras em 4 camadas, bloom, nuvens, pássaros, partículas, água com brilho do sol e texturas extras. Precisa de PC forte.",
]
const GFX_SHORT := ["O mais leve: sem sombras e sem mato.", "Leve: sem sombras, mato curto.", "Padrão: sombras, mato e água animada.", "Resolução nativa, sombras, bloom e nuvens. PC forte."]
const TIPS := [
    "Fique de olho na zona: a tempestade fecha por etapas e machuca quem está fora.",
    "Caixas de saque: chegue perto e aperte E para pegar só o que você precisa.",
    "Ficar dentro da tempestade carrega o raio. Aperte V para atingir o ponto que você mira.",
    "Você só consegue usar munição das armas que está carregando.",
    "Armas brancas são silenciosas e fortes de perto. Pode valer mais que uma pistola sem munição.",
    "Segure G para mirar a granada e solte para lançar. Q troca o tipo.",
    "Granada de gelo deixa os inimigos lentos; fumaça esconde você; flash cega.",
    "Carros ajudam a fugir da zona, mas fazem barulho. Aperte E para entrar.",
    "Abra o paraquedas perto do chão, ou ele abre sozinho. Dá para escolher onde pousar.",
    "Quanto mais baixo o nível gráfico, mais FPS. F2 troca durante a partida.",
]

var font_cache := {}
var char_idx := 0
var sel_names: Array = CharGen.NAMES
var vc: TextureRect
var vp: Viewport
var chr = null
var yaw := 0.25
var spin := 0.0
var dragging := false
var tm := 0.0
var parts: Array = []
var ui: Control                # tudo do lobby (some no carregamento)
var name_lbl: Label
var thumbs: Array = []
var loading := false
var load_t := 0.0
var loader = null
var load_target := 0.0
var load_shown := 0.0
var load_stage := "Preparando..."
var load_frames := 0
var tip_i := 0
var packed = null
var go_editor := false
var outfit := {}
var wd_open := false
var wd_tab := 0
var wd: Control
var wd_rows: Control
var mode_ctrls: Array = []
var wd_btn: Button


func _ready() -> void:
    Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
    get_tree().paused = false
    get_tree().set_meta("modo_editor", false)
    get_tree().set_screen_stretch(SceneTree.STRETCH_MODE_2D, SceneTree.STRETCH_ASPECT_KEEP, Vector2(960, 540))
    get_viewport().fxaa = true
    OS.window_size = Vector2(1280, 720)
    OS.center_window()
    randomize()
    tip_i = randi() % TIPS.size()
    for i in range(46):
        parts.append([randf() * 960.0, randf() * 540.0, rand_range(8.0, 26.0), rand_range(1.0, 2.6), randf()])

    var cf := ConfigFile.new()
    cf.load(SETTINGS)
    gfx = int(clamp(int(cf.get_value("game", "gfx", 2)), 0, 3))
    pixel = bool(cf.get_value("game", "pixel", false))
    char_idx = int(clamp(int(cf.get_value("game", "char", 0)), 0, sel_names.size() - 1))

    _build_viewport()
    ui = Control.new()
    add_child(ui)
    ui.set_anchors_and_margins_preset(Control.PRESET_WIDE)
    ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _build_ui()
    _set_char(char_idx, false)

    lbl_err = Label.new()
    lbl_err.autowrap = true
    lbl_err.add_color_override("font_color", Color(1.0, 0.6, 0.5))
    add_child(lbl_err)
    lbl_err.anchor_left = 0.0
    lbl_err.anchor_right = 1.0
    lbl_err.anchor_top = 0.72
    lbl_err.anchor_bottom = 1.0
    lbl_err.margin_left = 16
    lbl_err.margin_right = -16
    lbl_err.margin_bottom = -8
    var bad: Array = _bad_scripts(["res://pecas_data.gd", "res://pieces.gd", "res://mapa_editor.gd", "res://main.gd"])
    if bad.size() > 0:
        _show_error("Estes arquivos têm erro e não carregam: " + ", ".join(PoolStringArray(bad)))


func _fnt(px: int):
    if not font_cache.has(px):
        font_cache[px] = _font(px)
    return font_cache[px]


func _box(col: Color, border: Color = Color(0, 0, 0, 0), bw: int = 0, rad: int = 4) -> StyleBoxFlat:
    var sb := StyleBoxFlat.new()
    sb.bg_color = col
    sb.border_color = border
    sb.set_border_width_all(bw)
    sb.set_corner_radius_all(rad)
    return sb


func _btn(text: String, px: int, base: Color, hover: Color, fc: Color = Color(1, 1, 1)) -> Button:
    var b := Button.new()
    b.text = text
    b.focus_mode = Control.FOCUS_NONE
    b.add_stylebox_override("normal", _box(base, Color(1, 1, 1, 0.25), 1))
    b.add_stylebox_override("hover", _box(hover, Color(1, 1, 1, 0.7), 1))
    b.add_stylebox_override("pressed", _box(hover.darkened(0.2), Color(1, 1, 1, 0.7), 1))
    b.add_color_override("font_color", fc)
    b.add_color_override("font_color_hover", fc)
    b.add_color_override("font_color_pressed", fc)
    var f = _fnt(px)
    if f != null:
        b.add_font_override("font", f)
    return b


func _place(c: Control, x: float, y: float, w: float, h: float) -> void:
    c.anchor_left = 0.0
    c.anchor_top = 0.0
    c.anchor_right = 0.0
    c.anchor_bottom = 0.0
    c.margin_left = x
    c.margin_top = y
    c.margin_right = x + w
    c.margin_bottom = y + h


func _label(text: String, px: int, col: Color, x: float, y: float, w: float, h: float, al: int = Label.ALIGN_LEFT) -> Label:
    var l := Label.new()
    l.text = text
    l.align = al
    l.valign = Label.VALIGN_CENTER
    l.add_color_override("font_color", col)
    l.add_color_override("font_color_shadow", Color(0, 0, 0, 0.7))
    l.add_constant_override("shadow_offset_x", 1)
    l.add_constant_override("shadow_offset_y", 1)
    var f = _fnt(px)
    if f != null:
        l.add_font_override("font", f)
    ui.add_child(l)
    _place(l, x, y, w, h)
    l.mouse_filter = Control.MOUSE_FILTER_IGNORE
    return l


func _build_viewport() -> void:
    # o personagem é desenhado em resolução dupla (840x880) e mostrado em 420x440: nítido, sem serrilhado
    vp = Viewport.new()
    vp.transparent_bg = true
    vp.own_world = true
    vp.world = World.new()
    vp.msaa = Viewport.MSAA_DISABLED
    vp.fxaa = true
    vp.size = Vector2(840, 880)
    vp.render_target_update_mode = Viewport.UPDATE_ALWAYS
    add_child(vp)
    vc = TextureRect.new()
    vc.texture = vp.get_texture()
    vc.expand = true
    vc.stretch_mode = TextureRect.STRETCH_SCALE
    vc.flip_v = true
    vc.mouse_filter = Control.MOUSE_FILTER_STOP
    add_child(vc)
    _place(vc, 270, 36, 420, 440)
    vc.connect("gui_input", self, "_vc_input")
    var env := Environment.new()
    env.background_mode = Environment.BG_CLEAR_COLOR
    env.ambient_light_color = Color(0.62, 0.66, 0.85)
    env.ambient_light_energy = 0.85
    var we := WorldEnvironment.new()
    we.environment = env
    vp.add_child(we)
    var cam := Camera.new()
    cam.fov = 30.0
    vp.add_child(cam)
    cam.translation = Vector3(0, 0.95, 4.6)
    cam.look_at(Vector3(0, 0.9, 0), Vector3.UP)
    cam.current = true
    var dl := DirectionalLight.new()
    dl.light_energy = 1.1
    dl.light_color = Color(1.0, 0.96, 0.9)
    vp.add_child(dl)
    dl.rotation_degrees = Vector3(-28, 30, 0)
    var rim := DirectionalLight.new()
    rim.light_energy = 0.5
    rim.light_color = Color(0.5, 0.65, 1.0)
    vp.add_child(rim)
    rim.rotation_degrees = Vector3(-15, 160, 0)


func _vc_input(ev) -> void:
    if loading:
        return
    if ev is InputEventMouseButton and ev.button_index == BUTTON_LEFT:
        dragging = ev.pressed
    elif ev is InputEventMouseMotion and dragging:
        yaw += ev.relative.x * 0.012
        spin = ev.relative.x * 0.012


func _build_ui() -> void:
    # topo: jogador
    _label("JOGADOR", 18, Color(1, 1, 1), 70, 14, 200, 22)
    name_lbl = _label("", 13, Color(1.0, 0.82, 0.25), 70, 36, 200, 18)
    # topo direita
    gfx_btn = _btn("", 12, Color(0.1, 0.12, 0.2, 0.85), Color(0.2, 0.25, 0.4, 0.95))
    ui.add_child(gfx_btn)
    _place(gfx_btn, 700, 12, 150, 30)
    gfx_btn.connect("pressed", self, "_gfx_next")
    pix_btn = _btn("", 12, Color(0.1, 0.12, 0.2, 0.85), Color(0.2, 0.25, 0.4, 0.95))
    ui.add_child(pix_btn)
    _place(pix_btn, 540, 12, 154, 30)
    pix_btn.connect("pressed", self, "_pixel_toggle")
    var eb := _btn("EDITOR", 12, Color(0.1, 0.12, 0.2, 0.85), Color(0.2, 0.25, 0.4, 0.95))
    ui.add_child(eb)
    _place(eb, 858, 12, 88, 30)
    eb.connect("pressed", self, "_go", [true])
    # painel de modo (esquerda)
    var pn := Panel.new()
    pn.add_stylebox_override("panel", _box(Color(0.04, 0.06, 0.12, 0.72), Color(1.0, 0.78, 0.2, 0.9), 0, 6))
    ui.add_child(pn)
    _place(pn, 16, 120, 222, 150)
    pn.mouse_filter = Control.MOUSE_FILTER_IGNORE
    mode_ctrls.append(pn)
    mode_ctrls.append(_label("MODO", 11, Color(1.0, 0.78, 0.2), 30, 128, 120, 18))
    mode_ctrls.append(_label("BATTLE ROYALE", 20, Color(1, 1, 1), 30, 148, 200, 28))
    mode_ctrls.append(_label("Solo  •  32 jogadores", 13, Color(0.8, 0.88, 1.0), 30, 178, 200, 20))
    mode_ctrls.append(_label("Mapa: Ilha", 13, Color(0.8, 0.88, 1.0), 30, 198, 200, 20))
    hint_lbl = _label("", 11, Color(0.65, 0.78, 0.95), 30, 220, 200, 44)
    hint_lbl.autowrap = true
    hint_lbl.valign = Label.VALIGN_TOP
    mode_ctrls.append(hint_lbl)
    wd_btn = _btn("ROUPAS", 16, Color(0.10, 0.12, 0.2, 0.9), Color(0.25, 0.3, 0.5, 0.95), Color(1.0, 0.85, 0.3))
    ui.add_child(wd_btn)
    _place(wd_btn, 16, 282, 222, 38)
    wd_btn.connect("pressed", self, "_wd_toggle")
    mode_ctrls.append(wd_btn)
    _build_wardrobe()
    # setas
    var lb := _btn("<", 22, Color(0.1, 0.12, 0.2, 0.8), Color(0.25, 0.3, 0.5, 0.95))
    ui.add_child(lb)
    _place(lb, 268, 236, 30, 56)
    lb.connect("pressed", self, "_step", [-1])
    var rb := _btn(">", 22, Color(0.1, 0.12, 0.2, 0.8), Color(0.25, 0.3, 0.5, 0.95))
    ui.add_child(rb)
    _place(rb, 662, 236, 30, 56)
    rb.connect("pressed", self, "_step", [1])
    # miniaturas dos personagens
    var n: int = sel_names.size()
    var tw := 56.0
    var gap := 8.0
    var x0: float = 480.0 - (n * tw + (n - 1) * gap) * 0.5
    for k in range(n):
        var st: Dictionary = CharGen.STYLES[sel_names[k]]
        var tb := Button.new()
        tb.focus_mode = Control.FOCUS_NONE
        tb.flat = false
        tb.text = str(sel_names[k]).substr(0, 1)
        tb.add_stylebox_override("normal", _box(st["suit"], Color(1, 1, 1, 0.3), 2, 6))
        tb.add_stylebox_override("hover", _box(Color(st["suit"]).lightened(0.2), Color(1, 1, 1, 0.8), 2, 6))
        tb.add_stylebox_override("pressed", _box(st["accent"], Color(1, 1, 1, 0.9), 2, 6))
        tb.add_color_override("font_color", st["accent"] if k != 1 and k != 6 else Color(1, 1, 1))
        tb.add_color_override("font_color_hover", Color(1, 1, 1))
        tb.add_color_override("font_color_pressed", Color(1, 1, 1))
        var f = _fnt(26)
        if f != null:
            tb.add_font_override("font", f)
        ui.add_child(tb)
        _place(tb, x0 + k * (tw + gap), 470, tw, tw)
        tb.connect("pressed", self, "_set_char", [k, true])
        thumbs.append(tb)
    # INICIAR
    var go := _btn("INICIAR", 30, Color(0.95, 0.55, 0.08), Color(1.0, 0.7, 0.2), Color(0.12, 0.06, 0.0))
    go.add_stylebox_override("normal", _box(Color(0.95, 0.55, 0.08), Color(1.0, 0.9, 0.5), 2, 8))
    go.add_stylebox_override("hover", _box(Color(1.0, 0.7, 0.2), Color(1, 1, 1), 2, 8))
    ui.add_child(go)
    _place(go, 700, 450, 244, 76)
    go.connect("pressed", self, "_go", [false])
    _label("Enter / Espaço", 11, Color(1, 1, 1, 0.55), 700, 428, 244, 18, Label.ALIGN_CENTER)
    _label("Arraste o personagem para girar  •  ← → troca", 11, Color(1, 1, 1, 0.5), 16, 500, 330, 20)
    _gfx_text()


func _rebuild_model() -> void:
    if chr != null:
        chr.queue_free()
        chr = null
    chr = CharacterScript.new()
    vp.add_child(chr)
    var nm: String = str(sel_names[char_idx])
    if not chr.setup("gen://" + Wardrobe.spec(nm, outfit), 1.75, 0.0, 0.02):
        chr.queue_free()
        chr = null


# ---------------------------------------------------------------- guarda-roupa
func _build_wardrobe() -> void:
    wd = Control.new()
    wd.visible = false
    ui.add_child(wd)
    _place(wd, 12, 58, 250, 386)
    var bg := Panel.new()
    bg.add_stylebox_override("panel", _box(Color(0.04, 0.06, 0.12, 0.85), Color(1.0, 0.78, 0.2, 0.9), 1, 6))
    wd.add_child(bg)
    _place(bg, 0, 0, 250, 386)
    for t in range(Wardrobe.TABS.size()):
        var tb := _btn(str(Wardrobe.TABS[t][0]), 11, Color(0.10, 0.12, 0.2, 0.9), Color(0.25, 0.3, 0.5, 0.95))
        wd.add_child(tb)
        _place(tb, 6 + t * 61, 6, 59, 28)
        tb.connect("pressed", self, "_wd_tab", [t])
    wd_rows = Control.new()
    wd.add_child(wd_rows)
    _place(wd_rows, 0, 40, 250, 300)
    var rb := _btn("SORTEAR", 12, Color(0.10, 0.12, 0.2, 0.9), Color(0.25, 0.3, 0.5, 0.95))
    wd.add_child(rb)
    _place(rb, 6, 346, 74, 34)
    rb.connect("pressed", self, "_wd_random")
    var xb := _btn("ORIGINAL", 12, Color(0.10, 0.12, 0.2, 0.9), Color(0.25, 0.3, 0.5, 0.95))
    wd.add_child(xb)
    _place(xb, 84, 346, 80, 34)
    xb.connect("pressed", self, "_wd_reset")
    var ok := _btn("PRONTO", 12, Color(0.95, 0.55, 0.08), Color(1.0, 0.7, 0.2), Color(0.12, 0.06, 0.0))
    wd.add_child(ok)
    _place(ok, 168, 346, 76, 34)
    ok.connect("pressed", self, "_wd_toggle")


func _wd_toggle() -> void:
    wd_open = not wd_open
    wd.visible = wd_open
    for c in mode_ctrls:
        if c != wd_btn:
            c.visible = not wd_open
    wd_btn.visible = not wd_open
    if wd_open:
        _wd_fill()


func _wd_tab(t: int) -> void:
    wd_tab = t
    _wd_fill()


func _wd_fill() -> void:
    for c in wd_rows.get_children():
        c.queue_free()
    var items: Array = Wardrobe.TABS[wd_tab][1]
    var y := 0.0
    for it in items:
        var key: String = it[0]
        var l := Label.new()
        l.text = str(it[1])
        l.add_color_override("font_color", Color(0.8, 0.88, 1.0))
        var f = _fnt(12)
        if f != null:
            l.add_font_override("font", f)
        wd_rows.add_child(l)
        _place(l, 12, y, 220, 16)
        var lb := _btn("<", 16, Color(0.10, 0.12, 0.2, 0.9), Color(0.25, 0.3, 0.5, 0.95))
        wd_rows.add_child(lb)
        _place(lb, 12, y + 17, 34, 26)
        lb.connect("pressed", self, "_wd_step", [key, -1, bool(it[2])])
        var rb := _btn(">", 16, Color(0.10, 0.12, 0.2, 0.9), Color(0.25, 0.3, 0.5, 0.95))
        wd_rows.add_child(rb)
        _place(rb, 204, y + 17, 34, 26)
        rb.connect("pressed", self, "_wd_step", [key, 1, bool(it[2])])
        if bool(it[2]):
            var sw := Panel.new()
            sw.add_stylebox_override("panel", _box(outfit[key], Color(1, 1, 1, 0.8), 2, 4))
            wd_rows.add_child(sw)
            _place(sw, 52, y + 17, 146, 26)
            sw.mouse_filter = Control.MOUSE_FILTER_IGNORE
        else:
            var vl := Label.new()
            vl.text = str(Wardrobe.LABEL.get(outfit[key], outfit[key]))
            vl.align = Label.ALIGN_CENTER
            vl.valign = Label.VALIGN_CENTER
            vl.add_color_override("font_color", Color(1, 1, 1))
            var f2 = _fnt(13)
            if f2 != null:
                vl.add_font_override("font", f2)
            wd_rows.add_child(vl)
            _place(vl, 52, y + 17, 146, 26)
        y += 49.0


func _wd_step(key: String, d: int, is_color: bool) -> void:
    if is_color:
        var sw: Array = Wardrobe.swatches(key)
        var cur: Color = outfit[key]
        var bi := 0
        var bd := 1e9
        for i in range(sw.size()):
            var c: Color = sw[i]
            var dist: float = Vector3(c.r - cur.r, c.g - cur.g, c.b - cur.b).length()
            if dist < bd:
                bd = dist
                bi = i
        # se a cor atual não está na paleta, o primeiro clique vai para a mais próxima
        var ni: int = bi if bd > 0.02 else (bi + d + sw.size()) % sw.size()
        outfit[key] = sw[ni]
    else:
        var opts: Array = Wardrobe.OPTIONS[key]
        var i2: int = opts.find(outfit[key])
        outfit[key] = opts[(i2 + d + opts.size()) % opts.size()]
    _wd_apply()


func _wd_apply() -> void:
    Wardrobe.save(str(sel_names[char_idx]), outfit)
    _rebuild_model()
    _wd_fill()


func _wd_random() -> void:
    var rng := RandomNumberGenerator.new()
    rng.randomize()
    outfit = Wardrobe.random_outfit(str(sel_names[char_idx]), rng)
    _wd_apply()


func _wd_reset() -> void:
    outfit = Wardrobe.base_for(str(sel_names[char_idx]))
    _wd_apply()


func _step(d: int) -> void:
    _set_char((char_idx + d + sel_names.size()) % sel_names.size(), true)


func _set_char(k: int, save: bool) -> void:
    char_idx = k
    if chr != null:
        chr.queue_free()
        chr = null
    outfit = Wardrobe.saved(str(sel_names[k]))
    _rebuild_model()
    if wd_open:
        _wd_fill()
    name_lbl.text = "Personagem: " + str(sel_names[k]).to_upper()
    for i in range(thumbs.size()):
        thumbs[i].modulate = Color(1, 1, 1, 1) if i == k else Color(0.55, 0.55, 0.6, 0.85)
        thumbs[i].rect_scale = Vector2(1.12, 1.12) if i == k else Vector2.ONE
        thumbs[i].rect_pivot_offset = Vector2(28, 28)
    if save:
        var cf := ConfigFile.new()
        cf.load(SETTINGS)
        cf.set_value("game", "char", k)
        cf.save(SETTINGS)


func _unhandled_key_input(ev) -> void:
    if loading or not (ev is InputEventKey) or not ev.pressed or ev.echo:
        return
    if wd_open:
        return
    if ev.scancode == KEY_LEFT or ev.scancode == KEY_A:
        _step(-1)
    elif ev.scancode == KEY_RIGHT or ev.scancode == KEY_D:
        _step(1)
    elif ev.scancode == KEY_ENTER or ev.scancode == KEY_KP_ENTER or ev.scancode == KEY_SPACE:
        _go(false)


func _process(delta: float) -> void:
    tm += delta
    if not dragging:
        spin = lerp(spin, 0.0, 0.08)
        yaw += delta * 0.18 if not loading else 0.0
    if chr != null:
        chr.rotation.y = yaw
    for p in parts:
        p[1] -= p[2] * delta
        if p[1] < -4.0:
            p[1] = 544.0
            p[0] = randf() * 960.0
    if loading:
        _load_step(delta)
    update()


func _draw() -> void:
    var vs := Vector2(960, 540)
    var top := Color(0.04, 0.06, 0.14)
    var bot := Color(0.17, 0.07, 0.22)
    draw_polygon(PoolVector2Array([Vector2(0, 0), Vector2(vs.x, 0), vs, Vector2(0, vs.y)]), PoolColorArray([top, top, bot, bot]))
    # feixes de luz diagonais
    for i in range(5):
        var x: float = 120.0 + i * 190.0 + sin(tm * 0.3 + i) * 20.0
        var c := Color(0.55, 0.65, 1.0, 0.045)
        draw_polygon(PoolVector2Array([Vector2(x, 0), Vector2(x + 70, 0), Vector2(x - 150, 540), Vector2(x - 260, 540)]), PoolColorArray([c, c, c, c]))
    var acc: Color = CharGen.STYLES[sel_names[char_idx]]["accent"]
    # halo atrás do personagem
    for r in range(6):
        var a: float = 0.05 - r * 0.007
        draw_circle(Vector2(480, 270), 210.0 - r * 26.0, Color(acc.r, acc.g, acc.b, max(a, 0.0)))
    for p in parts:
        var al: float = 0.15 + 0.25 * abs(sin(tm * 0.8 + p[4] * 6.0))
        draw_circle(Vector2(p[0], p[1]), p[3], Color(0.8, 0.9, 1.0, al))
    # plataforma
    var cx := 480.0
    var cy := 414.0
    for k in range(3):
        var pts := PoolVector2Array()
        var rr: float = 120.0 - k * 22.0
        for s in range(41):
            var an: float = float(s) / 40.0 * TAU
            pts.append(Vector2(cx + cos(an) * rr, cy + sin(an) * rr * 0.22))
        var c2 := Color(acc.r, acc.g, acc.b, 0.8 - k * 0.22)
        draw_polyline(pts, c2, 2.0 - k * 0.4, true)
    var pulse: float = 0.5 + 0.5 * sin(tm * 2.0)
    draw_circle(Vector2(cx, cy), 6.0 + pulse * 2.0, Color(acc.r, acc.g, acc.b, 0.0))
    # barra superior + avatar
    draw_rect(Rect2(0, 0, 960, 52), Color(0, 0, 0, 0.35))
    draw_rect(Rect2(0, 52, 960, 2), Color(1.0, 0.78, 0.2, 0.7))
    var st: Dictionary = CharGen.STYLES[sel_names[char_idx]]
    draw_rect(Rect2(14, 6, 44, 44), st["suit"])
    draw_rect(Rect2(14, 6, 44, 44), Color(1, 1, 1, 0.8), false, 2.0)
    var f = _fnt(30)
    if f != null:
        draw_string(f, Vector2(25, 41), str(sel_names[char_idx]).substr(0, 1), st["accent"])
    var ft = _fnt(26)
    if ft != null:
        var tx: String = "ÚLTIMA ZONA"
        var w: float = ft.get_string_size(tx).x
        draw_string(ft, Vector2(480 - w * 0.5 + 2, 38 + 2), tx, Color(0, 0, 0, 0.6))
        draw_string(ft, Vector2(480 - w * 0.5, 38), tx, Color(1.0, 0.85, 0.3))
    # nome grande do personagem
    var fb = _fnt(34)
    if fb != null and not loading:
        var nm: String = str(sel_names[char_idx]).to_upper()
        var w2: float = fb.get_string_size(nm).x
        draw_string(fb, Vector2(480 - w2 * 0.5, 458), nm, Color(1, 1, 1))
    if loading:
        _draw_loading()


func _draw_loading() -> void:
    var vs := Vector2(960, 540)
    draw_rect(Rect2(Vector2.ZERO, vs), Color(0.03, 0.04, 0.09, 1.0))
    var acc: Color = CharGen.STYLES[sel_names[char_idx]]["accent"]
    var ft = _fnt(44)
    if ft != null:
        draw_string(ft, Vector2(58, 130), "ÚLTIMA ZONA", Color(1.0, 0.85, 0.3))
    var fs = _fnt(16)
    if fs != null:
        draw_string(fs, Vector2(60, 160), "BATTLE ROYALE  •  ILHA  •  32 JOGADORES", Color(0.75, 0.85, 1.0))
        draw_string(fs, Vector2(60, 400), "DICA", Color(1.0, 0.78, 0.2))
    var fm = _fnt(20)
    var tip: String = TIPS[tip_i]
    if fm != null:
        # quebra simples em duas linhas
        var words: PoolStringArray = tip.split(" ")
        var l1 := ""
        var l2 := ""
        for w in words:
            if fm.get_string_size(l1 + " " + w).x < 560.0 and l2 == "":
                l1 += ("" if l1 == "" else " ") + w
            else:
                l2 += ("" if l2 == "" else " ") + w
        draw_string(fm, Vector2(60, 428), l1, Color(1, 1, 1))
        draw_string(fm, Vector2(60, 454), l2, Color(1, 1, 1))
    # barra de progresso
    var bx := 60.0
    var by := 490.0
    var bw := 840.0
    draw_rect(Rect2(bx - 2, by - 2, bw + 4, 14), Color(0, 0, 0, 0.7))
    draw_rect(Rect2(bx, by, bw, 10), Color(0.15, 0.18, 0.28))
    var pw: float = bw * clamp(load_shown, 0.0, 1.0)
    draw_rect(Rect2(bx, by, pw, 10), Color(1.0, 0.65, 0.12))
    draw_rect(Rect2(bx, by, pw, 4), Color(1.0, 0.85, 0.5, 0.7))
    # brilho que corre
    var gx: float = bx + fmod(tm * 300.0, max(pw, 1.0))
    draw_rect(Rect2(gx, by, min(40.0, bx + pw - gx), 10), Color(1, 1, 1, 0.25))
    if fs != null:
        draw_string(fs, Vector2(bx, by - 8), load_stage, Color(0.8, 0.9, 1.0))
        var pc: String = "%d%%" % int(clamp(load_shown, 0.0, 1.0) * 100.0)
        draw_string(fs, Vector2(bx + bw - fs.get_string_size(pc).x, by - 8), pc, Color(1, 1, 1))
    # indicador girando
    for i in range(8):
        var an: float = tm * 6.0 + i * TAU / 8.0
        draw_circle(Vector2(900, 120) + Vector2(cos(an), sin(an)) * 16.0, 3.5 - i * 0.3, Color(acc.r, acc.g, acc.b, 1.0 - i * 0.11))


func _load_start(editor: bool) -> void:
    loading = true
    go_editor = editor
    load_t = 0.0
    load_frames = 0
    load_shown = 0.0
    load_target = 0.05
    load_stage = "Preparando..."
    ui.visible = false
    lbl_err.visible = false
    vc.rect_position = Vector2(560, 36)
    vc.mouse_filter = Control.MOUSE_FILTER_IGNORE
    get_tree().set_meta("modo_editor", editor)
    loader = ResourceLoader.load_interactive("res://main.tscn")
    if loader == null:
        loading = false
        ui.visible = true
        _show_error("Não consegui abrir o jogo. Texto copiado — cole no chat.")


func _load_step(delta: float) -> void:
    load_t += delta
    load_frames += 1
    if int(load_t * 0.5 + 0.0) != int((load_t - delta) * 0.5):
        tip_i = (tip_i + 1) % TIPS.size()
    if packed == null and loader != null:
        # carrega os recursos (scripts e cena) em fatias pequenas, para a barra continuar animando
        var t0: int = OS.get_ticks_msec()
        while OS.get_ticks_msec() - t0 < 12:
            var r: int = loader.poll()
            if r == ERR_FILE_EOF:
                packed = loader.get_resource()
                loader = null
                break
            elif r != OK:
                loading = false
                ui.visible = true
                _show_error("Erro carregando o jogo (%d)." % r)
                return
        if loader != null:
            var stages: int = max(loader.get_stage_count(), 1)
            load_target = 0.05 + 0.6 * float(loader.get_stage()) / float(stages)
            load_stage = "Carregando arquivos do jogo..."
    if packed != null:
        load_target = 0.88
        load_stage = "Construindo a ilha, bots e itens..."
    load_shown = lerp(load_shown, load_target, 0.12)
    # mínimo de ~1.6 s para dar para ler a dica; depois entra no jogo
    if packed != null and load_t > 1.6 and load_frames > 6:
        load_shown = 0.92
        load_target = 0.95
        load_stage = "Construindo a ilha, bots e itens... (pode levar alguns segundos)"
        set_process(false)
        update()
        yield(get_tree(), "idle_frame")
        yield(get_tree(), "idle_frame")
        vp.render_target_update_mode = Viewport.UPDATE_DISABLED
        get_tree().change_scene_to(packed)


func _pixel_toggle() -> void:
    pixel = not pixel
    var cf := ConfigFile.new()
    cf.load("user://settings.cfg")
    cf.set_value("game", "pixel", pixel)
    cf.save("user://settings.cfg")
    _gfx_text()


func _gfx_text() -> void:
    pix_btn.text = "PIXELADO: " + ("SIM" if pixel else "NÃO")
    pix_btn.hint_tooltip = "Modo pixelado: desenha em 960x540 e estica a imagem. Dá mais FPS em PC fraco, mas a imagem fica serrilhada."
    gfx_btn.text = "GRÁFICOS: " + GFX_NAMES[gfx]
    gfx_btn.hint_tooltip = GFX_INFO[gfx]
    if hint_lbl != null:
        hint_lbl.text = GFX_SHORT[gfx]


func _gfx_next() -> void:
    gfx = (gfx + 1) % 4
    var cf := ConfigFile.new()
    cf.load("user://settings.cfg")
    cf.set_value("game", "gfx", gfx)
    cf.save("user://settings.cfg")
    _gfx_text()


func _font(size_px: int):
    var data = load("res://font.ttf")
    if data == null:
        return null
    var f := DynamicFont.new()
    f.font_data = data
    f.size = size_px
    return f


func _bad_scripts(paths: Array) -> Array:
    var bad := []
    for p in paths:
        var s = load(p)
        if s == null or not (s is Script) or not s.can_instance():
            bad.append(p)
    return bad


# últimas linhas de erro do log do Godot (para eu conseguir ver o que deu errado)
func _log_tail() -> String:
    var path := "user://logs/godot.log"
    var f := File.new()
    if not f.file_exists(path) or f.open(path, File.READ) != OK:
        return "(sem arquivo de log)"
    var txt: String = f.get_as_text()
    f.close()
    var lines: PoolStringArray = txt.split("\n")
    var out := []
    var i: int = lines.size() - 1
    while i >= 0 and out.size() < 12:
        var l: String = lines[i]
        if "ERROR" in l or "SCRIPT" in l or "Parse" in l or "Parser" in l or "res://" in l:
            out.push_front(l.strip_edges())
        i -= 1
    if out.empty():
        return "(log sem erros)"
    return "\n".join(PoolStringArray(out))


func _show_error(head: String) -> void:
    var t: String = head + "\n" + _log_tail()
    lbl_err.text = t
    OS.clipboard = t


func _go(editor: bool) -> void:
    if loading:
        return
    var need := ["res://main.gd"]
    if editor:
        need = ["res://pecas_data.gd", "res://pieces.gd", "res://mapa_editor.gd", "res://main.gd"]
    var bad: Array = _bad_scripts(need)
    if bad.size() > 0:
        _show_error("NÃO deu para abrir (erro em: " + ", ".join(PoolStringArray(bad)) + "). Texto copiado — cole no chat.")
        return
    _load_start(editor)
