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
    _oneshots(bank, rng)


# ---------------------------------------------------------------- passos
static func _step(rng: RandomNumberGenerator, kind: String) -> PoolRealArray:
    var dur: float = 0.28 if kind == "agua" else 0.16
    var a: PoolRealArray = Sfx._buf(dur)
    var y1: float = 0.0
    var prev: float = 0.0
    var k: float = 0.2
    match kind:
        "grama": k = 0.18
        "areia": k = 0.3
        "terra": k = 0.12
        "pedra": k = 0.4
        "calcada": k = 0.5
        "concreto": k = 0.35
        "asfalto": k = 0.25
        "madeira": k = 0.4
        "agua": k = 0.25
    var f_var: float = rng.randf_range(0.9, 1.1)
    for i in range(a.size()):
        var t: float = float(i) / R
        var n: float = rng.randf_range(-1.0, 1.0)
        y1 += (n - y1) * k
        var hp: float = n - prev * 0.8
        prev = n
        var v: float = 0.0
        match kind:
            "grama":
                v = (y1 * 1.7 * min(t * 70.0, 1.0) * exp(-t * 20.0)) + hp * 0.3 * min(t * 40.0, 1.0) * exp(-t * 16.0) \
                    + sin(TAU * 85.0 * f_var * t) * exp(-t * 40.0) * 0.3
                if rng.randf() < 0.012:
                    v += rng.randf_range(-0.3, 0.3) * exp(-t * 10.0)
            "areia":
                v = y1 * 1.3 * min(t * 120.0, 1.0) * exp(-t * 17.0)
                if rng.randf() < 0.07:
                    v += rng.randf_range(-0.45, 0.45) * exp(-t * 9.0)
            "terra":
                v = sin(TAU * 70.0 * f_var * t) * exp(-t * 35.0) * 0.7 + y1 * 1.6 * exp(-t * 30.0)
            "pedra":
                v = hp * exp(-t * 70.0) * 0.7 + sin(TAU * 1200.0 * f_var * t) * exp(-t * 90.0) * 0.25 + y1 * exp(-t * 45.0)
            "calcada":
                v = y1 * 1.5 * exp(-t * 60.0) + sin(TAU * 190.0 * f_var * t) * exp(-t * 45.0) * 0.5 + hp * exp(-t * 110.0) * 0.4
            "concreto":
                v = y1 * 1.6 * exp(-t * 55.0) + sin(TAU * 150.0 * f_var * t) * exp(-t * 40.0) * 0.6
            "asfalto":
                v = y1 * 1.7 * exp(-t * 50.0) + sin(TAU * 120.0 * f_var * t) * exp(-t * 38.0) * 0.55 + hp * exp(-t * 140.0) * 0.2
            "madeira":
                v = sin(TAU * 170.0 * f_var * t) * exp(-t * 38.0) * 0.6 + sin(TAU * 340.0 * f_var * t) * exp(-t * 50.0) * 0.35 + y1 * exp(-t * 80.0) * 0.8
            "agua":
                v = y1 * 1.8 * min(t * 60.0, 1.0) * exp(-t * 14.0) + hp * 0.3 * exp(-t * 30.0)
                var bt: float = t - 0.07
                if bt > 0.0 and bt < 0.08:
                    v += sin(TAU * (500.0 + 2500.0 * bt) * t) * exp(-bt * 40.0) * 0.18
        a[i] = clamp(v * 0.85, -0.95, 0.95)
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
