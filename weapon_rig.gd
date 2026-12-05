extends Spatial
signal sound(name)
# Arma na mão do personagem: segue o tronco, os braços ligam na arma por IK.
# Animações (empunhar, correr, recuo, recarregar, sacar) são calculadas em código por arma.

const Weapons = preload("res://weapons.gd")

var chr = null
var skel: Skeleton = null
var chest := -1
var rest_inv := Transform()
var gun = null                 # modelo 3D
var sup: Spatial               # alvo da mão esquerda
var muz: Spatial               # ponta do cano
var flash: MeshInstance
var ik_r = null
var ik_l = null
var wid := ""
var cls := "rifle"
var ads_k := 0.0          # 0..1: mirando (arma sobe para a frente dos olhos)
var aim_pitch := 0.0      # inclinação vertical da câmera
var far_skip := 0.0
var data := {}
var enabled := true
var ik_on := false

var state := "idle"            # idle / reload / pump / equip
var state_t := 0.0
var kick := 0.0                # recuo (0..1, decai)
var kick_pump := 0.0
var flash_t := 0.0
var run_amt := 0.0
var sprint_amt := 0.0
var air_amt := 0.0
var t_ := 0.0
var ev_done := {}
var last_cycle := 0
var main_ref = null
var sway := Vector2.ZERO      # inércia da arma ao girar (mola)
var sway_v := Vector2.ZERO


func setup(c, skeleton: Skeleton) -> void:
    chr = c
    skel = skeleton
    chest = skel.find_bone("Chest")
    rest_inv = _rest_cs(chest).affine_inverse()
    sup = Spatial.new(); add_child(sup)
    muz = Spatial.new(); add_child(muz)
    flash = MeshInstance.new()
    var q := QuadMesh.new(); q.size = Vector2(0.3, 0.3)
    flash.mesh = q
    var m := SpatialMaterial.new()
    m.flags_unshaded = true; m.flags_transparent = true
    m.albedo_color = Color(1.0, 0.8, 0.35, 0.95)
    m.params_billboard_mode = SpatialMaterial.BILLBOARD_ENABLED
    m.params_cull_mode = SpatialMaterial.CULL_DISABLED
    flash.material_override = m
    flash.visible = false
    muz.add_child(flash)
    ik_r = _make_ik("UpperArm_R", "Hand_R", self)
    ik_l = _make_ik("UpperArm_L", "Hand_L", sup)


func _make_ik(root: String, tip: String, target: Spatial):
    var ik := SkeletonIK.new()
    ik.root_bone = root
    ik.tip_bone = tip
    ik.override_tip_basis = true
    ik.use_magnet = true
    ik.max_iterations = 6
    ik.min_distance = 0.002
    skel.add_child(ik)
    ik.target_node = ik.get_path_to(target)
    return ik


# pose de repouso (bind) de um osso no espaço do personagem
func _rest_cs(i: int) -> Transform:
    var t := Transform()
    var chain := []
    var b := i
    while b >= 0:
        chain.push_front(skel.get_bone_rest(b))
        b = skel.get_bone_parent(b)
    for x in chain:
        t = t * x
    return chr.global_transform.affine_inverse() * skel.global_transform * t


func equip(id: String, play_draw: bool = true) -> void:
    wid = id
    cls = str(Weapons.get_data(id).get("cls", id))
    data = Weapons.get_data(id)
    if gun != null:
        gun.queue_free()
        gun = null
    var inst = Weapons.make_model(id)
    if inst != null:
        gun = inst
        add_child(gun)
        gun.rotation = Vector3.ZERO
        # sombreamento simples (sem contorno): o material do glb já tem cor de vértice
        _set_unshadowed(gun)
    sup.translation = data["support"]
    muz.translation = data["muzzle"]
    if play_draw:
        state = "equip"
        state_t = 0.0
        emit_signal("sound", "draw")
    else:
        state = "idle"
    kick = 0.0
    kick_pump = 0.0
    set_ik(ik_on)


