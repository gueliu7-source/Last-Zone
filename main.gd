extends Spatial
# Cena principal: monta o mapa, spawna jogador/bots/itens e controla o HUD.
# Tudo é feito para rodar leve em PCs fracos (GLES2, sem sombras, 960x540).

const PlayerScript = preload("res://player.gd")
const BotScript = preload("res://bot.gd")
const ZoneScript = preload("res://zone.gd")
const FX = preload("res://fx.gd")
const MapData = preload("res://map_data.gd")
const Sfx = preload("res://sfx.gd")
const BrainScript = preload("res://brain.gd")
const VehicleScript = preload("res://vehicle.gd")

const PLANE_Y := 260.0
const PLANE_SPEED := 30.0

const BOT_COUNT := 15
const CHARS := [
    ["Kael", "res://player.glb"], ["Raven", "res://char_raven.glb"], ["Rex", "res://char_rex.glb"],
    ["Nova", "res://char_nova.glb"], ["Blaze", "res://char_blaze.glb"], ["Jade", "res://char_jade.glb"],
    ["Neon", "res://char_neon.glb"]
]
const SETTINGS_FILE := "user://settings.cfg"
const PICKUP_COUNT := 44

var rng := RandomNumberGenerator.new()
var player
var zone
var env
var bots: Array = []
var lod_nodes: Array = []     # [MeshInstance, é_detalhado, centro_xz] — troca detalhe por distância
var lod_t := 0.0
var pickups: Array = []
var last_region := ""
var sfx_bank := {}
var brain
var char_idx := 0
var started := false
var bot_shift := 0
var cover_points: Array = []   # [x, z, raio] de prédios/caixas grandes (cobertura dos bots)
var loop_wind
var loop_engine
var plane
var plane_dir := Vector3.FORWARD
var plane_end := Vector3.ZERO
var was_shrinking := false
var mat_cache := {}
var editing := false           # true = modo EDITOR DE MAPA (sem jogador, bots, avião)
var pieces_ok := false
var pieces_h = null            # pieces.gd: peças do mapa (prédios etc.) que podem ser movidas no editor
var island_mat_ref = null
var piece_nodes: Array = []
const ChaoScript = preload("res://chao.gd")
const GramaScript = preload("res://grama.gd")
var grama = null          # mato com vento e pisoteio (grama.gd)
var chao = null           # chão editável (chao.gd)
var terrain_mat = null     # material do chão de grama (textura repetida); null = usa só a cor dos vértices
var kills := 0
var rank := 0
var game_over := false

var sun_light: DirectionalLight = null
var quality := 0            # 0 = normal, 1 = leve (cai de 50 fps), 2 = muito leve (cai de 30 fps)
var lod_radius := 62.0
var fps_timer := -4.0

var hud
var lbl_top_left
var lbl_top_right
var lbl_fps
var lbl_health
var lbl_ammo
var lbl_center
var lbl_cross
var lbl_region


func _ready() -> void:
    pause_mode = Node.PAUSE_MODE_PROCESS
    randomize()
    rng.randomize()
    Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
    OS.window_size = Vector2(1280, 720)
    OS.center_window()

    editing = get_tree().has_meta("modo_editor") and bool(get_tree().get_meta("modo_editor"))
    if editing:
        _start_editor()
        return

    bot_shift = randi() % 6
    brain = BrainScript.new()
    brain.load_data()
    for b in MapData.BOXES:
        if b[4] > 2.2 and max(b[3], b[5]) > 1.5:
            cover_points.append([b[0], b[2], max(b[3], b[5]) * 0.5])
    _setup_environment()
    _setup_audio()
    _build_island()

    var pool: Array = _ground_points(MapData.SPAWNS, 1.5)
    pool.shuffle()
    var spawns: Array = []
    for i in range(BOT_COUNT + 1):
        spawns.append(pool[i % pool.size()])

    zone = ZoneScript.new()
    add_child(zone)

    var cf := ConfigFile.new()
    if cf.load(SETTINGS_FILE) == OK:
        char_idx = int(clamp(int(cf.get_value("game", "char", 0)), 0, CHARS.size() - 1))
    player = PlayerScript.new()
    player.model_path = CHARS[char_idx][1]
    add_child(player)
    player.connect("died", self, "_on_player_died")
    player.connect("landed", self, "_on_landed")

    for i in range(BOT_COUNT):
        var b = BotScript.new()
        b.translation = spawns[i + 1]
        b.target = player
        b.zone = zone
        b.char_path = _bot_char(i)
        add_child(b)
        b.connect("bot_died", self, "_on_bot_died")
        bots.append(b)

    _spawn_pickups(spawns)
    if not (pieces_ok and pieces_h.EMPTY_BASE):
        _spawn_cars()
    _build_hud()
    _start_flight()


# ---------------------------------------------------------------- mundo

