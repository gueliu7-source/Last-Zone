extends Spatial
# Cena principal: monta o mapa, spawna jogador/bots/itens e controla o HUD.
# Tudo é feito para rodar leve em PCs fracos (GLES2, sem sombras, 960x540).

const Juice = preload("res://juice.gd")
const PlayerScript = preload("res://player.gd")
const BotScript = preload("res://bot.gd")
const ZoneScript = preload("res://zone.gd")
const StormFx = preload("res://storm_fx.gd")
const ScopeUI = preload("res://scope_ui.gd")
const FX = preload("res://fx.gd")
const MapData = preload("res://map_data.gd")
const Sfx = preload("res://sfx.gd")
const BrainScript = preload("res://brain.gd")
const VehicleScript = preload("res://vehicle.gd")
const Items = preload("res://items.gd")
const NavScript = preload("res://nav.gd")
const HudUI = preload("res://hud_ui.gd")
const WeaponIcons = preload("res://weapon_icons.gd")
const MiniMap = preload("res://minimap.gd")
const Weapons = preload("res://weapons.gd")
const PData = preload("res://pecas_data.gd")
const Platform = preload("res://platform.gd")
const Wardrobe = preload("res://wardrobe.gd")
const TouchUI = preload("res://touch_ui.gd")

const PLANE_Y := 260.0
const PLANE_SPEED := 30.0

const BOT_COUNT := 31          # 31 bots + o jogador = 32 jogadores
const CHARS := [
    ["Kael", "gen://Kael"], ["Raven", "gen://Raven"], ["Rex", "gen://Rex"],
    ["Nova", "gen://Nova"], ["Blaze", "gen://Blaze"], ["Jade", "gen://Jade"],
    ["Neon", "gen://Neon"]
]
const SETTINGS_FILE := "user://settings.cfg"
const WEAPON_ITEMS := 66
const MEDKIT_ITEMS := 56
const AMMO_ITEMS := 84
const GRENADE_ITEMS := 40
const Grenade = preload("res://grenade.gd")
const SfxGren = preload("res://sfx_gren.gd")

var rng := RandomNumberGenerator.new()
var player
var zone
var storm
var scope_ui
var ambience
var env
var bots: Array = []
var fog_vis := 110.0         # além disso o personagem some (fica 100% na névoa)
var outl = null              # outline_mgr: contorno em tudo
var lod_nodes: Array = []     # [MeshInstance, é_detalhado, centro_xz] — troca detalhe por distância
var lod_t := 0.0
var pickups: Array = []
var loot_spots: Array = []     # pontos de saque (dentro/perto das construções)
var loot_done := false
var flight_t := 0.0
var item_cache := {}
var pick_near: Array = []
var pick_t := 0.0
var toast_t := 0.0
var lbl_toast = null
var ui = null
var nav = null
var nav_budget := 4
var minimap = null
var last_region := ""
var sfx_bank := {}
var brain
var char_idx := 0
var started := false
var mobile := false
var touch_paused := false
var touch_ui = null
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
var vignette: ColorRect = null
var swap_cand = null
var swap_t := 0.0
var alive_flash_t := 0.0
var frost_rect: ColorRect = null
var blind_rect: ColorRect = null
var hurt_t := 0.0
var hit_t := 0.0
var gfx := 2                # escolha do menu: 0 muito baixo · 1 baixo · 2 alto (padrão) · 3 ultra
var ultra := false
var pixel_hint_shown := false
var pixel_mode := false      # modo pixelado (opcional): desenha em 960x540 e estica, para ganhar FPS
var auto_q := true          # só o modo "alto" cai sozinho para o leve se o FPS ficar baixo
var ultra_fx = null
var water_mat = null
var water_node = null
var tree_mat = null
var quality := 0            # 0 = normal, 1 = leve (cai de 50 fps), 2 = muito leve (cai de 30 fps)
var lod_radius := 62.0
var fps_timer := -4.0

var hud
var hud_txt_t := 0.0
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


    zone = ZoneScript.new()
    add_child(zone)
    storm = StormFx.new()
    add_child(storm)

    var cf := ConfigFile.new()
    if cf.load(SETTINGS_FILE) == OK:
        char_idx = int(clamp(int(cf.get_value("game", "char", 0)), 0, CHARS.size() - 1))
        gfx = int(clamp(int(cf.get_value("game", "gfx", 2)), 0, 3))
    mobile = Platform.touch()
    pixel_mode = bool(cf.get_value("game", "pixel", false))
    if mobile and not cf.has_section_key("game", "gfx"):
        gfx = 1                      # celular: começa no gráfico leve
    _gfx_to_quality()
    player = PlayerScript.new()
    player.mobile = mobile
    player.model_path = Wardrobe.player_path(CHARS[char_idx][0])
    add_child(player)
    player.connect("died", self, "_on_player_died")
    player.connect("landed", self, "_on_landed")

    # grade de navegação dos bots (rotas A*) e sorteio das personalidades
    nav = NavScript.new()
    nav.build(chao, piece_nodes, pieces_h, chao.GROUND_Y if chao != null else 0.5)
    var personas: Array = []
    for i in range(BOT_COUNT):
        personas.append(["fugao", "louco", "cauteloso", "estrategista"][i % 4])
    personas.shuffle()

    for i in range(BOT_COUNT):
        var b = BotScript.new()
        b.translation = Vector3(0, 300, 0)
        b.target = player
        b.zone = zone
        b.char_path = _bot_char(i)
        add_child(b)
        b.connect("bot_died", self, "_on_bot_died")
        bots.append(b)
        b.give_random_grenades()
        # cada bot salta do avião num momento diferente (e longe de onde o jogador pula)
        b.set_persona(personas[i % personas.size()])
        b.start_in_plane(0.8 + (float(i) + rng.randf()) / float(BOT_COUNT) * 12.0)


    if not (pieces_ok and pieces_h.EMPTY_BASE):
        _spawn_cars()
    _apply_gfx()
    _build_hud()
    _start_flight()
    # veio do lobby (apertou INICIAR): já entra jogando, sem precisar clicar de novo
    Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
    started = true
    if mobile:
        touch_ui = TouchUI.new()
        touch_ui.main = self
        add_child(touch_ui)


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
    water_mat = ShaderMaterial.new()
    water_mat.shader = load("res://water.shader")
    water.material_override = wmat
    water.set_meta("flat_mat", wmat)
    water_node = water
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
        var is_tree: bool = pieces_h.kind_of(str(it[0])) == 7
        var inst = pieces_h.make_instance(it[0], Vector3(it[1], it[2], it[3]), it[4], _tree_material(mat) if is_tree else mat, true)
        if is_tree:
            inst.set_meta("tree", true)
        add_child(inst)
        piece_nodes.append(inst)
        _outl(inst)


