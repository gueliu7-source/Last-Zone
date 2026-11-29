shader_type spatial;
render_mode cull_disabled;
// Chão e estradas: textura repetida no mundo (sem emendas) vezes uma cor de ajuste.
uniform sampler2D tex : hint_albedo;
uniform vec4 tint : hint_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float tile_size = 4.0;
uniform bool use_uv = false;     // estradas usam o UV da malha; o chão usa coordenadas do mundo

varying vec2 wuv;

void vertex() {
    vec3 wp = (WORLD_MATRIX * vec4(VERTEX, 1.0)).xyz;
    wuv = wp.xz / tile_size;
}

void fragment() {
    vec2 uv = use_uv ? UV : wuv;
    ALBEDO = texture(tex, uv).rgb * tint.rgb;
    ROUGHNESS = 1.0;
    METALLIC = 0.0;
    SPECULAR = 0.0;
}
