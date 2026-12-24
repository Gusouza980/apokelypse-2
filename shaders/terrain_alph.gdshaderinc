// Ruínas de Alph (ground_style 20 de terrain.gdshader; plano 2026-12-24-johto, J3): câmaras de arenito enterradas. Lajes grandes
// gastas, areia que entra pelas frestas do teto e escorre pela parede, friso de letras Unown e luz azul das tochas.
// f_moss: arenito, 5 tons. f_litter: areia, 4 tons.
// Canal B de map_tex: 1 areia funda, 2 cofre. Canal A: claridade das tochas (AlphArt.light), lida entre tiles.
// `alph_eyes`: 0 os olhos do friso dormem; 1 estão acesos (a virada).

#include "res://shaders/alph_stone.gdshaderinc"

uniform float alph_eyes = 0.0;

const vec2 AL_DIAL[5] = vec2[5](vec2(0.0), vec2(-520.0, -392.0), vec2(520.0, -392.0), vec2(-520.0, 392.0), vec2(520.0, 392.0)); // AlphLayout.DIALS ÷ 2
const vec2 AL_AXIS[5] = vec2[5](vec2(170.0, 100.0), vec2(140.0, 90.0), vec2(140.0, 90.0), vec2(140.0, 90.0), vec2(140.0, 90.0));

float al_lamp(ivec2 t) {
	return texelFetch(map_tex, wrap_tile(t), 0).a;
}

float al_light(vec2 p) {
	vec2 q = p / 16.0 - 0.5;
	ivec2 i = ivec2(floor(q));
	vec2 f = fract(q);
	return mix(mix(al_lamp(i), al_lamp(i + ivec2(1, 0)), f.x), mix(al_lamp(i + ivec2(0, 1)), al_lamp(i + ivec2(1, 1)), f.x), f.y);
}

vec3 al_lit(vec3 col, vec2 p, float b) {
	float l = floor(clamp(al_light(p) * 5.0 + (b - 0.5) * 0.9, 0.0, 5.0)) / 5.0;
	return col * mix(vec3(0.80, 0.74, 0.78), vec3(0.76, 1.06, 1.58), l);
}

int al_zone(ivec2 tile) {
	return int(texelFetch(map_tex, wrap_tile(tile), 0).b * 255.0 + 0.5);
}

float al_deep(vec2 p) {
	vec2 q = p / 16.0 - 0.5;
	ivec2 i = ivec2(floor(q));
	vec2 f = fract(q);
	float a = al_zone(i) == 1 ? 1.0 : 0.0, c = al_zone(i + ivec2(1, 0)) == 1 ? 1.0 : 0.0;
	float d = al_zone(i + ivec2(0, 1)) == 1 ? 1.0 : 0.0, e = al_zone(i + ivec2(1, 1)) == 1 ? 1.0 : 0.0;
	return mix(mix(a, c, f.x), mix(d, e, f.x), f.y);
}

// Queda de areia: uma fresta a cada 11 colunas de tile, no alto da parede.
bool al_leak(int tx, int ty) {
	return sc_hash(ivec2(tx, ty), 2230) < 0.10;
}

