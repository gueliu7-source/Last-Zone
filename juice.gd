extends Reference
# Efeitos de animação leves: partículas de impacto, poeira, cápsulas, anel de pouso.
# Tudo usa CPUParticles (funciona em GLES2) e se apaga sozinho. Há um limite de efeitos ao mesmo tempo.

const MAX_FX := 28

static func _ok(scene: Node, life: float) -> bool:
    var now: int = OS.get_ticks_msec()
    var l: Array = scene.get_meta("fx_l") if scene.has_meta("fx_l") else []
    var keep := []
    for t in l:
        if t > now:
            keep.append(t)
    if keep.size() >= MAX_FX:
        scene.set_meta("fx_l", keep)
        return false
    keep.append(now + int((life + 0.3) * 1000.0))
    scene.set_meta("fx_l", keep)
    return true


static func _make(scene: Node, pos: Vector3, count: int, life: float, size: float, color: Color, grav: float) -> CPUParticles:
    if scene == null or not _ok(scene, life):
        return null
    var p := CPUParticles.new()
    var m := CubeMesh.new()
    m.size = Vector3(size, size, size)
    var mat := SpatialMaterial.new()
    mat.flags_unshaded = true
    mat.vertex_color_use_as_albedo = true
    m.material = mat
    p.mesh = m
    p.amount = count
    p.lifetime = life
    p.one_shot = true
    p.explosiveness = 1.0
    p.randomness = 0.6
    p.local_coords = false
    p.gravity = Vector3(0, -grav, 0)
    p.color = color
    var ramp := Gradient.new()
    ramp.set_color(0, Color(1, 1, 1, 1))
    ramp.set_color(1, Color(1, 1, 1, 0))
    p.color_ramp = ramp
    p.scale_amount = 1.0
    p.scale_amount_random = 0.5
    var curve := Curve.new()
    curve.add_point(Vector2(0, 1))
    curve.add_point(Vector2(1, 0.1))
    p.scale_amount_curve = curve
    p.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
    scene.add_child(p)
    p.global_transform = Transform(Basis(), pos)
    p.emitting = true
    p.get_tree().create_timer(life + 0.25).connect("timeout", p, "queue_free")
    return p


# Faíscas + poeira onde a bala bate
static func impact(scene: Node, pos: Vector3, normal: Vector3) -> void:
    var up: Vector3 = normal.normalized()
    var sp := _make(scene, pos + up * 0.03, 6, 0.35, 0.05, Color(1.0, 0.85, 0.45), 14.0)
    if sp != null:
        sp.direction = up
        sp.spread = 55.0
        sp.initial_velocity = 5.0
        sp.initial_velocity_random = 0.6
    var du := _make(scene, pos + up * 0.05, 4, 0.55, 0.16, Color(0.62, 0.58, 0.5, 0.7), -0.6)
    if du != null:
        du.direction = up
        du.spread = 70.0
        du.initial_velocity = 1.2
        du.initial_velocity_random = 0.5


# Acertou personagem: respingo vermelho curto
static func hit_body(scene: Node, pos: Vector3, dir: Vector3) -> void:
    var p := _make(scene, pos, 7, 0.4, 0.07, Color(0.95, 0.15, 0.12), 12.0)
    if p != null:
        p.direction = -dir.normalized() + Vector3(0, 0.4, 0)
        p.spread = 50.0
        p.initial_velocity = 3.5
        p.initial_velocity_random = 0.6


# Poeira do chão (passos fortes, pouso, derrapagem)
static func dust(scene: Node, pos: Vector3, amount: int = 5, strength: float = 1.0, col: Color = Color(0.68, 0.62, 0.52, 0.55)) -> void:
    var p := _make(scene, pos + Vector3(0, 0.08, 0), amount, 0.7, 0.2 * strength, col, -0.4)
    if p != null:
        p.direction = Vector3(0, 0.6, 0)
        p.spread = 90.0
        p.initial_velocity = 1.6 * strength
        p.initial_velocity_random = 0.6


# Anel de poeira ao pousar
static func landing(scene: Node, pos: Vector3, strength: float) -> void:
    var p := _make(scene, pos + Vector3(0, 0.06, 0), int(6 + 6 * strength), 0.8, 0.22, Color(0.7, 0.64, 0.54, 0.6), -0.3)
    if p != null:
        p.direction = Vector3(0, 0.15, 0)
        p.spread = 180.0
        p.flatness = 0.9
        p.initial_velocity = 2.0 + 2.0 * strength
        p.initial_velocity_random = 0.3


# Fumacinha na boca do cano
static func smoke(scene: Node, pos: Vector3, dir: Vector3) -> void:
    var p := _make(scene, pos, 3, 0.6, 0.1, Color(0.8, 0.8, 0.8, 0.45), -0.5)
    if p != null:
        p.direction = dir + Vector3(0, 0.3, 0)
        p.spread = 25.0
        p.initial_velocity = 0.9


# Cápsula ejetada
static func shell(scene: Node, pos: Vector3, side: Vector3) -> void:
    var p := _make(scene, pos, 1, 0.7, 0.035, Color(0.95, 0.75, 0.25), 16.0)
    if p != null:
        p.direction = side.normalized() + Vector3(0, 0.9, 0)
        p.spread = 12.0
        p.initial_velocity = 2.6
        p.initial_velocity_random = 0.3
        p.explosiveness = 0.0
