extends KinematicBody
const Juice = preload("res://juice.gd")
# Inimigo com IA simples: vagueia, foge da zona e ataca o jogador.

signal bot_died(killer)

const FX = preload("res://fx.gd")
const CharacterScript = preload("res://character.gd")
const Weapons = preload("res://weapons.gd")
const MapData = preload("res://map_data.gd")

# Mesmos ajustes do jogador (veja player.gd)
const MODEL_HEIGHT := 1.75
const MODEL_YAW := 180.0
const OUTLINE_WIDTH := 0.02
const GUN_POS_MODEL := Vector3(-0.06, 1.23, -0.30)

const MOVE_SPEED := 4.5
const GRAVITY := 22.0
const SIGHT_RANGE := 55.0
const BOT_DAMAGE := 10.0
const MAX_HEALTH := 80.0

var health := 80.0
var alive := true
var target = null   # o jogador (definido pelo main)
var zone = null     # a zona (definida pelo main)
var main = null
var char_path := ""      # modelo escolhido pelo main (vazio = padrão)

var velocity := Vector3.ZERO
var flash_t := 0.0

# IA
var state := "roam"          # roam · loot · fight · chase · zone · investigate
var enemy = null
var enemy_visible := false
var last_seen := Vector3.ZERO
var lose_t := 0.0
var goal := Vector3.ZERO
var goal_t := 0.0
var think_t := 0.0
var strafe := 1.0
var strafe_t := 0.0
var burst_left := 0
var react_t := 0.0
var fire_cd := 1.0
var avoid_dir := Vector3.ZERO
var avoid_t := 0.0
var avoid_hold := 0.0
var loot_item = null
var loot_t := 0.0
var loot_block := 0.0
var inv_pos := Vector3.ZERO
var inv_t := 0.0
var retreat_goal := Vector3.ZERO
var retreat_t := 0.0
var stuck_t := 0.0

var wid := "rifle"
var wdata := {}
var armed := false           # todos começam sem arma e procuram uma no mapa
var phase := "ground"        # plane (no avião) · fall · chute · ground
var jump_t := 5.0
var land_target := Vector3.ZERO
var canopy = null
var air_t := 0.0
var skip_acc := 0.0
var frame_n := 0
var bad_items: Array = []
var chr = null
var visual
var mat
var shape_node
var base_color := Color(0.9, 0.3, 0.3)


func _ready() -> void:
    pause_mode = Node.PAUSE_MODE_STOP

    var palette := [
        Color(0.9, 0.3, 0.3), Color(0.9, 0.6, 0.2), Color(0.8, 0.3, 0.8),
        Color(0.25, 0.8, 0.8), Color(0.9, 0.9, 0.3), Color(0.6, 0.4, 0.9)
    ]
    base_color = palette[randi() % palette.size()]

    shape_node = CollisionShape.new()
    var cyl := CapsuleShape.new()
    cyl.radius = 0.4
    cyl.height = 1.0
    shape_node.shape = cyl
    shape_node.rotation_degrees = Vector3(90, 0, 0)
    shape_node.translation = Vector3(0, 0.9, 0)
    add_child(shape_node)

    visual = Spatial.new()
    add_child(visual)

    mat = FX.make_mat(base_color)

    # Modelo 3D anime (res://bot.glb). Se não existir, usa o boneco simples colorido.
    chr = CharacterScript.new()
    visual.add_child(chr)
    var model_path: String = char_path
    var custom: bool = model_path != "" and ResourceLoader.exists(model_path)
    if not custom:
        model_path = "res://bot.glb"
        if not ResourceLoader.exists(model_path):
            model_path = "res://player.glb"   # sem bot.glb, os bots usam o mesmo modelo (com cor diferente)
    if chr.setup(model_path, MODEL_HEIGHT, MODEL_YAW, OUTLINE_WIDTH):
        if not custom:
            chr.set_tint(base_color)
    else:
        chr.queue_free()
        chr = null

        var body := MeshInstance.new()
        var cm := CylinderMesh.new()
        cm.top_radius = 0.35
        cm.bottom_radius = 0.4
        cm.height = 1.4
        cm.radial_segments = 8
        cm.rings = 1
        body.mesh = cm
        body.translation = Vector3(0, 0.7, 0)
        body.material_override = mat
        visual.add_child(body)

        var head := MeshInstance.new()
        var sm := SphereMesh.new()
        sm.radius = 0.25
        sm.height = 0.5
        sm.radial_segments = 8
        sm.rings = 4
        head.mesh = sm
        head.translation = Vector3(0, 1.6, 0)
        head.material_override = mat
        visual.add_child(head)

    wid = "rifle"
    wdata = Weapons.get_data(wid)
    armed = false

    fire_cd = rand_range(0.5, 2.0)


