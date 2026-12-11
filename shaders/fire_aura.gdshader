shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;
global uniform float attack_alpha; // opacidade dos golpes (Configurações)

// Nitro do Ataque de Chamas evoluído (visual das evoluções): chamas que sobem dos pés em volta do
// corpo, atrás do sprite. `power` 0..1 = Nitro / máximo (altura, largura e calor); `lean` −1..1 deita
// as chamas para trás da corrida. Pés em UV.y 0,84 (quad 72 × 88 com o centro 30 px acima dos pés).

#include "res://shaders/fire_pixel.gdshaderinc"

// Pixel art (plano 2026-12-10-fogo-pixel-art): grade de arte do mundo, poses, 5 tons duros; o brilho dos pés virou grãos.

void vertex() {
	fp_world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

uniform float power = 0.0;
uniform float lean = 0.0;

void fragment() {
	vec2 uv = fp_snap(UV);
	vec2 cell = fp_cell();
	float now = fp_time(TIME);
	float x = (uv.x - 0.5) * 2.0;
	float y = (0.84 - uv.y) / 0.84; // 0 nos pés, 1 no topo
	float k = clamp(power, 0.0, 1.0);
	float xs = x - lean * 0.45 * max(y, 0.0);
	float n = fire_fbm(vec2(xs * 2.6, y * 3.2 - now * (4.0 + 3.0 * k)));
	float fine = fire_noise(vec2(xs * 7.0, y * 6.0 - now * 9.0));
	float hgt = (0.35 + 0.6 * k) * (0.75 + 0.5 * n) * (1.0 - 0.35 * xs * xs);
	float w = (0.45 + 0.35 * k) * (1.0 - 0.55 * clamp(y / max(hgt, 0.01), 0.0, 1.0));
	float side = 1.0 - smoothstep(w * 0.55, w, abs(xs + (n - 0.5) * 0.35 * y));
	float top = 1.0 - smoothstep(hgt * 0.65, hgt, y + (fine - 0.5) * 0.15);
	float body = side * top * smoothstep(-0.08, 0.04, y);
	float temp = body * (0.55 + 0.55 * k - 0.6 * y / max(hgt, 0.01) + (n - 0.5) * 0.4);
	float a = clamp(body * 1.4, 0.0, 1.0) * smoothstep(0.0, 0.15, k);
	vec4 c = fp_fire(temp, a, cell, false);
	if (c.a == 0.0) {
		float glow = exp(-length(vec2(x * 1.3, y * 5.0)) * 2.2) * k * 0.6;
		c = fp_glints(glow * step(abs(x), 0.9), 5.0, now, false);
	}
	COLOR = c;
	COLOR *= attack_alpha;
}
