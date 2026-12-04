extends Spatial
# Efeitos do modo ULTRA: nuvens, pássaros voando em círculos e partículas de poeira/pólen na luz.

var cloud: MeshInstance
var cmat: ShaderMaterial
var birds: Array = []        # [nó, raio, altura, velocidade, fase, cx, cz]
var motes: CPUParticles
var on := false


func _ready() -> void:
    cmat = ShaderMaterial.new()
    cmat.shader = load("res://clouds.shader")
    var sm := SphereMesh.new()
    sm.radius = 1.0
    sm.height = 2.0
    sm.radial_segments = 24
    sm.rings = 12
    cloud = MeshInstance.new()
    cloud.mesh = sm
    cloud.material_override = cmat
    cloud.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
    cloud.extra_cull_margin = 16384.0
    add_child(cloud)

    var bm := _bird_mesh()
    var bmat := ShaderMaterial.new()
    bmat.shader = _bird_shader()
    var rng := RandomNumberGenerator.new()
    rng.seed = 77
    for i in range(14):
        var b := MeshInstance.new()
        b.mesh = bm
        b.material_override = bmat
        b.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
        b.set_as_toplevel(true)
        add_child(b)
        birds.append([b, rng.randf_range(35.0, 120.0), rng.randf_range(32.0, 75.0), rng.randf_range(0.10, 0.22) * (1.0 if rng.randf() < 0.5 else -1.0), rng.randf() * TAU, rng.randf_range(-60.0, 60.0), rng.randf_range(-60.0, 60.0)])

    motes = CPUParticles.new()
    motes.amount = 90
    motes.lifetime = 7.0
    motes.preprocess = 7.0
    motes.local_coords = false
    motes.emission_shape = CPUParticles.EMISSION_SHAPE_BOX
    motes.emission_box_extents = Vector3(22.0, 6.0, 22.0)
    motes.direction = Vector3(0.3, 0.15, 0.1)
    motes.spread = 180.0
    motes.gravity = Vector3(0.05, 0.03, 0.02)
    motes.initial_velocity = 0.25
    motes.initial_velocity_random = 1.0
    var qm := QuadMesh.new()
    qm.size = Vector2(0.05, 0.05)
    var pm := SpatialMaterial.new()
    pm.flags_unshaded = true
    pm.flags_transparent = true
    pm.params_blend_mode = SpatialMaterial.BLEND_MODE_ADD
    pm.params_billboard_mode = SpatialMaterial.BILLBOARD_ENABLED
    pm.albedo_color = Color(1.0, 0.95, 0.75, 0.55)
    qm.material = pm
    motes.mesh = qm
    motes.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
    add_child(motes)
    set_on(false)


func set_on(v: bool) -> void:
    on = v
    cloud.visible = v
    motes.emitting = v
    motes.visible = v
    for b in birds:
        b[0].visible = v


func _bird_shader() -> Shader:
    var sh := Shader.new()
    sh.code = """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float t = 0.0;
void vertex() {
    float ph = COLOR.g * 6.28;
    VERTEX.y += sin(TIME * 7.0 + ph) * 0.55 * abs(VERTEX.x) * COLOR.r;
}
void fragment() { ALBEDO = vec3(0.09, 0.09, 0.11); }
"""
    return sh


func _bird_mesh() -> ArrayMesh:
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var v := [
        [Vector3(0, 0, -0.5), 0.0], [Vector3(-0.18, 0, 0.1), 0.0], [Vector3(0.18, 0, 0.1), 0.0],
        [Vector3(-0.15, 0, -0.1), 0.0], [Vector3(-1.5, 0, 0.35), 1.0], [Vector3(-0.15, 0, 0.3), 0.0],
        [Vector3(0.15, 0, -0.1), 0.0], [Vector3(0.15, 0, 0.3), 0.0], [Vector3(1.5, 0, 0.35), 1.0],
    ]
    for e in v:
        st.add_color(Color(e[1], 0.0, 0.0))
        st.add_vertex(e[0])
    return st.commit()


func update(delta: float, cam: Camera, storm_k: float, far: float) -> void:
    if not on or cam == null:
        return
    var cp: Vector3 = cam.global_transform.origin
    cloud.translation = cp
    var r: float = far * 0.9
    cloud.scale = Vector3(r, r * 0.55, r)
    cmat.set_shader_param("storm", storm_k)
    motes.translation = cp + Vector3(0, 2.0, 0)
    var t: float = OS.get_ticks_msec() * 0.001
    for b in birds:
        var a: float = b[4] + t * b[3]
        var pos := Vector3(cp.x + b[5] + cos(a) * b[1], b[2], cp.z + b[6] + sin(a) * b[1])
        var nd: Spatial = b[0]
        nd.translation = pos
        var tang := Vector3(-sin(a) * sign(b[3]), 0.0, cos(a) * sign(b[3]))
        nd.look_at_from_position(pos, pos + tang, Vector3.UP)
        nd.rotate_object_local(Vector3(0, 0, 1), sin(t * 0.7 + b[4]) * 0.18)
        nd.visible = storm_k < 0.6
