extends CanvasLayer
# Controles de toque: joystick flutuante (esquerda), arrastar para mirar (direita) e botões.
# Tudo é desenhado por código. Os botões de ação viram teclas (Input.parse_input_event), então
# o resto do jogo continua igual; só movimento analógico, mira e tiro falam direto com o player.

const LOOK_K := 1.5

var main
var ctl: Control
var font = null
var font_s = null
var fingers := {}        # índice do dedo -> {"role": "joy"/"look"/"btn", "id": ..., ...}
var joy_id := -1
var joy_c := Vector2.ZERO
var joy_p := Vector2.ZERO
var keys_down := {}      # scancode -> true (teclas sintéticas seguradas)
var btn_down := {}       # id -> dedo
var tm := 0.0

# id: [x, y, raio, texto, tecla|"fire"|"ads"|"pause"|...]
const BTN := {
    "fire": [850.0, 402.0, 50.0, "ATIRAR", "fire"],
    "ads": [758.0, 462.0, 30.0, "MIRAR", "ads"],
    "jump": [905.0, 296.0, 32.0, "PULAR", KEY_SPACE],
    "reload": [772.0, 352.0, 27.0, "R", KEY_R],
    "gren": [690.0, 440.0, 27.0, "GRAN", KEY_G],
    "gswap": [690.0, 380.0, 21.0, "Q", KEY_Q],
    "use": [840.0, 292.0, 27.0, "E", KEY_E],
    "swap": [652.0, 330.0, 21.0, "F", KEY_F],
    "bolt": [905.0, 212.0, 28.0, "RAIO", KEY_V],
    "all": [610.0, 440.0, 26.0, "TUDO", KEY_T],
    "pause": [34.0, 34.0, 20.0, "II", "pause"],
}
const SLOT_X0 := 386.0
const SLOT_Y := 512.0


func _ready() -> void:
    layer = 30
    pause_mode = Node.PAUSE_MODE_PROCESS
    ctl = Control.new()
    ctl.set_anchors_and_margins_preset(Control.PRESET_WIDE)
    ctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(ctl)
    ctl.connect("draw", self, "_draw_ui")
    var data = load("res://font.ttf")
    if data != null:
        font = DynamicFont.new()
        font.font_data = data
        font.size = 14
        font_s = DynamicFont.new()
        font_s.font_data = data
        font_s.size = 11


func _slot_pos(i: int) -> Vector2:
    return Vector2(SLOT_X0 + i * 42.0, SLOT_Y)


func _mode() -> String:
    if main == null or main.player == null:
        return ""
    return str(main.player.mode)


# botões visíveis agora: lista de ids (slots são "s0".."s5")
func _visible_ids() -> Array:
    var out: Array = []
    if main == null or main.game_over:
        return out
    if main.touch_paused:
        return out
    out.append("pause")
    var m: String = _mode()
    if not main.player.alive:
        return out
    if m == "plane":
        out.append("jump")
    elif m == "fall" or m == "chute":
        out.append("jump")
    elif m == "drive":
        out.append("use")
        out.append("jump")
    elif m == "ground":
        for k in ["fire", "ads", "jump", "reload", "gren", "gswap", "use", "swap", "bolt"]:
            out.append(k)
        for i in range(6):
            out.append("s%d" % i)
        if main.loot_open != null:
            out.append("all")
    return out


func _btn_geo(id: String) -> Array:
    if id.begins_with("s"):
        var i: int = int(id.substr(1))
        var p: Vector2 = _slot_pos(i)
        return [p.x, p.y, 19.0, str(i + 1), KEY_1 + i]
    return BTN[id]


func _hit_button(pos: Vector2) -> String:
    var best := ""
    var bd := 1e9
    for id in _visible_ids():
        var g: Array = _btn_geo(id)
        var d: float = pos.distance_to(Vector2(g[0], g[1]))
        if d <= float(g[2]) * 1.2 and d < bd:
            bd = d
            best = id
    return best


func _key(code: int, down: bool) -> void:
    if bool(keys_down.get(code, false)) == down:
        return
    keys_down[code] = down
    var ev := InputEventKey.new()
    ev.scancode = code
    ev.pressed = down
    Input.parse_input_event(ev)


func _press(id: String, finger: int) -> void:
    btn_down[id] = finger
    var g: Array = _btn_geo(id)
    var act = g[4]
    var p = main.player
    if act is String:
        if act == "fire":
            p.t_fire = true
        elif act == "ads":
            p.aim_held = true
        elif act == "pause":
            main.touch_paused = true
    else:
        _key(int(act), true)


func _release(id: String) -> void:
    btn_down.erase(id)
    var g: Array = _btn_geo(id)
    var act = g[4]
    var p = main.player
    if act is String:
        if act == "fire":
            p.t_fire = false
        elif act == "ads":
            p.aim_held = false
    else:
        _key(int(act), false)


func _input(ev) -> void:
    if main == null or main.player == null:
        return
    if ev is InputEventScreenTouch:
        if ev.pressed:
            _touch_down(ev.index, ev.position)
        else:
            _touch_up(ev.index)
    elif ev is InputEventScreenDrag:
        _touch_move(ev.index, ev.position, ev.relative)


