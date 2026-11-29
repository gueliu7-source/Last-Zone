shader_type spatial;
render_mode cull_disabled;
// Chão da ilha: usa a cor do vértice (areia, estrada, cinza...) e, onde o vértice é verde,
// troca por uma textura de grama que se repete no mundo (coordenadas de mundo, sem emendas entre os pedaços).
// A iluminação continua sendo a do jogo (mesmo brilho de antes).
uniform sampler2D grass_tex : hint_albedo;
uniform float tile_size = 8.0;    // metros que a textura cobre antes de repetir (menor = grama mais fina)
uniform float brightness = 1.0;   // 1.0 = original; suba (1.15) para clarear a grama

varying vec3 vcol;
varying vec2 wuv;

void vertex() {
    vcol = COLOR.rgb;
    vec3 wp = (WORLD_MATRIX * vec4(VERTEX, 1.0)).xyz;
    wuv = wp.xz / tile_size;
}

void fragment() {
    // quanto o vértice é "verde": 1 = grama, 0 = areia/estrada/cinza/fundo do mar
    float gr = clamp((vcol.g - max(vcol.r, vcol.b)) * 6.0, 0.0, 1.0);

    vec3 t = texture(grass_tex, wuv).rgb;

    // variação de brilho em escala grande (quebra o aspecto de repetição)
    float big = texture(grass_tex, wuv * 0.11 + vec2(0.37, 0.61)).g;
    float var_big = clamp(1.0 + (big - 0.42) * 0.6, 0.85, 1.15);

    // manchas mais escuras/claras pintadas nos vértices (ex.: floresta) continuam aparecendo
    float lum = dot(vcol, vec3(0.30, 0.59, 0.11));
    float vk = clamp(lum / 0.45, 0.65, 1.3);

    vec3 grass = t * vk * var_big * brightness;
    ALBEDO = mix(vcol, grass, gr);
    ROUGHNESS = 1.0;
    METALLIC = 0.0;
    SPECULAR = 0.0;
}
