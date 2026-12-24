// Torre Sino (ground_style 30 de terrain.gdshader; plano 2026-12-24-johto, J13): pátio de cascalho penteado com caminho de pedra,
// salão de tacos em espinha com tapetes, mirante de laje vidrada; entre os andares, a fachada de portas e o telhado; em volta, a
// mata de bordos, cada vez mais embaixo. Canal B de map_tex: 16 × matéria (BellArt.M_*). Canal A: distância à peça mais perto: os
// sulcos do cascalho dão a volta nela e o musgo a cerca. Nada aqui brilha: o que se usa e o que fere é do BellMarks.

#include "res://shaders/bell_common.gdshaderinc"

int bl_m(ivec2 t) {
	return int(texelFetch(map_tex, wrap_tile(t), 0).b * 255.0 + 0.5) / 16;
}

float bl_far(vec2 p) {
	vec2 q = p / 16.0 - vec2(0.5, 0.69);
	ivec2 i = ivec2(floor(q));
	vec2 f = fract(q);
	return 127.5 * mix(mix(texelFetch(map_tex, wrap_tile(i), 0).a, texelFetch(map_tex, wrap_tile(i + ivec2(1, 0)), 0).a, f.x),
		mix(texelFetch(map_tex, wrap_tile(i + ivec2(0, 1)), 0).a, texelFetch(map_tex, wrap_tile(i + ivec2(1, 1)), 0).a, f.x), f.y);
}

bool bl_open(int m) { return m >= 1 && m <= 6; }

vec3 bl_step(ivec2 ap, ivec2 tile, ivec2 lp, float b) {
	float row = mod(float(ap.y), 6.0);
	float v = 2.6 + (sc_hash(ivec2(ap.x / 26, ap.y / 6), 2941) - 0.5) * 0.9 + (sc_noise(vec2(ap) / vec2(9.0, 2.0), 2942) - 0.5);
	vec3 col = BL_WOOD[bl_ix(v, b)];
	if (row < 1.0) col = BL_GOLD[3];
	else if (row > 4.0) col = BL_WOOD[row > 5.0 ? 0 : 1];
	bool w = !bl_open(bl_m(tile - ivec2(1, 0))) && bl_m(tile - ivec2(1, 0)) != 12;
	bool e = !bl_open(bl_m(tile + ivec2(1, 0))) && bl_m(tile + ivec2(1, 0)) != 12;
	if (w && lp.x < 6 || e && lp.x > 9) { // corrimão
		int q = w ? lp.x : 15 - lp.x;
		col = q == 0 || q == 5 ? BL_INK : BL_LACQ[q < 3 ? 4 : 2];
		if (mod(float(ap.y), 24.0) < 5.0) col = q == 0 || q == 5 ? BL_INK : BL_GOLD[q < 3 ? 4 : 2];
	}
	return col;
}

// Porta da escada: duas folhas douradas, cravos, a faixa de papel e a folha de bordo no meio.
vec3 bl_door(ivec2 ap, ivec2 tile, ivec2 lp, float b) {
	int up = bl_m(tile + ivec2(0, 1)) == 12 ? 31 - lp.y : 15 - lp.y;
	int left = 0;
	for (int k = 1; k < 10; k++) {
		if (bl_m(tile - ivec2(k, 0)) != 12) break;
		left = k;
	}
	int x = left * 16 + lp.x; // 0 a 159
	int s = x < 80 ? x : 159 - x;
	if (up < 1) return BL_INK;
	if (s < 7) return BL_LACQ[s == 0 ? 0 : (x < 80 ? 4 - s / 2 : 1 + s / 3)];
	if (up > 26) return up > 30 ? BL_INK : BL_LACQ[up > 29 ? 4 : (up > 27 ? 3 : 1)];
	if (s > 78) return BL_INK;
	int px = (s - 7) % 24;
	float v = 2.7 - float(px) * 0.03 + (sc_noise(vec2(ap) / vec2(3.0, 8.0), 2943) - 0.5) * 1.1;
	if (px == 0 || up == 1 || up == 26) v = 0.6;
	else if (px == 1 || up == 25) v = 3.9;
	if ((up == 5 || up == 6 || up == 21 || up == 22) && px % 6 > 2 && px % 6 < 5) v = up % 2 == 0 ? 4.4 : 1.0;
	vec2 q = vec2(float(x) - 79.5, float(up) - 13.0);
	float a = atan(q.y, q.x);
	float leaf = 8.0 * (0.52 + 0.48 * abs(cos(a * 2.5 - 0.785)));
	if (length(q) < leaf) return BL_MAPLE[q.x < 0.0 ? 3 : 2];
	if (length(q) < 11.0) return BL_PAPER * (length(q) > 9.6 ? 0.55 : 0.92);
	if (up > 11 && up < 16) return BL_PAPER * (up == 12 ? 0.62 : 0.88); // a faixa que sela a porta
	return BL_GOLD[bl_ix(v, b)];
}

