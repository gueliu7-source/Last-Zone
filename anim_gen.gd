extends Reference
# Animações do zero, calculadas em código (esqueleto de 25 ossos do char_gen.gd).
# Cada pose é um dicionário osso → ângulos de Euler (graus, absolutos). Ossos não citados ficam na pose-base.
# Convenções deste esqueleto: Hips/Spine X+ = inclina para a frente; UpperLeg X− = perna à frente; LowerLeg X+ = joelho dobra;
# UpperArm X− = braço à frente (com o braço pendurado), Z ∓ = pendura/abre (L: −, R: +); LowerArm Y (L −, R +) = dobra o cotovelo.

const ARM_K := 1.45
const FPS := 30.0
const ARM_AX := {"UpperArm_L": Vector3(1, 0, 0), "LowerArm_L": Vector3(1, 0, 0), "Hand_L": Vector3(1, 0, 0),
    "UpperArm_R": Vector3(1, 0, 0), "LowerArm_R": Vector3(1, 0, 0), "Hand_R": Vector3(1, 0, 0)}


static func V(x: float = 0.0, y: float = 0.0, z: float = 0.0) -> Vector3:
    return Vector3(x, y, z)


static func base() -> Dictionary:
    return {
        "Hips": V(), "Spine": V(), "Chest": V(), "Neck": V(), "Head": V(),
        "UpperArm_L": V(0, 0, -72), "UpperArm_R": V(0, 0, 72), "LowerArm_L": V(0, -22, 0), "LowerArm_R": V(0, 22, 0),
        "Hand_L": V(), "Hand_R": V(),
        "UpperLeg_L": V(0, 0, 2.5), "UpperLeg_R": V(0, 0, -2.5), "LowerLeg_L": V(), "LowerLeg_R": V(),
        "Foot_L": V(), "Foot_R": V(), "Toes_L": V(), "Toes_R": V(),
        "Clavicle_L": V(), "Clavicle_R": V(),
        "Fingers_L": V(0, 0, -26), "Fingers_R": V(0, 0, 26), "Thumb_L": V(0, 0, -8), "Thumb_R": V(0, 0, 8)}


static func mix(a: Dictionary, b: Dictionary) -> Dictionary:
    var d := a.duplicate()
    for k in b:
        d[k] = b[k]
    return d


# ---------------------------------------------------------------- poses
# retorna [pose, hips_dy, hips_dz]
static func idle(u: float) -> Array:
    var t := u * TAU
    var b := sin(t)
    var p := mix(base(), {
        "Hips": V(0.8 * b, 2.0 * sin(t), 1.5 * sin(t)),
        "Spine": V(1.2 * b, 0.8 * sin(t + 1.0), -0.6 * sin(t)),
        "Chest": V(1.0 * b, 1.5 * sin(t + 0.8), 0.0),
        "Head": V(-1.2 * b + 1.2 * sin(2.0 * t), 6.0 * sin(t + 1.2), 1.2 * sin(t)),
        "UpperArm_L": V(1.0 * sin(t + 0.5), 0, -72 + 1.5 * b), "UpperArm_R": V(-1.0 * sin(t + 0.5), 0, 72 - 1.5 * b),
        "LowerArm_L": V(0, -22 - 3.0 * b, 0), "LowerArm_R": V(0, 22 + 3.0 * b, 0),
        "UpperLeg_L": V(-1.5, 0, 2.5 + sin(t)), "UpperLeg_R": V(-1.5, 0, -2.5 + sin(t)),
        "LowerLeg_L": V(3, 0, 0), "LowerLeg_R": V(3, 0, 0),
        "Neck": V(-0.6 * b, 3.0 * sin(t + 1.0), 0.0),
        "Clavicle_L": V(0, 0, 1.4 * b), "Clavicle_R": V(0, 0, -1.4 * b),
        "Fingers_L": V(0, 0, -26 - 3.0 * b), "Fingers_R": V(0, 0, 26 + 3.0 * b),
        "Thumb_L": V(0, 0, -8 - 1.5 * b), "Thumb_R": V(0, 0, 8 + 1.5 * b)})
    return [p, 0.006 * b, 0.0]


static func _leg(ph: float, k: Dictionary) -> Array:
    var s := sin(TAU * ph)
    var c := cos(TAU * ph)
    var thigh: float = -k["th"] * s - k["th0"]
    var knee: float = k["k0"] + k["k1"] * pow(max(0.0, c), 1.3)
    var foot: float = clamp(-(thigh + knee) * 0.5, -30.0, 30.0)
    return [thigh, knee, foot]


