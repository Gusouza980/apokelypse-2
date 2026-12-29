// Jardim da Erika, Ginásio de Celadon (ground_style 5 de terrain.gdshader; plano 2026-12-28-celadon-visual). f_moss: gramado, 5
// tons do escuro ao claro. f_litter: cascalho escuro, médio e claro, pétala. Canal B de map_tex: distância à beira do cascalho
// (128 na beira, 25 por tile, cresce para dentro); canal A: canteiro (acima de 0,35); canal G: ambiente (0 jardim de musgo, 0,5
// gramado, 1 bosque de cerejeira). Os três por tile, interpolados aqui (CeladonLayout; sf_field, sf_cells, sf_rock e sf_lake são de
// terrain_safari.gdshaderinc). Cerca-viva e lago têm contorno próprio, que sai até 5 px de arte do quadrado do tile; a colisão
// continua no tile.

const vec3 CE_INK = vec3(0.075, 0.120, 0.095);
const vec3 CE_SHADE = vec3(0.66, 0.70, 0.74);
const vec3 CE_MOSS[5] = vec3[5](vec3(0.130, 0.235, 0.140), vec3(0.180, 0.310, 0.160), vec3(0.250, 0.400, 0.175), vec3(0.350, 0.505, 0.205), vec3(0.510, 0.635, 0.265));
const vec3 CE_HEDGE[6] = vec3[6](vec3(0.075, 0.165, 0.120), vec3(0.115, 0.240, 0.145), vec3(0.175, 0.340, 0.170), vec3(0.260, 0.455, 0.195), vec3(0.390, 0.580, 0.240), vec3(0.590, 0.735, 0.330));
const vec3 CE_STONE[5] = vec3[5](vec3(0.215, 0.235, 0.240), vec3(0.365, 0.385, 0.375), vec3(0.500, 0.510, 0.480), vec3(0.650, 0.645, 0.590), vec3(0.800, 0.785, 0.715));

// Pedras redondas encostadas: Voronoi com luz de cima-esquerda e junta escura.
vec3 ce_cobble(vec2 p, float size, int seed) {
	vec4 c = sf_cells(p / vec2(size, size * 0.8), seed);
	float lit = dot(c.zw, vec2(-0.7, -1.0)) + (c.y - 0.5) * 0.45;
	vec3 col = CE_STONE[lit > 0.30 ? 4 : (lit > 0.02 ? 3 : (lit > -0.30 ? 2 : 1))];
	if (c.y > 0.80) col = mix(col, CE_MOSS[3], 0.55);
	return c.x < 0.13 ? CE_STONE[0] : col;
}

// Cascalho rastelado: os sulcos acompanham a beira (viram ondas nas alamedas e anéis nos pátios). `inside`: px de arte da beira.
vec3 ce_gravel(ivec2 ap, float inside, float b) {
	vec2 p = vec2(ap);
	float n = sc_fbm(p / vec2(38.0, 26.0), 6401);
	float tone = n * 2.3 + 0.15 + (b - 0.5) * 0.35;
	float grain = sc_hash(ap, 6402);
	if (grain < 0.10) tone -= 1.0;
	else if (grain > 0.93) tone += 1.0;
	int i = clamp(int(floor(tone)), 0, 2);
	vec3 col = i == 0 ? mix(f_litter[0], f_litter[1], 0.55) : (i == 1 ? f_litter[1] : mix(f_litter[1], f_litter[2], 0.6));
	// Longe da beira o campo satura: ali o ancinho passou em ondas largas. O meio das alamedas é pisado, sem sulco.
	float rake = inside < 70.0 ? inside : p.y + 3.0 * sin(p.x * 0.045);
	float trod = inside > 14.0 && inside < 29.0 ? 0.0 : 0.72;
	float m = mod(rake + sc_noise(p / 11.0, 6403) * 1.4, 6.0);
	// O sulco falha onde alguém pisou.
	if (sc_noise(p / 17.0, 6404) < trod) {
		if (m < 1.2) col = mix(col, f_litter[0], 0.42);
		else if (m < 2.4) col = mix(col, f_litter[2], 0.55);
	}
	// Seixo solto, com luz e sombra.
	ivec2 c = ap >> 2;
	if (sc_hash(c, 6405) < 0.018) {
		ivec2 l = ap - c * 4;
		if (l.x >= 1 && l.x <= 2 && l.y >= 1 && l.y <= 2) col = l.y == 1 ? CE_STONE[4] : f_litter[0] * 0.72;
	}
	return col;
}

