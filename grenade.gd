extends Spatial
# Granadas: FRAGMENTAÇÃO (explode e machuca), FOGO (poça de chamas), GELO (congela/atrasa),
# FUMAÇA (nuvem que bloqueia a visão dos bots) e FLASH (cega).

const TYPES := ["frag", "fire", "ice", "smoke", "flash"]
const NAMES := {"frag": "FRAGMENTAÇÃO", "fire": "FOGO", "ice": "GELO", "smoke": "FUMAÇA", "flash": "FLASH"}
const COLORS := {
    "frag": Color(0.30, 0.45, 0.22), "fire": Color(1.0, 0.45, 0.10), "ice": Color(0.55, 0.85, 1.0),
    "smoke": Color(0.70, 0.72, 0.76), "flash": Color(1.0, 0.95, 0.45)}
const FUSE := {"frag": 2.6, "fire": 99.0, "ice": 1.7, "smoke": 1.2, "flash": 1.6}
const GRAV := 18.0
const MAX_CARRY := 4
const THROW_SPEED := 24.0

var type := "frag"
var vel := Vector3.ZERO
var thrower = null
var main = null
var t := 0.0
var state := "fly"          # fly · active
var life := 0.0
var resting := false
var body: Spatial
var light: OmniLight = null
var parts: Array = []
var tick := 0.0
var radius := 5.0
var active_block := false
var pieces: Array = []      # nós extras que somem no fim (gelo, marca de queimado)
var _ice_t := 0.0


# ------------------------------------------------------------------ utilidades estáticas

static func soft_tex() -> Texture:
    if Engine.has_meta("gren_soft"):
        return Engine.get_meta("gren_soft")
    var img := Image.new()
    img.create(64, 64, false, Image.FORMAT_RGBA8)
    img.lock()
    for y in range(64):
        for x in range(64):
            var d: float = Vector2(x - 31.5, y - 31.5).length() / 31.5
            var a: float = clamp(1.0 - d, 0.0, 1.0)
            a = a * a * (3.0 - 2.0 * a)
            img.set_pixel(x, y, Color(1, 1, 1, a))
    img.unlock()
    var tx := ImageTexture.new()
    tx.create_from_image(img, Texture.FLAG_FILTER | Texture.FLAG_MIPMAPS)
    Engine.set_meta("gren_soft", tx)
    return tx


# velocidade inicial para a granada cair em "to" (arco); se estiver longe demais, lança a 45°
static func aim_velocity(from: Vector3, to: Vector3, speed: float) -> Vector3:
    var dv: Vector3 = to - from
    var flat := Vector3(dv.x, 0.0, dv.z)
    var d: float = max(flat.length(), 0.01)
    var dy: float = dv.y
    var v2: float = speed * speed
    var disc: float = v2 * v2 - GRAV * (GRAV * d * d + 2.0 * dy * v2)
    var ang: float = PI * 0.25
    if disc >= 0.0:
        ang = atan((v2 - sqrt(disc)) / (GRAV * d))
    var dir: Vector3 = flat / d
    return dir * cos(ang) * speed + Vector3(0, sin(ang) * speed, 0)


# caminho previsto até o primeiro impacto: [pontos, ponto_final]
static func trajectory(space: PhysicsDirectSpaceState, from: Vector3, v0: Vector3, ex: Array) -> Array:
    var pts := []
    var p: Vector3 = from
    var v: Vector3 = v0
    pts.append(p)
    var dt: float = 0.045
    for i in range(70):
        v.y -= GRAV * dt
        var nx: Vector3 = p + v * dt
        var hit: Dictionary = space.intersect_ray(p, nx, ex)
        if not hit.empty():
            pts.append(hit["position"])
            return pts
        p = nx
        pts.append(p)
        if p.y < -3.0:
            break
    return pts


static func smoke_blocks(tree: SceneTree, a: Vector3, b: Vector3) -> bool:
    for n in tree.get_nodes_in_group("smoke"):
        if not is_instance_valid(n) or not n.active_block:
            continue
        var c: Vector3 = n.translation + Vector3(0, 1.6, 0)
        var r: float = n.radius * 0.8
        var ab: Vector3 = b - a
        var l2: float = max(ab.length_squared(), 0.0001)
        var u: float = clamp((c - a).dot(ab) / l2, 0.0, 1.0)
        if (a + ab * u).distance_to(c) < r:
            return true
    return false


