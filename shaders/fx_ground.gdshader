shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;

// Efeitos no chão em lote (FireFx). INSTANCE_CUSTOM: x = progresso 0..1, y = seed, z = livre,
// w = modo: 0 chão queimado, 1 aviso de queda (Erupção), 2 chão em chamas (Roda de Fogo).

#include "res://shaders/fire_common.gdshaderinc"

varying vec4 fx;

void vertex() {
	fx = INSTANCE_CUSTOM;
}

vec4 over(vec4 top, vec4 under) {
	return top + under * (1.0 - top.a);
}

void fragment() {
	float u = fx.x;
	float seed = fx.y;
	float mode = fx.w;
	vec2 q = UV - 0.5;
	float r = length(q) * 2.0;
	float n = fire_fbm(q * 6.0 + seed * 9.0);
	vec4 c = vec4(0.0);
	if (mode < 0.5) {
		// chão queimado: mancha escura de borda irregular e rachaduras em brasa que esfriam
		float mark = 1.0 - smoothstep(0.45 + 0.3 * n, 0.75 + 0.25 * n, r);
		float fade = 1.0 - smoothstep(0.55, 1.0, u);
		float dark = mark * 0.55 * fade;
		c = vec4(vec3(0.07, 0.05, 0.04) * dark, dark);
		float crack = 1.0 - smoothstep(0.0, 0.07, abs(fire_noise(q * 13.0 + seed * 5.0) - 0.5));
		float hot = crack * mark * (1.0 - smoothstep(0.0, 0.5, u)) * (1.0 - r);
		c.rgb += fire_ramp(0.35 + 0.4 * hot) * hot;
	} else if (mode < 1.5) {
		// aviso: anel pulsando e o chão rachando e acendendo até a rocha cair
		float pulse = 0.6 + 0.4 * sin(TIME * 18.0 + seed * 6.0);
		float ring = (1.0 - smoothstep(0.0, 0.07, abs(r - 0.9))) * (0.35 + 0.5 * u) * pulse;
		float fill = (1.0 - smoothstep(0.5, 0.95, r)) * u * u * 0.35;
		float crack = 1.0 - smoothstep(0.0, 0.05 + 0.05 * u, abs(fire_noise(q * 10.0 + seed * 5.0) - 0.5));
		crack *= (1.0 - smoothstep(0.2 + 0.7 * u, 0.3 + 0.7 * u, r)) * u;
		float dark = (1.0 - smoothstep(0.7, 0.95, r)) * 0.3 * u;
		c = vec4(vec3(0.06, 0.03, 0.02) * dark, dark);
		c.rgb += vec3(1.0, 0.35, 0.06) * (ring + fill) + fire_ramp(0.5 + 0.3 * u) * crack;
	} else {
		// chão em chamas: base queimada + línguas que sobem e encolhem com o tempo
		float k = (1.0 - u * u) * smoothstep(0.0, 0.06, u);
		float lift = fire_fbm(vec2(q.x * 9.0 + seed * 3.0, q.y * 3.0 + TIME * 3.0));
		vec2 p = q + vec2(0.0, lift * 0.45 * k);
		float d = length(p * vec2(1.2, 1.4)) * 2.0;
		float fine = fire_noise(vec2(q.x * 14.0, q.y * 10.0 + TIME * 7.0) + seed);
		float body = (1.0 - smoothstep(0.25 * k, 0.7 * k, d + (fine - 0.5) * 0.3));
		float temp = body * (1.05 - lift * 0.8 - d * 0.6) * (0.4 + 0.6 * k);
		float a = clamp(body * 1.5, 0.0, 1.0);
		vec4 fire = fire_out(temp, a, 0.45);
		float base = (1.0 - smoothstep(0.35 + 0.2 * n, 0.65 + 0.2 * n, r)) * 0.45 * (1.0 - smoothstep(0.7, 1.0, u));
		c = over(fire, vec4(vec3(0.07, 0.05, 0.04) * base, base));
		float glow = exp(-r * 3.0) * 0.25 * k * (1.0 - smoothstep(0.8, 1.0, r));
		c.rgb += vec3(1.0, 0.45, 0.12) * glow;
	}
	COLOR = c;
}
