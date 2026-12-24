// Lava, água e casca do Ginásio de Blackthorn (J12), para o salão (terrain_blackthorn.gdshaderinc) e a arena (blackthorn_floor.gdshader).
// Matéria em índices de assets/maps/blackthorn_liquid.png (tools/paint_blackthorn.py: R tom, G fase): uma leitura por px, duas na troca.
// Cada coisa tem forma e movimento próprios: lava em placas grossas que pulsam e bolhas que estouram, água em cristas finas que correm
// deitadas, casca em escamas de pedra paradas, com vapor. st = BlackthornPools.state: elemento, aviso, troca.

uniform sampler2D bt_liquid : filter_nearest, repeat_disable;

const vec3 BT_INK = vec3(0.110, 0.071, 0.149);
const vec3 BT_LAVA[8] = vec3[8](vec3(0.169, 0.047, 0.125), vec3(0.290, 0.055, 0.149), vec3(0.427, 0.078, 0.176), vec3(0.580, 0.118, 0.188),
	vec3(0.863, 0.220, 0.173), vec3(1.0, 0.502, 0.180), vec3(1.0, 0.831, 0.361), vec3(1.0, 0.965, 0.690));
const vec3 BT_SEA[6] = vec3[6](vec3(0.047, 0.267, 0.353), vec3(0.063, 0.361, 0.439), vec3(0.086, 0.459, 0.525), vec3(0.153, 0.627, 0.647),
	vec3(0.510, 0.863, 0.839), vec3(0.930, 1.0, 0.985));
const vec3 BT_CRUST[5] = vec3[5](vec3(0.227, 0.200, 0.282), vec3(0.361, 0.322, 0.416), vec3(0.478, 0.439, 0.518), vec3(0.600, 0.565, 0.620), vec3(0.733, 0.698, 0.722));

ivec2 bt_px(int sheet, ivec2 q) {
	return ivec2(texelFetch(bt_liquid, ivec2(sheet * 128 + (q.x & 127), q.y & 127), 0).rg * 255.0 + 0.5);
}

// Bolha num quadrado de `cell` px: abre, cresce e estoura. Devolve 0 nada, 1 beira, 2 brilho, 3 miolo.
int bt_bubble(ivec2 ap, int cell, float rate, float t, float share, int seed) {
	ivec2 c = ivec2(floor(vec2(ap) / float(cell)));
	float h = sc_hash(c, seed);
	float k = t * rate + h * 17.0;
	float h2 = sc_hash(c + ivec2(int(floor(k)) * 7, 3), seed + 1);
	if (h2 > share) return 0;
	float u = fract(k);
	vec2 o = vec2(c * cell) + float(cell) * vec2(0.3 + 0.4 * fract(h2 * 31.0), 0.35 + 0.35 * fract(h2 * 57.0));
	vec2 d = vec2(ap) + 0.5 - o;
	float r = float(cell) * 0.30 * (u < 0.8 ? 0.35 + u * 0.8 : 1.15);
	float l = length(d * vec2(1.0, 1.15));
	if (u > 0.8) return l < r + 1.0 && l > r - 0.6 && int(floor(atan(d.y, d.x) * 2.5)) % 2 == 0 ? 1 : 0;
	if (l > r) return 0;
	if (l > r - 1.2) return 1;
	return d.x < 0.0 && d.y < 0.0 && l > r * 0.35 ? 2 : 3;
}

vec3 bt_lava(ivec2 ap, float depth, float t) {
	ivec2 s = bt_px(0, ap + ivec2(int(floor(t * 2.0)), -int(floor(t * 1.2))));
	int tone = s.x >> 5;
	float beat = sin(t * 1.7 + float(s.y) * 0.0246);
	if (tone < 4) tone = min(3, tone + (beat > 0.55 ? 1 : 0));
	else if (beat < -0.35) tone -= 1;
	vec3 col = BT_LAVA[tone];
	int bub = bt_bubble(ap, 34, 0.55, t, 0.34, 2901);
	if (bub == 1) col = BT_LAVA[7];
	else if (bub == 2) col = BT_LAVA[7];
	else if (bub == 3) col = BT_LAVA[5];
	if (depth < 1.0) col = BT_INK;
	else if (depth < 3.0) col = BT_LAVA[6];
	else if (depth < 4.0) col = BT_LAVA[4];
	return col;
}