vec3 bl_floor(ivec2 ap, ivec2 tile, ivec2 lp, float t) {
	vec2 p = vec2(ap) + 0.5;
	float b = sc_bayer(ap);
	int m = bl_m(tile);
	if (m == 6) return bl_step(ap, tile, lp, b);
	float d = bl_far(p);
	float big = sc_fbm(p / vec2(58.0, 40.0), 2950);
	float heap = clamp((big - 0.50) * 1.5, 0.0, 0.5);
	vec3 col;
	vec3 leaf;
	if (m <= 2) {
		// O caminho não segue a malha: a beira é puxada por ruído, e o musgo ocupa a faixa do lado de fora.
		vec2 w = p + (vec2(sc_noise(p / 9.0, 2945), sc_noise(p / 9.0, 2946)) - 0.5) * 15.0;
		bool path = bl_m(ivec2(floor(w / 16.0))) == 2;
		bool side = path;
		if (!path) for (int k = 0; k < 4; k++) if (bl_m(ivec2(floor((w + 3.5 * vec2(ivec2[4](ivec2(1, 0), ivec2(-1, 0), ivec2(0, 1), ivec2(0, -1))[k])) / 16.0))) == 2) side = true;
		float rag = (sc_noise(p / 5.0, 2951) - 0.5) * 9.0 + (sc_noise(p / 1.8, 2952) - 0.5) * 4.0;
		if (side || d + rag < 25.0) {
			// Pedra de passo em células tortas; a junta é musgo.
			vec2 g = floor(p / 17.0);
			float d1 = 99.0;
			float d2 = 99.0;
			vec2 best = vec2(0.0);
			vec2 off = vec2(0.0);
			if (path) for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
				vec2 c = g + vec2(float(x), float(y));
				vec2 at = (c + 0.2 + 0.6 * vec2(sc_hash(ivec2(c), 2953), sc_hash(ivec2(c), 2954))) * 17.0;
				float q = distance(p, at);
				if (q < d1) { d2 = d1; d1 = q; best = c; off = p - at; }
				else if (q < d2) d2 = q;
			}
			if (path && d2 - d1 > 2.6) {
				float v = 2.7 + (sc_hash(ivec2(best), 2955) - 0.5) * 1.6 - (off.x + off.y) * 0.07 + (sc_noise(p / vec2(4.0, 3.0), 2956) - 0.5) * 1.2;
				if (d2 - d1 < 4.0) v += off.y < 0.0 ? 0.7 : -1.0;
				col = BL_STONE[bl_ix(v, b)] * vec3(1.05, 1.0, 0.93);
			} else {
				float v = 1.7 + (sc_noise(p / vec2(3.0, 2.0), 2957) - 0.5) * 2.6 + (sc_noise(p / 9.0, 2958) - 0.5) * 1.6;
				col = BL_MOSS[bl_ix(v, b)];
				if (!side && d + rag > 23.0) col = BL_MOSS[0];
			}
			heap += 0.10;
		} else {
			// Cascalho penteado: sulcos em volta das ilhas; longe delas, linhas compridas que ondulam.
			float line = d < 88.0 ? d : p.y + 6.0 * sin(p.x / 41.0) + 3.0 * sin(p.x / 17.0 + p.y / 60.0);
			float f = fract(line / 8.0);
			float v = 2.45 + (f < 0.16 ? -1.5 : (f < 0.32 ? -0.4 : (f < 0.56 ? 0.75 : 0.0))) + (sc_hash(ap, 2959) - 0.5) * 1.0 + (big - 0.5) * 1.6;
			if (abs(d - 88.0) < 1.6) v = 1.0;
			col = BL_SAND[bl_ix(v, b)];
		}
		if (sc_fbm(p / vec2(70.0, 44.0) + vec2(t * 0.006, 0.0), 2949) + (b - 0.5) * 0.07 > 0.53) col *= vec3(1.10, 1.06, 0.97); // sol entre as copas
	} else if (m == 3) {
		col = bl_parquet(p, b);
		if (d < 21.0) col *= 0.86;
		// Cera gasta por onde se anda e a luz comprida das janelas do sul.
		float ray = mod(p.x + p.y * 0.7, 210.0);
		if (ray < 62.0 && sc_noise(p / vec2(40.0, 26.0), 2961) + (b - 0.5) * 0.12 > 0.45) col *= vec3(1.13, 1.09, 0.98);
	} else if (m == 4) {
		int n = bl_m(tile - ivec2(0, 1)) != 4 ? lp.y : 99;
		int s = bl_m(tile + ivec2(0, 1)) != 4 ? 15 - lp.y : 99;
		int w = bl_m(tile - ivec2(1, 0)) != 4 ? lp.x : 99;
		int e = bl_m(tile + ivec2(1, 0)) != 4 ? 15 - lp.x : 99;
		int edge = min(min(n, s), min(w, e));
		float v = 1.7 + (mod(float(ap.x + ap.y), 2.0) - 0.5) * 0.5 + (sc_noise(p / 13.0, 2962) - 0.5) * 1.2;
		col = BL_LACQ[bl_ix(v, b)];
		// Penas tecidas, em fileiras desencontradas.
		vec2 c = vec2(mod(p.x + mod(floor(p.y / 32.0), 2.0) * 16.0, 32.0) - 16.0, mod(p.y, 32.0) - 16.0);
		float wide = 5.0 * sin(clamp((c.y + 12.0) / 24.0, 0.0, 1.0) * 3.14);
		if (abs(c.x) < wide && abs(c.y) < 12.0) col = abs(c.x) < 0.8 ? BL_GOLD[2] : (mod(c.y + abs(c.x), 4.0) < 1.2 ? BL_LACQ[1] : BL_LACQ[3]);
		if (edge < 7) col = edge == 0 ? BL_GOLD[1] : (edge == 5 || edge == 2 ? BL_GOLD[3] : (edge < 5 ? (mod(float(ap.x + ap.y), 6.0) < 2.0 ? BL_GOLD[2] : BL_LACQ[0]) : BL_LACQ[0]));
	} else {
		col = bl_glaze(p, b);
		// Medalhão do arco-íris: sete faixas foscas entre o altar e o último sino.
		vec2 c = p - vec2(0.0, -1586.0);
		float r = length(c);
		if (r < 96.0) {
			float band = (r - 52.0) / 5.6;
			if (r > 93.0) col = BL_GOLD[2];
			else if (band >= 0.0 && band < 7.0) {
				vec3 seven[7] = vec3[7](vec3(0.42, 0.31, 0.48), vec3(0.29, 0.35, 0.52), vec3(0.27, 0.45, 0.50), vec3(0.34, 0.46, 0.33), vec3(0.62, 0.55, 0.31), vec3(0.60, 0.42, 0.28), vec3(0.52, 0.27, 0.29));
				col = seven[int(band)];
				float a = atan(c.y, c.x) * r;
				if (fract(band) < 0.17 || mod(a + floor(band) * 5.0, 11.0) < 1.0) col = BL_LACQ[0];
				else col *= 0.84 + 0.22 * sc_hash(ivec2(int(floor((a + floor(band) * 5.0) / 11.0)), int(band)), 2963);
			} else if (r < 48.0) {
				float a = atan(c.y, c.x);
				float petal = 26.0 + 18.0 * abs(cos(a * 4.0));
				col = r < 9.0 ? BL_GOLD[3] : (r < petal ? (abs(cos(a * 4.0)) > 0.985 ? BL_GOLD[2] : BL_LACQ[r < petal - 3.0 ? 3 : 4]) : BL_LACQ[1]);
			}
		}
		if (d < 18.0) col *= 0.84;
	}
	if (m != 6 && bl_leaf(p, heap, leaf)) col = leaf * (m == 5 ? 0.92 : 1.0);
	// Sombra de contato das paredes.
	int up = bl_m(tile - ivec2(0, 1));
	if (up > 6 && float(lp.y) < (up == 11 || up == 12 ? 9.0 : 4.0) + b * 3.0) col *= lp.y < 2 ? 0.55 : 0.74;
	int lf = bl_m(tile - ivec2(1, 0));
	if (lf > 6 && float(lp.x) < 4.0 + b * 3.0) col *= 0.78;
	return col;
}

