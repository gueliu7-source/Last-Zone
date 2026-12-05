extends KinematicBody
const Juice = preload("res://juice.gd")
# Inimigo com IA simples: vagueia, foge da zona e ataca o jogador.

signal bot_died(killer)

const FX = preload("res://fx.gd")
const CharacterScript = preload("res://character.gd")
const Weapons = preload("res://weapons.gd")
const Grenade = preload("res://grenade.gd")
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

# --- personalidade (sorteada por bot) ---
var persona := "normal"      # fugao · louco · cauteloso · estrategista
var p_sight := 55.0
var p_pref := 1.0
var p_speed := 1.0
var p_skill := 0.0
var mode_t := 0.0            # tempo mínimo em cada decisão de combate (evita ficar trocando)
var flee_from := Vector3.ZERO
var flee_t := 0.0
var flee_acc := 0.0
var forced_fight_t := 0.0
var danger_pos := Vector3.ZERO
var danger_t := 0.0
var last_hit_t := -99.0
var scan_t := 0.0
var scan_cd := 8.0
var ambush_t := 0.0
var plan := "gear"
var plan_t := 0.0
var hide_t := 0.0
var peek_t := 1.0
var hiding := false
var recent_goals: Array = []
var n_vis := 0

# --- itens / munição ---
var medkits := 0
var gren := {}               # tipo -> quantidade
var gren_cd := 6.0
var slow_t := 0.0
var stun_t := 0.0
var blind_t := 0.0
var heal_t := 0.0
var step_t := 0.0
var ammo_store := {}         # id da arma -> [carregador, reserva]
var mag := 0
var reserve := 0
var reload_t := 0.0

# --- navegação ---
var path: Array = []
var path_i := 0
var path_goal := Vector3.ZERO
var path_t := 0.0
var stuck_pos := Vector3.ZERO
var stuck_acc := 0.0
var stuck_n := 0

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
var bad_clear_t := 60.0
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
    var custom: bool = model_path != ""
    if not custom:
        model_path = "gen://Kael"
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
        return clamp(0.4 + p_skill, 0.2, 0.95)
    return clamp(b.skill() + p_skill, 0.2, 0.95)


func hear(pos: Vector3) -> void:
    if not alive or enemy_visible or phase != "ground":
        return
    var d: float = _flat(pos - global_transform.origin).length()
    var radius: float = 130.0 if persona == "louco" else 75.0
    if d > radius:
        return
    match persona:
        "fugao":
            danger_pos = pos
            danger_t = 12.0              # marca a zona de perigo e evita
        "louco":
            if _has_ammo():
                inv_pos = pos
                inv_t = 10.0
        "cauteloso":
            if _has_ammo() and randf() < 0.7:
                # vai para um ponto ao lado do tiroteio, para pegar alguém pelas costas
                inv_pos = pos + Vector3(rand_range(-12, 12), 0, rand_range(-12, 12))
                inv_t = 9.0
        "estrategista":
            if _has_ammo() and health > MAX_HEALTH * 0.6 and randf() < 0.5:
                inv_pos = pos
                inv_t = 8.0
        _:
            if _has_ammo() and randf() < 0.6:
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
    if Grenade.smoke_blocks(get_tree(), o, t):
        return false
    var hit: Dictionary = get_world().direct_space_state.intersect_ray(o, t, [self])
    if hit.empty() or hit["collider"] == c:
        return true
    var veh = c.get("vehicle")   # jogador dentro de um carro: o carro conta como o jogador
    return veh != null and hit["collider"] == veh


func apply_status(kind: String, dur: float) -> void:
    if kind == "slow":
        slow_t = max(slow_t, dur)
    elif kind == "stun":
        stun_t = max(stun_t, dur)
        blind_t = max(blind_t, dur)
        enemy_visible = false
    elif kind == "blind":
        blind_t = max(blind_t, dur)
        enemy_visible = false


func give_random_grenades() -> void:
    var pool := ["frag", "frag", "frag", "fire", "ice", "smoke", "flash"]
    for i in range(randi() % 3):
        var k: String = pool[randi() % pool.size()]
        gren[k] = int(gren.get(k, 0)) + 1
    gren_cd = rand_range(5.0, 14.0)


