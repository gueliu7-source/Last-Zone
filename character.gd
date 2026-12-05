extends Spatial
# Carrega um personagem .glb, ajusta o tamanho, aplica cel shading + contorno preto
# e controla as animações (idle / run / shoot / death).

const CEL_SHADER = preload("res://cel.shader")
const AnimExtra = preload("res://anim_extra.gd")
const CharGen = preload("res://char_gen.gd")
const OUTLINE_SHADER = preload("res://outline.shader")
const Platform = preload("res://platform.gd")

const ALIASES = {
    "idle": ["idle", "Idle", "IDLE", "stand", "Stand"],
    "run": ["run", "Run", "RUN", "walk", "Walk", "WALK"],
    "shoot": ["shoot", "Shoot", "SHOOT", "fire", "Fire", "attack", "Attack"],
    "death": ["death", "Death", "DEATH", "die", "Die"],
    "sprint": ["sprint"], "jump": ["jump"], "fall": ["fall"], "land": ["land"]
}

var model_root = null
var anim = null
var cels: Array = []
var outlines: Array = []     # [cel_material, outline_material]
var lod := 0                 # 0 perto (contorno + animação), 1 médio (sem contorno), 2 longe (sem contorno, animação parada)
var current := ""
var lock := 0.0
var rig = null               # arma na mão (weapon_rig.gd)
var skeleton: Skeleton = null
const WeaponRig = preload("res://weapon_rig.gd")


# Retorna false se o arquivo não existir (aí o jogo usa o boneco simples).
func setup(path: String, height: float, yaw_deg: float, outline_world: float) -> bool:
    if path.begins_with("gen://"):
        model_root = CharGen.build(path.substr(6))
    else:
        if not ResourceLoader.exists(path):
            return false
        var res = load(path)
        if res == null or not (res is PackedScene):
            return false
        model_root = res.instance()
    add_child(model_root)
    model_root.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)

    # Mede o modelo e ajusta para a altura desejada, com os pés no chão
    var acc: Array = []
    _measure(model_root, acc)
    var s: float = 1.0
    var foot: float = 0.0
    if not acc.empty():
        var box: AABB = acc[0]
        if box.size.y > 0.001:
            s = height / box.size.y
            foot = -box.position.y * s
    model_root.scale = Vector3(s, s, s)
    model_root.translation = Vector3(0.0, foot, 0.0)

    _style(model_root, outline_world / s)
    anim = _find_anim(model_root)
    AnimExtra.apply(anim)
    if anim != null:
        anim.playback_process_mode = AnimationPlayer.ANIMATION_PROCESS_MANUAL
    skeleton = _find_skel(model_root)
    play("idle")
    return true


func _measure(node: Node, acc: Array) -> void:
    if node is MeshInstance and node.mesh != null:
        var rel: Transform = global_transform.affine_inverse() * node.global_transform
        var b: AABB = rel.xform(node.get_aabb())
        if acc.empty():
            acc.append(b)
        else:
            acc[0] = acc[0].merge(b)
    for c in node.get_children():
        _measure(c, acc)


func _style(node: Node, outline_width: float) -> void:
    if node is MeshInstance and node.mesh != null:
        node.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_ON
        for i in range(node.mesh.get_surface_count()):
            var orig = node.get_active_material(i)
            var cel := ShaderMaterial.new()
            cel.shader = CEL_SHADER
            if orig != null and orig is SpatialMaterial:
                cel.set_shader_param("tint", orig.albedo_color)
                if orig.albedo_texture != null:
                    cel.set_shader_param("albedo_tex", orig.albedo_texture)
            var ol := ShaderMaterial.new()
            ol.shader = OUTLINE_SHADER
            if Platform.OUTLINES:
                cel.next_pass = ol
            outlines.append([cel, ol])
            node.set_surface_material(i, cel)
            cels.append(cel)
    for c in node.get_children():
        _style(c, outline_width)


var _rich := -1.0


func set_rich(v: float) -> void:
    if v == _rich:
        return
    _rich = v
    for m in cels:
        m.set_shader_param("rich", v)


var _fog_k := Vector3(-1, -1, -1)


func set_fog(col: Color, a: float, b: float) -> void:
    var k := Vector3(col.r + col.g + col.b, a, b)
    if k == _fog_k:
        return
    _fog_k = k
    var v := Vector3(col.r, col.g, col.b)
    for e in outlines:
        for m in e:
            m.set_shader_param("fog_color", v)
            m.set_shader_param("fog_a", a)
            m.set_shader_param("fog_b", b)


func set_lod(l: int) -> void:
    if l == lod or lod == -1 or current == "death":
        return
    lod = l
    if rig != null:
        rig.set_ik(l == 0 and current != "death")
    for e in outlines:
        e[0].next_pass = e[1] if (l == 0 and Platform.OUTLINES) else null
    if anim != null and current != "death":
        if l >= 2:
            anim.advance(0.03)      # aplica a pose atual antes de pausar (senão fica em T)
        anim.playback_active = (l < 2)


