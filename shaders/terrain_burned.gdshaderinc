// Torre Queimada (ground_style 23 de terrain.gdshader; plano 2026-12-24-johto, J6). Tábuas carbonizadas, prateadas pela chuva, com
// a cinza varrida para os cantos e poças onde o teto abriu; no porão, laje molhada. O piso queimado corre no outro sentido e conta o
// estágio pelo desenho: inteiro, rachado, afundando (o único chão que brilha) e buraco, com a laje do porão lá embaixo.
// f_moss: madeira, 5 tons. f_litter: cinza, 4 tons.
// Canal B de map_tex: 0 tábua, 1 porão, 2 vão de portal, 16 × (estágio + 1) no piso queimado. Canal A: claridade do teto aberto.

uniform float bu_rain = 1.0;

const vec3 BU_INK = vec3(0.040, 0.043, 0.060);
const vec3 BU_CHAR[4] = vec3[4](vec3(0.055, 0.062, 0.082), vec3(0.105, 0.122, 0.152), vec3(0.176, 0.204, 0.242), vec3(0.275, 0.314, 0.357));
const vec3 BU_STONE[5] = vec3[5](vec3(0.075, 0.098, 0.135), vec3(0.130, 0.165, 0.212), vec3(0.200, 0.245, 0.298), vec3(0.290, 0.345, 0.395), vec3(0.400, 0.465, 0.510));
const vec3 BU_WET[4] = vec3[4](vec3(0.085, 0.140, 0.190), vec3(0.130, 0.225, 0.290), vec3(0.200, 0.340, 0.420), vec3(0.470, 0.640, 0.700));

int bu_code(ivec2 t) {
	return int(texelFetch(map_tex, wrap_tile(t), 0).b * 255.0 + 0.5);
}

int bu_stage(ivec2 t) {
	return bu_code(t) / 16; // 0: não é piso queimado; 1 a 4
}

float bu_sky(vec2 p) {
	vec2 q = p / 16.0 - 0.5;
	ivec2 i = ivec2(floor(q));
	vec2 f = fract(q);
	return mix(mix(texelFetch(map_tex, wrap_tile(i), 0).a, texelFetch(map_tex, wrap_tile(i + ivec2(1, 0)), 0).a, f.x),
		mix(texelFetch(map_tex, wrap_tile(i + ivec2(0, 1)), 0).a, texelFetch(map_tex, wrap_tile(i + ivec2(1, 1)), 0).a, f.x), f.y);
}

vec3 bu_lit(vec3 col, float sky, float b) {
	float l = floor(clamp(sky * 4.0 + (b - 0.5) * 0.9, 0.0, 4.0)) / 4.0;
	return col * mix(vec3(0.88, 0.89, 0.96), vec3(1.20, 1.25, 1.31), l);
}

// Px até a beira da mancha `s` (só olha os vizinhos do tile).
float bu_edge(ivec2 tile, ivec2 lp) {
	float d = 16.0;
	if (bu_stage(tile + ivec2(-1, 0)) == 0) d = min(d, float(lp.x));
	if (bu_stage(tile + ivec2(1, 0)) == 0) d = min(d, float(15 - lp.x));
	if (bu_stage(tile + ivec2(0, -1)) == 0) d = min(d, float(lp.y));
	if (bu_stage(tile + ivec2(0, 1)) == 0) d = min(d, float(15 - lp.y));
	if (bu_stage(tile + ivec2(-1, -1)) == 0) d = min(d, float(max(lp.x, lp.y)));
	if (bu_stage(tile + ivec2(1, -1)) == 0) d = min(d, float(max(15 - lp.x, lp.y)));
	if (bu_stage(tile + ivec2(-1, 1)) == 0) d = min(d, float(max(lp.x, 15 - lp.y)));
	if (bu_stage(tile + ivec2(1, 1)) == 0) d = min(d, float(max(15 - lp.x, 15 - lp.y)));
	return d;
}

