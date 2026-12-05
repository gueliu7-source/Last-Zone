extends KinematicBody
# Jogador em terceira pessoa (WASD + mouse).

signal died
signal landed

const FX = preload("res://fx.gd")
const CharacterScript = preload("res://character.gd")
const Weapons = preload("res://weapons.gd")
const Juice = preload("res://juice.gd")

# Ajustes do modelo 3D (mude aqui se o modelo da outra IA vier torto ou do tamanho errado)
const MODEL_HEIGHT := 1.75     # altura do personagem em metros
const MODEL_YAW := 180.0       # 180 = modelo olhando para +Z (padrão glTF); use 0 se ele ficar de costas
const OUTLINE_WIDTH := 0.02    # (não usado: o shader agora tem espessura fixa de ~1 px)
const GUN_POS_MODEL := Vector3(-0.06, 1.23, -0.30)   # arma entre as mãos do modelo Kael (espaço do jogador)
const MUZZLE_MODEL := Vector3(-0.06, 1.23, -0.68)    # ponta do cano (de onde sai o rastro da bala)

const SPEED := 7.0
const SPRINT_SPEED := 11.0
const JUMP_VELOCITY := 7.0
const GRAVITY := 22.0
const MOUSE_SENS := 0.0025
const MAG_SIZE := 30
const DAMAGE := 20.0
const FIRE_DELAY := 0.14
const RELOAD_TIME := 1.6

var health := 100.0
var ammo := 30
var reserve := 90
var alive := true
var reloading := false
var reload_t := 0.0
var fire_cd := 0.0
var pitch := 0.0
var velocity := Vector3.ZERO
var arm
var cam
var chr = null
var model_path := "gen://Kael"   # o main define qual personagem antes de adicionar
var gun_node = null
var wid := "rifle"
var burst_left := 0
var wdata := {}
var armed := false          # começa sem arma: precisa achar uma
var owned := {}             # armas que o jogador carrega (no máximo WEAPON_SLOTS)
const WEAPON_SLOTS := 3
var wslots := ["", "", ""]   # espaços de arma (teclas 1/2/3)
var wstate := {}            # munição guardada de cada arma: id -> [carregador, reserva]
var trigger_prev := false
var cam_kick := 0.0
var dry_t := 0.0
var mode := "ground"        # plane (no avião) · fall (queda livre) · chute (paraquedas) · ground
var in_air := false
var plane = null
var plane_vel := Vector3.ZERO
var air_t := 0.0
var step_t := 0.0
var last_step_idx := -99
var canopy = null
var agl := 0.0
var vehicle = null          # carro que está dirigindo (mode == "drive")
var cshape = null
var prev_vy := 0.0
var was_floor := true
var bob_t := 0.0
var bob_amt := 0.0
var land_dip := 0.0
var land_vel := 0.0
var cam_roll := 0.0
var cam_fov := 70.0
var fov_punch := 0.0
var last_yaw := 0.0
var slots := [null, null, null]     # inventário de 3 espaços: {"kind": health|ammo, "wid", "n"}
var use_i := -1
var use_t := 0.0
var jump_t2 := 0.0
var chute_t := 99.0
var wind = null
var shake := 0.0
const Grenade = preload("res://grenade.gd")
var gren := {"frag": 0, "fire": 0, "ice": 0, "smoke": 0, "flash": 0}
var gren_sel := "frag"
var gren_aim := false
var gren_cd := 0.0
var charge := 0.0
const CHARGE_MAX := 100.0
const BOLT_COST := 60.0
var bolt_cd := 0.0
var gren_line = null
var gren_mark = null
var slow_t := 0.0
var blind_t := 0.0
var blind_max := 1.0
const USE_TIME := 1.4
const STACK_MAX := {"health": 3, "ammo": 2}
var body_yaw := 0.0     # para onde o corpo olha (a câmera é independente, como no Free Fire)
var aim_t := 0.0
var ads := 0.0              # 0 = câmera normal, 1 = mirando (botão direito): visão em 1ª pessoa / luneta
var aim_held := false
var mobile := false          # controles de toque
var t_move := Vector2.ZERO
var t_fire := false
const EYE_POS := Vector3(0.13, 1.62, -0.12)       # câmera ao mirar (altura dos olhos, na frente da cabeça)
const ADS_FOV := 58.0


func scope_kind() -> String:
    return str(wdata.get("scope", "")) if armed else ""


# campo de visão dentro da luneta (zoom em relação ao FOV de mira)
func scope_fov() -> float:
    var zoom: float = max(float(wdata.get("zoom", 2.0)), 1.0)
    return rad2deg(2.0 * atan(tan(deg2rad(ADS_FOV) * 0.5) / zoom))


# true: a luneta é uma 2ª câmera (imagem dentro do círculo, como no Free Fire); false: zoom na tela inteira (modo leve)
func scope_pip() -> bool:
    var m = get_tree().current_scene
    return "quality" in m and m.quality == 0


func _ready() -> void:
    pause_mode = Node.PAUSE_MODE_STOP

    var cs := CollisionShape.new()
    var cyl := CapsuleShape.new()
    cyl.radius = 0.4
    cyl.height = 1.0
    cs.shape = cyl
    cs.rotation_degrees = Vector3(90, 0, 0)
    cs.translation = Vector3(0, 0.9, 0)
    add_child(cs)
    cshape = cs

    # Modelo 3D anime (gen://Kael). Se não existir, usa o boneco simples.
    chr = CharacterScript.new()
    add_child(chr)
    var ok: bool = chr.setup(model_path, MODEL_HEIGHT, MODEL_YAW, OUTLINE_WIDTH)
    if not ok and model_path != "gen://Kael":
        ok = chr.setup("gen://Kael", MODEL_HEIGHT, MODEL_YAW, OUTLINE_WIDTH)
    if not ok:
        chr.queue_free()
        chr = null
        var mat = FX.make_mat(Color(0.2, 0.45, 0.95))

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
        add_child(body)

        var head := MeshInstance.new()
        var sm := SphereMesh.new()
        sm.radius = 0.25
        sm.height = 0.5
        sm.radial_segments = 8
        sm.rings = 4
        head.mesh = sm
        head.translation = Vector3(0, 1.6, 0)
        head.material_override = mat
        add_child(head)

    _init_weapons()
    if chr != null:
        gun_node = null     # sem arma até pegar uma no chão
    else:
        var gun := MeshInstance.new()
        var gm := CubeMesh.new()
        gm.size = Vector3(0.1, 0.12, 0.7)
        gun.mesh = gm
        gun.translation = Vector3(0.4, 1.3, -0.5)
        gun.material_override = FX.make_mat(Color(0.1, 0.1, 0.1))
        add_child(gun)
        gun_node = gun

    arm = SpringArm.new()
    arm.spring_length = 4.2
    arm.margin = 0.3
    arm.translation = Vector3(0.55, 1.85, 0)
    arm.add_excluded_object(get_rid())
    add_child(arm)

    cam = Camera.new()
    cam.fov = 70.0
    cam.near = 0.1
    cam.far = 170.0
    arm.add_child(cam)
    cam.make_current()


