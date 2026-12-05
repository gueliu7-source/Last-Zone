extends Reference
# Animações extras/melhoradas geradas em código (funcionam em qualquer personagem com o mesmo esqueleto).
# Melhora: idle (respiração, balanço, olhar), run (quique, tronco), shoot (recuo).
# Novas: sprint, jump, fall, land.

static func _bone(path) -> String:
    return str(path).split(":")[-1]


static func _q(euler_deg: Vector3) -> Quat:
    return Quat(Basis(Vector3(deg2rad(euler_deg.x), deg2rad(euler_deg.y), deg2rad(euler_deg.z))))


# delta aplicado por modo: devolve [euler_deg, dloc] ou null
static func _delta(mode: String, bone: String, u: float, t: float):
    var tau := u * TAU
    if mode == "idle":
        var b := sin(tau)
        match bone:
            "Hips": return [Vector3(0, 2.0 * sin(tau), 1.5 * sin(tau)), Vector3(0, 0.006 * b, 0)]
            "Spine": return [Vector3(1.4 * b, 0, -0.8 * sin(tau)), Vector3.ZERO]
            "Chest": return [Vector3(1.0 * b, 1.5 * sin(tau + 0.8), 0), Vector3.ZERO]
            "Head": return [Vector3(-1.2 * b + 1.5 * sin(2.0 * tau), 7.0 * sin(tau + 1.2) + 2.0 * sin(2.0 * tau), 1.5 * sin(tau)), Vector3.ZERO]
            "UpperLeg_L": return [Vector3(0, 0, 1.0 * sin(tau)), Vector3.ZERO]
            "UpperLeg_R": return [Vector3(0, 0, 1.0 * sin(tau)), Vector3.ZERO]
    elif mode == "run" or mode == "sprint":
        var sp := mode == "sprint"
        var bounce := cos(2.0 * tau - 1.2)
        match bone:
            "Hips": return [Vector3(9.0 if sp else 0.0, 0, 0), Vector3(0, (0.05 if sp else 0.032) * bounce - 0.012, 0)]
            "Spine": return [Vector3((4.0 if sp else 1.0) + 1.5 * bounce, 0, 0), Vector3.ZERO]
            "Chest": return [Vector3(1.5 * bounce, 0, 0), Vector3.ZERO]
            "Head": return [Vector3((-12.0 if sp else -6.0) - 1.5 * bounce, 0, 0), Vector3.ZERO]
            "UpperLeg_L", "UpperLeg_R":
                if sp: return [Vector3(0, 0, 0), Vector3.ZERO]
    elif mode == "shoot":
        var r: float = max(0.0, 1.0 - abs(t - 0.05) / 0.16)
        match bone:
            "Spine": return [Vector3(-3.0 * r, 0, 0), Vector3.ZERO]
            "Chest": return [Vector3(-4.0 * r, 1.5 * r, 0), Vector3.ZERO]
            "Head": return [Vector3(2.5 * r, 0, 0), Vector3.ZERO]
            "Hips": return [Vector3(-1.5 * r, 0, 0), Vector3(0, 0, -0.012 * r)]
    return null


const ARM_K := 1.45     # braços mais longos para alcançar a arma com as duas mãos
static func _arm_scale(bone: String, axes: Dictionary) -> Vector3:
    if not axes.has(bone):
        return Vector3.ONE
    var ax: Vector3 = axes[bone]
    var k: float = ARM_K if (bone.begins_with("UpperArm") or bone.begins_with("LowerArm")) else 1.0 / ARM_K
    return Vector3.ONE + ax * (k - 1.0)


