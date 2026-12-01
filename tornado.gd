extends Spatial
# Visual da zona: um tornado gigante girando em volta da área segura (parede de nuvem + detritos + poeira).
# A parede tem raio 1 e é escalada pelo raio da zona (ver zone.gd).

var mats: Array = []
var debris_mi
var flash := 0.0
var energy := 1.0


func _ready() -> void:
    var shader = load("res://tornado.shader")
    # parede principal: alta e levemente aberta no topo (formato de funil invertido)
    _layer(_tube(320.0, 10, 0.45), shader, {"mode": 0.0, "cells": 20.0, "speed": 0.05, "twist": 0.45, "up_speed": 0.10,
        "vscale": 6.0, "alpha_mul": 0.92})
    # detritos voando: só aparece quando o jogador está perto
    debris_mi = _layer(_tube(120.0, 6, 0.12), shader, {"mode": 1.0, "cells": 20.0, "speed": 0.05, "twist": 0.45,
        "alpha_mul": 0.9})
    debris_mi.scale = Vector3(1.012, 1.0, 1.012)
    # poeira na base
    _layer(_tube(34.0, 4, 0.0), shader, {"mode": 2.0, "cells": 20.0, "speed": 0.11, "twist": 0.2, "alpha_mul": 0.9})


func _layer(mesh: ArrayMesh, shader: Shader, params: Dictionary) -> MeshInstance:
    var m := ShaderMaterial.new()
    m.shader = shader
    for k in params:
        m.set_shader_param(k, params[k])
    mats.append(m)
    var mi := MeshInstance.new()
    mi.mesh = mesh
    mi.material_override = m
    mi.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
    add_child(mi)
    return mi


# tubo aberto com raio 1 (a base) e abertura crescente com a altura
func _tube(h: float, rings: int, flare: float) -> ArrayMesh:
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var n: int = 48
    for j in range(rings):
        var y0: float = h * float(j) / float(rings)
        var y1: float = h * float(j + 1) / float(rings)
        var r0: float = 1.0 + flare * pow(float(j) / float(rings), 1.6)
        var r1: float = 1.0 + flare * pow(float(j + 1) / float(rings), 1.6)
        var v0: float = float(j) / float(rings)
        var v1: float = float(j + 1) / float(rings)
        for i in range(n):
            var u0: float = float(i) / float(n)
            var u1: float = float(i + 1) / float(n)
            var a0: float = TAU * u0
            var a1: float = TAU * u1
            var p00 := Vector3(cos(a0) * r0, y0, sin(a0) * r0)
            var p10 := Vector3(cos(a1) * r0, y0, sin(a1) * r0)
            var p01 := Vector3(cos(a0) * r1, y1, sin(a0) * r1)
            var p11 := Vector3(cos(a1) * r1, y1, sin(a1) * r1)
            for q in [[p00, u0, v0], [p10, u1, v0], [p11, u1, v1], [p00, u0, v0], [p11, u1, v1], [p01, u0, v1]]:
                st.add_uv(Vector2(q[1], q[2]))
                st.add_vertex(q[0])
    return st.commit()


func set_state(flash_v: float, energy_v: float, near_player: bool) -> void:
    flash = flash_v
    energy = energy_v
    debris_mi.visible = near_player
    for m in mats:
        m.set_shader_param("flash", flash_v)
        m.set_shader_param("energy", energy_v)
