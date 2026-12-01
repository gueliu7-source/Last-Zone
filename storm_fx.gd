extends Node
# Efeitos da tempestade: relâmpagos, chuva/poeira na tela, escurecer o céu, partículas e tremida da câmera
# quando o jogador está fora da zona segura (dentro do tornado).

var layer: CanvasLayer
var rect: ColorRect
var mat: ShaderMaterial
var parts: CPUParticles
var k := 0.0                 # 0 = zona segura, 1 = em plena tempestade
var flash := 0.0
var next_flash := 6.0
var thunder_t := -1.0
var base_fog := Color(0.72, 0.84, 0.95)
var base_ambient := Color(0.62, 0.70, 0.85)
var base_amb_e := 0.7
var base_sun := 1.05
var base_depth := Vector2(85.0, 160.0)


func _ready() -> void:
    layer = CanvasLayer.new()
    layer.layer = -1                  # atrás do HUD, na frente do mundo 3D
    add_child(layer)
    rect = ColorRect.new()
    rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
    rect.anchor_right = 1.0
    rect.anchor_bottom = 1.0
    mat = ShaderMaterial.new()
    mat.shader = load("res://storm_rain.shader")
    rect.material = mat
    rect.visible = false
    layer.add_child(rect)

    parts = CPUParticles.new()
    parts.amount = 36
    parts.lifetime = 1.6
    parts.emitting = false
    parts.local_coords = false
    parts.emission_shape = CPUParticles.EMISSION_SHAPE_BOX
    parts.emission_box_extents = Vector3(14.0, 5.0, 14.0)
    parts.direction = Vector3(1, 0.1, 0)
    parts.spread = 25.0
    parts.initial_velocity = 16.0
    parts.initial_velocity_random = 0.5
    parts.gravity = Vector3(0, 0.0, 0)
    parts.angular_velocity = 240.0
    parts.angular_velocity_random = 1.0
    parts.scale_amount = 1.0
    parts.scale_amount_random = 0.6
    var qm := QuadMesh.new()
    qm.size = Vector2(0.16, 0.10)
    var pm := SpatialMaterial.new()
    pm.flags_unshaded = true
    pm.params_billboard_mode = SpatialMaterial.BILLBOARD_ENABLED
    pm.vertex_color_use_as_albedo = true
    pm.albedo_color = Color(0.30, 0.22, 0.12)
    qm.material = pm
    parts.mesh = qm
    parts.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
    add_child(parts)


# ao longo do jogo: chamado todo quadro pelo main
func update(delta: float, player, zone, env: Environment, sun: Light, snd_cb) -> void:
    if k < 0.004 and env != null:       # fora da tempestade: guarda os valores normais do ambiente (a qualidade pode mudá-los)
        base_fog = env.fog_color
        base_ambient = env.ambient_light_color
        base_amb_e = env.ambient_light_energy
        base_depth = Vector2(env.fog_depth_begin, env.fog_depth_end)
        if sun != null:
            base_sun = sun.light_energy
    var on_ground: bool = player.alive and (player.mode == "ground" or player.mode == "drive") and zone.active
    var target := 0.0
    var wall_d := 9999.0
    if on_ground:
        var dc: float = Vector2(player.translation.x - zone.center.x, player.translation.z - zone.center.z).length()
        var out: float = dc - zone.radius           # >0 fora da zona
        wall_d = abs(out)
        target = smoothstep(-5.0, 9.0, out)
        # um pouco de vento/poeira já ao se aproximar da parede por dentro
        if out < 0.0:
            target = max(target, 0.18 * (1.0 - clamp(-out / 40.0, 0.0, 1.0)))
    k = lerp(k, target, min(delta * 2.5, 1.0))
    var kk: float = k

    # relâmpagos: só quando a tempestade está perto
    next_flash -= delta
    if next_flash <= 0.0:
        next_flash = rand_range(4.0, 10.0) * (1.0 if kk > 0.3 else 1.8)
        flash = 1.0
        thunder_t = rand_range(0.4, 1.6)
    flash = max(flash - delta * 3.2, 0.0)
    var fl: float = pow(flash, 2.0) * (0.5 + 0.5 * sin(OS.get_ticks_msec() * 0.06)) * (0.25 + 0.75 * kk)
    if thunder_t >= 0.0:
        thunder_t -= delta
        if thunder_t < 0.0 and snd_cb != null:
            snd_cb.call_func("thunder", null, -7.0 - (1.0 - kk) * 8.0, rand_range(0.85, 1.1))

    # parede do tornado: mais agitada enquanto fecha; detritos só por perto
    var energy: float = 1.0 + (0.7 if zone.shrinking else 0.0) + float(zone.phase) * 0.12
    zone.mi.set_state(fl * (0.5 if on_ground else 1.0), energy, wall_d < 170.0)

    # tela
    rect.visible = kk > 0.02
    if rect.visible:
        mat.set_shader_param("k", kk)
        mat.set_shader_param("flash", fl * kk)
    # céu/neblina escurecem
    if env != null:
        var gray := Color(0.36, 0.39, 0.44)
        env.fog_color = base_fog.linear_interpolate(gray, kk * 0.9)
        env.ambient_light_color = base_ambient.linear_interpolate(Color(0.40, 0.44, 0.52), kk)
        env.ambient_light_energy = base_amb_e * (1.0 - 0.18 * kk) + fl * 0.8
        env.fog_depth_end = lerp(base_depth.y, base_depth.y * 0.55, kk)
        env.fog_depth_begin = lerp(base_depth.x, base_depth.x * 0.4, kk)
    if sun != null:
        sun.light_energy = base_sun * (1.0 - 0.45 * kk) + fl * 0.5
    # tremor leve da câmera e folhas/poeira voando em direção ao tornado
    if player.cam != null:
        if kk > 0.3:
            var sh: float = (kk - 0.3) * 0.012
            player.cam.h_offset = rand_range(-sh, sh)
            player.cam.v_offset = rand_range(-sh, sh)
        else:
            player.cam.h_offset = 0.0
            player.cam.v_offset = 0.0
    parts.emitting = kk > 0.15
    if parts.emitting:
        parts.translation = player.translation + Vector3(0, 3.0, 0)
        var to_c := Vector3(zone.center.x - player.translation.x, 0.0, zone.center.z - player.translation.z)
        if to_c.length() > 0.1:
            var side := Vector3(-to_c.z, 0.0, to_c.x).normalized()           # gira em volta do centro
            parts.direction = (to_c.normalized() * 0.6 + side * 0.8 + Vector3(0, 0.15, 0)).normalized()
