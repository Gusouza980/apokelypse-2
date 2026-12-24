// Ginásio de Cianwood (ground_style 25 de terrain.gdshader; plano 2026-12-24-johto, J8): o dojo na rocha. Pisos e faces vêm de
// `cian_house` (tools/paint_cianwood.py, paint_house). Os leitos são chão comum: aqui se desenha o fundo de seixos, as setas talhadas,
// o aviso que corre e a água que passa. A água que empurra é espessa, com divisas de espuma no rumo dela; a do mar, da represa e dos
// lagos é lisa e escura, só com brilhos parados.
// Canal A de map_tex: o trecho do leito + 1 (CianwoodLayout.segs, o mesmo em `cian_seg`). Canal B: CianwoodArt.zone.

uniform sampler2D cian_house : source_color, filter_nearest, repeat_disable;
uniform vec4 cian_seg[14]; // origem (tiles), distância no começo, tipo
uniform vec4 cian_bed[2]; // frente e fim da água (tiles), aviso 0..1, fundo molhado
uniform float cian_level = 1.0; // marcas da represa; −1: comportas quebradas

const vec3 CW_INK = vec3(0.094, 0.086, 0.125);
const vec3 CW_DEEP = vec3(0.047, 0.133, 0.212);
const vec3 CW_BLUE = vec3(0.078, 0.243, 0.337);
const vec3 CW_TEAL = vec3(0.118, 0.376, 0.463);
const vec3 CW_AQUA = vec3(0.212, 0.565, 0.604);
const vec3 CW_PALE = vec3(0.612, 0.878, 0.863);
const vec3 CW_FOAM = vec3(0.92, 0.985, 0.97);
const float CW_TURN = 3.9269908;

ivec2 cw_tag(ivec2 t) { // zona e trecho
	return ivec2(texelFetch(map_tex, wrap_tile(t), 0).ba * 255.0 + 0.5);
}

vec3 cw_sheet(int cell, ivec2 q) {
	return texelFetch(cian_house, ivec2(cell * 64 + (q.x & 63), q.y & 63), 0).rgb;
}

// Distância corrida pela água e afastamento do meio do leito, em tiles (o par de CianwoodLayout.course).
vec2 cw_course(int i, vec2 p) {
	vec4 g = cian_seg[i];
	vec2 d = p - g.xy;
	int k = int(g.w + 0.5);
	if (k == 0) return vec2(g.z + d.y, d.x - 2.5);
	if (k == 1) return vec2(g.z - d.x, d.y - 2.5);
	if (k == 2) return vec2(g.z + d.x, d.y - 2.5);
	vec2 a = k == 3 ? vec2(d.y, d.x) : (k == 4 ? vec2(-d.x, -d.y) : (k == 5 ? vec2(d.y, -d.x) : vec2(d.x, -d.y)));
	return vec2(g.z + CW_TURN * atan(a.x, a.y) / 1.5707963, length(d) - 2.5);
}

