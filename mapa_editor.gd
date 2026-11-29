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
var ghost_lift := 0.0

# painéis (menu de objetos e propriedades da peça)
var left_panel
var right_panel
var opt_kind
var edit_search
var list_items
var list_ids: Array = []
var opt_step
var spin := {}
var lbl_sel
var lbl_hint
var ui_sync := false
const STEPS = [0.1, 0.5, 1.0, 2.0, 5.0, 10.0]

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
    _build_panels()
    _choose_kind(0)
    _rebuild(pieces.load_layout())
    dirty = false
    _say("Editor pronto. Escolha um objeto à esquerda. Aperte H para ver todos os atalhos.", 8.0)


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
    lbl_help.margin_left = 312
    var t: String = "EDITOR DE MAPA — mapa vazio (só o chão)\n"
    t += "Painel esquerdo: escolha o objeto e clique no chão para colocar  •  Painel direito: mova a peça (X, Y altura, Z) e gire\n"
    t += "Botão direito + W A S D: voar  •  Q/E: descer/subir a câmera  •  Shift: rápido  •  roda (com botão direito): velocidade\n"
    t += "Clique: selecionar e ARRASTAR  •  roda do mouse ou R / T: girar  •  Delete: apagar  •  C: copiar\n"
    t += "Setas: mover a peça (Oeste/Leste/Norte/Sul)  •  PgUp / PgDn: SUBIR / DESCER a peça  •  Home: pousar no chão  •  Shift = passo x5, Ctrl = passo x0,2\n"
    t += "N: colocar  •  1-8: categoria  •  , e .: trocar o modelo  •  F: ir até a peça  •  G: grade  •  Ctrl+Z: desfazer  •  Ctrl+S: SALVAR  •  Esc: cancelar/sair  •  H: esconder ajuda"
    lbl_help.text = t
    lbl_status = _make_label(Control.PRESET_BOTTOM_LEFT, 18)
    lbl_status.margin_left = 312
    lbl_help.visible = false
    lbl_right = null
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
        s = "COLOCAR: %s  (#%s)   giro %d°   altura extra %.1f m\nClique para colocar  •  roda/R/T gira  •  PgUp/PgDn sobe/desce  •  , . troca o modelo  •  Esc para" % [PData.PIECES[ghost_src]["n"], ghost_src, int(ghost_yaw), ghost_lift]
    elif sel != null and is_instance_valid(sel):
        var sid: String = str(sel.get_meta("src"))
        s = "SELECIONADO: %s  (#%s)\nx %.1f   altura %.1f   z %.1f   giro %d°" % [PData.PIECES[sid]["n"], sid, sel.translation.x, sel.translation.y, sel.translation.z, int(float(sel.get_meta("yaw")))]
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
    if Input.is_key_pressed(KEY_CONTROL) or _typing():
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



# ---------------------------------------------------------------- painéis (menu de objetos / propriedades)

func _mk_label(parent, text: String, size_px: int = 15):
    var l := Label.new()
    l.text = text
    var f = main._make_font(size_px)
    if f != null:
        l.add_font_override("font", f)
    parent.add_child(l)
    return l


func _mk_btn(parent, text: String, obj, method: String, args: Array = []):
    var b := Button.new()
    b.text = text
    b.focus_mode = Control.FOCUS_NONE
    var f = main._make_font(15)
    if f != null:
        b.add_font_override("font", f)
    b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    b.connect("pressed", obj, method, args)
    parent.add_child(b)
    return b


func _panel_box(left: bool, w: float):
    var p := PanelContainer.new()
    var st := StyleBoxFlat.new()
    st.bg_color = Color(0.05, 0.07, 0.1, 0.88)
    st.content_margin_left = 8
    st.content_margin_right = 8
    st.content_margin_top = 8
    st.content_margin_bottom = 8
    p.add_stylebox_override("panel", st)
    hud.add_child(p)
    if left:
        p.anchor_left = 0.0
        p.anchor_right = 0.0
        p.anchor_top = 0.0
        p.anchor_bottom = 1.0
        p.margin_left = 0
        p.margin_right = w
        p.margin_top = 0
        p.margin_bottom = 0
    else:
        p.anchor_left = 1.0
        p.anchor_right = 1.0
        p.anchor_top = 0.0
        p.anchor_bottom = 0.0
        p.margin_left = -w
        p.margin_right = 0
        p.margin_top = 0
        p.margin_bottom = 0
    var v := VBoxContainer.new()
    v.add_constant_override("separation", 5)
    p.add_child(v)
    return v


