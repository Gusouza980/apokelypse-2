shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;

// Nitro do Ataque de Chamas evoluído (visual das evoluções): chamas que sobem dos pés em volta do
// corpo, atrás do sprite. `power` 0..1 = Nitro / máximo (altura, largura e calor); `lean` −1..1 deita
// as chamas para trás da corrida. Pés em UV.y 0,84 (quad 72 × 88 com o centro 30 px acima dos pés).

#include "res://shaders/fire_common.gdshaderinc"

uniform float power = 0.0;
uniform float lean = 0.0;

void fragment() {
	float x = (UV.x - 0.5) * 2.0;
	float y = (0.84 - UV.y) / 0.84; // 0 nos pés, 1 no topo
	float k = clamp(power, 0.0, 1.0);
	float xs = x - lean * 0.45 * max(y, 0.0);
	float n = fire_fbm(vec2(xs * 2.6, y * 3.2 - TIME * (4.0 + 3.0 * k)));
	float fine = fire_noise(vec2(xs * 7.0, y * 6.0 - TIME * 9.0));
	float hgt = (0.35 + 0.6 * k) * (0.75 + 0.5 * n) * (1.0 - 0.35 * xs * xs);
	float w = (0.45 + 0.35 * k) * (1.0 - 0.55 * clamp(y / max(hgt, 0.01), 0.0, 1.0));
	float side = 1.0 - smoothstep(w * 0.55, w, abs(xs + (n - 0.5) * 0.35 * y));
	float top = 1.0 - smoothstep(hgt * 0.65, hgt, y + (fine - 0.5) * 0.15);
	float body = side * top * smoothstep(-0.08, 0.04, y);
	float temp = body * (0.55 + 0.55 * k - 0.6 * y / max(hgt, 0.01) + (n - 0.5) * 0.4);
	float a = clamp(body * 1.4, 0.0, 1.0) * smoothstep(0.0, 0.15, k);
	vec4 c = fire_out(temp, a, 0.55);
	float glow = exp(-length(vec2(x * 1.3, y * 5.0)) * 2.2) * k * 0.7;
	c.rgb += vec3(1.0, 0.45, 0.12) * glow;
	COLOR = c;
}