func _try_grenade(d: float) -> void:
    var avail := []
    for k in gren:
        if int(gren[k]) > 0:
            avail.append(k)
    gren_cd = rand_range(5.0, 9.0)
    if avail.empty() or randf() > 0.55:
        return
    var k: String = avail[randi() % avail.size()]
    var target: Vector3 = enemy.global_transform.origin + Vector3(0, 0.3, 0)
    var o: Vector3 = global_transform.origin + Vector3(0, 1.5, 0)
    if k == "smoke":
        # fumaça entre os dois, para esconder o bot
        target = global_transform.origin.linear_interpolate(target, 0.35) + Vector3(0, 0.3, 0)
    var err: float = (1.0 - _skill()) * 3.5
    target += Vector3(rand_range(-err, err), 0, rand_range(-err, err))
    var dirh: Vector3 = (target - o)
    dirh.y = 0.0
    if dirh.length() < 0.5:
        return
    var hit: Dictionary = get_world().direct_space_state.intersect_ray(o, o + dirh.normalized() * 1.4, [self])
    if not hit.empty():
        return
    gren[k] = int(gren[k]) - 1
    Grenade.spawn(main, k, o + dirh.normalized() * 0.5, Grenade.aim_velocity(o, target, Grenade.THROW_SPEED), self)
    main.snd("gren_throw", global_transform.origin, -6.0)


func set_persona(p: String) -> void:
    persona = p
    match p:
        "fugao":
            p_sight = 62.0
            p_pref = 1.5
            p_speed = 1.05
            p_skill = 0.0
        "louco":
            p_sight = 50.0
            p_pref = 0.3
            p_speed = 1.12
            p_skill = -0.05
        "cauteloso":
            p_sight = 52.0
            p_pref = 0.9
            p_speed = 0.85
            p_skill = 0.05
        "estrategista":
            p_sight = 75.0
            p_pref = 1.0
            p_speed = 1.0
            p_skill = 0.1


func _rank(id: String) -> float:
    var r: float = Weapons.rank_of(id)
    var wc: String = Weapons.cls_of(id)
    if persona == "louco" and wc == "shotgun":
        r = max(r, 3.4)
    if persona == "fugao" and wc == "pistol":
        r = max(r, 1.6)
    if persona == "cauteloso" and id == "sniper":
        r = 3.3
    return r


func _has_ammo() -> bool:
    return armed and (mag + reserve) > 0


func _reserve_of(id: String) -> int:
    if id == wid and armed:
        return reserve + mag
    if ammo_store.has(id):
        return int(ammo_store[id][0]) + int(ammo_store[id][1])
    return 0


func _item_value(p: Dictionary) -> float:
    if p.has("box"):                       # caixa de saque: vale o melhor item que ela tem para mim
        var bv: float = 0.0
        for it in p["items"]:
            bv = max(bv, _item_value(it))
        return bv * 0.92
    var k: String = str(p["kind"])
    var iw: String = str(p["wid"])
    if k == "weapon":
        if bool(Weapons.get_data(iw).get("melee", false)):
            return 0.0           # bots ainda não sabem usar arma branca
        if not ammo_store.has(iw) and ammo_store.size() >= 3:
            var worst: float = 999.0
            for sk in ammo_store:
                if sk != wid:
                    worst = min(worst, _rank(sk))
            if _rank(iw) - worst < 0.4:
                return 0.0
        if not _has_ammo():
            return 100.0
        var gain: float = _rank(iw) - _rank(wid)
        if gain > 0.0:
            return 38.0 * gain
        return 7.0
    if k == "health":
        if medkits >= 3:
            return 0.0
        var need: float = 1.0 - health / MAX_HEALTH
        var v: float = 22.0 + 75.0 * need
        if persona == "estrategista":
            v += 12.0
        return v
    if k == "grenade":
        return 30.0 if int(gren.get(iw, 0)) < 2 else 0.0
    if k == "ammo":
        if not ammo_store.has(iw) and iw != wid:
            return 0.0           # só serve para a arma que ele carrega
        var wd: Dictionary = Weapons.get_data(iw)
        var have: int = _reserve_of(iw)
        var mg: int = int(wd["mag"])
        if have < mg:
            return 95.0 if iw == wid else 55.0
        if have < mg * 3:
            return 42.0 if iw == wid else 22.0
        return 8.0
    return 0.0


func _best_item(radius: float) -> Dictionary:
    var best: Dictionary = {}
    var bs: float = 0.0
    var pos: Vector3 = global_transform.origin
    for p in main.pickups:
        if bad_items.has(p):
            continue
        var d: float = _flat(p["node"].translation - pos).length()
        if d > radius:
            continue
        var v: float = _item_value(p)
        if v <= 0.0:
            continue
        var sc: float = v / (d + 10.0)
        if sc > bs:
            bs = sc
            best = p
    var thr: float = 0.3
    if persona == "louco":
        thr = 0.55
    elif persona == "estrategista":
        thr = 0.22
    if bs < thr:
        return {}
    return best


func _sync_store() -> void:
    if armed or ammo_store.has(wid):
        ammo_store[wid] = [mag, reserve]