func _input(event: InputEvent) -> void:
    if not alive:
        return
    if event is InputEventKey and event.pressed and not event.echo and event.scancode == KEY_SPACE:
        if mode == "plane":
            jump_out()
        elif mode == "fall" and air_t > 1.0:
            open_chute()
    if event is InputEventKey and not event.echo and mode == "ground":
        if event.scancode == KEY_G:
            if event.pressed:
                if gren_total() > 0 and gren_cd <= 0.0 and _cap():
                    if gren[gren_sel] <= 0:
                        gren_cycle()
                    gren_aim = true
            elif gren_aim:
                gren_aim = false
                throw_grenade()
        elif event.scancode == KEY_Q and event.pressed:
            gren_cycle()
        elif event.scancode == KEY_V and event.pressed:
            cast_lightning()
    if event is InputEventKey and event.pressed and not event.echo and mode == "ground" and get_tree().current_scene.get("loot_open") == null:
        var m = get_tree().current_scene
        if "started" in m and m.started:
            if event.scancode == KEY_1:
                select_slot(0)
            elif event.scancode == KEY_2:
                select_slot(1)
            elif event.scancode == KEY_3:
                select_slot(2)
            elif event.scancode == KEY_F:
                if m.has_method("try_swap"):
                    m.try_swap()
            elif event.scancode >= KEY_4 and event.scancode <= KEY_6:
                use_slot(event.scancode - KEY_4)
            elif event.scancode >= KEY_7 and event.scancode <= KEY_9:
                drop_slot(event.scancode - KEY_7)
    if event is InputEventMouseButton and event.pressed and mode == "ground" and _cap():
        if event.button_index == BUTTON_WHEEL_UP:
            cycle_weapon(-1)
        elif event.button_index == BUTTON_WHEEL_DOWN:
            cycle_weapon(1)
    if event is InputEventMouseButton and event.button_index == BUTTON_RIGHT and not mobile:
        aim_held = event.pressed and _cap()
    if event is InputEventMouseMotion and _cap() and not mobile:
        look(event.relative)


func _cap() -> bool:
    return mobile or Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED


func look(rel: Vector2) -> void:
    var sens: float = MOUSE_SENS
    if ads > 0.0 and scope_kind() != "":
        sens *= lerp(1.0, scope_fov() / ADS_FOV, ads)       # mira lenta em luneta com zoom
    elif ads > 0.0:
        sens *= lerp(1.0, 0.8, ads)
    rotate_y(-rel.x * sens)
    pitch = clamp(pitch - rel.y * sens, -1.3, 1.2)
    arm.rotation.x = pitch + cam_kick


func cast_lightning() -> void:
    if not alive or mode != "ground" or bolt_cd > 0.0 or not _cap():
        return
    var m = get_tree().current_scene
    if charge < BOLT_COST:
        if m.has_method("_toast"):
            m._toast("CARGA INSUFICIENTE - fique na tempestade")
        return
    var o: Vector3 = cam.global_transform.origin
    var d: Vector3 = -cam.global_transform.basis.z
    var hit: Dictionary = get_world().direct_space_state.intersect_ray(o, o + d * 70.0, [self])
    var pt: Vector3 = o + d * 70.0
    if not hit.empty():
        pt = hit["position"]
    charge -= BOLT_COST
    bolt_cd = 1.2
    cam_kick += 0.03
    if m.has_method("lightning_strike"):
        m.lightning_strike(pt, self)


