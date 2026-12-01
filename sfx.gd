extends Reference
# Sons gerados por código (nenhum arquivo de áudio). Tudo é calculado uma vez ao abrir o jogo.

const RATE := 22050


static func _buf(sec: float) -> PoolRealArray:
    var a := PoolRealArray()
    a.resize(int(sec * RATE))
    return a


static func _to_stream(f: PoolRealArray, loop: bool) -> AudioStreamSample:
    var bytes := PoolByteArray()
    bytes.resize(f.size() * 2)
    for i in range(f.size()):
        var iv: int = int(clamp(f[i], -1.0, 1.0) * 30000.0)
        if iv < 0:
            iv += 65536
        bytes[i * 2] = iv & 255
        bytes[i * 2 + 1] = (iv >> 8) & 255
    var s := AudioStreamSample.new()
    s.format = AudioStreamSample.FORMAT_16_BITS
    s.mix_rate = RATE
    s.stereo = false
    s.data = bytes
    if loop:
        s.loop_mode = AudioStreamSample.LOOP_FORWARD
        s.loop_begin = 0
        s.loop_end = f.size()
    return s


# Ruído filtrado (passa-baixa). Duas passadas deixam o começo e o fim do loop combinando.
static func _lp_noise(rng: RandomNumberGenerator, n: int, k: float) -> PoolRealArray:
    var out := PoolRealArray()
    out.resize(n)
    var y: float = 0.0
    for pass_i in range(2):
        for i in range(n):
            y += (rng.randf_range(-1.0, 1.0) - y) * k
            if pass_i == 1:
                out[i] = y
    return out