func equip(id: String) -> void:
    _sync_store()
    wid = id
    wdata = Weapons.get_data(id)
    if not ammo_store.has(id):
        ammo_store[id] = [int(wdata["mag"]), int(wdata["reserve"]) / 3]
    mag = int(ammo_store[id][0])
    reserve = int(ammo_store[id][1])
    reload_t = 0.0
    armed = (mag + reserve) > 0
    if chr != null:
        chr.equip_weapon(id, true)
        if chr.rig != null and not chr.rig.is_connected("sound", self, "_on_rig_sound"):
            chr.rig.connect("sound", self, "_on_rig_sound")


# Pegou um item do chão
var box_cd := 0.0


func _collect(p: Dictionary) -> void:
    if p.has("box"):                       # saqueia a caixa: pega o melhor item (um por vez)
        if box_cd > 0.0:
            return
        var best_it: Dictionary = {}
        var bvv: float = 0.0
        for it in p["items"]:
            var v: float = _item_value(it)
            if v > bvv:
                bvv = v
                best_it = it
        if best_it.empty():
            return
        box_cd = 0.9
        p = {"node": p["node"], "kind": best_it["kind"], "wid": best_it["wid"], "virt": true, "src_box": p, "ref": best_it}
    if str(p["kind"]) == "ammo" and not ammo_store.has(str(p["wid"])) and str(p["wid"]) != wid:
        return
    if str(p["kind"]) == "weapon" and not ammo_store.has(str(p["wid"])) and ammo_store.size() >= 3:
        var worst_id := ""
        var wr: float = 999.0
        for sk in ammo_store:
            if sk != wid and _rank(sk) < wr:
                wr = _rank(sk)
                worst_id = sk
        if worst_id == "" or _rank(str(p["wid"])) - wr < 0.4:
            return
        ammo_store.erase(worst_id)
    if not main.take_pickup(p):
        return
    var iw: String = str(p["wid"])
    match str(p["kind"]):
        "weapon":
            if not ammo_store.has(iw):
                var d: Dictionary = Weapons.get_data(iw)
                ammo_store[iw] = [int(d["mag"]), int(d["reserve"]) / 3]
                if iw == wid:
                    mag = int(ammo_store[iw][0])
                    reserve = int(ammo_store[iw][1])
            else:
                ammo_store[iw][1] = int(ammo_store[iw][1]) + int(Weapons.get_data(iw)["mag"])
            if not _has_ammo() or _rank(iw) > _rank(wid):
                equip(iw)
        "grenade":
            gren[iw] = int(gren.get(iw, 0)) + 1
        "health":
            medkits = int(min(medkits + 1, 3))
        "ammo":
            var n: int = int(main.Items.AMMO_AMOUNT[iw])
            if iw == wid and armed:
                reserve += n
            else:
                if not ammo_store.has(iw):
                    ammo_store[iw] = [0, 0]
                ammo_store[iw][1] = int(ammo_store[iw][1]) + n
                if iw == wid and not armed:
                    equip(iw)
    loot_item = null
    loot_t = 0.0
    stuck_n = 0


func _out_of_ammo() -> void:
    _sync_store()
    for id in ammo_store.keys():
        if id != wid and (int(ammo_store[id][0]) + int(ammo_store[id][1])) > 0:
            equip(str(id))
            return
    armed = false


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
    var gy0: float = main.chao.GROUND_Y if main.chao != null else 0.5
    if global_transform.origin.y > gy0 + 2.5:
        # caiu em cima de um telhado: aparece no chão, no ponto que queria
        translation = Vector3(land_target.x, land_target.y + 0.6, land_target.z)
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


# ---------- movimento por rotas ----------
func _steer(goal_pos: Vector3, delta: float) -> Vector3:
    var pos: Vector3 = global_transform.origin
    var to: Vector3 = _flat(goal_pos - pos)
    var d: float = to.length()
    if d < 1.3:
        return Vector3.ZERO
    if pos.y > 3.5:
        return to.normalized()      # em cima de telhado/andar alto: vai direto (cai pela borda)
    path_t -= delta
    var need: bool = path.empty() or _flat(path_goal - goal_pos).length() > 5.0
    if need and path_t <= 0.0 and d > 6.0 and main.nav != null and main.nav_budget > 0:
        main.nav_budget -= 1
        path = main.nav.find_path(pos, goal_pos)
        path_i = 0
        path_goal = goal_pos
        path_t = 1.2
    if not path.empty():
        while path_i < path.size() and _flat(path[path_i] - pos).length() < 1.4:
            path_i += 1
        if path_i >= path.size():
            path.clear()
        else:
            return _flat(path[path_i] - pos).normalized()
    return to.normalized()