const RUN := {"th": 36.0, "th0": 4.0, "k0": 14.0, "k1": 72.0, "arm": 34.0, "flex": 62.0, "lean": 8.0, "drop": 0.03, "bounce": 0.028}
const SPRINT := {"th": 52.0, "th0": 6.0, "k0": 22.0, "k1": 98.0, "arm": 50.0, "flex": 92.0, "lean": 18.0, "drop": 0.06, "bounce": 0.04}


static func run(u: float, k: Dictionary) -> Array:
    var l := _leg(u, k)
    var r := _leg(u + 0.5, k)
    var s := sin(TAU * u)
    var c := cos(TAU * u)
    var lean: float = k["lean"]
    var p := mix(base(), {
        "Hips": V(lean, 0, 2.0 * s),
        "Spine": V(lean * 0.4, 0, -1.5 * s),
        "Chest": V(lean * 0.2, 0, 0),
        "Neck": V(-lean * 0.5, 0, 0),
        "Head": V(-lean * 0.7, 0, 0),
        "UpperArm_L": V(k["arm"] * s, 0, -68), "UpperArm_R": V(-k["arm"] * s, 0, 68),
        "LowerArm_L": V(0, -(k["flex"] + 14.0 * c), 0), "LowerArm_R": V(0, k["flex"] - 14.0 * c, 0),
        "UpperLeg_L": V(l[0], 0, 2.0), "UpperLeg_R": V(r[0], 0, -2.0),
        "LowerLeg_L": V(l[1], 0, 0), "LowerLeg_R": V(r[1], 0, 0),
        "Foot_L": V(l[2], 0, 0), "Foot_R": V(r[2], 0, 0),
        "Toes_L": V(-max(0.0, l[0] + l[1] + l[2]) * 0.9, 0, 0), "Toes_R": V(-max(0.0, r[0] + r[1] + r[2]) * 0.9, 0, 0),
        "Clavicle_L": V(0, -0.14 * k["arm"] * s, 1.5 * c), "Clavicle_R": V(0, -0.14 * k["arm"] * s, -1.5 * c),
        "Fingers_L": V(0, 0, -(40.0 + 0.4 * k["flex"])), "Fingers_R": V(0, 0, 40.0 + 0.4 * k["flex"]),
        "Thumb_L": V(0, 0, -14), "Thumb_R": V(0, 0, 14)})
    # torção da coluna: ombros contra quadril, cabeça estabilizada
    p["Hips"] = V(lean, 0.08 * k["arm"] * s, 2.0 * s)
    p["Spine"] = V(lean * 0.4, -0.06 * k["arm"] * s, -1.5 * s)
    p["Chest"] = V(lean * 0.2, -0.10 * k["arm"] * s, 0)
    p["Head"] = V(-lean * 0.7, 0.12 * k["arm"] * s, 0)
    var dy: float = -k["drop"] + k["bounce"] * cos(2.0 * TAU * u + 0.3)
    return [p, dy, 0.0]


static func shoot(t: float) -> Array:
    var r: float = max(0.0, 1.0 - abs(t - 0.05) / 0.16)
    var p: Dictionary = idle(0.0)[0]
    p = mix(p, {"Spine": V(-3.0 * r), "Chest": V(-4.0 * r, 1.5 * r, 0), "Head": V(2.5 * r), "Hips": V(-1.5 * r)})
    return [p, 0.0, -0.012 * r]


# poses por chaves com suavização entre elas: keys = [[t, pose_dict, dy, dz], ...]
static func keyed(keys: Array, t: float) -> Array:
    if t <= keys[0][0]:
        return [mix(base(), keys[0][1]), keys[0][2], keys[0][3]]
    for i in range(keys.size() - 1):
        var a: Array = keys[i]
        var b: Array = keys[i + 1]
        if t <= b[0]:
            var u: float = (t - a[0]) / max(b[0] - a[0], 0.0001)
            u = u * u * (3.0 - 2.0 * u)
            var pa := mix(base(), a[1])
            var pb := mix(base(), b[1])
            var out := {}
            for bone in pa:
                out[bone] = (pa[bone] as Vector3).linear_interpolate(pb[bone], u)
            return [out, lerp(a[2], b[2], u), lerp(a[3], b[3], u)]
    var last: Array = keys[keys.size() - 1]
    return [mix(base(), last[1]), last[2], last[3]]


