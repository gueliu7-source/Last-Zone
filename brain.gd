extends Reference
# "Cérebro" compartilhado dos bots: observa como o jogador se move durante os tiroteios
# e guarda isso em arquivo (user://brain.cfg) para os bots ficarem mais espertos a cada partida.

const FILE := "user://brain.cfg"

var samples := 0            # quantas observações já foram feitas (em todas as partidas)
var strafe_bias := 0.0      # -1 = jogador costuma desviar para a esquerda, +1 = direita
var moving_frac := 0.7      # 0 = fica parado/acampando, 1 = está sempre em movimento
var sprint_frac := 0.3
var obs_t := 0.0

# --- aprendizado extra ---
const HEAT_N := 16
var heat := []              # mapa de calor: onde o jogador costuma ficar
var lin_err := 1.0          # erro ao prever o jogador em linha reta (0 = previsível)
var flip_period := 1.2      # de quanto em quanto tempo o jogador inverte o desvio lateral
var eng_dist := 16.0        # distância típica dos tiroteios
var camp_frac := 0.2        # quanto tempo o jogador fica parado
var heat_t := 0.0
var map_half := 170.0
var side_sign := 0.0
var side_t := 0.0
var pred_pos := Vector3.ZERO
var pred_t := 0.0


func load_data() -> void:
    var cf := ConfigFile.new()
    if cf.load(FILE) != OK:
        return
    samples = int(cf.get_value("brain", "samples", 0))
    strafe_bias = float(cf.get_value("brain", "strafe_bias", 0.0))
    moving_frac = float(cf.get_value("brain", "moving_frac", 0.7))
    sprint_frac = float(cf.get_value("brain", "sprint_frac", 0.3))
    lin_err = float(cf.get_value("brain", "lin_err", 1.0))
    flip_period = float(cf.get_value("brain", "flip_period", 1.2))
    eng_dist = float(cf.get_value("brain", "eng_dist", 16.0))
    camp_frac = float(cf.get_value("brain", "camp_frac", 0.2))
    var hs = cf.get_value("brain", "heat", [])
    if typeof(hs) == TYPE_ARRAY and hs.size() == HEAT_N * HEAT_N:
        heat = hs


func save_data() -> void:
    var cf := ConfigFile.new()
    cf.set_value("brain", "samples", samples)
    cf.set_value("brain", "strafe_bias", strafe_bias)
    cf.set_value("brain", "moving_frac", moving_frac)
    cf.set_value("brain", "sprint_frac", sprint_frac)
    cf.set_value("brain", "lin_err", lin_err)
    cf.set_value("brain", "flip_period", flip_period)
    cf.set_value("brain", "eng_dist", eng_dist)
    cf.set_value("brain", "camp_frac", camp_frac)
    cf.set_value("brain", "heat", heat)
    cf.save(FILE)


# 0.30 (novato) até 0.80 (bem treinado)
func skill() -> float:
    return clamp(0.30 + min(float(samples), 600.0) / 600.0 * 0.5, 0.3, 0.8)


# Distância que os bots preferem manter: chegam mais perto de quem fica parado.
func pref_distance() -> float:
    var d: float = lerp(11.0, 18.0, clamp(moving_frac, 0.0, 1.0))
    # jogador que luta de perto: bots abrem distância; quem luta de longe: eles apertam
    d += clamp((12.0 - eng_dist) * 0.3, -3.0, 3.0)
    return d


func _init_heat() -> void:
    if heat.size() != HEAT_N * HEAT_N:
        heat = []
        for i in range(HEAT_N * HEAT_N):
            heat.append(0.0)


func _cell(p: Vector3) -> int:
    var cx: int = int(clamp((p.x + map_half) / (map_half * 2.0) * HEAT_N, 0, HEAT_N - 1))
    var cz: int = int(clamp((p.z + map_half) / (map_half * 2.0) * HEAT_N, 0, HEAT_N - 1))
    return cz * HEAT_N + cx


