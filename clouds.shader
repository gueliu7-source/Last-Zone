shader_type spatial;
// Nuvens no céu (cúpula em volta da câmera) — modo ultra. Andam devagar e escurecem na tempestade.
render_mode unshaded, cull_front, depth_draw_never, blend_mix;

uniform float storm = 0.0;
uniform vec3 sun_dir = vec3(-0.321, 0.766, 0.557);
varying vec3 dir;

float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) {
    vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
    return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) {
    float a = 0.5; float s = 0.0;
    for (int i = 0; i < 4; i++) { s += vn(p) * a; p = p * 2.03 + vec2(1.7, 9.2); a *= 0.5; }
    return s;
}

void vertex() {
    dir = VERTEX;
}

void fragment() {
    vec3 d = normalize(dir);
    float up = d.y;
    vec2 p = d.xz / (up + 0.22) * 1.25 + vec2(TIME * 0.010, TIME * 0.004);
    float n = fbm(p);
    float cov = smoothstep(0.50 - 0.16 * storm, 0.80 - 0.10 * storm, n);
    cov *= smoothstep(0.03, 0.22, up);
    float n2 = fbm(p + normalize(sun_dir.xz + vec2(0.001)) * 0.12);
    float lit = clamp(0.5 + (n - n2) * 5.0, 0.0, 1.0);
    vec3 col = mix(vec3(0.60, 0.65, 0.74), vec3(1.0, 0.99, 0.96), lit);
    col = mix(col, vec3(0.20, 0.22, 0.26), storm * 0.85);
    ALBEDO = col;
    ALPHA = cov * 0.92;
}
