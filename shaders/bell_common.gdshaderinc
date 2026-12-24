// Cores e materiais comuns ao mapa (terrain_bell.gdshaderinc) e à arena (bell_floor.gdshader) da Torre Sino (plano
// 2026-12-24-johto, J13). Tudo em px de arte. Quem inclui já tem scenery_common.gdshaderinc.

const vec3 BL_INK = vec3(0.075, 0.070, 0.078);
const vec3 BL_GOLD[5] = vec3[5](vec3(0.24, 0.15, 0.09), vec3(0.42, 0.28, 0.14), vec3(0.60, 0.44, 0.22), vec3(0.76, 0.61, 0.34), vec3(0.91, 0.81, 0.55));
const vec3 BL_LACQ[5] = vec3[5](vec3(0.055, 0.110, 0.130), vec3(0.090, 0.180, 0.205), vec3(0.135, 0.260, 0.282), vec3(0.200, 0.360, 0.372), vec3(0.330, 0.510, 0.495));
const vec3 BL_WOOD[5] = vec3[5](vec3(0.245, 0.190, 0.150), vec3(0.420, 0.335, 0.255), vec3(0.520, 0.425, 0.325), vec3(0.610, 0.512, 0.395), vec3(0.710, 0.615, 0.485));
const vec3 BL_SAND[5] = vec3[5](vec3(0.420, 0.392, 0.340), vec3(0.545, 0.514, 0.446), vec3(0.640, 0.607, 0.528), vec3(0.722, 0.690, 0.604), vec3(0.805, 0.776, 0.690));
const vec3 BL_STONE[5] = vec3[5](vec3(0.170, 0.185, 0.200), vec3(0.290, 0.312, 0.325), vec3(0.400, 0.425, 0.432), vec3(0.505, 0.530, 0.525), vec3(0.625, 0.645, 0.625));
const vec3 BL_MOSS[5] = vec3[5](vec3(0.150, 0.190, 0.115), vec3(0.225, 0.285, 0.155), vec3(0.310, 0.380, 0.200), vec3(0.410, 0.475, 0.265), vec3(0.545, 0.595, 0.365));
const vec3 BL_MAPLE[5] = vec3[5](vec3(0.170, 0.085, 0.130), vec3(0.300, 0.125, 0.175), vec3(0.425, 0.190, 0.220), vec3(0.545, 0.275, 0.275), vec3(0.660, 0.385, 0.345));
const vec3 BL_GINK[5] = vec3[5](vec3(0.205, 0.175, 0.115), vec3(0.335, 0.285, 0.150), vec3(0.470, 0.405, 0.205), vec3(0.595, 0.520, 0.285), vec3(0.720, 0.650, 0.410));
const vec3 BL_PAPER = vec3(0.850, 0.815, 0.725);

int bl_ix(float v, float b) {
	return int(clamp(floor(v + (b - 0.5) * 0.6), 0.0, 4.0));
}

// Espinha de peixe: tacos de 24 × 6.
vec3 bl_parquet(vec2 p, float b) {
	vec2 g = floor(p / 6.0);
	vec2 f = p - g * 6.0;
	float k = mod(g.x - g.y, 8.0);
	bool flat_ = k < 4.0;
	float along = flat_ ? k * 6.0 + f.x : (7.0 - k) * 6.0 + f.y;
	float cross_ = flat_ ? f.y : f.x;
	ivec2 id = flat_ ? ivec2(int(g.x - k), int(g.y)) : ivec2(int(g.x), int(g.y - (7.0 - k)));
	float key = sc_hash(id, flat_ ? 2901 : 2902);
	float v = 2.3 + (key - 0.5) * 1.3 + (flat_ ? 0.25 : -0.25) + (sc_noise(vec2(along / 9.0 + key * 40.0, cross_ / 1.6), 2903) - 0.5) * 1.3;
	v += (sc_fbm(p / vec2(80.0, 60.0), 2904) - 0.5) * 1.6;
	if (cross_ < 1.0 || along < 1.0) v = 0.7;
	else if (cross_ < 2.0) v += 0.6;
	return BL_WOOD[bl_ix(v, b)];
}