func _flat(v: Vector3) -> Vector3:
    return Vector3(v.x, 0.0, v.z)


func _brain():
    if main != null:
        return main.brain
    return null


func _skill() -> float:
    var b = _brain()
    if b == null:
        return 0.4
    return b.skill()


func hear(pos: Vector3) -> void:
    if not alive or enemy_visible:
        return
    if _flat(pos - global_transform.origin).length() < 75.0 and randf() < 0.6:
        inv_pos = pos
        inv_t = 8.0


func _candidates() -> Array:
    var out: Array = []
    if target != null and target.alive and not target.in_air:
        out.append(target)
    for b in main.bots:
        if b != self and is_instance_valid(b) and b.alive and b.phase == "ground":
            out.append(b)
    return out


func _los(c) -> bool:
    var o: Vector3 = global_transform.origin + Vector3(0, 1.4, 0)
    var t: Vector3 = c.global_transform.origin + Vector3(0, 1.2, 0)
    var hit: Dictionary = get_world().direct_space_state.intersect_ray(o, t, [self])
    if hit.empty() or hit["collider"] == c:
        return true
    var veh = c.get("vehicle")   # jogador dentro de um carro: o carro conta como o jogador
    return veh != null and hit["collider"] == veh


func _find_health() -> Dictionary:
    var best: Dictionary = {}
    var bd: float = 60.0
    var pos: Vector3 = global_transform.origin
    for p in main.pickups:
        if p["kind"] == "health":
            var d: float = _flat(p["node"].translation - pos).length()
            if d < bd:
                bd = d
                best = p
    return best


func _find_weapon() -> Dictionary:
    var best: Dictionary = {}
    var bd: float = 170.0
    var pos: Vector3 = global_transform.origin
    for p in main.pickups:
        if p["kind"] == "weapon" and not bad_items.has(p):
            var d: float = _flat(p["node"].translation - pos).length()
            if d < bd:
                bd = d
                best = p
    return best


func equip(id: String) -> void:
    wid = id
    wdata = Weapons.get_data(id)
    armed = true
    if chr != null:
        chr.equip_weapon(id, true)
        if chr.rig != null and not chr.rig.is_connected("sound", self, "_on_rig_sound"):
            chr.rig.connect("sound", self, "_on_rig_sound")


# ---- avião e paraquedas ----
func start_in_plane(t: float) -> void:
    phase = "plane"
    jump_t = t
    visible = false
    shape_node.set_deferred("disabled", true)
    set_physics_process(true)


func _jump_out() -> void:
    var pl = main.plane
    if pl == null or not is_instance_valid(pl):
        pl = null
    var p0: Vector3 = Vector3(0, 250, 0)
    var dir: Vector3 = main.plane_dir
    if pl != null:
        p0 = pl.translation + Vector3(rand_range(-2.5, 2.5), -4.0, rand_range(-2.5, 2.5))
    translation = p0
    velocity = Vector3(dir.x, 0, dir.z) * main.PLANE_SPEED * 0.6
    phase = "fall"
    air_t = 0.0
    visible = true
    shape_node.set_deferred("disabled", false)
    if chr != null:
        chr.rotation_degrees = Vector3(-80, 0, 0)
        chr.play("idle")
    # destino: um ponto de saque perto de onde caiu
    land_target = main.pick_landing(p0)