func _remember_goal(g: Vector3) -> void:
    recent_goals.append(g)
    if recent_goals.size() > 4:
        recent_goals.pop_front()


# Próximo ponto de saque ainda não visitado (longe dos últimos destinos)
func _next_loot_spot() -> Vector3:
    var pos: Vector3 = global_transform.origin
    var best := Vector3.ZERO
    var bs := -1.0
    if main.loot_spots.empty():
        return Vector3.ZERO
    for i in range(6):
        var s: Vector3 = main.loot_spots[randi() % main.loot_spots.size()]
        var dmin: float = 1e9
        for g in recent_goals:
            dmin = min(dmin, _flat(s - g).length())
        if recent_goals.empty():
            dmin = 50.0
        var dd: float = _flat(s - pos).length()
        var sc: float = min(dmin, 60.0) - dd * 0.15
        if dd < 12.0:
            sc -= 50.0
        if danger_t > 0.0 and persona == "fugao" and _flat(s - danger_pos).length() < 45.0:
            sc -= 60.0
        if sc > bs:
            bs = sc
            best = s
    return best


func _nearest_cover(from_pos: Vector3, maxd: float) -> Vector3:
    var best := Vector3.ZERO
    var bd: float = maxd
    for c in main.cover_points:
        var cp := Vector3(c[0], 0, c[1])
        var d: float = _flat(cp - from_pos).length()
        if d < bd:
            bd = d
            best = cp
    return best


func _cover_vs(enemy_pos: Vector3, maxd: float) -> Vector3:
    return _find_cover(enemy_pos) if _flat(_find_cover(enemy_pos) - global_transform.origin).length() < maxd else Vector3.ZERO


# Destino quando não há nada melhor a fazer: depende da personalidade
func _roam_goal() -> void:
    var pos: Vector3 = global_transform.origin
    var g := Vector3.ZERO
    match persona:
        "louco":
            var bd := 130.0
            for c in _candidates():
                var d: float = _flat(c.global_transform.origin - pos).length()
                if d < bd:
                    bd = d
                    g = c.global_transform.origin
            if g == Vector3.ZERO:
                _pick_goal()
                return
        "cauteloso":
            var cv: Vector3 = _nearest_cover(pos + Vector3(rand_range(-50, 50), 0, rand_range(-50, 50)), 40.0)
            if cv != Vector3.ZERO and randf() < 0.6:
                g = cv
                ambush_t = rand_range(8.0, 14.0)     # ao chegar, fica de tocaia
            else:
                _pick_goal()
                return
        "fugao":
            var best := Vector3.ZERO
            var bs := -1.0
            for i in range(6):
                _pick_goal()
                var cand: Vector3 = goal
                var sc: float = 0.0
                sc += min(_flat(cand - main.player.translation).length(), 120.0)
                if danger_t > 0.0:
                    sc += min(_flat(cand - danger_pos).length(), 120.0)
                if sc > bs:
                    bs = sc
                    best = cand
            g = best
        "estrategista":
            _strategize()
            return
        _:
            _pick_goal()
            return
    goal = g
    goal_t = rand_range(12.0, 22.0)
    _remember_goal(g)


# O estrategista avalia a situação e escolhe um plano
func _strategize() -> void:
    var pos: Vector3 = global_transform.origin
    var alive_n: int = main._alive_bots() + 1
    var hpf: float = health / MAX_HEALTH
    var geared: bool = _has_ammo() and hpf > 0.5
    var z = zone
    if not geared:
        plan = "gear"
        var s: Vector3 = _next_loot_spot()
        if s != Vector3.ZERO:
            goal = s
            _remember_goal(s)
    elif z != null and z.active and _flat(z.center - pos).length() > z.radius * 0.5:
        plan = "zone"
        var cv: Vector3 = _nearest_cover(z.center + Vector3(rand_range(-12, 12), 0, rand_range(-12, 12)), z.radius * 0.5)
        goal = cv if cv != Vector3.ZERO else z.center
    elif alive_n <= 7:
        plan = "camp"
        var cv2: Vector3 = _nearest_cover(z.center if z != null else pos, 50.0)
        goal = cv2 if cv2 != Vector3.ZERO else pos
        ambush_t = 12.0
    else:
        plan = "hunt"
        var hs: Vector3 = main.brain.hot_spot(main.rng)
        if hs != Vector3.ZERO:
            goal = hs
        else:
            _pick_goal()
            return
    scan_cd = 0.0
    goal_t = rand_range(10.0, 18.0)


