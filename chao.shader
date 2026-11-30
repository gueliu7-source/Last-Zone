shader_type spatial;
render_mode cull_disabled;
// Chão e estradas: textura repetida no mundo (sem emendas) vezes uma cor de ajuste.
uniform sampler2D tex : hint_albedo;
uniform vec4 tint : hint_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float tile_size = 4.0;
uniform bool use_uv = false;     // estradas usam o UV da malha; o chão usa coordenadas do mundo

varying vec2 wuv;
varying vec2 wxz2;

float mhash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float mnoise(vec2 p) {
    vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
    return mix(mix(mhash(i), mhash(i + vec2(1.0, 0.0)), f.x), mix(mhash(i + vec2(0.0, 1.0)), mhash(i + vec2(1.0, 1.0)), f.x), f.y);
}
// variação de cor em grande escala: quebra a repetição da textura
float macro(vec2 w) { return 0.86 + 0.28 * (mnoise(w * 0.045) * 0.65 + mnoise(w * 0.17) * 0.35); }

void vertex() {
    vec3 wp = (WORLD_MATRIX * vec4(VERTEX, 1.0)).xyz;
    wuv = wp.xz / tile_size;
    wxz2 = wp.xz;
}

void fragment() {
    vec2 uv = use_uv ? UV : wuv;
    ALBEDO = texture(tex, uv).rgb * tint.rgb * (use_uv ? 1.0 : macro(wxz2));
    ROUGHNESS = 1.0;
    METALLIC = 0.0;
    SPECULAR = 0.0;
}
