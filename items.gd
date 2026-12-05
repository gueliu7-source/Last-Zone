extends Reference
# Itens do mapa: kit médico, caixas de munição (uma para cada arma) e as armas no chão.
# Cada item é UMA malha só (partes unidas, cor por vértice) para pesar pouco.

const Weapons = preload("res://weapons.gd")

const AMMO_AMOUNT := {"pistol": 24, "rifle": 40, "shotgun": 10, "revolver": 12, "deagle": 16, "mpistol": 48,
    "smg": 48, "ak": 40, "burst": 36, "dmr": 20, "sniper": 10, "lmg": 90, "autosg": 16, "doublesg": 8}
const AMMO_COLOR := {"pistol": Color(1.0, 0.82, 0.15), "rifle": Color(0.95, 0.45, 0.1), "shotgun": Color(0.9, 0.15, 0.15),
    "revolver": Color(0.95, 0.95, 0.95), "deagle": Color(0.85, 0.65, 0.2), "mpistol": Color(1.0, 0.6, 0.7),
    "smg": Color(0.2, 0.85, 0.85), "ak": Color(0.7, 0.4, 0.15), "burst": Color(0.6, 0.35, 0.95),
    "dmr": Color(0.4, 0.9, 0.3), "sniper": Color(0.3, 0.5, 1.0), "lmg": Color(0.95, 0.9, 0.2),
    "autosg": Color(1.0, 0.35, 0.65), "doublesg": Color(0.6, 0.1, 0.1)}


static func _add_box(st: SurfaceTool, c: Vector3, sz: Vector3, col: Color) -> void:
    var h: Vector3 = sz * 0.5
    var faces := [
        [Vector3(0, 1, 0), Vector3(-1, 1, -1), Vector3(1, 1, -1), Vector3(1, 1, 1), Vector3(-1, 1, 1)],
        [Vector3(0, -1, 0), Vector3(-1, -1, 1), Vector3(1, -1, 1), Vector3(1, -1, -1), Vector3(-1, -1, -1)],
        [Vector3(0, 0, 1), Vector3(-1, -1, 1), Vector3(-1, 1, 1), Vector3(1, 1, 1), Vector3(1, -1, 1)],
        [Vector3(0, 0, -1), Vector3(1, -1, -1), Vector3(1, 1, -1), Vector3(-1, 1, -1), Vector3(-1, -1, -1)],
        [Vector3(1, 0, 0), Vector3(1, -1, 1), Vector3(1, 1, 1), Vector3(1, 1, -1), Vector3(1, -1, -1)],
        [Vector3(-1, 0, 0), Vector3(-1, -1, -1), Vector3(-1, 1, -1), Vector3(-1, 1, 1), Vector3(-1, -1, 1)]]
    for f in faces:
        var n: Vector3 = f[0]
        var vs := []
        for i in range(1, 5):
            vs.append(c + Vector3(f[i].x * h.x, f[i].y * h.y, f[i].z * h.z))
        for idx in [0, 1, 2, 0, 2, 3]:
            st.add_normal(n)
            st.add_color(col)
            st.add_vertex(vs[idx])


static func _finish(st: SurfaceTool) -> ArrayMesh:
    return st.commit()


static func _material() -> SpatialMaterial:
    var m := SpatialMaterial.new()
    m.vertex_color_use_as_albedo = true
    m.flags_vertex_lighting = true
    m.roughness = 0.8
    m.params_cull_mode = SpatialMaterial.CULL_BACK
    return m


static func _pad(st: SurfaceTool, col: Color) -> void:
    _add_box(st, Vector3(0, 0.01, 0), Vector3(0.95, 0.02, 0.95), col)
    _add_box(st, Vector3(0, 0.02, 0), Vector3(0.78, 0.02, 0.78), col.lightened(0.35))