// Gramado: massas largas de cor, folha curta de ponta clara, trevo em roda e, por ambiente, musgo em almofada ou pétala caída.
vec3 ce_lawn(ivec2 ap, float land, float bed, float b) {
	vec2 p = vec2(ap);
	vec2 lick = vec2(p.x + p.y * 0.25, p.y + sc_hash(ivec2(ap.x, 3), 6411) * 5.0);
	float n = sc_fbm(lick / vec2(52.0, 32.0), 6412);
	float ragged = (b - 0.5) * 0.25 + (sc_noise(p / 8.0, 6413) - 0.5) * 0.7;
	if (land < -0.02 && land - ragged < -0.42) {
		// Musgo: colchão macio em ondas baixas, com a luz no lado de cima-esquerda de cada uma e pontinhos de broto.
		float swell = sc_noise(p / vec2(13.0, 8.0), 6414) * 0.7 + sc_noise(p / vec2(5.0, 3.5), 6415) * 0.3;
		float slope = swell - sc_noise((p - vec2(2.0, 2.5)) / vec2(13.0, 8.0), 6414) * 0.7 - sc_noise((p - vec2(2.0, 2.5)) / vec2(5.0, 3.5), 6415) * 0.3;
		float mt = 1.2 + swell * 1.7 - slope * 5.0 + n * 1.0 + (sc_hash(ap, 6425) - 0.5) * 0.9 + (b - 0.5) * 0.4;
		vec3 moss = CE_MOSS[clamp(int(floor(mt)), 0, 4)];
		ivec2 lc = ap >> ivec2(1, 0);
		float leaf = sc_hash(lc, 6416);
		if (leaf < 0.10 * smoothstep(0.50, 0.75, sc_noise(p / 15.0, 6417))) moss = leaf < 0.03 ? vec3(0.62, 0.27, 0.20) : vec3(0.40, 0.17, 0.16);
		return moss;
	}
	float tone = n * 3.4 + 0.05 - bed * 1.2;
	int off = int(sc_hash(ivec2(ap.x, 7), 6418) * 5.0);
	int cy = floor_div(ap.y + off, 5);
	int r = ap.y + off - cy * 5;
	float blade = 0.10 + 0.26 * sc_noise(p / 21.0, 6419);
	if (sc_hash(ivec2(ap.x, cy), 6420) < blade) tone += r == 0 ? 1.5 : (r < 3 ? 0.8 : (r == 4 ? -0.9 : 0.0));
	int i = clamp(int(floor(tone)), 0, 4);
	vec3 col = f_moss[i];
	// Manchas frias de trevo e quentes de grama ao sol.
	float hue = sc_fbm(lick / 74.0 + vec2(9.0, 4.0), 6421);
	if (hue > 0.60) col *= hue > 0.64 ? vec3(0.84, 1.00, 1.02) : vec3(0.92, 1.00, 1.01);
	else if (hue < 0.38) col *= hue < 0.34 ? vec3(1.20, 1.08, 0.86) : vec3(1.10, 1.04, 0.93);
	if (land > 0.02) {
		// Tapete de pétalas: montes de borda comida, mais fechados no meio do bosque. O gramado aparece entre eles.
		float heap = sc_noise(p / vec2(17.0, 9.0), 6422) * 0.62 + sc_noise(p / vec2(5.0, 3.0), 6423) * 0.38;
		float need = 1.02 - land * 0.52;
		ivec2 pc = ivec2(ap.x + (ap.y & 1), ap.y) >> ivec2(1, 0);
		float leaf = sc_hash(pc, 6424);
		if (heap > need) return leaf < 0.30 ? mix(f_litter[3], vec3(1.0, 0.97, 0.95), 0.45) : (leaf < 0.74 ? f_litter[3] : f_litter[3] * vec3(0.80, 0.66, 0.74));
		if (leaf < land * 0.16 * smoothstep(need - 0.30, need, heap)) return f_litter[3] * (leaf < 0.03 ? 1.08 : 0.92);
	}
	return col;
}

