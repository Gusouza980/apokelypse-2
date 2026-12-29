// Copas vistas de cima, em volta das arenas a céu aberto (gym_floor_grass e gym_floor_poison). Pede scenery_common.gdshaderinc.

// Célula mais perto: (distância à junta, sorteio, dx, dy).
vec4 cells(vec2 p, int seed) {
	vec2 cell = floor(p);
	float d1 = 9.0;
	float d2 = 9.0;
	vec2 who = vec2(0.0);
	vec2 off = vec2(0.0);
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 c = cell + vec2(float(i), float(j));
			vec2 v = p - c - 0.1 - 0.8 * vec2(sc_hash(ivec2(c), seed), sc_hash(ivec2(c), seed + 1));
			float d = dot(v, v);
			if (d < d1) {
				d2 = d1;
				d1 = d;
				who = c;
				off = v;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	return vec4(sqrt(d2) - sqrt(d1), sc_hash(ivec2(who), seed + 2), off);
}

// Coroas redondas com contorno. `size` px de arte; `green`: folha, do escuro ao claro; `under`: vão entre as copas; `bloom`: cor das
// copas raras (cerejeira, copa seca).
vec3 crowns(ivec2 ap, float size, float b, vec3 green[4], vec3 under, vec3 bloom) {
	vec2 p = vec2(ap);
	vec2 warp = vec2(sc_noise(p / 6.0, 973), sc_noise(p / 6.0, 974)) * 5.0;
	vec4 c = cells((p + warp) / vec2(size, size * 0.78), 975);
	float leaf = sc_hash(ivec2((ap.x + (ap.y >> 1)) / 3, ap.y >> 1), 976);
	float far = length(c.zw) + (leaf - 0.5) * 0.16;
	if (far > 0.56 || c.x < 0.05 + leaf * 0.06) {
		return under * (leaf < 0.3 ? 0.75 : 0.5); // vão entre as copas: folhagem de baixo, na sombra
	}
	// Tufos dentro da copa, cada um com a sua luz.
	float tuft = sc_noise(p / vec2(4.5, 3.0), 977) - sc_noise((p - vec2(1.5, 2.0)) / vec2(4.5, 3.0), 977);
	float tone = 1.9 + dot(c.zw, vec2(-1.1, -1.7)) * 1.5 - far * 0.7 - tuft * 2.0 + (leaf - 0.5) * 1.1 + (b - 0.5) * 0.4;
	int i = clamp(int(floor(tone)), 0, 3);
	if (c.y > 0.88) {
		return bloom * vec3(0.92, 0.80, 0.86) * (0.42 + 0.17 * float(i));
	}
	return green[i] * (c.y < 0.35 ? vec3(0.72, 0.92, 0.95) : vec3(1.0));
}