static func spawn(main_node: Node, gtype: String, origin: Vector3, v0: Vector3, by) -> void:
    var g = load("res://grenade.gd").new()
    g.type = gtype
    g.vel = v0
    g.thrower = by
    g.main = main_node
    g.translation = origin
    main_node.add_child(g)


static func model(gtype: String) -> Spatial:
    var root := Spatial.new()
    var col: Color = COLORS[gtype]
    var m := SpatialMaterial.new()
    m.albedo_color = col
    m.flags_vertex_lighting = true
    m.roughness = 0.6
    var dark := SpatialMaterial.new()
    dark.albedo_color = Color(0.12, 0.12, 0.13)
    dark.flags_vertex_lighting = true
    var metal := SpatialMaterial.new()
    metal.albedo_color = Color(0.75, 0.75, 0.78)
    metal.flags_vertex_lighting = true
    var mi := MeshInstance.new()
    match gtype:
        "frag":
            var sm := SphereMesh.new()
            sm.radius = 0.055
            sm.height = 0.11
            sm.radial_segments = 8
            sm.rings = 5
            mi.mesh = sm
        "fire":
            var cm := CylinderMesh.new()
            cm.top_radius = 0.045
            cm.bottom_radius = 0.045
            cm.height = 0.16
            cm.radial_segments = 8
            mi.mesh = cm
        "ice":
            var sm2 := SphereMesh.new()
            sm2.radius = 0.055
            sm2.height = 0.11
            sm2.radial_segments = 6
            sm2.rings = 3
            mi.mesh = sm2
        _:
            var cm2 := CylinderMesh.new()
            cm2.top_radius = 0.04
            cm2.bottom_radius = 0.04
            cm2.height = 0.15
            cm2.radial_segments = 8
            mi.mesh = cm2
    mi.material_override = m
    mi.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
    root.add_child(mi)
    var cap := MeshInstance.new()
    var cc := CylinderMesh.new()
    cc.top_radius = 0.022
    cc.bottom_radius = 0.026
    cc.height = 0.05
    cc.radial_segments = 6
    cap.mesh = cc
    cap.material_override = dark if gtype != "fire" else metal
    cap.translation = Vector3(0, 0.08 if gtype != "fire" else 0.1, 0)
    cap.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
    root.add_child(cap)
    var lever := MeshInstance.new()
    var bm := CubeMesh.new()
    bm.size = Vector3(0.012, 0.07, 0.02)
    lever.mesh = bm
    lever.material_override = metal
    lever.translation = Vector3(0.03, 0.06, 0)
    lever.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
    root.add_child(lever)
    root.scale = Vector3(1.6, 1.6, 1.6)
    return root


# ------------------------------------------------------------------ voo

func _ready() -> void:
    body = model(type)
    add_child(body)
    if main != null:
        main.snd("gren_pin", translation, -8.0)
    rotation = Vector3(rand_range(0, TAU), rand_range(0, TAU), 0)


func _physics_process(delta: float) -> void:
    t += delta
    if state == "fly":
        _fly(delta)
    else:
        _active(delta)


func _fly(delta: float) -> void:
    if t >= float(FUSE[type]):
        _detonate(translation)
        return
    if resting:
        return
    vel.y -= GRAV * delta
    var from: Vector3 = translation
    var to: Vector3 = from + vel * delta
    var ex := []
    if thrower != null and is_instance_valid(thrower) and thrower is CollisionObject:
        ex.append(thrower)
    var hit: Dictionary = get_world().direct_space_state.intersect_ray(from, to, ex)
    if hit.empty():
        translation = to
    else:
        var n: Vector3 = hit["normal"]
        var pos: Vector3 = hit["position"] + n * 0.07
        if type == "fire":
            _detonate(pos)
            return
        var spd: float = vel.length()
        var vn: Vector3 = n * vel.dot(n)
        var vt: Vector3 = vel - vn
        vel = -vn * 0.38 + vt * 0.72
        translation = pos
        if spd > 3.0 and main != null:
            main.snd("gren_bounce", pos, -4.0, rand_range(0.9, 1.1))
        if vel.length() < 1.8 and n.y > 0.55:
            vel = Vector3.ZERO
            resting = true
    if not resting:
        rotate_x(vel.length() * delta * 0.7)
        rotate_z(vel.length() * delta * 0.4)