// Tábuas deitadas: `p` px, 10 de largura, com o carvão rachado em blocos.
vec3 bu_plank(vec2 p, float b, int seed, float dark) {
	float row = floor(p.y / 10.0);
	float ly = p.y - row * 10.0;
	float off = sc_hash(ivec2(int(row), 3), seed) * 64.0;
	float cut = floor((p.x + off) / 58.0);
	float lx = p.x + off - cut * 58.0;
	ivec2 id = ivec2(int(cut), int(row));
	float key = sc_hash(id, seed + 1);
	float burn = sc_fbm(p / vec2(52.0, 34.0), seed + 2) + dark;
	float v = 2.7 + (key - 0.5) * 1.5 + (sc_noise(vec2(p.x / 19.0, ly / 2.0 + key * 30.0), seed + 3) - 0.5) * 1.4;
	float grain = sc_noise(vec2(p.x / 13.0 + key * 40.0, ly * 0.9), seed + 4);
	if (grain < 0.24) v -= 1.0;
	if (ly < 1.0 || lx < 1.0) v = -1.0;
	else if (ly < 2.0) v += 0.8;
	else if (ly > 8.6) v -= 0.8;
	if ((lx > 3.0 && lx < 5.0 || lx > 54.0 && lx < 56.0) && (ly > 2.0 && ly < 4.0 || ly > 6.0 && ly < 8.0)) v = 0.2; // pregos
	if (burn > 0.66 && v > 0.0) { // carvão em blocos
		vec2 c = vec2((p.x + off) / 7.0 + mod(floor(ly / 3.4), 2.0) * 0.5, ly / 3.4);
		vec2 f = fract(c);
		float k = sc_hash(ivec2(int(floor(c.x)), int(row) * 3 + int(floor(c.y))), seed + 5);
		if (f.x < 0.16 || f.y < 0.22) return BU_CHAR[2];
		v = 0.3 + k * 1.1 + (f.y < 0.5 ? 0.6 : 0.0);
		return f_moss[int(clamp(floor(v + (b - 0.5) * 0.5), 0.0, 1.0))];
	}
	return v < 0.0 ? BU_CHAR[1] : f_moss[int(clamp(floor(v + (b - 0.5) * 0.6), 0.0, 4.0))];
}

vec3 bu_flag(vec2 p, float b) {
	vec2 g = vec2(p.x + mod(floor(p.y / 18.0), 2.0) * 13.0, p.y) / vec2(27.0, 18.0);
	ivec2 id = ivec2(floor(g));
	vec2 l = fract(g) * vec2(27.0, 18.0);
	float key = sc_hash(id, 2630);
	float v = 2.2 + (key - 0.5) * 1.6 + (sc_noise(p / vec2(8.0, 5.0), 2631) - 0.5) * 1.7;
	if (l.x < 1.0 || l.y < 1.0) v = 0.0;
	else if (l.x < 2.0 || l.y < 2.0) v += 0.9;
	else if (l.x > 25.0 || l.y > 16.0) v -= 0.9;
	if (key > 0.72 && abs(l.x - 9.0 - (sc_noise(vec2(l.y / 3.0, key * 30.0), 2632) - 0.5) * 11.0) < 0.7) v = 0.3;
	return BU_STONE[int(clamp(floor(v + (b - 0.5) * 0.6), 0.0, 4.0))];
}

// Água parada com anéis de chuva. `n`: quanto dentro da poça (0 na beira).
vec3 bu_pool(vec2 p, float n, float b, float t, vec3 below) {
	if (n < 0.012) return below * 0.55;
	float v = 0.6 + sc_noise(p / vec2(19.0, 6.0), 2640) * 1.6;
	if (mod(p.x + p.y * 2.0 + sc_noise(p / 9.0, 2641) * 14.0, 47.0) < 4.0) v += 1.0;
	vec2 c = floor(p / 26.0);
	float k = sc_hash(ivec2(c), 2642);
	float u = fract(t * 0.7 + k * 9.0);
	vec2 at = (c + 0.3 + 0.4 * vec2(k, fract(k * 7.0))) * 26.0;
	float r = length((p - at) * vec2(1.0, 2.0));
	if (u < 0.6 && abs(r - u * 15.0) < 0.9) v = 3.4;
	return BU_WET[int(clamp(floor(v + (b - 0.5) * 0.5), 0.0, 3.0))];
}

