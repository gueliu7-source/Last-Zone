extends Reference
# Loops de ambiente (4 s, sem emenda) de cada região do mapa e da chuva.

const Sfx = preload("res://sfx.gd")
const R := 22050.0
const LEN := 4.0
const LAYERS := ["wind", "waves", "traffic", "hum", "gen", "static", "mach", "hiss", "leaves", "grass", "cricket", "rain"]

# camadas de cada ambiente: nome da camada -> volume
const BEDS := {
    "default": {"wind": 0.45, "waves": 0.40},
    "cidade": {"traffic": 0.9, "hum": 0.35, "wind": 0.10},
    "base": {"wind": 0.32, "gen": 0.45, "static": 0.5},
    "fabrica": {"mach": 0.8, "gen": 0.25, "hiss": 0.45, "wind": 0.08},
    "vila": {"wind": 0.28, "leaves": 0.22, "cricket": 0.25},
    "porto": {"waves": 0.85, "wind": 0.30, "hiss": 0.12},
    "fazenda": {"wind": 0.38, "grass": 0.40, "cricket": 0.30},
    "colina": {"wind": 0.80, "grass": 0.18},
    "floresta": {"leaves": 0.55, "wind": 0.18, "cricket": 0.55},
    "rain": {"rain": 1.0},
}


static func _noise(rng: RandomNumberGenerator, n: int, k: float) -> PoolRealArray:
    var out := PoolRealArray()
    out.resize(n)
    var y: float = 0.0
    for pass_i in range(2):        # duas voltas: o fim do loop casa com o começo
        for i in range(n):
            y += (rng.randf_range(-1.0, 1.0) - y) * k
            if pass_i == 1:
                out[i] = y
    return out


static func build(bank: Dictionary, rng: RandomNumberGenerator) -> void:
    var n: int = int(LEN * R)
    # ruídos base compartilhados (cada um com um tom diferente)
    var nz := {
        "low": _noise(rng, n, 0.03),
        "mid": _noise(rng, n, 0.15),
        "hi": _noise(rng, n, 0.5),
    }
    for name in BEDS:
        var out := PoolRealArray()
        out.resize(n)
        var spec: Dictionary = BEDS[name]
        for layer in spec:
            out = _add_layer(out, layer, float(spec[layer]), nz, n)
        # normaliza para um pico suave
        var peak: float = 0.001
        for i in range(0, n, 7):
            peak = max(peak, abs(out[i]))
        var g: float = 0.7 / peak
        if name == "rain":
            g = 0.55 / peak
        for i in range(n):
            out[i] = out[i] * g
        bank["bed_" + name] = Sfx._to_stream(out, true)


static func _add_layer(out: PoolRealArray, layer: String, w: float, nz: Dictionary, n: int) -> PoolRealArray:
    var low: PoolRealArray = nz["low"]
    var mid: PoolRealArray = nz["mid"]
    var hi: PoolRealArray = nz["hi"]
    var lid: int = LAYERS.find(layer)
    for i in range(n):
        var t: float = float(i) / R
        var u: float = t / LEN
        var v: float = 0.0
        match lid:
            0:   # wind
                v = low[i] * 5.0 * (0.7 + 0.3 * sin(TAU * u)) + mid[i] * 0.25 * (0.5 + 0.5 * sin(TAU * u * 2.0 + 1.0))
            1:   # waves
                var sw: float = 0.5 + 0.5 * sin(TAU * u + 0.5)
                v = low[i] * 6.0 * sw * sw + hi[i] * 0.5 * pow(sw, 4.0)
            2:   # traffic
                v = low[i] * 5.0 * (0.65 + 0.35 * sin(TAU * u * 2.0)) + sin(TAU * 55.0 * t) * 0.08
                var b1: float = exp(-pow((t - 0.9) * 2.2, 2.0)) + exp(-pow((t - 2.8) * 1.8, 2.0)) * 0.8
                v += mid[i] * 1.4 * b1
            3:   # hum
                v = sin(TAU * 100.0 * t) * 0.10 + sin(TAU * 120.0 * t) * 0.07 + sin(TAU * 240.0 * t) * 0.03
            4:   # gen
                v = sin(TAU * 50.0 * t) * 0.14 + sin(TAU * 100.0 * t) * 0.08 + low[i] * 1.2
            5:   # static
                var gate: float = 1.0 if (0.5 + 0.5 * sin(TAU * u * 3.0 + 2.0) * sin(TAU * u * 7.0)) > 0.82 else 0.0
                v = hi[i] * 0.35 * gate
            6:   # mach
                var ph: float = fmod(t * 2.0, 1.0)
                v = exp(-ph * 9.0) * sin(TAU * 45.0 * t) * 0.9 + low[i] * 3.0 + mid[i] * 0.15 * exp(-fmod(t * 4.0 + 0.3, 1.0) * 6.0)
            7:   # hiss
                v = hi[i] * 0.28 * (0.5 + 0.5 * sin(TAU * u))
            8:   # leaves
                var sl: float = 0.5 + 0.5 * sin(TAU * u * 2.0 + 1.0)
                v = mid[i] * 1.0 * sl * sl + hi[i] * 0.08 * sl
            9:   # grass
                v = mid[i] * 0.55 * (0.6 + 0.4 * sin(TAU * u * 3.0))
            10:   # cricket
                var g1: float = 1.0 if fmod(t * 18.0, 1.0) > 0.55 else 0.0          # pulsos rápidos
                var g2: float = 1.0 if fmod(t * 1.5, 1.0) > 0.3 else 0.0             # grupos
                var g3: float = 0.0 if fmod(t * 22.0 + 0.3, 1.0) > 0.5 else 1.0
                var g4: float = 1.0 if fmod(t, 1.0) > 0.5 else 0.0
                v = sin(TAU * 3900.0 * t) * (1.0 - g1) * g2 * 0.09 + sin(TAU * 4300.0 * t) * g3 * g4 * 0.05
            11:   # rain
                v = hi[i] * 0.8 + mid[i] * 0.9 + low[i] * 1.2
        out[i] += v * w
    return out