# ------------------------------------------------------------------ alvos

func _targets() -> Array:
    var out := []
    if main == null:
        return out
    var pl = main.player
    if pl != null and pl.alive and (pl.mode == "ground" or pl.mode == "drive"):
        out.append(pl)
    for b in main.bots:
        if is_instance_valid(b) and b.alive and b.phase == "ground":
            out.append(b)
    return out


func _chest(tg) -> Vector3:
    return tg.global_transform.origin + Vector3(0, 1.0, 0)


# 1.0 = visão livre; menos se tem parede no meio
func _clear(p: Vector3, tg) -> float:
    var hit: Dictionary = get_world().direct_space_state.intersect_ray(p + Vector3(0, 0.3, 0), _chest(tg), [tg])
    return 1.0 if hit.empty() else 0.35


func _hurt(tg, amount: float) -> void:
    var by = thrower if (thrower != null and is_instance_valid(thrower)) else null
    tg.take_damage(amount, by)


# ------------------------------------------------------------------ partículas

func _emitter(pos: Vector3, count: int, life_s: float, size: float, col_from: Color, col_to: Color, additive: bool, one_shot: bool, vmin: float, vmax: float, grav: Vector3, shape_r: float) -> CPUParticles:
    var p := CPUParticles.new()
    p.amount = count
    p.lifetime = life_s
    p.one_shot = one_shot
    p.explosiveness = 0.95 if one_shot else 0.0
    p.local_coords = false
    p.emission_shape = CPUParticles.EMISSION_SHAPE_SPHERE
    p.emission_sphere_radius = max(shape_r, 0.01)
    p.direction = Vector3(0, 1, 0)
    p.spread = 180.0
    p.initial_velocity = vmax
    p.initial_velocity_random = 1.0 - clamp(vmin / max(vmax, 0.01), 0.0, 1.0)
    p.gravity = grav
    p.damping = 2.0 if one_shot else 0.0
    p.scale_amount = size
    p.scale_amount_random = 0.4
    p.angle = 360.0
    p.angle_random = 1.0
    var g := Gradient.new()
    g.colors = PoolColorArray([Color(col_from.r, col_from.g, col_from.b, 0.0), col_from, col_to, Color(col_to.r, col_to.g, col_to.b, 0.0)])
    g.offsets = PoolRealArray([0.0, 0.12, 0.6, 1.0])
    p.color_ramp = g
    var qm := QuadMesh.new()
    qm.size = Vector2(1, 1)
    var mt := SpatialMaterial.new()
    mt.flags_unshaded = true
    mt.flags_transparent = true
    mt.vertex_color_use_as_albedo = true
    mt.params_billboard_mode = SpatialMaterial.BILLBOARD_PARTICLES
    mt.params_use_alpha_scissor = false
    mt.albedo_texture = soft_tex()
    mt.params_blend_mode = SpatialMaterial.BLEND_MODE_ADD if additive else SpatialMaterial.BLEND_MODE_MIX
    mt.params_depth_draw_mode = SpatialMaterial.DEPTH_DRAW_ALPHA_OPAQUE_PREPASS if false else SpatialMaterial.DEPTH_DRAW_DISABLED
    mt.particles_anim_h_frames = 1
    qm.material = mt
    p.mesh = qm
    p.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
    main.add_child(p)
    p.translation = pos
    p.emitting = true
    if one_shot:
        main.get_tree().create_timer(life_s + 0.5).connect("timeout", p, "queue_free")
    else:
        parts.append(p)
    return p


func _flash_light(pos: Vector3, col: Color, energy: float, rng_m: float) -> void:
    light = OmniLight.new()
    light.light_color = col
    light.light_energy = energy
    light.omni_range = rng_m
    light.shadow_enabled = false
    main.add_child(light)
    light.translation = pos + Vector3(0, 0.8, 0)