// Mar, represa e lagos: escuros e quietos.
vec3 cw_still(ivec2 ap, ivec2 tile, ivec2 lp, float t) {
	float b = sc_bayer(ap);
	bool north = tile.y < -20;
	float deep = sc_noise(vec2(ap) / vec2(26.0, 13.0) + vec2(t * 0.05, 0.0), 2501);
	vec3 col = deep > 0.62 + (b - 0.5) * 0.2 ? CW_TEAL : (deep > 0.36 + (b - 0.5) * 0.2 ? CW_BLUE : CW_DEEP);
	// Brilho deitado, que abre e fecha no lugar.
	ivec2 c = ivec2(ap.x >> 4, ap.y >> 2);
	float h = sc_hash(c, 2502);
	int len = int(3.0 + 5.0 * h);
	if ((ap.y & 3) == 1 && (ap.x & 15) < len && sin(t * 0.9 + h * 50.0) > 0.72) col = CW_AQUA;
	// Beira: sombra da pedra ao norte e um fio de espuma nas outras.
	int d = 99;
	if (kind_at(tile + ivec2(0, -1)) != LIQUID) {
		if (lp.y < 4) return lp.y < 1 ? CW_INK : CW_DEEP * 0.8;
		d = min(d, lp.y - 4);
	}
	if (kind_at(tile + ivec2(0, 1)) != LIQUID) d = min(d, 15 - lp.y);
	if (kind_at(tile + ivec2(-1, 0)) != LIQUID) d = min(d, lp.x);
	if (kind_at(tile + ivec2(1, 0)) != LIQUID) d = min(d, 15 - lp.x);
	int lap = int(2.0 + 1.4 * sin(t * 1.1 + float(ap.x + ap.y) * 0.17) + b);
	if (d < 1) return CW_INK;
	if (d < lap) return CW_PALE;
	if (d < lap + 1) return CW_TEAL;
	if (north) {
		// A cachoeira cai aqui: espuma no pé e anéis que se abrem. O nível se lê na régua das margens.
		float fall = cian_level < 0.0 ? 1.0 : 0.75;
		vec2 q = (vec2(ap) - vec2(0.0, -444.0)) / vec2(1.0, 0.62);
		float r = length(vec2(max(0.0, abs(q.x) - 78.0), q.y));
		float churn = sc_noise(vec2(ap) / 5.0 + vec2(0.0, -t * 3.0), 2503);
		if (r < 24.0 * fall && churn > r / 30.0 + (b - 0.5) * 0.2) return churn > 0.7 ? CW_FOAM : CW_PALE;
		if (fract(r / 26.0 - t * 0.7) < 0.10 && r < 90.0 && b > r / 130.0) return CW_AQUA;
	}
	return col;
}

// O fundo do leito, o aviso e a água que passa.
vec3 cw_bed(ivec2 ap, ivec2 tile, int i, float b, float t) {
	vec2 p = (vec2(ap) + 0.5) / 16.0;
	vec2 c = cw_course(i, p);
	int bed = i < 9 ? 0 : 1;
	vec4 st = cian_bed[bed];
	vec2 m = vec2(c.x * 16.0, c.y * 16.0); // px de arte: ao longo e de lado
	float side = abs(m.y);
	float edge = 34.0 + 2.0 * sc_noise(vec2(m.x / 7.0, float(bed) * 9.0 + sign(m.y)), 2504);
	bool on = c.x <= st.x && c.x >= st.y;
	if (side > 40.0) return cw_sheet(cw_tag(tile).x, ap) * (side < 43.0 ? 0.62 : 1.0); // fora da curva
	if (side > edge) { // meio-fio de pedra
		vec3 rim = side > edge + 1.0 && side < 39.0 ? (int(floor(m.x)) % 13 == 0 ? CW_INK : (m.y < 0.0 ? vec3(0.60, 0.56, 0.49) : vec3(0.43, 0.43, 0.39))) : CW_INK;
		return on ? mix(rim, CW_PALE, 0.35) : rim;
	}
	vec3 col = cw_sheet(8, ap);
	if (side > edge - 5.0) col *= m.y < 0.0 ? 0.62 : 0.86; // degrau
	// Setas talhadas no fundo: o rumo se lê com o leito seco.
	float gap = mod(m.x, 80.0);
	float chev = gap - 40.0 + side * 0.9;
	bool carve = side < 15.0 && chev > 0.0 && chev < 5.0;
	if (carve) col = chev < 1.2 ? CW_INK : (chev > 4.0 ? CW_INK : vec3(0.62, 0.57, 0.47) * (0.85 + 0.3 * sc_hash(ap >> 1, 2518)));
	if (st.w > 0.0 && !on && (st.x < 0.0 || c.x < st.y)) { // seixos lavados e poças
		float pool = sc_noise(vec2(ap) / 7.0, 2505);
		if (pool > 1.05 - st.w * 0.55 + (b - 0.5) * 0.1) col = mix(col, CW_BLUE, 0.6);
		if (pool > 1.12 - st.w * 0.55 && ((ap.x + ap.y * 3) & 7) == 0) col = CW_PALE;
	}
	if (st.z > 0.0) {
		// Aviso: um filete de água na frente e divisas grossas correndo. Perto da hora, enchem o leito.
		float run = mod(m.x - t * 150.0, 32.0);
		float v = run - 16.0 + side * 0.42;
		float reach = c.x / 12.0 - st.z * 9.0; // o aviso percorre o leito em pouco tempo
		if (reach < 0.0) {
			if (v > -1.5 && v < 8.5 && side < 32.0) col = v > 0.0 && v < 7.0 ? (st.z > 0.6 ? CW_FOAM : CW_PALE) : CW_INK;
			else if (b < 0.25 + st.z * 0.35) col = mix(col, CW_TEAL, 0.55);
		}
	}
	if (on) {
		float behind = (st.x - c.x) * 16.0;
		float left = (c.x - st.y) * 16.0;
		// Rugas em V, no rumo da correnteza, mais rápidas no meio.
		float flow = m.x - t * 230.0;
		float n = sc_noise(vec2(flow / 15.0 + side * 0.10, m.y / 5.0), 2506);
		col = n > 0.60 + (b - 0.5) * 0.14 ? CW_AQUA : (n > 0.34 + (b - 0.5) * 0.14 ? CW_TEAL : CW_BLUE);
		float v = mod(flow + side * 0.75, 44.0);
		if (v < 4.0 && sc_noise(vec2(flow / 9.0, m.y / 4.0), 2507) > 0.34) col = v < 2.5 ? CW_FOAM : CW_PALE;
		if (side > edge - 3.0 - 2.0 * n) col = CW_FOAM;
		if (behind < 30.0 && n + b * 0.3 > behind / 34.0) col = behind < 12.0 ? CW_FOAM : CW_PALE;
		if (left < 26.0 && b > left / 26.0) col = left < 8.0 ? cw_sheet(8, ap) * 0.8 : CW_AQUA; // o rabo se desfaz
	}
	return col;
}