vec3 bu_floor(ivec2 ap, ivec2 tile, ivec2 lp, float t) {
	float b = sc_bayer(ap);
	vec2 p = vec2(ap) + 0.5;
	int code = bu_code(tile);
	int stage = code / 16;
	bool base = tile.y > 125;
	float sky = bu_sky(p);
	vec3 col = vec3(0.0);
	if (stage > 0) {
		float rag = (sc_noise(p / 2.6, 2650) - 0.5) * 4.0;
		float edge = bu_edge(tile, lp) + rag;
		vec2 q = vec2(p.y, p.x); // tábua no outro sentido
		if (edge < 0.4) {
			col = bu_plank(p, b, 2600, 0.0);
			if (edge > -0.8) col = BU_INK;
		} else {
			// Tábua tostada: a única madeira cor de ferrugem, com o veio aberto. Diz "não aguenta" antes de rachar.
			col = bu_plank(q, b, 2660, -0.3);
			float lum = dot(col, vec3(0.3, 0.5, 0.2));
			col = mix(vec3(0.10, 0.055, 0.055), vec3(0.86, 0.60, 0.44), clamp(lum * 1.15 - 0.05, 0.0, 1.0));
			float net = min(abs(sc_noise(p / vec2(9.0, 7.0), 2651) - 0.5), abs(sc_noise(p / vec2(6.0, 11.0), 2652) - 0.5));
			if (edge < 2.4) col = f_litter[1] * (b > 0.4 ? 1.0 : 0.75); // beira de cinza: diz onde a mancha começa
			else if (stage == 2 && net < 0.045) col = net < 0.022 ? BU_INK : f_litter[3];
			else if (stage == 3) {
				// Afundando: o meio desce, as fendas mostram o fogo por baixo e batem no passo da queda.
				float sink = smoothstep(2.0, 15.0, edge);
				col *= 1.0 - 0.45 * sink;
				if (net < 0.075) col = net < 0.034 ? (mod(floor(t * 6.0), 2.0) < 1.0 ? vec3(1.0, 0.80, 0.38) : vec3(0.95, 0.46, 0.16)) : BU_INK;
				if (abs(edge - 5.0) < 0.8) col = f_litter[3];
			}
		}
		if (edge > 0.4) return bu_lit(col, max(sky, 0.35), b);
	}
	bool wn = kind_at(tile + ivec2(0, -1)) == WALL && bu_code(tile + ivec2(0, -1)) != 2;
	bool ww = kind_at(tile + ivec2(-1, 0)) == WALL && bu_code(tile + ivec2(-1, 0)) != 2;
	bool we = kind_at(tile + ivec2(1, 0)) == WALL && bu_code(tile + ivec2(1, 0)) != 2;
	bool ws = kind_at(tile + ivec2(0, 1)) == WALL && bu_code(tile + ivec2(0, 1)) != 2;
	// Poças onde a chuva entra (no porão, em todo lugar baixo).
	float wet = sc_fbm(p / vec2(43.0, 23.0), 2643) + sky * 0.035 + (base ? 0.03 : -0.05);
	// Cinza: montes longe da chuva e no pé das paredes, com a crista clara.
	float n = sc_fbm(p / vec2(47.0, 25.0), 2645) - 0.035 - sky * 0.04 - (base ? 0.09 : 0.0);
	float near = 0.0;
	if (wn) near = max(near, 1.0 - float(lp.y) / 14.0);
	if (ws) near = max(near, 1.0 - float(15 - lp.y) / 8.0);
	if (ww) near = max(near, 1.0 - float(lp.x) / 9.0);
	if (we) near = max(near, 1.0 - float(15 - lp.x) / 9.0);
	n += near * 0.20;
	bool pool = wet > 0.685 && near < 0.3;
	bool heap = !pool && n + (b - 0.5) * 0.05 > 0.60;
	if (stage == 0 && !heap && (!pool || wet < 0.697)) col = base ? bu_flag(p, b) : bu_plank(p, b, 2600, 0.0); // só onde aparece
	if (pool) {
		col = bu_pool(p, wet - 0.685, b, t, col);
	} else if (heap) {
		float slope = n - sc_fbm((p - vec2(2.0, 2.5)) / vec2(47.0, 25.0), 2645);
		float v = 1.7 + slope * 26.0 + (sc_noise(p / vec2(3.0, 2.0), 2646) - 0.5) * 1.3 - near * 0.6;
		col = f_litter[int(clamp(floor(v + (b - 0.5) * 0.7), 0.0, 3.0))];
		if (n < 0.617) col *= 0.78;
	} else if (n > 0.545 && b > 0.72) {
		col = f_litter[1]; // cinza rala entre as tábuas
	}
	if (wn && float(lp.y) < 7.0 + b * 3.0) col *= lp.y < 2 ? 0.44 : 0.68;
	if (ww && float(lp.x) < 4.0 + b * 3.0) col *= 0.70;
	return bu_lit(col, sky, b);
}