func _setup_environment() -> void:
    env = Environment.new()
    var sky := ProceduralSky.new()
    sky.sky_top_color = Color(0.16, 0.50, 0.90)
    sky.sky_horizon_color = Color(0.72, 0.84, 0.95)
    sky.ground_horizon_color = Color(0.72, 0.84, 0.95)
    sky.ground_bottom_color = Color(0.55, 0.70, 0.85)
    sky.sun_angle_min = 2.0
    sky.sun_angle_max = 25.0
    sky.sun_energy = 1.2
    sky.texture_size = ProceduralSky.TEXTURE_SIZE_256
    env.background_mode = Environment.BG_SKY
    env.background_sky = sky
    env.ambient_light_color = Color(0.62, 0.70, 0.85)
    env.ambient_light_energy = 0.7
    env.fog_enabled = true
    env.fog_color = Color(0.72, 0.84, 0.95)
    env.fog_depth_begin = 85.0
    env.fog_depth_end = 160.0
    var we := WorldEnvironment.new()
    we.environment = env
    add_child(we)

    var sun := DirectionalLight.new()
    sun.rotation_degrees = Vector3(-50, -30, 0)
    sun.light_energy = 1.05
    sun.light_color = Color(1.0, 0.94, 0.82)
    sun.shadow_enabled = false
    sun.directional_shadow_mode = DirectionalLight.SHADOW_ORTHOGONAL
    sun.directional_shadow_max_distance = 55.0
    sun.shadow_color = Color(0.30, 0.34, 0.48)
    sun.shadow_bias = 0.08
    sun_light = sun
    add_child(sun)


func _mat(color: Color):
    if not mat_cache.has(color):
        mat_cache[color] = FX.make_mat(color)
    return mat_cache[color]


func _build_island() -> void:
    # Água (plano grande no nível 0); a ilha fica por cima
    var water := MeshInstance.new()
    var pm := PlaneMesh.new()
    pm.size = Vector2(5000, 5000)
    water.mesh = pm
    water.translation = Vector3(0, 0.0, 0)
    var wmat := FX.make_mat(Color(0.18, 0.52, 0.78))
    water.material_override = wmat
    water.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
    add_child(water)

    var island_mat := SpatialMaterial.new()
    island_mat.vertex_color_use_as_albedo = true
    island_mat.params_cull_mode = SpatialMaterial.CULL_DISABLED
    island_mat.roughness = 1.0
    island_mat.metallic = 0.0

    var grass_mat := ShaderMaterial.new()
    grass_mat.shader = load("res://grass.shader")

    terrain_mat = _make_terrain_mat()

    island_mat_ref = island_mat
    pieces_ok = false
    var ps = load("res://pieces.gd")
    if ps != null and ps.can_instance():
        pieces_h = ps.new()
        pieces_ok = pieces_h.load_glb()

    var root = null
    if ResourceLoader.exists("res://island.glb"):
        var res = load("res://island.glb")
        if res != null and res is PackedScene:
            root = res.instance()
    if root != null:
        add_child(root)
        # textura dos prédios: vem embutida no island.glb (atlas); o material do jogo usa ela × cor do vértice
        var atlas_tex = _load_atlas_file()
        if atlas_tex == null:
            atlas_tex = _find_atlas(root)
        print("[texturas] atlas: ", atlas_tex)
        if atlas_tex != null:
            island_mat.albedo_texture = atlas_tex
        # peças: material com textura de detalhe (folha, madeira, concreto, telha, tijolo...)
        var psh = load("res://pecas.shader")
        var dtex = _load_detail_tex()
        print("[texturas] shader: ", psh, " detalhe: ", dtex)
        if psh != null and atlas_tex != null:
            var pmat := ShaderMaterial.new()
            pmat.shader = psh
            pmat.set_shader_param("atlas", atlas_tex)
            if dtex != null:
                pmat.set_shader_param("detail", dtex)
                pmat.set_shader_param("strength", 1.0)
            else:
                pmat.set_shader_param("strength", 0.0)
            island_mat_ref = pmat
        _style_island(root, island_mat, grass_mat)
        if pieces_ok:
            _add_pieces(island_mat_ref)
    else:
        # Sem o arquivo da ilha: chão plano de emergência
        var body := StaticBody.new()
        var cs := CollisionShape.new()
        var bs := BoxShape.new()
        bs.extents = Vector3(170, 0.5, 170)
        cs.shape = bs
        body.add_child(cs)
        body.translation = Vector3(0, 0.5, 0)
        add_child(body)

    # Chão novo (grama/areia/... editável) e estradas
    chao = null
    if pieces_ok and pieces_h.EMPTY_BASE:
        pieces_h.load_layout()
        chao = ChaoScript.new()
        chao.from_dict(pieces_h.extra)
        chao.build(self)
        chao.build_roads(self)
        if not editing:
            chao.build_collision(self)
            grama = GramaScript.new()
            grama.build(self, chao, pieces_h.load_layout(), pieces_h.PData)

    # Colisores de prédios, árvores, caixas... (todos num corpo só)
    var sb := StaticBody.new()
    var static_boxes: Array = MapData.BOXES
    if pieces_ok:
        static_boxes = pieces_h.free_boxes()      # as caixas dos prédios agora andam junto com cada peça
        if pieces_h.EMPTY_BASE:
            static_boxes = []                     # mapa vazio: sem troncos nem muros do mapa antigo
    if not editing:
        for b in static_boxes:
            var cs2 := CollisionShape.new()
            var bs2 := BoxShape.new()
            bs2.extents = Vector3(b[3], b[4], b[5]) * 0.5
            cs2.shape = bs2
            cs2.transform = Transform(Basis(Vector3(0, 1, 0), b[6]), Vector3(b[0], b[1], b[2]))
            sb.add_child(cs2)
    add_child(sb)
    _compute_cover(static_boxes)

    # Fundo do mar (rede de segurança) e paredes invisíveis na borda do mapa
    var edge := StaticBody.new()
    var floor_cs := CollisionShape.new()
    var floor_bs := BoxShape.new()
    floor_bs.extents = Vector3(260, 0.5, 260)
    floor_cs.shape = floor_bs
    floor_cs.translation = Vector3(0, -3.0, 0)
    edge.add_child(floor_cs)
    var h: float = MapData.HALF - 2.0
    var hz: float = h
    if chao != null:
        h = chao.half_w() - 2.0
        hz = chao.half_h() - 2.0
        floor_bs.extents = Vector3(h + 80.0, 0.5, hz + 80.0)
    for w in [Vector3(0, 10, hz), Vector3(0, 10, -hz), Vector3(h, 10, 0), Vector3(-h, 10, 0)]:
        var wc := CollisionShape.new()
        var wb := BoxShape.new()
        if abs(w.x) > 1.0:
            wb.extents = Vector3(1, 20, 600)
        else:
            wb.extents = Vector3(600, 20, 1)
        wc.shape = wb
        wc.translation = w
        edge.add_child(wc)
    add_child(edge)