func _tree_material(mat):
    if not (mat is ShaderMaterial):
        return mat
    if tree_mat == null:
        tree_mat = mat.duplicate()
        tree_mat.set_shader_param("wind", 1.0 if gfx >= 2 else 0.0)
        tree_mat.set_shader_param("rich", 1.0 if ultra else 0.0)
    return tree_mat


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


func _outl(n: Node) -> void:
    if not Platform.OUTLINES:
        return
    if outl == null:
        outl = load("res://outline_mgr.gd").new()
        add_child(outl)
        outl.set_wind(1.0 if gfx >= 2 else 0.0, 1.0 if ultra else 0.0)
    if outl.cam == null and player != null:
        outl.cam = player.cam
    outl.add_tree(n)


func _spawn_cars() -> void:
    for c in MapData.CARS:
        var v = VehicleScript.new()
        v.translation = Vector3(c[0], c[1], c[2])
        v.rotation.y = c[3]
        add_child(v)
        _outl(v)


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


func _physics_process(_delta: float) -> void:
    if not loot_done and not editing and player != null:
        loot_done = true
        _build_loot()


# Escolhe pontos de saque dentro (construções com interior) ou ao lado (construções maciças) das peças que você colocou
func _build_loot() -> void:
    var space = get_world().direct_space_state
    var spots: Array = []
    var gy: float = 0.5
    if chao != null:
        gy = chao.GROUND_Y
    for inst in piece_nodes:
        if not is_instance_valid(inst) or not inst.has_meta("src"):
            continue
        var pd = PData.PIECES.get(str(inst.get_meta("src")))
        if pd == null or int(pd["k"]) > 2:
            continue
        var mn: Array = pd["mn"]
        var sz: Array = pd["sz"]
        var yaw: float = deg2rad(float(inst.get_meta("yaw")))
        var enter: bool = pd["b"].size() >= 10
        var area: float = float(sz[0]) * float(sz[2])
        var want: int = int(clamp(1 + int(area / 55.0), 1, 4))
        for n in range(want):
            var lp := Vector3.ZERO
            if enter:
                lp = Vector3(float(mn[0]) + float(sz[0]) * rng.randf_range(0.25, 0.75), 0.0, float(mn[2]) + float(sz[2]) * rng.randf_range(0.25, 0.75))
            else:
                var t: float = rng.randf_range(0.15, 0.85)
                match rng.randi() % 4:
                    0: lp = Vector3(float(mn[0]) + float(sz[0]) * t, 0.0, float(mn[2]) - 1.5)
                    1: lp = Vector3(float(mn[0]) + float(sz[0]) * t, 0.0, float(mn[2]) + float(sz[2]) + 1.5)
                    2: lp = Vector3(float(mn[0]) - 1.5, 0.0, float(mn[2]) + float(sz[2]) * t)
                    _: lp = Vector3(float(mn[0]) + float(sz[0]) + 1.5, 0.0, float(mn[2]) + float(sz[2]) * t)
            var wp: Vector3 = inst.translation + lp.rotated(Vector3.UP, yaw)
            if chao != null and not chao.has_ground(wp.x, wp.z):
                continue
            var y0: float = inst.translation.y + 1.8 if enter else gy + 3.0
            var hit: Dictionary = space.intersect_ray(Vector3(wp.x, y0, wp.z), Vector3(wp.x, gy - 1.5, wp.z))
            if hit.empty():
                continue
            var hy: float = hit["position"].y
            if enter:
                if hy < gy - 0.5 or hy > gy + 1.0:
                    continue        # só andar térreo (os bots não sobem escadas)
            elif hy > gy + 1.2:
                continue
            var p3 := Vector3(wp.x, hy + 0.03, wp.z)
            var ok := true
            for s in spots:
                if Vector2(s.x - p3.x, s.z - p3.z).length() < 1.3:
                    ok = false
                    break
            if ok:
                spots.append(p3)
    if spots.size() < 60:
        for p in _ground_points(MapData.LOOT, 0.03):
            spots.append(p)
    spots.shuffle()
    loot_spots = spots
    _spawn_pickups(spots)


