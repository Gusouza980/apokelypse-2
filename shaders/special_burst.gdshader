shader_type canvas_item;
render_mode unshaded;

// Estouro das armadilhas (plano 2026-12-08-altares-fontes-armadilhas, P3). Um material por camada (SpecialArt);
// COLOR.rgb = cor da armadilha, COLOR.a = progresso 0..1 do estouro. Pixel art: células de 2 px e alfa em degraus com
// pontilhado, nada de gradiente liso. O volume vem do ruído (fbm), não de partículas; as gotas, bolhas e faíscas
// por cima são do FxParticles.
//   0 veneno: nuvem roxa que incha, sobe e se desfaz em fiapos.
//   1 pegajosa: poça verde viscosa que se espalha no chão (elipse achatada), com brilho molhado, e seca no fim.
//   2 explosiva, chão: marca queimada e a onda de choque que corre pelo chão.
//   3 explosiva, ar: bola de fogo (branco → amarelo → laranja) que vira fumaça escura e sobe.

uniform int kind = 0;
uniform vec2 size_px = vec2(160.0, 160.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.5 * vnoise(p);
	v += 0.25 * vnoise(p * 2.03 + 17.0);
	v += 0.125 * vnoise(p * 4.01 + 31.0);
	return v / 0.875;
}

float bayer(vec2 frag) {
	ivec2 p = ivec2(mod(floor(frag * 0.5), 4.0));
	int idx = p.x + p.y * 4;
	float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[idx] + 0.5) / 16.0;
}

float steps(float v, vec2 frag) {
	return floor(clamp(v, 0.0, 1.0) * 4.0 + bayer(frag)) / 4.0;
}

void fragment() {
	float u = COLOR.a;
	vec3 tint = COLOR.rgb;
	vec2 cells = size_px * 0.5;
	vec2 cell = floor(UV * cells);
	vec2 uv = (cell + 0.5) / cells;
	vec2 q = (uv - 0.5) * 2.0;
	vec3 c = tint;
	float alpha = 0.0;
	if (kind == 0) {
		float grow = 1.0 - pow(1.0 - min(u / 0.3, 1.0), 2.0);
		vec2 p = q + vec2(0.0, u * 0.35);
		float n = fbm(p * 2.4 + vec2(TIME * 0.35, -TIME * 0.6 - u * 2.0));
		float d = length(p * vec2(1.0, 1.15)) / (0.3 + 0.7 * grow);
		float dens = 1.0 - smoothstep(0.35, 1.0, d + (n - 0.5) * 0.8);
		// Desfaz em fiapos: os buracos do ruído abrem com o tempo.
		dens *= smoothstep(u * 0.75 - 0.05, u * 0.75 + 0.25, n);
		dens *= 1.0 - smoothstep(0.55, 1.0, u);
		c = mix(tint * 0.38, tint * 1.15, smoothstep(0.35, 0.8, n));
		c = mix(c, vec3(0.98, 0.85, 1.0), step(0.78, n) * 0.35);
		alpha = steps(dens * 0.9, FRAGCOORD.xy);
	} else if (kind == 1) {
		float grow = 1.0 - pow(1.0 - min(u / 0.28, 1.0), 3.0);
		float shrink = 1.0 - 0.25 * smoothstep(0.7, 1.0, u);
		float n = fbm(q * 2.6 + 5.0);
		float d = length(q) / max(grow * shrink, 0.01);
		float edge = d + (n - 0.5) * 0.45;
		if (edge > 1.0) {
			discard;
		}
		float blob = fbm(q * 6.0 + 9.0);
		c = mix(tint * 0.42, tint * 0.88, smoothstep(0.25, 0.85, n));
		c = mix(c, tint * 0.3, step(0.68, blob) * 0.5);
		c = mix(c, tint * 0.32, step(0.88, edge));
		// Brilho molhado: manchas claras no alto da poça que tremem devagar.
		float wet = fbm(q * 4.0 + vec2(TIME * 0.4, 0.0));
		c = mix(c, vec3(0.92, 1.0, 0.8), step(0.72, wet) * step(q.y, 0.1) * 0.6);
		alpha = steps((0.92 - 0.12 * step(0.88, edge)) * (1.0 - smoothstep(0.78, 1.0, u)), FRAGCOORD.xy);
	} else if (kind == 2) {
		float r = length(q);
		// Onda de choque correndo pelo chão.
		float wave = 1.0 - pow(1.0 - min(u / 0.45, 1.0), 2.0);
		float ring = max(1.0 - abs(r - wave * 0.98) / mix(0.12, 0.04, u), 0.0) * (1.0 - smoothstep(0.25, 0.55, u));
		// Marca queimada.
		float n = fbm(q * 3.0 + 11.0);
		float burn = 1.0 - smoothstep(0.3, 0.55, r + (n - 0.5) * 0.35);
		float burn_a = burn * smoothstep(0.0, 0.08, u) * (1.0 - smoothstep(0.6, 1.0, u)) * 0.85;
		vec3 scorch = mix(vec3(0.09, 0.07, 0.06), vec3(0.24, 0.13, 0.07), step(0.6, n));
		vec3 hot = mix(tint, vec3(1.0, 0.95, 0.75), 0.5);
		float ember = step(0.7, n) * burn * (1.0 - smoothstep(0.15, 0.5, u));
		c = mix(scorch, hot, max(ring, ember));
		alpha = steps(max(burn_a, ring), FRAGCOORD.xy);
	} else {
		vec2 p = q + vec2(0.0, u * 0.55);
		float n = fbm(p * 2.2 + vec2(0.0, -TIME * 0.9 - u * 3.0));
		float fire = 1.0 - smoothstep(0.08, 0.42, u);
		float grow = 1.0 - pow(1.0 - min(u / 0.2, 1.0), 2.0);
		float d = length(p * vec2(1.0, 1.1)) / (0.25 + 0.6 * grow + 0.2 * u);
		float dens = 1.0 - smoothstep(0.3, 1.0, d + (n - 0.5) * 0.7);
		float heat = clamp(fire * (1.3 - d), 0.0, 1.0);
		vec3 smoke = mix(vec3(0.16, 0.13, 0.12), vec3(0.38, 0.33, 0.3), smoothstep(0.4, 0.8, n));
		vec3 flame = mix(tint, vec3(1.0, 0.92, 0.55), smoothstep(0.35, 0.8, heat));
		flame = mix(flame, vec3(1.0), smoothstep(0.8, 1.0, heat));
		c = mix(smoke, flame, smoothstep(0.1, 0.45, heat));
		dens *= smoothstep(u * 0.6 - 0.05, u * 0.6 + 0.3, n) * (1.0 - smoothstep(0.55, 1.0, u));
		alpha = steps(dens * mix(0.85, 1.0, fire), FRAGCOORD.xy);
	}
	if (alpha <= 0.0) {
		discard;
	}
	COLOR = vec4(c, alpha);
}