# Chão de grama com textura: a textura se repete no mundo e só aparece onde a cor do vértice é verde
# (areia, estrada e áreas cinzas continuam lisas). Se a textura não carregar, devolve null e o jogo
# usa o chão antigo (só cor de vértice).
func _make_terrain_mat():
    var res = load("res://grass_ground.png")
    if res == null or not (res is Texture):
        return null
    var img: Image = res.get_data()
    if img == null:
        return null
    if img.is_compressed():
        img.decompress()
    # repetir + mipmaps + filtro + anisotrópico (evita tremer/borrar de longe e em ângulo)
    var tex := ImageTexture.new()
    tex.create_from_image(img, Texture.FLAG_MIPMAPS | Texture.FLAG_REPEAT | Texture.FLAG_FILTER | Texture.FLAG_ANISOTROPIC_FILTER)
    var sh = load("res://terrain.shader")
    if sh == null:
        return null
    var m := ShaderMaterial.new()
    m.shader = sh
    m.set_shader_param("grass_tex", tex)
    return m


func _load_atlas_file():
    var res = load("res://texturas/atlas_pecas.png")
    if res == null or not (res is Texture):
        return null
    var img: Image = res.get_data()
    if img == null:
        return null
    if img.is_compressed():
        img.decompress()
    var t := ImageTexture.new()
    t.create_from_image(img, Texture.FLAG_MIPMAPS | Texture.FLAG_FILTER)
    return t


func _load_detail_tex():
    var res = load("res://texturas/pecas_detalhe.png")
    if res == null or not (res is Texture):
        return null
    var img: Image = res.get_data()
    if img == null:
        return null
    if img.is_compressed():
        img.decompress()
    var t := ImageTexture.new()
    t.create_from_image(img, Texture.FLAG_MIPMAPS | Texture.FLAG_FILTER)
    return t


func _find_atlas(node: Node):
    if node is MeshInstance and node.mesh != null and node.mesh.get_surface_count() > 0:
        var mt = node.mesh.surface_get_material(0)
        if mt != null and mt is SpatialMaterial and mt.albedo_texture != null:
            return mt.albedo_texture
    for c in node.get_children():
        var r = _find_atlas(c)
        if r != null:
            return r
    return null