func _spawn_pickups(spots: Array) -> void:
    var total: int = WEAPON_ITEMS + MEDKIT_ITEMS + AMMO_ITEMS + GRENADE_ITEMS
    var k: float = min(1.0, float(spots.size()) / float(total))
    var nw: int = int(WEAPON_ITEMS * k)
    var nm: int = int(MEDKIT_ITEMS * k)
    var na: int = int(AMMO_ITEMS * k)
    var ng: int = int(GRENADE_ITEMS * k)
    var kinds: Array = []
    var wlist: Array = ["pistol", "rifle", "smg", "ak", "shotgun", "mpistol", "revolver", "burst", "dmr", "pistol", "rifle",
        "lmg", "deagle", "autosg", "sniper", "doublesg", "shotgun", "smg", "ak", "mpistol", "revolver", "rifle", "pistol", "burst"]
    var mlist: Array = ["knife", "machete", "bat", "axe", "katana", "hammer", "crowbar", "spear", "pan"]
    for i in range(nw):
        if i % 4 == 3:
            kinds.append(["weapon", mlist[(i / 4) % mlist.size()]])
        else:
            kinds.append(["weapon", wlist[i % wlist.size()]])
    for i in range(nm):
        kinds.append(["health", ""])
    for i in range(na):
        kinds.append(["ammo", wlist[i % wlist.size()]])
    for i in range(ng):
        kinds.append(["grenade", Grenade.TYPES[i % Grenade.TYPES.size()]])
    kinds.shuffle()
    var n_floor: int = int(kinds.size() * 0.25)
    var rest: int = kinds.size() - n_floor
    var nb: int = int(clamp(rest / 3, 1, max(1, spots.size() - n_floor)))
    var boxes: Array = []
    # caixas de saque nos pontos pré-definidos (dentro das casas / ao lado dos prédios)
    for i in range(nb):
        var p: Vector3 = spots[i]
        var b := {"kind": "box", "wid": "", "box": true, "items": [], "type": "wood", "y0": p.y, "ph": 0.0}
        boxes.append(b)
    for i in range(rest):
        var kd: Array = kinds[n_floor + i]
        var it := {"kind": kd[0], "wid": kd[1], "n": 1}
        boxes[i % nb]["items"].append(it)
    for i in range(nb):
        var b: Dictionary = boxes[i]
        var nw_: int = 0
        var nh_: int = 0
        for it in b["items"]:
            if it["kind"] == "weapon":
                nw_ += 1
            elif it["kind"] == "health":
                nh_ += 1
        b["type"] = "mil" if nw_ > 0 else ("med" if nh_ * 2 >= b["items"].size() else "wood")
        var node: Spatial = Items.make_box(b["type"], item_cache)
        node.translation = spots[i]
        node.rotation.y = float(rng.randi() % 4) * PI * 0.5
        add_child(node)
        _outl(node)
        b["node"] = node
        pickups.append(b)
    for i in range(n_floor):
        var sp: Vector3 = spots[nb + i] if nb + i < spots.size() else spots[i]
        var node2: Spatial = Items.make(kinds[i][0], kinds[i][1], item_cache)
        node2.translation = sp
        node2.rotation.y = rng.randf() * TAU
        add_child(node2)
        _outl(node2)
        pickups.append({"node": node2, "kind": kinds[i][0], "wid": kinds[i][1], "y0": sp.y, "ph": rng.randf() * TAU})


# ---------------------------------------------------------------- saque (caixas)
var icons = null
var loot_open = null          # caixa aberta pelo jogador
var box_cand = null           # caixa mais próxima (para o aviso "E")
var lbl_prompt = null
var loot_icons: Array = []
var loot_panel = null
var loot_lbl = null


func _item_name(it: Dictionary) -> String:
    var k: String = str(it["kind"])
    var w: String = str(it["wid"])
    var n: int = int(it.get("n", 1))
    var s := ""
    match k:
        "weapon":
            s = str(Weapons.get_data(w)["name"])
        "health":
            s = "KIT MÉDICO"
        "grenade":
            s = "GRANADA DE " + str(Grenade.NAMES[w])
        _:
            s = "MUNIÇÃO " + str(Weapons.get_data(w)["name"])
    return s + ("  x%d" % n if n > 1 else "")


func _loot_refresh() -> void:
    if loot_panel == null:
        return
    loot_panel.visible = loot_open != null
    if loot_open == null:
        return
    var b: Dictionary = loot_open
    var t: String = str(Items.BOX_NAMES[b["type"]]) + "\n\n"
    if b["items"].empty():
        t += "(vazio)\n"
    for i in range(min(b["items"].size(), 6)):
        t += "%d  %s\n" % [i + 1, _item_name(b["items"][i])]
    t += "\nTecla do número: pegar\nT: pegar tudo  •  E: fechar"
    loot_lbl.text = t
    var lh: float = loot_lbl.get_font("font").get_height() + loot_lbl.get_constant("line_spacing")
    var pw: float = loot_panel.rect_size.x
    for i in range(loot_icons.size()):
        var tr: TextureRect = loot_icons[i]
        var show: bool = false
        if i < b["items"].size() and icons != null:
            var it: Dictionary = b["items"][i]
            if str(it["kind"]) in ["weapon", "ammo"] and icons.tex.has(str(it["wid"])):
                tr.texture = icons.tex[str(it["wid"])]
                tr.modulate = Color(1, 1, 1, 1.0 if str(it["kind"]) == "weapon" else 0.55)
                tr.rect_position = Vector2(pw - 76.0, 14.0 + lh * float(2 + i) - 2.0)
                show = true
        tr.visible = show


func box_set_open(b: Dictionary, open: bool) -> void:
    if is_instance_valid(b["node"]):
        Items.box_set_open(b["node"], open)


func box_changed(b: Dictionary) -> void:
    if b["items"].empty():
        box_set_open(b, true)
    if loot_open == b:
        _loot_refresh()


func open_loot(b: Dictionary) -> void:
    loot_open = b
    box_set_open(b, true)
    snd("pickup", b["node"].translation, -8.0)
    _loot_refresh()


func close_loot() -> void:
    if loot_open != null and not loot_open["items"].empty():
        box_set_open(loot_open, false)
    loot_open = null
    _loot_refresh()


func loot_take(i: int) -> void:
    var b = loot_open
    if b == null or i < 0 or i >= b["items"].size():
        return
    var it: Dictionary = b["items"][i]
    var wi: String = str(it["wid"])
    if str(it["kind"]) == "weapon" and not player.owned.has(wi) and player.free_wslot() < 0:
        var held: String = player.wid if player.armed else str(player.wslots[0])
        player.swap_weapon(held, wi)
        it["wid"] = held                 # a arma antiga fica na caixa
        snd("pickup", null, -4.0)
        _toast("TROCOU: %s" % str(Weapons.get_data(wi)["name"]))
        _loot_refresh()
        return
    if _player_collect(it):
        b["items"].remove(i)
        snd("pickup", null, -4.0)
    box_changed(b)
    _loot_refresh()


func loot_take_all() -> void:
    var b = loot_open
    if b == null:
        return
    for i in range(b["items"].size() - 1, -1, -1):
        loot_take(i)


func _update_box_prompt() -> void:
    box_cand = null
    if player.alive and player.mode == "ground" and not game_over:
        var bd: float = 2.4
        for p in pick_near:
            if p.has("box"):
                var d: float = Vector2(p["node"].translation.x - player.translation.x, p["node"].translation.z - player.translation.z).length()
                if d < bd and abs(p["node"].translation.y - player.translation.y) < 2.2:
                    bd = d
                    box_cand = p
    if loot_open != null and (box_cand != loot_open or not player.alive or player.mode != "ground"):
        close_loot()
    if lbl_prompt != null:
        lbl_prompt.visible = box_cand != null and loot_open == null
        if lbl_prompt.visible:
            lbl_prompt.text = "E — SAQUEAR %s" % str(Items.BOX_NAMES[box_cand["type"]])


