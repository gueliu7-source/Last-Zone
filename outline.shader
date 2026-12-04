shader_type spatial;
// Contorno preto fino (casco invertido) com espessura constante na tela (~1 pixel):
// a largura em metros cresce com a distância, então a linha não engrossa de perto
// nem some de longe. Funciona em qualquer escala do modelo.
render_mode cull_front, unshaded;

uniform float px = 0.0022;          // metros por metro de distância (≈ 1 pixel)
uniform float wind = 0.0;
uniform float rich = 0.0;
uniform float wmin = 0.003;
uniform float wmax = 0.10;
uniform vec3 fog_color = vec3(0.72, 0.84, 0.95);
uniform float fog_a = 1000.0;
uniform float fog_b = 2000.0;
uniform vec4 line_color : hint_color = vec4(0.0, 0.0, 0.0, 1.0);

void vertex() {
    if (wind > 0.0) {
        float h = max(VERTEX.y, 0.0);
        float ph = WORLD_MATRIX[3].x * 0.37 + WORLD_MATRIX[3].z * 0.23;
        float amp = min(h * h * 0.0022, 0.30) * wind;
        VERTEX.x += sin(TIME * 1.35 + ph) * amp + sin(TIME * 0.7 + ph * 1.7) * amp * 0.5;
        VERTEX.z += cos(TIME * 1.10 + ph * 1.3) * amp * 0.7;
        VERTEX.x += sin(TIME * 5.2 + VERTEX.y * 2.1 + ph) * 0.02 * wind * min(h * 0.2, 1.0) * rich;
    }
    float dist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
    float w = clamp(dist * px, wmin, wmax);
    float sc = max(length(WORLD_MATRIX[0].xyz), 0.0001);
    VERTEX += NORMAL * (w / sc);
}

void fragment() {
    ALBEDO = mix(line_color.rgb, fog_color, smoothstep(fog_a, fog_b, -VERTEX.z));
}
