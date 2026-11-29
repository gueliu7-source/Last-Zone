extends Spatial
# Editor de mapa (estilo Mario Maker): voe pelo mapa, pegue as peças, arraste, gire, apague, copie e salve.
# O resultado vai para mapa_layout.json (e também para a área de transferência).

const PData = preload("res://pecas_data.gd")
const SNAP = 0.5

var main            # main.gd (monta a ilha e o ambiente)
var pieces          # pieces.gd
var mat             # material das peças

var cam: Camera
var yaw := 0.0
var pitch := -0.55
var looking := false
var speed_mult := 1.0
var items: Array = []
var sel = null
var mode := "sel"        # "sel" = selecionar/mover · "place" = colocar peças novas
var kind_idx := 0
var pal: Array = []
var pal_idx := 0
var ghost = null
var ghost_src := ""
var ghost_yaw := 0.0
var ghost_mat = null
var dragging := false
var drag_moved := false
var drag_off := Vector2.ZERO
var snap_on := true
var undo_stack: Array = []
var dirty := false
var quit_armed := false
var lod_t := 0.0
var msg := ""
var msg_t := 0.0

var hud
var wire
var lbl_help
var lbl_status
var lbl_right
var lbl_msg


func _ready() -> void:
    cam = Camera.new()
    cam.far = 900.0
    cam.near = 0.3
    cam.fov = 70.0
    cam.translation = Vector3(0, 95, 125)
    add_child(cam)
    cam.make_current()
    _apply_cam_rot()

    wire = ImmediateGeometry.new()
    var wm := SpatialMaterial.new()
    wm.flags_unshaded = true
    wm.flags_no_depth_test = true
    wm.vertex_color_use_as_albedo = true
    wire.material_override = wm
    add_child(wire)

    ghost_mat = mat.duplicate()
    ghost_mat.flags_transparent = true
    ghost_mat.albedo_color = Color(1, 1, 1, 0.6)

    _build_hud()
    _choose_kind(0)
    _rebuild(pieces.load_layout())
    dirty = false
    _say("Editor pronto. Aperte H para mostrar/esconder a ajuda.", 8.0)


# ---------------------------------------------------------------- HUD

func _make_label(preset: int, size_px: int) -> Label:
    var l := Label.new()
    var f = main._make_font(size_px)
    if f != null:
        l.add_font_override("font", f)
    hud.add_child(l)
    l.set_anchors_and_margins_preset(preset, Control.PRESET_MODE_MINSIZE, 12)
    if preset == Control.PRESET_BOTTOM_RIGHT or preset == Control.PRESET_TOP_RIGHT:
        l.grow_horizontal = Control.GROW_DIRECTION_BEGIN
        l.align = Label.ALIGN_RIGHT
    if preset == Control.PRESET_BOTTOM_RIGHT or preset == Control.PRESET_BOTTOM_LEFT:
        l.grow_vertical = Control.GROW_DIRECTION_BEGIN
    if preset == Control.PRESET_CENTER_TOP:
        l.grow_horizontal = Control.GROW_DIRECTION_BOTH
        l.align = Label.ALIGN_CENTER
    return l


func _build_hud() -> void:
    hud = CanvasLayer.new()
    add_child(hud)
    lbl_help = _make_label(Control.PRESET_TOP_LEFT, 14)
    var t: String = "EDITOR DE MAPA\n"
    t += "Botão direito + W A S D: voar  •  Q/E: descer/subir  •  Shift: rápido  •  roda (com botão direito): velocidade\n"
    t += "Clique: selecionar e ARRASTAR  •  roda do mouse ou R / T: girar  •  Delete: apagar\n"
    t += "C: copiar a peça  •  N: colocar peça nova  •  1-7: categoria  •  , e . (ou PgUp/PgDn): trocar o modelo\n"
    t += "Setas: empurrar 0,5 m  •  F: ir até a peça  •  G: grade ligada/desligada  •  Ctrl+Z: desfazer\n"
    t += "Ctrl+S (ou F5): SALVAR  •  Esc: cancelar / sair  •  H: esconder esta ajuda\n"
    t += "1 Prédio grande  2 Construção média  3 Construção pequena  4 Torre  5 Muro  6 Plataforma  7 Prop"
    lbl_help.text = t
    lbl_status = _make_label(Control.PRESET_BOTTOM_LEFT, 18)
    lbl_right = _make_label(Control.PRESET_BOTTOM_RIGHT, 16)
    lbl_msg = _make_label(Control.PRESET_CENTER_TOP, 20)
    lbl_msg.margin_top = 40


