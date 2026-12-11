shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;
global uniform float attack_alpha; // opacidade dos golpes (Configurações)

// Fogo-fátuo evoluído (visual das evoluções): o puxão no chão em volta do fantasma, no raio da regra
// (o quad tem 2,2 × o raio; a borda fica em 1/1,1). Braços em espiral azul-violeta correm para dentro,
// com a borda tremendo. `fade` 0..1 (nasce e some com o fantasma), `seed` muda o desenho.
// Pixel art (plano 2026-12-10-fogo-pixel-art): grade de arte do mundo, tons duros do fogo-fátuo, poses; a espiral é
// pontilhada (o chão aparece), os anéis e a borda são fios de 1 pixel de arte tracejados.

#include "res://shaders/fire_pixel.gdshaderinc"

uniform float fade = 1.0;
uniform float seed = 0.0;

void vertex() {
	fp_world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 uv = fp_snap(UV);
	vec2 cell = fp_cell();
	float rp = length(dFdx(UV)) / max(length(dFdx(fp_world)), 0.0001) * 2.0 * 1.1 * FP_PX; // 1 pixel de arte em r
	float now = fp_time(TIME);
	vec2 q = (uv - 0.5) * 2.0 * 1.1;
	float r = length(q);
	float ang = atan(q.y, q.x);
	float b = fp_bayer(cell);
	vec4 c = vec4(0.0);
	// espiral que corre para o centro: pontilhado que adensa no braço
	float arm = sin(ang * 3.0 + log(max(r, 0.02)) * 5.0 + now * 6.0 + seed * 6.28);
	float n = fire_fbm(vec2(ang * 2.0 + seed * 9.0, r * 4.0 + now * 2.5));
	float swirl = smoothstep(0.55, 0.95, arm + (n - 0.5) * 0.5) * step(r, 0.9) * smoothstep(0.08, 0.35, r);
	swirl *= (0.35 + 0.65 * r) * fade;
	if (swirl * 0.75 > b) {
		c = vec4(swirl > 0.6 ? FW_BLUE : FW_VIO, 1.0);
	}
	// anéis que encolhem até o meio: fio de 1 pixel, tracejado
	float wave = fract(r * 1.2 + now * 1.3 + seed);
	if (c.a == 0.0 && abs(wave - 0.5) < rp * 0.6 && r < 0.9 && fade * r > b * 0.9
			&& fract((cell.x - cell.y) / 6.0) < 0.5) {
		c = vec4(FW_VIO, 1.0);
	}
	// borda que treme
	float rim_n = fire_noise(vec2(ang * 5.0 + seed * 3.0, now * 4.0));
	if (c.a == 0.0 && abs(r - 0.95 + (rim_n - 0.5) * 0.05) < rp * 0.6 && fade > b * 0.8) {
		c = vec4(rim_n > 0.5 ? FW_CYAN : FW_BLUE, 1.0);
	}
	COLOR = c;
	COLOR *= attack_alpha;
}