// O gramado, o cascalho e a fiada de pedra da beira. `inside`: px de arte da beira do cascalho (negativo fora).
vec3 ce_yard(ivec2 ap, vec3 field, float b) {
	vec2 p = vec2(ap);
	float inside = (field.x * 255.0 - 128.0) / 25.0 * 16.0 + (sc_noise(p / 10.0, 6431) - 0.5) * 2.4;
	float land = field.z * 2.0 - 1.0;
	if (inside < -1.0) {
		vec3 col = ce_lawn(ap, land, smoothstep(0.30, 0.55, field.y), b);
		if (inside > -3.0) col *= vec3(0.62, 0.70, 0.66); // vão entre a grama e a pedra
		return col;
	}
	if (inside < 4.6) return ce_cobble(p, 6.0, 6432);
	vec3 col = ce_gravel(ap, inside, b);
	if (inside < 7.0) col *= vec3(0.80, 0.80, 0.84); // sombra da fiada no cascalho
	if (land > 0.1) {
		ivec2 pc = ivec2(ap.x + (ap.y & 1), ap.y) >> ivec2(1, 0);
		if (sc_hash(pc, 6424) < land * 0.34 * smoothstep(0.42, 0.75, sc_noise(p / vec2(15.0, 8.0), 6433))) col = f_litter[3] * (b > 0.5 ? 1.0 : 0.88);
	}
	return col;
}

// Lago de carpas. `shore`: px de arte para dentro da margem.
vec3 ce_pond(ivec2 ap, float shore, float t) {
	vec2 p = vec2(ap);
	float b = sc_bayer(ap);
	float st = floor(t * 6.0) / 6.0;
	if (shore < 2.4) return mix(vec3(0.62, 0.80, 0.70), vec3(0.36, 0.60, 0.54), mod(floor(t * 3.0) + floor(p.x / 5.0), 7.0) < 3.0 ? 0.25 : 0.75);
	float n = sc_fbm(p / vec2(30.0, 17.0) + vec2(st * 0.03, 0.0), 6441) + (b - 0.5) * 0.10;
	vec3 deep = vec3(0.105, 0.270, 0.285);
	vec3 mid = vec3(0.150, 0.365, 0.360);
	vec3 col = shore < 6.0 ? vec3(0.255, 0.500, 0.440) : (n > 0.55 ? mid : (n > 0.36 ? mix(deep, mid, 0.45) : deep));
	if (shore < 9.0 && shore >= 6.0 && b > 0.5) col = vec3(0.205, 0.440, 0.405);
	// Reflexo do céu e das cerejeiras: traços deitados que andam em passos.
	int slide = ap.x + (ap.y & 7) * 5 + int(floor(t * 4.0)) * ((ap.y & 1) * 2 - 1);
	float dash = sc_hash(ivec2(floor_div(slide, 8), ap.y), 6442);
	if (dash < (n > 0.54 ? 0.13 : 0.025)) col = n > 0.62 ? vec3(0.86, 0.80, 0.82) : mix(col, vec3(0.62, 0.82, 0.78), 0.45);
	// Carpa: uma por bloco de 64 px, em volta do meio dele, com a sombra no fundo.
	ivec2 blk = ivec2(floor_div(ap.x, 64), floor_div(ap.y, 64));
	float kh = sc_hash(blk, 633);
	if (kh < 0.75 && shore > 5.0) {
		float a = t * (0.22 + kh * 0.3) + kh * 40.0;
		vec2 kc = vec2(blk * 64) + 32.0 + vec2(cos(a) * 17.0, sin(a) * 11.0);
		vec2 vel = normalize(vec2(-sin(a) * 17.0, cos(a) * 11.0));
		for (int k = 0; k < 2; k++) {
			vec2 q = p + 0.5 - kc - (k == 0 ? vec2(2.0, 3.0) : vec2(0.0));
			float al = dot(q, vel);
			float ac = dot(q, vec2(-vel.y, vel.x)) + sin(al * 0.5 + t * 6.0) * 0.6;
			bool body = (al / 5.5) * (al / 5.5) + (ac / 2.2) * (ac / 2.2) < 1.0;
			bool tail = al < -4.0 && al > -8.5 && abs(ac) < (-al - 3.0) * 0.55;
			if (body || tail) col = k == 0 ? col * 0.62 : (sc_noise(vec2(al, ac) / 3.0 + kh * 90.0, 6443) > 0.52 ? vec3(0.90, 0.40, 0.24) : vec3(0.97, 0.94, 0.88)) * (tail ? 0.86 : 1.0);
		}
	}
	// Ninfeias em grupos: folha com corte, luz na borda, flor clara.
	ivec2 cell = ivec2(floor_div(ap.x, 19), floor_div(ap.y, 15));
	float h = sc_hash(cell, 6444);
	if (shore > 5.0 && h < (sc_noise(vec2(cell) / 3.0, 6445) - 0.42) * 2.6) {
		vec2 q = p + 0.5 - vec2(cell) * vec2(19.0, 15.0) - vec2(6.0 + sc_hash(cell, 6446) * 7.0, 5.0 + sc_hash(cell, 6447) * 5.0);
		q.y *= 1.35;
		float rad = 3.6 + sc_hash(cell, 6448) * 2.6;
		float l = length(q);
		float notch = mod(atan(q.y, q.x) - h * 60.0, 6.2832);
		if (l < rad && notch > 0.55) {
			col = l > rad - 1.1 ? (q.y > 0.0 ? CE_HEDGE[1] : CE_HEDGE[5]) : (dot(q, vec2(-0.6, -0.8)) > 0.6 ? CE_HEDGE[4] : CE_HEDGE[3]);
			if (sc_hash(cell, 6449) < 0.35 && l < 2.5) col = l < 1.1 ? vec3(0.99, 0.82, 0.42) : (q.y < 0.0 ? vec3(1.0, 0.93, 0.95) : f_litter[3]);
		} else if (l < rad + 1.4 && q.y > 0.0) col *= 0.72;
	}
	return col;
}