# Peças do mapa: o que não é peça (estradas, calçadas) + cada construção no lugar salvo no layout
func _add_pieces(mat: Material) -> void:
    if not pieces_h.EMPTY_BASE:
        var fx := MeshInstance.new()
        fx.mesh = pieces_h.fixed_mesh
        fx.material_override = mat
        fx.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
        add_child(fx)
    if editing:
        return      # no editor, o próprio editor monta as peças
    for it in pieces_h.load_layout():
        var inst = pieces_h.make_instance(it[0], Vector3(it[1], it[2], it[3]), it[4], mat, true)
        add_child(inst)
        piece_nodes.append(inst)


# pontos de cobertura dos bots (prédios/caixas grandes), levando em conta onde cada peça está agora
func _compute_cover(static_boxes: Array) -> void:
    cover_points.clear()
    for b in static_boxes:
        if b[4] > 2.2 and max(b[3], b[5]) > 1.5:
            cover_points.append([b[0], b[2], max(b[3], b[5]) * 0.5])
    for inst in piece_nodes:
        for b in pieces_h.boxes_of(str(inst.get_meta("src"))):
            if b[4] > 2.2 and max(b[3], b[5]) > 1.5:
                var w: Vector3 = inst.transform.xform(Vector3(b[0], b[1], b[2]))
                cover_points.append([w.x, w.z, max(b[3], b[5]) * 0.5])


func _editor_error(text: String) -> void:
    var cl := CanvasLayer.new()
    add_child(cl)
    var l := Label.new()
    l.text = text + "\n\nFeche a janela e abra o jogo de novo."
    cl.add_child(l)


func _start_editor() -> void:
    _setup_environment()
    env.fog_enabled = false
    _build_island()
    if not pieces_ok:
        _editor_error("Arquivos do editor não carregaram (pecas.glb / pecas_data.gd / pieces.gd).")
        return
    var es = load("res://mapa_editor.gd")
    if es == null or not es.can_instance():
        _editor_error("O script do editor (mapa_editor.gd) tem erro.")
        return
    var ed = es.new()
    ed.main = self
    ed.pieces = pieces_h
    ed.mat = island_mat_ref
    add_child(ed)


func _style_island(node: Node, mat: Material, gmat: Material) -> void:
    if node is MeshInstance:
        if pieces_ok and node.name.begins_with("O_"):
            node.queue_free()      # as construções agora vêm do pecas.glb (cada uma é uma peça movível)
            return
        if pieces_ok and pieces_h.EMPTY_BASE and (node.name.begins_with("G_") or node.name.begins_with("H_") or node.name.begins_with("L_")):
            node.queue_free()      # mapa vazio: sem mato nem árvores do mapa antigo
            return
        node.material_override = mat
        node.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
        if node.name.begins_with("G_"):
            node.material_override = gmat
            node.add_to_group("grass")
        elif node.name.begins_with("T_"):
            if pieces_ok and pieces_h.EMPTY_BASE:
                node.queue_free()      # o chão agora é o do editor (chao.gd)
                return
            if terrain_mat != null:
                node.material_override = terrain_mat
            node.create_trimesh_collision()
        elif node.name.begins_with("H_") or node.name.begins_with("L_"):
            var pr: PoolStringArray = node.name.split("_")
            var key := Vector2(float(pr[1]), float(pr[2]))
            var ctr := Vector2((key.x + 0.5) * MapData.CHUNK - MapData.HALF, (key.y + 0.5) * MapData.CHUNK - MapData.HALF)
            lod_nodes.append([node, node.name.begins_with("H_"), ctr])
    for c in node.get_children():
        _style_island(c, mat, gmat)


func _spawn_cars() -> void:
    for c in MapData.CARS:
        var v = VehicleScript.new()
        v.translation = Vector3(c[0], c[1], c[2])
        v.rotation.y = c[3]
        add_child(v)


func _nearest_car(maxd: float):
    var best = null
    var bd: float = maxd
    for v in get_tree().get_nodes_in_group("vehicles"):
        if v.wrecked or v.driver != null:
            continue
        var d: float = v.translation.distance_to(player.translation)
        if d < bd:
            bd = d
            best = v
    return best


# pontos (spawns/loot do mapa antigo) que caem sobre o chão novo; se faltar, sorteia pontos no chão
func _ground_points(src: Array, up: float) -> Array:
    if chao == null:
        return src.duplicate()
    var out := []
    for p in src:
        if chao.has_ground(p.x, p.z):
            out.append(Vector3(p.x, chao.GROUND_Y + up, p.z))
    var tries := 0
    while out.size() < 40 and tries < 4000:
        tries += 1
        var x: float = rng.randf_range(-chao.half_w() + 6.0, chao.half_w() - 6.0)
        var z: float = rng.randf_range(-chao.half_h() + 6.0, chao.half_h() - 6.0)
        if chao.has_ground(x, z) and chao.has_ground(x + 3, z) and chao.has_ground(x - 3, z) and chao.has_ground(x, z + 3) and chao.has_ground(x, z - 3):
            out.append(Vector3(x, chao.GROUND_Y + up, z))
    if out.empty():
        out.append(Vector3(0, chao.GROUND_Y + up, 0))
    return out