func _physics_process(delta: float) -> void:
    if not alive:
        return
    if bolt_cd > 0.0:
        bolt_cd -= delta

    if mode != "ground":
        ads = 0.0
        if chr != null and chr.rig != null:
            chr.rig.ads_k = 0.0
    if mode == "plane":
        if plane != null:
            translation = plane.translation + Vector3(0, -4.0, 0)
        return
    if mode == "drive":
        _drive(delta)
        return
    if mode != "ground":
        body_yaw = rotation.y
        _air(delta)
        return

    fire_cd = max(fire_cd - delta, 0.0)
    if melee_hit_t > 0.0:
        melee_hit_t -= delta
        if melee_hit_t <= 0.0:
            _melee_hit()
    _update_use(delta)
    _gren_update(delta)

    cam_kick = lerp(cam_kick, 0.0, min(delta * 9.0, 1.0))
    arm.rotation.x = pitch + cam_kick
    dry_t = max(dry_t - delta, 0.0)
    if reloading:
        reload_t -= delta
        if reload_t <= 0.0:
            var mag: int = int(wdata["mag"])
            if Weapons.cls_of(wid) == "shotgun":
                if reserve > 0 and ammo < mag:
                    ammo += 1
                    reserve -= 1
                if ammo >= mag or reserve <= 0:
                    reloading = false
                    if chr != null and chr.rig != null:
                        chr.rig.cancel()
                    if bool(wdata.get("pump", true)):
                        _snd("pump", null, -6.0)
                else:
                    reload_t = float(wdata["reload"])
            else:
                var need: int = mag - ammo
                var take: int = int(min(need, reserve))
                ammo += take
                reserve -= take
                reloading = false
                if chr != null and chr.rig != null:
                    chr.rig.cancel()

    velocity.y -= GRAVITY * delta
    if is_on_floor() and Input.is_key_pressed(KEY_SPACE):
        velocity.y = JUMP_VELOCITY

    var dir := Vector3.ZERO
    var fwd: Vector3 = -global_transform.basis.z
    var right: Vector3 = global_transform.basis.x
    if Input.is_key_pressed(KEY_W):
        dir += fwd
    if Input.is_key_pressed(KEY_S):
        dir -= fwd
    if Input.is_key_pressed(KEY_D):
        dir += right
    if Input.is_key_pressed(KEY_A):
        dir -= right
    if mobile and t_move.length() > 0.01:
        dir = fwd * (-t_move.y) + right * t_move.x      # joystick analógico
        if dir.length() > 1.0:
            dir = dir.normalized()
        dir.y = 0.0
    else:
        dir.y = 0.0
        dir = dir.normalized()

    var spd: float = SPEED
    if Input.is_key_pressed(KEY_SHIFT) and ads < 0.3:
        spd = SPRINT_SPEED
    spd *= lerp(1.0, 0.62, ads)
    if slow_t > 0.0:
        spd *= 0.35
    velocity.x = dir.x * spd
    velocity.z = dir.z * spd
    velocity = move_and_slide(velocity, Vector3.UP, true)

    if chr != null:
        chr.locomote(dir.length() > 0.1, spd >= SPRINT_SPEED, is_on_floor(), velocity.y, delta)
    _body_and_camera(delta, dir.length() > 0.1, spd >= SPRINT_SPEED)

    # Passos (sincronizados com os pés da animação de corrida)
    if dir.length() > 0.1 and is_on_floor():
        var sprinting: bool = spd >= SPRINT_SPEED
        var do_step := false
        if chr != null and (chr.current == "run" or chr.current == "sprint"):
            var sidx: int = int(floor(fposmod(chr.step_phase + 0.2, 1.0) * 2.0))
            if sidx != last_step_idx:
                do_step = last_step_idx != -99
                last_step_idx = sidx
        else:
            last_step_idx = -99
            step_t -= delta
            if step_t <= 0.0:
                do_step = true
                step_t = 0.27 if sprinting else 0.4
        if do_step:
            var sf: String = get_tree().current_scene.surface_at(global_transform.origin)
            var sk: String = "step_%s_%d" % [sf, randi() % 3]
            if not get_tree().current_scene.sfx_bank.has(sk):
                sk = "step"
            _snd(sk, null, -6.0 if sprinting else -9.5, rand_range(0.93, 1.07) * (0.94 if sprinting else 1.0))
            if sprinting:
                Juice.dust(get_tree().current_scene, global_transform.origin, 3, 0.7)
    else:
        step_t = 0.0
        last_step_idx = -99

    if Input.is_key_pressed(KEY_R):
        start_reload()
    var click: bool = ((_cap() and Input.is_mouse_button_pressed(BUTTON_LEFT) and not mobile) or (mobile and t_fire))
    if click:
        aim_t = 0.7
    if burst_left > 0 and armed and fire_cd <= 0.0:
        shoot()
    elif click and (bool(wdata["auto"]) or not trigger_prev):
        shoot()
    trigger_prev = click


func enter_vehicle(v) -> void:
    if mode != "ground" or v == null or v.wrecked or v.driver != null:
        return
    vehicle = v
    v.driver = self
    v.wake()
    mode = "drive"
    reloading = false
    if chr != null:
        chr.visible = false
    if gun_node != null:
        gun_node.visible = false
    if cshape != null:
        cshape.disabled = true
    arm.add_excluded_object(v.get_rid())
    arm.spring_length = 7.5
    arm.translation = Vector3(0, 2.4, 0)
    var main = get_tree().current_scene
    v.start_engine(main.sfx_bank.get("engine") if "sfx_bank" in main else null)
    _snd("pickup", null, -8.0, 0.7)


func leave_vehicle(forced: bool = false) -> void:
    if vehicle == null:
        return
    var v = vehicle
    var out: Vector3 = v.global_transform.origin + v.global_transform.basis.x * -2.4 + Vector3(0, 1.0, 0)
    # tenta o lado esquerdo; se estiver bloqueado usa o direito
    var space = get_world().direct_space_state
    if not space.intersect_ray(v.global_transform.origin + Vector3(0, 1.0, 0), out, [v]).empty():
        out = v.global_transform.origin + v.global_transform.basis.x * 2.4 + Vector3(0, 1.0, 0)
    v.driver = null
    v.ctrl = Vector3.ZERO
    v.stop_engine()
    vehicle = null
    mode = "ground"
    body_yaw = rotation.y
    arm.remove_excluded_object(v.get_rid())
    arm.spring_length = 4.2
    arm.translation = Vector3(0.55, 1.85, 0)
    cam.fov = 70.0
    translation = out
    velocity = Vector3.ZERO
    if chr != null:
        chr.visible = true
    if gun_node != null:
        gun_node.visible = true
    if cshape != null:
        cshape.disabled = false


func _drive(delta: float) -> void:
    if vehicle == null or not is_instance_valid(vehicle):
        leave_vehicle(true)
        return
    translation = vehicle.global_transform.origin + Vector3(0, 0.3, 0)
    # a câmera volta devagar para trás do carro quando você acelera
    if abs(vehicle.speed) > 3.0 and not Input.is_key_pressed(KEY_C):
        rotation.y = lerp_angle(rotation.y, vehicle.rotation.y if vehicle.speed > 0 else vehicle.rotation.y + PI, min(delta * 1.4, 1.0))
    cam.fov = lerp(cam.fov, 70.0 + clamp(abs(vehicle.speed) / 30.0, 0.0, 1.0) * 14.0, min(delta * 3.0, 1.0))


func _init_weapons() -> void:
    for id in Weapons.LIST:
        wstate[id] = [0, 0]
    wid = "rifle"
    wdata = Weapons.get_data(wid)
    ammo = 0
    reserve = 0
    armed = false


