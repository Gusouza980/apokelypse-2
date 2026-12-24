// Torre Sprout (ground_style 18 de terrain.gdshader; plano 2026-12-24-johto, J1): um andar da torre. Assoalho de cedro em tábuas
// largas gastas, em anéis em volta do pilar; tatames; rombos por onde se vê o andar de baixo; paredes de papel com rodapé de
// madeira. f_moss: cedro, 5 tons. f_litter: palha do tatame, 4 tons.
// Canal B de map_tex: 1 no tatame. Canal A: claridade das lanternas (SproutArt.light), lida entre tiles e deslocada com o piso.
// O piso reage à inclinação: `tower_warn` (rumo e força do aviso) faz o pó saltar das frestas; `tower_tilt` corre a luz das
// lanternas e risca o chão no rumo da queda; `tower_slide` (px já escorridos) leva folhas e papéis soltos.

#include "res://shaders/sprout_wood.gdshaderinc"

uniform float tower_ghost = 0.0; // 0 lanternas de fogo; 1 fogo-fátuo

const vec2 SP_PILLAR = vec2(0.0, -112.0); // px de arte

float sp_lamp(ivec2 t) {
	return texelFetch(map_tex, wrap_tile(t), 0).a;
}

float sp_light(vec2 p) {
	vec2 q = (p - tower_tilt * 13.0) / 16.0 - 0.5;
	ivec2 i = ivec2(floor(q));
	vec2 f = fract(q);
	return mix(mix(sp_lamp(i), sp_lamp(i + ivec2(1, 0)), f.x), mix(sp_lamp(i + ivec2(0, 1)), sp_lamp(i + ivec2(1, 1)), f.x), f.y);
}

vec3 sp_boards(ivec2 ap) {
	vec2 p = vec2(ap) + 0.5;
	vec2 c = (p - SP_PILLAR) * vec2(1.0, 1.25);
	float r = length(c);
	if (r < 124.0) {
		// Anéis de tábuas em volta do pilar, com um filete de latão no último.
		float ring = floor(r / 15.0);
		float g = r - ring * 15.0;
		float many = floor(4.0 + ring * 2.0);
		float turn = (atan(c.y, c.x) / 6.2831853 + 0.5) * many + ring * 0.37;
		float id = mod(floor(turn), many);
		float arc = 6.2831853 * r / many;
		float key = sc_hash(ivec2(int(id), int(ring)), 2003);
		if (r > 120.0) return r > 123.0 || r < 121.0 ? SP_INK * 1.5 : (sc_noise(p / 7.0, 2004) > 0.35 ? vec3(0.62, 0.45, 0.20) : f_moss[1]);
		return sp_plank(ap, vec2(fract(turn) * arc, g), vec2(arc, 15.0), key, vec2(fract(turn) * arc, g + ring * 31.0));
	}
	float row = floor(p.y / 14.0);
	float wide = 84.0 + sc_hash(ivec2(int(row), 2), 2005) * 60.0;
	float u = p.x + sc_hash(ivec2(int(row), 3), 2006) * 140.0;
	float id = floor(u / wide);
	return sp_plank(ap, vec2(u - id * wide, p.y - row * 14.0), vec2(wide, 14.0), sc_hash(ivec2(int(id), int(row)), 2007), vec2(u, p.y));
}

