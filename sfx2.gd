extends Reference
# Sons extras gerados por código: passos por superfície, tiros por arma (estalo + corpo + eco) e
# sons soltos do ambiente (pássaros, cachorro, buzina...). Os loops de ambiente ficam em sfx_amb.gd.

const Sfx = preload("res://sfx.gd")
const R := 22050.0

const SURFACES := ["grama", "areia", "terra", "pedra", "calcada", "concreto", "asfalto", "madeira", "agua"]

# tiros: dur, crack [amp, decaimento, passa-alta], body [f0, f1, queda, decaimento, amp],
#        boom [filtro, amp, decaimento], echo [[atraso s, amp, filtro], ...]
const GUNS := {
    "pistol": {"dur": 0.45, "crack": [1.0, 60.0, 0.7], "body": [220.0, 90.0, 40.0, 30.0, 0.5], "boom": [0.3, 0.25, 18.0],
        "echo": [[0.09, 0.22, 0.25], [0.19, 0.10, 0.2]]},
    "revolver": {"dur": 0.7, "crack": [1.1, 45.0, 0.6], "body": [160.0, 55.0, 28.0, 16.0, 0.85], "boom": [0.2, 0.45, 10.0],
        "echo": [[0.12, 0.30, 0.2], [0.26, 0.16, 0.15]]},
    "deagle": {"dur": 0.7, "crack": [1.2, 40.0, 0.65], "body": [180.0, 50.0, 30.0, 14.0, 1.0], "boom": [0.22, 0.5, 9.0],
        "echo": [[0.11, 0.33, 0.2], [0.24, 0.17, 0.15]]},
    "mpistol": {"dur": 0.3, "crack": [0.8, 90.0, 0.75], "body": [260.0, 120.0, 50.0, 45.0, 0.35], "boom": [0.4, 0.12, 25.0],
        "echo": [[0.07, 0.12, 0.3]]},
    "smg": {"dur": 0.32, "crack": [0.9, 80.0, 0.7], "body": [200.0, 100.0, 45.0, 35.0, 0.45], "boom": [0.35, 0.16, 22.0],
        "echo": [[0.08, 0.14, 0.3]]},
    "rifle": {"dur": 0.55, "crack": [1.0, 48.0, 0.55], "body": [150.0, 60.0, 30.0, 20.0, 0.8], "boom": [0.3, 0.3, 14.0],
        "echo": [[0.10, 0.28, 0.2], [0.22, 0.14, 0.15], [0.38, 0.07, 0.12]]},
    "ak": {"dur": 0.6, "crack": [1.15, 42.0, 0.5], "body": [130.0, 52.0, 26.0, 17.0, 0.95], "boom": [0.25, 0.38, 12.0],
        "echo": [[0.11, 0.30, 0.2], [0.24, 0.16, 0.15], [0.4, 0.08, 0.12]]},
    "burst": {"dur": 0.5, "crack": [1.0, 55.0, 0.6], "body": [170.0, 70.0, 32.0, 22.0, 0.7], "boom": [0.3, 0.25, 15.0],
        "echo": [[0.09, 0.24, 0.22], [0.2, 0.12, 0.15]]},
    "dmr": {"dur": 0.8, "crack": [1.2, 38.0, 0.6], "body": [140.0, 48.0, 24.0, 14.0, 1.0], "boom": [0.22, 0.42, 9.0],
        "echo": [[0.13, 0.34, 0.2], [0.28, 0.20, 0.15], [0.45, 0.10, 0.12]]},
    "sniper": {"dur": 1.4, "crack": [1.4, 30.0, 0.7], "body": [110.0, 38.0, 18.0, 9.0, 1.2], "boom": [0.15, 0.6, 5.5],
        "echo": [[0.18, 0.45, 0.18], [0.38, 0.30, 0.14], [0.62, 0.20, 0.12], [0.95, 0.10, 0.10]]},
    "lmg": {"dur": 0.5, "crack": [1.0, 50.0, 0.5], "body": [120.0, 55.0, 28.0, 19.0, 1.0], "boom": [0.28, 0.32, 13.0],
        "echo": [[0.10, 0.22, 0.2], [0.22, 0.10, 0.15]]},
    "shotgun": {"dur": 1.1, "crack": [1.2, 28.0, 0.4], "body": [90.0, 40.0, 16.0, 8.0, 1.2], "boom": [0.1, 0.9, 4.5],
        "echo": [[0.15, 0.35, 0.15], [0.33, 0.20, 0.12], [0.55, 0.10, 0.10]]},
    "autosg": {"dur": 0.7, "crack": [1.1, 35.0, 0.45], "body": [100.0, 45.0, 20.0, 11.0, 1.0], "boom": [0.12, 0.7, 7.0],
        "echo": [[0.12, 0.28, 0.15], [0.26, 0.14, 0.12]]},
    "doublesg": {"dur": 1.3, "crack": [1.3, 26.0, 0.4], "body": [80.0, 35.0, 14.0, 7.0, 1.3], "boom": [0.09, 1.0, 3.8],
        "echo": [[0.16, 0.40, 0.15], [0.36, 0.24, 0.12], [0.6, 0.12, 0.10]]},
}