func _set_unshadowed(n: Node) -> void:
    if n is MeshInstance:
        n.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
    for c in n.get_children():
        _set_unshadowed(c)


func set_ik(on: bool) -> void:
    ik_on = on
    if ik_r == null:
        return
    if on:
        ik_r.start()
        if cls == "melee":
            ik_l.stop()           # arma branca: uma mão só, a outra fica solta
        else:
            ik_l.start()
    else:
        ik_r.stop(); ik_l.stop()


func hold_basis(pitch: float = 0.0) -> Basis:
    return Basis(Vector3(1, 0, 0), pitch)


func _process(delta: float) -> void:
    if skel == null or gun == null or not visible:
        return
    if chr.lod == 2 and chr.current != "death":      # bot longe: a arma fica parada na pose atual
        far_skip += delta
        if far_skip < 0.25:
            return
        delta = far_skip
        far_skip = 0.0
    if chr.current == "death":
        visible = false
        set_ik(false)
        return
    t_ += delta
    var d: Dictionary = data
    # estado atual → deslocamento (posição/rotação) e mão de apoio
    var pos: Vector3 = d["hold"]
    var pitch: float = d["hold_pitch"]
    var roll := 0.0
    var yaw := 0.0
    var sup_off := Vector3.ZERO
    var breathe: float = sin(t_ * 1.6) * 0.004
    pos.y += breathe
    # locomoção
    pos += _loco_offset()
    pitch += _loco_pitch()
    # inércia ao girar a câmera + balanço sincronizado com os passos
    var tv: float = chr.turn_vel
    sway_v += (Vector2(clamp(tv * 0.012, -0.06, 0.06), clamp(-chr.aim_pitch * 0.0, -1.0, 1.0)) - sway) * 60.0 * delta - sway_v * 11.0 * delta
    sway += sway_v * delta
    var sk: float = 1.0 - ads_k
    pos.x += sway.x * sk
    roll += sway.x * 1.5 * sk
    var ph: float = chr.step_phase * TAU
    pos.y += cos(ph * 2.0) * 0.012 * (run_amt + sprint_amt) * sk
    pos.x += sin(ph) * 0.008 * (run_amt + sprint_amt) * sk
    # recuo
    var k: float = kick
    var rec: float = d["recoil"]
    pos.z += k * 0.05 * rec
    pos.y += k * 0.012 * rec
    pitch += k * 0.10 * rec
    if cls == "shotgun":
        pitch += k * 0.10
    kick = max(kick - delta * (7.0 if cls == "rifle" else 5.0), 0.0)
    # estados
    if state != "idle":
        state_t += delta
        _events()
        var r: Array = _state_pose()
        pos += r[0]; pitch += r[1]; roll += r[2]; yaw += r[3]; sup_off += r[4]
    if ads_k > 0.001:
        # ao mirar, a arma vai para a frente do olho (câmera em 1ª pessoa) e acompanha a inclinação da câmera
        var eye := Vector3(0.13, 1.62, -0.12)
        var hold_ads := Vector3(0.17, 1.62 - float(d["muzzle"].y) - 0.03, -0.52)
        var pv: Vector3 = hold_ads - eye
        var yp: float = pv.y * cos(aim_pitch) - pv.z * sin(aim_pitch)
        var zp: float = pv.y * sin(aim_pitch) + pv.z * cos(aim_pitch)
        var target := Vector3(hold_ads.x, eye.y + yp, eye.z + zp)
        var ak: float = ads_k * ads_k * (3.0 - 2.0 * ads_k)
        pos = pos.linear_interpolate(target, ak)
        pitch = lerp(pitch, aim_pitch + float(d["hold_pitch"]) + k * 0.10 * rec, ak)
        roll = lerp(roll, 0.0, ak)
        sup_off = sup_off.linear_interpolate(Vector3.ZERO, ak)
    flash_t = max(flash_t - delta, 0.0)
    flash.visible = flash_t > 0.0

    var chest_now := _chest_cs()
    var base := Transform(Basis(Vector3(0, 1, 0), yaw) * Basis(Vector3(0, 0, 1), roll) * Basis(Vector3(1, 0, 0), pitch), pos)
    transform = chest_now * rest_inv * base
    sup.translation = d["support"] + sup_off
    # cotovelos
    if ik_r != null and ik_on:
        ik_r.magnet = skel.global_transform.affine_inverse().xform(chr.global_transform.xform(Vector3(0.45, 1.0, 0.1)))
        ik_l.magnet = skel.global_transform.affine_inverse().xform(chr.global_transform.xform(Vector3(-0.45, 1.0, 0.1)))