# onde um bot vai pousar: um ponto de saque perto de onde ele saltou
func pick_landing(from: Vector3) -> Vector3:
    if loot_spots.empty():
        return Vector3(rng.randf_range(-60, 60), 0.5, rng.randf_range(-60, 60))
    var best: Array = []
    for s in loot_spots:
        var d: float = Vector2(s.x - from.x, s.z - from.z).length()
        if d < 130.0:
            best.append(s)
    if best.empty():
        var bd := 1e9
        var bs: Vector3 = loot_spots[0]
        for s in loot_spots:
            var d2: float = Vector2(s.x - from.x, s.z - from.z).length()
            if d2 < bd:
                bd = d2
                bs = s
        return bs
    return best[rng.randi() % best.size()]


func lightning_strike(pt: Vector3, by) -> void:
    var r: float = 4.5
    # raio em zigue-zague (caixas finas emissivas)
    var mat := SpatialMaterial.new()
    mat.flags_unshaded = true
    mat.albedo_color = Color(0.85, 0.92, 1.0)
    mat.emission_enabled = true
    mat.emission = Color(0.6, 0.8, 1.0)
    mat.emission_energy = 3.0
    var root := Spatial.new()
    add_child(root)
    var top: Vector3 = pt + Vector3(rand_range(-6, 6), 60, rand_range(-6, 6))
    var prev: Vector3 = top
    var n := 9
    for i in range(1, n + 1):
        var q: Vector3 = top.linear_interpolate(pt, float(i) / n)
        if i < n:
            q += Vector3(rand_range(-3, 3), 0, rand_range(-3, 3))
        var seg := MeshInstance.new()
        var bm := CubeMesh.new()
        var seg_len: float = prev.distance_to(q)
        bm.size = Vector3(0.28, 0.28, seg_len)
        seg.mesh = bm
        seg.material_override = mat
        seg.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
        root.add_child(seg)
        seg.translation = (prev + q) * 0.5
        seg.look_at(q, Vector3.UP if abs((q - prev).normalized().y) < 0.99 else Vector3.RIGHT)
        prev = q
    var lt := OmniLight.new()
    lt.light_color = Color(0.7, 0.85, 1.0)
    lt.light_energy = 6.0
    lt.omni_range = 30.0
    lt.shadow_enabled = false
    root.add_child(lt)
    lt.translation = pt + Vector3(0, 3, 0)
    var tw := Tween.new()
    root.add_child(tw)
    tw.interpolate_property(lt, "light_energy", 6.0, 0.0, 0.35)
    tw.interpolate_property(mat, "albedo_color:a", 1.0, 1.0, 0.3)
    tw.start()
    var tm := Timer.new()
    tm.one_shot = true
    tm.wait_time = 0.3
    root.add_child(tm)
    tm.connect("timeout", root, "queue_free")
    tm.start()
    Juice.dust(self, pt + Vector3(0, 0.3, 0), 14, 1.6, Color(0.8, 0.85, 1.0, 0.6))
    Juice.impact(self, pt, Vector3.UP)
    snd("thunder", pt, 6.0)
    alert(pt, by)
    for b in bots:
        if is_instance_valid(b) and b.alive and b != by:
            var dist: float = b.translation.distance_to(pt)
            if dist < r:
                b.apply_status("stun", 2.5)
                b.take_damage(55.0 * (1.0 - 0.6 * dist / r), by)
    if player != null and player.alive and player != by and player.translation.distance_to(pt) < r:
        player.take_damage(35.0, null)
    var pd: float = player.translation.distance_to(pt)
    if pd < 25.0:
        player.cam_kick += 0.05 * (1.0 - pd / 25.0)


func _toast(text: String) -> void:
    if lbl_toast != null:
        lbl_toast.text = text
        toast_t = 2.0


# Soltar um item no chão (do inventário)
func try_swap() -> void:
    var p = swap_cand
    if p == null or not pickups.has(p) or not is_instance_valid(p["node"]):
        return
    if p["node"].translation.distance_to(player.translation) > 2.2:
        return
    var held: String = player.wid if player.armed else str(player.wslots[0])
    var nid: String = str(p["wid"])
    var node = p["node"]
    pickups.erase(p)
    pick_near.erase(p)
    node.queue_free()
    swap_cand = null
    player.swap_weapon(held, nid)
    snd("pickup", null, -4.0)
    _toast("TROCOU: %s" % str(Weapons.get_data(nid)["name"]))


func drop_item(kind: String, wid_: String, n: int, pos: Vector3) -> void:
    var node: Spatial = Items.make(kind, wid_, item_cache)
    var fwd: Vector3 = -player.global_transform.basis.z
    var p: Vector3 = pos + fwd * 1.3
    if chao != null and not chao.has_ground(p.x, p.z):
        p = pos
    node.translation = p
    add_child(node)
    _outl(node)
    pickups.append({"node": node, "kind": kind, "wid": wid_, "y0": p.y, "ph": rng.randf() * TAU, "n": n, "block": OS.get_ticks_msec() + 2500})
    pick_t = 0.0
    _toast("ITEM SOLTO")