# Decide o que fazer (roda ~3x por segundo, para ser leve)
func _think() -> void:
    var pos: Vector3 = global_transform.origin
    var best = null
    var bd: float = p_sight
    n_vis = 0
    for c in _candidates():
        var d: float = _flat(c.global_transform.origin - pos).length()
        if d < p_sight and _los(c):
            n_vis += 1
            if d < bd:
                best = c
                bd = d
    danger_t = max(danger_t - 0.3, 0.0)
    bad_clear_t -= 0.3
    if bad_clear_t <= 0.0:
        bad_clear_t = 60.0
        bad_items.clear()
    mode_t -= 0.3
    forced_fight_t -= 0.3
    ambush_t = max(ambush_t, 0.0)
    if best != null:
        if best != enemy:
            react_t = 0.25 + (1.0 - _skill()) * 0.5
            burst_left = 0
        enemy = best
        enemy_visible = true
        last_seen = best.global_transform.origin
        lose_t = 6.0
        danger_pos = last_seen
        danger_t = 12.0
    else:
        enemy_visible = false
        if state in ["fight", "flee", "flank", "evade", "retreat"]:
            _lost_sight()

    var outside: bool = zone != null and zone.active and zone.is_outside(pos)
    if outside and state != "fight":
        state = "zone"
        goal = zone.center
        return
    if state == "zone" and not outside:
        state = "roam"
        goal_t = 0.0

    if enemy_visible and not _has_ammo():
        # sem arma: só se preocupa com inimigo armado e perto; senão segue pegando itens
        var ea = enemy.get("armed")
        var armed_threat: bool = ea == null or bool(ea)
        if not (armed_threat and bd < 28.0):
            enemy_visible = false
            if state in ["fight", "flee", "flank", "evade", "retreat", "chase"]:
                state = "roam"
                goal_t = 0.0
    if enemy_visible:
        _combat_decide(bd)
        return

    retreat_goal = Vector3.ZERO
    if state == "chase":
        lose_t -= 0.3
        goal = last_seen
        if lose_t <= 0.0 or _flat(goal - pos).length() < 3.0:
            state = "roam"
            goal_t = 0.0
        return
    if state in ["flee", "retreat", "evade"]:
        flee_t -= 0.3
        if flee_t <= 0.0:
            state = "roam"
            goal_t = 0.0
        else:
            return
    if state == "flank":
        lose_t -= 0.3
        if lose_t <= 0.0:
            state = "roam"
            goal_t = 0.0
        return

    # ----- fora de combate: curar, pegar itens e seguir o plano -----
    if heal_t <= 0.0 and medkits > 0 and health < MAX_HEALTH * 0.6:
        heal_t = 1.4
        state = "heal"
        return
    if heal_t > 0.0:
        return

    var radius: float = 70.0
    if not _has_ammo():
        radius = 170.0
    elif persona == "estrategista":
        radius = 95.0
    if loot_item == null or not main.pickups.has(loot_item):
        loot_item = null
        var bi: Dictionary = _best_item(radius)
        if not bi.empty():
            loot_item = bi
            loot_t = 0.0
    if loot_item != null:
        state = "loot"
        loot_t += 0.3
        goal = loot_item["node"].translation
        var dflat: float = _flat(goal - pos).length()
        if loot_t > 45.0 or stuck_n >= 3:
            bad_items.append(loot_item)
            loot_item = null
            loot_t = 0.0
            stuck_n = 0
            state = "roam"
            return
        if dflat < 2.0 and abs(goal.y - pos.y) < 2.5:
            _collect(loot_item)
            state = "roam"
            goal_t = 0.0
        return
    if state == "loot":
        state = "roam"
        goal_t = 0.0

    if inv_t > 0.0 and _has_ammo():
        inv_t -= 0.3
        state = "investigate"
        goal = inv_pos
        if _flat(goal - pos).length() < 5.0:
            inv_t = 0.0
        return

    # tocaia (cauteloso / estrategista acampando): parado, olhando ao redor
    if ambush_t > 0.0 and _flat(goal - pos).length() < 4.0:
        state = "ambush"
        ambush_t -= 0.3
        scan_t = 1.0
        return

    state = "roam"
    goal_t -= 0.3
    if persona == "estrategista":
        plan_t -= 0.3
        if plan_t <= 0.0:
            plan_t = 2.5
            if goal_t <= 0.0 or _flat(goal - pos).length() < 4.0 or plan == "gear":
                _strategize()
    if goal_t <= 0.0 or _flat(goal - pos).length() < 3.0 or goal == Vector3.ZERO:
        if not _has_ammo():
            var s: Vector3 = _next_loot_spot()
            if s != Vector3.ZERO:
                goal = s
                goal_t = rand_range(15.0, 25.0)
                _remember_goal(s)
            else:
                _pick_goal()
        else:
            _roam_goal()
        # estrategista para e observa o mapa de tempos em tempos
        if persona == "estrategista" and randf() < 0.5:
            scan_t = 3.0