func _build_panels() -> void:
    # ---- esquerda: escolher objeto
    var v = _panel_box(true, 300.0)
    left_panel = v.get_parent()
    _mk_label(v, "OBJETOS  (clique para colocar)", 16)
    lbl_right = _mk_label(v, "", 13)
    lbl_right.autowrap = true
    lbl_right.rect_min_size = Vector2(280, 0)
    opt_kind = OptionButton.new()
    opt_kind.focus_mode = Control.FOCUS_NONE
    var f = main._make_font(15)
    if f != null:
        opt_kind.add_font_override("font", f)
    for kn in PData.KINDS:
        opt_kind.add_item(kn)
    opt_kind.connect("item_selected", self, "_on_kind_ui")
    v.add_child(opt_kind)
    edit_search = LineEdit.new()
    edit_search.placeholder_text = "buscar pelo nome..."
    if f != null:
        edit_search.add_font_override("font", f)
    edit_search.connect("text_changed", self, "_on_search")
    v.add_child(edit_search)
    list_items = ItemList.new()
    list_items.size_flags_vertical = Control.SIZE_EXPAND_FILL
    list_items.focus_mode = Control.FOCUS_NONE
    list_items.same_column_width = true
    if f != null:
        list_items.add_font_override("font", f)
    list_items.connect("item_selected", self, "_on_pick_item")
    list_items.connect("item_activated", self, "_on_pick_item")
    v.add_child(list_items)
    _mk_btn(v, "Parar de colocar (Esc)", self, "_stop_place")
    _mk_btn(v, "Importar o mapa antigo", self, "_import_old")
    _mk_btn(v, "Apagar TUDO (volta ao chão vazio)", self, "_clear_all")

    # ---- direita: peça selecionada
    var r = _panel_box(false, 270.0)
    right_panel = r.get_parent()
    lbl_sel = _mk_label(r, "Nenhuma peça selecionada", 15)
    lbl_sel.autowrap = true
    var row = HBoxContainer.new()
    r.add_child(row)
    _mk_label(row, "Passo:", 15)
    opt_step = OptionButton.new()
    opt_step.focus_mode = Control.FOCUS_NONE
    for st in STEPS:
        opt_step.add_item("%s m" % str(st).replace(".", ","))
    opt_step.select(2)
    row.add_child(opt_step)
    # setas de movimento
    _mk_label(r, "Mover:", 15)
    var g := GridContainer.new()
    g.columns = 3
    g.add_constant_override("hseparation", 4)
    g.add_constant_override("vseparation", 4)
    r.add_child(g)
    _mk_btn(g, "SOBE ▲", self, "_btn_move", [0, 1, 0])
    _mk_btn(g, "Norte ↑", self, "_btn_move", [0, 0, -1])
    _mk_btn(g, "DESCE ▼", self, "_btn_move", [0, -1, 0])
    _mk_btn(g, "← Oeste", self, "_btn_move", [-1, 0, 0])
    _mk_btn(g, "Pousar", self, "_ground_sel")
    _mk_btn(g, "Leste →", self, "_btn_move", [1, 0, 0])
    _mk_label(g, "", 15)
    _mk_btn(g, "Sul ↓", self, "_btn_move", [0, 0, 1])
    _mk_label(g, "", 15)
    # valores exatos
    _mk_label(r, "Posição exata (m):", 15)
    var names := {"x": "Leste(+) / Oeste(-)  X", "y": "Altura  Y", "z": "Sul(+) / Norte(-)  Z", "yaw": "Giro (graus)"}
    for key in ["x", "y", "z", "yaw"]:
        var h = HBoxContainer.new()
        r.add_child(h)
        var l = _mk_label(h, names[key], 14)
        l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        var sp := SpinBox.new()
        sp.min_value = -2000
        sp.max_value = 2000
        sp.step = 0.1
        sp.rect_min_size = Vector2(100, 0)
        sp.focus_mode = Control.FOCUS_CLICK
        sp.connect("value_changed", self, "_on_spin", [key])
        h.add_child(sp)
        spin[key] = sp
    var h2 = HBoxContainer.new()
    r.add_child(h2)
    _mk_btn(h2, "Girar -15°", self, "_rotate_current", [-15.0])
    _mk_btn(h2, "Girar +15°", self, "_rotate_current", [15.0])
    var h3 = HBoxContainer.new()
    r.add_child(h3)
    _mk_btn(h3, "Copiar", self, "_copy_sel")
    _mk_btn(h3, "Apagar", self, "_delete_sel")
    _mk_btn(r, "SALVAR (Ctrl+S)", self, "_save")
    _mk_btn(r, "Sair do editor", self, "_try_exit")
    lbl_hint = _mk_label(r, "Dica: arraste a peça com o mouse no chão. Use SOBE/DESCE para levantar (ex.: plataforma no ar).", 13)
    lbl_hint.autowrap = true
    lbl_hint.rect_min_size = Vector2(240, 0)