# Jogador pega o item? (retorna true se coletou tudo)
func _player_collect(p: Dictionary) -> bool:
    var wi: String = str(p["wid"])
    match str(p["kind"]):
        "weapon":
            if not player.owned.has(wi) and player.free_wslot() < 0:
                swap_cand = p
                swap_t = 0.3
                if toast_t <= 0.0:
                    var held: String = player.wid if player.armed else str(player.wslots[0])
                    _toast("ESPAÇOS CHEIOS — F: trocar %s por %s" % [str(Weapons.get_data(held)["name"]), str(Weapons.get_data(wi)["name"])])
                return false
            player.give_weapon(wi)
            _toast("PEGOU: %s" % str(Weapons.get_data(wi)["name"]))
            return true
        "grenade":
            if player.gren_add(wi):
                _toast("PEGOU: GRANADA DE %s  (Q troca • segure G e solte)" % str(Grenade.NAMES[wi]))
                return true
            if toast_t <= 0.0:
                _toast("JÁ TEM %d GRANADAS DE %s" % [Grenade.MAX_CARRY, str(Grenade.NAMES[wi])])
            return false
        _:
            var want: int = int(p.get("n", 1))
            var got: int = player.slot_add(str(p["kind"]), wi, want)
            if got <= 0:
                if toast_t <= 0.0:
                    _toast("INVENTÁRIO CHEIO — solte um item (7/8/9)")
                return false
            p["n"] = want - got
            _toast("GUARDOU: " + ("KIT MÉDICO" if p["kind"] == "health" else "MUNIÇÃO " + str(Weapons.get_data(wi)["name"])))
            return int(p["n"]) <= 0


# ---------------------------------------------------------------- som

# tipo de chão sob um ponto: grama, areia, terra, pedra, calcada, concreto, asfalto, agua ou madeira (andares de cima)
func surface_at(p: Vector3) -> String:
    if p.y > 1.6:
        return "madeira"
    if chao == null:
        return "grama"
    var s: String = chao.surface_at(p.x, p.z)
    if s == "vazio":
        return "agua"
    return s


func _setup_audio() -> void:
    sfx_bank = Sfx.build_all()
    SfxGren.build(sfx_bank)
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
    # sons novos (passos, tiros por arma, ambiente) são gerados em segundo plano; até lá valem os antigos
    for id in Weapons.LIST:
        if bool(Weapons.get_data(id).get("melee", false)):
            continue
        var sn: String = str(Weapons.get_data(id)["shot"])
        if not sfx_bank.has(sn):
            sfx_bank[sn] = sfx_bank["shot_" + Weapons.cls_of(id)]
    ambience = load("res://ambience.gd").new()
    add_child(ambience)
    ambience.setup(self)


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
            wind_db = -27.0 + storm.k * 14.0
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
    if item.has("virt"):                    # bot saqueando uma caixa
        var bx: Dictionary = item["src_box"]
        bx["items"].erase(item["ref"])
        snd("pickup", bx["node"].translation, -6.0)
        box_changed(bx)
        return true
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
    var nm: String = CHARS[others[(i + bot_shift) % others.size()]][0]
    var rng := RandomNumberGenerator.new()
    rng.randomize()
    return Wardrobe.random_path(nm, rng)       # cada bot com roupa sorteada


func _select_char(k: int) -> void:
    if k < 0 or k >= CHARS.size() or k == char_idx:
        return
    char_idx = k
    player.set_character(Wardrobe.player_path(CHARS[k][0]))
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

    lbl_health.visible = false      # a barra de vida desenhada substitui o texto
    icons = WeaponIcons.new()
    add_child(icons)
    icons.build()
    ui = HudUI.new()
    ui.main = self
    ui.font = _make_font(20)
    ui.font_s = _make_font(15)
    hud.add_child(ui)
    minimap = MiniMap.new()
    minimap.main = self
    hud.add_child(minimap)
    minimap.build_map(chao, piece_nodes, PData)

    lbl_cross = _make_full_label(24)
    lbl_cross.text = "+"
    lbl_cross.visible = false
    scope_ui = ScopeUI.new()
    add_child(scope_ui)
    scope_ui.setup(self)

    vignette = ColorRect.new()
    vignette.set_anchors_and_margins_preset(Control.PRESET_WIDE)
    vignette.color = Color(0.8, 0.0, 0.0, 0.0)
    vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
    hud.add_child(vignette)
    hud.move_child(vignette, 0)
    frost_rect = ColorRect.new()
    frost_rect.set_anchors_and_margins_preset(Control.PRESET_WIDE)
    frost_rect.color = Color(0.55, 0.85, 1.0, 0.0)
    frost_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
    hud.add_child(frost_rect)
    blind_rect = ColorRect.new()
    blind_rect.set_anchors_and_margins_preset(Control.PRESET_WIDE)
    blind_rect.color = Color(1.0, 1.0, 1.0, 0.0)
    blind_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
    hud.add_child(blind_rect)

    lbl_center = _make_full_label(26)
    lbl_toast = _make_label(Control.PRESET_CENTER_TOP, 24)
    lbl_toast.margin_top = 300
    lbl_toast.visible = false
    lbl_prompt = _make_label(Control.PRESET_CENTER_TOP, 26)
    lbl_prompt.margin_top = 380
    lbl_prompt.visible = false
    loot_panel = ColorRect.new()
    loot_panel.color = Color(0.0, 0.0, 0.0, 0.62)
    loot_panel.anchor_left = 0.03
    loot_panel.anchor_right = 0.52
    loot_panel.anchor_top = 0.18
    loot_panel.anchor_bottom = 0.62
    loot_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    loot_panel.visible = false
    hud.add_child(loot_panel)
    loot_lbl = Label.new()
    var lf = _make_font(22)
    if lf != null:
        loot_lbl.add_font_override("font", lf)
    loot_panel.add_child(loot_lbl)
    loot_lbl.set_anchors_and_margins_preset(Control.PRESET_WIDE, Control.PRESET_MODE_MINSIZE, 14)
    for i in range(6):
        var tr := TextureRect.new()
        tr.expand = true
        tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
        tr.rect_size = Vector2(62, 31)
        tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
        tr.visible = false
        loot_panel.add_child(tr)
        loot_icons.append(tr)
    lbl_region = _make_label(Control.PRESET_CENTER_TOP, 22)
    lbl_region.margin_top = 40


func player_hurt(amount: float) -> void:
    hurt_t = clamp(hurt_t + 0.5 + amount * 0.02, 0.0, 1.0)


func hit_confirm() -> void:
    hit_t = 1.0


