shader_type spatial;
// Sombreado de desenho (cel shading) calculado POR PIXEL, sem depender das luzes da cena
// (assim funciona mesmo com "force_vertex_shading" ligado, que deixa o jogo leve).
render_mode unshaded;

uniform sampler2D albedo_tex : hint_albedo;
uniform vec4 tint : hint_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec3 light_dir = vec3(-0.321, 0.766, 0.557);  // direção PARA a luz (mundo); igual ao sol do main.gd
uniform float flash = 0.0;   // 1.0 = piscar branco ao levar dano
uniform float dark = 0.0;    // 1.0 = escurecido (morto)
uniform float rich = 0.0;     // ultra: luz de contorno + brilho
uniform vec3 fog_color = vec3(0.72, 0.84, 0.95);
uniform float fog_a = 1000.0;   // névoa própria (o unshaded ignora a do ambiente)
uniform float fog_b = 2000.0;

varying vec3 wn;
varying vec3 vn;
varying vec3 vcol;

void vertex() {
    wn = (WORLD_MATRIX * vec4(NORMAL, 0.0)).xyz;
    vn = (MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
    vcol = COLOR.rgb * 1.3;
}

void fragment() {
    vec3 c = texture(albedo_tex, UV).rgb * tint.rgb * vcol;
    float nl = dot(normalize(wn), normalize(light_dir));
    // 3 faixas: sombra, meio-tom, luz
    float shade = 0.58 + 0.24 * smoothstep(-0.05, 0.05, nl) + 0.18 * smoothstep(0.35, 0.45, nl);
    c *= shade;
    if (rich > 0.0) {
        vec3 nv = normalize(vn);
        float rim = pow(1.0 - clamp(nv.z, 0.0, 1.0), 2.6);
        vec3 lv = normalize((INV_CAMERA_MATRIX * vec4(normalize(light_dir), 0.0)).xyz);
        float sp = pow(max(dot(nv, normalize(lv + vec3(0.0, 0.0, 1.0))), 0.0), 28.0);
        c += rich * (rim * 0.20 * smoothstep(-0.3, 0.4, nl) * vec3(1.0, 0.93, 0.8) + step(0.55, sp) * 0.12);
    }
    c = mix(c, c * 0.45, dark);
    c = mix(c, vec3(1.0), flash);
    c = mix(c, fog_color, smoothstep(fog_a, fog_b, -VERTEX.z));
    ALBEDO = c;
}