func _on_kind_ui(i: int) -> void:
    edit_search.text = ""
    _choose_kind(i)


func _on_search(_t: String) -> void:
    _fill_list()


func _on_pick_item(i: int) -> void:
    if i < 0 or i >= list_ids.size():
        return
    pal_idx = i
    ghost_lift = 0.0
    _start_place(list_ids[i], ghost_yaw)
    _say("Clique no chão para colocar: " + str(PData.PIECES[list_ids[i]]["n"]), 3.0)


func _btn_move(dx: int, dy: int, dz: int) -> void:
    var st: float = _step_val()
    if dy != 0:
        _lift_by(dy * st)
    else:
        _nudge_free(dx * st, dz * st)


func _nudge_free(dx: float, dz: float) -> void:
    _nudge(dx, dz)


func _on_spin(v: float, key: String) -> void:
    if ui_sync or sel == null or not is_instance_valid(sel):
        return
    _push_undo()
    if key == "x":
        _put(sel, v, sel.translation.z)
    elif key == "z":
        _put(sel, sel.translation.x, v)
    elif key == "y":
        _set_abs_y(v)
    elif key == "yaw":
        sel.set_meta("yaw", v)
        sel.rotation.y = deg2rad(v)
        dirty = true


func _sync_ui() -> void:
    var has: bool = sel != null and is_instance_valid(sel)
    if has:
        var sid: String = str(sel.get_meta("src"))
        lbl_sel.text = "%s  (#%s)\nsobre o chão: %.1f m" % [PData.PIECES[sid]["n"], sid, float(sel.get_meta("lift"))]
    else:
        lbl_sel.text = "Nenhuma peça selecionada.\nClique numa peça no mapa ou escolha um objeto à esquerda."
    ui_sync = true
    for key in spin.keys():
        var sp = spin[key]
        sp.editable = has
        if has and not sp.get_line_edit().has_focus():
            var val: float = sel.translation.x
            if key == "y":
                val = sel.translation.y
            elif key == "z":
                val = sel.translation.z
            elif key == "yaw":
                val = float(sel.get_meta("yaw"))
            sp.value = stepify(val, 0.01)
    ui_sync = false


func _over_ui() -> bool:
    var mp: Vector2 = get_viewport().get_mouse_position()
    for p in [left_panel, right_panel]:
        if p != null and p.get_global_rect().has_point(mp):
            return true
    return false


func _typing() -> bool:
    if edit_search != null and edit_search.has_focus():
        return true
    for k in spin.keys():
        if spin[k].get_line_edit().has_focus():
            return true
    return false


func _drop_focus() -> void:
    if edit_search != null and edit_search.has_focus():
        edit_search.release_focus()
    for k in spin.keys():
        if spin[k].get_line_edit().has_focus():
            spin[k].get_line_edit().release_focus()


func _clear_all() -> void:
    if items.empty():
        return
    _push_undo()
    _rebuild([])
    dirty = true
    _say("Tudo apagado (Ctrl+Z desfaz)")


func _import_old() -> void:
    _push_undo()
    var old: Array = pieces.old_layout()
    for e in old:
        _spawn(str(e[0]), Vector3(e[1], e[2], e[3]), float(e[4]))
    dirty = true
    _say("Mapa antigo importado (%d peças). Ctrl+Z desfaz." % old.size())


# ---------------------------------------------------------------- peças

func _spawn(src: String, pos: Vector3, yaw_deg: float):
    var inst = pieces.make_instance(src, pos, yaw_deg, mat, false)
    inst.set_meta("lift", pos.y - (pieces.terrain_h(pos.x, pos.z) + pieces.place_dy(src)))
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
    var y: float = pieces.terrain_h(x, z) + pieces.place_dy(str(inst.get_meta("src"))) + float(inst.get_meta("lift"))
    inst.translation = Vector3(x, y, z)
    dirty = true