func _animate_hud(delta: float) -> void:
    hurt_t = max(hurt_t - delta * 2.2, 0.0)
    hit_t = max(hit_t - delta * 5.0, 0.0)
    if vignette != null:
        var low: float = 0.0
        if player.alive and player.health < 35.0:
            low = (1.0 - player.health / 35.0) * (0.10 + 0.07 * sin(OS.get_ticks_msec() * 0.008))
        vignette.color.a = clamp(hurt_t * 0.35 + low, 0.0, 0.55)
    if blind_rect != null:
        blind_rect.color.a = clamp(player.blind_t / 1.6, 0.0, 1.0) if player.alive else 0.0
    if frost_rect != null:
        frost_rect.color.a = clamp(player.slow_t, 0.0, 1.0) * 0.22 if player.alive else 0.0
    if lbl_cross != null:
        lbl_cross.rect_pivot_offset = lbl_cross.rect_size * 0.5
        var s: float = 1.0 + hit_t * 0.9
        lbl_cross.rect_scale = Vector2(s, s)
        lbl_cross.modulate = Color(1, 1, 1, 1).linear_interpolate(Color(1.0, 0.25, 0.2, 1), hit_t)


func _update_hud(captured: bool) -> void:
    _animate_hud(get_process_delta_time())
    # os textos mudam devagar: atualiza ~7x por segundo em vez de todo quadro
    hud_txt_t -= get_process_delta_time()
    if hud_txt_t > 0.0:
        lbl_cross.visible = captured and not game_over
        return
    hud_txt_t = 0.14
    var alive_count: int = _alive_bots()
    if player.alive:
        alive_count += 1
    alive_flash_t = max(alive_flash_t - 0.14, 0.0)
    lbl_top_left.visible = alive_flash_t > 0.0
    lbl_top_left.modulate.a = clamp(alive_flash_t / 1.2, 0.0, 1.0)
    lbl_top_left.text = "VIVOS: %d" % alive_count
    lbl_top_right.text = zone.status_text()
    var q: String = ""
    if ultra:
        q = "  (ULTRA)"
    elif quality == 1:
        q = "  (modo leve)"
    elif quality == 2:
        q = "  (modo muito leve)"
    lbl_fps.text = "FPS: %d%s" % [Engine.get_frames_per_second(), q]
    lbl_health.text = "VIDA: %d" % int(ceil(max(player.health, 0.0)))
    var a: String = "SEM ARMA\nprocure nas construções"
    if player.armed:
        a = "%s   %d / %d" % [player.wdata.get("name", "ARMA"), player.ammo, player.reserve]
        if bool(player.wdata.get("melee", false)):
            a = str(player.wdata.get("name", "ARMA"))
    if player.reloading:
        a += "  (recarregando...)"
    if player.mode == "drive" and player.vehicle != null:
        a = "VELOCIDADE: %d km/h\nCARRO: %d%%" % [int(abs(player.vehicle.speed) * 3.6), int(player.vehicle.hp / 3.0)]
    if player.alive and player.mode == "ground" and player.gren_total() > 0:
        a += "\nGRANADA: %s x%d  [Q] [G]" % [Grenade.NAMES[player.gren_sel], int(player.gren[player.gren_sel])]
    lbl_ammo.visible = false
    lbl_cross.visible = captured and not game_over
    var hint: String = ""
    if player.mode == "plane":
        hint = "\nToque em PULAR para sair do avião" if mobile else "\nESPAÇO: pular do avião"
    elif player.mode == "fall":
        hint = "\nToque em PULAR: abre o paraquedas (abre sozinho perto do chão)" if mobile else "\nESPAÇO: abrir paraquedas (abre sozinho perto do chão)  •  WASD: direcionar"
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
            lbl_center.text = "" if mobile else _char_menu() + "CLIQUE PARA JOGAR\n\nWASD mover  •  Mouse mirar  •  Botão esquerdo atirar\nShift correr  •  Espaço pular  •  R recarregar\nE entrar/sair do carro  •  Esc pausar\nF11 tela cheia  •  F2 muda a qualidade\n\nVocê começa SEM ARMA: procure nas casas e construções\nKit branco = vida  •  Caixa colorida = munição\nFacho azul = arma\n1/2/3 espaços de arma (só cabem 3; F troca quando cheio)\nBotão direito: mirar  •  Roda do mouse troca\n4/5/6 usa item  •  7/8/9 solta item\nMunição só funciona se você carregar a arma dela!\nQ troca granada  •  V raio (carrega na tempestade)  •  segure G para mirar e soltar\nFique dentro da zona segura!"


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


func _outl_r(r: float) -> void:
    if outl != null:
        outl.radius = r
        outl.t = 0.0


func _gfx_to_quality() -> void:
    ultra = (gfx == 3)
    auto_q = (gfx == 2)
    quality = [2, 1, 0, 0][gfx]


func set_pixel(on: bool, toast: bool = true) -> void:
    pixel_mode = on
    var cf := ConfigFile.new()
    cf.load(SETTINGS_FILE)
    cf.set_value("game", "pixel", on)
    cf.save(SETTINGS_FILE)
    _apply_gfx()
    if toast:
        _toast("MODO PIXELADO: " + ("LIGADO (mais FPS)" if on else "DESLIGADO"))


func set_gfx(g: int, toast: bool = true) -> void:
    gfx = g % 4
    _gfx_to_quality()
    var cf := ConfigFile.new()
    cf.load(SETTINGS_FILE)
    cf.set_value("game", "gfx", gfx)
    cf.save(SETTINGS_FILE)
    fps_timer = -4.0
    set_quality(quality)
    if toast:
        _toast("GRÁFICOS: " + ["MUITO BAIXO", "BAIXO", "ALTO", "ULTRA"][gfx])


func set_quality(q: int) -> void:
    quality = q
    if q != 0:
        ultra = false
    _apply_gfx()
    if player.mode != "ground" and player.mode != "drive":
        return
    var cam = player.cam
    if q == 0 and ultra:
        cam.far = 420.0
        env.fog_depth_begin = 150.0
        env.fog_depth_end = 340.0
        fog_vis = 330.0
        lod_radius = 160.0
        _outl_r(130.0)
    elif q == 0:
        cam.far = 140.0
        env.fog_depth_begin = 55.0
        env.fog_depth_end = 125.0
        fog_vis = 118.0
        lod_radius = 62.0
        _outl_r(60.0)
    elif q == 1:
        cam.far = 95.0
        env.fog_depth_begin = 36.0
        env.fog_depth_end = 82.0
        fog_vis = 78.0
        lod_radius = 52.0
        _outl_r(38.0)
    else:
        cam.far = 66.0
        env.fog_depth_begin = 24.0
        env.fog_depth_end = 56.0
        fog_vis = 54.0
        lod_radius = 36.0
        _outl_r(0.0)
    lod_t = 0.0
    for g in get_tree().get_nodes_in_group("grass"):
        g.visible = (q == 0)
    if grama != null:
        grama.enabled = q < 2
        grama.set_range(110.0 if ultra else (50.0 if q == 0 else 32.0))