// Tatames de 32 × 64 em esteira alternada: trama fina, cercadura de brocado nos lados compridos.
vec3 sp_mat(ivec2 ap, ivec2 tile, ivec2 lp) {
	ivec2 q = ivec2(mod(vec2(ap), 128.0));
	bool lying = ((q.x >> 6) + (q.y >> 6)) % 2 == 0;
	ivec2 l = ivec2(q.x & 63, q.y & 63);
	ivec2 m = lying ? ivec2(l.x, l.y & 31) : ivec2(l.y, l.x & 31); // x ao longo
	float key = sc_hash(ivec2(floor(vec2(ap) / 64.0)) * 2 + ivec2(lying ? l.y >> 5 : l.x >> 5, 0), 2010);
	vec3 col = f_litter[(m.y & 1) == 0 ? 2 : 1] * (0.90 + key * 0.16);
	if ((m.x & 7) == 0) col *= 0.93;
	if (sc_noise(vec2(ap) / vec2(13.0, 8.0), 2011) > 0.72) col = mix(col, f_litter[0], 0.45);
	if (m.y < 3 || m.y > 28) {
		col = SP_GREEN[0];
		if (((m.x + (m.y > 28 ? 4 : 0)) & 7) < 2 && m.y != 0 && m.y != 31) col = SP_GREEN[1];
	}
	if (m.x == 0 || m.x == 63) col = SP_INK * 1.6;
	// Moldura de madeira do estrado.
	for (int k = 0; k < 4; k++) {
		ivec2 d = k == 0 ? ivec2(1, 0) : (k == 1 ? ivec2(-1, 0) : (k == 2 ? ivec2(0, 1) : ivec2(0, -1)));
		if (texelFetch(map_tex, wrap_tile(tile + d), 0).b > 0.001) continue;
		int e = k == 0 ? 15 - lp.x : (k == 1 ? lp.x : (k == 2 ? 15 - lp.y : lp.y));
		if (e < 3) return e == 2 ? SP_INK * 1.5 : f_moss[k == 2 || k == 0 ? 1 : 3];
	}
	return col;
}

// Raiz e musgo que subiram pelas frestas: muito a sudoeste, um pouco em volta do pilar e junto dos rombos.
vec3 sp_growth(ivec2 ap, vec3 col, float b) {
	vec2 p = vec2(ap);
	float much = max(smoothstep(-280.0, -420.0, p.x) * smoothstep(60.0, 170.0, p.y), smoothstep(190.0, 40.0, length(p - SP_PILLAR)) * 0.62);
	if (much <= 0.0) return col;
	float n = sc_fbm(p / vec2(34.0, 23.0), 2020) + much * 0.26 + (b - 0.5) * 0.08;
	float seam = abs(fract(p.y / 14.0) - 0.5) > 0.38 ? 0.05 : 0.0;
	if (n + seam > 0.80) col = SP_GREEN[n + seam > 0.90 ? (sc_hash(ap >> 1, 2021) > 0.7 ? 2 : 1) : (sc_hash(ap >> 1, 2022) > 0.5 ? 1 : 0)];
	// Radículas: fios que serpenteiam.
	float w = abs(sc_noise(p / vec2(31.0, 19.0), 2023) - 0.5);
	if (much > 0.3 && w < 0.014 * much + 0.004) col = w < 0.006 ? vec3(0.420, 0.320, 0.180) : vec3(0.170, 0.115, 0.070);
	return col;
}

vec3 sp_lit(vec3 col, vec2 p, float b) {
	float l = floor(clamp(sp_light(p) * 5.0 + (b - 0.5) * 0.9, 0.0, 5.0)) / 5.0;
	vec3 warm = mix(vec3(0.84, 0.78, 0.80), vec3(1.40, 1.20, 0.90), l);
	vec3 cold = mix(vec3(0.54, 0.55, 0.80), vec3(1.02, 1.06, 1.46), l);
	return col * mix(warm, cold, tower_ghost);
}

vec3 sp_floor(ivec2 ap, ivec2 tile, ivec2 lp, float t) {
	float b = sc_bayer(ap);
	vec2 p = vec2(ap);
	bool mat = texelFetch(map_tex, wrap_tile(tile), 0).b > 0.001;
	vec3 col = mat ? sp_mat(ap, tile, lp) : sp_growth(ap, sp_boards(ap), b);
	col = sp_litter(ap, col);
	// Sombra da parede ao norte e a oeste.
	if (kind_at(tile + ivec2(0, -1)) == WALL && float(lp.y) < 9.0 + b * 3.0) col *= lp.y < 2 ? 0.42 : 0.66;
	if (kind_at(tile + ivec2(-1, 0)) == WALL && float(lp.x) < 5.0 + b * 3.0) col *= 0.68;
	// Beira do rombo: lascas claras e a tábua que range.
	for (int k = 0; k < 4; k++) {
		ivec2 d = k == 0 ? ivec2(1, 0) : (k == 1 ? ivec2(-1, 0) : (k == 2 ? ivec2(0, 1) : ivec2(0, -1)));
		if (kind_at(tile + d) != LIQUID) continue;
		int e = k == 0 ? 15 - lp.x : (k == 1 ? lp.x : (k == 2 ? 15 - lp.y : lp.y));
		float jag = sc_hash(ivec2(k < 2 ? ap.y >> 1 : ap.x / 3, k), 2040);
		if (float(e) < 1.0 + jag * 5.0) col = mix(col, f_moss[4] * 1.25, 0.72);
		else if (float(e) < 3.0 + jag * 8.0) col *= 0.72;
	}
	col = sp_react(ap, col, b, t);
	return sp_lit(col, p, b);
}