static func build(bank: Dictionary, rng: RandomNumberGenerator) -> void:
    for kind in SURFACES:
        for v in range(3):
            bank["step_%s_%d" % [kind, v]] = Sfx._to_stream(_step(rng, kind), false)
    for id in GUNS:
        bank["shot_" + id] = Sfx._to_stream(_gun(rng, GUNS[id]), false)
    bank["ricochet"] = Sfx._to_stream(_ricochet(rng), false)
    bank["swing"] = Sfx._to_stream(_swing(rng), false)
    bank["thunder"] = Sfx._to_stream(_thunder(rng), false)
    bank["melee_flesh"] = Sfx._to_stream(_melee_flesh(rng), false)
    bank["melee_hard"] = Sfx._to_stream(_melee_hard(rng), false)
    _oneshots(bank, rng)


# ---------------------------------------------------------------- passos
# Cada passo = calcanhar (batida grave + estalo + areia/folhas) e, logo depois, a ponta do pé (mais suave).
# Por superfície: thump [freq, decaimento, amp], click [amp, decaimento], grit [kA, kB, amp, decaimento, estalos/seg],
# tail [atraso s, amp] (eco curto em superfícies duras), toe = força da ponta do pé.
const STEP := {
    "grama": {"thump": [70.0, 38.0, 0.35], "click": [0.0, 1.0], "grit": [0.55, 0.06, 1.5, 17.0, 90.0], "tail": [0.0, 0.0], "toe": 0.6},
    "areia": {"thump": [60.0, 40.0, 0.25], "click": [0.0, 1.0], "grit": [0.7, 0.12, 1.5, 11.0, 420.0], "tail": [0.0, 0.0], "toe": 0.8},
    "terra": {"thump": [62.0, 30.0, 0.8], "click": [0.15, 120.0], "grit": [0.4, 0.05, 1.0, 28.0, 90.0], "tail": [0.0, 0.0], "toe": 0.5},
    "pedra": {"thump": [90.0, 45.0, 0.45], "click": [0.8, 150.0], "grit": [0.8, 0.2, 1.1, 24.0, 260.0], "tail": [0.022, 0.18], "toe": 0.7},
    "calcada": {"thump": [105.0, 42.0, 0.55], "click": [1.1, 170.0], "grit": [0.65, 0.2, 0.6, 50.0, 0.0], "tail": [0.028, 0.2], "toe": 0.55},
    "concreto": {"thump": [95.0, 38.0, 0.65], "click": [0.95, 150.0], "grit": [0.5, 0.15, 0.5, 45.0, 0.0], "tail": [0.034, 0.22], "toe": 0.5},
    "asfalto": {"thump": [85.0, 36.0, 0.7], "click": [0.6, 130.0], "grit": [0.45, 0.1, 0.9, 40.0, 60.0], "tail": [0.0, 0.0], "toe": 0.55},
    "madeira": {"thump": [150.0, 26.0, 0.9], "click": [0.75, 120.0], "grit": [0.3, 0.05, 0.35, 40.0, 0.0], "tail": [0.018, 0.25], "toe": 0.6},
    "agua": {"thump": [50.0, 20.0, 0.35], "click": [0.0, 1.0], "grit": [0.5, 0.05, 1.7, 9.0, 300.0], "tail": [0.0, 0.0], "toe": 0.9}}