# Tudo que muda entre muito baixo / baixo / alto / ultra além de distância e sombra
func _apply_gfx() -> void:
    var vp := get_viewport()
    # resolução: ultra renderiza o 3D na resolução real da janela (nítido) + MSAA; os outros usam 960x540 esticado
    var tree := get_tree()
    var native: bool = not pixel_mode
    if native:
        tree.set_screen_stretch(SceneTree.STRETCH_MODE_2D, SceneTree.STRETCH_ASPECT_KEEP, Vector2(960, 540))
        vp.msaa = Viewport.MSAA_DISABLED
        vp.fxaa = true      # antisserrilhado (MSAA dá tela magenta em alguns drivers, FXAA funciona em todos)
    else:
        tree.set_screen_stretch(SceneTree.STRETCH_MODE_VIEWPORT, SceneTree.STRETCH_ASPECT_KEEP, Vector2(960, 540))
        vp.msaa = Viewport.MSAA_DISABLED
        vp.fxaa = false
    # sombras
    if sun_light != null:
        sun_light.shadow_enabled = (quality == 0)
        if ultra:
            sun_light.directional_shadow_mode = DirectionalLight.SHADOW_PARALLEL_4_SPLITS
            sun_light.directional_shadow_max_distance = 170.0
            sun_light.shadow_bias = 0.05
            sun_light.directional_shadow_blend_splits = true
        else:
            sun_light.directional_shadow_mode = DirectionalLight.SHADOW_ORTHOGONAL
            sun_light.directional_shadow_max_distance = 55.0
            sun_light.shadow_bias = 0.08
    # ambiente: bloom, tom de cinema e cor mais viva
    if env != null:
        env.glow_enabled = ultra
        if ultra:
            env.glow_intensity = 0.55
            env.glow_strength = 0.95
            env.glow_bloom = 0.0
            env.glow_hdr_threshold = 0.92
            env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
            env.set("glow_levels/2", true)
            env.set("glow_levels/3", true)
            env.set("glow_levels/5", true)
        env.adjustment_enabled = ultra
        if ultra:
            env.adjustment_brightness = 1.0
            env.adjustment_contrast = 1.12
            env.adjustment_saturation = 1.22
        env.fog_sun_amount = 0.35 if ultra else 0.0
        env.fog_sun_color = Color(1.0, 0.9, 0.7)
        env.fog_depth_curve = 1.5 if ultra else 1.0
    # céu: nuvens, pássaros e partículas
    if ultra and ultra_fx == null:
        ultra_fx = load("res://ultra_fx.gd").new()
        add_child(ultra_fx)
    if ultra_fx != null:
        ultra_fx.set_on(ultra)
    # texturas do chão com camadas extras
    if chao != null:
        for cm in chao.mats:
            cm.set_shader_param("rich", 1.0 if ultra else 0.0)
    if tree_mat != null:
        tree_mat.set_shader_param("wind", 1.0 if gfx >= 2 else 0.0)
        tree_mat.set_shader_param("rich", 1.0 if ultra else 0.0)
    if outl != null:
        outl.set_wind(1.0 if gfx >= 2 else 0.0, 1.0 if ultra else 0.0)
    # água animada (alto/ultra) ou plano simples (leve)
    if water_node != null:
        water_node.material_override = water_mat if gfx >= 2 else water_node.get_meta("flat_mat")
    if water_mat != null:
        water_mat.set_shader_param("rich", 1.0 if ultra else 0.0)


# ---------------------------------------------------------------- lógica

func _input(event: InputEvent) -> void:
    if editing:
        return
    if event is InputEventMouseButton and event.pressed and not game_over:
        if Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED and not mobile:
            Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
            started = true
    if event is InputEventKey and event.pressed and not event.echo:
        if event.scancode == KEY_ESCAPE:
            if mobile:
                touch_paused = not touch_paused
            else:
                Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
        elif event.scancode == KEY_L and game_over:
            get_tree().paused = false
            get_tree().change_scene("res://menu.tscn")
        elif event.scancode == KEY_R and game_over:
            get_tree().paused = false
            get_tree().reload_current_scene()
        elif event.scancode == KEY_F11:
            OS.window_fullscreen = not OS.window_fullscreen
        elif not started and event.scancode >= KEY_1 and event.scancode <= KEY_9:
            _select_char(event.scancode - KEY_1)
        elif event.scancode == KEY_F2:
            set_gfx(gfx + 1)
        elif event.scancode == KEY_F3:
            set_pixel(not pixel_mode)
        elif loot_open != null and (event.scancode == KEY_E or event.scancode == KEY_F or event.scancode == KEY_T or (event.scancode >= KEY_1 and event.scancode <= KEY_6)):
            if event.scancode == KEY_T:
                loot_take_all()
            elif event.scancode == KEY_E or event.scancode == KEY_F:
                close_loot()
            else:
                loot_take(event.scancode - KEY_1)
        elif event.scancode == KEY_E and player.alive and not game_over:
            if player.mode == "drive":
                player.leave_vehicle()
            elif player.mode == "ground":
                if box_cand != null:
                    open_loot(box_cand)
                else:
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
    if water_mat != null and env != null:
        var fc := Vector3(env.fog_color.r, env.fog_color.g, env.fog_color.b)
        water_mat.set_shader_param("fog_color", fc)
        water_mat.set_shader_param("fog_a", env.fog_depth_begin)
        water_mat.set_shader_param("fog_b", env.fog_depth_end)
        water_mat.set_shader_param("dark", storm.k * 0.8 if storm != null else 0.0)
    if player != null and player.chr != null:
        player.chr.set_rich(1.0 if ultra else 0.0)
    var pp := Vector2(player.translation.x, player.translation.z)
    for e in lod_nodes:
        var near: bool = pp.distance_to(e[2]) < lod_radius
        e[0].visible = (near == e[1])
    # personagens: longe não tem contorno (dobra os triângulos) nem animação (pele custa CPU)
    for b in bots:
        if not is_instance_valid(b) or b.chr == null:
            continue
        var d: float = pp.distance_to(Vector2(b.translation.x, b.translation.z))
        b.chr.set_fog(env.fog_color, env.fog_depth_begin, env.fog_depth_end)
        b.chr.set_rich(1.0 if ultra else 0.0)
        var pz: float = d
        b.chr.visible = pz < fog_vis
        var l0: float = 42.0 if ultra else 24.0 if quality == 0 else (18.0 if quality == 1 else 12.0)
        b.chr.set_lod(0 if d < l0 else (1 if d < l0 * 2.0 else 2))


