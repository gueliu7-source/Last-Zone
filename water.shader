shader_type spatial;
// Água do mar: ondulação animada, reflexo do céu (fresnel) e brilho do sol. `rich` liga o modo ultra
// (segunda camada de ondas + faíscas do sol).
render_mode cull_disabled, unshaded;

uniform vec3 deep = vec3(0.07, 0.34, 0.58);
uniform vec3 shallow = vec3(0.22, 0.66, 0.82);
uniform vec3 sky_col = vec3(0.62, 0.78, 0.95);
uniform vec3 light_dir = vec3(-0.321, 0.766, 0.557);
uniform vec3 fog_color = vec3(0.72, 0.84, 0.95);
uniform float fog_a = 85.0;
uniform float fog_b = 160.0;
uniform float rich = 0.0;
uniform float dark = 0.0;

varying vec3 wp;

void vertex() {
    wp = (WORLD_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec2 grad(vec2 p, float t) {
    vec2 g = vec2(0.0);
    g += vec2(cos(p.x * 0.9 + t * 1.1 + p.y * 0.3), sin(p.y * 0.8 - t * 0.9)) * 0.55;
    g += vec2(cos(p.x * 1.9 - p.y * 1.4 + t * 1.7), sin(p.y * 2.1 + p.x * 1.2 - t * 1.3)) * 0.30;
    if (rich > 0.5) {
        g += vec2(cos(p.x * 4.3 + p.y * 2.7 - t * 2.3), sin(p.y * 4.7 - p.x * 3.1 + t * 2.9)) * 0.22;
        g += vec2(cos(p.x * 9.1 + t * 3.7), sin(p.y * 8.3 - t * 3.1)) * 0.10;
    }
    return g;
}

void fragment() {
    float t = TIME;
    vec2 g = grad(wp.xz * 0.55, t);
    vec3 nw = normalize(vec3(g.x * 0.22, 1.0, g.y * 0.22));
    vec3 nv = normalize((INV_CAMERA_MATRIX * vec4(nw, 0.0)).xyz);
    vec3 v = normalize(-VERTEX);
    float fres = pow(1.0 - clamp(dot(nv, v), 0.0, 1.0), 3.0);
    float wave = 0.5 + 0.5 * (g.x + g.y) * 0.6;
    vec3 col = mix(deep, shallow, clamp(wave, 0.0, 1.0) * 0.8);
    col = mix(col, sky_col, clamp(fres * 0.85 + 0.12, 0.0, 1.0));
    vec3 lv = normalize((INV_CAMERA_MATRIX * vec4(normalize(light_dir), 0.0)).xyz);
    vec3 h = normalize(lv + v);
    float sp = pow(max(dot(nv, h), 0.0), mix(60.0, 260.0, rich));
    col += vec3(1.0, 0.95, 0.8) * sp * mix(0.35, 1.0, rich);
    col = mix(col, col * vec3(0.45, 0.5, 0.58), dark);
    float dist = length(VERTEX);
    ALBEDO = mix(col, fog_color, smoothstep(fog_a, fog_b, dist));
}