// Buraco: as tábuas partidas na beira e a laje do porão no fundo, com a parede de cima à mostra.
vec3 bu_hole(ivec2 ap, ivec2 tile, ivec2 lp, float t) {
	float b = sc_bayer(ap);
	vec2 p = vec2(ap) + 0.5;
	float tooth = sc_hash(ivec2(ap.x / 5, tile.y / 8), 2670) * 5.0;
	float side = sc_hash(ivec2(ap.y / 5, tile.x / 8), 2671) * 4.0;
	bool n = bu_stage(tile + ivec2(0, -1)) == 0;
	bool s = bu_stage(tile + ivec2(0, 1)) == 0;
	bool w = bu_stage(tile + ivec2(-1, 0)) == 0;
	bool e = bu_stage(tile + ivec2(1, 0)) == 0;
	float in_x = min(w ? float(lp.x) - side : 99.0, e ? float(15 - lp.x) - side : 99.0);
	float in_y = min(n ? float(lp.y) - tooth * 0.5 : 99.0, s ? float(15 - lp.y) - tooth : 99.0);
	if (min(in_x, in_y) < 0.0) return bu_lit(bu_plank(vec2(p.y, p.x), b, 2660, 0.10), 0.5, b);
	if (min(in_x, in_y) < 1.0) return f_litter[3];
	if (n && lp.y < 13) { // espessura do piso e a sombra embaixo
		float d = float(lp.y) - tooth * 0.5;
		if (d < 4.0) return BU_CHAR[d < 2.0 ? 3 : 1];
		if (d < 9.0 && mod(p.x, 16.0) < 5.0) return BU_CHAR[mod(p.x, 16.0) < 2.0 ? 2 : 1]; // barrotes
		return BU_INK;
	}
	vec3 deep = bu_flag(p * 1.6 + 40.0, b);
	return deep * vec3(0.24, 0.31, 0.43) * (0.8 + 0.3 * floor(sc_noise(p / 13.0 + t * 0.05, 2672) * 3.0) * 0.5);
}