func _chest_cs() -> Transform:
    return chr.global_transform.affine_inverse() * skel.global_transform * skel.get_bone_global_pose(chest)


# deslocamento por locomoção (suave; run_amt/sprint_amt/air_amt vêm do personagem)
func _loco_offset() -> Vector3:
    var v := Vector3.ZERO
    if cls == "pistol":
        v += Vector3(0.0, -0.05, 0.03) * run_amt
        v += Vector3(0.02, -0.12, 0.0) * sprint_amt
    elif cls == "rifle":
        v += Vector3(-0.02, -0.07, 0.05) * run_amt
        v += Vector3(-0.04, -0.14, 0.08) * sprint_amt
    else:
        v += Vector3(-0.03, -0.06, 0.04) * run_amt
        v += Vector3(-0.06, -0.12, 0.06) * sprint_amt
    v.y += air_amt * 0.03
    return v


func _loco_pitch() -> float:
    var p := 0.0
    if cls == "pistol":
        p += -0.10 * run_amt + -0.3 * sprint_amt
    elif cls == "rifle":
        p += -0.12 * run_amt + -0.55 * sprint_amt
    else:
        p += -0.12 * run_amt + -0.50 * sprint_amt
    return p


# [pos, pitch, roll, yaw, sup_off] do estado atual
func _state_pose() -> Array:
    var t: float = state_t
    var z := Vector3.ZERO
    if state == "equip":
        var u: float = clamp(t / 0.35, 0.0, 1.0)
        var e: float = 1.0 - pow(1.0 - u, 3.0)
        if u >= 1.0:
            state = "idle"
        return [Vector3(0.0, -0.32 * (1.0 - e), 0.1 * (1.0 - e)), -0.9 * (1.0 - e), 0.0, 0.0, z]
    if state == "pump":                       # escopeta: bombeia depois de atirar
        var u2: float = clamp(t / 0.5, 0.0, 1.0)
        var s: float = sin(u2 * PI)
        if u2 >= 1.0:
            state = "idle"
        return [Vector3(0.0, 0.0, 0.0), 0.0, 0.0, 0.0, Vector3(0.0, 0.0, 0.14 * s)]
    if state == "reload":
        return _reload_pose(t)
    if state == "swing":
        return _swing_pose(t)
    return [z, 0.0, 0.0, 0.0, z]


const EVENTS := {
    "pistol": [[0.30, "mag_out"], [0.62, "mag_in"], [0.84, "slide"]],
    "rifle": [[0.30, "mag_out"], [0.64, "mag_in"], [0.88, "bolt"]],
}


func _events() -> void:
    if state == "reload":
        if cls == "shotgun":
            var total: float = float(data["reload"])
            var cyc: int = int(floor(state_t / total))
            var c: float = fmod(state_t, total) / total
            if c > 0.7 and not ev_done.has("c%d" % cyc):
                ev_done["c%d" % cyc] = true
                emit_signal("sound", "shell")
        else:
            var u: float = state_t / float(data["reload"])
            for e in EVENTS.get(cls, []):
                if u >= e[0] and not ev_done.has(e[1]):
                    ev_done[e[1]] = true
                    emit_signal("sound", e[1])
    elif state == "pump":
        if state_t >= 0.12 and not ev_done.has("pump"):
            ev_done["pump"] = true
            emit_signal("sound", "pump")