func _find_skel(node: Node):
    if node is Skeleton:
        return node
    for c in node.get_children():
        var r = _find_skel(c)
        if r != null:
            return r
    return null


# Coloca uma arma na mão do personagem (cria o rig na primeira vez)
func equip_weapon(id: String, draw: bool = true) -> void:
    if skeleton == null:
        return
    if rig == null:
        rig = WeaponRig.new()
        add_child(rig)
        rig.setup(self, skeleton)
        rig.set_ik(lod == 0)
    rig.equip(id, draw)


func _find_anim(node: Node):
    if node is AnimationPlayer:
        return node
    for c in node.get_children():
        var r = _find_anim(c)
        if r != null:
            return r
    return null


func _resolve(action: String) -> String:
    if anim == null:
        return ""
    for n in ALIASES.get(action, [action]):
        if anim.has_animation(n):
            return n
    # Sem animação chamada "idle": usa a primeira que existir
    if action == "idle":
        var list = anim.get_animation_list()
        if list.size() > 0:
            return list[0]
    return ""


func has_anim(action: String) -> bool:
    return _resolve(action) != ""


func play(action: String) -> void:
    if anim == null or lock > 0.0 or action == current:
        return
    var n: String = _resolve(action)
    if n == "":
        return
    if action == "idle" or action == "run" or action == "sprint" or action == "fall" or action == "skydive":
        anim.get_animation(n).loop = true
    var blend := 0.22
    if action == "jump": blend = 0.06
    elif action == "fall" or action == "skydive": blend = 0.25
    elif action == "sprint": blend = 0.12
    anim.play(n, blend)
    current = action


var air_t := 0.0
var was_air := false
var jumped := false

# Escolhe a animação de locomoção: idle / run / sprint / jump / fall / land
func locomote(moving: bool, sprinting: bool, on_floor: bool, vy: float, delta: float) -> void:
    if current == "death":
        return
    if rig != null:
        rig.run_amt = move_toward(rig.run_amt, 1.0 if (moving and not sprinting) else 0.0, delta * 6.0)
        rig.sprint_amt = move_toward(rig.sprint_amt, 1.0 if (moving and sprinting) else 0.0, delta * 6.0)
        rig.air_amt = move_toward(rig.air_amt, 0.0 if (on_floor and vy < 1.5) else 1.0, delta * 8.0)
    on_floor = on_floor and vy < 1.5      # subindo = não está no chão (evita piscar ao pular)
    if on_floor:
        if was_air:
            was_air = false
            if air_t > 0.45 and lock <= 0.0:
                play_once("land")
            elif lock <= 0.0 and (current == "jump" or current == "fall"):
                current = ""
        air_t = 0.0
        jumped = false
        if lock > 0.0:
            return
        if moving:
            play("sprint" if sprinting and has_anim("sprint") else "run")
        else:
            play("idle")
    else:
        air_t += delta
        if air_t < 0.03:
            return
        was_air = air_t > 0.12 or was_air
        if lock > 0.0 and current != "land":
            return
        if vy > 1.5 and not jumped and air_t < 0.4 and has_anim("jump"):
            jumped = true
            lock = 0.0
            was_air = true
            play("jump")
        elif air_t > 0.2 and current != "fall" and (current != "jump" or vy < -1.0 or (anim != null and not anim.is_playing())):
            lock = 0.0
            play("fall")


# ---- movimento do corpo todo (inclinação, reação a tiro, amassar ao pousar) ----
var lean_x := 0.0
var lean_z := 0.0
var flinch := 0.0
var flinch_dir := 1.0
var squash := 0.0
var turn_roll := 0.0


# local_vel: velocidade no espaço do personagem (frente = -z). turn_rate: rad/s de giro.
func body_fx(delta: float, local_vel: Vector3, turn_rate: float, on_floor: bool, yaw_local: float = 0.0) -> void:
    if current == "death":
        rotation = Vector3(0.0, yaw_local, 0.0)
        scale = Vector3.ONE
        return
    turn_vel = lerp(turn_vel, turn_rate, min(delta * 8.0, 1.0))
    var k: float = min(delta * 9.0, 1.0)
    var fwd: float = clamp(-local_vel.z / 11.0, -1.0, 1.0)
    var side: float = clamp(local_vel.x / 11.0, -1.0, 1.0)
    if not on_floor:
        fwd *= 0.4
        side *= 0.4
    lean_x = lerp(lean_x, -fwd * 0.10, k)                   # inclina para a frente ao correr
    lean_z = lerp(lean_z, -side * 0.12, k)                  # inclina para o lado ao andar de lado
    turn_roll = lerp(turn_roll, clamp(-turn_rate * 0.02, -0.08, 0.08), min(delta * 6.0, 1.0))
    flinch = max(flinch - delta * 4.5, 0.0)
    squash = max(squash - delta * 5.0, 0.0)
    var f: float = sin(flinch * PI) * flinch
    var wob: float = sin(flinch * 22.0) * flinch * 0.03
    rotation = Vector3(lean_x + f * 0.22, yaw_local, lean_z + turn_roll + wob * flinch_dir)
    var sq: float = sin(squash * PI * 0.5) * squash
    scale = Vector3(1.0 + sq * 0.07, 1.0 - sq * 0.12, 1.0 + sq * 0.07)