vec3 bu_wall(ivec2 ap, ivec2 tile, ivec2 lp, float t) {
	vec2 p = vec2(ap) + 0.5;
	float b = sc_bayer(ap);
	if (bu_code(tile) == 2) return bu_floor(ap, tile, lp, t); // viga caída: o desenho dela é da peça
	int up = 99;
	int foot = tile.y;
	if (kind_at(tile + ivec2(0, 1)) != WALL || bu_code(tile + ivec2(0, 1)) == 2) up = 15 - lp.y;
	else if (kind_at(tile + ivec2(0, 2)) != WALL || bu_code(tile + ivec2(0, 2)) == 2) { up = 31 - lp.y; foot = tile.y + 1; }
	bool base = tile.y > 125;
	bool w = kind_at(tile + ivec2(-1, 0)) == WALL && bu_code(tile + ivec2(-1, 0)) != 2;
	bool e = kind_at(tile + ivec2(1, 0)) == WALL && bu_code(tile + ivec2(1, 0)) != 2;
	bool n = kind_at(tile + ivec2(0, -1)) == WALL && bu_code(tile + ivec2(0, -1)) != 2;
	if (base && up < 31) { // alicerce de pedra bruta, com raiz e água escorrida
		if (up < 1) return BU_INK;
		float row = floor(float(up) / 8.0);
		float u = p.x + mod(row, 2.0) * 9.0;
		float key = sc_hash(ivec2(int(floor(u / 18.0)), foot * 4 + int(row)), 2680);
		float v = 1.9 + (key - 0.5) * 1.8 + (sc_noise(p / vec2(5.0, 3.0), 2681) - 0.5) * 1.3 - float(up) * 0.018;
		if (mod(u, 18.0) < 1.0 || mod(float(up), 8.0) < 1.0) v = 0.0;
		vec3 col = BU_STONE[int(clamp(floor(v + (b - 0.5) * 0.5), 0.0, 4.0))];
		if (sc_noise(vec2(p.x / 3.0, float(foot)), 2682) > 0.80) col = BU_WET[mod(p.y + t * 14.0, 9.0) < 2.0 ? 3 : 1];
		return bu_lit(col, bu_sky(p + vec2(0.0, float(up) + 6.0)), b);
	}
	if (up < 31) {
		// Fachada: esteios de carvão de 16 em 16 e, entre eles, reboco claro lambido pelo fogo de baixo para cima; o alto é
		// irregular, e por cima dele só há céu.
		if (up < 1) return BU_INK * 0.8;
		float jag = 19.0 + floor(sc_noise(vec2(p.x / 4.0, float(foot)), 2683) * 13.0);
		int x = lp.x;
		bool post = (tile.x & 1) == 0 && x < 6;
		if (post) jag += 6.0;
		vec3 col;
		if (float(up) > jag) {
			// Atrás: a noite, com o esqueleto da torre.
			float g = sc_noise(p / vec2(23.0, 9.0), 2684);
			col = g > 0.5 ? vec3(0.085, 0.105, 0.150) : vec3(0.062, 0.076, 0.115);
			if (mod(p.x + float(up) * 0.7, 31.0) < 3.0) col = BU_INK;
			if (float(up) < jag + 1.0) col = BU_CHAR[3];
			return col;
		}
		if (post) {
			vec2 c = vec2(float(x) / 3.0, float(up) / 5.0);
			float k = sc_hash(ivec2(int(floor(c.x)) + tile.x * 2, int(floor(c.y)) + foot * 7), 2685);
			col = BU_CHAR[int(clamp(floor((fract(c.y) < 0.2 ? 0.0 : 1.3 + k * 1.2) + (x < 2 ? 1.0 : (x > 4 ? -1.0 : 0.0))), 0.0, 3.0))];
		} else if (up < 4 || (up > 13 && up < 17)) {
			col = BU_CHAR[up == 3 || up == 16 ? 3 : (up == 1 || up == 14 ? 0 : 1)];
		} else {
			float smoke = sc_noise(vec2(p.x / 11.0, float(up) / 9.0 + float(foot)), 2686) * 0.8 + float(up) * 0.017;
			float v = 3.6 - smoothstep(0.46, 0.70, smoke + (b - 0.5) * 0.12) * 3.4 + (sc_noise(p / 4.0, 2687) - 0.5) * 0.9;
			col = v > 0.7 ? f_litter[int(clamp(floor(v), 0.0, 3.0))] * vec3(1.0, 0.97, 0.90) : BU_CHAR[1];
			float crack = sc_noise(p / vec2(5.0, 7.0), 2688);
			if (abs(crack - 0.5) < 0.03) col *= 0.55;
			if (crack > 0.80) col = mod(p.x + p.y, 4.0) < 1.0 ? BU_CHAR[2] : BU_CHAR[0]; // ripas à mostra
		}
		return bu_lit(col, bu_sky(p + vec2(0.0, float(up) + 6.0)), b);
	}
	// Topo.
	int edge = min(min(n ? 99 : lp.y, w ? 99 : lp.x), min(e ? 99 : 15 - lp.x, up - 31));
	if (edge < 1) return BU_INK * 0.8;
	if (edge < 4) return base ? BU_STONE[edge == 1 ? 3 : (edge == 2 ? 2 : 0)] : BU_CHAR[edge == 1 ? 3 : (edge == 2 ? 2 : 0)];
	bool thin = !(w && e && n && up > 60 && kind_at(tile + ivec2(-2, 0)) == WALL && kind_at(tile + ivec2(2, 0)) == WALL);
	if (thin && !base) return bu_lit(bu_plank(w && e ? p : p.yx, b, 2690, 0.16), 0.35, b); // a viga de cima da parede
	// Fora da torre: a noite sob a chuva.
	float v = sc_noise(p / vec2(31.0, 13.0), 2691) + (b - 0.5) * 0.10;
	vec3 col = v > 0.62 ? vec3(0.085, 0.105, 0.150) : (v > 0.40 ? vec3(0.062, 0.076, 0.115) : vec3(0.044, 0.052, 0.082));
	if (!base && mod(p.y * 0.5 + p.x + t * -90.0, 53.0) < 1.0 && mod(p.y + t * 160.0, 37.0) < 9.0) col = vec3(0.16, 0.21, 0.29) * bu_rain;
	return col;
}
