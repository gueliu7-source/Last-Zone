extends Control
# Menu inicial: JOGAR ou EDITOR DE MAPA (e mostra o erro, se algum arquivo não carregar)

var lbl_err: Label
var gfx_btn: Button
var hint_lbl: Label
var gfx := 2
const GFX_NAMES := ["MUITO BAIXO", "BAIXO", "ALTO", "ULTRA"]
const GFX_INFO := [
    "Muito baixo: o mais leve — sem sombras e sem mato, pouca distância de visão.",
    "Baixo: leve — sem sombras, mato curto, contorno só bem perto.",
    "Alto (padrão): sombras, mato, árvores ao vento e água animada. Cai sozinho para o leve se o FPS ficar baixo.",
    "Ultra: resolução nativa + FXAA, sombras em 4 camadas, bloom, nuvens, pássaros, partículas, água com brilho do sol e texturas extras. Precisa de PC forte.",
]


func _ready() -> void:
    Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
    get_tree().paused = false
    get_tree().set_meta("modo_editor", false)
    get_tree().set_screen_stretch(SceneTree.STRETCH_MODE_VIEWPORT, SceneTree.STRETCH_ASPECT_KEEP, Vector2(960, 540))
    get_viewport().fxaa = false
    OS.window_size = Vector2(1280, 720)
    OS.center_window()

    var bg := ColorRect.new()
    bg.color = Color(0.08, 0.1, 0.14)
    add_child(bg)
    bg.set_anchors_and_margins_preset(Control.PRESET_WIDE)

    var box := VBoxContainer.new()
    add_child(box)
    box.set_anchors_and_margins_preset(Control.PRESET_CENTER)
    box.rect_min_size = Vector2(360, 0)
    box.margin_left = -180
    box.margin_right = 180
    box.margin_top = -190
    box.margin_bottom = 150
    box.add_constant_override("separation", 18)

    var title := Label.new()
    title.text = "ÚLTIMA ZONA"
    title.align = Label.ALIGN_CENTER
    var f = _font(46)
    if f != null:
        title.add_font_override("font", f)
    box.add_child(title)

    var bf = _font(24)
    var b1 := Button.new()
    b1.text = "JOGAR"
    b1.rect_min_size = Vector2(0, 56)
    if bf != null:
        b1.add_font_override("font", bf)
    box.add_child(b1)
    b1.connect("pressed", self, "_go", [false])

    var cf := ConfigFile.new()
    cf.load("user://settings.cfg")
    gfx = int(clamp(int(cf.get_value("game", "gfx", 2)), 0, 3))
    gfx_btn = Button.new()
    gfx_btn.rect_min_size = Vector2(0, 48)
    if bf != null:
        gfx_btn.add_font_override("font", bf)
    box.add_child(gfx_btn)
    gfx_btn.connect("pressed", self, "_gfx_next")
    _gfx_text()

    var b2 := Button.new()
    b2.text = "EDITOR DE MAPA"
    b2.rect_min_size = Vector2(0, 56)
    if bf != null:
        b2.add_font_override("font", bf)
    box.add_child(b2)
    b2.connect("pressed", self, "_go", [true])

    var hint := Label.new()
    hint.text = "O editor deixa você pintar o chão, mudar tamanho/forma, colocar e substituir construções e traçar estradas.\nDepois salve (Ctrl+S) e me envie o arquivo mapa_layout.json."
    hint.align = Label.ALIGN_CENTER
    box.add_child(hint)
    hint_lbl = Label.new()
    hint_lbl.autowrap = true
    hint_lbl.align = Label.ALIGN_CENTER
    hint_lbl.add_color_override("font_color", Color(0.7, 0.85, 1.0))
    box.add_child(hint_lbl)
    _gfx_text()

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
    lbl_err.margin_top = 0
    lbl_err.margin_bottom = -8

    # avisa já na abertura se algum arquivo do jogo não carregou
    var bad: Array = _bad_scripts(["res://pecas_data.gd", "res://pieces.gd", "res://mapa_editor.gd", "res://main.gd"])
    if bad.size() > 0:
        _show_error("Estes arquivos têm erro e não carregam: " + ", ".join(PoolStringArray(bad)))


func _gfx_text() -> void:
    gfx_btn.text = "GRÁFICOS: " + GFX_NAMES[gfx]
    gfx_btn.hint_tooltip = GFX_INFO[gfx]
    if hint_lbl != null:
        hint_lbl.text = GFX_INFO[gfx]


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
    var need := ["res://main.gd"]
    if editor:
        need = ["res://pecas_data.gd", "res://pieces.gd", "res://mapa_editor.gd", "res://main.gd"]
    var bad: Array = _bad_scripts(need)
    if bad.size() > 0:
        _show_error("NÃO deu para abrir (erro em: " + ", ".join(PoolStringArray(bad)) + "). Texto copiado — cole no chat.")
        return
    get_tree().set_meta("modo_editor", editor)
    var err: int = get_tree().change_scene("res://main.tscn")
    if err != OK:
        _show_error("Não consegui abrir o jogo (erro %d). Texto copiado — cole no chat." % err)
