extends Reference
# Contorno preto FINO em tudo: personagens, armas, prédios, árvores, carros, itens...
# Estado compartilhado fica no Engine (meta), então qualquer script usa direto:
#     const OutlineLib = preload("res://outline.gd")
#     OutlineLib.apply_tree(node)        # põe contorno em todas as malhas sólidas do nó
#     OutlineLib.set_width(1.1)          # espessura em pixels (virtuais, 960x540)
#     OutlineLib.set_enabled(false)      # liga/desliga tudo de uma vez

const SHADER = preload("res://outline.shader")
const DEFAULT_PX := 1.1


static func _st() -> Dictionary:
    if Engine.has_meta("outline_state"):
        return Engine.get_meta("outline_state")
    var st := {}
    var vp := Vector2(960.0, 540.0)
    var ml = Engine.get_main_loop()
    if ml != null and ml is SceneTree:
        vp = ml.root.size
    for k in ["mesh", "skin"]:
        var m := ShaderMaterial.new()
        m.shader = SHADER
        m.set_shader_param("px", DEFAULT_PX)
        m.set_shader_param("vp", vp)
        m.set_shader_param("use_uv2", k == "mesh")
        m.set_shader_param("on", 1.0)
        st[k] = m
    st["cache"] = {}
    Engine.set_meta("outline_state", st)
    return st


# contorno para malhas estáticas (usa a UV2 com a normal suavizada)
static func mesh_mat() -> ShaderMaterial:
    return _st()["mesh"]


# contorno para personagens com esqueleto (usa a normal do modelo)
static func skin_mat() -> ShaderMaterial:
    return _st()["skin"]


static func set_width(px: float) -> void:
    var st: Dictionary = _st()
    for k in ["mesh", "skin"]:
        st[k].set_shader_param("px", px)


static func set_enabled(on: bool) -> void:
    var st: Dictionary = _st()
    for k in ["mesh", "skin"]:
        st[k].set_shader_param("on", 1.0 if on else 0.0)


# ---------------------------------------------------------------- malhas

# Devolve uma cópia da malha com a UV2 = normal SUAVIZADA (média das normais dos vértices que estão no mesmo
# ponto, codificada em 2 números). Sem isso, caixas (normais "duras") ficam com buracos nos cantos do contorno.
static func prepare_mesh(mesh):
    if mesh == null:
        return null
    var cache: Dictionary = _st()["cache"]
    var id: int = mesh.get_instance_id()
    if cache.has(id):
        return cache[id]
    var out := ArrayMesh.new()
    if mesh is ArrayMesh:
        for s in range(mesh.get_surface_count()):
            if mesh.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
                cache[id] = mesh
                return mesh
            var arrays: Array = mesh.surface_get_arrays(s)
            if arrays[Mesh.ARRAY_NORMAL] == null:
                cache[id] = null        # sem normais não dá para fazer contorno
                return null
            arrays[Mesh.ARRAY_TEX_UV2] = _smooth_uv2(arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_NORMAL])
            out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
            out.surface_set_material(s, mesh.surface_get_material(s))
    elif mesh is PrimitiveMesh:
        var a2: Array = mesh.get_mesh_arrays()
        if a2[Mesh.ARRAY_NORMAL] == null:
            cache[id] = null
            return null
        a2[Mesh.ARRAY_TEX_UV2] = _smooth_uv2(a2[Mesh.ARRAY_VERTEX], a2[Mesh.ARRAY_NORMAL])
        out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a2)
        out.surface_set_material(0, mesh.material)
    else:
        cache[id] = mesh
        return mesh
    cache[id] = out
    return out


static func _smooth_uv2(verts, norms) -> PoolVector2Array:
    var acc := {}
    var keys := []
    var n: int = verts.size()
    keys.resize(n)
    for i in range(n):
        var v: Vector3 = verts[i]
        var k: String = str(int(round(v.x * 100.0))) + "," + str(int(round(v.y * 100.0))) + "," + str(int(round(v.z * 100.0)))
        keys[i] = k
        if acc.has(k):
            acc[k] += norms[i]
        else:
            acc[k] = norms[i]
    var out := PoolVector2Array()
    out.resize(n)
    for i in range(n):
        var a: Vector3 = acc[keys[i]]
        if a.length() < 0.0001:
            a = norms[i]
        out[i] = _oct(a.normalized())
    return out


# codificação octaédrica (3D unitário -> 2 números entre 0 e 1); o shader faz o inverso
static func _oct(n: Vector3) -> Vector2:
    var l: float = abs(n.x) + abs(n.y) + abs(n.z)
    if l < 0.00001:
        return Vector2(0.5, 0.5)
    var p := Vector2(n.x / l, n.y / l)
    if n.z < 0.0:
        var sx: float = 1.0 if p.x >= 0.0 else -1.0
        var sy: float = 1.0 if p.y >= 0.0 else -1.0
        p = Vector2((1.0 - abs(p.y)) * sx, (1.0 - abs(p.x)) * sy)
    return p * 0.5 + Vector2(0.5, 0.5)


# ---------------------------------------------------------------- aplicar

# Põe contorno em todas as malhas sólidas abaixo de "node" (ignora transparentes, brilhos e quem tem esqueleto).
# Para pular um nó: node.set_meta("no_outline", true)
static func apply_tree(node: Node) -> void:
    if node is MeshInstance:
        _apply_one(node)
    for c in node.get_children():
        apply_tree(c)


static func _apply_one(mi: MeshInstance) -> void:
    if mi.mesh == null or mi.has_meta("no_outline") or mi.has_meta("outlined"):
        return
    if mi.skin != null:
        return
    var m = prepare_mesh(mi.mesh)
    if m == null or m.get_surface_count() == 0:
        return
    for s in range(m.get_surface_count()):
        if m.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
            return
    mi.mesh = m
    var mats := []
    if mi.material_override != null:
        mats.append(mi.material_override)
    else:
        for i in range(m.get_surface_count()):
            var mt = mi.get_active_material(i)
            if mt == null:
                mt = SpatialMaterial.new()
                mi.set_surface_material(i, mt)
            mats.append(mt)
    for mt in mats:
        _attach(mt)
    mi.set_meta("outlined", true)


static func _attach(mt) -> void:
    if mt == null:
        return
    if mt is SpatialMaterial:
        if mt.flags_transparent or mt.next_pass != null:
            return
    elif mt is ShaderMaterial:
        if mt.next_pass != null:
            return
        var sh = mt.shader
        if sh != null:
            var code: String = sh.code
            if code.find("ALPHA") != -1 or code.find("blend_add") != -1 or code.find("blend_mul") != -1:
                return
    else:
        return
    mt.next_pass = mesh_mat()
