extends Control
# Sistema de mira com luneta (botão direito). Armas com luneta: lente circular com zoom, como no Free Fire.
# Imagem da lente: 2ª câmera num Viewport pequeno (modo normal) ou zoom na tela toda com bordas escuras (modo leve).

const Part = preload("res://scope_part.gd")

var main
var vp: Viewport
var cam2: Camera
var lens: ColorRect
var mat: ShaderMaterial
var housing
var reticle
var active := false
var center := Vector2.ZERO
var radius := 150.0
var scope_type := ""
var zoom_txt := "2"
var was_active := false
var hid_chr := false


func setup(m) -> void:
    main = m
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    anchor_right = 1.0
    anchor_bottom = 1.0
    visible = false

    vp = Viewport.new()
    vp.size = Vector2(352, 352)
    vp.msaa = Viewport.MSAA_DISABLED
    vp.hdr = false
    vp.shadow_atlas_size = 0
    vp.render_target_v_flip = true
    vp.render_target_update_mode = Viewport.UPDATE_DISABLED
    add_child(vp)
    cam2 = Camera.new()
    cam2.near = 0.1
    cam2.far = 170.0
    cam2.cull_mask = 0xFFFFD                 # não desenha o personagem do jogador (camada 2) dentro da lente
    vp.add_child(cam2)
    cam2.current = true

    housing = Part.new()
    housing.kind = "housing"
    housing.ui = self
    housing.mouse_filter = Control.MOUSE_FILTER_IGNORE
    housing.anchor_right = 1.0
    housing.anchor_bottom = 1.0
    add_child(housing)

    lens = ColorRect.new()
    lens.mouse_filter = Control.MOUSE_FILTER_IGNORE
    lens.anchor_right = 1.0
    lens.anchor_bottom = 1.0
    mat = ShaderMaterial.new()
    mat.shader = load("res://scope.shader")
    mat.set_shader_param("lens_tex", vp.get_texture())
    lens.material = mat
    add_child(lens)

    reticle = Part.new()
    reticle.kind = "reticle"
    reticle.ui = self
    reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
    reticle.anchor_right = 1.0
    reticle.anchor_bottom = 1.0
    add_child(reticle)


func _hide_player_in_lens(p) -> void:
    if p.chr == null:
        return
    _set_layer(p.chr)


func _set_layer(n: Node) -> void:
    if n is VisualInstance:
        n.layers = 2
    for c in n.get_children():
        _set_layer(c)


func _process(_d: float) -> void:
    var p = main.player if main != null else null
    if p == null or not is_instance_valid(p):
        visible = false
        return
    scope_type = p.scope_kind()
    active = p.ads > 0.03 and scope_type != ""
    visible = active
    var hide_me: bool = active and not p.scope_pip() and p.ads > 0.6
    if hide_me and not hid_chr and p.chr != null:
        p.chr.visible = false          # no zoom da tela inteira o corpo/arma do jogador aparecem enormes e escuros
        hid_chr = true
    elif not hide_me and hid_chr:
        if p.chr != null:
            p.chr.visible = true
        hid_chr = false
    if not active:
        was_active = false
        vp.render_target_update_mode = Viewport.UPDATE_DISABLED
        return
    if not was_active:
        was_active = true
        _hide_player_in_lens(p)
    var z: float = float(p.wdata.get("zoom", 2.0))
    zoom_txt = str(int(z)) if abs(z - round(z)) < 0.05 else str(z)
    var e: float = p.ads * p.ads * (3.0 - 2.0 * p.ads)
    var vs: Vector2 = get_viewport_rect().size
    radius = vs.y * 0.27 * (0.6 + 0.4 * e)
    center = vs * 0.5 + Vector2(0.0, -vs.y * 0.02)
    var pip: bool = p.scope_pip()
    if pip:
        cam2.global_transform = p.cam.global_transform
        cam2.fov = p.scope_fov()
        vp.render_target_update_mode = Viewport.UPDATE_ALWAYS
    else:
        vp.render_target_update_mode = Viewport.UPDATE_DISABLED
    mat.set_shader_param("vsize", vs)
    mat.set_shader_param("center", center)
    mat.set_shader_param("radius", radius)
    mat.set_shader_param("use_tex", 1.0 if pip else 0.0)
    mat.set_shader_param("outside_a", 0.0 if pip else 0.42 * e)
    housing.update()
    reticle.update()
