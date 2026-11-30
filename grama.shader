shader_type spatial;
render_mode cull_disabled;
// Touceira de mato: balança com o vento e AMASSA onde jogador/bots pisam.
// a0..a15 = (x, z, raio, força). UV.y = altura da folha (0 na raiz, 1 na ponta).
uniform vec4 a0; uniform vec4 a1; uniform vec4 a2; uniform vec4 a3;
uniform vec4 a4; uniform vec4 a5; uniform vec4 a6; uniform vec4 a7;
uniform vec4 a8; uniform vec4 a9; uniform vec4 a10; uniform vec4 a11;
uniform vec4 a12; uniform vec4 a13; uniform vec4 a14; uniform vec4 a15;
uniform float wind = 1.0;
uniform float fade_start = 40.0;
uniform float fade_len = 12.0;

varying vec3 vcol;

void trample(vec4 a, vec2 p, inout float k, inout vec2 away) {
    if (a.w > 0.01) {
        vec2 d = p - a.xy;
        float dist = length(d);
        float kk = a.w * (1.0 - smoothstep(a.z * 0.3, a.z, dist));
        if (kk > k) {
            k = kk;
            away = d / max(dist, 0.05);
        }
    }
}

void vertex() {
    float hgt = UV.y;
    float hw = hgt * hgt;
    vec3 c0 = WORLD_MATRIX[0].xyz;
    vec3 c1 = WORLD_MATRIX[1].xyz;
    vec3 c2 = WORLD_MATRIX[2].xyz;
    float s2 = max(dot(c0, c0), 0.0001);
    vec3 origin = WORLD_MATRIX[3].xyz;
    vec3 wp = (WORLD_MATRIX * vec4(VERTEX, 1.0)).xyz;

    // vento: duas ondas que andam pelo campo
    float ph = origin.x * 0.45 + origin.z * 0.33;
    vec3 off = vec3(0.0);
    off.x += sin(TIME * 1.9 + ph) * 0.07 * wind * hw;
    off.z += cos(TIME * 1.5 + ph * 1.3) * 0.05 * wind * hw;
    off.x += sin(TIME * 4.3 + wp.z * 1.7) * 0.012 * wind * hw;

    // amassar
    float k = 0.0;
    vec2 away = vec2(0.0);
    trample(a0, wp.xz, k, away);
    trample(a1, wp.xz, k, away);
    trample(a2, wp.xz, k, away);
    trample(a3, wp.xz, k, away);
    trample(a4, wp.xz, k, away);
    trample(a5, wp.xz, k, away);
    trample(a6, wp.xz, k, away);
    trample(a7, wp.xz, k, away);
    trample(a8, wp.xz, k, away);
    trample(a9, wp.xz, k, away);
    trample(a10, wp.xz, k, away);
    trample(a11, wp.xz, k, away);
    trample(a12, wp.xz, k, away);
    trample(a13, wp.xz, k, away);
    trample(a14, wp.xz, k, away);
    trample(a15, wp.xz, k, away);
    float rel = max(wp.y - origin.y, 0.0);
    off.y -= rel * k * 0.82;                 // abaixa quase até o chão
    off.xz += away * k * (0.10 + 0.32 * hw); // e deita para fora

    // some com a distância (encolhe até sumir, sem "pipocar")
    float dcam = length(MODELVIEW_MATRIX[3].xyz);
    float fade = 1.0 - smoothstep(fade_start, fade_start + fade_len, dcam);
    vec3 loc = VERTEX * fade;
    // converte o deslocamento do mundo para o espaço local do tufo (escala uniforme)
    vec3 offl = vec3(dot(c0, off), dot(c1, off), dot(c2, off)) / s2;
    VERTEX = loc + offl * fade;
    vcol = COLOR.rgb * (1.0 - 0.35 * k);     // pisado fica um pouco mais escuro
}

void fragment() {
    ALBEDO = vcol;
    ROUGHNESS = 1.0;
    SPECULAR = 0.1;
}