func _lost_sight() -> void:
    match persona:
        "fugao":
            state = "roam"
            goal_t = 0.0
        "cauteloso":
            state = "ambush"
            ambush_t = rand_range(6.0, 10.0)
            goal = global_transform.origin
        "louco":
            state = "chase"
        _:
            state = "chase" if _has_ammo() else "roam"


# Escolhe a tática de combate conforme a personalidade
func _combat_decide(dist: float) -> void:
    var pos: Vector3 = global_transform.origin
    var hpf: float = health / MAX_HEALTH
    var d: float = dist
    # sem arma/munição: foge (ou segue para um item que está bem perto)
    if not _has_ammo():
        if loot_item != null and main.pickups.has(loot_item) and _flat(loot_item["node"].translation - pos).length() < 12.0:
            state = "loot"
            goal = loot_item["node"].translation
            if _flat(goal - pos).length() < 2.0:
                _collect(loot_item)
            return
        _start_flee(enemy.global_transform.origin, 3.0)
        return
    # vida baixa: recua para cobertura (louco só no limite)
    var low: float = 0.15 if persona == "louco" else 0.4
    if hpf < low:
        retreat_t -= 0.3
        if retreat_t <= 0.0:
            retreat_goal = _find_cover(last_seen)
            retreat_t = 3.0
        if medkits > 0 and not enemy_visible:
            heal_t = 1.4
    else:
        retreat_goal = Vector3.ZERO
    if mode_t > 0.0 and state in ["fight", "flee", "evade", "flank", "retreat"]:
        return
    var efwd: Vector3 = -enemy.global_transform.basis.z
    efwd.y = 0.0
    efwd = efwd.normalized()
    var to_me: Vector3 = _flat(pos - enemy.global_transform.origin).normalized()
    var facing: float = efwd.dot(to_me)         # >0.5: o inimigo está olhando para mim
    match persona:
        "fugao":
            var forced: bool = d < 13.0 or stuck_t > 0.0 or forced_fight_t > 0.0 or (hpf < 0.35 and d < 20.0)
            var ea = enemy.get("armed")
            if ea != null and not ea:
                forced = true
            if forced:
                state = "fight"
                if forced_fight_t <= 0.0 and d < 13.0:
                    forced_fight_t = 6.0
            else:
                flee_acc += 0.3
                if flee_acc > 12.0:
                    forced_fight_t = 6.0
                    flee_acc = 0.0
                _start_flee(enemy.global_transform.origin, 2.5)
            mode_t = 1.0
        "louco":
            state = "fight"
        "cauteloso":
            var hit_recent: bool = OS.get_ticks_msec() * 0.001 - last_hit_t < 3.0
            if hit_recent or d < 10.0:
                state = "fight"
            elif facing > 0.45:
                # ele me vê/está virado para mim: some de vista e dá a volta
                state = "evade"
                var side: Vector3 = efwd.cross(Vector3.UP) * (1.0 if randf() < 0.5 else -1.0)
                goal = pos + (side * 14.0 - efwd * 6.0)
                var cv: Vector3 = _cover_vs(enemy.global_transform.origin, 20.0)
                if cv != Vector3.ZERO:
                    goal = cv
                flee_t = 2.5
            elif d > 13.0:
                # de costas: chega por trás
                state = "flank"
                goal = enemy.global_transform.origin - efwd * 8.0
                lose_t = 5.0
            else:
                state = "fight"
                react_t = 0.1
            mode_t = 1.2
        "estrategista":
            var strength: float = hpf * (_rank(wid) / 3.0) * (1.0 if (reserve + mag) > 20 else 0.6)
            var ea2 = enemy.get("armed")
            var weak_enemy: bool = ea2 != null and not ea2
            if n_vis >= 2 and not weak_enemy:
                state = "retreat"
                var cv2: Vector3 = _cover_vs(enemy.global_transform.origin, 30.0)
                goal = cv2 if cv2 != Vector3.ZERO else pos + to_me * 25.0
                flee_t = 3.0
            elif strength < 0.3 and not weak_enemy:
                state = "retreat"
                var cv3: Vector3 = _cover_vs(enemy.global_transform.origin, 30.0)
                goal = cv3 if cv3 != Vector3.ZERO else pos + to_me * 25.0
                flee_t = 3.0
            else:
                state = "fight"
            mode_t = 1.0
        _:
            state = "fight"