// Margem: fiada de pedras grandes entre o gramado e a água.
vec3 ce_bank(ivec2 ap, float shore) {
	vec3 col = ce_cobble(vec2(ap), 9.0, 6451);
	return shore > -0.2 ? col * vec3(0.62, 0.74, 0.76) : col;
}

// true quando a cerca-viva cobre o px de arte.
bool ce_under(ivec2 ap) {
	ivec2 tile = ap >> 4;
	float foot_px;
	return kind_at(tile) == WALL && sf_rock(ap, tile, foot_px).x >= 0.0;
}

vec3 celadon_ground(ivec2 ap, ivec2 tile, ivec2 lp, float t) {
	vec2 p = vec2(ap);
	float b = sc_bayer(ap);
	vec3 field = sf_field(tile, (vec2(lp) + 0.5) / 16.0);
	float edge = -99.0;
	if (kind_at(tile + ivec2(0, -1)) == LIQUID) edge = max(edge, -float(lp.y) - 0.5);
	if (kind_at(tile + ivec2(0, 1)) == LIQUID) edge = max(edge, float(lp.y) - 15.5);
	if (kind_at(tile + ivec2(-1, 0)) == LIQUID) edge = max(edge, -float(lp.x) - 0.5);
	if (kind_at(tile + ivec2(1, 0)) == LIQUID) edge = max(edge, float(lp.x) - 15.5);
	vec3 col;
	float shore = -99.0;
	if (edge > -14.0) shore = sf_lake(p, edge);
	if (shore > 1.6) return ce_pond(ap, shore, t);
	if (shore > -5.5) col = ce_bank(ap, shore);
	else {
		col = ce_yard(ap, field, b);
		if (shore > -7.5) col *= vec3(0.62, 0.70, 0.66);
	}
	// Pé da cerca-viva: terra adubada com folha caída e a sombra, que é a própria silhueta dela deslocada para baixo e à direita.
	if (kind_at(tile + ivec2(0, -1)) == WALL || kind_at(tile + ivec2(-1, 0)) == WALL || kind_at(tile + ivec2(-1, -1)) == WALL) {
		int ragged = int(sc_hash(ap >> ivec2(1, 0), 6461) * 2.5);
		if (ce_under(ap - ivec2(0, 2 + ragged))) col = sc_hash(ap >> 1, 6462) < 0.25 ? CE_HEDGE[2] : vec3(0.235, 0.190, 0.145);
		if (ce_under(ap - ivec2(4, 7 + int(b * 2.0)))) col *= CE_SHADE;
	}
	return col;
}