static func legs(lu: float, ll: float, ru: float, rl: float) -> Dictionary:
    var fl: float = clamp(-(lu + ll) * 0.4, -30, 30)
    var fr: float = clamp(-(ru + rl) * 0.4, -30, 30)
    return {"UpperLeg_L": V(lu, 0, 3), "LowerLeg_L": V(ll), "UpperLeg_R": V(ru, 0, -3), "LowerLeg_R": V(rl),
        "Foot_L": V(fl), "Foot_R": V(fr),
        "Toes_L": V(-max(0.0, lu + ll + fl) * 0.5), "Toes_R": V(-max(0.0, ru + rl + fr) * 0.5)}


static func jump(t: float) -> Array:
    var crouch := mix(legs(-32, 58, -32, 58), {"Hips": V(12), "Spine": V(6), "Head": V(-10),
        "UpperArm_L": V(32, 0, -62), "UpperArm_R": V(32, 0, 62), "LowerArm_L": V(0, -25, 0), "LowerArm_R": V(0, 25, 0)})
    var launch := mix(legs(4, 6, 4, 6), {"Hips": V(-2), "Spine": V(-3), "Chest": V(-3), "Head": V(-5),
        "UpperArm_L": V(-50, 0, -62), "UpperArm_R": V(-50, 0, 62), "LowerArm_L": V(0, -30, 0), "LowerArm_R": V(0, 30, 0)})
    var tuck := mix(legs(-52, 78, -30, 58), {"Hips": V(8), "Spine": V(2), "Chest": V(-3), "Head": V(-6),
        "UpperArm_L": V(-30, 0, -60), "UpperArm_R": V(-30, 0, 60), "LowerArm_L": V(0, -40, 0), "LowerArm_R": V(0, 40, 0)})
    return keyed([[0.0, {}, 0.0, 0.0], [0.09, crouch, -0.15, 0.0], [0.2, launch, 0.04, 0.0], [0.38, tuck, 0.0, 0.0], [0.55, tuck, 0.01, 0.0]], t)


static func fall(u: float) -> Array:
    var s := sin(TAU * u)
    var p := mix(base(), mix(legs(-14 + 6 * s, 30 - 6 * s, 8 - 6 * s, 24 + 6 * s), {
        "Hips": V(5, 0, 2.0 * s), "Spine": V(2), "Head": V(-6),
        "UpperArm_L": V(-18 + 8 * s, 0, -48), "UpperArm_R": V(-18 - 8 * s, 0, 48),
        "LowerArm_L": V(0, -35, 0), "LowerArm_R": V(0, 35, 0)}))
    return [p, 0.006 * s, 0.0]


static func land(t: float) -> Array:
    var tuck := mix(legs(-52, 78, -30, 58), {"Hips": V(8), "UpperArm_L": V(-30, 0, -60), "UpperArm_R": V(-30, 0, 60)})
    var deep := mix(legs(-50, 98, -46, 94), {"Hips": V(22), "Spine": V(10), "Head": V(-16),
        "UpperArm_L": V(-45, 0, -62), "UpperArm_R": V(-45, 0, 62), "LowerArm_L": V(0, -40, 0), "LowerArm_R": V(0, 40, 0)})
    var rise := mix(legs(-22, 44, -22, 44), {"Hips": V(10), "Spine": V(3), "Head": V(-8)})
    return keyed([[0.0, tuck, 0.0, 0.0], [0.08, deep, -0.24, 0.0], [0.22, rise, -0.08, 0.0], [0.38, {}, 0.0, 0.0]], t)


static func skydive(u: float) -> Array:
    var s := sin(TAU * u)
    var arms := {"UpperArm_L": V(0, 40, 0), "UpperArm_R": V(0, -40, 0), "LowerArm_L": V(0, 0, 80), "LowerArm_R": V(0, 0, -80)}
    var p := mix(base(), mix(arms, mix(legs(-12, 26, -8, 22), {
        "UpperLeg_L": V(-12 - 3 * s, 0, 9 + 2 * s), "UpperLeg_R": V(-8 + 3 * s, 0, -9 - 2 * s),
        "Spine": V(-6), "Chest": V(-8), "Head": V(-18 - 2 * s, 3 * s, 0)})))
    p["UpperArm_L"] = V(0, 40 - 4 * s, 3 * s)
    p["UpperArm_R"] = V(0, -40 + 4 * s, -3 * s)
    return [p, 0.01 * s, 0.0]


