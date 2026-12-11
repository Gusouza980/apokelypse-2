shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;
global uniform float attack_alpha; // opacidade dos golpes (Configurações)

// Rocha de lava em lote (FireFx), girada na direção da queda. A rocha fica em UV (0,7; 0,5) e o
// rastro de fogo vai para trás. INSTANCE_CUSTOM: x = progresso, y = seed.
// Pixel art (plano 2026-12-10-fogo-pixel-art): rocha de 3 tons com contorno escuro de 1 pixel de arte, luz de cima, e
// rachaduras de 1 pixel em brasa que giram em poses; cauda de fogo em 5 tons que se desfaz em pixels; halo = grãos.

#include "res://shaders/fire_pixel.gdshaderinc"

varying vec4 fx;

const vec3 R_OUT = vec3(0.10, 0.04, 0.03);
const vec3 R_DARK = vec3(0.20, 0.10, 0.07);
const vec3 R_MID = vec3(0.33, 0.18, 0.11);
const vec3 R_LIT = vec3(0.48, 0.29, 0.18);

void vertex() {
	fx = INSTANCE_CUSTOM;
	fp_world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 uv = fp_snap(UV);
	vec2 cell = fp_cell();
	float rp = length(dFdx(UV)) / max(length(dFdx(fp_world)), 0.0001) * 2.0 * FP_PX; // 1 pixel de arte em p
	float u = fx.x;
	float seed = fx.y;
	float now = fp_time(TIME);
	vec2 p = (uv - vec2(0.7, 0.5)) * 2.0;
	float rr = 0.26;
	// rocha: contorno irregular, 3 tons com luz de cima, rachaduras em brasa girando em poses
	float ang = atan(p.y, p.x);
	float lump = rr * (0.85 + 0.3 * fire_noise(vec2(ang * 1.5 + seed * 10.0, seed)));
	float d = length(p);
	vec4 c = vec4(0.0);
	if (d < lump) {
		float spin = floor(now * 8.0) * 0.7 + seed * 6.0;
		vec2 rp2 = mat2(vec2(cos(spin), sin(spin)), vec2(-sin(spin), cos(spin))) * p;
		float crack_v = abs(fire_noise(rp2 * 9.0 + seed * 3.0) - 0.5);
		// luz: o lado de cima do mundo (o quad gira; a luz não)
		vec3 col = d > lump - rp ? R_OUT : (fire_hash(cell) > 0.5 ? R_MID : R_DARK);
		if (d < lump - rp * 2.0 && p.y < -lump * 0.25) {
			col = R_LIT;
		}
		if (crack_v < 0.06 && d < lump - rp) {
			col = u > 0.5 ? FP_YEL : FP_ORG;
		}
		c = vec4(col, 1.0);
	} else {
		// rastro: cauda de fogo para trás (x < 0)
		float along = clamp(-p.x / 1.35, 0.0, 1.0);
		float n = fire_fbm(vec2(p.x * 2.5 + now * 9.0, p.y * 3.0) + seed * 5.0);
		float w = rr * 1.25 * (1.0 - along * 0.85);
		float tail = p.x < 0.0 ? 1.0 - smoothstep(w * 0.3, w, abs(p.y + (n - 0.5) * 0.25 * along)) : 0.0;
		tail = max(tail, 1.0 - smoothstep(rr * 0.9, rr * 1.5, d));
		tail *= 1.0 - smoothstep(0.65, 1.0, along + (n - 0.5) * 0.3);
		float temp = tail * (1.1 - along * 0.9 + (n - 0.5) * 0.4);
		c = fp_fire(temp, clamp(tail * 1.5, 0.0, 1.0), cell, false);
		if (c.a == 0.0) {
			float halo = exp(-d * 3.0) * 0.35 * step(length(uv - 0.5) * 2.0, 0.85);
			c = fp_glints(halo, seed * 23.0, now, false);
		}
	}
	COLOR = c;
	COLOR *= attack_alpha;
}