// Cerca-viva podada: o alto em tufos arredondados com a luz de cima-esquerda, a cara de 15 px de folhagem que escurece até os
// galhos do pé, camélias claras em grupos. As quinas são redondas: onde a folhagem falta aparece o chão (`hole`).
vec3 celadon_hedge(ivec2 ap, ivec2 tile, ivec2 lp, out bool hole) {
	float foot_px;
	vec4 d4 = sf_rock(ap, tile, foot_px);
	float d = d4.x;
	hole = d < 0.0;
	if (hole) return vec3(0.0);
	if (d < 1.0) return CE_INK;
	float b = sc_bayer(ap);
	vec2 p = vec2(ap);
	int up = 99;
	if (kind_at(tile + ivec2(0, 1)) != WALL) up = 15 - lp.y + int(floor(foot_px));
	else if (kind_at(tile + ivec2(0, 2)) != WALL) up = 31 - lp.y + int(floor(clamp(sf_wave(ap.x, tile.y + 1), -4.5, 4.5)));
	int brow = 14 + int(sc_noise(vec2(p.x / 6.0, 3.0), 6471) * 5.0); // a crista não é reta
	float leaf = sc_hash(ivec2((ap.x + (ap.y >> 1)) / 2, ap.y >> 1), 6472);
	float tone;
	vec4 c = sf_cells((p + vec2(sc_noise(p / 4.0, 6480), sc_noise(p / 4.0, 6481)) * 5.0) / vec2(17.0, 12.0), 6473);
	if (up < brow) {
		tone = 0.7 + float(up) * 0.12 + dot(c.zw, vec2(-0.9, -1.0)) * 1.1 + (leaf - 0.5) * 1.5 + (b - 0.5) * 0.4;
		if (c.x < 0.12) tone -= 1.0;
		if (up < 3) tone = sc_hash(ivec2(ap.x >> 1, tile.y), 6474) < 0.35 ? 0.0 : -1.0;
		if (d4.z < 4.0) tone -= 0.8;
	} else {
		tone = 3.25 + dot(c.zw, vec2(-0.9, -1.3)) * 1.5 + (c.y - 0.5) * 0.5 + (leaf - 0.5) * 2.0 + (b - 0.5) * 0.4;
		if (c.x < 0.07) tone -= 0.8;
		if (up < brow + 2) tone += 1.2; // a quina do alto pega sol
		if (d < 3.2) tone += d4.z < d4.y && d4.z < d4.w ? -1.2 : 0.9;
	}
	if (tone < -0.5) return CE_INK;
	vec3 col = CE_HEDGE[clamp(int(floor(tone)), 0, 5)];
	// Camélia: roseta de 3 px, em trechos.
	ivec2 fc = ivec2(floor_div(ap.x, 15), floor_div(ap.y, 13));
	if (up > 4 && sc_hash(fc, 6475) < (sc_noise(vec2(fc) / 3.0, 6476) - 0.44) * 2.4) {
		ivec2 l = ap - fc * ivec2(15, 13) - ivec2(2 + int(sc_hash(fc, 6477) * 11.0), 2 + int(sc_hash(fc, 6478) * 9.0));
		int m = abs(l.x) + abs(l.y);
		if (m == 0) return vec3(0.98, 0.80, 0.40);
		if (m == 1 || (abs(l.x) == 1 && abs(l.y) == 1)) return l.y > 0 ? vec3(0.83, 0.72, 0.74) : vec3(0.99, 0.95, 0.92);
	}
	return col;
}

// Chão ao lado da cerca-viva: a folhagem avança sobre ele até onde a beira ondula (como safari_ledge).
vec3 celadon_eave(ivec2 ap, ivec2 tile, ivec2 lp, out bool leafy) {
	leafy = false;
	ivec2 w = tile;
	if (lp.y < 5 && kind_at(tile + ivec2(0, -1)) == WALL) w.y -= 1;
	else if (lp.y > 10 && kind_at(tile + ivec2(0, 1)) == WALL) w.y += 1;
	else if (lp.x < 5 && kind_at(tile + ivec2(-1, 0)) == WALL) w.x -= 1;
	else if (lp.x > 10 && kind_at(tile + ivec2(1, 0)) == WALL) w.x += 1;
	if (w == tile) return vec3(0.0);
	bool gone;
	vec3 col = celadon_hedge(ap, w, ap - w * 16, gone);
	leafy = !gone;
	return col;
}

// Tile de água: `d` é a distância à borda do tile. O que a margem deixa de fora são as pedras dela.
vec3 celadon_water(ivec2 ap, float d, float t) {
	float shore = sf_lake(vec2(ap), d);
	return shore > 1.6 ? ce_pond(ap, shore, t) : ce_bank(ap, shore);
}
