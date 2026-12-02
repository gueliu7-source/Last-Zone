shader_type spatial;
// Contorno preto FINO e uniforme (casco invertido): redesenha o modelo só com as faces de trás,
// empurrando cada vértice alguns PIXELS para fora na tela. Por isso a linha tem sempre a mesma espessura,
// perto ou longe (o contorno antigo engrossava com a distância).
//   use_uv2 = true  -> a direção vem da UV2 (normal suavizada: cantos de caixas não racham)
//   use_uv2 = false -> usa a normal do modelo (personagens com esqueleto, que já são lisos)
render_mode cull_front, unshaded;

uniform float px = 1.1;               // espessura em pixels da tela virtual (960 x 540)
uniform vec2 vp = vec2(960.0, 540.0);
uniform bool use_uv2 = false;
uniform float far_start = 45.0;       // a partir daqui a linha vai afinando
uniform float far_end = 180.0;
uniform float far_min = 0.6;          // espessura relativa no mais longe
uniform float on = 1.0;               // 0 = desligado (o casco sai da tela)
uniform vec4 line_color : hint_color = vec4(0.0, 0.0, 0.0, 1.0);

vec3 oct_decode(vec2 e) {
    vec2 f = e * 2.0 - 1.0;
    vec3 n = vec3(f.x, f.y, 1.0 - abs(f.x) - abs(f.y));
    float t = clamp(-n.z, 0.0, 1.0);
    n.x += (n.x >= 0.0) ? -t : t;
    n.y += (n.y >= 0.0) ? -t : t;
    return normalize(n);
}

void vertex() {
    vec3 nrm = NORMAL;
    if (use_uv2) {
        nrm = oct_decode(UV2);
    }
    vec4 pv = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
    vec4 clip = PROJECTION_MATRIX * pv;
    vec3 vn = normalize((MODELVIEW_MATRIX * vec4(nrm, 0.0)).xyz);
    vec2 d = (PROJECTION_MATRIX * vec4(vn, 0.0)).xy;
    float l = length(d);
    if (l > 0.0001) {
        d = d / l;
    } else {
        d = vec2(0.0);
    }
    float k = mix(1.0, far_min, smoothstep(far_start, far_end, length(pv.xyz)));
    clip.xy += d * (px * k * 2.0 / vp) * clip.w;
    if (on < 0.5) {
        clip = vec4(2.0, 2.0, 2.0, 1.0);
    }
    POSITION = clip;
}

void fragment() {
    ALBEDO = line_color.rgb;
}