vec3 al_floor(ivec2 ap, ivec2 tile, ivec2 lp, float t) {
	float b = sc_bayer(ap);
	vec2 p = vec2(ap) + 0.5;
	int zone = al_zone(tile);
	vec3 col;
	float seam = 0.0;
	float ringed = 0.0;
	if (zone == 2) { // cofre: ladrilho miúdo com o olho
		ivec2 q = ap & ivec2(15);
		col = f_moss[((ap.x >> 4) + (ap.y >> 4)) % 2 == 0 ? 3 : 2];
		float r = length(vec2(q) - 7.5);
		if (r < 5.0) col = r > 3.8 ? AL_INK * 1.6 : f_litter[r < 1.8 ? 0 : 3];
		if (q.x == 0 || q.y == 0) { col = AL_INK * 1.4; seam = 1.0; }
	} else {
		// Lajes de 64 × 40 em fiadas desencontradas; algumas partidas ao meio.
		float row = floor(p.y / 40.0);
		float u = p.x + sc_hash(ivec2(int(row), 3), 2231) * 64.0;
		float id = floor(u / 64.0);
		vec2 l = vec2(u - id * 64.0, p.y - row * 40.0);
		vec2 size = vec2(64.0, 40.0);
		float key = sc_hash(ivec2(int(id), int(row)), 2232);
		if (key > 0.55) {
			size.x = 32.0;
			key = sc_hash(ivec2(int(id) * 2 + int(l.x / 32.0), int(row)), 2233);
			l.x = mod(l.x, 32.0);
		}
		// Os dials são um disco de lajes em cunha com dois sulcos que ligam as letras.
		for (int d = 0; d < 5; d++) {
			vec2 q = p - AL_DIAL[d];
			if (abs(q.x) > AL_AXIS[d].x + 42.0 || abs(q.y) > AL_AXIS[d].y + 42.0) continue;
			float n = length(q / AL_AXIS[d]);
			float w = (n - 1.0) * AL_AXIS[d].y;
			if (abs(w) > 34.0 && w > 0.0) continue;
			ringed = 1.0;
			float a = atan(q.y / AL_AXIS[d].y, q.x / AL_AXIS[d].x) / 6.2831853 + 0.5;
			float band = w > -34.0 ? 0.0 : (w > -66.0 ? 1.0 : 2.0);
			if (band < 2.0) {
				float many = band < 1.0 ? 32.0 : 16.0;
				float cut = fract(a * many + band * 0.5);
				float arc = 6.2831853 * n * AL_AXIS[d].y / many;
				key = sc_hash(ivec2(int(floor(a * many + band * 0.5)) + 40 * d, int(band)), 2234);
				size = vec2(arc, band < 1.0 ? 68.0 : 32.0);
				l = vec2(cut * arc, band < 1.0 ? 34.0 - w : -34.0 - w);
			}
			if (abs(w - 29.0) < 1.0 || abs(w + 29.0) < 1.0) ringed = 2.0;
			if (abs(w - 27.5) < 0.6 || abs(w + 30.5) < 0.6) ringed = 3.0;
			// Friso de letras gastas na fiada de dentro.
			if (band == 1.0) {
				float g = a * 48.0;
				ivec2 c = ivec2(int(fract(g) * 6.2831853 * n * AL_AXIS[d].y / 48.0) - 1, int(-w) - 44);
				if (al_glyph(int(mod(floor(g), 8.0)), c) && sc_noise(p / 9.0, 2235) > 0.36) ringed = 4.0;
			}
		}
		vec2 e = size - l;
		seam = e.x < 1.0 || e.y < 1.0 ? 1.0 : 0.0;
		col = al_slab(ap, l, size, key, b);
		if (ringed == 2.0) { col = AL_INK * 1.3; seam = 1.0; }
		else if (ringed == 3.0) col = f_moss[4];
		else if (ringed == 4.0) col = mix(col, AL_INK, 0.62);
		// Letra solta gravada numa laje ou outra.
		if (ringed < 0.5 && key > 0.30 && key < 0.40 && size.x > 40.0) {
			ivec2 c = ivec2(floor((l - vec2(20.0, 8.0)) / 2.0));
			if (al_glyph(int(key * 797.0) % 8, c)) col = mix(col, AL_INK, 0.55);
		}
	}
	// Areia: manchas pelas juntas, lençol nas zonas fundas e monte no pé de cada parede.
	float deep = al_deep(p);
	float n = sc_fbm(p / vec2(47.0, 31.0), 2240) + deep * 0.34 + seam * 0.03 - (ringed > 0.5 ? 0.14 : 0.0) - (zone == 2 ? 0.3 : 0.0);
	float flow = 0.0;
	if (kind_at(tile + ivec2(0, -1)) == WALL) {
		n += (1.0 - float(lp.y) / 16.0) * 0.26;
		if (al_leak(tile.x, tile.y - 1)) { // onde a areia da parede chega
			float d = length(vec2(float(lp.x) - 7.5, float(lp.y) * 1.5)) / 15.0;
			n += max(0.0, 1.1 - d) * 0.9;
			flow = floor(t * 9.0);
		}
	}
	if (kind_at(tile + ivec2(-1, 0)) == WALL) n += max(0.0, 1.0 - float(lp.x) / 9.0) * 0.17;
	if (kind_at(tile + ivec2(1, 0)) == WALL) n += max(0.0, 1.0 - float(15 - lp.x) / 9.0) * 0.17;
	if (kind_at(tile + ivec2(0, 1)) == WALL) n += max(0.0, 1.0 - float(15 - lp.y) / 9.0) * 0.17;
	float edge = 0.665;
	if (n + (b - 0.5) * 0.05 > edge) {
		col = n < edge + 0.025 ? f_litter[3] : al_sand(ap, b, flow);
		seam = 0.0;
	} else if (n > edge - 0.05 && b > 0.62) col = f_litter[1];
	if (kind_at(tile + ivec2(0, -1)) == WALL && float(lp.y) < 6.0 + b * 3.0) col *= lp.y < 2 ? 0.44 : 0.68;
	if (kind_at(tile + ivec2(-1, 0)) == WALL && float(lp.x) < 4.0 + b * 3.0) col *= 0.70;
	col = al_react(ap, col, seam, b, t);
	return al_lit(col, p, b);
}

