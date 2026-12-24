// Ginásio de Violet (ground_style 19 de terrain.gdshader; plano 2026-12-24-johto, J2): terraços de madeira clara com beiral de telha
// violeta no alto da torre, o céu da manhã entre eles e o banco de nuvens que fecha o lugar. f_moss: madeira, 5 tons.
// Canal B de map_tex: corrida de vento (1 deitada, 2 em pé; VioletArt.zone). Canal A: o piso do tile (VioletArt.ground).

#include "res://shaders/violet_sky.gdshaderinc"

ivec2 va_info(ivec2 tile) {
	return ivec2(texelFetch(map_tex, wrap_tile(tile), 0).ba * 255.0 + 0.5);
}

// Cumulos em bolas, com a luz do noroeste. `lift`: 0 vazio, 1 cheio.
vec3 va_cumulus(vec2 p, float lift, out bool on) {
	vec2 g = p / vec2(26.0, 18.0);
	vec2 c = floor(g);
	float best = -9.0;
	vec2 to = vec2(0.0);
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			ivec2 k = ivec2(c) + ivec2(i, j);
			vec2 at = vec2(k) + 0.25 + 0.5 * vec2(sc_hash(k, 2140), sc_hash(k, 2141));
			vec2 d = g - at;
			float r = (0.62 + sc_hash(k, 2142) * 0.34) * lift;
			float h = r - length(d) + float(j) * 0.10;
			if (r > length(d) && h > best) {
				best = h;
				to = d / max(r, 0.01);
			}
		}
	}
	on = best > -8.0;
	float lit = -to.x * 0.5 - to.y * 0.9;
	return VA_CLOUD[lit > 0.62 ? 3 : (lit > 0.05 ? 2 : (lit > -0.50 ? 1 : 0))];
}

// Onde o px está na corrida: x ao longo, y a partir do eixo, z meia largura.
vec3 va_lane(ivec2 ap, ivec2 tile, ivec2 lp, int axis) {
	ivec2 side = axis == 1 ? ivec2(0, 1) : ivec2(1, 0);
	int lo = 0;
	int hi = 0;
	for (int k = 1; k < 6; k++) {
		if (va_info(tile - side * k).x != axis) break;
		lo = k;
	}
	for (int k = 1; k < 6; k++) {
		if (va_info(tile + side * k).x != axis) break;
		hi = k;
	}
	float half_w = float(lo + hi + 1) * 8.0;
	return vec3(float(axis == 1 ? ap.x : ap.y), float(lo * 16 + (axis == 1 ? lp.y : lp.x)) + 0.5 - half_w, half_w);
}

vec3 va_blow(vec3 col, ivec2 ap, ivec2 tile, ivec2 lp, int axis, float b, float t, bool sky) {
	if (axis == 0) return col;
	vec3 l = va_lane(ap, tile, lp, axis);
	bool flat_ = axis == 1;
	return va_wind(col, l.x, l.y, l.z, flat_ ? aerie_wind.x : aerie_wind.y, flat_ ? aerie_wind.z : aerie_wind.w, flat_ ? aerie_run.x : aerie_run.y, b, t, sky);
}

vec3 va_sky(ivec2 ap, ivec2 tile, ivec2 lp, float t) {
	vec2 p = vec2(ap);
	float b = sc_bayer(ap);
	for (int k = 1; k <= 3; k++) {
		if (kind_at(tile - ivec2(0, k)) != FLOOR) continue;
		int g = va_info(tile - ivec2(0, k)).y;
		float d = float(lp.y + (k - 1) * 16);
		if (g == 8) { // ninho: a palha pendurada
			float n = 5.0 + sc_hash(ivec2(ap.x >> 1, tile.x), 2143) * 9.0;
			if (d < n) return f_moss[d < 2.0 ? 2 : (sc_hash(ap, 2144) > 0.5 ? 1 : 0)] * vec3(1.0, 0.92, 0.66);
			break;
		}
		if (g >= 6) { // passarela: a testeira fina e a corda bamba por baixo
			if (d < 5.0) return d < 1.0 ? f_moss[4] : (d >= 4.0 ? VA_INK : f_moss[int(mod(p.x, 9.0)) == 0 ? 0 : 1]);
			float sag = 7.0 + abs(sin(p.x / 32.0 * 3.14159)) * 6.0;
			if (g == 6 && abs(d - sag) < 1.0) return f_moss[2];
			break;
		}
		vec3 e = va_eave(ap, d, b);
		if (e.x >= 0.0) return e;
		break;
	}
	vec3 col = va_far(p, t);
	// Beira do banco de nuvens.
	float near = 99.0;
	for (int k = 0; k < 4; k++) {
		ivec2 d = k == 0 ? ivec2(1, 0) : (k == 1 ? ivec2(-1, 0) : (k == 2 ? ivec2(0, 1) : ivec2(0, -1)));
		int e = k == 0 ? 15 - lp.x : (k == 1 ? lp.x : (k == 2 ? 15 - lp.y : lp.y));
		if (kind_at(tile + d) == WALL) near = min(near, float(e));
		else if (kind_at(tile + d * 2) == WALL) near = min(near, float(e + 16));
	}
	if (near < 32.0) {
		bool on;
		vec3 c = va_cumulus(p, 1.0 - near / 40.0, on);
		if (on) return c;
	}
	return va_blow(col, ap, tile, lp, va_info(tile).x, b, t, true);
}