static func _arm_axes(player: AnimationPlayer, src: Animation) -> Dictionary:
    var out := {}
    var root = player.get_node_or_null(player.root_node)
    if root == null:
        return out
    for ti in range(src.get_track_count()):
        var p: NodePath = src.track_get_path(ti)
        var sk = root.get_node_or_null(NodePath(str(p).split(":")[0]))
        if sk == null or not (sk is Skeleton):
            continue
        for b in ["UpperArm_L", "LowerArm_L", "UpperArm_R", "LowerArm_R", "Hand_L", "Hand_R"]:
            var bi: int = sk.find_bone(b)
            if bi < 0:
                continue
            var d: Vector3 = Vector3.ZERO
            var key: int = bi
            if b.begins_with("Hand"):
                continue
            for ci in range(sk.get_bone_count()):
                if sk.get_bone_parent(ci) == bi:
                    d = sk.get_bone_rest(ci).origin
                    break
            var ad := Vector3(abs(d.x), abs(d.y), abs(d.z))
            var m: float = max(ad.x, max(ad.y, ad.z))
            if m > 0.0:
                out[b] = Vector3(1.0 if ad.x == m else 0.0, 1.0 if ad.y == m else 0.0, 1.0 if ad.z == m else 0.0)
        break
    if out.has("LowerArm_L"): out["Hand_L"] = out["LowerArm_L"]
    if out.has("LowerArm_R"): out["Hand_R"] = out["LowerArm_R"]
    return out


static func _resample(src: Animation, mode: String, new_len: float, fps: float, loop: bool, ax: Dictionary) -> Animation:
    var a := Animation.new()
    a.length = new_len
    a.loop = loop
    var n := int(round(new_len * fps))
    for ti in range(src.get_track_count()):
        var idx := a.add_track(Animation.TYPE_TRANSFORM)
        a.track_set_path(idx, src.track_get_path(ti))
        var bone := _bone(src.track_get_path(ti))
        for k in range(n + 1):
            var u := float(k) / float(n)
            var t := u * new_len
            var st: float = min(u * src.length, src.length)
            var v = src.transform_track_interpolate(ti, st)
            var loc: Vector3 = v[0]
            var rot: Quat = v[1]
            var d = _delta(mode, bone, u if k < n or not loop else 0.0, t)
            if d != null:
                rot = _q(d[0]) * rot
                loc += d[1]
            a.track_insert_key(idx, t, {"location": loc, "rotation": rot, "scale": _arm_scale(bone, ax)})
    return a


# pose por chaves: keys = [[tempo, {osso: euler_deg}, hips_y], ...]; ossos não citados usam a pose do idle
static func _pose_anim(base: Animation, length: float, keys: Array, loop: bool, ax: Dictionary) -> Animation:
    var a := Animation.new()
    a.length = length
    a.loop = loop
    for ti in range(base.get_track_count()):
        var idx := a.add_track(Animation.TYPE_TRANSFORM)
        a.track_set_path(idx, base.track_get_path(ti))
        var bone := _bone(base.track_get_path(ti))
        var v = base.transform_track_interpolate(ti, 0.0)
        for k in keys:
            var loc: Vector3 = v[0]
            var rot: Quat = v[1]
            if k[1].has(bone):
                rot = _q(k[1][bone])
            if bone == "Hips":
                loc += Vector3(0, k[2], 0)
            a.track_insert_key(idx, k[0], {"location": loc, "rotation": rot, "scale": _arm_scale(bone, ax)})
    return a


static func _legs(l_up: float, l_lo: float, r_up: float, r_lo: float, extra: Dictionary = {}) -> Dictionary:
    var d := {"UpperLeg_L": Vector3(l_up, 0, 2), "LowerLeg_L": Vector3(l_lo, 0, 0), "UpperLeg_R": Vector3(r_up, 0, -2), "LowerLeg_R": Vector3(r_lo, 0, 0)}
    for k in extra:
        d[k] = extra[k]
    return d


static func _merge(a: Dictionary, b: Dictionary) -> Dictionary:
    var d := a.duplicate()
    for k in b:
        d[k] = b[k]
    return d


# Cria (uma vez por modelo) e instala as animações no AnimationPlayer.
static func apply(player: AnimationPlayer) -> void:
    if player == null or not player.has_animation("idle") or not player.has_animation("run"):
        return
    if player.has_animation("sprint") and player.has_animation("skydive"):
        return      # animações geradas por anim_gen.gd já vêm completas
    var idle0: Animation = player.get_animation("idle")
    var cache = idle0.get_meta("extras") if idle0.has_meta("extras") else null
    if cache == null:
        cache = _build(player)
        idle0.set_meta("extras", cache)
    for n in cache:
        if player.has_animation(n):
            player.remove_animation(n)
        player.add_animation(n, cache[n])


