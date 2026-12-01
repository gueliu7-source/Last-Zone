shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
// Parede do tornado: nuvem escura girando em espiral. mode 0 = parede, 1 = detritos, 2 = poeira da base.

uniform float mode = 0.0;
uniform float cells = 20.0;
uniform float speed = 0.06;
uniform float twist = 0.5;
uniform float up_speed = 0.12;
uniform float vscale = 7.0;
uniform float alpha_mul = 0.9;
uniform float flash = 0.0;
uniform float energy = 1.0;
uniform vec4 col_a : hint_color = vec4(0.035, 0.04, 0.055, 1.0);
uniform vec4 col_b : hint_color = vec4(0.30, 0.29, 0.30, 1.0);

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// ruído de valor que fecha a volta (n células em X)
float vn(vec2 p, float n) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    float x0 = mod(i.x, n);
    float x1 = mod(i.x + 1.0, n);
    float a = hash(vec2(x0, i.y));
    float b = hash(vec2(x1, i.y));
    float c = hash(vec2(x0, i.y + 1.0));
    float d = hash(vec2(x1, i.y + 1.0));
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
    float h = UV.y;
    float u = UV.x + h * twist - TIME * speed * energy;
    float v = h * vscale - TIME * up_speed;
    if (mode > 1.5) {
        v = h * 3.0 - TIME * 0.5;
    }
    vec2 p = vec2(u * cells, v);
    float n = 0.55 * vn(p, cells) + 0.30 * vn(p * 2.0 + vec2(7.0, 3.0), cells * 2.0) + 0.15 * vn(p * 4.0 + vec2(11.0, 5.0), cells * 4.0);
    vec3 col;
    float a;
    if (mode < 0.5) {
        col = mix(col_a.rgb, col_b.rgb, n * n * 1.6);
        col += vec3(0.35, 0.37, 0.45) * smoothstep(0.66, 0.85, n) * 0.30;
        a = (0.80 + n * 0.35) * alpha_mul;
        a *= 1.0 - smoothstep(0.55, 1.0, h);
        a *= smoothstep(0.0, 0.02, h);
    } else if (mode < 1.5) {
        // detritos: manchinhas escuras alongadas girando mais rápido
        vec2 q = vec2((UV.x - TIME * speed * 2.3 * energy + h * twist) * cells * 3.0, h * 38.0 - TIME * 0.9);
        float m = vn(q, cells * 3.0);
        a = smoothstep(0.80, 0.9, m) * alpha_mul * (1.0 - smoothstep(0.4, 0.9, h));
        col = mix(vec3(0.10, 0.08, 0.06), vec3(0.28, 0.22, 0.15), hash(floor(q)));
    } else {
        col = mix(vec3(0.22, 0.18, 0.13), vec3(0.40, 0.33, 0.25), n);
        a = (0.95 - h) * (0.45 + n * 0.45) * alpha_mul;
        a *= smoothstep(0.0, 0.03, h);
        a = clamp(a, 0.0, 1.0);
    }
    col += vec3(0.55, 0.62, 0.95) * flash * (0.35 + n);
    ALBEDO = col;
    ALPHA = clamp(a + flash * 0.15, 0.0, 1.0);
}
