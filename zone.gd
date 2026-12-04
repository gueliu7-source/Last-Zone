extends Spatial
# Zona segura que fecha em fases (estilo battle royale).

const WAIT_TIME := 25.0
const SHRINK_TIME := 20.0

var radii: Array = [176.0, 118.0, 74.0, 42.0, 19.0, 5.0]   # a 1ª fase cobre a ilha inteira (raio máx ~168)

var center := Vector3.ZERO
var radius: float = 176.0
var phase := 0
var timer: float = 25.0
var shrinking := false

var from_radius: float = 176.0
var to_radius: float = 176.0
var from_center := Vector3.ZERO
var to_center := Vector3.ZERO

var mi          # tornado (visual da parede da zona)
var active := false   # a zona só começa a contar depois que o jogador pousa


func _ready() -> void:
    pause_mode = Node.PAUSE_MODE_STOP
    mi = load("res://tornado.gd").new()
    add_child(mi)
    _update_visual()


func _process(delta: float) -> void:
    if not active:
        _update_visual()
        return
    if phase < radii.size() - 1:
        timer -= delta
        if not shrinking:
            if timer <= 0.0:
                shrinking = true
                timer = SHRINK_TIME
                from_radius = radius
                from_center = center
                to_radius = radii[phase + 1]
                var ang: float = randf() * TAU
                var d: float = randf() * max(0.0, from_radius - to_radius)
                to_center = from_center + Vector3(cos(ang) * d, 0.0, sin(ang) * d)
        else:
            var t: float = 1.0 - clamp(timer / SHRINK_TIME, 0.0, 1.0)
            radius = lerp(from_radius, to_radius, t)
            center = from_center.linear_interpolate(to_center, t)
            if timer <= 0.0:
                shrinking = false
                timer = WAIT_TIME
                phase += 1
    _update_visual()


func _update_visual() -> void:
    var r: float = max(radius, 0.5)
    mi.scale = Vector3(r, 1.0, r)
    mi.translation = Vector3(center.x, 0.0, center.z)


func is_outside(pos: Vector3) -> bool:
    return Vector2(pos.x - center.x, pos.z - center.z).length() > radius


func damage_per_second() -> float:
    return 1.0 + float(phase) * 1.5


func status_text() -> String:
    if not active:
        return "Zona: começa quando você pousar"
    if phase >= radii.size() - 1:
        return "ZONA FINAL!  Dano: %d/s" % int(damage_per_second())
    if shrinking:
        return "ZONA FECHANDO!  Dano: %d/s" % int(damage_per_second())
    return "Zona fecha em %ds" % int(ceil(timer))