// Rombo: tábuas quebradas, a espessura do assoalho, os barrotes e, lá embaixo, o outro andar. `hole`: ainda é tábua.
vec3 sp_gap(ivec2 ap, ivec2 tile, ivec2 lp, float t, out bool hole) {
	hole = false;
	float b = sc_bayer(ap);
	vec2 p = vec2(ap);
	bool n = kind_at(tile + ivec2(0, -1)) == FLOOR;
	bool s = kind_at(tile + ivec2(0, 1)) == FLOOR;
	bool w = kind_at(tile + ivec2(-1, 0)) == FLOOR;
	bool e = kind_at(tile + ivec2(1, 0)) == FLOOR;
	float row = floor(p.y / 14.0);
	float jw = floor(sc_hash(ivec2(int(row), tile.x), 2050) * 7.0 + sc_noise(vec2(p.y / 2.0, 3.0), 2051) * 3.0);
	float je = floor(sc_hash(ivec2(int(row), tile.x + 91), 2052) * 7.0 + sc_noise(vec2(p.y / 2.0, 9.0), 2053) * 3.0);
	float jn = floor(sc_noise(vec2(p.x / 9.0, float(tile.y)), 2054) * 4.0);
	float js = floor(sc_noise(vec2(p.x / 8.0, float(tile.y) + 40.0), 2055) * 4.0);
	if ((w && float(lp.x) < jw) || (e && float(15 - lp.x) < je) || (n && float(lp.y) < jn) || (s && float(15 - lp.y) < js)) {
		hole = true;
		bool lip = (w && float(lp.x) >= jw - 1.0) || (e && float(15 - lp.x) >= je - 1.0) || (n && float(lp.y) >= jn - 1.0) || (s && float(15 - lp.y) >= js - 1.0);
		return lip ? sp_lit(f_moss[4] * 1.3, p, b) : vec3(-1.0);
	}
	// Corte do assoalho visto de frente, na beira norte.
	if (n) {
		float d = float(lp.y) - jn;
		if (d < 6.0) return sp_lit(d < 1.0 ? f_moss[3] : (d < 4.0 ? f_moss[mod(p.x, 7.0) < 1.0 ? 0 : 1] : SP_INK), p, b);
	}
	float shade = 1.0;
	if (n) shade = clamp((float(lp.y) - 6.0) / 10.0, 0.2, 1.0);
	if (w) shade = min(shade, clamp((float(lp.x) - jw) / 9.0, 0.25, 1.0));
	// Barrotes, um nível abaixo.
	vec2 q = p + vec2(5.0, 7.0);
	float bx = mod(q.x, 48.0);
	if (bx < 8.0) return sp_lit((bx < 1.0 ? f_moss[2] : (bx > 6.0 ? SP_INK : f_moss[1])) * 0.55 * shade, p, b);
	// O outro andar: tábuas miúdas e uma lanterna acesa que balança.
	vec2 under = floor(p * 1.5) + vec2(sin(floor(t * 4.0) / 4.0 * 0.8) * 3.0, 0.0);
	float line = mod(under.y, 9.0);
	vec3 col = mix(vec3(0.060, 0.040, 0.052), vec3(0.120, 0.075, 0.062), step(1.0, line)) * (0.8 + 0.3 * sc_noise(under / vec2(30.0, 4.0), 2056));
	vec2 cell = floor(p / 88.0);
	vec2 at = (cell + 0.3 + 0.4 * vec2(sc_hash(ivec2(cell), 2057), sc_hash(ivec2(cell), 2058))) * 88.0 - tower_tilt * 9.0;
	float r = length((p - at) * vec2(1.0, 1.3));
	float glow = floor(clamp((1.0 - r / 40.0) * 4.0 + (b - 0.5), 0.0, 4.0)) / 4.0;
	col += mix(vec3(0.34, 0.17, 0.06), vec3(0.13, 0.13, 0.36), tower_ghost) * glow;
	return col * shade;
}