func select_weapon(id: String) -> void:
    if not owned.has(id) or not Weapons.DATA.has(id) or mode != "ground" or not alive:
        return
    if armed and id == wid:
        return
    if armed:
        wstate[wid] = [ammo, reserve]
    reloading = false
    burst_left = 0
    wid = id
    wdata = Weapons.get_data(id)
    ammo = wstate[id][0]
    reserve = wstate[id][1]
    armed = true
    fire_cd = 0.35
    if chr != null:
        chr.equip_weapon(id, true)
        if chr.rig != null and not chr.rig.is_connected("sound", self, "_on_rig_sound"):
            chr.rig.connect("sound", self, "_on_rig_sound")
        gun_node = chr.rig
        if gun_node != null:
            gun_node.visible = true


# teclas 1/2/3: primeira arma da classe (mão / fuzil / escopeta); apertar de novo alterna dentro da classe
func select_class(c: String) -> void:
    var list := []
    for id in Weapons.LIST:
        if owned.has(id) and Weapons.cls_of(id) == c:
            list.append(id)
    if list.empty():
        return
    var i: int = list.find(wid) if armed else -1
    select_weapon(list[(i + 1) % list.size()])


func cycle_weapon(dir: int) -> void:
    if owned.size() < 1:
        return
    var list := []
    for id in wslots:
        if id != "":
            list.append(id)
    if list.empty():
        return
    var i: int = list.find(wid) if armed else -1
    i = (i + dir + list.size()) % list.size()
    select_weapon(list[i])


func select_slot(i: int) -> void:
    if i >= 0 and i < WEAPON_SLOTS and wslots[i] != "":
        select_weapon(wslots[i])


func free_wslot() -> int:
    for i in range(WEAPON_SLOTS):
        if wslots[i] == "":
            return i
    return -1


# troca a arma "old" (que está nos espaços) pela nova; a velha vai para o chão
func swap_weapon(old: String, new_id: String) -> void:
    var i: int = wslots.find(old)
    if i < 0:
        i = 0
        old = wslots[0]
    var m = get_tree().current_scene
    if old != "" and m.has_method("drop_item"):
        m.drop_item("weapon", old, 1, global_transform.origin + Vector3(0, 0.05, 0))
    if old != "":
        owned.erase(old)
        wstate[old] = [0, 0]
    if armed and wid == old:
        armed = false
        ammo = 0
        reserve = 0
    wslots[i] = new_id
    give_weapon(new_id)
    select_weapon(new_id)


# Pegou uma arma no chão (primeira arma: já empunha)
func give_weapon(id: String) -> void:
    var d: Dictionary = Weapons.get_data(id)
    var had: bool = owned.has(id)
    if not had:
        var fs: int = free_wslot()
        if fs < 0:
            return              # sem espaço (o main oferece a troca com F)
        wslots[fs] = id
    owned[id] = true
    if armed and id == wid:
        reserve += int(d["mag"])
        return
    if not had:
        wstate[id][0] = int(d["mag"])
        wstate[id][1] += int(d["reserve"]) / 3
    else:
        wstate[id][1] += int(d["mag"])
    if not armed:
        select_weapon(id)


# ---- inventário (3 espaços) ----
func slot_add(kind: String, wid_: String, n: int) -> int:
    var added := 0
    var maxs: int = int(STACK_MAX.get(kind, 1))
    for sl in slots:
        if sl != null and sl["kind"] == kind and sl["wid"] == wid_ and sl["n"] < maxs and added < n:
            var take: int = int(min(maxs - int(sl["n"]), n - added))
            sl["n"] += take
            added += take
    for i in range(slots.size()):
        if added >= n:
            break
        if slots[i] == null:
            var take2: int = int(min(maxs, n - added))
            slots[i] = {"kind": kind, "wid": wid_, "n": take2}
            added += take2
    return added


func use_slot(i: int) -> void:
    if i < 0 or i >= slots.size() or slots[i] == null or not alive or mode != "ground":
        return
    var sl: Dictionary = slots[i]
    var m = get_tree().current_scene
    if sl["kind"] == "health":
        if health >= 99.0:
            if m.has_method("_toast"):
                m._toast("VIDA JÁ ESTÁ CHEIA")
            return
        if use_i == i:
            return
        use_i = i
        use_t = USE_TIME
        _snd("pickup", null, -8.0, 0.8)
    else:
        if not owned.has(str(sl["wid"])):
            if m.has_method("_toast"):
                m._toast("SÓ USA ESSA MUNIÇÃO COM A ARMA: %s" % str(Weapons.get_data(str(sl["wid"]))["name"]))
            return
        var amt: int = int(m.Items.AMMO_AMOUNT[sl["wid"]])
        add_ammo_for(str(sl["wid"]), amt)
        sl["n"] -= 1
        if sl["n"] <= 0:
            slots[i] = null
        _snd("pickup", null, -6.0, 1.2)
        if m.has_method("_toast"):
            m._toast("+%d MUNIÇÃO  %s" % [amt, str(Weapons.get_data(str(sl["wid"]))["name"])])


func drop_slot(i: int) -> void:
    if i < 0 or i >= slots.size() or slots[i] == null or mode != "ground":
        return
    var sl: Dictionary = slots[i]
    var m = get_tree().current_scene
    if m.has_method("drop_item"):
        m.drop_item(str(sl["kind"]), str(sl["wid"]), int(sl["n"]), global_transform.origin + Vector3(0, 0.05, 0))
    slots[i] = null
    if use_i == i:
        use_i = -1


func _update_use(delta: float) -> void:
    if use_i < 0:
        return
    if slots[use_i] == null or not alive:
        use_i = -1
        return
    use_t -= delta
    if use_t <= 0.0:
        heal(50.0)
        slots[use_i]["n"] -= 1
        if slots[use_i]["n"] <= 0:
            slots[use_i] = null
        use_i = -1
        Juice.dust(get_tree().current_scene, global_transform.origin + Vector3(0, 0.9, 0), 6, 0.5, Color(0.3, 1.0, 0.4, 0.7))
        _snd("pickup", null, -4.0, 1.3)