// Laje vidrada em losango, com o filete dourado gasto.
vec3 bl_glaze(vec2 p, float b) {
	vec2 q = vec2(p.x + p.y, p.y - p.x) / 28.0;
	vec2 id = floor(q);
	vec2 f = fract(q);
	float key = sc_hash(ivec2(id), 2911);
	float e = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y)) * 14.0;
	float v = 2.2 + (key - 0.5) * 1.1 + (sc_noise(p / vec2(7.0, 4.0), 2912) - 0.5) * 0.9 + (sc_fbm(p / 90.0, 2913) - 0.5) * 1.8;
	if (e < 0.7) return sc_noise(p / 6.0, 2914) > 0.42 ? BL_GOLD[2] : BL_LACQ[0];
	if (e < 1.5) v += (f.y < 0.5 ? 0.8 : -0.8);
	return BL_LACQ[bl_ix(v, b)] * vec3(1.16, 1.08, 1.06);
}

float bl_clump(vec2 p, float size, int seed, out vec2 at, out float key) {
	vec2 g = floor(p / size);
	float best = -9.0;
	at = vec2(0.0);
	key = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = g + vec2(float(x), float(y));
			float k = sc_hash(ivec2(c), seed);
			vec2 m = (c + 0.5 + 0.55 * (vec2(k, sc_hash(ivec2(c), seed + 1)) - 0.5)) * size;
			vec2 d = (p - m) / (size * (0.62 + 0.24 * k));
			float h = 1.0 - dot(d, d) + k * 0.25;
			if (h > best) { best = h; at = d; key = k; }
		}
	}
	return best;
}

// Copas vistas de cima: cada uma feita de tufos, luz de cima-esquerda, a fresta escura entre elas. `size` px de arte por copa.
vec3 bl_crowns(vec2 p, float size, float b, float t) {
	vec2 at;
	vec2 at2;
	float key;
	float key2;
	vec2 q = p + (vec2(sc_noise(p / 4.0, 2925), sc_noise(p / 4.0, 2926)) - 0.5) * size * 0.30;
	float best = bl_clump(q, size, 2921, at, key);
	float tuft = bl_clump(p + vec2(floor(sin(t * 0.9 + key * 30.0) * 1.2), 0.0), size * 0.21, 2927, at2, key2);
	float v = 2.3 - (at.x * 1.0 + at.y * 1.5) * 1.25 - (at2.x * 0.7 + at2.y * 1.2) * 1.0 + (key2 - 0.5) * 0.9;
	if (tuft < 0.42) v -= 1.1;
	if (best < 0.36) v -= 2.4;
	if (key > 0.64) return BL_GINK[bl_ix(v, b)];
	return key > 0.52 ? mix(BL_GINK[bl_ix(v, b)], BL_MAPLE[bl_ix(v, b)], 0.45) : BL_MAPLE[bl_ix(v, b)];
}

// Folhas soltas no chão: três px, foscas, só onde o vento junta. `heap` 0 a 1.
bool bl_leaf(vec2 p, float heap, out vec3 col) {
	vec2 c = floor(p / vec2(5.0, 4.0));
	float k = sc_hash(ivec2(c), 2931);
	col = BL_MAPLE[2];
	if (k > heap) return false;
	vec2 f = p - c * vec2(5.0, 4.0) - vec2(floor(fract(k * 91.0) * 3.0), floor(fract(k * 57.0) * 2.0));
	ivec2 q = ivec2(floor(f));
	bool on = (q.y == 1 && q.x >= 0 && q.x < 3) || (q.y == 0 && q.x == (fract(k * 23.0) > 0.5 ? 0 : 1));
	float hue = fract(k * 371.0);
	int tone = 1 + int(fract(k * 133.0) * 2.99);
	col = hue > 0.60 ? BL_GINK[tone] : BL_MAPLE[tone];
	return on;
}
