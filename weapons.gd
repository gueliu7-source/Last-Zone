extends Reference
# Dados das armas. Orientação dos modelos: cano para -Z, origem na empunhadura (mão direita), em metros.

const LIST := ["pistol", "rifle", "shotgun"]

const DATA := {
    "pistol": {
        "name": "PISTOLA", "model": "res://wpn_pistol.glb",
        "damage": 26.0, "delay": 0.26, "auto": false, "mag": 12, "reserve": 60, "reload": 1.5,
        "pellets": 1, "spread": 0.006, "range": 90.0,
        "muzzle": Vector3(0.0, 0.071, -0.147), "support": Vector3(-0.045, -0.035, -0.015),
        "hold": Vector3(0.05, 1.24, -0.34), "hold_pitch": 0.0,
        "shot": "shot_pistol", "dry": "dry", "pitch_var": 0.06, "flash": 0.12, "recoil": 0.9,
        "tracer": Color(1.0, 0.9, 0.5),
        "bot_damage": 13.0, "bot_burst": 1, "bot_pause": 0.55, "bot_rate": 1.5, "bot_pref": 0.75,
    },
    "rifle": {
        "name": "RIFLE", "model": "res://wpn_rifle.glb",
        "damage": 17.0, "delay": 0.095, "auto": true, "mag": 30, "reserve": 120, "reload": 2.1,
        "pellets": 1, "spread": 0.018, "range": 130.0,
        "muzzle": Vector3(0.0, 0.130, -0.538), "support": Vector3(0.0, -0.06, -0.20),
        "hold": Vector3(0.09, 1.19, -0.20), "hold_pitch": 0.0,
        "shot": "shot_rifle", "dry": "dry", "pitch_var": 0.05, "flash": 0.17, "recoil": 0.45,
        "tracer": Color(1.0, 0.85, 0.4),
        "bot_damage": 8.5, "bot_burst": 3, "bot_pause": 1.0, "bot_rate": 1.7, "bot_pref": 1.0,
    },
    "shotgun": {
        "name": "ESCOPETA", "model": "res://wpn_shotgun.glb",
        "damage": 11.0, "delay": 0.85, "auto": false, "mag": 6, "reserve": 30, "reload": 0.55,
        "pellets": 8, "spread": 0.06, "range": 45.0,
        "muzzle": Vector3(0.0, 0.099, -0.576), "support": Vector3(0.0, -0.045, -0.16),
        "hold": Vector3(0.09, 1.19, -0.20), "hold_pitch": 0.0,
        "shot": "shot_shotgun", "dry": "dry", "pitch_var": 0.04, "flash": 0.28, "recoil": 1.6,
        "tracer": Color(1.0, 0.7, 0.3),
        "bot_damage": 6.0, "bot_burst": 1, "bot_pause": 1.3, "bot_rate": 1.0, "bot_pref": 0.4,
    },
}


static func get_data(id: String) -> Dictionary:
    return DATA.get(id, DATA["rifle"])