func _say(text: String, secs: float = 5.0) -> void:
    msg = text
    msg_t = secs


func _update_hud(delta: float) -> void:
    msg_t -= delta
    lbl_msg.text = msg if msg_t > 0.0 else ""
    var s := ""
    if mode == "place" and ghost_src != "":
        s = "COLOCAR: %s  (#%s)   giro %d°\nClique para colocar  •  roda/R/T gira  •  , . troca o modelo  •  Esc para" % [PData.PIECES[ghost_src]["n"], ghost_src, int(ghost_yaw)]
    elif sel != null and is_instance_valid(sel):
        var sid: String = str(sel.get_meta("src"))
        s = "SELECIONADO: %s  (#%s)\nx %.1f   z %.1f   giro %d°" % [PData.PIECES[sid]["n"], sid, sel.translation.x, sel.translation.z, int(float(sel.get_meta("yaw")))]
    else:
        s = "Nada selecionado — clique numa construção"
    lbl_status.text = s
    var r: String = "Peças: %d   Grade %s (G)   Categoria: %s" % [items.size(), "LIGADA" if snap_on else "desligada", PData.KINDS[kind_idx]]
    if dirty:
        r += "\n* ALTERAÇÕES NÃO SALVAS (Ctrl+S)"
    lbl_right.text = r


# ---------------------------------------------------------------- câmera

func _apply_cam_rot() -> void:
    cam.rotation = Vector3(pitch, yaw, 0.0)


func _move_cam(delta: float) -> void:
    if Input.is_key_pressed(KEY_CONTROL):
        return
    var b: Basis = cam.global_transform.basis
    var dir := Vector3.ZERO
    if Input.is_key_pressed(KEY_W):
        dir -= b.z
    if Input.is_key_pressed(KEY_S):
        dir += b.z
    if Input.is_key_pressed(KEY_A):
        dir -= b.x
    if Input.is_key_pressed(KEY_D):
        dir += b.x
    if Input.is_key_pressed(KEY_E):
        dir += Vector3.UP
    if Input.is_key_pressed(KEY_Q):
        dir -= Vector3.UP
    if dir.length() > 0.0:
        var sp: float = 28.0 * speed_mult
        if Input.is_key_pressed(KEY_SHIFT):
            sp *= 3.0
        cam.translation += dir.normalized() * sp * delta
        cam.translation.y = max(cam.translation.y, 1.5)


func _update_lod(delta: float) -> void:
    lod_t -= delta
    if lod_t > 0.0:
        return
    lod_t = 0.3
    var pp := Vector2(cam.translation.x, cam.translation.z)
    for e in main.lod_nodes:
        var near: bool = pp.distance_to(e[2]) < 90.0
        e[0].visible = (near == e[1])


# ---------------------------------------------------------------- chão e seleção

# ponto do chão sob o mouse (Vector3) ou null
func _mouse_ground():
    var mp: Vector2 = get_viewport().get_mouse_position()
    var o: Vector3 = cam.project_ray_origin(mp)
    var d: Vector3 = cam.project_ray_normal(mp)
    var t := 0.0
    var prev_t := 0.0
    while t < 1400.0:
        var p: Vector3 = o + d * t
        if p.y < pieces.terrain_h(p.x, p.z):
            var lo: float = prev_t
            var hi: float = t
            for k in range(12):
                var mid: float = (lo + hi) * 0.5
                var q: Vector3 = o + d * mid
                if q.y < pieces.terrain_h(q.x, q.z):
                    hi = mid
                else:
                    lo = mid
            return o + d * hi
        prev_t = t
        t += max(1.5, t * 0.012)
    return null