// Parede: rodapé, folhas de papel acesas por trás, travessa e a viga do alto; por cima, o madeirame escuro da torre.
vec3 sp_wall(ivec2 ap, ivec2 tile, ivec2 lp, float t) {
	vec2 p = vec2(ap);
	float b = sc_bayer(ap);
	int up = 99;
	if (kind_at(tile + ivec2(0, 1)) != WALL) up = 15 - lp.y;
	else if (kind_at(tile + ivec2(0, 2)) != WALL) up = 31 - lp.y;
	bool w = kind_at(tile + ivec2(-1, 0)) == WALL;
	bool e = kind_at(tile + ivec2(1, 0)) == WALL;
	if (up < 27) {
		int panel = int(mod(p.x, 48.0));
		if (up < 1) return SP_INK;
		if (up > 24) return f_moss[up == 26 ? 2 : 1] * 0.8;
		if (panel < 4 || (!w && lp.x < 3) || (!e && lp.x > 12)) return sp_lit(f_moss[panel == 0 || panel == 3 ? 0 : 1] * 1.05, p + vec2(0.0, 26.0), b);
		if (up < 8) return sp_lit(up == 7 ? f_moss[3] : (up == 1 ? SP_INK : f_moss[((panel >> 3) & 1) == 0 ? 1 : 2] * 0.9), p + vec2(0.0, 16.0), b);
		int gx = (panel - 4) % 11;
		int gy = (up - 8) % 6;
		if (gx == 10 || gy == 5) return f_moss[0] * 1.3;
		float id = floor(p.x / 48.0);
		float key = sc_hash(ivec2(int(id), tile.y), 2060);
		float cut = sc_hash(ivec2(int(floor(p.x / 48.0)) * 5 + (panel - 4) / 11, tile.y * 9 + (up - 8) / 6), 2061);
		if (cut < 0.10) return SP_INK * 1.4; // folha rasgada
		float glow = 0.62 + 0.38 * step(0.35, key) - float(up) * 0.008;
		vec3 paper = SP_PAPER[cut > 0.72 ? 2 : 1] * glow;
		// Sombra de um broto que passa do outro lado.
		if (key > 0.72) {
			vec2 q = vec2(float(panel) - 26.0 + sin(floor(t * 3.0) / 3.0 + id) * 2.0, float(up) - 9.0);
			if ((abs(q.x) < 1.0 && q.y < 9.0) || length(q - vec2(0.0, 11.0)) < 3.2 || abs(abs(q.x) - 3.5) + abs(q.y - 5.0) * 2.0 < 3.0) paper *= 0.55;
		}
		return paper * mix(vec3(1.0, 0.92, 0.78), vec3(0.56, 0.60, 0.98), tower_ghost);
	}
	// Alto da parede: caibros, com a quina clara de quem dá para o salão.
	bool n = kind_at(tile + ivec2(0, -1)) == WALL;
	int edge = min(min(n ? 99 : lp.y, w ? 99 : lp.x), min(e ? 99 : 15 - lp.x, up - 27));
	if (edge < 1) return SP_INK;
	if (edge < 3) return f_moss[2] * 0.72;
	float open = 0.0;
	for (int k = 0; k < 4; k++) {
		ivec2 d = k == 0 ? ivec2(2, 0) : (k == 1 ? ivec2(-2, 0) : (k == 2 ? ivec2(0, 3) : ivec2(0, -2)));
		if (kind_at(tile + d) != WALL) open = 1.0;
	}
	float rafter = mod(p.x, 24.0);
	float lath = mod(p.y, 40.0);
	vec3 col = f_moss[0] * 0.55;
	if (rafter < 7.0) col = f_moss[rafter < 1.0 ? 1 : 0] * 0.85;
	if (lath < 8.0) col = f_moss[lath < 1.0 ? 2 : 1] * 0.70;
	return col * (open > 0.5 ? 0.86 : 0.48);
}
