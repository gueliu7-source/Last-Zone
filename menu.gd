extends Control
# Menu inicial: JOGAR ou EDITOR DE MAPA

func _ready() -> void:
    Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
    get_tree().paused = false
    get_tree().set_meta("modo_editor", false)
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
    box.margin_top = -130
    box.margin_bottom = 130
    box.add_constant_override("separation", 18)

    var title := Label.new()
    title.text = "ÚLTIMA ZONA"
    title.align = Label.ALIGN_CENTER
    var f = _font(46)
    if f != null:
        title.add_font_override("font", f)
    box.add_child(title)

    var b1 := Button.new()
    b1.text = "JOGAR"
    b1.rect_min_size = Vector2(0, 56)
    var bf = _font(24)
    if bf != null:
        b1.add_font_override("font", bf)
    box.add_child(b1)
    b1.connect("pressed", self, "_go", [false])

    var b2 := Button.new()
    b2.text = "EDITOR DE MAPA"
    b2.rect_min_size = Vector2(0, 56)
    if bf != null:
        b2.add_font_override("font", bf)
    box.add_child(b2)
    b2.connect("pressed", self, "_go", [true])

    var hint := Label.new()
    hint.text = "O editor deixa você mover, girar, apagar e colocar construções.\nDepois salve (Ctrl+S) e me envie o arquivo mapa_layout.json."
    hint.align = Label.ALIGN_CENTER
    box.add_child(hint)


func _font(size_px: int):
    var data = load("res://font.ttf")
    if data == null:
        return null
    var f := DynamicFont.new()
    f.font_data = data
    f.size = size_px
    return f


func _go(editor: bool) -> void:
    get_tree().set_meta("modo_editor", editor)
    get_tree().change_scene("res://main.tscn")
