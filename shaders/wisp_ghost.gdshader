shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;
global uniform float attack_alpha; // opacidade dos golpes (Configurações)

// Fogo-fátuo: fantasma de fogo azul-violeta num quad. Cabeça redonda, corpo que afina numa cauda
// ondulando para baixo, línguas de chama subindo da cabeça e dois olhos escuros.
// UV: (0,5; 0,4) é o centro da cabeça. `kick` 0..1 = disparo (olhos e boca acendem).
// Pixel art (plano 2026-12-10-fogo-pixel-art): sprite na grade de arte do mundo, 5 tons de fogo-fátuo duros, poses;
// olhos de 1×2 pixels de arte, a cauda se desfaz em pixels soltos, o halo frio virou grãos.

#include "res://shaders/fire_pixel.gdshaderinc"

uniform float fade = 1.0;
uniform float kick = 0.0;
uniform float seed = 0.0;
uniform vec2 look = vec2(1.0, 0.0);

void vertex() {
	fp_world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 uv = fp_snap(UV);
	vec2 cell = fp_cell();
	vec2 pp = vec2(abs(dFdx(UV.x)), abs(dFdy(UV.y))) / max(abs(dFdx(fp_world.x)), 0.0001) * 2.0 * FP_PX; // 1 pixel de arte em p (quad sem giro)
	vec2 p = (uv - vec2(0.5, 0.42)) * vec2(2.0, 2.0);
	float now = fp_time(TIME) + seed * 11.0;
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
	float a = clamp(body * 1.3, 0.0, 1.0) * fade;
	vec4 c = fp_fire(temp, a, cell, true);
	// olhos: 1 × 2 pixels de arte escuros que olham para o alvo; acendem no disparo. Piscam (1 × 1).
	vec2 eye_off = floor(look * 0.05 / pp.x + 0.5) * pp.x;
	float blink = step(0.06, fract(now * 0.23 + seed));
	vec2 e1 = p - vec2(-0.13, -0.02) - eye_off;
	vec2 e2 = p - vec2(0.13, -0.02) - eye_off;
	vec2 eh = vec2(1.0, blink > 0.5 ? 1.5 : 0.75) * pp;
	bool eyes = (abs(e1.x) < eh.x && abs(e1.y) < eh.y) || (abs(e2.x) < eh.x && abs(e2.y) < eh.y);
	if (eyes && body > 0.3) {
		c = kick > 0.3 ? vec4(FW_PALE, 1.0) : vec4(0.03, 0.0, 0.1, 1.0);
	}
	// boca no disparo
	vec2 m = p - vec2(0.0, 0.14) - eye_off;
	if (kick > 0.3 && abs(m.x) < pp.x * 1.1 && abs(m.y) < pp.y * 0.6) {
		c = vec4(FW_PALE, 1.0);
	}
	// halo frio: grãos
	if (c.a == 0.0) {
		float halo = exp(-length(p) * 2.6) * 0.35 * (1.0 + kick) * step(length(uv - 0.5) * 2.0, 0.85) * fade;
		c = fp_glints(halo, seed * 31.0, now, true);
	}
	COLOR = c;
	COLOR *= attack_alpha;
}
