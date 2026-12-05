extends Reference
# Guarda-roupa: cada personagem tem um "outfit" (estilos + cores). Só o que difere do visual original é salvo.
# Código de texto: "hair=long;hairc=ff8800;top=jacket" — usado no caminho do modelo: "gen://Nome@codigo".

const CharGen = preload("res://char_gen.gd")
const SETTINGS := "user://settings.cfg"

const STYLE_KEYS := ["hair", "hat", "face", "scarf", "top", "pants", "boots", "gloves", "pack"]
const COLOR_KEYS := ["skin", "hairc", "hatc", "topc", "accent", "pantsc", "bootc", "glovec", "packc", "eyec"]

const OPTIONS := {
    "hair": ["spiky", "short", "long", "ponytail", "bun", "mohawk", "afro", "bald"],
    "hat": ["none", "cap", "beanie", "helmet", "headband", "bandana"],
    "face": ["none", "shades", "mask", "goggles"],
    "scarf": ["none", "scarf"],
    "top": ["tactical", "jacket", "hoodie", "tshirt", "tank"],
    "pants": ["cargo", "jeans", "shorts"],
    "boots": ["boots", "sneakers", "heavy"],
    "gloves": ["gloves", "fingerless", "none"],
    "pack": ["pack", "big", "none"],
}
const LABEL := {
    "spiky": "Espetado", "short": "Curto", "long": "Longo", "ponytail": "Rabo de cavalo", "bun": "Coque", "mohawk": "Moicano",
    "afro": "Black power", "bald": "Careca",
    "none": "Nenhum", "cap": "Boné", "beanie": "Gorro", "helmet": "Capacete", "headband": "Faixa", "bandana": "Bandana",
    "shades": "Óculos escuros", "mask": "Máscara", "goggles": "Óculos de proteção", "scarf": "Cachecol",
    "tactical": "Colete tático", "jacket": "Jaqueta", "hoodie": "Moletom", "tshirt": "Camiseta", "tank": "Regata",
    "cargo": "Cargo", "jeans": "Jeans", "shorts": "Bermuda",
    "boots": "Botas", "sneakers": "Tênis", "heavy": "Coturno",
    "gloves": "Luvas", "fingerless": "Meia luva", "pack": "Mochila", "big": "Mochila grande",
}
# categorias da tela de roupas: [título, [[chave, rótulo, é_cor]...]]
const TABS := [
    ["CABEÇA", [["hair", "Cabelo", false], ["hairc", "Cor do cabelo", true], ["hat", "Chapéu", false], ["hatc", "Cor do chapéu", true], ["face", "Rosto", false]]],
    ["TRONCO", [["top", "Blusa", false], ["topc", "Cor da blusa", true], ["accent", "Detalhes", true], ["scarf", "Cachecol", false], ["pack", "Mochila", false], ["packc", "Cor da mochila", true]]],
    ["PERNAS", [["pants", "Calça", false], ["pantsc", "Cor da calça", true], ["boots", "Calçado", false], ["bootc", "Cor do calçado", true]]],
    ["EXTRAS", [["gloves", "Luvas", false], ["glovec", "Cor das luvas", true], ["skin", "Pele", true], ["eyec", "Olhos", true]]],
]
const PALETTE := [
    Color(0.10, 0.10, 0.12), Color(0.85, 0.85, 0.88), Color(0.78, 0.10, 0.12), Color(0.92, 0.38, 0.10), Color(0.96, 0.78, 0.20),
    Color(0.30, 0.60, 0.22), Color(0.10, 0.45, 0.30), Color(0.20, 0.72, 0.88), Color(0.14, 0.25, 0.60), Color(0.50, 0.25, 0.72),
    Color(0.95, 0.20, 0.65), Color(0.45, 0.30, 0.18), Color(0.34, 0.36, 0.22), Color(0.40, 0.42, 0.48)]
const SKINS := [Color(0.97, 0.82, 0.74), Color(0.96, 0.80, 0.70), Color(0.90, 0.68, 0.52), Color(0.78, 0.58, 0.44),
    Color(0.62, 0.42, 0.30), Color(0.45, 0.30, 0.22), Color(0.32, 0.21, 0.16)]
