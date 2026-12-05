extends Node
# Gera, uma vez, uma imagem (vista de lado) de cada arma a partir do modelo 3D.
# Usada nos espaços de arma do HUD e na lista de saque.

const Weapons = preload("res://weapons.gd")
const W := 192
const H := 96
var tex := {}


func build() -> void:
    for id in Weapons.LIST:
        var inst = Weapons.make_model(id)
        if inst == null:
            continue
        var vp := Viewport.new()
        vp.size = Vector2(W, H)
        vp.transparent_bg = true
        vp.own_world = true
        vp.msaa = Viewport.MSAA_DISABLED
        vp.render_target_update_mode = Viewport.UPDATE_ONCE
        vp.render_target_v_flip = true
        add_child(vp)
        vp.add_child(inst)
        var bb := _aabb(inst, Transform())
        var c: Vector3 = bb.position + bb.size * 0.5
        var cam := Camera.new()
        cam.projection = Camera.PROJECTION_ORTHOGONAL
        cam.size = max(bb.size.y * 1.25, bb.size.z * 1.12 * float(H) / float(W))
        cam.near = 0.05
        cam.far = 40.0
        var env := Environment.new()
        env.background_mode = Environment.BG_CLEAR_COLOR
        env.ambient_light_color = Color(0.85, 0.87, 0.92)
        env.ambient_light_energy = 0.9
        cam.environment = env
        vp.add_child(cam)
        cam.translation = c + Vector3(6.0, 0.0, 0.0)
        cam.look_at(c, Vector3.UP)
        var sun := DirectionalLight.new()
        sun.light_energy = 0.9
        vp.add_child(sun)
        sun.rotation_degrees = Vector3(-35, 60, 0)
        tex[id] = vp.get_texture()


func _aabb(n: Node, xf: Transform) -> AABB:
    var out := AABB()
    var first := true
    if n is MeshInstance and n.mesh != null:
        out = xf.xform(n.mesh.get_aabb()) if false else _xaabb(xf, n.mesh.get_aabb())
        first = false
    for c in n.get_children():
        if c is Spatial:
            var b := _aabb(c, xf * c.transform)
            if b.size == Vector3.ZERO:
                continue
            out = b if first else out.merge(b)
            first = false
    return out


func _xaabb(xf: Transform, bb: AABB) -> AABB:
    var r := AABB(xf.xform(bb.position), Vector3.ZERO)
    for i in range(8):
        r = r.expand(xf.xform(bb.get_endpoint(i)))
    return r
