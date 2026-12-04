extends Reference
# Sons das granadas (gerados por código).

const Sfx = preload("res://sfx.gd")
const R := 22050.0


static func build(bank: Dictionary) -> void:
    var rng := RandomNumberGenerator.new()
    rng.seed = 4242
    var n: int
    var a: PoolRealArray
    var lp: float
    var ph: float

    # pino: clique metálico
    n = int(0.14 * R)
    a = PoolRealArray()
    a.resize(n)
    for i in range(n):
        var t: float = float(i) / R
        a[i] = (sin(TAU * 2300.0 * t) * exp(-t * 55.0) * 0.5 + sin(TAU * 3700.0 * t) * exp(-t * 80.0) * 0.3 + rng.randf_range(-1.0, 1.0) * exp(-t * 120.0) * 0.4) * 0.8
    bank["gren_pin"] = Sfx._to_stream(a, false)

    # arremesso: sopro
    n = int(0.4 * R)
    a = PoolRealArray()
    a.resize(n)
    lp = 0.0
    for i in range(n):
        var t: float = float(i) / R
        var u: float = t / 0.4
        lp += (rng.randf_range(-1.0, 1.0) - lp) * (0.1 + 0.3 * u)
        a[i] = lp * sin(PI * u) * 1.6 * 0.5
    bank["gren_throw"] = Sfx._to_stream(a, false)

    # quicar no chão
    n = int(0.16 * R)
    a = PoolRealArray()
    a.resize(n)
    lp = 0.0
    for i in range(n):
        var t: float = float(i) / R
        lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.35
        a[i] = (lp * exp(-t * 55.0) * 0.8 + sin(TAU * 170.0 * t) * exp(-t * 35.0) * 0.6 + sin(TAU * 1800.0 * t) * exp(-t * 90.0) * 0.15) * 0.7
    bank["gren_bounce"] = Sfx._to_stream(a, false)

    # explosão
    n = int(1.9 * R)
    a = PoolRealArray()
    a.resize(n)
    lp = 0.0
    ph = 0.0
    var lp2: float = 0.0
    for i in range(n):
        var t: float = float(i) / R
        lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.55
        lp2 += (rng.randf_range(-1.0, 1.0) - lp2) * 0.05
        ph += TAU * (38.0 + 120.0 * exp(-t * 7.0)) / R
        var crack: float = lp * exp(-t * 22.0) * 1.3
        var body: float = sin(ph) * exp(-t * 3.2) * 1.1
        var rumble: float = lp2 * exp(-t * 2.2) * 4.0
        a[i] = clamp((crack + body + rumble) * 0.62, -1.0, 1.0)
    bank["gren_boom"] = Sfx._to_stream(a, false)

    # fogo: acende (whoosh) + estalos
    n = int(1.3 * R)
    a = PoolRealArray()
    a.resize(n)
    lp = 0.0
    for i in range(n):
        var t: float = float(i) / R
        lp += (rng.randf_range(-1.0, 1.0) - lp) * (0.18 + 0.4 * min(t * 3.0, 1.0))
        var env: float = (1.0 - exp(-t * 18.0)) * exp(-t * 2.4)
        a[i] = lp * env * 1.3 * 0.7
    bank["gren_fire"] = Sfx._to_stream(a, false)

    # estalos de fogueira (3 s)
    n = int(3.0 * R)
    a = PoolRealArray()
    a.resize(n)
    lp = 0.0
    var pop: float = 0.0
    for i in range(n):
        var t: float = float(i) / R
        lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.08
        if rng.randf() < 0.0012:
            pop = rng.randf_range(0.4, 1.0)
        pop *= 0.9965
        a[i] = (lp * 0.55 + rng.randf_range(-1.0, 1.0) * pop * 0.5) * 0.6
    bank["gren_crackle"] = Sfx._to_stream(a, false)

    # gelo: estilhaços de vidro
    n = int(1.3 * R)
    a = PoolRealArray()
    a.resize(n)
    var freqs := []
    var starts := []
    for k in range(14):
        freqs.append(rng.randf_range(2200.0, 6200.0))
        starts.append(rng.randf_range(0.0, 0.5))
    lp = 0.0
    for i in range(n):
        var t: float = float(i) / R
        var v: float = 0.0
        for k in range(14):
            var dt: float = t - float(starts[k])
            if dt > 0.0:
                v += sin(TAU * float(freqs[k]) * dt) * exp(-dt * 24.0) * 0.14
        lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.2
        v += lp * exp(-t * 18.0) * 0.5 + sin(TAU * 90.0 * t) * exp(-t * 12.0) * 0.5
        a[i] = clamp(v, -1.0, 1.0) * 0.8
    bank["gren_ice"] = Sfx._to_stream(a, false)

    # fumaça: chiado
    n = int(1.8 * R)
    a = PoolRealArray()
    a.resize(n)
    lp = 0.0
    for i in range(n):
        var t: float = float(i) / R
        lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.7
        var hp: float = rng.randf_range(-1.0, 1.0) - lp * 0.6
        a[i] = hp * (1.0 - exp(-t * 30.0)) * exp(-t * 1.7) * 0.5
    bank["gren_smoke"] = Sfx._to_stream(a, false)

    # flash: estalo agudo
    n = int(0.7 * R)
    a = PoolRealArray()
    a.resize(n)
    lp = 0.0
    for i in range(n):
        var t: float = float(i) / R
        lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.9
        a[i] = clamp(lp * exp(-t * 14.0) * 1.6 + sin(TAU * 3100.0 * t) * exp(-t * 20.0) * 0.5 + sin(TAU * 120.0 * t) * exp(-t * 10.0) * 0.6, -1.0, 1.0) * 0.8
    bank["gren_flash"] = Sfx._to_stream(a, false)

    # zumbido no ouvido (cegueira)
    n = int(4.5 * R)
    a = PoolRealArray()
    a.resize(n)
    for i in range(n):
        var t: float = float(i) / R
        a[i] = (sin(TAU * 4100.0 * t) * 0.5 + sin(TAU * 5300.0 * t) * 0.25) * exp(-t * 0.7) * min(t * 40.0, 1.0) * 0.35
    bank["gren_ring"] = Sfx._to_stream(a, false)
