extends Reference
# Dados das armas. Orientação dos modelos: cano para -Z, origem na empunhadura (mão direita), em metros.

const WeaponModels = preload("res://weapon_models.gd")

# ordem usada para alternar armas: mão, automáticas, precisão, escopetas
const LIST := ["pistol", "revolver", "deagle", "mpistol", "smg", "rifle", "ak", "burst", "lmg", "dmr", "sniper", "shotgun", "autosg", "doublesg", "knife", "machete", "bat", "axe", "katana", "hammer", "crowbar", "spear", "pan"]

const DATA := {
    "pistol": {
        "cls": "pistol", "name": "PISTOLA", "model": "res://wpn_pistol.glb",
        "damage": 26.0, "delay": 0.26, "auto": false, "mag": 12, "reserve": 60, "reload": 1.5,
        "pellets": 1, "spread": 0.006, "range": 90.0,
        "muzzle": Vector3(0.0, 0.071, -0.147), "support": Vector3(-0.045, -0.035, -0.015),
        "hold": Vector3(0.05, 1.24, -0.34), "hold_pitch": 0.0,
        "shot": "shot_pistol", "dry": "dry", "pitch_var": 0.06, "flash": 0.12, "recoil": 0.9,
        "tracer": Color(1.0, 0.9, 0.5),
        "bot_damage": 13.0, "bot_burst": 1, "bot_pause": 0.55, "bot_rate": 1.5, "bot_pref": 0.75,
    },
    "rifle": {
        "cls": "rifle", "scope": "mid", "zoom": 3.0, "name": "RIFLE", "model": "res://wpn_rifle.glb",
        "damage": 17.0, "delay": 0.095, "auto": true, "mag": 30, "reserve": 120, "reload": 2.1,
        "pellets": 1, "spread": 0.018, "range": 130.0,
        "muzzle": Vector3(0.0, 0.130, -0.538), "support": Vector3(0.0, -0.06, -0.20),
        "hold": Vector3(0.09, 1.19, -0.20), "hold_pitch": 0.0,
        "shot": "shot_rifle", "dry": "dry", "pitch_var": 0.05, "flash": 0.17, "recoil": 0.45,
        "tracer": Color(1.0, 0.85, 0.4),
        "bot_damage": 8.5, "bot_burst": 3, "bot_pause": 1.0, "bot_rate": 1.7, "bot_pref": 1.0,
    },
    "shotgun": {
        "cls": "shotgun", "name": "ESCOPETA", "model": "res://wpn_shotgun.glb",
        "damage": 11.0, "delay": 0.85, "auto": false, "mag": 6, "reserve": 30, "reload": 0.55,
        "pellets": 8, "spread": 0.06, "range": 45.0,
        "muzzle": Vector3(0.0, 0.099, -0.576), "support": Vector3(0.0, -0.045, -0.16),
        "hold": Vector3(0.09, 1.19, -0.20), "hold_pitch": 0.0,
        "shot": "shot_shotgun", "dry": "dry", "pitch_var": 0.04, "flash": 0.28, "recoil": 1.6,
        "tracer": Color(1.0, 0.7, 0.3),
        "bot_damage": 6.0, "bot_burst": 1, "bot_pause": 1.3, "bot_rate": 1.0, "bot_pref": 0.4,
    },
    "revolver": {
        "cls": "pistol", "name": "REVÓLVER",
        "damage": 48, "delay": 0.55, "auto": false, "mag": 6, "reserve": 36, "reload": 2.3,
        "pellets": 1, "spread": 0.004, "range": 100,
        "muzzle": Vector3(0.0,0.087,-0.218), "support": Vector3(-0.045,-0.035,-0.015),
        "hold": Vector3(0.05,1.24,-0.34), "hold_pitch": 0.0,
        "shot": "shot_revolver", "dry": "dry", "pitch": 1.0, "pitch_var": 0.05, "flash": 0.16, "recoil": 1.4,
        "tracer": Color(1.0,0.85,0.45),
        "bot_damage": 24, "bot_burst": 1, "bot_pause": 0.8, "bot_rate": 1.2, "bot_pref": 0.9, "rank": 1.4,
    },
    "deagle": {
        "cls": "pistol", "name": "DESERT",
        "damage": 42, "delay": 0.4, "auto": false, "mag": 8, "reserve": 40, "reload": 1.8,
        "pellets": 1, "spread": 0.005, "range": 100,
        "muzzle": Vector3(0.0,0.075,-0.203), "support": Vector3(-0.045,-0.035,-0.015),
        "hold": Vector3(0.05,1.24,-0.34), "hold_pitch": 0.0,
        "shot": "shot_deagle", "dry": "dry", "pitch": 1.0, "pitch_var": 0.05, "flash": 0.18, "recoil": 1.3,
        "tracer": Color(1.0,0.85,0.45),
        "bot_damage": 21, "bot_burst": 1, "bot_pause": 0.7, "bot_rate": 1.3, "bot_pref": 0.9, "rank": 1.6,
    },
    "mpistol": {
        "cls": "pistol", "name": "MINI-AUTO",
        "damage": 9, "delay": 0.065, "auto": true, "mag": 24, "reserve": 120, "reload": 1.7,
        "pellets": 1, "spread": 0.03, "range": 60,
        "muzzle": Vector3(0.0,0.071,-0.171), "support": Vector3(-0.045,-0.035,-0.015),
        "hold": Vector3(0.05,1.24,-0.34), "hold_pitch": 0.0,
        "shot": "shot_mpistol", "dry": "dry", "pitch": 1.0, "pitch_var": 0.05, "flash": 0.12, "recoil": 0.5,
        "tracer": Color(1.0,0.9,0.5),
        "bot_damage": 5, "bot_burst": 4, "bot_pause": 0.9, "bot_rate": 1.5, "bot_pref": 0.8, "rank": 1.5,
    },
    "smg": {
        "cls": "rifle", "scope": "red", "zoom": 1.6, "name": "SUBMETRALHADORA",
        "damage": 11, "delay": 0.07, "auto": true, "mag": 32, "reserve": 160, "reload": 1.8,
        "pellets": 1, "spread": 0.026, "range": 70,
        "muzzle": Vector3(0.0,0.122,-0.395), "support": Vector3(0.0,-0.06,-0.165),
        "hold": Vector3(0.09,1.19,-0.20), "hold_pitch": 0.0,
        "shot": "shot_smg", "dry": "dry", "pitch": 1.0, "pitch_var": 0.05, "flash": 0.14, "recoil": 0.35,
        "tracer": Color(1.0,0.9,0.5),
        "bot_damage": 6, "bot_burst": 5, "bot_pause": 0.8, "bot_rate": 1.8, "bot_pref": 1.0, "rank": 2.2,
    },
    "ak": {
        "cls": "rifle", "name": "AK-47",
        "damage": 21, "delay": 0.11, "auto": true, "mag": 30, "reserve": 120, "reload": 2.3,
        "pellets": 1, "spread": 0.024, "range": 130,
        "muzzle": Vector3(0.0,0.132,-0.626), "support": Vector3(0.0,-0.05,-0.27),
        "hold": Vector3(0.09,1.19,-0.20), "hold_pitch": 0.0,
        "shot": "shot_ak", "dry": "dry", "pitch": 1.0, "pitch_var": 0.05, "flash": 0.18, "recoil": 0.55,
        "tracer": Color(1.0,0.8,0.35),
        "bot_damage": 10.5, "bot_burst": 3, "bot_pause": 1.0, "bot_rate": 1.6, "bot_pref": 1.0, "rank": 3.2,
    },
    "burst": {
        "cls": "rifle", "scope": "red", "zoom": 2.0, "name": "BURST",
        "damage": 19, "delay": 0.5, "auto": false, "mag": 30, "reserve": 120, "reload": 2.0,
        "pellets": 3, "spread": 0.012, "range": 140,
        "muzzle": Vector3(0.0,0.132,-0.466), "support": Vector3(0.0,-0.05,-0.24),
        "hold": Vector3(0.09,1.19,-0.20), "hold_pitch": 0.0,
        "shot": "shot_burst", "dry": "dry", "pitch": 1.0, "pitch_var": 0.05, "flash": 0.16, "recoil": 0.5,
        "tracer": Color(1.0,0.85,0.4),
        "bot_damage": 9, "bot_burst": 1, "bot_pause": 0.8, "bot_rate": 1.6, "bot_pref": 1.0, "rank": 3.0,"burst": 3, "burst_gap": 0.055,
    },
    "dmr": {
        "cls": "rifle", "scope": "mid", "zoom": 4.0, "name": "DMR",
        "damage": 38, "delay": 0.3, "auto": false, "mag": 10, "reserve": 50, "reload": 2.2,
        "pellets": 1, "spread": 0.006, "range": 190,
        "muzzle": Vector3(0.0,0.132,-0.706), "support": Vector3(0.0,-0.05,-0.29),
        "hold": Vector3(0.09,1.19,-0.20), "hold_pitch": 0.0,
        "shot": "shot_dmr", "dry": "dry", "pitch": 1.0, "pitch_var": 0.05, "flash": 0.17, "recoil": 0.9,
        "tracer": Color(1.0,0.9,0.5),
        "bot_damage": 18, "bot_burst": 1, "bot_pause": 0.9, "bot_rate": 1.3, "bot_pref": 0.9, "rank": 3.0,
    },
    "sniper": {
        "cls": "rifle", "scope": "long", "zoom": 8.0, "name": "SNIPER",
        "damage": 95, "delay": 1.4, "auto": false, "mag": 5, "reserve": 20, "reload": 3.0,
        "pellets": 1, "spread": 0.002, "range": 260,
        "muzzle": Vector3(0.0,0.132,-0.856), "support": Vector3(0.0,-0.05,-0.23),
        "hold": Vector3(0.09,1.19,-0.20), "hold_pitch": 0.0,
        "shot": "shot_sniper", "dry": "dry", "pitch": 1.0, "pitch_var": 0.05, "flash": 0.24, "recoil": 1.9,
        "tracer": Color(0.7,0.9,1.0),
        "bot_damage": 46, "bot_burst": 1, "bot_pause": 1.6, "bot_rate": 0.7, "bot_pref": 0.6, "rank": 2.8,
    },
    "lmg": {
        "cls": "rifle", "name": "METRALHADORA",
        "damage": 15, "delay": 0.085, "auto": true, "mag": 75, "reserve": 150, "reload": 4.2,
        "pellets": 1, "spread": 0.034, "range": 140,
        "muzzle": Vector3(0.0,0.142,-0.566), "support": Vector3(0.0,-0.04,-0.25),
        "hold": Vector3(0.09,1.19,-0.20), "hold_pitch": 0.0,
        "shot": "shot_lmg", "dry": "dry", "pitch": 1.0, "pitch_var": 0.05, "flash": 0.2, "recoil": 0.7,
        "tracer": Color(1.0,0.75,0.3),
        "bot_damage": 7.5, "bot_burst": 6, "bot_pause": 1.2, "bot_rate": 1.5, "bot_pref": 0.9, "rank": 3.1,
    },
    "autosg": {
        "cls": "rifle", "name": "AUTO-12",
        "damage": 9, "delay": 0.3, "auto": true, "mag": 8, "reserve": 40, "reload": 2.5,
        "pellets": 7, "spread": 0.07, "range": 45,
        "muzzle": Vector3(0.0,0.132,-0.57), "support": Vector3(0.0,-0.05,-0.235),
        "hold": Vector3(0.09,1.19,-0.20), "hold_pitch": 0.0,
        "shot": "shot_autosg", "dry": "dry", "pitch": 1.0, "pitch_var": 0.05, "flash": 0.28, "recoil": 1.0,
        "tracer": Color(1.0,0.7,0.3),
        "bot_damage": 4.5, "bot_burst": 2, "bot_pause": 1.0, "bot_rate": 1.1, "bot_pref": 0.5, "rank": 2.6,"ammo_cls": "shotgun",
    },
    "doublesg": {
        "cls": "shotgun", "name": "DUPLA",
        "damage": 13, "delay": 0.35, "auto": false, "mag": 2, "reserve": 20, "reload": 0.7,
        "pellets": 9, "spread": 0.075, "range": 40,
        "muzzle": Vector3(0.0,0.099,-0.595), "support": Vector3(0.0,-0.045,-0.16),
        "hold": Vector3(0.09,1.19,-0.20), "hold_pitch": 0.0,
        "shot": "shot_doublesg", "dry": "dry", "pitch": 1.0, "pitch_var": 0.05, "flash": 0.3, "recoil": 1.7,
        "tracer": Color(1.0,0.7,0.3),
        "bot_damage": 6.5, "bot_burst": 1, "bot_pause": 1.0, "bot_rate": 1.0, "bot_pref": 0.45, "rank": 2.3,"pump": false,
    },
    "knife": {
        "cls": "melee", "melee": true, "style": "stab", "name": "FACA",
        "damage": 34.0, "delay": 0.38, "auto": true, "mag": 1, "reserve": 0, "reload": 1.0,
        "pellets": 1, "spread": 0.0, "range": 1.9, "arc": 60.0, "hit_u": 0.45,
        "muzzle": Vector3(0, 0, -0.25), "support": Vector3(-0.3, -0.3, 0.2),
        "hold": Vector3(0.2, 1.14, -0.3), "hold_pitch": 0.1,
        "shot": "swing", "dry": "dry", "pitch_var": 0.08, "flash": 0.0, "recoil": 0.0,
        "tracer": Color(1, 1, 1),
        "bot_damage": 10.0, "bot_burst": 1, "bot_pause": 1.0, "bot_rate": 1.0, "bot_pref": 0.0, "rank": 0.5,
    },
    "machete": {
        "cls": "melee", "melee": true, "style": "slash", "name": "MACHETE",
        "damage": 46.0, "delay": 0.62, "auto": true, "mag": 1, "reserve": 0, "reload": 1.0,
        "pellets": 1, "spread": 0.0, "range": 2.3, "arc": 100.0, "hit_u": 0.5,
        "muzzle": Vector3(0, 0, -0.5), "support": Vector3(-0.3, -0.3, 0.2),
        "hold": Vector3(0.2, 1.13, -0.28), "hold_pitch": 0.2,
        "shot": "swing", "dry": "dry", "pitch_var": 0.08, "flash": 0.0, "recoil": 0.0,
        "tracer": Color(1, 1, 1),
        "bot_damage": 10.0, "bot_burst": 1, "bot_pause": 1.0, "bot_rate": 1.0, "bot_pref": 0.0, "rank": 0.5,
    },
    "bat": {
        "cls": "melee", "melee": true, "style": "slash", "name": "TACO",
        "damage": 55.0, "delay": 0.85, "auto": true, "mag": 1, "reserve": 0, "reload": 1.0,
        "pellets": 1, "spread": 0.0, "range": 2.5, "arc": 110.0, "hit_u": 0.5,
        "muzzle": Vector3(0, 0, -0.55), "support": Vector3(-0.3, -0.3, 0.2),
        "hold": Vector3(0.2, 1.14, -0.24), "hold_pitch": 0.45,
        "shot": "swing", "dry": "dry", "pitch_var": 0.08, "flash": 0.0, "recoil": 0.0,
        "tracer": Color(1, 1, 1),
        "bot_damage": 10.0, "bot_burst": 1, "bot_pause": 1.0, "bot_rate": 1.0, "bot_pref": 0.0, "rank": 0.5,
    },
    "axe": {
        "cls": "melee", "melee": true, "style": "smash", "name": "MACHADO",
        "damage": 70.0, "delay": 1.0, "auto": true, "mag": 1, "reserve": 0, "reload": 1.0,
        "pellets": 1, "spread": 0.0, "range": 2.3, "arc": 80.0, "hit_u": 0.55,
        "muzzle": Vector3(0, 0.04, -0.5), "support": Vector3(-0.3, -0.3, 0.2),
        "hold": Vector3(0.2, 1.13, -0.26), "hold_pitch": 0.35,
        "shot": "swing", "dry": "dry", "pitch_var": 0.08, "flash": 0.0, "recoil": 0.0,
        "tracer": Color(1, 1, 1),
        "bot_damage": 10.0, "bot_burst": 1, "bot_pause": 1.0, "bot_rate": 1.0, "bot_pref": 0.0, "rank": 0.5,
    },
    "katana": {
        "cls": "melee", "melee": true, "style": "slash", "name": "KATANA",
        "damage": 52.0, "delay": 0.5, "auto": true, "mag": 1, "reserve": 0, "reload": 1.0,
        "pellets": 1, "spread": 0.0, "range": 2.7, "arc": 120.0, "hit_u": 0.5,
        "muzzle": Vector3(0, 0, -0.9), "support": Vector3(-0.3, -0.3, 0.2),
        "hold": Vector3(0.2, 1.14, -0.26), "hold_pitch": 0.25,
        "shot": "swing", "dry": "dry", "pitch_var": 0.08, "flash": 0.0, "recoil": 0.0,
        "tracer": Color(1, 1, 1),
        "bot_damage": 10.0, "bot_burst": 1, "bot_pause": 1.0, "bot_rate": 1.0, "bot_pref": 0.0, "rank": 0.5,
    },
    "hammer": {
        "cls": "melee", "melee": true, "style": "smash", "name": "MARRETA",
        "damage": 85.0, "delay": 1.3, "auto": true, "mag": 1, "reserve": 0, "reload": 1.0,
        "pellets": 1, "spread": 0.0, "range": 2.4, "arc": 70.0, "hit_u": 0.55,
        "muzzle": Vector3(0, 0, -0.45), "support": Vector3(-0.3, -0.3, 0.2),
        "hold": Vector3(0.2, 1.12, -0.24), "hold_pitch": 0.45,
        "shot": "swing", "dry": "dry", "pitch_var": 0.08, "flash": 0.0, "recoil": 0.0,
        "tracer": Color(1, 1, 1),
        "bot_damage": 10.0, "bot_burst": 1, "bot_pause": 1.0, "bot_rate": 1.0, "bot_pref": 0.0, "rank": 0.5,
    },
    "crowbar": {
        "cls": "melee", "melee": true, "style": "slash", "name": "PÉ DE CABRA",
        "damage": 48.0, "delay": 0.7, "auto": true, "mag": 1, "reserve": 0, "reload": 1.0,
        "pellets": 1, "spread": 0.0, "range": 2.3, "arc": 90.0, "hit_u": 0.5,
        "muzzle": Vector3(0, 0.03, -0.55), "support": Vector3(-0.3, -0.3, 0.2),
        "hold": Vector3(0.2, 1.13, -0.26), "hold_pitch": 0.35,
        "shot": "swing", "dry": "dry", "pitch_var": 0.08, "flash": 0.0, "recoil": 0.0,
        "tracer": Color(1, 1, 1),
        "bot_damage": 10.0, "bot_burst": 1, "bot_pause": 1.0, "bot_rate": 1.0, "bot_pref": 0.0, "rank": 0.5,
    },
    "spear": {
        "cls": "melee", "melee": true, "style": "stab", "name": "LANÇA",
        "damage": 58.0, "delay": 0.8, "auto": true, "mag": 1, "reserve": 0, "reload": 1.0,
        "pellets": 1, "spread": 0.0, "range": 3.4, "arc": 40.0, "hit_u": 0.48,
        "muzzle": Vector3(0, 0, -1.0), "support": Vector3(-0.3, -0.3, 0.2),
        "hold": Vector3(0.2, 1.12, -0.2), "hold_pitch": 0.2,
        "shot": "swing", "dry": "dry", "pitch_var": 0.08, "flash": 0.0, "recoil": 0.0,
        "tracer": Color(1, 1, 1),
        "bot_damage": 10.0, "bot_burst": 1, "bot_pause": 1.0, "bot_rate": 1.0, "bot_pref": 0.0, "rank": 0.5,
    },
    "pan": {
        "cls": "melee", "melee": true, "style": "slash", "name": "FRIGIDEIRA",
        "damage": 40.0, "delay": 0.6, "auto": true, "mag": 1, "reserve": 0, "reload": 1.0,
        "pellets": 1, "spread": 0.0, "range": 2.1, "arc": 90.0, "hit_u": 0.5,
        "muzzle": Vector3(0, 0, -0.25), "support": Vector3(-0.3, -0.3, 0.2),
        "hold": Vector3(0.2, 1.13, -0.26), "hold_pitch": 0.3,
        "shot": "swing", "dry": "dry", "pitch_var": 0.08, "flash": 0.0, "recoil": 0.0,
        "tracer": Color(1, 1, 1),
        "bot_damage": 10.0, "bot_burst": 1, "bot_pause": 1.0, "bot_rate": 1.0, "bot_pref": 0.0, "rank": 0.5,
    },
}


static func get_data(id: String) -> Dictionary:
    return DATA.get(id, DATA["rifle"])



static func cls_of(id: String) -> String:
    return str(get_data(id).get("cls", id))


static func rank_of(id: String) -> float:
    var d: Dictionary = get_data(id)
    return float(d.get("rank", {"rifle": 3.0, "shotgun": 2.0, "pistol": 1.0}.get(id, 1.0)))


# nó 3D da arma: .glb se existir, senão o modelo procedural
static func make_model(id: String) -> Spatial:
    var d: Dictionary = get_data(id)
    if d.has("model"):
        var res = load(str(d["model"]))
        if res != null:
            return res.instance()
    return WeaponModels.build(id)
