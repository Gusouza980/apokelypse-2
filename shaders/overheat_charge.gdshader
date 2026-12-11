shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;
global uniform float attack_alpha; // opacidade dos golpes (Configurações)

// Carga do Superaquecimento: núcleo branco-quente que cresce, faíscas sugadas para o centro e um
// anel que se fecha. `u` 0..1 = progresso da carga.
// Pixel art (plano 2026-12-10-fogo-pixel-art): grade de arte do mundo, poses, 5 tons duros; as faíscas são pixels que
// correm para dentro, o anel é um fio tracejado de 1 pixel de arte e o halo virou grãos.

#include "res://shaders/fire_pixel.gdshaderinc"

uniform float u = 0.0;
uniform float fade = 1.0;

void vertex() {
	fp_world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 uv = fp_snap(UV);
	vec2 cell = fp_cell();
	vec2 q = uv - 0.5;
	float r = length(q) * 2.0;
	float ang = atan(q.y, q.x);
	float now = fp_time(TIME);
	float rp = length(dFdx(UV)) / max(length(dFdx(fp_world)), 0.0001) * 2.0 * FP_PX; // 1 pixel de arte em unidades de r
	float inside = step(r, 0.92);
	// núcleo
	float core_r = 0.06 + 0.16 * u * u;
	float n = fire_fbm(vec2(ang * 2.0, r * 6.0 - now * 5.0));
	float core = 1.0 - smoothstep(core_r * 0.4, core_r * (1.0 + 0.6 * n), r);
	vec4 c = fp_fire(core * (0.85 + 0.4 * u), clamp(core * 1.5, 0.0, 1.0) * fade, cell, false);
	// faíscas sugadas: um pixel por setor que anda para dentro, com um rastro de 1 pixel
	float sect = floor((ang / 6.28318 + 0.5) * 22.0);
	float h = fire_hash(vec2(sect, 7.0));
	float sa = (sect + 0.5) / 22.0 * 6.28318 - 3.14159;
	float da = abs(mod(ang - sa + 3.14159, 6.28318) - 3.14159) * r;
	float pos = fract(h - now * (1.2 + h)) * 0.9;
	float lane = step(da, rp * 0.5);
	float head = step(abs(r - pos), rp * 0.5);
	float trail = step(0.0, r - pos) * step(r - pos, rp * 3.0);
	if (c.a == 0.0 && lane * (head + trail) > 0.0 && h > 0.25 && u > 0.08 && inside > 0.0) {
		c = vec4(head > 0.0 ? FP_PALE : (u > 0.5 ? FP_YEL : FP_ORG), 1.0);
	}
	// anel que se fecha: fio tracejado de 1 pixel de arte
	float ring_r = 0.9 * (1.0 - u) + 0.15;
	float ring_d = abs(r - ring_r);
	if (c.a == 0.0 && ring_d < rp * 0.5 && u > 0.05 && inside > 0.0
			&& fract((cell.x + cell.y + floor(now * 12.0)) / 6.0) < 0.67) {
		c = vec4(u > 0.6 ? FP_YEL : FP_ORG, 1.0);
	}
	// brilho em volta do núcleo: grãos
	if (c.a == 0.0) {
		c = fp_glints(exp(-r * 3.0) * 0.5 * u * inside, 9.0, now, false);
	}
	COLOR = fade > fp_bayer(cell) ? c : vec4(0.0);
	COLOR *= attack_alpha;
}