func _local_aabb(id: String) -> AABB:
    var d = PData.PIECES[id]
    return AABB(Vector3(d["mn"][0], d["mn"][1], d["mn"][2]), Vector3(d["sz"][0], d["sz"][1], d["sz"][2]))


func _pick():
    var mp: Vector2 = get_viewport().get_mouse_position()
    var o: Vector3 = cam.project_ray_origin(mp)
    var d: Vector3 = cam.project_ray_normal(mp)
    var best = null
    var best_t := 1e12
    for it in items:
        if not is_instance_valid(it):
            continue
        var inv: Transform = it.global_transform.affine_inverse()
        var lo: Vector3 = inv.xform(o)
        var ld: Vector3 = inv.basis.xform(d)
        var hit = _local_aabb(str(it.get_meta("src"))).intersects_segment(lo, lo + ld * 3000.0)
        if hit != null:
            var wd: float = o.distance_to(it.global_transform.xform(hit))
            if wd < best_t:
                best_t = wd
                best = it
    return best


# ---------------------------------------------------------------- peças

func _spawn(src: String, pos: Vector3, yaw_deg: float):
    var inst = pieces.make_instance(src, pos, yaw_deg, mat, false)
    add_child(inst)
    items.append(inst)
    return inst


func _rebuild(list: Array) -> void:
    for it in items:
        if is_instance_valid(it):
            it.queue_free()
    items.clear()
    sel = null
    dragging = false
    for e in list:
        _spawn(str(e[0]), Vector3(e[1], e[2], e[3]), float(e[4]))


func _snapshot() -> Array:
    var out := []
    for it in items:
        if is_instance_valid(it):
            out.append([str(it.get_meta("src")), it.translation.x, it.translation.y, it.translation.z, float(it.get_meta("yaw"))])
    return out


func _push_undo() -> void:
    undo_stack.append(_snapshot())
    if undo_stack.size() > 60:
        undo_stack.pop_front()


func _undo() -> void:
    if undo_stack.empty():
        _say("Nada para desfazer")
        return
    _rebuild(undo_stack.pop_back())
    dirty = true
    _say("Desfeito")


func _put(inst, x: float, z: float) -> void:
    var y: float = pieces.terrain_h(x, z) + pieces.place_dy(str(inst.get_meta("src")))
    inst.translation = Vector3(x, y, z)
    dirty = true


func _rotate_current(deg: float) -> void:
    if mode == "place" and ghost != null:
        ghost_yaw = fmod(ghost_yaw + deg, 360.0)
        return
    if sel != null and is_instance_valid(sel):
        _push_undo()
        var y: float = fmod(float(sel.get_meta("yaw")) + deg, 360.0)
        sel.set_meta("yaw", y)
        sel.rotation.y = deg2rad(y)
        dirty = true


func _delete_sel() -> void:
    if sel == null or not is_instance_valid(sel):
        return
    _push_undo()
    items.erase(sel)
    sel.queue_free()
    sel = null
    dragging = false
    dirty = true
    _say("Peça apagada (Ctrl+Z desfaz)")


func _nudge(dx: float, dz: float) -> void:
    if sel == null or not is_instance_valid(sel):
        return
    _push_undo()
    _put(sel, sel.translation.x + dx, sel.translation.z + dz)


func _focus_sel() -> void:
    if sel == null or not is_instance_valid(sel):
        return
    var sz = PData.PIECES[str(sel.get_meta("src"))]["sz"]
    var dist: float = max(sz[0], max(sz[1], sz[2])) * 1.6 + 14.0
    cam.translation = sel.translation + Vector3(0, sz[1] * 0.5, 0) + cam.global_transform.basis.z * dist


# ---------------------------------------------------------------- modo colocar

func _choose_kind(k: int) -> void:
    kind_idx = k
    pal = pieces.palette_of_kind(k)
    pal_idx = 0
    if mode == "place" and not pal.empty():
        _start_place(pal[0], ghost_yaw)