func _lerpk(keys: Array, t: float):
    # keys: [[t, pos(Vector3), pitch, roll, yaw, sup(Vector3)], ...]
    if t <= keys[0][0]:
        return keys[0]
    for i in range(keys.size() - 1):
        var a = keys[i]
        var b = keys[i + 1]
        if t <= b[0]:
            var u: float = (t - a[0]) / max(b[0] - a[0], 0.0001)
            u = u * u * (3.0 - 2.0 * u)
            return [t, a[1].linear_interpolate(b[1], u), lerp(a[2], b[2], u), lerp(a[3], b[3], u), lerp(a[4], b[4], u), a[5].linear_interpolate(b[5], u)]
    return keys[keys.size() - 1]


func reload_length() -> float:
    if cls == "shotgun":
        return 0.0
    return float(data["reload"])


func _reload_pose(t: float) -> Array:
    var z := Vector3.ZERO
    var total: float = float(data["reload"])
    var u: float = t / total
    var keys: Array
    if cls == "pistol":
        # inclina a arma, mão esquerda desce ao cinto, tira o pente, coloca outro, desliza
        keys = [
            [0.0, z, 0.0, 0.0, 0.0, z],
            [0.18, Vector3(0.02, -0.04, 0.03), 0.25, 0.5, -0.1, Vector3(-0.02, -0.04, 0.0)],
            [0.32, Vector3(0.02, -0.05, 0.04), 0.35, 0.6, -0.1, Vector3(-0.08, -0.22, 0.08)],
            [0.52, Vector3(0.02, -0.05, 0.04), 0.35, 0.6, -0.1, Vector3(-0.06, -0.20, 0.02)],
            [0.72, Vector3(0.02, -0.05, 0.04), 0.30, 0.55, -0.1, Vector3(-0.02, -0.06, 0.0)],
            [0.86, Vector3(0.01, -0.02, 0.02), 0.1, 0.1, 0.0, Vector3(-0.02, 0.0, 0.1)],
            [1.0, z, 0.0, 0.0, 0.0, z]]
    elif cls == "rifle":
        # arma sobe e vira de lado, mão esquerda puxa o pente e o troca, puxa o ferrolho
        keys = [
            [0.0, z, 0.0, 0.0, 0.0, z],
            [0.14, Vector3(0.0, 0.02, 0.05), 0.2, -0.45, 0.15, Vector3(0.0, -0.02, 0.0)],
            [0.30, Vector3(0.0, 0.02, 0.05), 0.2, -0.45, 0.15, Vector3(0.03, -0.18, 0.10)],
            [0.48, Vector3(0.0, 0.02, 0.05), 0.2, -0.45, 0.15, Vector3(0.0, -0.28, 0.12)],
            [0.66, Vector3(0.0, 0.02, 0.05), 0.2, -0.45, 0.15, Vector3(0.0, -0.04, 0.0)],
            [0.82, Vector3(0.0, 0.0, 0.04), 0.1, -0.2, 0.05, Vector3(0.0, 0.05, 0.16)],
            [0.9, Vector3(0.0, 0.0, 0.04), 0.1, -0.2, 0.05, Vector3(0.0, 0.05, 0.05)],
            [1.0, z, 0.0, 0.0, 0.0, z]]
    else:
        # escopeta: inclina a arma e, a cada cartucho, a mão esquerda vai ao bolso e coloca no carregador
        var tilt: float = clamp(t / 0.22, 0.0, 1.0)
        tilt = tilt * tilt * (3.0 - 2.0 * tilt)
        var c: float = fmod(t, total) / total
        var sp := Vector3.ZERO
        if c < 0.4:
            sp = Vector3(0.0, -0.04, 0.02).linear_interpolate(Vector3(-0.06, -0.20, 0.16), c / 0.4)
        elif c < 0.8:
            sp = Vector3(-0.06, -0.20, 0.16).linear_interpolate(Vector3(-0.01, -0.03, 0.10), (c - 0.4) / 0.4)
        else:
            sp = Vector3(-0.01, -0.03, 0.10).linear_interpolate(Vector3(0.0, -0.04, 0.02), (c - 0.8) / 0.2)
        return [Vector3(0.0, -0.03, 0.06) * tilt, 0.55 * tilt, 0.35 * tilt, 0.0, sp]
    var r = _lerpk(keys, u)
    return [r[1], r[2], r[3], r[4], r[5]]


