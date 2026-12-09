shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;

// Fogo-fátuo: fantasma de fogo azul-violeta num quad. Cabeça redonda, corpo que afina numa cauda
// ondulando para baixo, línguas de chama subindo da cabeça e dois olhos escuros.
// UV: (0,5; 0,4) é o centro da cabeça. `kick` 0..1 = disparo (olhos e boca acendem).

#include "res://shaders/fire_common.gdshaderinc"

uniform float fade = 1.0;
uniform float kick = 0.0;
uniform float seed = 0.0;
uniform vec2 look = vec2(1.0, 0.0);

void fragment() {
	vec2 p = (UV - vec2(0.5, 0.42)) * vec2(2.0, 2.0);
	float now = TIME + seed * 11.0;
	// línguas que sobem (amostra mais baixo onde o ruído é alto)
	float lift = fire_fbm(vec2(p.x * 3.2, p.y * 2.2 + now * 2.8) + seed);
	vec2 s = p + vec2(0.0, lift * 0.5 * smoothstep(0.3, -0.5, p.y));
	// cabeça
	float head = length(s * vec2(1.0, 1.05)) / 0.36;
	// corpo/cauda: afina para baixo e ondula
	float below = clamp((s.y) / 0.85, 0.0, 1.0);
	float sway = sin(s.y * 7.0 - now * 6.0) * 0.08 * below;
	float width = 0.34 * (1.0 - pow(below, 0.8) * 0.9);
	float tail = s.y > 0.0 ? abs(s.x - sway) / max(width, 0.01) : 99.0;
	tail = s.y > 0.85 ? 99.0 : tail;
	float d = min(head, tail);
	float fine = fire_noise(vec2(p.x * 9.0, p.y * 7.0 + now * 6.0) + seed * 3.0);
	float body = 1.0 - smoothstep(0.55 + (fine - 0.5) * 0.3, 1.0 + (fine - 0.5) * 0.3, d);
	float temp = body * (0.92 - d * 0.55 - below * 0.55 - lift * 0.3 + (fine - 0.5) * 0.35);
	float a = clamp(body * 1.3, 0.0, 1.0) * 0.92;
	vec4 c = wisp_out(temp, a, 0.35);
	// olhos: buracos escuros que olham para o alvo; acendem no disparo
	vec2 eye_off = look * 0.05;
	vec2 e1 = p - vec2(-0.13, -0.02) - eye_off;
	vec2 e2 = p - vec2(0.13, -0.02) - eye_off;
	float blink = step(0.06, fract(now * 0.23 + seed));
	float eyes = max(1.0 - smoothstep(0.045, 0.075, length(e1 * vec2(1.0, mix(8.0, 0.75, blink)))),
			1.0 - smoothstep(0.045, 0.075, length(e2 * vec2(1.0, mix(8.0, 0.75, blink)))));
	c.rgb = mix(c.rgb, vec3(0.03, 0.0, 0.1) * c.a, eyes * (1.0 - kick));
	c.rgb += vec3(0.8, 1.0, 1.0) * eyes * kick;
	// boca no disparo
	float mouth = 1.0 - smoothstep(0.03, 0.08, length((p - vec2(0.0, 0.14) - eye_off) * vec2(1.0, 1.4)));
	c.rgb = mix(c.rgb, vec3(0.9, 1.0, 1.0), mouth * kick);
	// halo frio
	float halo = exp(-length(p) * 2.6) * 0.35 * (1.0 - smoothstep(0.8, 1.0, length(UV - 0.5) * 2.0));
	c.rgb += vec3(0.35, 0.45, 1.0) * halo * (1.0 + kick);
	COLOR = c * fade;
}