static func medkit_mesh() -> ArrayMesh:
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var white := Color(0.96, 0.96, 0.96)
    var red := Color(0.9, 0.08, 0.1)
    _pad(st, Color(0.15, 0.85, 0.3))
    _add_box(st, Vector3(0, 0.26, 0), Vector3(0.56, 0.32, 0.38), white)
    _add_box(st, Vector3(0, 0.26, 0), Vector3(0.58, 0.04, 0.40), Color(0.78, 0.8, 0.82))
    # cruz vermelha em cima e dos dois lados
    _add_box(st, Vector3(0, 0.425, 0), Vector3(0.24, 0.012, 0.07), red)
    _add_box(st, Vector3(0, 0.425, 0), Vector3(0.07, 0.012, 0.24), red)
    for s in [-1.0, 1.0]:
        _add_box(st, Vector3(0, 0.27, 0.196 * s), Vector3(0.20, 0.07, 0.012), red)
        _add_box(st, Vector3(0, 0.27, 0.196 * s), Vector3(0.07, 0.20, 0.012), red)
    # alça
    _add_box(st, Vector3(0, 0.49, 0), Vector3(0.22, 0.035, 0.04), Color(0.25, 0.25, 0.28))
    _add_box(st, Vector3(-0.1, 0.45, 0), Vector3(0.035, 0.07, 0.04), Color(0.25, 0.25, 0.28))
    _add_box(st, Vector3(0.1, 0.45, 0), Vector3(0.035, 0.07, 0.04), Color(0.25, 0.25, 0.28))
    return _finish(st)


static func ammo_mesh(wid: String) -> ArrayMesh:
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var col: Color = AMMO_COLOR.get(wid, Color(1, 0.8, 0.2))
    var olive := Color(0.30, 0.34, 0.22)
    var brass := Color(0.92, 0.72, 0.22)
    _pad(st, col)
    _add_box(st, Vector3(0, 0.15, 0), Vector3(0.52, 0.26, 0.34), olive)
    _add_box(st, Vector3(0, 0.285, 0), Vector3(0.54, 0.03, 0.36), olive.darkened(0.25))
    _add_box(st, Vector3(0, 0.15, 0), Vector3(0.12, 0.275, 0.355), col)       # faixa da cor da arma
    var wd: Dictionary = Weapons.get_data(wid)
    var ac: String = str(wd.get("ammo_cls", wd.get("cls", wid)))
    if ac == "pistol":
        for i in range(3):
            _add_box(st, Vector3(-0.17 + 0.17 * i, 0.34, 0), Vector3(0.07, 0.10, 0.07), brass)
            _add_box(st, Vector3(-0.17 + 0.17 * i, 0.405, 0), Vector3(0.055, 0.035, 0.055), Color(0.6, 0.6, 0.62))
    elif ac == "rifle":
        for i in range(4):
            _add_box(st, Vector3(-0.2 + 0.133 * i, 0.38, 0), Vector3(0.05, 0.17, 0.05), brass)
            _add_box(st, Vector3(-0.2 + 0.133 * i, 0.485, 0), Vector3(0.04, 0.045, 0.04), Color(0.35, 0.3, 0.28))
    else:
        for i in range(3):
            _add_box(st, Vector3(-0.17 + 0.17 * i, 0.37, 0), Vector3(0.10, 0.14, 0.10), col)
            _add_box(st, Vector3(-0.17 + 0.17 * i, 0.435, 0), Vector3(0.10, 0.04, 0.10), brass)
    return _finish(st)


static func grenade_mesh(gtype: String) -> ArrayMesh:
    var cols := {"frag": Color(0.30, 0.45, 0.22), "fire": Color(1.0, 0.45, 0.10), "ice": Color(0.55, 0.85, 1.0),
        "smoke": Color(0.70, 0.72, 0.76), "flash": Color(1.0, 0.95, 0.45)}
    var col: Color = cols.get(gtype, Color(0.5, 0.5, 0.5))
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var dark := Color(0.14, 0.14, 0.15)
    var metal := Color(0.8, 0.8, 0.84)
    _pad(st, col)
    _add_box(st, Vector3(0, 0.22, 0), Vector3(0.26, 0.30, 0.26), col)
    _add_box(st, Vector3(0, 0.22, 0), Vector3(0.28, 0.05, 0.28), dark)
    _add_box(st, Vector3(0, 0.42, 0), Vector3(0.10, 0.10, 0.10), dark)
    _add_box(st, Vector3(0.13, 0.38, 0), Vector3(0.03, 0.2, 0.06), metal)
    if gtype == "fire":
        _add_box(st, Vector3(0, 0.5, 0), Vector3(0.06, 0.1, 0.06), Color(1.0, 0.8, 0.2))
    return st.commit()