vec3 va_bank(ivec2 ap, float t) {
	bool on;
	vec3 c = va_cumulus(vec2(ap), 1.0, on);
	return on ? c : VA_CLOUD[0];
}

// Rosa dos ventos do terraço do centro: anel vidrado, oito pontas e a pena de ouro no miolo.
vec3 va_rose(ivec2 ap, vec3 col) {
	vec2 p = vec2(ap) + 0.5;
	float r = length(p);
	if (r > 94.0) return col;
	float worn = sc_noise(p / 5.0, 2150);
	if (r > 86.0) {
		if (r > 92.5 || r < 87.5) return f_moss[0];
		float a = floor((atan(p.y, p.x) / 6.2831853 + 0.5) * 48.0);
		return mod(a, 4.0) < 1.0 ? vec3(0.92, 0.76, 0.42) : VA_GLAZE[worn > 0.7 ? 3 : 2];
	}
	for (int k = 0; k < 2; k++) {
		vec2 q = k == 1 ? vec2(p.x + p.y, p.y - p.x) * 0.70711 : p;
		vec2 a = abs(q);
		float far = max(a.x, a.y);
		float off = min(a.x, a.y);
		float reach = k == 0 ? 80.0 : 52.0;
		float w = far < reach * 0.22 ? far : (reach - far) * 0.28;
		if (off > w || far > reach) continue;
		if (off > w - 1.0) return f_moss[0];
		bool side = (a.x > a.y) == (q.x * q.y > 0.0);
		if (worn > 0.86) return col;
		return k == 0 ? (side ? VA_GLAZE[1] : VA_GLAZE[3]) : (side ? vec3(0.93, 0.93, 0.98) : vec3(0.72, 0.76, 0.90));
	}
	if (abs(r - 58.0) < 1.0) return VA_GLAZE[2];
	return col;
}