# Aprende por onde o jogador passa e se ele costuma ficar parado
func record(player, delta: float) -> void:
    _init_heat()
    heat_t -= delta
    if heat_t > 0.0:
        return
    heat_t = 1.0
    var v: Vector3 = player.velocity
    v.y = 0.0
    var i: int = _cell(player.global_transform.origin)
    heat[i] = float(heat[i]) + 1.0
    if randf() < 0.05:
        for k in range(heat.size()):
            heat[k] = float(heat[k]) * 0.97
    var still: float = 1.0 if v.length() < 0.8 else 0.0
    camp_frac += (still - camp_frac) * 0.02


# Ponto onde o jogador mais costuma estar (sorteio ponderado)
func hot_spot(rng: RandomNumberGenerator) -> Vector3:
    _init_heat()
    var total := 0.0
    for v in heat:
        total += float(v)
    if total < 4.0:
        return Vector3.ZERO
    var r: float = rng.randf() * total
    for i in range(heat.size()):
        r -= float(heat[i])
        if r <= 0.0:
            var cx: int = i % HEAT_N
            var cz: int = i / HEAT_N
            var cs: float = map_half * 2.0 / float(HEAT_N)
            return Vector3(-map_half + (float(cx) + rng.randf()) * cs, 0.0, -map_half + (float(cz) + rng.randf()) * cs)
    return Vector3.ZERO


# Confiança na previsão de movimento (1 = anda reto, 0 = imprevisível)
func lead_trust() -> float:
    return clamp(1.25 - lin_err * 0.5, 0.25, 1.0)


# Chamado a cada ~0.25 s com os bots que estão em combate com o jogador.
func observe(player, fighters: Array, delta: float) -> void:
    obs_t -= delta
    if obs_t > 0.0:
        return
    obs_t = 0.25
    if fighters.empty() or not player.alive:
        return
    var v: Vector3 = player.velocity
    v.y = 0.0
    var spd: float = v.length()
    var moving: float = 0.0
    if spd > 1.0:
        moving = 1.0
    moving_frac += (moving - moving_frac) * 0.03
    var sp: float = 0.0
    if spd > 8.5:
        sp = 1.0
    sprint_frac += (sp - sprint_frac) * 0.03
    if spd > 1.0:
        var nearest = fighters[0]
        var nd: float = 1e9
        for b in fighters:
            var d: float = b.global_transform.origin.distance_to(player.global_transform.origin)
            if d < nd:
                nd = d
                nearest = b
        var f: Vector3 = player.global_transform.origin - nearest.global_transform.origin
        f.y = 0.0
        f = f.normalized()
        var right: Vector3 = f.cross(Vector3.UP)
        var lat: float = clamp(v.dot(right) / 7.0, -1.0, 1.0)
        strafe_bias += (lat - strafe_bias) * 0.08
    # erro da previsão em linha reta (compara o que previmos há 0.25 s com onde ele está)
    if pred_t > 0.0:
        var err: float = (player.global_transform.origin - pred_pos).length()
        lin_err += (clamp(err, 0.0, 4.0) - lin_err) * 0.08
    pred_pos = player.global_transform.origin + v * 0.25
    pred_t = 1.0
    # distância dos tiroteios
    var nd2: float = 1e9
    for b2 in fighters:
        nd2 = min(nd2, b2.global_transform.origin.distance_to(player.global_transform.origin))
    eng_dist += (clamp(nd2, 4.0, 45.0) - eng_dist) * 0.05
    # de quanto em quanto tempo ele inverte o desvio lateral
    side_t += 0.25
    var sgn: float = sign(strafe_bias) if abs(strafe_bias) > 0.05 else 0.0
    if spd > 1.0 and v.length() > 0.0:
        var nf: Vector3 = player.global_transform.origin - fighters[0].global_transform.origin
        nf.y = 0.0
        var sd: float = sign(v.dot(nf.normalized().cross(Vector3.UP)))
        if sd != 0.0 and sd != side_sign:
            if side_sign != 0.0 and side_t > 0.3 and side_t < 4.0:
                flip_period += (side_t - flip_period) * 0.2
            side_sign = sd
            side_t = 0.0
    samples += 1