func add_ammo_for(id: String, n: int) -> void:
    if armed and id == wid:
        reserve += n
    else:
        wstate[id][1] += n


func _on_rig_sound(sname: String) -> void:
    _snd(sname, null, -5.0, rand_range(0.97, 1.03))


func start_reload() -> void:
    if not armed or reloading or reserve <= 0 or ammo >= int(wdata["mag"]):
        return
    reloading = true
    reload_t = float(wdata["reload"])
    if chr != null and chr.rig != null:
        chr.rig.start_reload()
    else:
        _snd("reload", null, -4.0)


# inclinação do corpo, balanço da câmera, pouso
func _body_and_camera(delta: float, moving: bool, sprinting: bool) -> void:
    var floor_now: bool = is_on_floor()
    # o corpo gira para a direção em que você anda; ao atirar, olha para onde a câmera mira
    aim_t = max(aim_t - delta, 0.0)
    var target_yaw: float = body_yaw
    if aim_t > 0.0:
        target_yaw = rotation.y
    elif moving:
        target_yaw = atan2(-velocity.x, -velocity.z)
    var before: float = body_yaw
    body_yaw = lerp_angle(body_yaw, target_yaw, min(delta * 13.0, 1.0))
    var lv: Vector3 = Basis(Vector3.UP, body_yaw).xform_inv(velocity)
    var turn: float = wrapf(body_yaw - before, -PI, PI) / max(delta, 0.001)
    last_yaw = body_yaw
    if floor_now and not was_floor and prev_vy < -5.0:
        var st: float = clamp((-prev_vy - 5.0) / 14.0, 0.15, 1.0)
        land_vel = -st * 1.6
        if chr != null:
            chr.land_squash(st)
        Juice.landing(get_tree().current_scene, global_transform.origin, st)
    was_floor = floor_now
    prev_vy = velocity.y
    if chr != null:
        chr.body_fx(delta, lv, turn, floor_now, wrapf(body_yaw - rotation.y, -PI, PI))
        chr.aim_pitch = pitch + cam_kick
        chr.aim_w = 1.0 - ads
    # balanço da câmera ao andar (passo) e mola de pouso
    var target_amt: float = 0.0
    if moving and floor_now:
        target_amt = 1.0 if sprinting else 0.55
    bob_amt = lerp(bob_amt, target_amt, min(delta * 8.0, 1.0))
    bob_t += delta * (11.5 if sprinting else 8.0) * bob_amt
    land_vel += (-land_dip * 120.0 - land_vel * 14.0) * delta
    land_dip += land_vel * delta
    var bob_y: float = sin(bob_t * 2.0) * 0.035 * bob_amt
    var bob_x: float = cos(bob_t) * 0.025 * bob_amt
    # mira (botão direito): a câmera vai para os olhos do personagem
    var want_ads: bool = aim_held and armed and not (sprinting and moving) and not bool(wdata.get("melee", false))
    ads = move_toward(ads, 1.0 if want_ads else 0.0, delta * 6.5)
    var at: float = ads * ads * (3.0 - 2.0 * ads)
    if ads > 0.02:
        aim_t = 0.7
    if chr != null and chr.rig != null:
        chr.rig.ads_k = ads
        chr.rig.aim_pitch = pitch + cam_kick
    var third := Vector3(0.55 + bob_x, 1.85 + bob_y + land_dip * 0.2, 0.0)
    arm.translation = third.linear_interpolate(EYE_POS + Vector3(bob_x, bob_y, 0.0) * 0.25, at)
    arm.spring_length = lerp(4.2, 0.05, at)
    var side: float = clamp(lv.x / SPRINT_SPEED, -1.0, 1.0)
    cam_roll = lerp(cam_roll, -side * 0.028 + clamp(-turn * 0.004, -0.02, 0.02), min(delta * 6.0, 1.0))
    cam.rotation.z = cam_roll + cos(bob_t) * 0.004 * bob_amt
    fov_punch = max(fov_punch - delta * 14.0, 0.0)
    var fov_t: float = 70.0
    if sprinting and moving and floor_now:
        fov_t = 77.0
    fov_t = lerp(fov_t, ADS_FOV, at)
    if at > 0.0 and scope_kind() != "" and not scope_pip():
        fov_t = lerp(ADS_FOV, scope_fov(), at)
    cam_fov = lerp(cam_fov, fov_t, min(delta * 5.0, 1.0))
    cam.fov = cam_fov + fov_punch


var melee_hit_t := -1.0


func _melee_swing() -> void:
    fire_cd = float(wdata["delay"])
    aim_t = 0.7
    _snd("swing", null, -5.0, rand_range(0.9, 1.1))
    if chr != null and chr.rig != null:
        chr.rig.on_swing(str(wdata["style"]), fire_cd)
    melee_hit_t = fire_cd * 0.9 * float(wdata.get("hit_u", 0.5))


func _melee_hit() -> void:
    var mn = get_tree().current_scene
    var from: Vector3 = cam.global_transform.origin
    var fwd: Vector3 = -cam.global_transform.basis.z
    var rng_: float = float(wdata["range"])
    var cos_arc: float = cos(deg2rad(float(wdata["arc"])) * 0.5)
    var maxhits: int = 2 if str(wdata["style"]) == "slash" else 1
    var cands := []
    for b in mn.bots:
        if not is_instance_valid(b) or not b.alive or b.phase != "ground":
            continue
        var c: Vector3 = b.global_transform.origin + Vector3(0, 1.0, 0)
        var to: Vector3 = c - from
        var d: float = to.length()
        if d > rng_ + 0.6 or to.normalized().dot(fwd) < cos_arc:
            continue
        var rc: Dictionary = get_world().direct_space_state.intersect_ray(from, c, [self])
        if not rc.empty() and rc["collider"] != b:
            continue
        cands.append({"d": d, "b": b, "p": c})
    var done := 0
    while done < maxhits and not cands.empty():
        var bi := 0
        for k in range(cands.size()):
            if cands[k]["d"] < cands[bi]["d"]:
                bi = k
        var e: Dictionary = cands[bi]
        cands.remove(bi)
        e["b"].take_damage(float(wdata["damage"]), self)
        Juice.hit_body(mn, e["p"], fwd)
        done += 1
    if done > 0:
        _snd("melee_flesh", null, -2.0, rand_range(0.92, 1.08))
        if mn.has_method("hit_confirm"):
            mn.hit_confirm()
        cam_kick += 0.02
    else:
        var hit: Dictionary = get_world().direct_space_state.intersect_ray(from, from + fwd * rng_, [self])
        if not hit.empty():
            Juice.impact(mn, hit["position"], hit["normal"])
            _snd("melee_hard", null, -5.0, rand_range(0.9, 1.15))
            cam_kick += 0.012