func hit_react(side: float = 1.0) -> void:
    flinch = 1.0
    flinch_dir = side


func land_squash(strength: float) -> void:
    squash = clamp(strength, 0.0, 1.0)


func play_once(action: String) -> void:
    if anim == null:
        return
    # Atirando correndo: mantém a corrida (os braços já estão na posição de tiro)
    if action == "shoot" and (current == "run" or current == "sprint"):
        return
    var n: String = _resolve(action)
    if n == "":
        return
    var a = anim.get_animation(n)
    a.loop = false
    if action == "death":
        anim.playback_active = true
        lod = -1   # morto: nunca mais pausa a animação
    anim.play(n, 0.05)
    current = action
    lock = a.length
    if action == "death":
        lock = 99999.0


func _process(delta: float) -> void:
    if lock > 0.0 and lock < 90000.0:
        lock -= delta
        if lock <= 0.0:
            current = ""
    if anim != null and skeleton != null and anim.playback_active:
        anim.advance(delta)          # animação manual: a camada procedural entra por cima, sem acumular
        _apply_fx(delta)


# ---- camada procedural (corpo acompanha a mira, torção da corrida, giro com atraso) ----
var aim_pitch := 0.0          # inclinação da câmera (+ = olhando para cima); o jogador atualiza todo quadro
var aim_w := 1.0
var turn_vel := 0.0
var step_phase := 0.0         # 0..1 do ciclo de passos
var _fx := {}
var _bidx := {}
var _runk := 0.0
const FX_BONES := ["Hips", "Spine", "Chest", "Neck", "Head"]


func _apply_fx(delta: float) -> void:
    if current == "death" or lod >= 2:
        return
    if _bidx.empty():
        for b in FX_BONES:
            _bidx[b] = skeleton.find_bone(b)
    var running: bool = current == "run" or current == "sprint"
    _runk = move_toward(_runk, (1.0 if running else 0.0), delta * 6.0)
    if running and anim.current_animation_length > 0.0:
        step_phase = anim.current_animation_position / anim.current_animation_length
    var p: float = clamp(aim_pitch, -1.2, 1.2) * 57.3 * aim_w
    var sp: float = 1.7 if current == "sprint" else 1.0
    var tw: float = sin(step_phase * TAU) * 4.5 * sp * _runk
    var tl: float = clamp(turn_vel * 0.9, -7.0, 7.0)
    var bounce: float = cos(step_phase * TAU * 2.0) * 1.2 * _runk
    var tg := {
        "Hips": Vector3(0.0, -tw * 0.6, 0.0),
        "Spine": Vector3(-p * 0.22 + bounce, tw * 0.5 + tl * 0.25, 0.0),
        "Chest": Vector3(-p * 0.30 - bounce, tw * 0.6 + tl * 0.35, 0.0),
        "Neck": Vector3(-p * 0.18, -tw * 0.3, 0.0),
        "Head": Vector3(-p * 0.25, -tw * 0.5 - tl * 0.3, 0.0)}
    var k: float = min(delta * 10.0, 1.0)
    for b in FX_BONES:
        var i: int = _bidx[b]
        if i < 0:
            continue
        var cur: Vector3 = _fx.get(b, Vector3.ZERO).linear_interpolate(tg[b], k)
        _fx[b] = cur
        var pose: Transform = skeleton.get_bone_pose(i)
        skeleton.set_bone_pose(i, Transform(Basis(Vector3(deg2rad(cur.x), deg2rad(cur.y), deg2rad(cur.z))) * pose.basis, pose.origin))


# Cor de variação para os bots não ficarem todos iguais (mistura leve com a cor original)
func set_tint(c: Color) -> void:
    for m in cels:
        var base = m.get_shader_param("tint")
        if base == null:
            base = Color(1, 1, 1, 1)
        m.set_shader_param("tint", base.linear_interpolate(c, 0.25))


func set_flash(v: float) -> void:
    for m in cels:
        m.set_shader_param("flash", v)


func set_dark(v: float) -> void:
    for m in cels:
        m.set_shader_param("dark", v)