func _air(delta: float) -> void:
    if phase == "plane":
        if main.flight_t >= jump_t:
            _jump_out()
        return
    air_t += delta
    var pos: Vector3 = global_transform.origin
    var to: Vector3 = _flat(land_target - pos)
    var dist: float = to.length()
    var dir: Vector3 = to.normalized()
    if phase == "fall":
        velocity.y = max(velocity.y - 20.0 * delta, -42.0)
        var hs: float = clamp(dist * 0.9, 0.0, 26.0)
        velocity.x = lerp(velocity.x, dir.x * hs, min(2.0 * delta, 1.0))
        velocity.z = lerp(velocity.z, dir.z * hs, min(2.0 * delta, 1.0))
        var gy: float = 0.5
        if main.chao != null:
            gy = main.chao.GROUND_Y
        if pos.y - gy < 55.0 and air_t > 0.8:
            phase = "chute"
            canopy = FX.canopy(Color.from_hsv(randf(), 0.75, 0.95))
            add_child(canopy)
            FX.pop(canopy)
            if chr != null:
                chr.rotation_degrees = Vector3.ZERO
    else:
        velocity.y = lerp(velocity.y, -7.0, min(3.0 * delta, 1.0))
        var hs2: float = clamp(dist * 0.8, 0.0, 12.0)
        velocity.x = lerp(velocity.x, dir.x * hs2, min(3.0 * delta, 1.0))
        velocity.z = lerp(velocity.z, dir.z * hs2, min(3.0 * delta, 1.0))
        var sw: float = sin(air_t * 1.5 + float(get_instance_id() % 7)) * 0.07
        if chr != null:
            chr.rotation = Vector3(0.0, 0.0, sw)
        if canopy != null:
            canopy.rotation = Vector3(0.0, 0.0, sw * 0.6)
    # vira para onde vai
    if dist > 1.0:
        rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), min(3.0 * delta, 1.0))
    velocity = move_and_slide(velocity, Vector3.UP)
    if is_on_floor() and air_t > 0.5:
        _land_now()


func _land_now() -> void:
    phase = "ground"
    velocity = Vector3.ZERO
    if canopy != null:
        canopy.queue_free()
        canopy = null
    if chr != null:
        chr.rotation = Vector3.ZERO
        chr.lock = 0.0
        chr.current = ""
        chr.land_squash(0.8)
    Juice.landing(get_tree().current_scene, global_transform.origin, 0.7)
    think_t = 0.0
    goal_t = 0.0
    state = "roam"


func _find_cover(from_enemy: Vector3) -> Vector3:
    # Procura um prédio/caixa grande por perto e vai para o lado oposto ao inimigo
    var pos: Vector3 = global_transform.origin
    var best := Vector3.ZERO
    var bd: float = 24.0
    for c in main.cover_points:
        var d: float = _flat(Vector3(c[0], 0, c[1]) - pos).length()
        if d < bd:
            var away: Vector3 = _flat(Vector3(c[0], 0, c[1]) - from_enemy).normalized()
            var spot: Vector3 = Vector3(c[0], 0, c[1]) + away * (c[2] + 1.6)
            bd = d
            best = spot
    return best


func _pick_goal() -> void:
    var c := Vector3.ZERO
    var r: float = 110.0
    if zone != null:
        c = zone.center
        r = zone.radius
    var p := Vector3.ZERO
    if randf() < 0.55:
        var reg = MapData.REGIONS[randi() % MapData.REGIONS.size()]
        p = Vector3(reg[1] + rand_range(-14.0, 14.0), 0.0, reg[2] + rand_range(-14.0, 14.0))
    else:
        var a: float = randf() * TAU
        var rr: float = sqrt(randf()) * r * 0.8
        p = c + Vector3(cos(a) * rr, 0.0, sin(a) * rr)
    var dc: Vector3 = _flat(p - c)
    if dc.length() > r * 0.85:
        p = c + dc.normalized() * r * 0.6
    var hit: Dictionary = get_world().direct_space_state.intersect_ray(Vector3(p.x, 120, p.z), Vector3(p.x, -5, p.z))
    if hit.empty() or hit["position"].y < 0.6:
        var reg2 = MapData.REGIONS[randi() % MapData.REGIONS.size()]
        p = Vector3(reg2[1], 0.0, reg2[2])
    goal = p
    goal_t = rand_range(12.0, 25.0)