func _touch_down(idx: int, pos: Vector2) -> void:
    if main.game_over:
        if pos.x < 480.0:
            main.get_tree().paused = false
            main.get_tree().reload_current_scene()
        else:
            main.get_tree().paused = false
            main.get_tree().change_scene("res://menu.tscn")
        return
    if main.touch_paused:
        if pos.x < 480.0:
            main.touch_paused = false
        else:
            main.get_tree().paused = false
            main.get_tree().change_scene("res://menu.tscn")
        return
    var id: String = _hit_button(pos)
    if id != "":
        fingers[idx] = {"role": "btn", "id": id}
        _press(id, idx)
        return
    var m: String = _mode()
    if pos.x < 430.0 and pos.y > 110.0 and joy_id < 0:
        joy_id = idx
        joy_c = pos
        joy_p = pos
        fingers[idx] = {"role": "joy"}
        return
    if m == "ground" or m == "fall" or m == "chute" or m == "drive":
        fingers[idx] = {"role": "look"}


func _touch_move(idx: int, pos: Vector2, rel: Vector2) -> void:
    if not fingers.has(idx):
        return
    var f: Dictionary = fingers[idx]
    var role: String = f["role"]
    if role == "joy":
        joy_p = pos
        _apply_joy()
    elif role == "look" or (role == "btn" and (f["id"] == "fire" or f["id"] == "ads")):
        if _mode() == "ground":
            main.player.look(rel * LOOK_K)


func _touch_up(idx: int) -> void:
    if not fingers.has(idx):
        return
    var f: Dictionary = fingers[idx]
    fingers.erase(idx)
    if f["role"] == "joy":
        joy_id = -1
        _apply_joy()
    elif f["role"] == "btn":
        _release(f["id"])


func _apply_joy() -> void:
    var v := Vector2.ZERO
    if joy_id >= 0:
        var d: Vector2 = joy_p - joy_c
        var r := 64.0
        if d.length() > r:
            joy_c += d.normalized() * (d.length() - r)     # a base acompanha o dedo
            d = joy_p - joy_c
        v = d / r
        if v.length() < 0.14:
            v = Vector2.ZERO
    main.player.t_move = v
    _key(KEY_W, v.y < -0.4)
    _key(KEY_S, v.y > 0.4)
    _key(KEY_A, v.x < -0.4)
    _key(KEY_D, v.x > 0.4)
    _key(KEY_SHIFT, v.length() > 0.9)


func _process(delta: float) -> void:
    tm += delta
    if main != null and main.player != null:
        # soltou tudo ao morrer/pausar
        if (main.touch_paused or main.game_over) and not fingers.empty():
            for idx in fingers.keys():
                _touch_up(idx)
    ctl.update()


func _draw_ui() -> void:
    if main == null or main.player == null:
        return
    var vs := Vector2(960, 540)
    if main.game_over:
        _panel(vs, "TOQUE NA ESQUERDA: JOGAR DE NOVO", "TOQUE NA DIREITA: LOBBY")
        return
    if main.touch_paused:
        _panel(vs, "CONTINUAR", "SAIR PARA O LOBBY")
        return
    # joystick
    if joy_id >= 0:
        ctl.draw_circle(joy_c, 64.0, Color(1, 1, 1, 0.12))
        ctl.draw_arc(joy_c, 64.0, 0.0, TAU, 32, Color(1, 1, 1, 0.45), 2.0, true)
        var k: Vector2 = joy_p - joy_c
        if k.length() > 64.0:
            k = k.normalized() * 64.0
        ctl.draw_circle(joy_c + k, 26.0, Color(1, 1, 1, 0.4))
    else:
        ctl.draw_arc(Vector2(120, 400), 52.0, 0.0, TAU, 32, Color(1, 1, 1, 0.18), 2.0, true)
    for id in _visible_ids():
        var g: Array = _btn_geo(id)
        var c := Vector2(g[0], g[1])
        var r: float = g[2]
        var down: bool = btn_down.has(id)
        var col := Color(1, 1, 1, 0.16)
        if id == "fire":
            col = Color(1.0, 0.35, 0.2, 0.3)
        elif id == "bolt":
            col = Color(0.5, 0.7, 1.0, 0.3)
            if main.player.charge >= main.player.BOLT_COST:
                col.a = 0.55
        if down:
            col.a += 0.25
        ctl.draw_circle(c, r, col)
        ctl.draw_arc(c, r, 0.0, TAU, 28, Color(1, 1, 1, 0.55), 2.0, true)
        if font != null:
            var f = font if r > 24.0 else font_s
            var t: String = str(g[3])
            var w: float = f.get_string_size(t).x
            ctl.draw_string(f, c + Vector2(-w * 0.5, 5), t, Color(1, 1, 1, 0.9))


func _panel(vs: Vector2, a: String, b: String) -> void:
    ctl.draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0, 0, 0.45))
    for i in range(2):
        var r := Rect2(70 + i * 420, 200, 380, 140)
        ctl.draw_rect(r, Color(0.06, 0.09, 0.16, 0.9))
        ctl.draw_rect(r, Color(1.0, 0.78, 0.2, 0.9), false, 2.0)
        var t: String = a if i == 0 else b
        if font != null:
            var w: float = font.get_string_size(t).x
            ctl.draw_string(font, Vector2(r.position.x + r.size.x * 0.5 - w * 0.5, 276), t, Color(1, 1, 1))