func shoot() -> void:
    if not armed or fire_cd > 0.0:
        return
    if bool(wdata.get("melee", false)):
        _melee_swing()
        return
    if reloading:
        # a escopeta pode ser interrompida para atirar
        if Weapons.cls_of(wid) == "shotgun" and ammo > 0:
            reloading = false
            if chr != null and chr.rig != null:
                chr.rig.cancel()
        else:
            return
    if ammo <= 0:
        burst_left = 0
        if dry_t <= 0.0:
            _snd(str(wdata["dry"]), null, -4.0)
            dry_t = 0.4
        start_reload()
        return
    ammo -= 1
    fire_cd = float(wdata["delay"])
    var nb: int = int(wdata.get("burst", 0))
    if nb > 0:
        burst_left = burst_left - 1 if burst_left > 0 else nb - 1
        if burst_left > 0:
            fire_cd = float(wdata.get("burst_gap", 0.055))
    aim_t = 0.7
    _snd(str(wdata["shot"]), null, -3.0, float(wdata.get("pitch", 1.0)) * (1.0 + rand_range(-1.0, 1.0) * float(wdata["pitch_var"])))
    if chr != null:
        chr.play_once("shoot")
        if chr.rig != null:
            chr.rig.on_fire()
    cam_kick += float(wdata["recoil"]) * 0.010
    fov_punch = min(fov_punch + 0.8 + float(wdata["recoil"]) * 0.12, 3.0)
    pitch = clamp(pitch + float(wdata["recoil"]) * 0.0025, -1.3, 1.2)

    var from: Vector3 = cam.global_transform.origin
    var bas: Basis = cam.global_transform.basis
    var base_dir: Vector3 = -bas.z
    var pellets: int = int(wdata["pellets"])
    var spread: float = float(wdata["spread"]) * lerp(1.0, 0.35, ads)
    var rng_: float = float(wdata["range"])
    var muzzle: Vector3 = global_transform.xform(MUZZLE_MODEL)
    if chr != null and chr.rig != null:
        muzzle = chr.rig.muzzle_global()
    var did_hit := false
    for i in range(pellets):
        var dir: Vector3 = base_dir
        if pellets > 1 or spread > 0.0:
            dir = (base_dir + bas.x * rand_range(-spread, spread) + bas.y * rand_range(-spread, spread)).normalized()
        var to: Vector3 = from + dir * rng_
        var hit: Dictionary = get_world().direct_space_state.intersect_ray(from, to, [self])
        var end: Vector3 = to
        if not hit.empty():
            end = hit["position"]
            var c = hit["collider"]
            if c != null and c.has_method("take_damage"):
                var dmg: float = float(wdata["damage"])
                if pellets > 1:
                    dmg *= clamp(1.25 - from.distance_to(end) / rng_ * 1.4, 0.2, 1.0)
                c.take_damage(dmg, self)
                did_hit = true
        if not hit.empty() and i < 4:
            var hc = hit["collider"]
            if hc != null and hc.has_method("take_damage"):
                Juice.hit_body(get_tree().current_scene, end, dir)
            else:
                Juice.impact(get_tree().current_scene, end, hit["normal"])
                if i == 0 and randf() < 0.4:
                    get_tree().current_scene.snd("ricochet", end, -9.0, rand_range(0.9, 1.25))
        if i < 3:
            FX.tracer(get_tree().current_scene, muzzle, end, wdata["tracer"])
    if did_hit:
        _snd("hit", null, -2.0)
        if get_tree().current_scene.has_method("hit_confirm"):
            get_tree().current_scene.hit_confirm()
    Juice.smoke(get_tree().current_scene, muzzle, base_dir)
    if Weapons.cls_of(wid) != "shotgun":
        Juice.shell(get_tree().current_scene, muzzle - base_dir * 0.35, bas.x)
    var mn = get_tree().current_scene
    if mn.has_method("alert"):
        mn.alert(muzzle, self)


func take_damage(amount: float, _by = null) -> void:
    if not alive:
        return
    health -= amount
    if _by != null:
        _snd("hurt", null, -3.0)
        if chr != null and mode == "ground":
            chr.hit_react(1.0 if randf() < 0.5 else -1.0)
        fov_punch = 2.5
        cam_kick += 0.03
        if get_tree().current_scene.has_method("player_hurt"):
            get_tree().current_scene.player_hurt(amount)
    if health <= 0.0:
        health = 0.0
        if vehicle != null:
            leave_vehicle(true)
        alive = false
        if chr != null:
            chr.play_once("death")
        emit_signal("died")


func apply_status(kind: String, dur: float) -> void:
    if kind == "slow":
        slow_t = max(slow_t, dur)
    elif kind == "blind":
        blind_t = max(blind_t, dur)
        blind_max = max(blind_t, 0.5)


func gren_total() -> int:
    var n := 0
    for k in gren:
        n += int(gren[k])
    return n


func gren_add(gtype: String) -> bool:
    if int(gren[gtype]) >= Grenade.MAX_CARRY:
        return false
    gren[gtype] = int(gren[gtype]) + 1
    if gren_total() == 1:
        gren_sel = gtype
    return true