# Decide o que fazer (roda ~4x por segundo, para ser leve)
func _think() -> void:
    var pos: Vector3 = global_transform.origin
    var best = null
    var bd: float = SIGHT_RANGE
    for c in (_candidates() if armed else []):
        var d: float = _flat(c.global_transform.origin - pos).length()
        if d < bd and _los(c):
            best = c
            bd = d
    if best != null:
        if best != enemy:
            react_t = 0.25 + (1.0 - _skill()) * 0.5
            burst_left = 0
        enemy = best
        enemy_visible = true
        last_seen = best.global_transform.origin
        lose_t = 6.0
        state = "fight"
    else:
        enemy_visible = false
        if state == "fight":
            state = "chase"

    var outside: bool = zone != null and zone.active and zone.is_outside(pos)
    if outside:
        state = "zone"
        goal = zone.center
        return
    if state == "zone":
        state = "roam"
        goal_t = 0.0

    if state == "fight":
        # Vida baixa: recua para uma cobertura (e depois procura cura)
        if health < MAX_HEALTH * 0.4:
            retreat_t -= 0.3
            if retreat_t <= 0.0:
                retreat_goal = _find_cover(last_seen)
                retreat_t = 3.0
        else:
            retreat_goal = Vector3.ZERO
        return

    retreat_goal = Vector3.ZERO
    if state == "chase":
        lose_t -= 0.3
        goal = last_seen
        if lose_t <= 0.0 or _flat(goal - pos).length() < 3.0:
            state = "roam"
            goal_t = 0.0
        return

    loot_block -= 0.3
    if not armed:
        if loot_item == null or not main.pickups.has(loot_item):
            loot_item = _find_weapon()
            if loot_item.empty():
                loot_item = null
            loot_t = 0.0
        if loot_item != null:
            state = "loot"
            loot_t += 0.3
            goal = loot_item["node"].translation
            if loot_t > 30.0:
                bad_items.append(loot_item)
                loot_item = null
                loot_t = 0.0
                state = "roam"
                return
            if _flat(goal - pos).length() < 1.8:
                var wi: String = str(loot_item["wid"])
                if main.take_pickup(loot_item):
                    equip(wi)
                loot_item = null
                loot_t = 0.0
                state = "roam"
            return
        # nenhuma arma perto: vai para uma casa/construção procurar
        state = "roam"
        goal_t -= 0.3
        if goal_t <= 0.0 or _flat(goal - pos).length() < 3.0 or goal == Vector3.ZERO:
            if main.loot_spots.size() > 0:
                goal = main.loot_spots[randi() % main.loot_spots.size()]
                goal_t = rand_range(15.0, 25.0)
            else:
                _pick_goal()
        return

    if health < MAX_HEALTH * 0.6 and loot_block <= 0.0:
        if loot_item == null or not main.pickups.has(loot_item):
            loot_item = _find_health()
            if loot_item.empty():
                loot_item = null
        if loot_item != null:
            state = "loot"
            loot_t += 0.3
            if loot_t > 20.0:
                # não consegue chegar nesse item: desiste por um tempo
                loot_item = null
                loot_t = 0.0
                loot_block = 40.0
                state = "roam"
                return
            goal = loot_item["node"].translation
            if _flat(goal - pos).length() < 1.8:
                if main.take_pickup(loot_item):
                    health = min(health + 40.0, MAX_HEALTH)
                loot_item = null
                loot_t = 0.0
                state = "roam"
            return

    if inv_t > 0.0:
        inv_t -= 0.3
        state = "investigate"
        goal = inv_pos
        if _flat(goal - pos).length() < 5.0:
            inv_t = 0.0
        return

    state = "roam"
    goal_t -= 0.3
    if goal_t <= 0.0 or _flat(goal - pos).length() < 3.0 or goal == Vector3.ZERO:
        _pick_goal()


func _blocked(space, origin: Vector3, dir: Vector3) -> bool:
    return not space.intersect_ray(origin, origin + dir * 3.0, [self]).empty()


# Desvia de paredes e prédios com "antenas" (raios) na frente
func _avoid(dir: Vector3, delta: float) -> Vector3:
    if dir.length() < 0.1:
        return dir
    if is_on_wall() and stuck_t <= 0.0:
        stuck_t = 0.6
        var sgn: float = 1.0
        if randf() < 0.5:
            sgn = -1.0
        avoid_dir = dir.rotated(Vector3.UP, 1.3 * sgn)
        avoid_hold = 0.6
    if stuck_t > 0.0:
        stuck_t -= delta
    avoid_t -= delta
    avoid_hold -= delta
    if avoid_t <= 0.0:
        avoid_t = 0.12
        var space = get_world().direct_space_state
        var origin: Vector3 = global_transform.origin + Vector3(0, 1.0, 0)
        if _blocked(space, origin, dir):
            var chosen := Vector3.ZERO
            for ang in [0.7, -0.7, 1.4, -1.4, 2.2, -2.2]:
                var d2: Vector3 = dir.rotated(Vector3.UP, ang)
                if not _blocked(space, origin, d2):
                    chosen = d2
                    break
            if chosen == Vector3.ZERO:
                chosen = -dir
            avoid_dir = chosen
            avoid_hold = 0.5
        elif avoid_hold <= 0.0:
            avoid_dir = Vector3.ZERO
    if avoid_dir != Vector3.ZERO and avoid_hold > 0.0:
        return avoid_dir
    return dir