vec3 va_floor(ivec2 ap, ivec2 tile, ivec2 lp, float t) {
	vec2 p = vec2(ap);
	float b = sc_bayer(ap);
	ivec2 info = va_info(tile);
	int g = info.y;
	vec3 col;
	if (g == 8) { // ninho: palha trançada em volta
		vec2 w = vec2(sc_noise(p / 6.0, 2151), sc_noise(p / 6.0, 2152)) * 6.0;
		float s = mod(floor(p.x + p.y * ((((ap.x >> 3) + (ap.y >> 3)) & 1) == 0 ? 2.0 : -2.0) + w.x), 7.0);
		// Aro grosso de galhos na beira e o fundo macio, mais escuro, onde a palha deita.
		float rim = 40.0;
		for (int k = 1; k <= 2; k++) {
			if (kind_at(tile + ivec2(k, 0)) != FLOOR) rim = min(rim, float(15 - lp.x + (k - 1) * 16));
			if (kind_at(tile - ivec2(k, 0)) != FLOOR) rim = min(rim, float(lp.x + (k - 1) * 16));
			if (kind_at(tile + ivec2(0, k)) != FLOOR) rim = min(rim, float(15 - lp.y + (k - 1) * 16));
			if (kind_at(tile - ivec2(0, k)) != FLOOR) rim = min(rim, float(lp.y + (k - 1) * 16));
		}
		rim += w.y - 3.0;
		if (rim < 13.0) col = f_moss[rim > 11.5 || s < 1.0 ? 0 : (s < 4.0 ? 1 : (s < 6.0 ? 2 : 4))] * vec3(0.92, 0.76, 0.50);
		else col = f_moss[s < 1.0 ? 1 : (s < 5.0 ? 2 : 3)] * vec3(1.0, 0.90, 0.62) * (rim < 18.0 ? 0.72 : (rim < 24.0 ? 0.86 : 1.0));
	} else if (g == 3) { // espinha de peixe
		ivec2 q = ivec2(ap.x & 31, ap.y & 31);
		bool flip = ((q.x >> 4) + (q.y >> 4)) % 2 == 1;
		ivec2 l = flip ? q.yx : q;
		int row = (l.y & 15) >> 3;
		col = va_plank(ap, vec2(float(l.x & 15), float(l.y & 7)) + 0.5, vec2(16.0, 8.0), sc_hash(ivec2(ap.x >> 4, ap.y >> 4) * 2 + ivec2(row, 0), 2153), vec2(flip ? p.y : p.x, flip ? p.x : p.y));
	} else if (g == 5) { // lajota vidrada
		ivec2 q = ivec2(ap.x & 15, ap.y & 15);
		ivec2 c = ap >> 4;
		float key = sc_hash(c, 2154);
		bool dark = ((c.x + c.y) & 1) == 0;
		col = dark ? mix(VA_GLAZE[3], f_moss[3], 0.45 + key * 0.12) : f_moss[key > 0.5 ? 4 : 3];
		if (q.x == 15 || q.y == 15) col = f_moss[0];
		else if (q.x == 0 || q.y == 0) col = mix(col, vec3(1.0), 0.35);
		else if (dark && abs(q.x - 7) + abs(q.y - 7) == 4) col = VA_GLAZE[4];
		if (key > 0.93 && abs(q.x - q.y + int(sc_noise(p / 3.0, 2155) * 5.0) - 2) < 1) col = f_moss[0];
	} else if (g == 6 || g == 7) { // passarela: tábuas atravessadas e a corda dos lados
		int u = g == 6 ? ap.x : ap.y;
		int row = floor_div(u, 7);
		int m = u - row * 7;
		float key = sc_hash(ivec2(row, tile.x * (1 - (g & 1)) + tile.y * (g & 1)), 2156);
		col = f_moss[m == 6 ? 0 : (m == 0 ? 4 : (key < 0.25 ? 1 : (key > 0.8 ? 3 : 2)))];
		if (sc_noise(p / (g == 6 ? vec2(2.0, 15.0) : vec2(15.0, 2.0)), 2157) > 0.76) col *= 0.90;
	} else {
		col = va_boards(ap, g == 2);
		if (g == 1) col = va_rose(ap, col);
	}
	// Boca da corrida: tábuas caiadas de azul com as volutas de vento.
	if (info.x > 0 && g < 6) {
		vec3 l = va_lane(ap, tile, lp, info.x);
		if (sc_noise(p / vec2(7.0, 4.0), 2158) < 0.72) col = mix(col, vec3(0.600, 0.800, 0.880), 0.46);
		float wave = l.y + sin(l.x / 11.0) * 4.0;
		if (abs(mod(wave, 24.0) - 12.0) < 1.3 && mod(l.x + floor(wave / 24.0) * 19.0, 52.0) < 34.0) col = mix(col, vec3(0.98, 0.99, 1.0), 0.85);
		if (l.z - abs(l.y) < 3.0) col = l.z - abs(l.y) < 1.0 ? f_moss[0] : vec3(0.96, 0.97, 1.0);
	}
	// Penugem e palha miúda no chão: some das corridas quando venta.
	ivec2 cell = ap >> 4;
	float key = sc_hash(cell, 2160);
	if (key < 0.16 && info.x == 0) {
		vec2 l = vec2(ap - (cell << 4)) - 4.0 - 7.0 * vec2(sc_hash(cell, 2161), sc_hash(cell, 2162));
		vec2 q = key < 0.08 ? l : vec2(l.y, -l.x);
		float bow = q.y + q.x * q.x * 0.12;
		if (abs(q.x) < 3.6 && abs(bow) < 1.0) col = key < 0.05 ? VA_GLAZE[3] : vec3(1.0, 0.99, 0.96);
		else if (abs(q.x - 1.0) < 3.6 && abs(bow - 1.6) < 1.0) col *= 0.80;
	}
	// Sombra das nuvens altas e a beira: caibro vidrado nos terraços, corda nas passarelas, palha solta no ninho.
	for (int k = 0; k < 4; k++) {
		ivec2 d = k == 0 ? ivec2(1, 0) : (k == 1 ? ivec2(-1, 0) : (k == 2 ? ivec2(0, 1) : ivec2(0, -1)));
		if (kind_at(tile + d) == FLOOR) continue;
		int e = k == 0 ? 15 - lp.x : (k == 1 ? lp.x : (k == 2 ? 15 - lp.y : lp.y));
		int u = k < 2 ? ap.y : ap.x;
		if (g == 8) {
			if (float(e) < 1.0 + sc_hash(ivec2(u >> 1, k), 2163) * 3.0) col = f_moss[(u & 1) == 0 ? 1 : 0] * vec3(1.0, 0.9, 0.62);
		} else if (g >= 6) {
			if (e < 3) col = (u & 31) < 4 ? (e == 0 ? VA_INK : VA_GLAZE[(u & 31) < 2 ? 3 : 2]) : (e == 1 ? ((u & 3) < 2 ? vec3(0.93, 0.80, 0.54) : vec3(0.66, 0.50, 0.30)) : col * 0.72);
		} else if (e < 5) {
			col = e == 0 ? VA_INK : (e == 4 ? f_moss[0] : VA_GLAZE[(u % 8 + 8) % 8 == 0 ? 0 : (e == (k == 1 || k == 3 ? 1 : 3) ? 4 : 2)]);
		} else if (e < 7) col *= 0.88;
	}
	return va_blow(col, ap, tile, lp, info.x, b, t, false);
}