static func _build(player: AnimationPlayer) -> Dictionary:
    var idle: Animation = player.get_animation("idle")
    var ax := _arm_axes(player, idle)
    var run: Animation = player.get_animation("run")
    var out := {}
    out["idle"] = _resample(idle, "idle", 3.0, 30.0, true, ax)
    out["run"] = _resample(run, "run", run.length, 30.0, true, ax)
    out["sprint"] = _resample(run, "sprint", run.length * 0.78, 30.0, true, ax)
    if player.has_animation("shoot"):
        var sh: Animation = player.get_animation("shoot")
        out["shoot"] = _resample(sh, "shoot", sh.length, 60.0, false, ax)
    var arms_up := {"Spine": Vector3(-2, 0, 0), "Chest": Vector3(-4, 0, 0), "Head": Vector3(-6, 0, 0)}
    var crouch := _merge(_legs(-32, 58, -32, 58), {"Hips": Vector3(14, 0, 0), "Spine": Vector3(6, 0, 0), "Head": Vector3(-10, 0, 0)})
    var launch := _merge(_legs(4, 6, 4, 6), {"Hips": Vector3(-2, 0, 0), "Spine": Vector3(-3, 0, 0), "Chest": Vector3(-3, 0, 0)})
    var tuck := _merge(_legs(-52, 78, -30, 58), {"Hips": Vector3(8, 0, 0), "Spine": Vector3(2, 0, 0), "Chest": Vector3(-3, 0, 0), "Head": Vector3(-6, 0, 0)})
    out["jump"] = _pose_anim(idle, 0.55, [[0.0, {}, 0.0], [0.09, crouch, -0.15], [0.2, launch, 0.04], [0.38, tuck, 0.0], [0.55, tuck, 0.01]], false, ax)
    var fall_a := _merge(_legs(-14, 30, 8, 24), {"Hips": Vector3(5, 0, 0), "Spine": Vector3(2, 0, 0), "Head": Vector3(-6, 0, 0)})
    var fall_b := _merge(_legs(-8, 22, 12, 34), {"Hips": Vector3(6, 0, 2), "Spine": Vector3(3, 0, 0), "Head": Vector3(-7, 0, 0)})
    out["fall"] = _pose_anim(idle, 0.7, [[0.0, fall_a, 0.0], [0.35, fall_b, 0.012], [0.7, fall_a, 0.0]], true, ax)
    var sky_arms := {"UpperArm_L": Vector3(0, 40, 0), "UpperArm_R": Vector3(0, -40, 0), "LowerArm_L": Vector3(0, 0, 80), "LowerArm_R": Vector3(0, 0, -80)}
    var sky_a := _merge(sky_arms, _merge(_legs(-12, 26, -8, 22, {"UpperLeg_L": Vector3(-12, 0, 9), "UpperLeg_R": Vector3(-8, 0, -9)}), {"Spine": Vector3(-6, 0, 0), "Chest": Vector3(-8, 0, 0), "Head": Vector3(-18, 0, 0)}))
    var sky_b := _merge(sky_a, {"UpperArm_L": Vector3(0, 36, 3), "UpperArm_R": Vector3(0, -36, -3), "Head": Vector3(-20, 3, 0), "UpperLeg_L": Vector3(-8, 0, 11), "UpperLeg_R": Vector3(-14, 0, -7)})
    out["skydive"] = _pose_anim(idle, 1.6, [[0.0, sky_a, 0.0], [0.8, sky_b, 0.01], [1.6, sky_a, 0.0]], true, ax)
    var deep := _merge(_legs(-50, 98, -46, 94), {"Hips": Vector3(22, 0, 0), "Spine": Vector3(10, 0, 0), "Head": Vector3(-16, 0, 0)})
    var rise := _merge(_legs(-22, 44, -22, 44), {"Hips": Vector3(10, 0, 0), "Spine": Vector3(3, 0, 0), "Head": Vector3(-8, 0, 0)})
    out["land"] = _pose_anim(idle, 0.38, [[0.0, tuck, 0.0], [0.08, deep, -0.24], [0.22, rise, -0.08], [0.38, {}, 0.0]], false, ax)
    return out
