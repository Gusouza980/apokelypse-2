shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;
global uniform float attack_alpha; // opacidade dos golpes (Configurações)

// Formas de fogo em lote (FireFx). INSTANCE_CUSTOM: x = progresso 0..1, y = seed, z = parâmetro,
// w = modo: 0 onda de calor (anel que se abre), 1 golpe em arco (Soco de Fogo; z = meio arco em rad),
// 2 rastro de investida (Ataque de Chamas; z = comprimento/largura; UV.x 0 = início, 1 = destino).
// Pixel art (plano 2026-12-10-fogo-pixel-art): grade de arte do mundo, 5 tons duros, poses; o miolo de cada forma é
// cheio e a borda e a cauda se desfazem em pixels; o brilho de dentro da onda virou grãos.

#include "res://shaders/fire_pixel.gdshaderinc"

varying vec4 fx;

void vertex() {
	fx = INSTANCE_CUSTOM;
	fp_world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 uv = fp_snap(UV);
	vec2 cell = fp_cell();
	float u = fx.x;
	float seed = fx.y;
	float par = fx.z;
	float mode = fx.w;
	float now = fp_time(TIME);
	vec2 q = uv - 0.5;
	float r = length(q) * 2.0;
	float ang = atan(q.y, q.x);
	vec4 c = vec4(0.0);
	if (mode < 0.5) {
		float grow = 1.0 - pow(1.0 - u, 2.5);
		float front = grow * 0.92;
		float n = fire_fbm(q * 9.0 + seed * 7.0 + vec2(0.0, -now * 1.5));
		float w = 0.05 + 0.09 * (1.0 - u);
		float band = 1.0 - smoothstep(w * 0.3, w, abs(r - front + (n - 0.5) * 0.08));
		band *= step(r, front + w);
		float temp = band * (1.15 - u * 0.9 + (n - 0.5) * 0.5);
		float fade = 1.0 - smoothstep(0.55, 1.0, u);
		float a = clamp(band * 1.4, 0.0, 1.0) * fade;
		c = fp_fire(temp, a, cell, false);
		if (c.a == 0.0) {
			float fill = (1.0 - smoothstep(front * 0.4, front, r)) * 0.3 * fade * step(r, 0.98) * (0.6 + 0.4 * n);
			c = fp_glints(fill, seed * 5.0, now, false);
		}
	} else if (mode < 1.5) {
		float half_arc = par;
		float sweep = clamp(u * 1.7, 0.0, 1.0);
		float lead = -half_arc + 2.0 * half_arc * (1.0 - pow(1.0 - sweep, 2.0));
		float behind = (lead - ang) / 1.5;
		float n = fire_fbm(vec2(ang * 5.0 - now * 4.0 + seed * 5.0, r * 6.0));
		float inside = step(-half_arc - 0.05, ang) * step(0.0, behind) * step(behind, 1.0);
		float mid = 0.64 + 0.12 * (1.0 - behind);
		float w = (0.3 * (1.0 - behind) + 0.04) * (0.8 + 0.4 * n);
		float band = (1.0 - smoothstep(w * 0.3, w, abs(r - mid))) * inside;
		float fade = 1.0 - smoothstep(0.55, 1.0, u);
		float temp = band * (1.25 - behind * 0.9 - u * 0.4 + (n - 0.5) * 0.4);
		float a = clamp(band * 1.5, 0.0, 1.0) * fade * (1.0 - smoothstep(0.6, 1.0, behind));
		c = fp_fire(temp, a, cell, false);
	} else {
		float x = uv.x;
		float y = (uv.y - 0.5) * 2.0;
		float aspect = max(par, 1.0);
		float n = fire_fbm(vec2(x * aspect * 2.5 + now * 7.0, y * 1.8) + seed * 4.0);
		float fine = fire_noise(vec2(x * aspect * 6.0 + now * 12.0, y * 4.0) + seed);
		float w = (0.25 + 0.6 * x) * (1.0 - smoothstep(0.92, 1.0, x));
		float body = 1.0 - smoothstep(w * 0.35, w, abs(y + (n - 0.5) * 0.35 * x));
		float tail = smoothstep(u * 1.25 - 0.25, u * 1.25, x + (n - 0.5) * 0.15);
		body *= tail;
		float temp = body * (0.45 + 0.75 * x - u * 0.7 + (fine - 0.5) * 0.4);
		float a = clamp(body * 1.5, 0.0, 1.0) * (1.0 - smoothstep(0.6, 1.0, u));
		c = fp_fire(temp, a, cell, false);
	}
	COLOR = c;
	COLOR *= attack_alpha;
}
