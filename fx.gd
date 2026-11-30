extends Reference
# Utilidades compartilhadas: materiais leves e rastro de bala.


static func make_mat(color: Color, unshaded: bool = false) -> SpatialMaterial:
    var m := SpatialMaterial.new()
    m.albedo_color = color
    m.flags_vertex_lighting = true
    m.flags_unshaded = unshaded
    return m


static func tracer(scene: Node, a: Vector3, b: Vector3, color: Color = Color(1.0, 0.9, 0.4)) -> void:
    var dist: float = a.distance_to(b)
    if dist < 0.2:
        return
    var mi := MeshInstance.new()
    var cm := CubeMesh.new()
    cm.size = Vector3(0.05, 0.05, dist)
    mi.mesh = cm
    mi.material_override = make_mat(color, true)
    mi.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
    scene.add_child(mi)
    mi.translation = (a + b) / 2.0
    var dir: Vector3 = (b - a).normalized()
    var up: Vector3 = Vector3.UP
    if abs(dir.y) > 0.99:
        up = Vector3.RIGHT
    mi.look_at(b, up)
    scene.get_tree().create_timer(0.06).connect("timeout", mi, "queue_free")


# Paraquedas simples (cúpula + 4 cordas) para os bots
static func canopy(color: Color) -> Spatial:
    var root := Spatial.new()
    var dome := MeshInstance.new()
    var sm := SphereMesh.new()
    sm.radius = 2.4
    sm.height = 4.8
    sm.radial_segments = 8
    sm.rings = 3
    dome.mesh = sm
    dome.scale = Vector3(1.0, 0.5, 1.0)
    dome.translation = Vector3(0, 3.7, 0)
    var cm := make_mat(color, true)
    cm.params_cull_mode = SpatialMaterial.CULL_DISABLED
    dome.material_override = cm
    dome.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
    root.add_child(dome)
    var lmat = make_mat(Color(0.9, 0.9, 0.9), true)
    var base := Vector3(0, 1.5, 0)
    for k in range(4):
        var a: float = TAU * float(k) / 4.0 + 0.78
        var top := Vector3(cos(a) * 2.0, 3.6, sin(a) * 2.0)
        var ln := MeshInstance.new()
        var bx := CubeMesh.new()
        bx.size = Vector3(0.03, 0.03, top.distance_to(base))
        ln.mesh = bx
        ln.material_override = lmat
        ln.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
        ln.transform = Transform(Basis(), (top + base) * 0.5).looking_at(top, Vector3.UP)
        root.add_child(ln)
    return root


# Paraquedas abrindo: sai pequeno e "estoura" com elasticidade
static func pop(c: Spatial) -> void:
    if c == null:
        return
    c.scale = Vector3(0.15, 0.04, 0.15)
    var tw := Tween.new()
    c.add_child(tw)
    tw.interpolate_property(c, "scale", c.scale, Vector3.ONE, 0.9, Tween.TRANS_ELASTIC, Tween.EASE_OUT)
    tw.start()