static func _step(rng: RandomNumberGenerator, kind: String) -> PoolRealArray:
    var p: Dictionary = STEP[kind]
    var dur: float = 0.34 if kind == "agua" else (0.3 if kind == "areia" else 0.26)
    var a: PoolRealArray = Sfx._buf(dur)
    var th: Array = p["thump"]
    var ck: Array = p["click"]
    var gr: Array = p["grit"]
    var fv: float = rng.randf_range(0.9, 1.12)
    var gap: float = rng.randf_range(0.045, 0.065)
    var s1: float = 0.0
    var s2: float = 0.0
    var prev: float = 0.0
    var peak: float = 0.0001
    for i in range(a.size()):
        var t: float = float(i) / R
        var n: float = rng.randf_range(-1.0, 1.0)
        s1 += (n - s1) * float(gr[0])
        s2 += (n - s2) * float(gr[1])
        var band: float = s1 - s2
        var hp: float = n - prev
        prev = n
        var crackle: float = 0.0
        if float(gr[4]) > 0.0 and rng.randf() < float(gr[4]) / R:
            crackle = rng.randf_range(-1.0, 1.0) * 1.6
        var v: float = 0.0
        for e in [[0.0, 1.0], [gap, float(p["toe"])]]:
            var te: float = t - float(e[0])
            if te < 0.0:
                continue
            var heel: float = 1.0 if float(e[0]) == 0.0 else 0.0
            var atk: float = min(te * 400.0, 1.0)
            var thump: float = sin(TAU * float(th[0]) * fv * te * (1.0 - 0.35 * min(te * 18.0, 1.0))) * exp(-te * float(th[1])) * float(th[2]) * heel
            var click: float = hp * exp(-te * float(ck[1])) * float(ck[0]) * (0.7 + 0.3 * heel)
            var grit: float = (band * atk + crackle) * exp(-te * float(gr[3])) * float(gr[2])
            v += (thump + click + grit) * float(e[1])
        a[i] = v
    var tl: Array = p["tail"]
    if float(tl[1]) > 0.0:
        var d: int = int(float(tl[0]) * R)
        for i in range(a.size() - 1, d - 1, -1):
            a[i] += a[i - d] * float(tl[1]) + (a[i - d * 2] * float(tl[1]) * 0.5 if i >= d * 2 else 0.0)
    for i in range(a.size()):
        peak = max(peak, abs(a[i]))
    var g: float = 0.85 / peak
    for i in range(a.size()):
        var fade: float = min(1.0, float(a.size() - i) / 200.0)
        a[i] = a[i] * g * fade
    return a


# ---------------------------------------------------------------- armas brancas
static func _thunder(rng: RandomNumberGenerator) -> PoolRealArray:
    var a: PoolRealArray = Sfx._buf(1.8)
    var lp: float = 0.0
    var lp2: float = 0.0
    for i in range(a.size()):
        var u: float = float(i) / float(a.size())
        var n: float = rng.randf_range(-1.0, 1.0)
        var crack: float = n * exp(-u * 60.0) * 1.2
        lp += (n - lp) * 0.06
        lp2 += (lp - lp2) * 0.05
        var roll: float = 0.55 + 0.45 * sin(u * 31.0 + sin(u * 9.0) * 2.0)
        a[i] = clamp(crack + lp2 * 9.0 * exp(-u * 2.6) * roll, -1.0, 1.0)
    return a


static func _swing(rng: RandomNumberGenerator) -> PoolRealArray:
    var a: PoolRealArray = Sfx._buf(0.3)
    var s1: float = 0.0
    var s2: float = 0.0
    for i in range(a.size()):
        var u: float = float(i) / float(a.size())
        var n: float = rng.randf_range(-1.0, 1.0)
        s1 += (n - s1) * (0.08 + 0.5 * sin(u * PI))
        s2 += (n - s2) * (0.02 + 0.12 * sin(u * PI))
        var env: float = pow(sin(u * PI), 1.6)
        a[i] = (s1 - s2) * env * 1.5
    return a


static func _melee_flesh(rng: RandomNumberGenerator) -> PoolRealArray:
    var a: PoolRealArray = Sfx._buf(0.24)
    var lp: float = 0.0
    for i in range(a.size()):
        var t: float = float(i) / R
        lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.25
        var th: float = sin(TAU * (60.0 + 60.0 * exp(-t * 40.0)) * t) * exp(-t * 24.0) * 0.9
        var sl: float = lp * exp(-t * 32.0) * 1.1
        var ck: float = rng.randf_range(-1.0, 1.0) * exp(-t * 180.0) * 0.5
        a[i] = clamp(th + sl + ck, -0.95, 0.95)
    return a