func _pal_step(d: int) -> void:
    if pal.empty():
        return
    pal_idx = (pal_idx + d + pal.size()) % pal.size()
    _start_place(pal[pal_idx], ghost_yaw)


func _start_place(src: String, yaw_deg: float) -> void:
    if ghost != null:
        ghost.queue_free()
        ghost = null
    ghost_src = src
    ghost_yaw = yaw_deg
    mode = "place"
    ghost = pieces.make_instance(src, Vector3.ZERO, yaw_deg, ghost_mat, false)
    ghost.visible = false
    add_child(ghost)


func _stop_place() -> void:
    mode = "sel"
    if ghost != null:
        ghost.queue_free()
        ghost = null


func _update_ghost(hit) -> void:
    if ghost == null:
        return
    ghost.visible = hit != null
    if hit == null:
        return
    var x: float = hit.x
    var z: float = hit.z
    if snap_on:
        x = stepify(x, SNAP)
        z = stepify(z, SNAP)
    ghost.translation = Vector3(x, pieces.terrain_h(x, z) + pieces.place_dy(ghost_src), z)
    ghost.rotation.y = deg2rad(ghost_yaw)


func _place_here() -> void:
    if ghost == null or not ghost.visible:
        return
    _push_undo()
    sel = _spawn(ghost_src, ghost.translation, ghost_yaw)
    dirty = true


# ---------------------------------------------------------------- desenho da seleção

func _box_lines(inst, col: Color) -> void:
    var d = PData.PIECES[str(inst.get_meta("src"))]
    var mn := Vector3(d["mn"][0], d["mn"][1], d["mn"][2])
    var sz := Vector3(d["sz"][0], d["sz"][1], d["sz"][2])
    var xf: Transform = inst.global_transform
    var c := []
    for i in range(8):
        var v: Vector3 = mn + Vector3(sz.x * (i & 1), sz.y * ((i >> 1) & 1), sz.z * ((i >> 2) & 1))
        c.append(xf.xform(v))
    var edges := [[0, 1], [2, 3], [4, 5], [6, 7], [0, 2], [1, 3], [4, 6], [5, 7], [0, 4], [1, 5], [2, 6], [3, 7]]
    wire.set_color(col)
    for e in edges:
        wire.add_vertex(c[e[0]])
        wire.add_vertex(c[e[1]])


func _draw_wire() -> void:
    wire.clear()
    var has_sel: bool = sel != null and is_instance_valid(sel)
    var has_ghost: bool = ghost != null and ghost.visible
    if not has_sel and not has_ghost:
        return
    wire.begin(Mesh.PRIMITIVE_LINES)
    if has_sel:
        _box_lines(sel, Color(1.0, 0.9, 0.1))
    if has_ghost:
        _box_lines(ghost, Color(0.2, 1.0, 0.3))
    wire.end()


# ---------------------------------------------------------------- salvar / sair

func _save() -> void:
    var saved: Array = pieces.save_layout(_snapshot())
    dirty = false
    quit_armed = false
    if saved.empty():
        _say("Não consegui criar o arquivo, mas o conteúdo foi copiado (use Ctrl+V para colar).", 10.0)
    else:
        _say("SALVO!  " + "\n".join(PoolStringArray(saved)) + "\n(também copiado para a área de transferência)", 12.0)


func _try_exit() -> void:
    if dirty and not quit_armed:
        quit_armed = true
        _say("Há alterações NÃO salvas! Ctrl+S salva. Esc de novo sai sem salvar.", 8.0)
        return
    Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
    get_tree().change_scene("res://menu.tscn")


# ---------------------------------------------------------------- entrada

func _process(delta: float) -> void:
    _move_cam(delta)
    _update_lod(delta)
    var hit = _mouse_ground()
    if mode == "place":
        _update_ghost(hit)
    elif dragging and sel != null and is_instance_valid(sel) and hit != null:
        var x: float = hit.x + drag_off.x
        var z: float = hit.z + drag_off.y
        if snap_on:
            x = stepify(x, SNAP)
            z = stepify(z, SNAP)
        if not drag_moved:
            if abs(x - sel.translation.x) > 0.01 or abs(z - sel.translation.z) > 0.01:
                _push_undo()
                drag_moved = true
        if drag_moved:
            _put(sel, x, z)
    _draw_wire()
    _update_hud(delta)


