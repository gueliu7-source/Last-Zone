extends Node
# Gerencia o som ambiente: loop da região onde o jogador está (com transição suave), chuva da tempestade
# e sons soltos (pássaros, cachorro, buzina...) em volta do jogador. Os sons são gerados numa thread
# em segundo plano para não atrasar a abertura do jogo.

const Sfx2 = preload("res://sfx2.gd")
const SfxAmb = preload("res://sfx_amb.gd")

const BED_OF := {"Cidade": "cidade", "Base Militar": "base", "Fábrica": "fabrica", "Vila": "vila", "Porto": "porto",
    "Fazenda": "fazenda", "Colina": "colina", "Floresta": "floresta", "": "default"}
const EVENTS := {
    "cidade": ["amb_carhorn", "amb_siren", "amb_dog", "amb_carhorn", "amb_bird_0"],
    "base": ["amb_radio", "amb_clang", "amb_radio", "amb_bird_1"],
    "fabrica": ["amb_clang", "amb_steam", "amb_clang", "amb_steam"],
    "vila": ["amb_bird_0", "amb_rooster", "amb_dog", "amb_bell", "amb_bird_1", "amb_dog"],
    "porto": ["amb_gull", "amb_gull", "amb_shiphorn", "amb_gull", "amb_bell"],
    "fazenda": ["amb_moo", "amb_rooster", "amb_bird_2", "amb_moo", "amb_dog", "amb_bird_0"],
    "colina": ["amb_bird_1", "amb_wolf", "amb_bird_2", "amb_bird_0"],
    "floresta": ["amb_bird_0", "amb_bird_1", "amb_bird_2", "amb_woodpecker", "amb_owl", "amb_wolf", "amb_bird_2"],
    "default": ["amb_gull", "amb_bird_2"],
}
const BED_DB := {"cidade": -13.0, "base": -14.0, "fabrica": -12.0, "vila": -15.0, "porto": -12.0, "fazenda": -14.0,
    "colina": -14.0, "floresta": -12.0, "default": -17.0}

var main
var thread: Thread = null
var ready_bank := {}
var players := {}            # nome do loop -> AudioStreamPlayer
var cur_bed := "default"
var region_t := 0.0
var ev_t := 5.0
var done := false


func setup(m) -> void:
    main = m
    pause_mode = Node.PAUSE_MODE_PROCESS
    thread = Thread.new()
    thread.start(self, "_generate")


func _generate(_u) -> Dictionary:
    var rng := RandomNumberGenerator.new()
    rng.seed = 777
    var bank := {}
    Sfx2.build(bank, rng)
    SfxAmb.build(bank, rng)
    return bank


func _player_for(bed: String) -> AudioStreamPlayer:
    if not players.has(bed):
        var p := AudioStreamPlayer.new()
        p.stream = main.sfx_bank["bed_" + bed]
        p.volume_db = -60.0
        p.pause_mode = Node.PAUSE_MODE_PROCESS
        add_child(p)
        players[bed] = p
    return players[bed]


func _process(delta: float) -> void:
    if thread != null and not thread.is_alive():
        var bank: Dictionary = thread.wait_to_finish()
        thread = null
        for k in bank:
            main.sfx_bank[k] = bank[k]
        done = true
    if not done or main.player == null:
        return
    var pl = main.player
    var paused: bool = get_tree().paused
    var on_ground: bool = pl.mode == "ground" or pl.mode == "drive"
    var storm_k: float = main.storm.k if main.storm != null else 0.0

    region_t -= delta
    if region_t <= 0.0:
        region_t = 0.4
        var rn: String = main._region_name(pl.translation)
        cur_bed = BED_OF.get(rn, "default")

    # volume de cada loop: o da região atual sobe, os outros descem; chuva acompanha a tempestade
    var base_db: float = float(BED_DB.get(cur_bed, -15.0)) - storm_k * 9.0
    if not on_ground:
        base_db = -42.0
    var fade: float = min(delta * 0.8, 1.0)
    for bed in BED_DB:
        var want: float = base_db if bed == cur_bed else -60.0
        if players.has(bed) or bed == cur_bed:
            var p: AudioStreamPlayer = _player_for(bed)
            p.volume_db = lerp(p.volume_db, want, fade)
            if p.volume_db > -55.0 and not p.playing:
                p.play()
            elif p.volume_db <= -55.0 and p.playing:
                p.stop()
            p.stream_paused = paused
    var rp: AudioStreamPlayer = _player_for("rain")
    var rain_want: float = -60.0
    if storm_k > 0.03:
        rain_want = lerp(-30.0, -7.0, storm_k)
    rp.volume_db = lerp(rp.volume_db, rain_want, min(delta * 1.5, 1.0))
    if rp.volume_db > -55.0 and not rp.playing:
        rp.play()
    elif rp.volume_db <= -55.0 and rp.playing:
        rp.stop()
    rp.stream_paused = paused

    # sons soltos em volta do jogador
    if paused or not on_ground or storm_k > 0.5:
        return
    ev_t -= delta
    if ev_t <= 0.0:
        ev_t = rand_range(3.0, 8.0)
        var list: Array = EVENTS.get(cur_bed, EVENTS["default"])
        var nm: String = list[randi() % list.size()]
        var ang: float = rand_range(0.0, TAU)
        var dist: float = rand_range(18.0, 55.0)
        var pos: Vector3 = pl.translation + Vector3(cos(ang) * dist, 2.0, sin(ang) * dist)
        main.snd(nm, pos, rand_range(-6.0, -1.0), rand_range(0.94, 1.06))