func _scorch(pos: Vector3, r: float, col: Color, secs: float) -> void:
    var mi := MeshInstance.new()
    var cm := CylinderMesh.new()
    cm.top_radius = r
    cm.bottom_radius = r
    cm.height = 0.02
    cm.radial_segments = 14
    cm.rings = 1
    mi.mesh = cm
    var mt := SpatialMaterial.new()
    mt.flags_unshaded = true
    mt.flags_transparent = true
    mt.albedo_color = col
    mt.albedo_texture = soft_tex()
    mi.material_override = mt
    mi.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
    main.add_child(mi)
    mi.translation = pos + Vector3(0, 0.03, 0)
    pieces.append(mi)


func _shake_player(pos: Vector3, strength: float) -> void:
    var pl = main.player
    if pl != null and pl.alive:
        var d: float = pl.global_transform.origin.distance_to(pos)
        pl.shake = max(pl.shake, clamp(strength * (1.0 - d / 28.0), 0.0, 1.2))


# ------------------------------------------------------------------ detonar

func _detonate(pos: Vector3) -> void:
    state = "active"
    t = 0.0
    translation = pos
    body.visible = false
    match type:
        "frag":
            _boom(pos)
        "fire":
            _ignite(pos)
        "ice":
            _freeze(pos)
        "smoke":
            _smoke(pos)
        _:
            _flash(pos)


func _boom(pos: Vector3) -> void:
    life = 0.5
    main.snd("gren_boom", pos, 6.0, rand_range(0.92, 1.05))
    _flash_light(pos, Color(1.0, 0.7, 0.35), 7.0, 18.0)
    _emitter(pos + Vector3(0, 0.4, 0), 26, 0.6, 3.2, Color(1.0, 0.85, 0.4), Color(1.0, 0.35, 0.05), true, true, 2.0, 7.5, Vector3(0, 1.5, 0), 0.4)
    _emitter(pos + Vector3(0, 0.6, 0), 16, 2.4, 4.4, Color(0.25, 0.23, 0.22), Color(0.4, 0.4, 0.42), false, true, 1.5, 4.0, Vector3(0, 1.6, 0), 0.7)
    _emitter(pos + Vector3(0, 0.3, 0), 36, 0.9, 0.22, Color(1.0, 0.95, 0.6), Color(1.0, 0.5, 0.1), true, true, 7.0, 16.0, Vector3(0, -12, 0), 0.2)
    _emitter(pos + Vector3(0, 0.1, 0), 14, 1.4, 3.0, Color(0.55, 0.5, 0.42), Color(0.5, 0.47, 0.4), false, true, 3.0, 8.0, Vector3(0, 0.2, 0), 0.5)
    _scorch(pos, 2.4, Color(0.0, 0.0, 0.0, 0.55), 25.0)
    _shake_player(pos, 1.4)
    main.alert(pos, thrower)
    for tg in _targets():
        var d: float = _chest(tg).distance_to(pos)
        if d < 8.0:
            var f: float = pow(1.0 - d / 8.0, 1.15)
            _hurt(tg, 140.0 * f * _clear(pos, tg))


func _ignite(pos: Vector3) -> void:
    life = 7.5
    radius = 4.0
    main.snd("gren_fire", pos, 4.0)
    main.alert(pos, thrower)
    _flash_light(pos, Color(1.0, 0.55, 0.2), 3.0, 11.0)
    var fire := _emitter(pos, 60, 0.9, 2.4, Color(1.0, 0.9, 0.35), Color(1.0, 0.25, 0.03), true, false, 0.3, 1.0, Vector3(0, 3.0, 0), 2.6)
    fire.emission_shape = CPUParticles.EMISSION_SHAPE_BOX
    fire.emission_box_extents = Vector3(2.6, 0.05, 2.6)
    fire.direction = Vector3(0, 1, 0)
    fire.spread = 12.0
    fire.initial_velocity = 1.2
    var smoke := _emitter(pos + Vector3(0, 0.6, 0), 14, 3.0, 3.2, Color(0.1, 0.1, 0.1), Color(0.25, 0.25, 0.27), false, false, 0.4, 1.4, Vector3(0, 1.2, 0), 2.0)
    smoke.direction = Vector3(0, 1, 0)
    smoke.spread = 25.0
    _scorch(pos, 4.2, Color(0.9, 0.35, 0.05, 0.35), 8.0)
    _scorch(pos, 3.3, Color(0.05, 0.03, 0.02, 0.5), 8.0)
    _shake_player(pos, 0.5)