// Balaústre dourado na beira dos andares de cima. `q`: px a partir do andar. `run`: px ao longo.
bool bl_rail(int q, int run, bool side, out vec3 col) {
	col = BL_INK;
	if (q > 9) return false;
	int k = ((run % 16) + 16) % 16;
	if (side) {
		if (q > 6) return false;
		col = q == 0 || q == 6 ? BL_INK : BL_GOLD[q < 3 ? 3 : 1];
		if (k < 4) col = q == 0 || q == 6 ? BL_INK : BL_LACQ[q < 3 ? 4 : 2];
		return true;
	}
	if (k < 5) { // montante com o botão
		col = k == 0 || k == 4 ? BL_INK : (q > 7 ? BL_GOLD[4] : BL_LACQ[k == 1 ? 4 : 2]);
		return true;
	}
	if (q == 7 || q == 0) return true;
	if (q == 6) { col = BL_GOLD[4]; return true; }
	if (q == 5) { col = BL_GOLD[2]; return true; }
	if (q == 1) { col = BL_GOLD[1]; return true; }
	if (q < 5 && k % 4 == 2) { col = BL_GOLD[1]; return true; }
	return false;
}

vec3 bl_wall(ivec2 ap, ivec2 tile, ivec2 lp, float t) {
	vec2 p = vec2(ap) + 0.5;
	float b = sc_bayer(ap);
	int m = bl_m(tile);
	if (m == 12) return bl_door(ap, tile, lp, b);
	if (m == 6) return bl_step(ap, tile, lp, b) * 0.72; // a escada atrás da porta fechada
	vec3 col;
	int below = bl_m(tile + ivec2(0, 1));
	int above = bl_m(tile - ivec2(0, 1));
	if (m > 7) {
		if (bl_open(above) && bl_rail(lp.y, ap.x, false, col)) return col; // beira sul do andar, vista de cima
		if (m < 10 && bl_open(below) && bl_rail(15 - lp.y, ap.x, false, col)) return col;
		if (bl_open(bl_m(tile + ivec2(1, 0))) && bl_m(tile + ivec2(1, 0)) != 6 && bl_rail(15 - lp.x, ap.y, true, col)) return col;
		if (bl_open(bl_m(tile - ivec2(1, 0))) && bl_m(tile - ivec2(1, 0)) != 6 && bl_rail(lp.x, ap.y, true, col)) return col;
	}
	if (m == 11) { // fachada: portas de papel entre colunas laqueadas
		int up = below == 11 ? 31 - lp.y : 15 - lp.y;
		int k = ((ap.x % 24) + 24) % 24;
		if (up < 1) return BL_INK;
		if (up < 6) return BL_STONE[up == 5 ? 4 : (k == 0 ? 0 : 2)];
		if (up > 27) return BL_LACQ[0];
		if (up > 23) return BL_GOLD[up == 27 ? 4 : (up == 24 ? 1 : 3)];
		if (k < 6) return k == 0 || k == 5 ? BL_INK : BL_LACQ[k == 1 ? 4 : 5 - k];
		if (k == 14 || up == 11 || up == 17 || up == 6) return BL_WOOD[1];
		if (up < 11) return BL_WOOD[bl_ix(2.4 - float(k - 6) * 0.06, b)];
		return BL_PAPER * (0.74 + 0.10 * sc_noise(p / 5.0, 2971) - float(k > 14) * 0.05);
	}
	if (m == 10) { // telhado: gomos em pé e fiadas; o beiral de ouro embaixo
		int k = ((ap.x % 8) + 8) % 8;
		int row = ((ap.y % 9) + 9) % 9;
		float v = 2.5 + (k == 0 ? -2.0 : (k == 2 ? 1.3 : (k == 6 ? -0.9 : 0.0))) - (row == 8 ? 1.3 : 0.0) + (row == 0 ? 0.7 : 0.0);
		v += (sc_hash(ivec2(ap.x / 8, ap.y / 9), 2972) - 0.5) * 0.9 + (sc_fbm(p / vec2(50.0, 30.0), 2973) - 0.5) * 1.4;
		col = BL_LACQ[bl_ix(v, b)];
		vec3 leaf;
		if (bl_leaf(p, clamp((sc_fbm(p / vec2(44.0, 22.0), 2974) - 0.47) * 1.6, 0.0, 0.4), leaf)) col = leaf;
		if (below != 10 && below != 0) {
			int q = 15 - lp.y;
			if (q < 2) col = BL_INK;
			else if (q < 7) col = k < 6 ? BL_GOLD[k == 0 || k == 5 || q == 2 ? 1 : (k < 3 ? 4 : 2)] : BL_INK;
		}
		if (above != 10 && !bl_open(above) && lp.y < 5) col = BL_GOLD[lp.y == 0 ? 0 : (lp.y < 3 ? 3 : 1)];
		if (bl_open(above) && lp.y < 16) col *= 0.62; // o andar de cima faz sombra
		if (bl_m(tile - ivec2(1, 0)) < 10 && lp.x < 5 && bl_m(tile - ivec2(1, 0)) != 6) col = BL_GOLD[lp.x < 1 ? 0 : (lp.x < 3 ? 4 : 2)];
		if (bl_m(tile + ivec2(1, 0)) < 10 && lp.x > 10 && bl_m(tile + ivec2(1, 0)) != 6) col = BL_GOLD[lp.x > 14 ? 0 : (lp.x < 13 ? 3 : 1)];
		return col;
	}
	if (m == 7) { // mata do pátio, atrás do muro baixo de capa vidrada
		int n = bl_open(above) ? lp.y : 99;
		int s = bl_open(below) ? 15 - lp.y : 99;
		int e = bl_open(bl_m(tile + ivec2(1, 0))) ? 15 - lp.x : 99;
		int w = bl_open(bl_m(tile - ivec2(1, 0))) ? lp.x : 99;
		int q = min(min(n, s), min(e, w));
		if (q < 11) {
			bool up = min(n, s) <= min(e, w);
			int run = up ? ap.x : ap.y;
			int k = ((run % 7) + 7) % 7;
			if (q == s && s < 5) return s == 0 ? BL_INK : mix(BL_SAND[4], BL_PAPER, 0.5) * (s == 1 ? 0.62 : 0.90); // a face caiada, virada para o pátio
			if (q == 0 || q == 10) return BL_INK;
			return BL_LACQ[k == 0 ? 0 : clamp(4 - abs(q - 5) / 2 - (k > 4 ? 1 : 0), 1, 4)];
		}
		col = bl_crowns(p, 46.0, b, t) * 0.92;
		if (q < 15) col *= 0.66;
		return col;
	}
	if (m == 8) { // o mesmo bosque, lá embaixo, na névoa
		col = bl_crowns(p + vec2(13.0, 7.0), 17.0, b, t) * 0.62;
		float mist = sc_fbm(p / vec2(120.0, 34.0) + vec2(t * 0.012, 0.0), 2975);
		return mix(col, vec3(0.44, 0.46, 0.52), 0.30 + 0.24 * floor(clamp((mist - 0.36) * 9.0 + b, 0.0, 3.0)) / 1.5);
	}
	// O céu do mirante: bancos de nuvem no fim da tarde.
	float n = sc_fbm(p / vec2(130.0, 30.0) + vec2(t * 0.02, 0.0), 2976);
	float puff = n + (sc_noise(p / vec2(15.0, 8.0) + vec2(t * 0.03, 0.0), 2977) - 0.5) * 0.18;
	vec3 sky[5] = vec3[5](vec3(0.235, 0.255, 0.365), vec3(0.330, 0.330, 0.430), vec3(0.455, 0.410, 0.475), vec3(0.590, 0.510, 0.520), vec3(0.715, 0.635, 0.590));
	return sky[bl_ix((puff - 0.30) * 9.0, b)];
}
