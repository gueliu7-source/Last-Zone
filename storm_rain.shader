shader_type canvas_item;
// Efeito de tela de tempestade: chuva, gotas na lente, poeira ao vento, escurecimento e relâmpago.

uniform float k = 0.0;
uniform float flash = 0.0;
uniform float wind = 0.35;

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vn(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
    vec2 uv = UV;
    float asp = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
    float rain = 0.0;
    for (int i = 0; i < 3; i++) {
        float fi = float(i);
        float cols = 55.0 + fi * 40.0;
        vec2 p = vec2(uv.x * asp + uv.y * wind * (0.7 + fi * 0.15), uv.y);
        float cx = floor(p.x * cols);
        float hh = hash(vec2(cx, fi * 3.7));
        float y = fract(p.y * (2.2 + fi * 0.9) + TIME * (1.7 + fi * 0.8 + hh * 0.9) + hh * 9.0);
        float tail = pow(1.0 - y, 9.0) * smoothstep(0.0, 0.03, y);
        float w = smoothstep(0.16, 0.0, abs(fract(p.x * cols) - 0.5));
        rain += tail * w * step(0.35, hh) * (0.55 - fi * 0.14);
    }
    // gotas na lente (aparecem e somem)
    float drops = 0.0;
    vec2 g = vec2(uv.x * asp * 9.0, uv.y * 9.0);
    vec2 gi = floor(g);
    vec2 gf = fract(g) - 0.5;
    float hr = hash(gi);
    float life = fract(TIME * 0.12 + hr * 3.0);
    vec2 off = vec2(hash(gi + 3.1), hash(gi + 7.7)) - 0.5;
    float r = length(gf - off * 0.5);
    float sz = 0.07 + hr * 0.05;
    drops = smoothstep(sz, sz * 0.4, r) * step(0.45, hr) * smoothstep(0.0, 0.1, life) * (1.0 - smoothstep(0.7, 1.0, life));
    // poeira/folhas ao vento (faixas horizontais)
    float wis = vn(vec2(uv.x * 2.5 * asp - TIME * 2.2, uv.y * 14.0 + TIME * 0.3));
    wis = smoothstep(0.62, 0.9, wis) * vn(vec2(uv.x * 7.0 - TIME * 3.0, uv.y * 40.0));
    // vinheta escura
    float vig = smoothstep(0.30, 1.05, length((uv - 0.5) * vec2(1.25, 1.0)) * 1.35);
    vec3 col = vec3(0.16, 0.19, 0.24);
    col = mix(col, vec3(0.80, 0.86, 0.96), clamp(rain * 1.4, 0.0, 1.0));
    col = mix(col, vec3(0.72, 0.60, 0.42), wis * 0.7);
    col = mix(col, vec3(0.65, 0.75, 0.9), drops * 0.6);
    col += vec3(0.7, 0.75, 1.0) * flash;
    float a = k * 0.16 + vig * k * 0.5 + rain * k * 0.55 + wis * k * 0.38 + drops * k * 0.30 + flash * 0.55;
    COLOR = vec4(col, clamp(a, 0.0, 0.92));
}