func _input(event: InputEvent) -> void:
    if event is InputEventMouseMotion and looking:
        yaw -= event.relative.x * 0.003
        pitch = clamp(pitch - event.relative.y * 0.003, -1.5, 1.5)
        _apply_cam_rot()
    elif event is InputEventMouseButton:
        _on_mouse_button(event)
    elif event is InputEventKey and event.pressed and not event.echo:
        _on_key(event)


func _on_mouse_button(e) -> void:
    if e.button_index == BUTTON_RIGHT:
        looking = e.pressed
        if e.pressed:
            Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
        else:
            Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
    elif e.button_index == BUTTON_LEFT:
        if e.pressed and not looking:
            if mode == "place":
                _place_here()
            else:
                var it = _pick()
                sel = it
                dragging = false
                if it != null:
                    var hit = _mouse_ground()
                    dragging = true
                    drag_moved = false
                    if hit != null:
                        drag_off = Vector2(it.translation.x - hit.x, it.translation.z - hit.z)
                    else:
                        drag_off = Vector2.ZERO
        elif not e.pressed:
            dragging = false
    elif e.pressed and (e.button_index == BUTTON_WHEEL_UP or e.button_index == BUTTON_WHEEL_DOWN):
        var up: bool = e.button_index == BUTTON_WHEEL_UP
        if looking:
            speed_mult = clamp(speed_mult * (1.25 if up else 0.8), 0.2, 8.0)
            _say("Velocidade da câmera: %d%%" % int(speed_mult * 100.0), 1.5)
        else:
            _rotate_current(15.0 if up else -15.0)


func _on_key(e) -> void:
    var k: int = e.scancode
    if e.control and k == KEY_S:
        _save()
    elif e.control and k == KEY_Z:
        _undo()
    elif e.control and k == KEY_D:
        _copy_sel()
    elif k == KEY_F5:
        _save()
    elif k == KEY_ESCAPE:
        if mode == "place":
            _stop_place()
        elif sel != null:
            sel = null
            dragging = false
        else:
            _try_exit()
    elif k == KEY_DELETE or k == KEY_BACKSPACE:
        _delete_sel()
    elif k == KEY_R:
        _rotate_current(15.0)
    elif k == KEY_T:
        _rotate_current(-15.0)
    elif k == KEY_C:
        _copy_sel()
    elif k == KEY_N:
        if mode == "place":
            _stop_place()
        elif not pal.empty():
            _start_place(pal[pal_idx], ghost_yaw)
    elif k == KEY_F:
        _focus_sel()
    elif k == KEY_G:
        snap_on = not snap_on
        _say("Grade de 0,5 m: " + ("LIGADA" if snap_on else "desligada"), 2.0)
    elif k == KEY_H:
        lbl_help.visible = not lbl_help.visible
    elif k == KEY_COMMA or k == KEY_PAGEUP:
        _pal_step(-1)
    elif k == KEY_PERIOD or k == KEY_PAGEDOWN:
        _pal_step(1)
    elif k == KEY_LEFT:
        _nudge(-SNAP, 0.0)
    elif k == KEY_RIGHT:
        _nudge(SNAP, 0.0)
    elif k == KEY_UP:
        _nudge(0.0, -SNAP)
    elif k == KEY_DOWN:
        _nudge(0.0, SNAP)
    elif k >= KEY_1 and k <= KEY_7:
        var kk: int = k - KEY_1
        kind_idx = kk
        pal = pieces.palette_of_kind(kk)
        pal_idx = 0
        if not pal.empty():
            _start_place(pal[0], ghost_yaw)


func _copy_sel() -> void:
    if sel == null or not is_instance_valid(sel):
        return
    _start_place(str(sel.get_meta("src")), float(sel.get_meta("yaw")))
    _say("Copiando: clique onde quer colocar a cópia (Esc cancela)", 4.0)