# ---------------------------------------------------------------- chamadas do jogo
var swing_len := 0.5
var swing_style := "slash"
var swing_side := 1.0


func on_swing(style: String, length: float) -> void:
    state = "swing"
    state_t = 0.0
    swing_len = max(length * 0.9, 0.2)
    swing_style = style
    swing_side = -swing_side if style == "slash" else 1.0
    ev_done.clear()


func _swing_pose(t: float) -> Array:
    var u: float = t / swing_len
    if u >= 1.0:
        state = "idle"
        return [Vector3.ZERO, 0.0, 0.0, 0.0, Vector3.ZERO]
    var z := Vector3.ZERO
    var s: float = swing_side
    var keys: Array
    match swing_style:
        "smash":
            keys = [[0.0, z, 0.0, 0.0, 0.0, z], [0.36, Vector3(0.0, 0.26, 0.12), 1.25, 0.0, 0.0, z],
                [0.55, Vector3(0.0, -0.14, -0.30), -0.65, 0.0, 0.0, z], [0.7, Vector3(0.0, -0.12, -0.28), -0.55, 0.0, 0.0, z], [1.0, z, 0.0, 0.0, 0.0, z]]
        "stab":
            keys = [[0.0, z, 0.0, 0.0, 0.0, z], [0.3, Vector3(0.02, 0.0, 0.26), 0.0, 0.0, 0.0, z],
                [0.48, Vector3(0.0, 0.0, -0.42), 0.0, 0.0, 0.0, z], [0.62, Vector3(0.0, 0.0, -0.40), 0.0, 0.0, 0.0, z], [1.0, z, 0.0, 0.0, 0.0, z]]
        _:
            keys = [[0.0, z, 0.0, 0.0, 0.0, z], [0.28, Vector3(0.12 * s, 0.08, 0.14), 0.3, 0.6 * s, -0.9 * s, z],
                [0.5, Vector3(-0.12 * s, -0.02, -0.2), -0.1, -0.4 * s, 0.9 * s, z], [0.64, Vector3(-0.11 * s, -0.02, -0.18), -0.1, -0.35 * s, 0.8 * s, z], [1.0, z, 0.0, 0.0, 0.0, z]]
    var r = _lerpk(keys, u)
    return [r[1], r[2], r[3], r[4], r[5]]


func on_fire() -> void:
    kick = 1.0
    flash_t = 0.05
    flash.rotation.z = randf() * TAU
    flash.scale = Vector3.ONE * (float(data["flash"]) / 0.15)
    if cls == "shotgun" and bool(data.get("pump", true)):
        state = "pump"
        state_t = -0.22
        ev_done.clear()


func start_reload() -> void:
    state = "reload"
    state_t = 0.0
    ev_done.clear()


func start_shell() -> void:        # escopeta: um cartucho por ciclo
    state = "reload"
    state_t = 0.0


func cancel() -> void:
    ev_done.clear()
    state = "idle"
    state_t = 0.0


func muzzle_global() -> Vector3:
    return muz.global_transform.origin