# sobe/desce a peça (dy em metros; negativo = desce, pode ficar enterrada)
func _lift_by(dy: float) -> void:
    if mode == "place":
        ghost_lift += dy
        return
    if sel == null or not is_instance_valid(sel):
        return
    _push_undo()
    sel.set_meta("lift", float(sel.get_meta("lift")) + dy)
    _put(sel, sel.translation.x, sel.translation.z)


func _set_abs_y(y: float) -> void:
    if sel == null or not is_instance_valid(sel):
        return
    var base: float = pieces.terrain_h(sel.translation.x, sel.translation.z) + pieces.place_dy(str(sel.get_meta("src")))
    sel.set_meta("lift", y - base)
    _put(sel, sel.translation.x, sel.translation.z)


func _ground_sel() -> void:
    if sel == null or not is_instance_valid(sel):
        return
    _push_undo()
    sel.set_meta("lift", 0.0)
    _put(sel, sel.translation.x, sel.translation.z)
    _say("Peça pousada no chão")


func _step_val() -> float:
    var v: float = STEPS[opt_step.selected] if opt_step != null else SNAP
    if Input.is_key_pressed(KEY_SHIFT):
        v *= 5.0
    if Input.is_key_pressed(KEY_CONTROL):
        v *= 0.2
    return v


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
    if opt_kind != null:
        opt_kind.select(k)
    _fill_list()
    pal_idx = 0
    if mode == "place" and not pal.empty():
        _start_place(pal[0], ghost_yaw)


func _fill_list() -> void:
    list_items.clear()
    list_ids.clear()
    var q: String = edit_search.text.strip_edges().to_lower()
    var src: Array = []
    if q == "":
        src = pieces.palette_of_kind(kind_idx)
    else:
        for kk in range(PData.KINDS.size()):
            src += pieces.palette_of_kind(kk)
    for id in src:
        var nm: String = str(PData.PIECES[id]["n"])
        if q != "" and nm.to_lower().find(q) < 0:
            continue
        list_ids.append(id)
        list_items.add_item(nm)
    pal = list_ids


func _pal_step(d: int) -> void:
    if pal.empty():
        return
    pal_idx = (pal_idx + d + pal.size()) % pal.size()
    list_items.select(pal_idx)
    list_items.ensure_current_is_visible()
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
    ghost.translation = Vector3(x, pieces.terrain_h(x, z) + pieces.place_dy(ghost_src) + ghost_lift, z)
    ghost.rotation.y = deg2rad(ghost_yaw)


func _place_here() -> void:
    if ghost == null or not ghost.visible:
        return
    _push_undo()
    sel = _spawn(ghost_src, ghost.translation, ghost_yaw)
    sel.set_meta("lift", ghost_lift)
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
    if _over_ui():
        hit = null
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
    _sync_ui()


func _input(event: InputEvent) -> void:
    if event is InputEventMouseMotion and looking:
        yaw -= event.relative.x * 0.003
        pitch = clamp(pitch - event.relative.y * 0.003, -1.5, 1.5)
        _apply_cam_rot()
    elif event is InputEventMouseButton:
        if event.pressed and _over_ui() and not looking:
            return
        _on_mouse_button(event)
    elif event is InputEventKey and event.pressed and not event.echo:
        if _typing():
            if event.scancode == KEY_ESCAPE or event.scancode == KEY_ENTER:
                _drop_focus()
            return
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
    elif k == KEY_COMMA:
        _pal_step(-1)
    elif k == KEY_PERIOD:
        _pal_step(1)
    elif k == KEY_PAGEUP:
        _lift_by(_step_val())
    elif k == KEY_PAGEDOWN:
        _lift_by(-_step_val())
    elif k == KEY_HOME:
        _ground_sel()
    elif k == KEY_LEFT:
        _nudge(-_step_val(), 0.0)
    elif k == KEY_RIGHT:
        _nudge(_step_val(), 0.0)
    elif k == KEY_UP:
        _nudge(0.0, -_step_val())
    elif k == KEY_DOWN:
        _nudge(0.0, _step_val())
    elif k >= KEY_1 and k <= KEY_8:
        edit_search.text = ""
        _choose_kind(k - KEY_1)


func _copy_sel() -> void:
    if sel == null or not is_instance_valid(sel):
        return
    _start_place(str(sel.get_meta("src")), float(sel.get_meta("yaw")))
    _say("Copiando: clique onde quer colocar a cópia (Esc cancela)", 4.0)