static func pad_mesh(col: Color) -> ArrayMesh:
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    _pad(st, col)
    return _finish(st)


# Cria o nó do item. kind: "health" | "ammo" | "weapon"
static func make(kind: String, wid: String, cache: Dictionary) -> Spatial:
    var key: String = kind + ":" + wid
    if not cache.has("mat"):
        cache["mat"] = _material()
    var root := Spatial.new()
    var mi := MeshInstance.new()
    if kind == "weapon":
        if not cache.has(key):
            cache[key] = true
        var inst = Weapons.make_model(wid)
        if inst != null:
            inst.scale = Vector3(2.0, 2.0, 2.0)
            inst.translation = Vector3(0, 0.5, 0)
            inst.rotation_degrees = Vector3(0, 90, 0)
            root.add_child(inst)
            _no_shadow(inst)
        if not cache.has("padw"):
            cache["padw"] = pad_mesh(Color(0.25, 0.55, 1.0))
        mi.mesh = cache["padw"]
    else:
        if not cache.has(key):
            if kind == "grenade":
                cache[key] = grenade_mesh(wid)
            else:
                cache[key] = medkit_mesh() if kind == "health" else ammo_mesh(wid)
        mi.mesh = cache[key]
    mi.material_override = cache["mat"]
    mi.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
    root.add_child(mi)
    # facho de luz fino para achar o item de longe (no meio do mato também)
    var bcol := Color(0.25, 0.55, 1.0)
    if kind == "health":
        bcol = Color(0.2, 1.0, 0.35)
    elif kind == "ammo":
        bcol = AMMO_COLOR.get(wid, Color(1, 0.8, 0.2))
    var bkey: String = "beam:" + str(bcol)
    if not cache.has(bkey):
        var bm := SpatialMaterial.new()
        bm.flags_unshaded = true
        bm.flags_transparent = true
        bm.params_blend_mode = SpatialMaterial.BLEND_MODE_ADD
        bm.albedo_color = Color(bcol.r, bcol.g, bcol.b, 0.5)
        cache[bkey] = bm
    if not cache.has("beam"):
        var cm := CubeMesh.new()
        cm.size = Vector3(0.07, 2.4, 0.07)
        cache["beam"] = cm
    var beam := MeshInstance.new()
    beam.mesh = cache["beam"]
    beam.material_override = cache[bkey]
    beam.translation = Vector3(0, 1.2, 0)
    beam.set_meta("ol", true)
    beam.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
    root.add_child(beam)
    root.scale = Vector3(1.35, 1.35, 1.35)
    return root


# ---- caixas de saque (guardam vários itens; o jogador/bot precisa saquear) ----
const BOX_NAMES := {"wood": "CAIXOTE", "mil": "BAÚ MILITAR", "med": "CAIXA MÉDICA"}