// Parede: rodapé, blocos de arenito, friso de letras e cornija; por cima, o topo do muro com areia. Em algumas colunas a areia
// escorre de uma fresta.
vec3 al_wall(ivec2 ap, ivec2 tile, ivec2 lp, float t) {
	vec2 p = vec2(ap) + 0.5;
	float b = sc_bayer(ap);
	int up = 99;
	int foot = tile.y;
	if (kind_at(tile + ivec2(0, 1)) != WALL) up = 15 - lp.y;
	else if (kind_at(tile + ivec2(0, 2)) != WALL) { up = 31 - lp.y; foot = tile.y + 1; }
	bool w = kind_at(tile + ivec2(-1, 0)) == WALL;
	bool e = kind_at(tile + ivec2(1, 0)) == WALL;
	if (up < 30) {
		vec2 at = p + vec2(0.0, float(up) * 0.8);
		if (up < 1) return AL_INK * 0.8;
		if (al_leak(tile.x, foot)) {
			float x = float(lp.x) - 7.5;
			float thin = 2.6 + 1.6 * sc_noise(vec2(floor(p.x / 2.0), (p.y - floor(t * 14.0) * 5.0) / 9.0), 2250);
			float wide = thin + max(0.0, 7.0 - float(up)) * 0.7;
			if (abs(x) < wide) {
				float grain = sc_noise(vec2(p.x / 1.6, (p.y - floor(t * 14.0) * 5.0) / 7.0), 2251);
				return al_lit(f_litter[grain > 0.62 ? 3 : (grain > 0.34 ? 2 : 1)], at, b);
			}
			if (up > 26 && abs(x) < 7.0) return AL_INK * 0.7;
		}
		float v;
		if (up > 25) v = up == 29 ? 4.4 : (up == 26 ? 0.6 : 3.4); // cornija
		else if (up < 7) v = up == 6 ? 4.0 : (up == 1 ? 1.0 : 2.7); // rodapé
		else if (up > 12 && up < 25) { // friso
			int cell = int(floor(p.x / 14.0));
			ivec2 q = ivec2(int(mod(p.x, 14.0)) - 1, 24 - up);
			int n = int(sc_hash(ivec2(cell, foot), 2252) * 8.0);
			v = 1.9 + (sc_noise(p / vec2(11.0, 5.0), 2253) - 0.5) * 1.2;
			if (up == 24) v = 0.8;
			if (al_glyph(n, q)) {
				bool lit = alph_eyes > 0.0 && sc_hash(ivec2(cell, foot), 2254) < alph_eyes * 0.55;
				if (lit) return mix(vec3(0.42, 0.20, 0.78), vec3(0.80, 0.58, 1.0), step(0.0, sin(t * 3.0 + float(cell))));
				return AL_INK * 1.15;
			}
			if (al_glyph(n, q - ivec2(1, 1))) v += 1.5;
		} else { // blocos
			float row = up < 13 ? 0.0 : 1.0;
			float u = p.x + row * 17.0;
			float l = mod(u, 34.0);
			v = 2.1 + (sc_hash(ivec2(int(floor(u / 34.0)), foot * 3 + int(row)), 2255) - 0.5) * 1.1 + (sc_noise(p / vec2(8.0, 4.0), 2256) - 0.5) * 1.2;
			if (l < 1.0) v = 0.2;
			else if (l < 2.0 || up == 12) v += 1.0;
		}
		if (!w && lp.x < 2) v += 1.0;
		if (!e && lp.x > 13) v -= 1.4;
		return al_lit(f_moss[int(clamp(floor(v + (b - 0.5) * 0.7 + 0.5), 0.0, 4.0))], at, b);
	}
	// Topo: blocos grandes na penumbra, com a quina clara de quem dá para a câmara e areia por cima.
	bool n = kind_at(tile + ivec2(0, -1)) == WALL;
	int edge = min(min(n ? 99 : lp.y, w ? 99 : lp.x), min(e ? 99 : 15 - lp.x, up - 30));
	if (edge < 1) return AL_INK;
	float open = 0.0;
	for (int k = 0; k < 8; k++) {
		ivec2 d = k < 4 ? ivec2(k % 2 == 0 ? 2 : -2, k < 2 ? 3 : -2) : (k == 4 ? ivec2(2, 0) : (k == 5 ? ivec2(-2, 0) : (k == 6 ? ivec2(0, 3) : ivec2(0, -2))));
		if (kind_at(tile + d) != WALL) open = 1.0;
	}
	float dark = open > 0.5 ? 0.62 : 0.30;
	if (edge < 3) return f_moss[3] * dark * 1.25;
	float row = floor(p.y / 24.0);
	float u = p.x + mod(row, 2.0) * 20.0;
	vec2 l = vec2(mod(u, 40.0), p.y - row * 24.0);
	float v = 1.6 + (sc_hash(ivec2(int(floor(u / 40.0)), int(row)), 2260) - 0.5) * 1.2 + (sc_noise(p / 9.0, 2261) - 0.5) * 1.3 + (b - 0.5) * 0.7;
	if (l.x < 1.0 || l.y < 1.0) v = 0.0;
	vec3 col = f_moss[int(clamp(floor(v + 0.5), 0.0, 4.0))];
	if (sc_fbm(p / vec2(43.0, 27.0), 2262) > 0.60) col = al_sand(ap, b, 0.0) * 0.86;
	return col * dark * vec3(0.94, 0.92, 1.06);
}