func _spawn_pickups(spawns: Array) -> void:
    var health_mat := SpatialMaterial.new()
    health_mat.albedo_color = Color(0.15, 0.9, 0.3)
    health_mat.emission_enabled = true
    health_mat.emission = Color(0.15, 0.9, 0.3)
    health_mat.emission_energy = 0.6
    var ammo_mat := SpatialMaterial.new()
    ammo_mat.albedo_color = Color(1.0, 0.85, 0.1)
    ammo_mat.emission_enabled = true
    ammo_mat.emission = Color(1.0, 0.85, 0.1)
    ammo_mat.emission_energy = 0.6
    var box := CubeMesh.new()
    box.size = Vector3(0.7, 0.7, 0.7)

    var loot: Array = _ground_points(MapData.LOOT, 0.6)
    loot.shuffle()
    for i in range(min(PICKUP_COUNT, loot.size())):
        var kind: String = "ammo"
        if i % 2 == 0:
            kind = "health"
        var p: Vector3 = loot[i]
        var mi := MeshInstance.new()
        mi.mesh = box
        if kind == "health":
            mi.material_override = health_mat
        else:
            mi.material_override = ammo_mat
        mi.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
        mi.translation = Vector3(p.x, p.y + 0.4, p.z)
        add_child(mi)
        pickups.append({"node": mi, "kind": kind})


# ---------------------------------------------------------------- som

func _setup_audio() -> void:
    sfx_bank = Sfx.build_all()
    loop_wind = AudioStreamPlayer.new()
    loop_wind.stream = sfx_bank["wind"]
    loop_wind.volume_db = -60.0
    add_child(loop_wind)
    loop_wind.play()
    loop_engine = AudioStreamPlayer.new()
    loop_engine.stream = sfx_bank["engine"]
    loop_engine.volume_db = -60.0
    add_child(loop_engine)
    loop_engine.play()


# pos == null: som "na cabeça" (2D). Com posição: som 3D que some com a distância.
func snd(sname: String, pos = null, db: float = 0.0, pitch: float = 1.0) -> void:
    if not sfx_bank.has(sname):
        return
    if pos == null:
        var p := AudioStreamPlayer.new()
        p.stream = sfx_bank[sname]
        p.volume_db = db
        p.pitch_scale = pitch
        add_child(p)
        p.play()
        p.connect("finished", p, "queue_free")
    else:
        if player != null and Vector2(pos.x - player.translation.x, pos.z - player.translation.z).length() > 95.0:
            return
        var p3 := AudioStreamPlayer3D.new()
        p3.stream = sfx_bank[sname]
        p3.unit_db = db
        p3.unit_size = 10.0
        p3.max_distance = 110.0
        p3.pitch_scale = pitch
        add_child(p3)
        p3.translation = pos
        p3.play()
        p3.connect("finished", p3, "queue_free")


func _update_loops(delta: float) -> void:
    var wind_db: float = -60.0
    var eng_db: float = -60.0
    if player.alive:
        if player.mode == "plane":
            eng_db = -8.0
            wind_db = -22.0
        elif player.mode == "fall":
            wind_db = -3.0
        elif player.mode == "chute":
            wind_db = -13.0
        else:
            wind_db = -27.0
    loop_wind.volume_db = lerp(loop_wind.volume_db, wind_db, min(4.0 * delta, 1.0))
    loop_engine.volume_db = lerp(loop_engine.volume_db, eng_db, min(4.0 * delta, 1.0))


# ---------------------------------------------------------------- avião e queda

func _make_plane() -> Spatial:
    var root := Spatial.new()
    var mat = FX.make_mat(Color(0.82, 0.84, 0.88))
    var dark = FX.make_mat(Color(0.25, 0.3, 0.45))
    var parts := [
        [Vector3(2.4, 2.2, 12.0), Vector3(0, 0, 0), mat],
        [Vector3(16.0, 0.25, 2.8), Vector3(0, -0.2, 0.8), dark],
        [Vector3(5.5, 0.25, 1.8), Vector3(0, 0.2, 5.2), dark],
        [Vector3(0.25, 2.4, 2.0), Vector3(0, 1.6, 5.2), dark],
        [Vector3(1.9, 1.0, 1.6), Vector3(0, 0.5, -6.2), dark]
    ]
    for pt in parts:
        var mi := MeshInstance.new()
        var cm := CubeMesh.new()
        cm.size = pt[0]
        mi.mesh = cm
        mi.translation = pt[1]
        mi.material_override = pt[2]
        mi.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
        root.add_child(mi)
    return root