func gren_cycle() -> void:
    var i: int = Grenade.TYPES.find(gren_sel)
    for k in range(1, Grenade.TYPES.size() + 1):
        var t: String = Grenade.TYPES[(i + k) % Grenade.TYPES.size()]
        if int(gren[t]) > 0:
            gren_sel = t
            return


func _gren_origin() -> Vector3:
    var fwd: Vector3 = -cam.global_transform.basis.z
    var flat := Vector3(fwd.x, 0, fwd.z).normalized()
    return global_transform.origin + Vector3(0, 1.55, 0) + flat * 0.5


func _gren_velocity(origin: Vector3) -> Vector3:
    var from: Vector3 = cam.global_transform.origin
    var dirv: Vector3 = -cam.global_transform.basis.z
    var hit: Dictionary = get_world().direct_space_state.intersect_ray(from + dirv * 0.8, from + dirv * 55.0, [self])
    var aim: Vector3 = from + dirv * 55.0
    if not hit.empty():
        aim = hit["position"]
    return Grenade.aim_velocity(origin, aim, Grenade.THROW_SPEED)


func throw_grenade() -> void:
    if gren_cd > 0.0 or int(gren.get(gren_sel, 0)) <= 0 or not alive:
        return
    var o: Vector3 = _gren_origin()
    Grenade.spawn(get_tree().current_scene, gren_sel, o, _gren_velocity(o), self)
    gren[gren_sel] = int(gren[gren_sel]) - 1
    gren_cd = 0.8
    _snd("gren_throw", null, -4.0)
    if int(gren[gren_sel]) <= 0:
        gren_cycle()


func _gren_update(delta: float) -> void:
    gren_cd = max(gren_cd - delta, 0.0)
    slow_t = max(slow_t - delta, 0.0)
    blind_t = max(blind_t - delta, 0.0)
    if gren_aim and (gren_total() <= 0 or not _cap()):
        gren_aim = false
    if gren_line == null:
        gren_line = ImmediateGeometry.new()
        var lm := SpatialMaterial.new()
        lm.flags_unshaded = true
        lm.flags_transparent = true
        lm.albedo_color = Color(1, 1, 1, 0.8)
        gren_line.material_override = lm
        gren_line.set_as_toplevel(true)
        gren_line.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
        add_child(gren_line)
        gren_mark = MeshInstance.new()
        var sm := SphereMesh.new()
        sm.radius = 0.3
        sm.height = 0.1
        sm.radial_segments = 10
        sm.rings = 2
        gren_mark.mesh = sm
        var mm := SpatialMaterial.new()
        mm.flags_unshaded = true
        mm.flags_transparent = true
        mm.albedo_color = Color(1, 0.9, 0.3, 0.7)
        gren_mark.material_override = mm
        gren_mark.set_as_toplevel(true)
        gren_mark.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
        add_child(gren_mark)
    gren_line.clear()
    gren_mark.visible = false
    if not gren_aim:
        return
    var o: Vector3 = _gren_origin()
    var pts: Array = Grenade.trajectory(get_world().direct_space_state, o, _gren_velocity(o), [self])
    gren_line.begin(Mesh.PRIMITIVE_LINE_STRIP)
    for p in pts:
        gren_line.add_vertex(p)
    gren_line.end()
    gren_mark.visible = true
    gren_mark.translation = pts[pts.size() - 1] + Vector3(0, 0.05, 0)


func heal(amount: float) -> void:
    health = min(health + amount, 100.0)


func add_ammo(n: int) -> void:
    reserve += n
    for id in wstate:
        if id != wid:
            wstate[id][1] += int(n * (0.5 if Weapons.cls_of(id) == "pistol" else 0.25))


# ---------------------------------------------------------------- avião e paraquedas

func _snd(name: String, pos = null, db: float = 0.0, pitch: float = 1.0) -> void:
    var m = get_tree().current_scene
    if m != null and m.has_method("snd"):
        m.snd(name, pos, db, pitch)


func begin_flight(plane_node, vel: Vector3, yaw: float) -> void:
    mode = "plane"
    in_air = true
    plane = plane_node
    plane_vel = vel
    visible = false
    rotation.y = yaw
    pitch = -0.55
    arm.rotation.x = pitch
    translation = plane.translation + Vector3(0, -4.0, 0)
    if gun_node != null:
        gun_node.visible = false


func jump_out() -> void:
    if mode != "plane":
        return
    mode = "fall"
    visible = true
    air_t = 0.0
    jump_t2 = 0.0
    chute_t = 99.0
    var side := Vector3.RIGHT
    if plane != null and is_instance_valid(plane):
        side = Basis(Vector3.UP, plane.rotation.y).x
        translation = plane.translation + side * 1.4 + Vector3(0, -1.8, 0)
    velocity = Vector3(plane_vel.x, 0.0, plane_vel.z) * 0.6 + side * 3.5 + Vector3(0, 3.5, 0)
    if gun_node != null:
        gun_node.visible = false
    if chr != null:
        chr.rotation_degrees = Vector3.ZERO
    cam.fov = 58.0
    shake = 0.5
    _snd("chute", null, -8.0, 1.6)
    _make_wind()


func _make_wind() -> void:
    wind = CPUParticles.new()
    var m := CubeMesh.new()
    m.size = Vector3(0.025, 1.4, 0.025)
    var mat := SpatialMaterial.new()
    mat.flags_unshaded = true
    mat.flags_transparent = true
    mat.albedo_color = Color(1, 1, 1, 0.5)
    m.material = mat
    wind.mesh = m
    wind.amount = 36
    wind.lifetime = 0.55
    wind.local_coords = false
    wind.emission_shape = CPUParticles.EMISSION_SHAPE_SPHERE
    wind.emission_sphere_radius = 4.5
    wind.direction = Vector3(0, 1, 0)
    wind.spread = 4.0
    wind.initial_velocity = 38.0
    wind.gravity = Vector3.ZERO
    wind.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
    add_child(wind)
    wind.translation = Vector3(0, 1.0, 0)
    wind.emitting = true


func _stop_wind() -> void:
    if wind != null:
        wind.emitting = false
        get_tree().create_timer(0.8).connect("timeout", wind, "queue_free")
        wind = null


