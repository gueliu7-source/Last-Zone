shader_type spatial;
render_mode cull_disabled;
// Peças do mapa: atlas (janelas, portas...) x cor do vértice. Onde a peça NÃO tem textura no atlas
// (faces "brancas": paredes lisas, telhados, troncos, folhas, metal...), entra uma textura de detalhe
// escolhida pela COR do vértice (folha, madeira, concreto, reboco, telha, tijolo, chapa, cascalho, metal).
// Vale para qualquer peça nova que você criar.
uniform sampler2D atlas : hint_albedo;
uniform sampler2D detail : hint_albedo;
uniform float strength = 1.0;
uniform float wind = 0.0;      // 1.0 = árvore balançando ao vento (só nas peças de natureza)
uniform float rich = 0.0;

varying vec3 lpos;
varying vec3 lnrm;
varying float wy;

void vertex() {
    if (wind > 0.0) {
        float h = max(VERTEX.y, 0.0);
        float ph = WORLD_MATRIX[3].x * 0.37 + WORLD_MATRIX[3].z * 0.23;
        float amp = min(h * h * 0.0022, 0.30) * wind;
        VERTEX.x += sin(TIME * 1.35 + ph) * amp + sin(TIME * 0.7 + ph * 1.7) * amp * 0.5;
        VERTEX.z += cos(TIME * 1.10 + ph * 1.3) * amp * 0.7;
        VERTEX.x += sin(TIME * 5.2 + VERTEX.y * 2.1 + ph) * 0.02 * wind * min(h * 0.2, 1.0) * rich;
    }
    lpos = VERTEX;
    lnrm = NORMAL;
    wy = (WORLD_MATRIX * vec4(VERTEX, 1.0)).y;
}

// 0 folha 1 madeira 2 concreto 3 reboco 4 telha 5 tijolo 6 chapa 7 cascalho 8 metal
float classify(vec3 c) {
    float mx = max(c.r, max(c.g, c.b));
    float mn = min(c.r, min(c.g, c.b));
    float sat = (mx - mn) / max(mx, 0.001);
    if (c.g > c.r * 1.08 && c.g > c.b * 1.08) return 0.0;
    if (c.r > 0.6 && c.g > 0.45 && c.b < 0.3) return 8.0;
    if (c.b > c.r * 1.15 && c.b > c.g * 1.05) return 8.0;
    if (sat < 0.2) {
        if (mx > 0.62) return 3.0;
        if (mx > 0.36) return 2.0;
        return 7.0;
    }
    if (sat > 0.5 && mx >= 0.5 && c.r > 0.5 && c.g < 0.55 * c.r) return 4.0;
    if (sat > 0.4 && mx < 0.6) {
        if (c.g - c.b > 0.07) return 1.0;
        return 5.0;
    }
    return 3.0;
}

float tile_m(float k) {
    // metros que cada textura cobre antes de repetir
    if (k < 0.5) return 1.6;
    if (k < 1.5) return 1.5;
    if (k < 2.5) return 3.0;
    if (k < 3.5) return 2.5;
    if (k < 4.5) return 1.2;
    if (k < 5.5) return 1.2;
    if (k < 6.5) return 1.5;
    if (k < 7.5) return 1.0;
    return 2.0;
}

void fragment() {
    vec4 a = texture(atlas, UV);
    vec3 vc = COLOR.rgb;
    vec3 col = a.rgb * vc;
    if (UV.x < 0.249 && UV.y < 0.249) {
        float k = floor(classify(vc) + 0.5);
        vec3 n = abs(lnrm);
        vec2 p;
        if (n.y >= n.x && n.y >= n.z) {
            p = lpos.xz;
        } else if (n.x >= n.z) {
            p = vec2(lpos.z, -lpos.y);
        } else {
            p = vec2(lpos.x, -lpos.y);
        }
        p = p / tile_m(k);
        vec2 f = fract(p);
        float cx = mod(k, 4.0);
        float cy = floor(k / 4.0);
        vec2 uvd = (vec2(cx, cy) + 0.01 + f * 0.98) * 0.25;
        // nível de mipmap pela distância (evita tremer de longe e emenda entre as repetições)
        float dist = length(VERTEX);
        float lod = clamp(log2(max(dist, 1.0) / (tile_m(k) * 2.6)), 0.0, 6.0);
        vec3 d = textureLod(detail, uvd, lod).rgb;
        float st = strength;
        if (k < 0.5) st *= 0.8;
        else if (k > 1.5 && k < 2.5) st *= 0.45;     // concreto: mais suave
        else if (k > 2.5 && k < 3.5) st *= 0.35;     // reboco: bem suave
        else if (k > 6.5 && k < 7.5) st *= 0.6;      // cascalho
        col *= mix(vec3(1.0), d * 2.0, clamp(st, 0.0, 1.0));
    }
    col *= mix(0.68, 1.0, smoothstep(0.5, 2.2, wy));   // escurece o pé das construções (oclusão falsa)
    ALBEDO = col;
    ROUGHNESS = 1.0;
    METALLIC = 0.0;
    SPECULAR = 0.25;
    // GHOST: ALPHA = 0.6;
}