func _start_flight() -> void:
    var ang: float = rng.randf() * TAU
    plane_dir = Vector3(cos(ang), 0.0, sin(ang))
    var side: Vector3 = Vector3(-plane_dir.z, 0.0, plane_dir.x) * rng.randf_range(-45.0, 45.0)
    var start: Vector3 = -plane_dir * 215.0 + side
    plane_end = plane_dir * 215.0 + side
    plane = _make_plane()
    plane.translation = Vector3(start.x, PLANE_Y, start.z)
    plane.rotation.y = atan2(-plane_dir.x, -plane_dir.z)
    add_child(plane)
    player.begin_flight(plane, plane_dir * PLANE_SPEED, plane.rotation.y)
    # Visão longa e sem neblina enquanto está no ar
    player.cam.far = 900.0
    player.cam.near = 0.3
    env.fog_enabled = false
    for g in get_tree().get_nodes_in_group("grass"):
        g.visible = false


# Alguém atirou: os bots por perto vão investigar (é assim que eles acabam brigando entre si)
func alert(pos: Vector3, src) -> void:
    for b in bots:
        if is_instance_valid(b) and b != src and b.alive:
            b.hear(pos)


# Bot pegou um item de cura
func take_pickup(item) -> bool:
    if not pickups.has(item):
        return false
    pickups.erase(item)
    var node = item["node"]
    snd("pickup", node.translation, -6.0)
    node.queue_free()
    return true


func _notification(what: int) -> void:
    if what == MainLoop.NOTIFICATION_WM_QUIT_REQUEST and brain != null:
        brain.save_data()


# Cada bot usa um personagem diferente (os outros 6, em ordem embaralhada por partida)
func _bot_char(i: int) -> String:
    var others: Array = []
    for k in range(CHARS.size()):
        if k != char_idx:
            others.append(k)
    return CHARS[others[(i + bot_shift) % others.size()]][1]


func _select_char(k: int) -> void:
    if k < 0 or k >= CHARS.size() or k == char_idx:
        return
    char_idx = k
    player.set_character(CHARS[k][1])
    var cf := ConfigFile.new()
    cf.set_value("game", "char", k)
    cf.save(SETTINGS_FILE)


func _on_landed() -> void:
    zone.active = true
    player.cam.near = 0.1
    env.fog_enabled = true
    fps_timer = -4.0
    set_quality(quality)


# ---------------------------------------------------------------- HUD

func _make_font(size_px: int):
    var data = load("res://font.ttf")
    if data == null:
        return null
    var f := DynamicFont.new()
    f.font_data = data
    f.size = size_px
    f.outline_size = 2
    f.outline_color = Color(0, 0, 0)
    return f


func _make_label(preset: int, size_px: int) -> Label:
    var l := Label.new()
    var f = _make_font(size_px)
    if f != null:
        l.add_font_override("font", f)
    hud.add_child(l)
    l.set_anchors_and_margins_preset(preset, Control.PRESET_MODE_MINSIZE, 16)
    if preset == Control.PRESET_BOTTOM_RIGHT or preset == Control.PRESET_TOP_RIGHT:
        l.grow_horizontal = Control.GROW_DIRECTION_BEGIN
        l.align = Label.ALIGN_RIGHT
    if preset == Control.PRESET_BOTTOM_RIGHT or preset == Control.PRESET_BOTTOM_LEFT:
        l.grow_vertical = Control.GROW_DIRECTION_BEGIN
    if preset == Control.PRESET_CENTER_TOP:
        l.grow_horizontal = Control.GROW_DIRECTION_BOTH
        l.align = Label.ALIGN_CENTER
    return l


func _make_full_label(size_px: int) -> Label:
    var l := Label.new()
    var f = _make_font(size_px)
    if f != null:
        l.add_font_override("font", f)
    hud.add_child(l)
    l.set_anchors_and_margins_preset(Control.PRESET_WIDE)
    l.align = Label.ALIGN_CENTER
    l.valign = Label.VALIGN_CENTER
    return l


func _build_hud() -> void:
    hud = CanvasLayer.new()
    add_child(hud)

    lbl_top_left = _make_label(Control.PRESET_TOP_LEFT, 20)
    lbl_top_right = _make_label(Control.PRESET_TOP_RIGHT, 20)
    lbl_fps = _make_label(Control.PRESET_CENTER_TOP, 16)
    lbl_health = _make_label(Control.PRESET_BOTTOM_LEFT, 26)
    lbl_ammo = _make_label(Control.PRESET_BOTTOM_RIGHT, 26)

    lbl_cross = _make_full_label(24)
    lbl_cross.text = "+"
    lbl_cross.visible = false

    lbl_center = _make_full_label(26)
    lbl_region = _make_label(Control.PRESET_CENTER_TOP, 22)
    lbl_region.margin_top = 40