func _physics_process(delta: float) -> void:
    if not alive:
        return
    if main == null:
        main = get_tree().current_scene
        if main == null or not main.has_method("alert"):
            main = null
            return

    if phase != "ground":
        _air(delta)
        return

    # bots longe do jogador rodam a física pela metade (mais leve)
    var sk := 1.0
    if chr != null and chr.lod == 2 and state != "fight":
        skip_acc += delta
        frame_n += 1
        if frame_n % 2 != 0:
            return
        delta = skip_acc
        skip_acc = 0.0
        sk = 2.0

    if flash_t > 0.0:
        flash_t -= delta
        if flash_t <= 0.0:
            mat.albedo_color = base_color
            if chr != null:
                chr.set_flash(0.0)

    velocity.y -= GRAVITY * delta

    think_t -= delta
    if think_t <= 0.0:
        think_t = 0.3
        if chr != null and chr.lod == 2:
            think_t = 0.7
        _think()

    var pos: Vector3 = global_transform.origin
    var want := Vector3.ZERO
    var face := Vector3.ZERO
    var speed: float = MOVE_SPEED

    if state == "fight" and enemy != null and is_instance_valid(enemy) and enemy.alive:
        var to_e: Vector3 = _flat(enemy.global_transform.origin - pos)
        var d: float = to_e.length()
        var f: Vector3 = to_e.normalized()
        face = f
        if retreat_goal != Vector3.ZERO:
            want = _flat(retreat_goal - pos)
            if want.length() < 1.5:
                want = Vector3.ZERO
            want = want.normalized()
            speed = MOVE_SPEED * 1.15
        else:
            strafe_t -= delta
            if strafe_t <= 0.0:
                strafe = -strafe
                strafe_t = rand_range(0.7, 2.0)
            var pref: float = 15.0
            var b = _brain()
            if b != null:
                pref = b.pref_distance()
            pref *= float(wdata.get("bot_pref", 1.0))
            var adv: float = 0.0
            if d > pref + 5.0:
                adv = 1.0
            elif d < pref - 5.0:
                adv = -1.0
            want = (f.cross(Vector3.UP) * strafe * 0.9 + f * adv).normalized()
            speed = MOVE_SPEED * 0.9
        # atirar
        react_t -= delta
        fire_cd -= delta
        if enemy_visible and react_t <= 0.0 and fire_cd <= 0.0:
            if d < float(wdata["range"]) * 0.9:
                fire(d)
            burst_left -= 1
            if burst_left <= 0:
                burst_left = int(wdata["bot_burst"]) + randi() % 2
                fire_cd = rand_range(0.7, 1.4) * (1.35 - _skill() * 0.6) * float(wdata["bot_pause"])
            else:
                fire_cd = float(wdata["delay"]) * float(wdata["bot_rate"])
    else:
        var to_g: Vector3 = _flat(goal - pos)
        if to_g.length() > 2.0:
            want = to_g.normalized()
        face = want
        if state == "zone":
            speed = MOVE_SPEED * 1.25

    want = _avoid(want, delta)
    velocity.x = want.x * speed
    velocity.z = want.z * speed

    if face.length() > 0.01:
        var yaw: float = atan2(-face.x, -face.z)
        rotation.y = lerp_angle(rotation.y, yaw, 8.0 * delta)

    velocity.x *= sk
    velocity.z *= sk
    velocity = move_and_slide(velocity, Vector3.UP, true)
    velocity.x /= sk
    velocity.z /= sk

    if chr != null:
        chr.locomote(want.length() > 0.1, speed > MOVE_SPEED * 1.15, is_on_floor(), velocity.y, delta)
        if chr.lod == 0:
            chr.body_fx(delta, global_transform.basis.xform_inv(velocity), 0.0, is_on_floor())


