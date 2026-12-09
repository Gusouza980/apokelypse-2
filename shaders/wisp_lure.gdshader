shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;

// Fogo-fátuo evoluído (visual das evoluções): o puxão no chão em volta do fantasma, no raio da regra
// (o quad tem 2,2 × o raio; a borda fica em 1/1,1). Braços em espiral azul-violeta correm para dentro,
// com a borda tremendo. `fade` 0..1 (nasce e some com o fantasma), `seed` muda o desenho.

#include "res://shaders/fire_common.gdshaderinc"

uniform float fade = 1.0;
uniform float seed = 0.0;

void fragment() {
	vec2 q = (UV - 0.5) * 2.0 * 1.1;
	float r = length(q);
	float ang = atan(q.y, q.x);
	float inside = 1.0 - smoothstep(0.88, 1.0, r);
	// espiral que corre para o centro
	float arm = sin(ang * 3.0 + log(max(r, 0.02)) * 5.0 + TIME * 6.0 + seed * 6.28);
	float n = fire_fbm(vec2(ang * 2.0 + seed * 9.0, r * 4.0 + TIME * 2.5));
	float swirl = smoothstep(0.55, 0.95, arm + (n - 0.5) * 0.5) * inside * smoothstep(0.08, 0.35, r);
	swirl *= 0.35 + 0.65 * r;
	// anéis que encolhem até o meio
	float wave = fract(r * 1.2 + TIME * 1.3 + seed);
	float rings = (1.0 - smoothstep(0.0, 0.08, abs(wave - 0.5))) * inside * 0.45 * r;
	float rim_n = fire_noise(vec2(ang * 5.0 + seed * 3.0, TIME * 4.0));
	float rim = (1.0 - smoothstep(0.0, 0.05, abs(r - 0.95 + (rim_n - 0.5) * 0.05))) * (0.4 + 0.6 * rim_n);
	float floor_g = inside * 0.12 * (1.0 - r);
	float t = 0.45 + 0.35 * swirl + 0.2 * rim;
	float a = clamp(swirl * 0.8 + rings + rim * 0.9 + floor_g, 0.0, 1.0) * fade;
	vec4 c = wisp_out(t, a, 0.7);
	COLOR = c;
}
