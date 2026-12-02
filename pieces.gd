extends Reference
# Peças do mapa (prédios, muros, caixas...): carrega o pecas.glb, monta as peças e lê/salva o layout.
# Layout = lista de [id, x, y, z, giro_em_graus]. Sem arquivo de layout vale o mapa original.

const PData = preload("res://pecas_data.gd")
const OutlineLib = preload("res://outline.gd")
const LAYOUT_NAME = "mapa_layout.json"
# true = o mapa começa VAZIO (só o chão). Sem mapa_layout.json não existe nenhuma construção, árvore, estrada ou mato.
const EMPTY_BASE = true
const GROUND_Y = 0.5       # igual a Chao.GROUND_Y

var tpl := {}            # id -> Mesh
var fixed_mesh = null    # estradas, calçadas e chão que não são peças
var ok := false
var extra := {}          # chão e estradas lidos do layout (versão 2)


func load_glb() -> bool:
    ok = false
    if not ResourceLoader.exists("res://pecas.glb"):
        return false
    var res = load("res://pecas.glb")
    if res == null or not (res is PackedScene):
        return false
    var root = res.instance()
    for c in root.get_children():
        if c is MeshInstance:
            var nm: String = str(c.name)
            if nm == "FIXO":
                fixed_mesh = c.mesh
            elif PData.PIECES.has(nm):
                var pm = OutlineLib.prepare_mesh(c.mesh)      # UV2 com a normal suavizada (contorno sem buracos nos cantos)
                tpl[nm] = pm if pm != null else c.mesh
    root.free()
    ok = fixed_mesh != null and tpl.size() > 0
    return ok


# ---------------------------------------------------------------- instâncias

func make_instance(id: String, pos: Vector3, yaw_deg: float, mat, colliders: bool) -> Spatial:
    var inst := Spatial.new()
    inst.translation = pos
    inst.rotation.y = deg2rad(yaw_deg)
    inst.set_meta("src", id)
    inst.set_meta("yaw", yaw_deg)
    var mi := MeshInstance.new()
    mi.mesh = tpl[id]
    mi.material_override = mat
    mi.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_ON
    inst.add_child(mi)
    if colliders:
        var body := StaticBody.new()
        inst.add_child(body)
        for b in PData.PIECES[id]["b"]:
            var cs := CollisionShape.new()
            var bs := BoxShape.new()
            bs.extents = Vector3(b[3], b[4], b[5]) * 0.5
            cs.shape = bs
            cs.transform = Transform(Basis(Vector3(0, 1, 0), b[6]), Vector3(b[0], b[1], b[2]))
            body.add_child(cs)
    return inst


func free_boxes() -> Array:
    return PData.FREE_BOXES


func boxes_of(id: String) -> Array:
    return PData.PIECES[id]["b"]


# quanto a base da peça fica acima do chão ao ser colocada (peças em cima de telhado/laje voltam para o chão)
func place_dy(id: String) -> float:
    var d: float = PData.PIECES[id]["dy"]
    if abs(d) > 1.0:
        return 0.0
    return d


func palette_of_kind(k: int) -> Array:
    var out := []
    for id in PData.PALETTE:
        if PData.PIECES[id]["k"] == k:
            out.append(id)
    return out


# ---------------------------------------------------------------- altura do chão (mesma malha do terreno)

func terrain_h(x: float, z: float) -> float:
    if EMPTY_BASE:
        return GROUND_Y          # chão plano do mapa novo
    return old_terrain_h(x, z)


# altura do terreno da ilha antiga (usada só para converter o mapa antigo e layouts versão 1)
func old_terrain_h(x: float, z: float) -> float:
    var n: int = PData.GRID_N
    var u: float = clamp((x - PData.GRID_ORIGIN) / PData.GRID_STEP, 0.0, n - 1.0001)
    var v: float = clamp((z - PData.GRID_ORIGIN) / PData.GRID_STEP, 0.0, n - 1.0001)
    var i: int = int(u)
    var j: int = int(v)
    var fx: float = u - i
    var fz: float = v - j
    var h: Array = PData.HEIGHTS
    var h00: float = h[j * n + i]
    var h10: float = h[j * n + i + 1]
    var h01: float = h[(j + 1) * n + i]
    var h11: float = h[(j + 1) * n + i + 1]
    if fx >= fz:
        return h00 + (h10 - h00) * fx + (h11 - h10) * fz
    return h00 + (h11 - h01) * fx + (h01 - h00) * fz


# ---------------------------------------------------------------- layout (arquivo)

func default_layout() -> Array:
    var out := []
    for id in PData.PIECES.keys():
        if PData.PIECES[id]["k"] == 7:
            continue          # árvores novas não fazem parte do mapa antigo
        var p: Array = PData.PIECES[id]["p"]
        out.append([id, p[0], p[1], p[2], 0.0])
    return out


# o mapa antigo inteiro (para importar no editor como referência)
func old_layout() -> Array:
    var out := []
    for e in default_layout():
        out.append([e[0], e[1], e[2] - old_terrain_h(e[1], e[3]) + GROUND_Y, e[3], e[4]])
    return out


func parse_layout(text: String):
    var r = JSON.parse(text)
    if r.error != OK:
        return null
    var d = r.result
    if typeof(d) != TYPE_DICTIONARY or not d.has("itens"):
        return null
    var out := []
    var ver: int = int(d.get("versao", 1))
    extra = d
    for it in d["itens"]:
        if typeof(it) == TYPE_ARRAY and it.size() >= 5 and PData.PIECES.has(str(it[0])):
            var y: float = float(it[2])
            if ver < 2 and EMPTY_BASE:
                y = y - old_terrain_h(float(it[1]), float(it[3])) + GROUND_Y     # layout antigo: ajusta para o chão plano
            out.append([str(it[0]), float(it[1]), y, float(it[3]), float(it[4])])
    return out


func load_layout() -> Array:
    for path in ["user://" + LAYOUT_NAME, "res://" + LAYOUT_NAME]:
        var f := File.new()
        if f.file_exists(path) and f.open(path, File.READ) == OK:
            var t: String = f.get_as_text()
            f.close()
            var l = parse_layout(t)
            if l != null:
                return l
    if EMPTY_BASE:
        return []
    return default_layout()


func layout_text(list: Array, ex: Dictionary = {}) -> String:
    var items := []
    for it in list:
        items.append([it[0], stepify(it[1], 0.01), stepify(it[2], 0.01), stepify(it[3], 0.01), stepify(it[4], 0.1)])
    var d := {"versao": 2, "itens": items}
    for k in ex.keys():
        d[k] = ex[k]
    return JSON.print(d)


# salva em user:// e ao lado do .exe; copia para a área de transferência; devolve os caminhos salvos
func save_layout(list: Array, ex: Dictionary = {}) -> Array:
    var text: String = layout_text(list, ex)
    var saved := []
    var paths := ["user://" + LAYOUT_NAME, OS.get_executable_path().get_base_dir() + "/" + LAYOUT_NAME]
    for p in paths:
        var f := File.new()
        if f.open(p, File.WRITE) == OK:
            f.store_string(text)
            f.close()
            saved.append(ProjectSettings.globalize_path(p))
    OS.clipboard = text
    return saved
