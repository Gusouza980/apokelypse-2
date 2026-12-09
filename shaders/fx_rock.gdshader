shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;

// Rocha de lava em lote (FireFx), girada na direção da queda. A rocha fica em UV (0,7; 0,5) e o
// rastro de fogo vai para trás. INSTANCE_CUSTOM: x = progresso, y = seed.

#include "res://shaders/fire_common.gdshaderinc"

varying vec4 fx;

void vertex() {
	fx = INSTANCE_CUSTOM;
}

void fragment() {
	float u = fx.x;
	float seed = fx.y;
	vec2 p = (UV - vec2(0.7, 0.5)) * 2.0;
	float rr = 0.26;
	// rocha: contorno irregular, escura, com rachaduras em brasa girando
	float ang = atan(p.y, p.x);
	float lump = rr * (0.85 + 0.3 * fire_noise(vec2(ang * 1.5 + seed * 10.0, seed)));
	float d = length(p);
	float rock = 1.0 - smoothstep(lump - 0.03, lump, d);
	float spin = TIME * 6.0 + seed * 6.0;
	vec2 rp = mat2(vec2(cos(spin), sin(spin)), vec2(-sin(spin), cos(spin))) * p;
	float crack = 1.0 - smoothstep(0.0, 0.06, abs(fire_noise(rp * 9.0 + seed * 3.0) - 0.5));
	vec3 stone = mix(vec3(0.16, 0.08, 0.05), vec3(0.3, 0.16, 0.1), smoothstep(0.1, -0.2, p.y));
	vec3 rock_c = mix(stone, fire_ramp(0.6 + 0.3 * u), crack * 0.9);
	// rastro: cauda de fogo para trás (x < 0)
	float along = clamp(-p.x / 1.35, 0.0, 1.0);
	float n = fire_fbm(vec2(p.x * 2.5 + TIME * 9.0, p.y * 3.0) + seed * 5.0);
	float w = rr * 1.25 * (1.0 - along * 0.85);
	float tail = p.x < 0.0 ? 1.0 - smoothstep(w * 0.3, w, abs(p.y + (n - 0.5) * 0.25 * along)) : 0.0;
	tail = max(tail, 1.0 - smoothstep(rr * 0.9, rr * 1.5, d));
	tail *= 1.0 - smoothstep(0.65, 1.0, along + (n - 0.5) * 0.3);
	float temp = tail * (1.1 - along * 0.9 + (n - 0.5) * 0.4);
	vec4 fire = fire_out(temp, clamp(tail * 1.5, 0.0, 1.0), 0.45);
	vec4 c = vec4(rock_c * rock, rock) + fire * (1.0 - rock);
	float halo = exp(-d * 3.0) * 0.3 * (1.0 - smoothstep(0.8, 1.0, length(UV - 0.5) * 2.0));
	c.rgb += vec3(1.0, 0.5, 0.15) * halo;
	COLOR = c;
}