func _freeze(pos: Vector3) -> void:
    life = 6.0
    radius = 6.5
    main.snd("gren_ice", pos, 3.0)
    main.alert(pos, thrower)
    _flash_light(pos, Color(0.5, 0.85, 1.0), 4.0, 14.0)
    _emitter(pos + Vector3(0, 0.5, 0), 40, 1.3, 0.35, Color(0.8, 0.97, 1.0), Color(0.4, 0.8, 1.0), true, true, 3.0, 9.0, Vector3(0, -5, 0), 0.4)
    _emitter(pos + Vector3(0, 0.4, 0), 20, 2.2, 3.4, Color(0.75, 0.92, 1.0), Color(0.85, 0.95, 1.0), false, true, 1.0, 4.5, Vector3(0, 0.4, 0), 1.0)
    _scorch(pos, 6.4, Color(0.65, 0.88, 1.0, 0.42), 6.0)
    var ice_m := SpatialMaterial.new()
    ice_m.albedo_color = Color(0.7, 0.92, 1.0, 0.85)
    ice_m.flags_transparent = true
    ice_m.flags_unshaded = true
    ice_m.emission_enabled = true
    ice_m.emission = Color(0.3, 0.6, 0.8)
    for i in range(16):
        var sp := MeshInstance.new()
        var cm := CylinderMesh.new()
        var h: float = rand_range(0.6, 1.9)
        cm.top_radius = 0.0
        cm.bottom_radius = rand_range(0.12, 0.3)
        cm.height = h
        cm.radial_segments = 5
        cm.rings = 1
        sp.mesh = cm
        sp.material_override = ice_m
        sp.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
        main.add_child(sp)
        var a: float = rand_range(0.0, TAU)
        var r: float = rand_range(0.8, 5.2)
        sp.translation = pos + Vector3(cos(a) * r, h * 0.5 - 0.05, sin(a) * r)
        sp.rotation = Vector3(rand_range(-0.25, 0.25), 0, rand_range(-0.25, 0.25))
        sp.scale = Vector3(0.01, 0.01, 0.01)
        sp.set_meta("h", h)
        pieces.append(sp)
    _shake_player(pos, 0.5)
    for tg in _targets():
        var d: float = _chest(tg).distance_to(pos)
        if d < 6.5:
            var f: float = (1.0 - d / 6.5) * _clear(pos, tg)
            _hurt(tg, 12.0 * f)
            if f > 0.05:
                tg.apply_status("slow", 2.5 + 3.0 * f)


func _smoke(pos: Vector3) -> void:
    life = 17.0
    radius = 6.0
    active_block = true
    add_to_group("smoke")
    main.snd("gren_smoke", pos, 2.0)
    var sm := _emitter(pos + Vector3(0, 1.4, 0), 46, 12.0, 6.5, Color(0.86, 0.87, 0.9), Color(0.7, 0.72, 0.76), false, false, 0.5, 1.6, Vector3(0, 0.05, 0), 3.0)
    sm.preprocess = 3.0
    sm.damping = 0.4
    sm.explosiveness = 0.0
    var low := _emitter(pos + Vector3(0, 0.7, 0), 20, 10.0, 5.5, Color(0.8, 0.82, 0.85), Color(0.68, 0.7, 0.74), false, false, 0.3, 1.0, Vector3(0, 0.0, 0), 3.4)
    low.preprocess = 3.0
    main.alert(pos, thrower)


