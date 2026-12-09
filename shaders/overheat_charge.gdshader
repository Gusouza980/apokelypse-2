shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;

// Carga do Superaquecimento: núcleo branco-quente que cresce, faíscas sugadas para o centro e um
// anel que se fecha. `u` 0..1 = progresso da carga.

#include "res://shaders/fire_common.gdshaderinc"

uniform float u = 0.0;
uniform float fade = 1.0;

void fragment() {
	vec2 q = UV - 0.5;
	float r = length(q) * 2.0;
	float ang = atan(q.y, q.x);
	float now = TIME;
	float edge_win = 1.0 - smoothstep(0.85, 1.0, r);
	// núcleo
	float core_r = 0.06 + 0.16 * u * u;
	float n = fire_fbm(vec2(ang * 2.0, r * 6.0 - now * 5.0));
	float core = 1.0 - smoothstep(core_r * 0.4, core_r * (1.0 + 0.6 * n), r);
	vec4 c = fire_out(core * (0.85 + 0.4 * u), clamp(core * 1.5, 0.0, 1.0), 0.6);
	// faíscas sugadas: riscos radiais que andam para dentro
	float sect = floor((ang / 6.28318 + 0.5) * 22.0);
	float h = fire_hash(vec2(sect, 7.0));
	float sa = (sect + 0.5) / 22.0 * 6.28318 - 3.14159;
	float da = abs(mod(ang - sa + 3.14159, 6.28318) - 3.14159) * r;
	float pos = fract(h - now * (1.2 + h));
	float streak = (1.0 - smoothstep(0.0, 0.012, da)) * (1.0 - smoothstep(0.0, 0.09, abs(r - pos * 0.9)));
	c.rgb += vec3(1.0, 0.8, 0.45) * streak * step(0.25, h) * u * edge_win;
	// anel que se fecha
	float ring_r = 0.9 * (1.0 - u) + 0.15;
	float ring = (1.0 - smoothstep(0.0, 0.04, abs(r - ring_r))) * 0.5 * u * edge_win;
	c.rgb += vec3(1.0, 0.5, 0.15) * ring;
	float halo = exp(-r * 3.0) * 0.45 * u * edge_win;
	c.rgb += vec3(1.0, 0.65, 0.3) * halo;
	COLOR = c * fade;
}
