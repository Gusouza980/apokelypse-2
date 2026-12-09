shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;

// Explosões e clarões em lote (FireFx, MultiMesh). INSTANCE_CUSTOM: x = progresso 0..1,
// y = seed, z = fumaça 0..1, w = livre. Bola de fogo que cresce e esfria, faíscas radiais e fumaça.

#include "res://shaders/fire_common.gdshaderinc"

varying vec4 fx;

void vertex() {
	fx = INSTANCE_CUSTOM;
}

void fragment() {
	float u = fx.x;
	float seed = fx.y;
	float smoke = fx.z;
	vec2 q = UV - 0.5;
	float r = length(q) * 2.0;
	float ang = atan(q.y, q.x);
	float grow = 1.0 - pow(1.0 - u, 3.0);
	float rad = 0.22 + 0.5 * grow;
	float n = fire_fbm(q * (6.0 - 2.5 * u) + seed * 7.0 + vec2(0.0, u * 1.5));
	float edge = rad * (0.65 + 0.55 * n);
	float body = 1.0 - smoothstep(edge * 0.45, edge, r);
	float temp = body * (1.3 - u * 1.35 - r * 0.45 + (n - 0.5) * 0.45);
	float a = clamp(body * 1.5, 0.0, 1.0) * (1.0 - smoothstep(0.5, 1.0, u));
	vec4 c = fire_out(temp, a, 0.5);
	if (smoke > 0.0) {
		vec2 sq = q + vec2(0.0, u * 0.14);
		float sr = length(sq) * 2.0;
		float sn = fire_fbm(sq * 4.0 + seed * 3.0 + vec2(0.0, u * 2.0));
		float sm = 1.0 - smoothstep(0.25 + 0.5 * grow * sn, 0.4 + 0.55 * grow, sr);
		sm *= smoothstep(0.12, 0.45, u) * (1.0 - smoothstep(0.55, 1.0, u)) * smoke * 0.6;
		vec4 s = vec4(vec3(0.11, 0.09, 0.08) * sm, sm);
		c = c + s * (1.0 - c.a);
	}
	// faíscas radiais: um risco por setor sorteado
	float sect = floor((ang / 6.28318 + 0.5) * 16.0);
	float h = fire_hash(vec2(sect, seed * 31.0 + 1.0));
	float sa = (sect + 0.5) / 16.0 * 6.28318 - 3.14159 + (h - 0.5) * 0.25;
	float da = abs(mod(ang - sa + 3.14159, 6.28318) - 3.14159) * r;
	float sr0 = grow * (0.6 + 0.4 * h);
	float spark = (1.0 - smoothstep(0.0, 0.018, da)) * (1.0 - smoothstep(0.0, 0.1, abs(r - sr0)));
	spark *= step(0.3, h) * (1.0 - u) * step(r, 0.98);
	c.rgb += vec3(1.0, 0.75, 0.35) * spark;
	float halo = exp(-r * 3.5) * (1.0 - u) * 0.55 * (1.0 - smoothstep(0.75, 1.0, r));
	c.rgb += vec3(1.0, 0.55, 0.2) * halo;
	COLOR = c;
}