static func box_meshes(kind: String) -> Array:
    var body := SurfaceTool.new()
    body.begin(Mesh.PRIMITIVE_TRIANGLES)
    var lid := SurfaceTool.new()
    lid.begin(Mesh.PRIMITIVE_TRIANGLES)
    var main_c := Color(0.58, 0.40, 0.22)
    var dark_c := Color(0.36, 0.24, 0.12)
    var metal := Color(0.62, 0.64, 0.68)
    var accent := Color(0.9, 0.7, 0.2)
    match kind:
        "mil":
            main_c = Color(0.30, 0.36, 0.22)
            dark_c = Color(0.18, 0.22, 0.13)
        "med":
            main_c = Color(0.93, 0.94, 0.95)
            dark_c = Color(0.72, 0.74, 0.78)
            accent = Color(0.9, 0.1, 0.12)
    _add_box(body, Vector3(0, 0.27, 0), Vector3(0.92, 0.50, 0.62), main_c)
    _add_box(body, Vector3(0, 0.52, 0), Vector3(0.80, 0.02, 0.50), Color(0.08, 0.07, 0.07))     # interior escuro
    for x in [-0.4, 0.4]:
        _add_box(body, Vector3(x, 0.27, 0), Vector3(0.10, 0.52, 0.66), dark_c)
    _add_box(body, Vector3(0, 0.12, 0), Vector3(0.94, 0.05, 0.64), dark_c)
    if kind == "mil":
        _add_box(body, Vector3(0, 0.30, 0.316), Vector3(0.5, 0.07, 0.012), accent)
        for x in [-0.22, 0.22]:
            _add_box(body, Vector3(x, 0.43, 0.32), Vector3(0.07, 0.07, 0.03), metal)
    elif kind == "med":
        _add_box(body, Vector3(0, 0.30, 0.316), Vector3(0.26, 0.07, 0.012), accent)
        _add_box(body, Vector3(0, 0.30, 0.316), Vector3(0.07, 0.26, 0.012), accent)
    else:
        _add_box(body, Vector3(0, 0.40, 0.316), Vector3(0.92, 0.05, 0.012), dark_c)
        _add_box(body, Vector3(0, 0.22, 0.316), Vector3(0.92, 0.05, 0.012), dark_c)
    # tampa (peça separada: levanta quando abre)
    _add_box(lid, Vector3(0, 0.0, 0), Vector3(0.96, 0.07, 0.66), main_c.lightened(0.08))
    _add_box(lid, Vector3(0, 0.045, 0), Vector3(0.84, 0.02, 0.54), dark_c)
    if kind == "med":
        _add_box(lid, Vector3(0, 0.05, 0), Vector3(0.24, 0.012, 0.07), accent)
        _add_box(lid, Vector3(0, 0.05, 0), Vector3(0.07, 0.012, 0.24), accent)
    return [body.commit(), lid.commit()]


static func make_box(kind: String, cache: Dictionary) -> Spatial:
    if not cache.has("mat"):
        cache["mat"] = _material()
    var key: String = "box:" + kind
    if not cache.has(key):
        cache[key] = box_meshes(kind)
    var root := Spatial.new()
    var mb := MeshInstance.new()
    mb.name = "Body"
    mb.mesh = cache[key][0]
    mb.material_override = cache["mat"]
    mb.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
    root.add_child(mb)
    var ml := MeshInstance.new()
    ml.name = "Lid"
    ml.mesh = cache[key][1]
    ml.material_override = cache["mat"]
    ml.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
    ml.translation = Vector3(0, 0.555, 0)
    root.add_child(ml)
    # facho (cor do tipo) para achar a caixa de longe
    var bc := Color(1.0, 0.75, 0.2)
    if kind == "mil":
        bc = Color(0.5, 1.0, 0.3)
    elif kind == "med":
        bc = Color(0.2, 1.0, 0.45)
    var bkey: String = "boxbeam:" + kind
    if not cache.has(bkey):
        var bm := SpatialMaterial.new()
        bm.flags_unshaded = true
        bm.flags_transparent = true
        bm.params_blend_mode = SpatialMaterial.BLEND_MODE_ADD
        bm.albedo_color = Color(bc.r, bc.g, bc.b, 0.45)
        cache[bkey] = bm
    if not cache.has("boxbeam_mesh"):
        var cm := CubeMesh.new()
        cm.size = Vector3(0.09, 3.2, 0.09)
        cache["boxbeam_mesh"] = cm
    var beam := MeshInstance.new()
    beam.mesh = cache["boxbeam_mesh"]
    beam.material_override = cache[bkey]
    beam.translation = Vector3(0, 1.6, 0)
    beam.set_meta("ol", true)
    beam.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
    root.add_child(beam)
    return root


static func box_set_open(root: Spatial, open: bool) -> void:
    var lid = root.get_node_or_null("Lid")
    if lid == null:
        return
    if open:
        lid.translation = Vector3(0, 0.62, -0.42)
        lid.rotation_degrees = Vector3(-62, 0, 0)
    else:
        lid.translation = Vector3(0, 0.555, 0)
        lid.rotation_degrees = Vector3.ZERO


static func _no_shadow(n: Node) -> void:
    if n is MeshInstance:
        n.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
    for c in n.get_children():
        _no_shadow(c)
