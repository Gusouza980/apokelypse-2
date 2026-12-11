shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;
global uniform float attack_alpha; // opacidade dos golpes (Configurações)

// Efeitos no chão em lote (FireFx). INSTANCE_CUSTOM: x = progresso 0..1, y = seed, z = livre,
// w = modo: 0 chão queimado, 1 aviso de queda (Erupção), 2 chão em chamas (Roda de Fogo).
// Pixel art (plano 2026-12-10-fogo-pixel-art): grade de arte do mundo, 5 tons duros e pontilhado Bayer. Chão queimado =
// fuligem pontilhada com rachaduras de 1 pixel em brasa; aviso = contorno escuro, fio tracejado que corre e miolo que
// adensa (como o aviso dos lendários); chão em chamas = linguinhas de pixel que sobem, sobre a fuligem.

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
	float u = fx.x;
	float seed = fx.y;
	float mode = fx.w;
	float now = fp_time(TIME);
	vec2 q = uv - 0.5;
	float r = length(q) * 2.0;
	float n = fire_fbm(q * 6.0 + seed * 9.0);
	float b = fp_bayer(cell);
	vec4 c = vec4(0.0);
	if (mode < 0.5) {
		// chão queimado: fuligem pontilhada de borda irregular, rachaduras de 1 pixel em brasa que esfriam
		float mark = 1.0 - smoothstep(0.45 + 0.3 * n, 0.75 + 0.25 * n, r);
		float fade = 1.0 - smoothstep(0.55, 1.0, u);
		float crack_v = abs(fire_noise(q * 13.0 + seed * 5.0) - 0.5);
		bool crack = crack_v < rp * 2.2 && mark > 0.3;
		float hot = (1.0 - smoothstep(0.0, 0.5, u)) * (1.0 - r);
		if (crack && hot > b * 0.8) {
			c = vec4(hot > 0.45 ? FP_ORG : (hot > 0.2 ? FP_RED : FP_DEEP), 1.0);
		} else if (mark * 0.55 * fade > b) {
			c = vec4(vec3(0.07, 0.05, 0.04) * 0.7, 0.7);
		}
	} else if (mode < 1.5) {
		// aviso: contorno escuro por fora, fio claro tracejado que corre por dentro, miolo pontilhado que adensa e chão
		// rachando em brasa até a rocha cair
		float edge = 0.92;
		float sd = r - edge;
		bool blink = u > 0.75 && fract(TIME * 8.0) < 0.5;
		if (sd >= 0.0 && sd < rp) {
			c = vec4(0.17, 0.04, 0.03, 1.0);
		} else if (sd < 0.0 && sd >= -rp) {
			float ang = atan(q.y, q.x);
			float dash = step(0.5, fract(ang * 6.0 - now * 4.0));
			c = vec4(blink ? FP_PALE : (dash > 0.5 ? FP_ORG : FP_RED), 1.0);
		} else if (sd < 0.0) {
			float lv = floor(clamp(u, 0.0, 0.999) * 4.0);
			float crack_v = abs(fire_noise(q * 10.0 + seed * 5.0) - 0.5);
			bool crack = crack_v < rp * 1.6 && r < 0.2 + 0.7 * u;
			if (crack && u > 0.2) {
				c = vec4(u > 0.7 ? FP_YEL : FP_ORG, 1.0);
			} else if (b < 0.06 + 0.05 * lv) {
				c = vec4(FP_DEEP, 0.85);
			}
		}
	} else {
		// chão em chamas: fuligem + linguinhas de pixel que sobem e encolhem com o tempo
		float k = (1.0 - u * u) * smoothstep(0.0, 0.06, u);
		float lift = fire_fbm(vec2(q.x * 9.0 + seed * 3.0, q.y * 3.0 + now * 3.0));
		vec2 p = q + vec2(0.0, lift * 0.45 * k);
		float d = length(p * vec2(1.2, 1.4)) * 2.0;
		float fine = fire_noise(vec2(q.x * 14.0, q.y * 10.0 + now * 7.0) + seed);
		float body = (1.0 - smoothstep(0.25 * k, 0.7 * k, d + (fine - 0.5) * 0.3));
		float temp = body * (1.05 - lift * 0.8 - d * 0.6) * (0.4 + 0.6 * k);
		float a = clamp(body * 1.5, 0.0, 1.0);
		c = fp_fire(temp, a, cell, false);
		if (c.a == 0.0) {
			float base = (1.0 - smoothstep(0.35 + 0.2 * n, 0.65 + 0.2 * n, r)) * 0.5 * (1.0 - smoothstep(0.7, 1.0, u));
			if (base > b) {
				c = vec4(vec3(0.07, 0.05, 0.04) * 0.7, 0.7);
			} else {
				c = fp_glints(exp(-r * 3.0) * 0.35 * k * step(r, 0.85), seed * 11.0, now, false);
			}
		}
	}
	COLOR = c;
	COLOR *= attack_alpha;
}
