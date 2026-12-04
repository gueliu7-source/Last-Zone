shader_type canvas_item;
// Luneta estilo Free Fire: lente circular (imagem da 2ª câmera ou só vinheta) + aro escuro.

uniform vec2 vsize = vec2(960.0, 540.0);
uniform vec2 center = vec2(480.0, 270.0);
uniform float radius = 150.0;
uniform float use_tex = 1.0;
uniform float outside_a = 0.0;
uniform sampler2D lens_tex : hint_albedo;

void fragment() {
    vec2 p = UV * vsize;
    float d = length(p - center);
    float ring_w = radius * 0.17;
    vec4 col = vec4(0.0);
    if (d < radius) {
        float v = smoothstep(radius * 0.6, radius, d);
        if (use_tex > 0.5) {
            vec2 uv = (p - center) / (2.0 * radius) + 0.5;
            vec3 c = texture(lens_tex, uv).rgb;
            c *= 1.0 - v * 0.5;
            c = mix(c, c * vec3(0.92, 1.0, 1.06), 0.6);
            float glint = smoothstep(radius * 0.7, 0.0, length(p - center - vec2(-radius * 0.45, -radius * 0.5)));
            c += vec3(0.07, 0.09, 0.11) * glint;
            col = vec4(c, 1.0);
        } else {
            col = vec4(0.0, 0.0, 0.0, v * 0.3);
        }
    } else if (d < radius + ring_w) {
        float u = (d - radius) / ring_w;
        float bevel = smoothstep(0.05, 0.25, u) * (1.0 - smoothstep(0.25, 0.55, u));
        vec3 rc = mix(vec3(0.02, 0.02, 0.03), vec3(0.20, 0.21, 0.24), bevel);
        rc = mix(rc, vec3(0.04, 0.04, 0.05), smoothstep(0.65, 1.0, u));
        col = vec4(rc, 1.0);
    } else {
        col = vec4(0.0, 0.0, 0.0, outside_a);
    }
    COLOR = col;
}