func _flash(pos: Vector3) -> void:
    life = 0.6
    main.snd("gren_flash", pos, 8.0)
    main.alert(pos, thrower)
    _flash_light(pos, Color(1.0, 1.0, 0.95), 16.0, 30.0)
    _emitter(pos + Vector3(0, 0.6, 0), 10, 0.45, 7.0, Color(1.0, 1.0, 1.0), Color(1.0, 0.95, 0.6), true, true, 0.5, 2.0, Vector3.ZERO, 0.2)
    _emitter(pos + Vector3(0, 0.4, 0), 24, 0.7, 0.2, Color(1.0, 1.0, 0.9), Color(1.0, 0.8, 0.3), true, true, 8.0, 18.0, Vector3(0, -8, 0), 0.2)
    for tg in _targets():
        var d: float = _chest(tg).distance_to(pos)
        if d > 26.0:
            continue
        var look: float = 1.0
        var to_g: Vector3 = (pos - tg.global_transform.origin)
        to_g.y = 0.0
        if tg == main.player:
            var fwd: Vector3 = -main.player.cam.global_transform.basis.z
            fwd.y = 0.0
            look = clamp(0.35 + 0.65 * fwd.normalized().dot(to_g.normalized()) * 0.5 + 0.325, 0.2, 1.0) if to_g.length() > 0.05 else 1.0
        else:
            var fb: Vector3 = -tg.global_transform.basis.z
            fb.y = 0.0
            look = clamp(0.5 + 0.5 * fb.normalized().dot(to_g.normalized()), 0.25, 1.0) if to_g.length() > 0.05 else 1.0
        var vis: float = 1.0
        var hit: Dictionary = get_world().direct_space_state.intersect_ray(pos + Vector3(0, 0.3, 0), tg.global_transform.origin + Vector3(0, 1.5, 0), [tg])
        if not hit.empty():
            vis = 0.0
        var k: float = (1.0 - d / 26.0) * look * vis
        if k > 0.04:
            tg.apply_status("blind", 0.8 + 4.2 * k)
        if tg == main.player and k > 0.04:
            main.snd("gren_ring", null, -6.0 + 6.0 * k)


# ------------------------------------------------------------------ depois da explosão

func _active(delta: float) -> void:
    if light != null and is_instance_valid(light):
        if type == "fire":
            light.light_energy = 2.4 + sin(t * 23.0) * 0.6 + sin(t * 37.0) * 0.5
            if t > life - 1.0:
                light.light_energy *= max(life - t, 0.0)
        else:
            light.light_energy = max(light.light_energy - delta * (24.0 if type == "flash" else 14.0), 0.0)
    match type:
        "fire":
            tick -= delta
            if tick <= 0.0 and t < life - 0.5:
                tick = 0.4
                for tg in _targets():
                    var o: Vector3 = tg.global_transform.origin
                    var dx: float = Vector2(o.x - translation.x, o.z - translation.z).length()
                    if dx < radius and abs(o.y - translation.y) < 2.6:
                        _hurt(tg, 6.5)
                        if tg != main.player:
                            tg.danger_pos = translation
                            tg.danger_t = 4.0
            if fmod(t, 3.0) < delta:
                main.snd("gren_crackle", translation, -2.0)
            if t > life - 1.2:
                for p in parts:
                    if is_instance_valid(p):
                        p.emitting = false
        "ice":
            for sp in pieces:
                if is_instance_valid(sp) and sp.has_meta("h"):
                    var grow: float = clamp(t / 0.25, 0.0, 1.0)
                    var shrink: float = clamp((life - t) / 1.2, 0.0, 1.0)
                    var s: float = grow * shrink
                    sp.scale = Vector3(max(s, 0.01), max(s, 0.01), max(s, 0.01))
        "smoke":
            if t > 12.0:
                for p in parts:
                    if is_instance_valid(p):
                        p.emitting = false
            if t > life - 4.0:
                active_block = false
    # discos no chão somem aos poucos
    for mi in pieces:
        if is_instance_valid(mi) and not mi.has_meta("h"):
            var mt = mi.material_override
            if mt != null and t > life - 1.5:
                mt.albedo_color.a = max(mt.albedo_color.a - delta * 0.4, 0.0)
    if t >= life:
        _finish()


func _finish() -> void:
    for p in parts:
        if is_instance_valid(p):
            p.queue_free()
    for n in pieces:
        if is_instance_valid(n):
            n.queue_free()
    if light != null and is_instance_valid(light):
        light.queue_free()
    queue_free()