func _process(delta: float) -> void:
    if grama != null and not editing and player != null and player.cam != null:
        var acts := [player]
        var cp3: Vector3 = player.cam.global_transform.origin
        for b in bots:
            if is_instance_valid(b) and b.phase == "ground" and b.translation.distance_squared_to(cp3) < 2500.0:
                acts.append(b)
        grama.update(delta, player.cam.global_transform.origin, acts)
    if editing:
        return
    _update_lod(delta)
    var captured: bool = (not touch_paused) if mobile else (Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED)
    if not game_over:
        get_tree().paused = not captured

    _update_hud(captured)
    loop_wind.stream_paused = get_tree().paused
    loop_engine.stream_paused = get_tree().paused
    if get_tree().paused:
        return

    _update_loops(delta)
    zone.mi.visible = (player.mode == "ground" or player.mode == "drive")   # no ar a parede da zona atrapalharia a vista
    storm.update(delta, player, zone, env, sun_light, funcref(self, "snd"))
    if ultra_fx != null and player.cam != null:
        ultra_fx.update(delta, player.cam, storm.k, player.cam.far)

    nav_budget = 4
    # A IA observa como o jogador se move durante os tiroteios
    if player.alive and player.mode == "ground":
        brain.record(player, delta)
        var fighters: Array = []
        for b in bots:
            if is_instance_valid(b) and b.alive and b.enemy == player and b.enemy_visible:
                fighters.append(b)
        brain.observe(player, fighters, delta)

    # Avião: voa em linha reta; se o jogador não pular, é lançado no fim da rota
    if plane != null and is_instance_valid(plane):
        flight_t += delta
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
        if playing and auto_q and quality == 0 and Engine.get_frames_per_second() < 50:
            set_quality(1)
        elif playing and auto_q and quality == 1 and Engine.get_frames_per_second() < 30:
            set_quality(2)
        elif playing and quality == 2 and not pixel_mode and not pixel_hint_shown and Engine.get_frames_per_second() < 28:
            pixel_hint_shown = true
            _toast("FPS baixo? Aperte F3 para o MODO PIXELADO (mais FPS)")

    # Itens: só os que estão perto giram e podem ser pegos; os longe ficam escondidos
    pick_t -= delta
    if pick_t <= 0.0:
        pick_t = 0.25
        pick_near.clear()
        var pp3: Vector3 = player.translation
        var vr: float = 125.0 if ultra else (70.0 if quality == 0 else 45.0)
        for p in pickups:
            var pn = p["node"]
            var dd: float = Vector2(pn.translation.x - pp3.x, pn.translation.z - pp3.z).length()
            pn.visible = dd < vr
            if dd < 28.0:
                pick_near.append(p)
    swap_t -= delta
    if swap_t <= 0.0:
        swap_cand = null
    var bt: float = OS.get_ticks_msec() * 0.001
    for p in pick_near.duplicate():
        var node = p["node"]
        if not pickups.has(p) or not is_instance_valid(node):
            pick_near.erase(p)
            continue
        if p.has("box"):
            continue
        node.rotate_y(delta * 1.4)
        node.translation.y = float(p["y0"]) + 0.03 + sin(bt * 2.6 + float(p["ph"])) * 0.03
        if int(p.get("block", 0)) > OS.get_ticks_msec():
            continue
        if player.alive and player.mode == "ground" and node.translation.distance_to(player.translation) < 1.7:
            if _player_collect(p):
                snd("pickup", null, -4.0)
                pickups.erase(p)
                pick_near.erase(p)
                node.queue_free()
    toast_t -= delta
    if lbl_toast != null:
        lbl_toast.visible = toast_t > 0.0
    _update_box_prompt()

    # Dano da zona
    var dps: float = zone.damage_per_second()
    if zone.shrinking and not was_shrinking:
        snd("zone", null, -4.0)
    was_shrinking = zone.shrinking
    if player.alive and (player.mode == "ground" or player.mode == "drive") and zone.is_outside(player.translation):
        player.take_damage(dps * delta, null)
        var was_ready: bool = player.charge >= player.BOLT_COST
        player.charge = min(player.CHARGE_MAX, player.charge + 12.0 * delta)
        if not was_ready and player.charge >= player.BOLT_COST:
            _toast("RAIO PRONTO - aperte V")
    for b in bots:
        if zone.active and is_instance_valid(b) and b.alive and b.phase == "ground" and zone.is_outside(b.translation):
            b.take_damage(dps * delta, null)

    # Vitória
    if not game_over and player.alive and _alive_bots() == 0:
        _finish(true)


func _on_player_died() -> void:
    rank = _alive_bots() + 1
    _finish(false)


func _on_bot_died(killer) -> void:
    alive_flash_t = 4.5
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
        lbl_center.text = "BOOYAH!\nVocê é o último sobrevivente!\n\nAbates: %d\n\n%s" % [kills, "Toque: esquerda jogar de novo  •  direita lobby" if mobile else "Pressione R para jogar de novo  •  L para voltar ao lobby"]
    else:
        lbl_center.text = "VOCÊ FOI ELIMINADO\n\nPosição: #%d   •   Abates: %d\n\n%s" % [rank, kills, "Toque: esquerda jogar de novo  •  direita lobby" if mobile else "Pressione R para jogar de novo  •  L para voltar ao lobby"]