static func _melee_hard(rng: RandomNumberGenerator) -> PoolRealArray:
    var a: PoolRealArray = Sfx._buf(0.5)
    var fs := [1450.0, 2310.0, 3380.0, 4700.0]
    var ds := [14.0, 18.0, 24.0, 32.0]
    for i in range(a.size()):
        var t: float = float(i) / R
        var v: float = rng.randf_range(-1.0, 1.0) * exp(-t * 160.0) * 0.6
        for k in range(4):
            v += sin(TAU * float(fs[k]) * t) * exp(-t * float(ds[k])) * (0.35 - 0.06 * float(k))
        a[i] = clamp(v, -0.95, 0.95)
    return a


# ---------------------------------------------------------------- tiros
static func _gun(rng: RandomNumberGenerator, p: Dictionary) -> PoolRealArray:
    var dur: float = p["dur"]
    var n_s: int = int(dur * R)
    var d := PoolRealArray()
    d.resize(n_s)
    var cr: Array = p["crack"]
    var bd: Array = p["body"]
    var bm: Array = p["boom"]
    var prev: float = 0.0
    var ph: float = 0.0
    var lp: float = 0.0
    for i in range(n_s):
        var t: float = float(i) / R
        var n: float = rng.randf_range(-1.0, 1.0)
        var hp: float = n - prev * float(cr[2])
        prev = n
        ph += TAU * (float(bd[1]) + (float(bd[0]) - float(bd[1])) * exp(-t * float(bd[2]))) / R
        lp += (rng.randf_range(-1.0, 1.0) - lp) * float(bm[0])
        var v: float = hp * exp(-t * float(cr[1])) * float(cr[0]) * 0.55
        v += sin(ph) * exp(-t * float(bd[3])) * float(bd[4]) * 0.8
        v += lp * exp(-t * float(bm[2])) * float(bm[1]) * 2.0
        d[i] = v
    # reflexões (eco) com perda de agudos
    var out := PoolRealArray()
    out.resize(n_s)
    for i in range(n_s):
        out[i] = d[i]
    for e in p["echo"]:
        var dl: int = int(float(e[0]) * R)
        var ek: float = float(e[2])
        var amp: float = float(e[1])
        var f: float = 0.0
        for i in range(n_s - dl):
            f += (d[i] - f) * ek
            out[i + dl] += f * amp * 2.2
    var fade: int = int(0.04 * R)
    for i in range(n_s):
        var x: float = out[i] * 0.75
        x = x / (1.0 + abs(x) * 0.6)                 # compressão suave (sem estourar)
        if i > n_s - fade:
            x *= float(n_s - i) / float(fade)
        out[i] = x
    return out


static func _ricochet(rng: RandomNumberGenerator) -> PoolRealArray:
    var a: PoolRealArray = Sfx._buf(0.4)
    var ph: float = 0.0
    for i in range(a.size()):
        var t: float = float(i) / R
        ph += TAU * (3400.0 - 2200.0 * min(t * 3.0, 1.0)) / R
        var v: float = sin(ph) * exp(-t * 11.0) * 0.45 + rng.randf_range(-1.0, 1.0) * exp(-t * 90.0) * 0.5
        a[i] = v
    return a


# ---------------------------------------------------------------- sons soltos do ambiente
static func _sine_env(a: PoolRealArray, rng: RandomNumberGenerator, start: float, dur: float, f0: float, f1: float, amp: float, harm: float = 0.3, vib: float = 0.0) -> PoolRealArray:
    var i0: int = int(start * R)
    var n: int = int(dur * R)
    var ph: float = 0.0
    for i in range(n):
        if i0 + i >= a.size():
            break
        var u: float = float(i) / float(n)
        var f: float = lerp(f0, f1, u) * (1.0 + vib * sin(TAU * 28.0 * u * dur))
        ph += TAU * f / R
        var env: float = sin(PI * u)
        env = env * env
        a[i0 + i] += (sin(ph) + harm * sin(ph * 2.0) + harm * 0.5 * sin(ph * 3.0)) * env * amp
    return a


