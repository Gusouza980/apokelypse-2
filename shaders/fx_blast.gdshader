shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;
global uniform float attack_alpha; // opacidade dos golpes (Configurações)

// Explosões e clarões em lote (FireFx, MultiMesh). INSTANCE_CUSTOM: x = progresso 0..1,
// y = seed, z = fumaça 0..1, w = livre. Bola de fogo que cresce e esfria, faíscas radiais e fumaça.
// Pixel art (plano 2026-12-10-fogo-pixel-art): grade de arte do mundo, 5 tons duros, a bola se desfaz em pixels soltos
// ao esfriar, fumaça em pontilhado de 2 tons, faíscas = pixels que voam para fora (com rastro de 1 pixel), halo = grãos.

#include "res://shaders/fire_pixel.gdshaderinc"

varying vec4 fx;

void vertex() {
	fx = INSTANCE_CUSTOM;
	fp_world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 uv = fp_snap(UV);
	vec2 cell = fp_cell();
	float rp = length(dFdx(UV)) / max(length(dFdx(fp_world)), 0.0001) * 2.0 * FP_PX; // 1 pixel de arte em r
	float u = floor(fx.x * 10.0) / 10.0; // poses: dez quadros por explosão
	float seed = fx.y;
	float smoke = fx.z;
	vec2 q = uv - 0.5;
	float r = length(q) * 2.0;
	float ang = atan(q.y, q.x);
	float grow = 1.0 - pow(1.0 - u, 3.0);
	float rad = 0.22 + 0.5 * grow;
	float n = fire_fbm(q * (6.0 - 2.5 * u) + seed * 7.0 + vec2(0.0, u * 1.5));
	float edge = rad * (0.65 + 0.55 * n);
	float body = 1.0 - smoothstep(edge * 0.45, edge, r);
	float temp = body * (1.3 - u * 1.35 - r * 0.45 + (n - 0.5) * 0.45);
	float a = clamp(body * 1.5, 0.0, 1.0) * (1.0 - smoothstep(0.5, 1.0, u));
	vec4 c = fp_fire(temp, a, cell, false);
	if (c.a == 0.0 && smoke > 0.0) {
		vec2 sq = q + vec2(0.0, u * 0.14);
		float sr = length(sq) * 2.0;
		float sn = fire_fbm(sq * 4.0 + seed * 3.0 + vec2(0.0, u * 2.0));
		float sm = 1.0 - smoothstep(0.25 + 0.5 * grow * sn, 0.4 + 0.55 * grow, sr);
		sm *= smoothstep(0.12, 0.45, u) * (1.0 - smoothstep(0.55, 1.0, u)) * smoke;
		float b = fp_bayer(cell);
		if (sm * 0.6 > b) {
			c = vec4(sn > 0.55 ? FP_SMOKE * 1.35 : FP_SMOKE, 1.0);
		}
	}
	// faíscas radiais: um pixel por setor sorteado, com rastro de 1 pixel de arte para dentro
	float sect = floor((ang / 6.28318 + 0.5) * 16.0);
	float h = fire_hash(vec2(sect, seed * 31.0 + 1.0));
	float sa = (sect + 0.5) / 16.0 * 6.28318 - 3.14159 + (h - 0.5) * 0.25;
	float da = abs(mod(ang - sa + 3.14159, 6.28318) - 3.14159) * r;
	float sr0 = grow * (0.6 + 0.4 * h);
	if (c.a == 0.0 && da < rp * 0.5 && h > 0.3 && u < 0.85 && r < 0.98) {
		float back = sr0 - r;
		if (abs(back) < rp * 0.5) {
			c = vec4(u < 0.35 ? FP_PALE : FP_YEL, 1.0);
		} else if (back > 0.0 && back < rp * 2.5) {
			c = vec4(u < 0.5 ? FP_ORG : FP_RED, 1.0);
		}
	}
	// halo: grãos em volta da bola
	if (c.a == 0.0) {
		float halo = exp(-r * 3.5) * (1.0 - u) * 0.5 * step(r, 0.9);
		c = fp_glints(halo, seed * 17.0, fx.x * 3.0, false);
	}
	COLOR = c;
	COLOR *= attack_alpha;
}