func _update_hud(captured: bool) -> void:
    var alive_count: int = _alive_bots()
    if player.alive:
        alive_count += 1
    lbl_top_left.text = "VIVOS: %d\nABATES: %d\nIA: nível %d%%" % [alive_count, kills, int((brain.skill() - 0.3) / 0.5 * 100.0)]
    lbl_top_right.text = zone.status_text()
    var q: String = ""
    if quality == 1:
        q = "  (modo leve)"
    elif quality == 2:
        q = "  (modo muito leve)"
    lbl_fps.text = "FPS: %d%s" % [Engine.get_frames_per_second(), q]
    lbl_health.text = "VIDA: %d" % int(ceil(max(player.health, 0.0)))
    var a: String = "%s   %d / %d" % [player.wdata.get("name", "ARMA"), player.ammo, player.reserve]
    if player.reloading:
        a += "  (recarregando...)"
    if player.mode == "drive" and player.vehicle != null:
        a = "VELOCIDADE: %d km/h\nCARRO: %d%%" % [int(abs(player.vehicle.speed) * 3.6), int(player.vehicle.hp / 3.0)]
    lbl_ammo.text = a
    lbl_cross.visible = captured and not game_over
    var hint: String = ""
    if player.mode == "plane":
        hint = "\nESPAÇO: pular do avião"
    elif player.mode == "fall":
        hint = "\nESPAÇO: abrir paraquedas (abre sozinho perto do chão)  •  WASD: direcionar"
    elif player.mode == "chute":
        hint = "\nWASD: direcionar a descida"
    if player.mode == "drive":
        hint = "\nE: sair do carro  •  W/S acelerar e frear  •  A/D virar  •  Espaço: freio de mão  •  C: olhar em volta"
    elif player.mode == "ground" and player.alive and _nearest_car(4.5) != null:
        hint = "\nE: dirigir o carro"
    if player.mode != "ground" and player.mode != "drive":
        hint += "\nALTURA: %d m" % int(player.translation.y)
    lbl_region.text = _region_name(player.translation) + hint
    if not game_over:
        if captured:
            lbl_center.text = ""
        else:
            lbl_center.text = _char_menu() + "CLIQUE PARA JOGAR\n\nWASD mover  •  Mouse mirar  •  Botão esquerdo atirar\nShift correr  •  Espaço pular  •  R recarregar  •  E entrar/sair do carro  •  Esc pausar\nF11 tela cheia  •  F2 muda a qualidade\n\nCubos verdes = vida  •  Cubos amarelos = munição\nFique dentro da zona segura!"


func _char_menu() -> String:
    if started:
        return ""
    var s: String = "PERSONAGEM (teclas 1-%d):\n" % CHARS.size()
    for k in range(CHARS.size()):
        var mark: String = "   "
        if k == char_idx:
            mark = ">> "
        s += "%s%d %s    " % [mark, k + 1, CHARS[k][0]]
        if k == 3:
            s += "\n"
    return s + "\n\n"


func _region_name(p: Vector3) -> String:
    var best: String = ""
    var best_d: float = 1e9
    for r in MapData.REGIONS:
        var d: float = Vector2(p.x - r[1], p.z - r[2]).length()
        if d <= r[3] and d < best_d:
            best_d = d
            best = r[0]
    return best


func set_quality(q: int) -> void:
    quality = q
    if player.mode != "ground" and player.mode != "drive":
        return
    var cam = player.cam
    if q == 0:
        cam.far = 170.0
        env.fog_depth_begin = 85.0
        env.fog_depth_end = 160.0
        lod_radius = 62.0
    elif q == 1:
        cam.far = 90.0
        env.fog_depth_begin = 45.0
        env.fog_depth_end = 85.0
        lod_radius = 52.0
    else:
        cam.far = 65.0
        env.fog_depth_begin = 30.0
        env.fog_depth_end = 60.0
        lod_radius = 36.0
    lod_t = 0.0
    if sun_light != null:
        sun_light.shadow_enabled = (q == 0)
    for g in get_tree().get_nodes_in_group("grass"):
        g.visible = (q == 0)
    if grama != null:
        grama.enabled = q < 2
        grama.set_range(50.0 if q == 0 else 32.0)


# ---------------------------------------------------------------- lógica

func _input(event: InputEvent) -> void:
    if editing:
        return
    if event is InputEventMouseButton and event.pressed and not game_over:
        if Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
            Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
            started = true
    if event is InputEventKey and event.pressed and not event.echo:
        if event.scancode == KEY_ESCAPE:
            Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
        elif event.scancode == KEY_R and game_over:
            get_tree().paused = false
            get_tree().reload_current_scene()
        elif event.scancode == KEY_F11:
            OS.window_fullscreen = not OS.window_fullscreen
        elif not started and event.scancode >= KEY_1 and event.scancode <= KEY_9:
            _select_char(event.scancode - KEY_1)
        elif event.scancode == KEY_F2:
            set_quality((quality + 1) % 3)
        elif event.scancode == KEY_E and player.alive and not game_over:
            if player.mode == "drive":
                player.leave_vehicle()
            elif player.mode == "ground":
                var v = _nearest_car(4.5)
                if v != null:
                    player.enter_vehicle(v)