static func build_all() -> Dictionary:
    var rng := RandomNumberGenerator.new()
    rng.seed = 12345
    var bank := {}

    # --- tiro
    var a := _buf(0.30)
    var lp: float = 0.0
    var ph: float = 0.0
    for i in range(a.size()):
        var t: float = float(i) / RATE
        lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.5
        ph += TAU * (45.0 + 140.0 * exp(-t * 9.0)) / RATE
        a[i] = (lp * exp(-t * 28.0) * 1.2 + sin(ph) * exp(-t * 14.0) * 0.9 + lp * exp(-t * 9.0) * 0.25) * 0.6
    bank["shot"] = _to_stream(a, false)

    # --- acerto no inimigo (tique)
    a = _buf(0.08)
    for i in range(a.size()):
        var t: float = float(i) / RATE
        a[i] = sin(TAU * 1500.0 * t) * exp(-t * 55.0) * 0.6 + sin(TAU * 2300.0 * t) * exp(-t * 70.0) * 0.35
    bank["hit"] = _to_stream(a, false)

    # --- dano no jogador
    a = _buf(0.25)
    ph = 0.0
    lp = 0.0
    for i in range(a.size()):
        var t: float = float(i) / RATE
        lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.3
        ph += TAU * (70.0 + 100.0 * exp(-t * 12.0)) / RATE
        a[i] = sin(ph) * exp(-t * 11.0) * 0.9 + lp * exp(-t * 20.0) * 0.5
    bank["hurt"] = _to_stream(a, false)

    # --- passo
    a = _buf(0.12)
    lp = 0.0
    for i in range(a.size()):
        var t: float = float(i) / RATE
        lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.15
        a[i] = lp * exp(-t * 35.0) * 2.2
    bank["step"] = _to_stream(a, false)

    # --- recarregar (dois cliques)
    a = _buf(0.6)
    for i in range(a.size()):
        var t: float = float(i) / RATE
        var v: float = 0.0
        var l1: float = t
        if l1 < 0.08:
            v += (rng.randf_range(-1.0, 1.0) * 0.5 + sin(TAU * 1900.0 * l1) * 0.4) * exp(-l1 * 90.0)
        var l2: float = t - 0.34
        if l2 >= 0.0 and l2 < 0.1:
            v += (rng.randf_range(-1.0, 1.0) * 0.6 + sin(TAU * 1100.0 * l2) * 0.5) * exp(-l2 * 70.0)
        a[i] = v
    bank["reload"] = _to_stream(a, false)

    # --- item coletado
    a = _buf(0.25)
    for i in range(a.size()):
        var t: float = float(i) / RATE
        var f: float = 660.0
        var loc: float = t
        if t >= 0.1:
            f = 990.0
            loc = t - 0.1
        a[i] = sin(TAU * f * t) * exp(-loc * 12.0) * 0.55
    bank["pickup"] = _to_stream(a, false)

    # --- pouso
    a = _buf(0.4)
    ph = 0.0
    lp = 0.0
    for i in range(a.size()):
        var t: float = float(i) / RATE
        lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.2
        ph += TAU * (40.0 + 50.0 * exp(-t * 10.0)) / RATE
        a[i] = sin(ph) * exp(-t * 9.0) * 1.0 + lp * exp(-t * 22.0) * 0.7
    bank["land"] = _to_stream(a, false)

    # --- paraquedas abrindo
    a = _buf(0.6)
    lp = 0.0
    for i in range(a.size()):
        var t: float = float(i) / RATE
        lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.25
        var env: float = min(t / 0.06, 1.0) * exp(-max(t - 0.06, 0.0) * 6.0)
        a[i] = lp * env * 2.0 + sin(TAU * 70.0 * t) * exp(-t * 9.0) * 0.5
    bank["chute"] = _to_stream(a, false)

    # --- aviso da zona
    a = _buf(0.7)
    for i in range(a.size()):
        var t: float = float(i) / RATE
        var v: float = 0.0
        if t < 0.18:
            v = sin(TAU * 740.0 * t) * min(t * 150.0, 1.0) * min((0.18 - t) * 150.0, 1.0)
        elif t >= 0.28 and t < 0.46:
            var u: float = t - 0.28
            v = sin(TAU * 740.0 * t) * min(u * 150.0, 1.0) * min((0.18 - u) * 150.0, 1.0)
        a[i] = v * 0.5
    bank["zone"] = _to_stream(a, false)

    # --- trovão (ruído grave com ataque seco e cauda longa)
    a = _buf(2.6)
    var th1: float = 0.0
    var th2: float = 0.0
    for i in range(a.size()):
        var t: float = float(i) / RATE
        th1 += (randf() * 2.0 - 1.0 - th1) * 0.035
        th2 += (th1 - th2) * 0.12
        var env_t: float = min(t * 40.0, 1.0) * exp(-t * 1.5) * (0.7 + 0.3 * sin(t * 9.0))
        a[i] = clamp(th2 * 9.0 * env_t, -0.9, 0.9) * 0.8
    bank["thunder"] = _to_stream(a, false)

    # --- derrota (descendo)
    a = _buf(1.0)
    ph = 0.0
    for i in range(a.size()):
        var t: float = float(i) / RATE
        ph += TAU * (330.0 - 220.0 * t) / RATE
        a[i] = (sin(ph) + 0.4 * sin(ph * 2.0)) * exp(-t * 2.2) * 0.5
    bank["lose"] = _to_stream(a, false)

    # --- vitória (arpejo)
    a = _buf(1.0)
    var notes := [523.0, 659.0, 784.0, 1047.0]
    for i in range(a.size()):
        var t: float = float(i) / RATE
        var v: float = 0.0
        for k in range(4):
            var l: float = t - float(k) * 0.16
            if l >= 0.0:
                var dur: float = 0.5
                if k == 3:
                    dur = 1.0
                v += sin(TAU * notes[k] * t) * exp(-l * (3.0 / dur) * 2.0) * 0.28
        a[i] = v
    bank["win"] = _to_stream(a, false)

    # --- vento (loop de 2 s)
    var n: int = int(2.0 * RATE)
    var w := _lp_noise(rng, n, 0.07)
    for i in range(n):
        var t: float = float(i) / RATE
        w[i] = w[i] * 2.2 * (0.75 + 0.25 * sin(TAU * t / 2.0))
    bank["wind"] = _to_stream(w, true)

    # --- motor do avião (loop de 1 s; frequências inteiras = emenda perfeita)
    n = RATE
    var e := _lp_noise(rng, n, 0.1)
    for i in range(n):
        var t: float = float(i) / RATE
        var tone: float = sin(TAU * 58.0 * t) * 0.5 + sin(TAU * 116.0 * t) * 0.3 + sin(TAU * 174.0 * t) * 0.15
        e[i] = (tone + e[i] * 2.5) * (1.0 + 0.25 * sin(TAU * 9.0 * t)) * 0.42
    bank["engine"] = _to_stream(e, true)

    # ================= armas =================
    # pistola: estalo seco e agudo
    a = _buf(0.28)
    lp = 0.0
    ph = 0.0
    var prev: float = 0.0
    for i in range(a.size()):
        var t: float = float(i) / RATE
        var n1: float = rng.randf_range(-1.0, 1.0)
        var hp: float = n1 - prev * 0.6          # passa-alta simples: som mais "fino"
        prev = n1
        lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.25
        ph += TAU * (160.0 * exp(-t * 28.0) + 70.0) / RATE
        a[i] = (hp * exp(-t * 55.0) * 0.9 + sin(ph) * exp(-t * 26.0) * 0.55 + lp * exp(-t * 14.0) * 0.18) * 0.8
    bank["shot_pistol"] = _to_stream(a, false)

    # rifle: estouro médio, mais grave, com cauda curta
    a = _buf(0.34)
    lp = 0.0
    ph = 0.0
    for i in range(a.size()):
        var t: float = float(i) / RATE
        lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.42
        ph += TAU * (60.0 + 110.0 * exp(-t * 14.0)) / RATE
        a[i] = (lp * exp(-t * 30.0) * 1.2 + sin(ph) * exp(-t * 16.0) * 0.85 + lp * exp(-t * 8.0) * 0.22) * 0.62
    bank["shot_rifle"] = _to_stream(a, false)

    # escopeta: estrondo grave e longo
    a = _buf(0.9)
    lp = 0.0
    var lp2: float = 0.0
    ph = 0.0
    for i in range(a.size()):
        var t: float = float(i) / RATE
        lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.3
        lp2 += (rng.randf_range(-1.0, 1.0) - lp2) * 0.07
        ph += TAU * (32.0 + 90.0 * exp(-t * 10.0)) / RATE
        a[i] = (lp * exp(-t * 14.0) * 1.3 + sin(ph) * exp(-t * 6.5) * 1.1 + lp2 * exp(-t * 3.5) * 1.6) * 0.55
    bank["shot_shotgun"] = _to_stream(a, false)

    # clique de arma vazia
    a = _buf(0.08)
    for i in range(a.size()):
        var t: float = float(i) / RATE
        a[i] = (rng.randf_range(-1.0, 1.0) * 0.4 + sin(TAU * 1400.0 * t) * 0.5) * exp(-t * 90.0)
    bank["dry"] = _to_stream(a, false)

    # sacar a arma (dois estalos metálicos)
    a = _buf(0.3)
    for i in range(a.size()):
        var t: float = float(i) / RATE
        var v: float = 0.0
        v += (rng.randf_range(-1.0, 1.0) * 0.4 + sin(TAU * 2100.0 * t) * 0.4) * exp(-t * 80.0)
        var l2: float = t - 0.12
        if l2 >= 0.0:
            v += (rng.randf_range(-1.0, 1.0) * 0.3 + sin(TAU * 1300.0 * l2) * 0.5) * exp(-l2 * 60.0)
        a[i] = v * 0.7
    bank["draw"] = _to_stream(a, false)

    # pente saindo (clique + deslize)
    a = _buf(0.22)
    lp = 0.0
    for i in range(a.size()):
        var t: float = float(i) / RATE
        lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.3
        a[i] = (sin(TAU * 2600.0 * t) * exp(-t * 110.0) * 0.5 + lp * exp(-t * 28.0) * 0.9 * min(t * 60.0, 1.0)) * 0.8
    bank["mag_out"] = _to_stream(a, false)

    # pente entrando (baque + trava)
    a = _buf(0.25)
    for i in range(a.size()):
        var t: float = float(i) / RATE
        var v: float = sin(TAU * 220.0 * t) * exp(-t * 40.0) * 0.8 + rng.randf_range(-1.0, 1.0) * exp(-t * 60.0) * 0.3
        var l2: float = t - 0.09
        if l2 >= 0.0:
            v += (sin(TAU * 1800.0 * l2) * 0.5 + rng.randf_range(-1.0, 1.0) * 0.3) * exp(-l2 * 90.0)
        a[i] = v * 0.8
    bank["mag_in"] = _to_stream(a, false)

    # ferrolho/ferrolho da pistola
    a = _buf(0.32)
    lp = 0.0
    for i in range(a.size()):
        var t: float = float(i) / RATE
        lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.35
        var v: float = lp * exp(-t * 18.0) * min(t * 50.0, 1.0) * 0.7
        var l2: float = t - 0.15
        if l2 >= 0.0:
            v += (sin(TAU * 1500.0 * l2) * 0.5 + rng.randf_range(-1.0, 1.0) * 0.4) * exp(-l2 * 70.0)
        a[i] = v
    bank["slide"] = _to_stream(a, false)
    bank["bolt"] = bank["slide"]

    # bomba da escopeta (ka-chk)
    a = _buf(0.45)
    lp = 0.0
    for i in range(a.size()):
        var t: float = float(i) / RATE
        lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.3
        var v: float = (sin(TAU * 700.0 * t) * 0.4 + lp * 0.6) * exp(-t * 45.0)
        var l2: float = t - 0.2
        if l2 >= 0.0:
            v += (sin(TAU * 520.0 * l2) * 0.6 + lp * 0.7) * exp(-l2 * 40.0)
        a[i] = v * 0.9
    bank["pump"] = _to_stream(a, false)

    # cartucho entrando
    a = _buf(0.12)
    for i in range(a.size()):
        var t: float = float(i) / RATE
        a[i] = (sin(TAU * 3100.0 * t) * 0.45 + sin(TAU * 1900.0 * t) * 0.3 + rng.randf_range(-1.0, 1.0) * 0.2) * exp(-t * 70.0)
    bank["shell"] = _to_stream(a, false)

    return bank