vec3 cw_floor(ivec2 ap, ivec2 tile, ivec2 lp, float t) {
	float b = sc_bayer(ap);
	ivec2 tag = cw_tag(tile);
	vec3 col;
	if (tag.x == 7) {
		// Ponte: tábuas atravessadas, corrimão de corda e a sombra na água dos dois lados.
		int kind = tag.y > 0 ? int(cian_seg[tag.y - 1].w + 0.5) : 0;
		bool lying = kind == 1 || kind == 2; // o leito corre deitado: a ponte é em pé
		ivec2 q = lying ? ap.yx : ap;
		col = cw_sheet(7, q);
		int a = lying ? (cw_tag(tile + ivec2(-1, 0)).x != 7 ? lp.x : 99) : (cw_tag(tile + ivec2(0, -1)).x != 7 ? lp.y : 99);
		int z = lying ? (cw_tag(tile + ivec2(1, 0)).x != 7 ? 15 - lp.x : 99) : (cw_tag(tile + ivec2(0, 1)).x != 7 ? 15 - lp.y : 99);
		int e = min(a, z);
		if (e < 1) return CW_INK;
		if (e < 4) return e == 1 ? vec3(0.90, 0.74, 0.55) : vec3(0.55, 0.35, 0.23);
		if (e < 5) return CW_INK;
		return col;
	}
	if (tag.y > 0) return cw_bed(ap, tile, tag.y - 1, b, t);
	int zone = tag.x;
	if (zone >= 3 || zone == 0) {
		// As zonas de terra não têm beira reta: a amostra treme até meio tile.
		ivec2 shake = ivec2(vec2(sc_noise(vec2(ap) / 6.0, 2508), sc_noise(vec2(ap) / 6.0, 2509)) * 22.0 - 11.0);
		ivec2 far = tile;
		far = ivec2(floor(vec2(ap + shake) / 16.0));
		int other = cw_tag(far).x;
		if ((other >= 3 && other < 7) || other == 0) zone = kind_at(far) == FLOOR ? other : zone;
	}
	col = cw_sheet(zone, ap);
	if (zone == 1 || zone == 2) {
		// Tatame e varanda: moldura de cedro e um degrau no lado sul e leste.
		bool n = cw_tag(tile + ivec2(0, -1)).x != zone, s = cw_tag(tile + ivec2(0, 1)).x != zone;
		bool w = cw_tag(tile + ivec2(-1, 0)).x != zone, e = cw_tag(tile + ivec2(1, 0)).x != zone;
		int d = min(min(n ? lp.y : 99, s ? 15 - lp.y : 99), min(w ? lp.x : 99, e ? 15 - lp.x : 99));
		if (d < 1) return CW_INK;
		if (d < 5) return d == 1 ? vec3(0.90, 0.74, 0.55) : (d == 4 ? CW_INK : vec3(0.35, 0.21, 0.16) + 0.06 * b);
		if (zone == 1) {
			// Molhado da névoa: espelha o céu em poças rasas que mudam devagar.
			float wet = sc_noise(vec2(ap) / vec2(19.0, 9.0) + vec2(0.0, t * 0.03), 2510);
			if (wet > 0.64 + (b - 0.5) * 0.10) {
				col = mix(col, vec3(0.45, 0.66, 0.68), 0.34);
				if (((ap.x - ap.y) & 15) < 2 && wet > 0.70) col = mix(col, CW_FOAM, 0.5);
			}
			// O círculo do combate, gasto.
			float r = length(vec2(ap) + 0.5 - vec2(48.0, 0.0));
			if (abs(r - 88.0) < 2.5 && sc_noise(vec2(ap) / 4.0, 2511) > 0.32) col = vec3(0.49, 0.14, 0.19);
			if (abs(abs(float(ap.x) - 48.0) - 14.0) < 2.0 && abs(ap.y) < 9) col = vec3(0.93, 0.89, 0.77);
		}
	} else {
		// Degrau do tatame e da varanda: sombra no chão de baixo.
		int up = cw_tag(tile + ivec2(0, -1)).x;
		if ((up == 1 || up == 2) && lp.y < 5 && tag.y == 0) col *= lp.y < 3 ? 0.55 : 0.78;
		// Areia molhada junto ao mar.
		if (kind_at(tile + ivec2(0, 1)) == LIQUID && float(lp.y) > 5.0 + 4.0 * sc_noise(vec2(ap) / 8.0, 2512) + 2.0 * sin(t * 1.1 + float(ap.x) * 0.05)) col *= vec3(0.62, 0.68, 0.74);
	}
	// Beira do leito: a pedra segue úmida.
	if (kind_at(tile + ivec2(0, -1)) == WALL && float(lp.y) < 6.0 + b * 3.0) col *= lp.y < 2 ? 0.45 : 0.68;
	if (kind_at(tile + ivec2(-1, 0)) == WALL && float(lp.x) < 4.0 + b * 3.0) col *= 0.70;
	return col;
}