static func _oneshots(bank: Dictionary, rng: RandomNumberGenerator) -> void:
    # pássaros (3 variações)
    for v in range(3):
        var a: PoolRealArray = Sfx._buf(0.9)
        var t0: float = 0.0
        var n_ch: int = rng.randi_range(3, 6)
        var base: float = rng.randf_range(2600.0, 4200.0)
        for c in range(n_ch):
            var up: bool = rng.randf() < 0.5
            var f0: float = base * rng.randf_range(0.85, 1.15)
            a = _sine_env(a, rng, t0, rng.randf_range(0.05, 0.1), f0, f0 * (1.35 if up else 0.7), 0.3, 0.15)
            t0 += rng.randf_range(0.08, 0.16)
        bank["amb_bird_%d" % v] = Sfx._to_stream(a, false)

    # galo
    var rs: PoolRealArray = Sfx._buf(1.5)
    rs = _sine_env(rs, rng, 0.0, 0.2, 520.0, 700.0, 0.4, 0.6)
    rs = _sine_env(rs, rng, 0.25, 0.14, 700.0, 640.0, 0.4, 0.6)
    rs = _sine_env(rs, rng, 0.42, 0.2, 560.0, 760.0, 0.4, 0.6)
    rs = _sine_env(rs, rng, 0.68, 0.7, 720.0, 400.0, 0.45, 0.7, 0.03)
    bank["amb_rooster"] = Sfx._to_stream(rs, false)

    # cachorro (latidos)
    var dg: PoolRealArray = Sfx._buf(0.9)
    var lp: float = 0.0
    for b in range(3):
        var st: float = 0.0 + b * 0.27
        var i0: int = int(st * R)
        var n: int = int(0.17 * R)
        var ph: float = 0.0
        for i in range(n):
            if i0 + i >= dg.size():
                break
            var u: float = float(i) / float(n)
            ph += TAU * (420.0 - 130.0 * u) / R
            lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.4
            var env: float = min(u * 25.0, 1.0) * exp(-u * 4.5)
            dg[i0 + i] += (sin(ph) + 0.6 * sin(ph * 2.0) + 0.4 * sin(ph * 3.0) + lp * 0.5) * env * 0.35
    bank["amb_dog"] = Sfx._to_stream(dg, false)

    # vaca
    var mo: PoolRealArray = Sfx._buf(1.8)
    var ph2: float = 0.0
    var lp2: float = 0.0
    for i in range(mo.size()):
        var t: float = float(i) / R
        var u: float = t / 1.8
        ph2 += TAU * (125.0 - 30.0 * u + 8.0 * sin(TAU * 5.0 * t)) / R
        lp2 += (rng.randf_range(-1.0, 1.0) - lp2) * 0.1
        var env: float = min(t * 6.0, 1.0) * (1.0 - u) * (1.0 - u * 0.3)
        var form: float = 0.5 + 0.5 * sin(TAU * 1.1 * t)
        mo[i] = (sin(ph2) + 0.7 * sin(ph2 * 2.0) * form + 0.5 * sin(ph2 * 3.0) * (1.0 - form) + lp2 * 0.25) * env * 0.4
    bank["amb_moo"] = Sfx._to_stream(mo, false)

    # gaivota
    var gl: PoolRealArray = Sfx._buf(1.0)
    var gt: float = 0.0
    for s in range(3):
        gl = _sine_env(gl, rng, gt, 0.26, 2300.0, 1300.0, 0.3, 0.5, 0.05)
        gt += 0.3
    bank["amb_gull"] = Sfx._to_stream(gl, false)

    # buzina de navio
    var sh: PoolRealArray = Sfx._buf(2.2)
    for i in range(sh.size()):
        var t: float = float(i) / R
        var env: float = min(t * 8.0, 1.0) * exp(-max(t - 1.2, 0.0) * 3.5)
        sh[i] = (sin(TAU * 98.0 * t) + 0.6 * sin(TAU * 147.0 * t) + 0.5 * sin(TAU * 196.0 * t) + 0.3 * sin(TAU * 294.0 * t)) * env * 0.33
    bank["amb_shiphorn"] = Sfx._to_stream(sh, false)

    # buzina de carro
    var ch: PoolRealArray = Sfx._buf(0.5)
    for i in range(ch.size()):
        var t: float = float(i) / R
        var env: float = min(t * 60.0, 1.0) * min((0.45 - t) * 40.0, 1.0)
        var sq: float = sign(sin(TAU * 440.0 * t)) * 0.4 + sign(sin(TAU * 554.0 * t)) * 0.3
        ch[i] = sq * max(env, 0.0) * 0.4
    bank["amb_carhorn"] = Sfx._to_stream(ch, false)

    # sirene distante
    var si: PoolRealArray = Sfx._buf(3.0)
    var ph3: float = 0.0
    var lpf: float = 0.0
    for i in range(si.size()):
        var t: float = float(i) / R
        ph3 += TAU * (700.0 + 220.0 * sin(TAU * 0.7 * t)) / R
        var env: float = sin(PI * t / 3.0)
        lpf += (sin(ph3) + 0.5 * sin(ph3 * 2.0) - lpf) * 0.35
        si[i] = lpf * env * 0.25
    bank["amb_siren"] = Sfx._to_stream(si, false)

    # rádio (chiado + bipes)
    var rd: PoolRealArray = Sfx._buf(1.0)
    for i in range(rd.size()):
        var t: float = float(i) / R
        var v: float = rng.randf_range(-1.0, 1.0) * 0.25 * exp(-t * 7.0)
        if t > 0.12 and t < 0.2:
            v += sin(TAU * 1000.0 * t) * 0.3
        if t > 0.26 and t < 0.34:
            v += sin(TAU * 780.0 * t) * 0.3
        if t > 0.55:
            v += rng.randf_range(-1.0, 1.0) * 0.2 * exp(-(t - 0.55) * 14.0)
        rd[i] = v * 0.8
    bank["amb_radio"] = Sfx._to_stream(rd, false)

    # barulho metálico (batida)
    var cl: PoolRealArray = Sfx._buf(1.6)
    for i in range(cl.size()):
        var t: float = float(i) / R
        var v: float = rng.randf_range(-1.0, 1.0) * exp(-t * 120.0) * 0.5
        v += sin(TAU * 520.0 * t) * exp(-t * 3.0) * 0.35 + sin(TAU * 1340.0 * t) * exp(-t * 5.0) * 0.25
        v += sin(TAU * 2150.0 * t) * exp(-t * 8.0) * 0.18 + sin(TAU * 3320.0 * t) * exp(-t * 12.0) * 0.12
        cl[i] = v * 0.8
    bank["amb_clang"] = Sfx._to_stream(cl, false)

    # vapor
    var sm: PoolRealArray = Sfx._buf(1.2)
    var pv: float = 0.0
    for i in range(sm.size()):
        var t: float = float(i) / R
        var n: float = rng.randf_range(-1.0, 1.0)
        var hp: float = n - pv * 0.85
        pv = n
        sm[i] = hp * sin(PI * t / 1.2) * 0.35
    bank["amb_steam"] = Sfx._to_stream(sm, false)

    # coruja
    var ow: PoolRealArray = Sfx._buf(1.4)
    ow = _sine_env(ow, rng, 0.0, 0.32, 390.0, 340.0, 0.4, 0.2)
    ow = _sine_env(ow, rng, 0.5, 0.5, 380.0, 300.0, 0.4, 0.2)
    bank["amb_owl"] = Sfx._to_stream(ow, false)

    # pica-pau
    var wp: PoolRealArray = Sfx._buf(0.8)
    for k in range(9):
        var i0: int = int((0.03 + k * 0.065) * R)
        for i in range(int(0.02 * R)):
            if i0 + i >= wp.size():
                break
            var t: float = float(i) / R
            wp[i0 + i] += (rng.randf_range(-1.0, 1.0) * 0.5 + sin(TAU * 1600.0 * t) * 0.4) * exp(-t * 200.0)
    bank["amb_woodpecker"] = Sfx._to_stream(wp, false)

    # lobo ao longe
    var wf: PoolRealArray = Sfx._buf(2.6)
    var ph4: float = 0.0
    for i in range(wf.size()):
        var t: float = float(i) / R
        var u: float = t / 2.6
        ph4 += TAU * (320.0 + 280.0 * sin(PI * min(u * 1.4, 1.0)) - 100.0 * max(u - 0.7, 0.0) + 6.0 * sin(TAU * 5.5 * t)) / R
        var env: float = sin(PI * u)
        wf[i] = (sin(ph4) + 0.35 * sin(ph4 * 2.0)) * env * env * 0.3
    bank["amb_wolf"] = Sfx._to_stream(wf, false)

    # sino da vila
    var bl: PoolRealArray = Sfx._buf(3.0)
    for i in range(bl.size()):
        var t: float = float(i) / R
        var v: float = sin(TAU * 392.0 * t) * exp(-t * 1.6) * 0.4 + sin(TAU * 784.0 * t) * exp(-t * 2.4) * 0.25
        v += sin(TAU * 1180.0 * t) * exp(-t * 3.5) * 0.15 + sin(TAU * 523.0 * t) * exp(-t * 2.0) * 0.12
        bl[i] = v * min(t * 200.0, 1.0)
    bank["amb_bell"] = Sfx._to_stream(bl, false)