func _alive_bots() -> int:
    var n := 0
    for b in bots:
        if is_instance_valid(b) and b.alive:
            n += 1
    return n


func _update_lod(delta: float) -> void:
    lod_t -= delta
    if lod_t > 0.0:
        return
    lod_t = 0.3
    var pp := Vector2(player.translation.x, player.translation.z)
    for e in lod_nodes:
        var near: bool = pp.distance_to(e[2]) < lod_radius
        e[0].visible = (near == e[1])
    # personagens: longe não tem contorno (dobra os triângulos) nem animação (pele custa CPU)
    for b in bots:
        if not is_instance_valid(b) or b.chr == null:
            continue
        var d: float = pp.distance_to(Vector2(b.translation.x, b.translation.z))
        b.chr.set_lod(0 if d < 26.0 else (1 if d < 60.0 else 2))


func _process(delta: float) -> void:
    if grama != null and not editing and player != null and player.cam != null:
        var acts := [player]
        for b in bots:
            acts.append(b)
        grama.update(delta, player.cam.global_transform.origin, acts)
    if editing:
        return
    _update_lod(delta)
    var captured: bool = Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED
    if not game_over:
        get_tree().paused = not captured

    _update_hud(captured)
    loop_wind.stream_paused = get_tree().paused
    loop_engine.stream_paused = get_tree().paused
    if get_tree().paused:
        return

    _update_loops(delta)
    zone.mi.visible = (player.mode == "ground" or player.mode == "drive")   # no ar a parede da zona atrapalharia a vista

    # A IA observa como o jogador se move durante os tiroteios
    if player.alive and player.mode == "ground":
        var fighters: Array = []
        for b in bots:
            if is_instance_valid(b) and b.alive and b.enemy == player and b.enemy_visible:
                fighters.append(b)
        brain.observe(player, fighters, delta)

    # Avião: voa em linha reta; se o jogador não pular, é lançado no fim da rota
    if plane != null and is_instance_valid(plane):
        plane.translation += plane_dir * PLANE_SPEED * delta
        if player.mode == "plane" and (plane.translation - plane_end).dot(plane_dir) > 0.0:
            player.jump_out()
        if (plane.translation - Vector3(0, PLANE_Y, 0)).length() > 330.0:
            plane.queue_free()
            plane = null

    # Qualidade automática: se ficar abaixo de 50 fps, ativa o modo leve
    fps_timer += delta
    if fps_timer >= 3.0:
        fps_timer = 0.0
        var playing: bool = player.mode == "ground" or player.mode == "drive"
        if playing and quality == 0 and Engine.get_frames_per_second() < 50:
            set_quality(1)
        elif playing and quality == 1 and Engine.get_frames_per_second() < 30:
            set_quality(2)

    # Itens: girar e coletar
    for p in pickups.duplicate():
        var node = p["node"]
        node.rotate_y(delta * 2.0)
        if player.alive and node.translation.distance_to(player.translation + Vector3(0, 0.8, 0)) < 1.8:
            if p["kind"] == "health":
                player.heal(40.0)
            else:
                player.add_ammo(30)
            snd("pickup", null, -4.0)
            pickups.erase(p)
            node.queue_free()

    # Dano da zona
    var dps: float = zone.damage_per_second()
    if zone.shrinking and not was_shrinking:
        snd("zone", null, -4.0)
    was_shrinking = zone.shrinking
    if player.alive and (player.mode == "ground" or player.mode == "drive") and zone.is_outside(player.translation):
        player.take_damage(dps * delta, null)
    for b in bots:
        if zone.active and is_instance_valid(b) and b.alive and zone.is_outside(b.translation):
            b.take_damage(dps * delta, null)

    # Vitória
    if not game_over and player.alive and _alive_bots() == 0:
        _finish(true)


func _on_player_died() -> void:
    rank = _alive_bots() + 1
    _finish(false)


func _on_bot_died(killer) -> void:
    if killer == player:
        kills += 1


func _finish(won: bool) -> void:
    if game_over:
        return
    game_over = true
    brain.save_data()
    get_tree().paused = false
    if won:
        snd("win", null, -2.0)
    else:
        snd("lose", null, -2.0)
    Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
    if won:
        lbl_center.text = "BOOYAH!\nVocê é o último sobrevivente!\n\nAbates: %d\n\nPressione R para jogar de novo" % kills
    else:
        lbl_center.text = "VOCÊ FOI ELIMINADO\n\nPosição: #%d   •   Abates: %d\n\nPressione R para jogar de novo" % [rank, kills]
