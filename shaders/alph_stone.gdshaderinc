// Arenito das Ruínas de Alph, comum às câmaras (terrain_alph.gdshaderinc) e à arena do Enxame (alph_floor.gdshader): a laje, a
// areia em ondas, as letras do friso e a reação do piso à palavra ativa. Quem inclui declara `f_moss` (arenito, 5 tons) e
// `f_litter` (areia, 4 tons) e traz sc_hash, sc_noise, sc_fbm e sc_bayer.
// `alph_word`: 0 nenhuma, 1 LUZ (veios acesos nas juntas), 2 PESO (o chão trinca e afunda em anéis), 3 ECO (ondas que se repetem).
// `alph_at`: onde a palavra foi escrita, em px de arte; `alph_k`: força (0 a 1); `alph_run`: px que a onda já andou.

uniform int alph_word = 0;
uniform vec2 alph_at = vec2(0.0);
uniform float alph_k = 0.0;
uniform float alph_run = 0.0;

const vec3 AL_INK = vec3(0.110, 0.066, 0.062);
const vec3 AL_BLUE[4] = vec3[4](vec3(0.080, 0.180, 0.420), vec3(0.140, 0.340, 0.700), vec3(0.280, 0.660, 0.960), vec3(0.640, 0.920, 1.000));
// U N O W A L P H em 12 × 12, uma linha por inteiro (tools/paint_alph.py glyph()).
const int AL_GLYPH[96] = int[96](
	0, 516, 524, 524, 524, 524, 1020, 504, 240, 96, 0, 0, 0, 512, 524, 540, 764, 1020, 1020, 1020, 908, 780, 4, 0,
	0, 96, 504, 780, 764, 1782, 1782, 764, 780, 504, 96, 0, 0, 516, 1638, 1636, 1636, 756, 764, 1020, 892, 0, 0, 0,
	0, 96, 96, 96, 240, 240, 240, 240, 408, 1950, 0, 0, 0, 0, 56, 124, 124, 56, 16, 784, 816, 1008, 0, 0,
	0, 120, 248, 488, 488, 488, 248, 56, 8, 8, 8, 0, 0, 516, 524, 524, 764, 1020, 1020, 764, 524, 524, 516, 0);

bool al_glyph(int n, ivec2 q) {
	return q.x >= 0 && q.y >= 0 && q.x < 12 && q.y < 12 && ((AL_GLYPH[n * 12 + q.y] >> q.x) & 1) == 1;
}

// Laje: `l` dentro dela, `size`, `key` sorteada.
vec3 al_slab(ivec2 ap, vec2 l, vec2 size, float key, float b) {
	vec2 p = vec2(ap);
	float worn = sc_fbm(p / vec2(58.0, 44.0), 2201);
	float v = 2.0 + (key - 0.5) * 1.1 + (sc_noise(p / vec2(9.0, 6.0), 2202) - 0.5) * 1.3 + (worn - 0.5) * 1.6 + (b - 0.5) * 0.7;
	vec2 e = size - l;
	if (e.x < 1.0 || e.y < 1.0) return AL_INK * 1.35;
	if (l.x < 1.0 || l.y < 1.0) v += 1.0;
	else if (e.x < 2.0 || e.y < 2.0) v -= 1.0;
	// Quina lascada.
	vec2 c = min(l, e);
	if (key > 0.62 && c.x + c.y < 3.0 + key * 5.0) return c.x + c.y < 1.0 + key * 5.0 ? AL_INK * 1.6 : f_moss[1];
	// Trinca.
	if (key < 0.24) {
		float crack = l.x - size.x * (0.3 + key) - (sc_noise(vec2(l.y / 5.0, key * 60.0), 2203) - 0.5) * 15.0;
		if (abs(crack) < 0.6) return AL_INK * 1.7;
		if (abs(crack - 1.0) < 0.6) v += 0.8;
	}
	return f_moss[int(clamp(floor(v + 0.5), 0.0, 4.0))];
}

// Areia solta em ondas do vento. `flow`: px que ela já escorreu.
vec3 al_sand(ivec2 ap, float b, float flow) {
	vec2 p = vec2(ap);
	float bend = sc_noise(p / vec2(37.0, 29.0), 2210) * 15.0;
	float wave = sin((p.y + p.x * 0.24 + bend - flow) * 0.86);
	float v = 1.4 + wave * 0.78 + (sc_noise(p / vec2(26.0, 17.0), 2211) - 0.5) * 1.3 + (b - 0.5) * 0.9;
	return f_litter[int(clamp(floor(v + 0.5), 0.0, 3.0))];
}

vec3 al_react(ivec2 ap, vec3 col, float seam, float b, float t) {
	if (alph_word == 0 || alph_k <= 0.0) return col;
	vec2 p = vec2(ap) + 0.5 - alph_at;
	float r = length(p * vec2(1.0, 1.25));
	if (r > alph_run) return col;
	if (alph_word == 1) { // LUZ: a luz corre pelas juntas
		float pulse = sin(r * 0.09 - t * 5.0);
		if (seam > 0.5) return mix(col, AL_BLUE[pulse > 0.55 ? 3 : (pulse > -0.4 ? 2 : 1)], alph_k);
		return mix(col, col * vec3(1.16, 1.24, 1.38), alph_k * step(b, 0.75));
	}
	if (alph_word == 2) { // PESO: anéis afundados e trincas que saem do centro
		float a = atan(p.y, p.x);
		float ray = abs(fract(a / 6.2831853 * 18.0 + (sc_noise(vec2(r / 11.0, floor(a / 6.2831853 * 18.0)), 2220) - 0.5) * 0.7) - 0.5) * r / 18.0 * 6.2831853;
		float ring = mod(r, 54.0);
		if (ray < 0.8 && sc_noise(p / 15.0, 2221) > 0.34) return mix(col, AL_INK, 0.85 * alph_k);
		if (ring < 2.0) return mix(col, AL_INK * 1.4, 0.8 * alph_k);
		if (ring < 3.0) return mix(col, f_moss[4], 0.6 * alph_k);
		return mix(col, col * vec3(0.80, 0.76, 0.86), alph_k);
	}
	// ECO: três anéis que saem do centro, cada um mais fraco que o da frente.
	float ring = mod(r - floor(t * 6.0) * 9.0, 126.0);
	float w = ring > 96.0 && ring < 100.0 ? 1.0 : (ring > 78.0 && ring < 81.0 ? 0.7 : (ring > 63.0 && ring < 65.0 ? 0.45 : 0.0));
	return mix(col, w > 0.9 ? f_litter[3] * 1.15 : f_moss[4], w * alph_k);
}