const HAIRS := [Color(0.07, 0.07, 0.09), Color(0.20, 0.14, 0.09), Color(0.45, 0.28, 0.14), Color(0.96, 0.84, 0.42), Color(0.92, 0.38, 0.10),
    Color(0.78, 0.10, 0.12), Color(0.93, 0.93, 0.96), Color(0.15, 0.80, 0.95), Color(0.95, 0.20, 0.65), Color(0.50, 0.25, 0.72)]
const EYES := [Color(0.20, 0.14, 0.09), Color(0.15, 0.35, 0.65), Color(0.20, 0.55, 0.30), Color(0.85, 0.15, 0.15), Color(0.70, 0.40, 0.95), Color(0.9, 0.7, 0.2)]


static func swatches(key: String) -> Array:
    if key == "skin":
        return SKINS
    if key == "hairc":
        return HAIRS
    if key == "eyec":
        return EYES
    return PALETTE


static func base_for(name: String) -> Dictionary:
    var s: Dictionary = CharGen.STYLES.get(name, CharGen.STYLES["Kael"])
    var o := {"skin": s["skin"], "hairc": s["hair"], "topc": s["suit"], "accent": s["accent"], "pantsc": s["pants"], "bootc": s["boot"],
        "glovec": s["glove"], "packc": s["pack"], "eyec": s["eye"], "hatc": s.get("helm", s["accent"]),
        "hair": s["hs"], "hat": "none", "face": "none", "scarf": "none", "top": "tactical", "pants": "cargo", "boots": "boots",
        "gloves": "gloves", "pack": "pack"}
    if s["hs"] == "helmet":
        o["hair"] = "short"
        o["hat"] = "helmet"
    return o


static func to_code(o: Dictionary, base: Dictionary) -> String:
    var parts := []
    for k in STYLE_KEYS:
        if o[k] != base[k]:
            parts.append("%s=%s" % [k, o[k]])
    for k in COLOR_KEYS:
        if not (o[k] as Color).is_equal_approx(base[k]):
            parts.append("%s=%s" % [k, (o[k] as Color).to_html(false)])
    return PoolStringArray(parts).join(";")


static func apply_code(o: Dictionary, code: String) -> Dictionary:
    var r: Dictionary = o.duplicate()
    for kv in code.split(";"):
        var p: PoolStringArray = kv.split("=")
        if p.size() != 2:
            continue
        var k: String = p[0]
        if k in STYLE_KEYS:
            if (OPTIONS[k] as Array).has(p[1]):
                r[k] = p[1]
        elif k in COLOR_KEYS:
            if p[1].is_valid_html_color():
                r[k] = Color(p[1])
    return r


static func saved(name: String) -> Dictionary:
    var cf := ConfigFile.new()
    cf.load(SETTINGS)
    return apply_code(base_for(name), str(cf.get_value("outfit", name, "")))


static func save(name: String, o: Dictionary) -> void:
    var cf := ConfigFile.new()
    cf.load(SETTINGS)
    cf.set_value("outfit", name, to_code(o, base_for(name)))
    cf.save(SETTINGS)


static func spec(name: String, o: Dictionary) -> String:
    var code: String = to_code(o, base_for(name))
    return name if code == "" else name + "@" + code


# caminho do modelo para o jogador (usa a roupa salva)
static func player_path(name: String) -> String:
    return "gen://" + spec(name, saved(name))


static func random_outfit(name: String, rng: RandomNumberGenerator) -> Dictionary:
    var o: Dictionary = base_for(name)
    for k in STYLE_KEYS:
        var opts: Array = OPTIONS[k]
        o[k] = opts[rng.randi() % opts.size()]
    for k in COLOR_KEYS:
        var sw: Array = swatches(k)
        o[k] = sw[rng.randi() % sw.size()]
    if o["hat"] == "helmet" and rng.randf() < 0.5:
        o["hat"] = "cap"
    return o


static func random_path(name: String, rng: RandomNumberGenerator) -> String:
    return "gen://" + spec(name, random_outfit(name, rng))