func _start_flee(from_pos: Vector3, t: float) -> void:
    var pos: Vector3 = global_transform.origin
    state = "flee"
    flee_from = from_pos
    flee_t = t
    var away: Vector3 = _flat(pos - from_pos).normalized()
    var cv: Vector3 = _cover_vs(from_pos, 26.0)
    var g: Vector3 = pos + away * 30.0
    if main.nav != null:
        g = main.nav.random_free_near(pos + away * 28.0, 0.0, 10.0, main.rng)
    goal = cv if cv != Vector3.ZERO else g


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
    box_cd = max(box_cd - delta, 0.0)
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
    var speed: float = MOVE_SPEED * p_speed
    if slow_t > 0.0:
        slow_t -= delta
        speed *= 0.35
    if stun_t > 0.0:
        stun_t -= delta
        speed = 0.0
    if blind_t > 0.0:
        blind_t -= delta
        enemy_visible = false
    var now_s: float = OS.get_ticks_msec() * 0.001

    if heal_t > 0.0:
        # usando kit médico: parado
        if state == "fight" or enemy_visible:
            heal_t = 0.0
        else:
            heal_t -= delta
            if heal_t <= 0.0 and medkits > 0:
                medkits -= 1
                health = min(health + 50.0, MAX_HEALTH)
                Juice.dust(get_tree().current_scene, pos + Vector3(0, 0.9, 0), 5, 0.5, Color(0.3, 1.0, 0.4, 0.7))
                state = "roam"
    elif scan_t > 0.0 and not enemy_visible:
        # olhando ao redor (estrategista/tocaia)
        scan_t -= delta
        rotation.y += delta * 2.0 * (1.0 if int(get_instance_id()) % 2 == 0 else -1.0)
    elif state == "fight" and enemy != null and is_instance_valid(enemy) and enemy.alive:
        var to_e: Vector3 = _flat(enemy.global_transform.origin - pos)
        var d: float = to_e.length()
        var f: Vector3 = to_e.normalized()
        face = f
        reload_t = max(reload_t - delta, 0.0)
        var can_fire := true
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
                if persona == "louco":
                    strafe_t = rand_range(0.35, 1.0)
            var pref: float = 15.0
            var b = _brain()
            if b != null:
                pref = b.pref_distance()
            pref *= float(wdata.get("bot_pref", 1.0)) * p_pref
            var adv: float = 0.0
            if d > pref + 5.0:
                adv = 1.0
            elif d < pref - 5.0:
                adv = -1.0
            if persona == "louco":
                adv = 1.0 if d > 4.0 else 0.0
                speed = MOVE_SPEED * 1.2
            want = (f.cross(Vector3.UP) * strafe * 0.9 + f * adv).normalized()
            if persona != "louco":
                speed = MOVE_SPEED * 0.9
            # estrategista: aparece, atira e some atrás da cobertura
            if persona == "estrategista":
                var cv: Vector3 = _cover_vs(enemy.global_transform.origin, 15.0)
                if cv != Vector3.ZERO:
                    if hiding:
                        hide_t -= delta
                        can_fire = false
                        want = _flat(cv - pos)
                        want = want.normalized() if want.length() > 1.0 else Vector3.ZERO
                        if hide_t <= 0.0:
                            hiding = false
                            peek_t = rand_range(1.4, 2.4)
                    else:
                        peek_t -= delta
                        if peek_t <= 0.0:
                            hiding = true
                            hide_t = rand_range(0.8, 1.4)
            # cauteloso: golpe rápido e preciso, depois sai de perto
            if persona == "cauteloso" and d < 9.0:
                want = (f.cross(Vector3.UP) * strafe * 0.8 + f * -0.3).normalized()
        # granada
        gren_cd -= delta
        if gren_cd <= 0.0 and enemy_visible and blind_t <= 0.0 and enemy != null and is_instance_valid(enemy) and d > 7.0 and d < 30.0:
            _try_grenade(d)
        # atirar
        react_t -= delta
        fire_cd -= delta
        if can_fire and reload_t <= 0.0 and enemy_visible and react_t <= 0.0 and fire_cd <= 0.0:
            if d < float(wdata["range"]) * 0.9:
                fire(d)
            burst_left -= 1
            if burst_left <= 0:
                burst_left = int(wdata["bot_burst"]) + randi() % 2
                fire_cd = rand_range(0.7, 1.4) * (1.35 - _skill() * 0.6) * float(wdata["bot_pause"])
                if persona == "louco":
                    fire_cd *= 0.7
            else:
                fire_cd = float(wdata["delay"]) * float(wdata["bot_rate"])
    elif state == "ambush":
        face = _flat(last_seen - pos)
    elif state in ["flee", "retreat", "evade"]:
        want = _steer(goal, delta)
        speed = MOVE_SPEED * 1.3
        face = want
    elif state == "flank":
        want = _steer(goal, delta)
        speed = MOVE_SPEED * 0.75
        face = _flat(enemy.global_transform.origin - pos) if (enemy != null and is_instance_valid(enemy) and enemy_visible) else want
    else:
        want = _steer(goal, delta)
        face = want
        if state == "zone":
            speed = MOVE_SPEED * 1.25
        elif state == "chase" and persona == "louco":
            speed = MOVE_SPEED * 1.25
        elif state == "loot" and not _has_ammo():
            speed = MOVE_SPEED * 1.15

    # travado em alguma coisa? refaz a rota / desiste do item
    stuck_acc += delta
    if stuck_acc >= 1.3:
        var moved: float = _flat(pos - stuck_pos).length()
        if want.length() > 0.1 and moved < 0.5 and heal_t <= 0.0:
            stuck_n += 1
            path.clear()
            path_t = 0.0
            avoid_dir = want.rotated(Vector3.UP, rand_range(-2.0, 2.0))
            avoid_hold = 0.8
        else:
            stuck_n = 0
        stuck_pos = pos
        stuck_acc = 0.0

    var near_item: bool = state == "loot" and loot_item != null and _flat(goal - pos).length() < 5.0
    if not near_item:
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

    # passos audíveis só dos bots perto do jogador (som 3D, superfície sob o bot)
    if want.length() > 0.1 and is_on_floor() and main.player != null:
        step_t -= delta
        if step_t <= 0.0:
            var run: bool = speed > MOVE_SPEED * 1.15
            step_t = 0.3 if run else 0.45
            var pp: Vector3 = main.player.translation
            if Vector2(pos.x - pp.x, pos.z - pp.z).length() < 32.0:
                var stk: String = "step_%s_%d" % [main.surface_at(pos), randi() % 3]
                if main.sfx_bank.has(stk):
                    main.snd(stk, pos, -9.0 if run else -12.0, rand_range(0.9, 1.1))
    if chr != null:
        chr.locomote(want.length() > 0.1, speed > MOVE_SPEED * 1.15, is_on_floor(), velocity.y, delta)
        if chr.lod == 0:
            chr.body_fx(delta, global_transform.basis.xform_inv(velocity), 0.0, is_on_floor())