func fire(dist: float) -> void:
    if enemy == null or not is_instance_valid(enemy):
        return
    var origin: Vector3 = global_transform.origin + Vector3(0, 1.3, 0)
    var tpos: Vector3 = enemy.global_transform.origin + Vector3(0, 1.0, 0)
    var skill: float = _skill()
    # Prevê para onde o alvo vai (quanto mais treinado, melhor)
    var ev = enemy.get("velocity")
    if ev == null:
        ev = Vector3.ZERO
    tpos += Vector3(ev.x, 0.0, ev.z) * clamp(dist / 40.0, 0.0, 1.0) * 0.35 * skill
    # Aprendizado: se o jogador costuma desviar para um lado, mira um pouco para esse lado
    if enemy == target and main != null:
        var f: Vector3 = _flat(tpos - origin).normalized()
        tpos += f.cross(Vector3.UP) * main.brain.strafe_bias * 1.3 * skill
    var spread: float = (0.35 + dist * 0.035) * (1.35 - skill)
    var muzzle: Vector3 = origin
    if chr != null and chr.rig != null and chr.lod == 0:
        muzzle = chr.rig.muzzle_global()
    var pellets: int = int(wdata["pellets"])
    var dmg: float = float(wdata["bot_damage"])
    var did_snd := false
    for i in range(pellets):
        var sp: float = spread * (1.0 if pellets == 1 else 1.8)
        var aim: Vector3 = tpos + Vector3(rand_range(-sp, sp), rand_range(-sp, sp), rand_range(-sp, sp))
        var to: Vector3 = origin + (aim - origin).normalized() * float(wdata["range"])
        var hit: Dictionary = get_world().direct_space_state.intersect_ray(origin, to, [self])
        var end: Vector3 = to
        if not hit.empty():
            end = hit["position"]
            var c = hit["collider"]
            if c != null and c.has_method("take_damage"):
                var dd: float = dmg
                if pellets > 1:
                    dd *= clamp(1.25 - origin.distance_to(end) / float(wdata["range"]) * 1.4, 0.2, 1.0)
                c.take_damage(dd, self)
        if i < 2:
            FX.tracer(get_tree().current_scene, muzzle, end, Color(1.0, 0.45, 0.35))
    main.snd(str(wdata["shot"]), origin, -5.0, rand_range(0.9, 1.0))
    main.alert(origin, self)
    if chr != null:
        chr.play_once("shoot")
        if chr.rig != null:
            chr.rig.on_fire()


func _on_rig_sound(sname: String) -> void:
    if main != null and chr != null and chr.lod <= 1:
        main.snd(sname, global_transform.origin + Vector3(0, 1.2, 0), -9.0)


func take_damage(amount: float, by = null) -> void:
    if not alive:
        return
    health -= amount
    mat.albedo_color = Color(1, 1, 1)
    if chr != null:
        chr.set_flash(0.8)
    flash_t = 0.08
    if chr != null and chr.lod <= 1 and by != null:
        chr.hit_react(1.0 if randf() < 0.5 else -1.0)
    if by != null and main != null and chr != null and chr.lod <= 1:
        Juice.hit_body(get_tree().current_scene, global_transform.origin + Vector3(0, 1.2, 0), Vector3(0, 0, 1))
    # Revida: vira para quem atirou e procura o atirador
    if by != null and by != self and by is Spatial and not enemy_visible:
        last_seen = by.global_transform.origin
        lose_t = 6.0
        state = "chase"
    if health <= 0.0:
        die(by)


func die(by) -> void:
    alive = false
    var was_air: bool = phase == "fall" or phase == "chute"
    if canopy != null:
        canopy.queue_free()
        canopy = null
    phase = "ground"
    if was_air:
        visible = false
    shape_node.set_deferred("disabled", true)
    if chr != null:
        chr.set_flash(0.0)
        chr.set_dark(1.0)
        if chr.has_anim("death"):
            chr.play_once("death")
        else:
            visual.rotation.x = deg2rad(90.0)
            visual.translation.y = 0.35
    else:
        visual.rotation.x = deg2rad(90.0)
        visual.translation.y = 0.35
    mat.albedo_color = base_color.darkened(0.5)
    if main != null:
        Juice.dust(get_tree().current_scene, global_transform.origin, 6, 1.1)
    emit_signal("bot_died", by)
    get_tree().create_timer(4.0).connect("timeout", self, "queue_free")