vec3 bt_water(ivec2 ap, float depth, float t, float b) {
	int run = int(floor(t * 9.0));
	ivec2 s = bt_px(1, ap + ivec2(-run, 0));
	int tone = s.x >> 5;
	if (tone >= 3) { // crista: some e volta
		float k = sin(t * 1.3 + float(s.y) * 0.0246 * 2.0);
		if (k < -0.45) tone = 1;
		else if (k < -0.1) tone = 3;
	} else { // luz no fundo, parada: a crista corre por cima
		float n = sc_noise(vec2(ap) / vec2(21.0, 11.0) + vec2(t * 0.12, 0.0), 2911);
		tone = n + (b - 0.5) * 0.12 > 0.60 ? 2 : (n > 0.36 + (b - 0.5) * 0.12 ? 1 : 0);
	}
	vec3 col = BT_SEA[tone];
	float lap = 2.0 + 1.2 * sin(t * 1.5 + float(ap.x + ap.y) * 0.13);
	if (depth < 1.0) col = BT_INK;
	else if (depth < lap) col = BT_SEA[5];
	else if (depth < lap + 1.5) col = BT_SEA[3];
	return col;
}

vec3 bt_crust(ivec2 ap, float depth, float t, float b) {
	ivec2 s = bt_px(2, ap);
	vec3 col = BT_CRUST[min(4, s.x >> 5)];
	// Vapor: tufos claros que sobem, em pontilhado.
	float n = sc_noise(vec2(ap) / vec2(9.0, 13.0) + vec2(0.0, t * 1.9), 2921);
	if (n > 0.70 + (b - 0.5) * 0.24) col = mix(col, vec3(0.95, 0.94, 0.96), 0.78);
	if (depth < 1.0) col = BT_INK;
	return col;
}

// depth: px de arte da beira para dentro.
vec3 bt_pool(ivec2 ap, float depth, vec4 st, float t, float b) {
	bool lava = st.x < 0.5;
	if (st.z > 0.0) { // troca: o velho endurece da beira para o meio, tudo fica firme, e o novo só aparece no fim, pelas juntas
		float n = sc_noise(vec2(ap) / 7.0, 2931) * 0.5 + depth / 110.0;
		if (n > st.z * 5.0) return lava ? bt_water(ap, depth, t, b) : bt_lava(ap, depth, t);
		vec3 c = bt_crust(ap, depth, t, b);
		if (st.z > 0.78 && (bt_px(2, ap).x >> 5) == 0) c = lava ? BT_LAVA[6] : BT_SEA[4];
		return c;
	}
	vec3 col = lava ? bt_lava(ap, depth, t) : bt_water(ap, depth, t, b);
	if (st.y > 0.0) {
		if (lava) { // esfria: manchas de casca que crescem, com a beira em brasa
			float n = sc_noise(vec2(ap) / 13.0, 2941) + (sc_noise(vec2(ap) / 4.0, 2942) - 0.5) * 0.25;
			float lim = 0.92 - st.y * 0.50;
			if (n > lim) col = n < lim + 0.035 ? BT_LAVA[7] : BT_CRUST[min(4, bt_px(2, ap).x >> 5)] * 0.92;
		} else { // ferve: bolhas brancas cada vez mais juntas
			int bub = bt_bubble(ap, 13, 1.5, t, 0.15 + 0.75 * st.y, 2951);
			if (bub == 1 || bub == 2) col = BT_SEA[5];
			else if (bub == 3) col = BT_SEA[4];
		}
	}
	return col;
}