func open_chute() -> void:
    if mode != "fall":
        return
    mode = "chute"
    chute_t = 0.0
    _stop_wind()
    _make_canopy()
    FX.pop(canopy)
    cam.fov = 92.0         # tranco da abertura
    shake = 1.0
    cam_kick += 0.06
    _snd("chute", null, -2.0)


func _make_canopy() -> void:
    canopy = Spatial.new()
    add_child(canopy)
    var dome := MeshInstance.new()
    var sm := SphereMesh.new()
    sm.radius = 2.4
    sm.height = 4.8
    sm.radial_segments = 10
    sm.rings = 4
    dome.mesh = sm
    dome.scale = Vector3(1.0, 0.5, 1.0)
    dome.translation = Vector3(0, 3.7, 0)
    var cmat := FX.make_mat(Color(0.95, 0.45, 0.1), true)
    cmat.params_cull_mode = SpatialMaterial.CULL_DISABLED
    dome.material_override = cmat
    dome.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
    canopy.add_child(dome)
    var lmat = FX.make_mat(Color(0.9, 0.9, 0.9), true)
    var base := Vector3(0, 1.5, 0)
    for k in range(4):
        var a: float = TAU * float(k) / 4.0 + 0.78
        var top := Vector3(cos(a) * 2.0, 3.6, sin(a) * 2.0)
        var mid: Vector3 = (top + base) * 0.5
        var ln := MeshInstance.new()
        var cm := CubeMesh.new()
        cm.size = Vector3(0.03, 0.03, top.distance_to(base))
        ln.mesh = cm
        ln.material_override = lmat
        ln.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
        ln.transform = Transform(Basis(), mid).looking_at(top, Vector3.UP)
        canopy.add_child(ln)


func _air(delta: float) -> void:
    air_t += delta
    var dir := Vector3.ZERO
    var fwd: Vector3 = -global_transform.basis.z
    var right: Vector3 = global_transform.basis.x
    if Input.is_key_pressed(KEY_W):
        dir += fwd
    if Input.is_key_pressed(KEY_S):
        dir -= fwd
    if Input.is_key_pressed(KEY_D):
        dir += right
    if Input.is_key_pressed(KEY_A):
        dir -= right
    dir.y = 0.0
    dir = dir.normalized()

    if mode == "fall":
        velocity.y = max(velocity.y - 20.0 * delta, -42.0)
        velocity.x = lerp(velocity.x, dir.x * 18.0, 1.5 * delta)
        velocity.z = lerp(velocity.z, dir.z * 18.0, 1.5 * delta)
        var hit: Dictionary = get_world().direct_space_state.intersect_ray(translation, translation + Vector3(0, -700, 0), [self])
        if not hit.empty():
            agl = translation.y - hit["position"].y
            if agl < 55.0:
                open_chute()
    else:
        velocity.y = lerp(velocity.y, -7.0, 3.0 * delta)
        velocity.x = lerp(velocity.x, dir.x * 11.0, 3.0 * delta)
        velocity.z = lerp(velocity.z, dir.z * 11.0, 3.0 * delta)

    shake = max(shake - delta * 2.2, 0.0)
    if chr != null:
        chr.play("skydive" if mode == "fall" else "idle")
        if mode == "chute":
            chute_t += delta
            var sw: float = sin(air_t * 1.5) * 0.07 + clamp(-velocity.x * 0.01, -0.08, 0.08)
            var u: float = clamp(chute_t / 0.55, 0.0, 1.0)
            var back: float = 1.0 + 2.2 * pow(u - 1.0, 3.0) + 1.2 * pow(u - 1.0, 2.0)   # "volta" ao ficar de pé (com leve sobra)
            var ax: float = deg2rad(-80.0) * (1.0 - back)
            if u >= 1.0:
                ax = 0.0
            chr.rotation = Vector3(ax, 0.0, sw * clamp(chute_t - 0.3, 0.0, 1.0))
            if canopy != null:
                canopy.rotation = Vector3(sin(air_t * 1.1) * 0.03, 0.0, lerp(canopy.rotation.z, sw * 0.6, 0.08))
            cam.fov = lerp(cam.fov, 70.0, min(delta * 2.5, 1.0))
        elif mode == "fall":
            jump_t2 += delta
            var u2: float = clamp(jump_t2 / 0.45, 0.0, 1.0)
            var e: float = 1.0 - pow(1.0 - u2, 3.0)
            chr.rotation = Vector3(deg2rad(-80.0) * e + sin(air_t * 3.0) * 0.07, 0.0, sin(u2 * PI) * 0.55 + sin(air_t * 2.3) * 0.08)
            cam.fov = lerp(cam.fov, 84.0 + clamp(-velocity.y / 42.0, 0.0, 1.0) * 6.0, min(delta * 3.0, 1.0))
    if mode == "fall" or mode == "chute":
        cam.h_offset = rand_range(-1.0, 1.0) * 0.05 * shake
        cam.v_offset = rand_range(-1.0, 1.0) * 0.05 * shake
    velocity = move_and_slide(velocity, Vector3.UP)
    if is_on_floor():
        _land()


func _land() -> void:
    mode = "ground"
    body_yaw = rotation.y
    cam.h_offset = 0.0
    cam.v_offset = 0.0
    _stop_wind()
    in_air = false
    velocity = Vector3.ZERO
    if chr != null:
        chr.rotation_degrees = Vector3.ZERO
    if canopy != null:
        canopy.queue_free()
        canopy = null
    if gun_node != null:
        gun_node.visible = true
    _snd("land", null, -2.0)
    emit_signal("landed")


# Troca a aparência (usado na tela inicial)
func set_character(path: String) -> void:
    if chr == null:
        return
    chr.queue_free()
    chr = CharacterScript.new()
    add_child(chr)
    if not chr.setup(path, MODEL_HEIGHT, MODEL_YAW, OUTLINE_WIDTH):
        chr.setup("gen://Kael", MODEL_HEIGHT, MODEL_YAW, OUTLINE_WIDTH)