vec3 cw_fall(ivec2 ap, int up, float b, float t) {
	float n = sc_noise(vec2(float(ap.x) / 2.6, float(-up) / 26.0 - t * 3.4), 2513);
	float m = sc_noise(vec2(float(ap.x) / 7.0, float(-up) / 60.0 - t * 2.2), 2514);
	float v = n * 0.65 + m * 0.55 + (b - 0.5) * 0.12;
	return v > 0.74 ? CW_FOAM : (v > 0.56 ? CW_PALE : (v > 0.40 ? vec3(0.345, 0.706, 0.753) : CW_AQUA));
}

vec3 cw_wall(ivec2 ap, ivec2 tile, ivec2 lp, float t) {
	float b = sc_bayer(ap);
	int up = 99;
	ivec2 foot = tile;
	for (int k = 0; k < 4; k++) {
		if (kind_at(tile + ivec2(0, k + 1)) != WALL) {
			up = 15 - lp.y + 16 * k;
			foot.y += k;
			break;
		}
	}
	// A queda desce pelo costão do norte até a represa.
	if (tile.y < -28) {
		int fy = -449 - ap.y; // px acima do pé
		float half_ = 84.0 + 5.0 * sin(float(fy) * 0.09) + 3.0 * sin(float(fy) * 0.23 + 1.0);
		float ax = abs(float(ap.x));
		if (fy < 150 && ax < half_) {
			if (ax > half_ - 2.0) return CW_INK;
			// Pedras que partem a queda.
			float r = min(length((vec2(float(ap.x), float(fy)) - vec2(-38.0, 44.0)) / vec2(15.0, 11.0)), length((vec2(float(ap.x), float(fy)) - vec2(46.0, 82.0)) / vec2(17.0, 10.0)));
			if (r < 1.0) return r > 0.82 ? CW_INK : (float(fy) > 46.0 && r > 0.45 ? vec3(0.83, 0.71, 0.52) : vec3(0.46, 0.37, 0.31));
			return cw_fall(ap, fy, b, t);
		}
	}
	bool dam = cw_tag(foot).x == 1;
	if (up < (dam ? 32 : 60)) {
		if (dam) {
			int gate = abs(foot.x + 12) <= 2 ? 0 : (abs(foot.x - 12) <= 2 ? 1 : -1);
			if (gate >= 0) {
				// Comporta: 80 × 64 na folha, achatada para os 32 px da represa.
				vec4 st = cian_bed[gate];
				bool open = st.x >= 0.0 && st.z <= 0.0 && st.y < 2.0;
				int x = ap.x - (gate == 0 ? -224 : 160);
				int y = 63 - up * 2;
				if (open && x > 9 && x < 70 && up < 21) {
					vec3 w = cw_fall(ap, up, b, t);
					return up > 19 ? CW_INK : w;
				}
				if (st.z > 0.0 && x > 9 && x < 70 && up < 3 + int(st.z * 7.0) && sc_noise(vec2(float(ap.x) / 2.0, float(up) / 6.0 + t * 9.0), 2515) > 0.4) return CW_FOAM;
				return texelFetch(cian_house, ivec2(256 + (open || cian_level < 0.0 ? 80 : 0) + x, 64 + y), 0).rgb;
			}
			vec3 col = texelFetch(cian_house, ivec2(192 + (ap.x & 63), 64 + 63 - up - 16), 0).rgb;
			// Régua do nível: três marcas em cada lado do meio.
			int rx = abs(ap.x) - 100;
			if (rx >= 0 && rx < 18 && up > 3 && up < 30) {
				int k = (up - 4) / 9;
				int ky = (up - 4) % 9;
				if (ky < 7 && k < 3) {
					if (rx == 0 || rx == 17 || ky == 0 || ky == 6) return CW_INK;
					return cian_level > float(k) + 0.999 ? CW_PALE : (cian_level > float(k) + float(rx) / 18.0 ? CW_AQUA : CW_DEEP);
				}
			}
			if (up > 27) col = up == 31 ? CW_INK : (up == 28 ? CW_INK : vec3(0.78, 0.73, 0.60));
			return col;
		}
		int x = ap.x % 192;
		if (x < 0) x += 192;
		int y = clamp(63 - up, 0, 63);
		vec3 col = texelFetch(cian_house, ivec2(x, 64 + y), 0).rgb;
		// Pé molhado onde há água.
		if (kind_at(foot + ivec2(0, 1)) == LIQUID && up < 7) col = up < 2 ? CW_PALE : col * vec3(0.55, 0.62, 0.70);
		return col;
	}
	// Topo do costão: rocha, tufos de capim e a quina iluminada.
	bool n = kind_at(tile + ivec2(0, -1)) == WALL, w = kind_at(tile + ivec2(-1, 0)) == WALL, e = kind_at(tile + ivec2(1, 0)) == WALL;
	int d = min(min(n ? 99 : lp.y, w ? 99 : lp.x), min(e ? 99 : 15 - lp.x, up - (dam ? 32 : 60)));
	if (d < 1) return CW_INK;
	if (d < 3) return vec3(0.83, 0.71, 0.52);
	vec3 col = cw_sheet(6, ap) * 0.62;
	float grass = sc_noise(vec2(ap) / 15.0, 2516);
	if (grass > 0.50 + (b - 0.5) * 0.08) {
		col = grass > 0.66 + (b - 0.5) * 0.2 ? f_moss[2] : f_moss[1];
		if (sc_hash(ap >> 1, 2517) < 0.10) col = f_moss[3];
	}
	return col;
}
