extends Node
# Contorno preto em tudo: cada MeshInstance do mundo ganha um "casco" filho
# (mesma malha, material de contorno). Os cascos só ficam ligados perto do jogador.

const SHADER = preload("res://outline.shader")
var mat: ShaderMaterial
var mat_tree: ShaderMaterial
var hulls: Array = []
var cam: Camera = null
var radius := 60.0
var t := 0.0


func _init() -> void:
    mat = ShaderMaterial.new()
    mat.shader = SHADER
    mat_tree = ShaderMaterial.new()
    mat_tree.shader = SHADER
    mat_tree.set_shader_param("wind", 1.0)


func set_wind(w: float, r: float) -> void:
    mat_tree.set_shader_param("wind", w)
    mat_tree.set_shader_param("rich", r)


func add_tree(n: Node) -> void:
    if n is MeshInstance and n.mesh != null and not n.has_meta("ol") and not n.name.begins_with("OL"):
        var h := MeshInstance.new()
        h.name = "OL"
        h.mesh = n.mesh
        h.material_override = mat_tree if _is_tree(n) else mat
        h.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
        n.set_meta("ol", true)
        n.add_child(h)
        hulls.append(h)
    for c in n.get_children():
        if c.name != "OL":
            add_tree(c)


func _process(delta: float) -> void:
    t -= delta
    if t > 0.0:
        return
    t = 0.4
    cam = get_viewport().get_camera()
    if cam == null:
        return
    var o: Vector3 = cam.global_transform.origin
    var r2: float = radius * radius
    var keep := []
    for h in hulls:
        if not is_instance_valid(h):
            continue
        keep.append(h)
        var p: Vector3 = h.get_parent().global_transform.origin
        var d := Vector2(p.x - o.x, p.z - o.z)
        h.visible = radius > 0.0 and d.length_squared() < r2
    hulls = keep


func _is_tree(n: Node) -> bool:
    var p = n.get_parent()
    return p != null and p.has_meta("tree")
