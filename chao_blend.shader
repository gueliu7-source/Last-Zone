shader_type spatial;
render_mode cull_disabled;
// Mistura suave entre duas texturas do chão. COLOR.r = quanto é da textura 2 (0..1).
// Um ruído irregular quebra a linha reta, então a divisa fica natural em vez de quadriculada.
uniform sampler2D tex1 : hint_albedo;
uniform sampler2D tex2 : hint_albedo;
uniform float tile1 = 4.0;
uniform float tile2 = 4.0;
uniform float soft = 0.36;

varying float u;
varying vec2 wxz;

void vertex() {
    u = COLOR.r;
    vec3 wp = (WORLD_MATRIX * vec4(VERTEX, 1.0)).xyz;
    wxz = wp.xz;
}

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    float a = hash(i);
    float b = hash(i + vec2(1.0, 0.0));
    float c = hash(i + vec2(0.0, 1.0));
    float d = hash(i + vec2(1.0, 1.0));
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}


float mhash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float mnoise(vec2 p) {
    vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
    return mix(mix(mhash(i), mhash(i + vec2(1.0, 0.0)), f.x), mix(mhash(i + vec2(0.0, 1.0)), mhash(i + vec2(1.0, 1.0)), f.x), f.y);
}
// variação de cor em grande escala: quebra a repetição da textura
float macro(vec2 w) { return 0.86 + 0.28 * (mnoise(w * 0.045) * 0.65 + mnoise(w * 0.17) * 0.35); }

void fragment() {
    float n = vnoise(wxz * 0.35) * 0.5 + vnoise(wxz * 1.1) * 0.3 + vnoise(wxz * 3.7) * 0.2;
    float t = smoothstep(0.5 - soft, 0.5 + soft, u + (n - 0.5) * 0.8);
    vec3 c1 = texture(tex1, wxz / tile1).rgb;
    vec3 c2 = texture(tex2, wxz / tile2).rgb;
    // faixa de desgaste na emenda (terra/sombra leve), deixa a ligação entre os dois chãos mais natural
    float band = 1.0 - 4.0 * t * (1.0 - t);
    ALBEDO = mix(c1, c2, t) * (1.0 - 0.12 * band) * macro(wxz);
    ROUGHNESS = 1.0;
    METALLIC = 0.0;
    SPECULAR = 0.0;
}