func fire(dist: float) -> void:
    if enemy == null or not is_instance_valid(enemy) or not _has_ammo():
        return
    var origin: Vector3 = global_transform.origin + Vector3(0, 1.3, 0)
    var tpos: Vector3 = enemy.global_transform.origin + Vector3(0, 1.0, 0)
    var skill: float = _skill()
    # Prevê para onde o alvo vai (quanto mais treinado, melhor)
    var ev = enemy.get("velocity")
    if ev == null:
        ev = Vector3.ZERO
    var trust: float = 1.0
    if enemy == target and main != null:
        trust = main.brain.lead_trust()      # aprendeu o quanto o jogador é previsível
    tpos += Vector3(ev.x, 0.0, ev.z) * clamp(dist / 40.0, 0.0, 1.0) * 0.35 * skill * trust
    # Aprendizado: se o jogador costuma desviar para um lado, mira um pouco para esse lado
    # (e antecipa quando ele costuma inverter o desvio)
    if enemy == target and main != null:
        var f: Vector3 = _flat(tpos - origin).normalized()
        var bias: float = main.brain.strafe_bias
        if main.brain.side_t > main.brain.flip_period * 0.8:
            bias = -bias
        tpos += f.cross(Vector3.UP) * bias * 1.3 * skill
    var spread: float = (0.35 + dist * 0.035) * (1.35 - skill)
    # cauteloso: tiro certeiro quando o alvo está de costas
    var efw: Vector3 = -enemy.global_transform.basis.z
    if persona == "cauteloso" and efw.dot(_flat(tpos - origin).normalized()) > 0.3:
        spread *= 0.6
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
    mag -= 1
    if mag <= 0:
        if reserve > 0:
            reload_t = float(wdata["reload"])
            var take: int = int(min(int(wdata["mag"]), reserve))
            mag = take
            reserve -= take
        else:
            _out_of_ammo()
    main.snd(str(wdata["shot"]), origin, -5.0, float(wdata.get("pitch", 1.0)) * rand_range(0.9, 1.0))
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
    # Reage conforme a personalidade (e não persegue se estiver sem arma)
    if by != null and by != self and by is Spatial:
        last_hit_t = OS.get_ticks_msec() * 0.001
        danger_pos = by.global_transform.origin
        danger_t = 12.0
        if not enemy_visible:
            last_seen = by.global_transform.origin
            lose_t = 6.0
            if not _has_ammo() or persona == "fugao":
                _start_flee(last_seen, 3.0)
            elif persona == "cauteloso":
                state = "ambush"
                ambush_t = 5.0
            else:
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