static func death(t: float) -> Array:
    var hit := {"Hips": V(-4), "Spine": V(-8), "Chest": V(-12), "Head": V(10), "UpperArm_L": V(-20, 0, -50), "UpperArm_R": V(-20, 0, 50)}
    var buckle := mix(legs(-38, 80, -30, 70), {"Hips": V(14), "Spine": V(10), "Chest": V(6), "Head": V(12),
        "UpperArm_L": V(-10, 0, -45), "UpperArm_R": V(-10, 0, 45)})
    var fallb := mix(legs(-12, 50, -6, 40), {"Hips": V(-48), "Spine": V(-10), "Chest": V(-8), "Head": V(-8),
        "UpperArm_L": V(10, 0, -35), "UpperArm_R": V(10, 0, 35)})
    var lie := mix(legs(-4, 12, -2, 8), {"Hips": V(-88), "Spine": V(-2), "Head": V(-4),
        "UpperArm_L": V(18, 0, -28), "UpperArm_R": V(12, 0, 34), "LowerArm_L": V(0, -12, 0), "LowerArm_R": V(0, 10, 0)})
    return keyed([[0.0, {}, 0.0, 0.0], [0.12, hit, 0.0, -0.03], [0.5, buckle, -0.30, -0.05], [0.95, fallb, -0.52, -0.2], [1.3, lie, -0.71, -0.26], [1.5, lie, -0.72, -0.26]], t)


# ---------------------------------------------------------------- montagem
static func _make(sk: Skeleton, length: float, loop: bool, fn: FuncRef, extra: Array = []) -> Animation:
    var a := Animation.new()
    a.length = length
    a.loop = loop
    var n := int(round(length * FPS))
    var names: Array = base().keys()
    for bone in names:
        var bi: int = sk.find_bone(bone)
        if bi < 0:
            continue
        var ti := a.add_track(Animation.TYPE_TRANSFORM)
        a.track_set_path(ti, NodePath("Skeleton:" + bone))
        var sc := Vector3.ONE
        if ARM_AX.has(bone):
            var ax: Vector3 = ARM_AX[bone]
            var kk: float = ARM_K if (bone.begins_with("UpperArm") or bone.begins_with("LowerArm")) else 1.0 / ARM_K
            sc = Vector3.ONE + ax * (kk - 1.0)
        for k in range(n + 1):
            var u: float = float(k) / float(n)
            var t: float = u * length
            var r: Array = fn.call_func(u if k < n or not loop else 0.0, t)
            var e: Vector3 = r[0][bone]
            var loc := Vector3.ZERO      # a pose é relativa ao repouso do osso
            if bone == "Hips":
                loc += Vector3(0, r[1], r[2])
            a.track_insert_key(ti, t, {"location": loc, "rotation": Quat(Basis(Vector3(deg2rad(e.x), deg2rad(e.y), deg2rad(e.z)))), "scale": sc})
    return a


var _k := {}


func _f_idle(u, _t): return idle(u)
func _f_run(u, _t): return run(u, RUN)
func _f_sprint(u, _t): return run(u, SPRINT)
func _f_shoot(_u, t): return shoot(t)
func _f_jump(_u, t): return jump(t)
func _f_fall(u, _t): return fall(u)
func _f_land(_u, t): return land(t)
func _f_sky(u, _t): return skydive(u)
func _f_death(_u, t): return death(t)


static func install(ap: AnimationPlayer, sk: Skeleton) -> void:
    var g = load("res://anim_gen.gd").new()
    var defs := [["idle", 3.2, true, "_f_idle"], ["run", 0.62, true, "_f_run"], ["sprint", 0.46, true, "_f_sprint"],
        ["shoot", 0.3, false, "_f_shoot"], ["jump", 0.55, false, "_f_jump"], ["fall", 0.7, true, "_f_fall"],
        ["land", 0.38, false, "_f_land"], ["skydive", 1.6, true, "_f_sky"], ["death", 1.5, false, "_f_death"]]
    for d in defs:
        ap.add_animation(d[0], _make(sk, d[1], d[2], funcref(g, d[3])))
