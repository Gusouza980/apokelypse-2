// Zona Safari (ground_style 15 de terrain.gdshader): savana ao fim da tarde. f_moss: capim seco, 5 tons do escuro ao claro.
// f_litter: terra vermelha escura, terra vermelha clara, barro seco, água. Canal B de map_tex: trilha (1 no eixo); canal A:
// capinzal (acima de 0,5); canal G: ambiente (0 beira do lago, 0,5 savana, 1 mata alta). Os três por tile, interpolados aqui
// (SafariLayout). Barranco e lago têm contorno próprio, que sai até 5 px de arte do quadrado do tile para os dois lados: a
// colisão continua no tile, e o pé do jogador (raio de 6 px de arte) nunca chega a pisar no que passa da linha.

const vec3 SF_INK = vec3(0.115, 0.07, 0.065);
const vec3 SF_DUSK = vec3(0.66, 0.56, 0.68); // sombra violeta do fim da tarde
const vec3 SF_WOOD[5] = vec3[5](vec3(0.078, 0.150, 0.118), vec3(0.118, 0.212, 0.145), vec3(0.170, 0.290, 0.170), vec3(0.245, 0.385, 0.200), vec3(0.385, 0.520, 0.250));
const vec3 SF_LUSH[5] = vec3[5](vec3(0.262, 0.318, 0.140), vec3(0.355, 0.430, 0.172), vec3(0.455, 0.535, 0.205), vec3(0.568, 0.640, 0.258), vec3(0.720, 0.745, 0.370));

vec3 sf_field(ivec2 tile, vec2 u) {
	// Interpolação entre centros de tile: a trilha faz curva em vez de degrau.
	vec2 g = u - 0.5;
	ivec2 o = ivec2(floor(g));
	vec2 f = g - vec2(o);
	ivec2 a = tile + o;
	vec3 v00 = texelFetch(map_tex, wrap_tile(a), 0).bag;
	vec3 v10 = texelFetch(map_tex, wrap_tile(a + ivec2(1, 0)), 0).bag;
	vec3 v01 = texelFetch(map_tex, wrap_tile(a + ivec2(0, 1)), 0).bag;
	vec3 v11 = texelFetch(map_tex, wrap_tile(a + ivec2(1, 1)), 0).bag;
	return mix(mix(v00, v10, f.x), mix(v01, v11, f.x), f.y);
}

// Ondulação do contorno do barranco ao longo de uma linha de tiles (px de arte, -5 a 5): curva larga e dente miúdo.
float sf_wave(int along, int line) {
	vec2 q = vec2(float(along), float(line) * 37.0);
	return (sc_noise(q / vec2(13.0, 1.0), 1560) - 0.5) * 11.0 + (sc_noise(q / vec2(3.0, 1.0), 1561) - 0.5) * 3.0;
}

// Quanto o ponto está dentro da rocha do tile de muro `w` (px de arte; negativo fora). As quatro bordas ondulam e as quinas
// são redondas. `foot`: deslocamento da beira de baixo nesta coluna, para a cara do barranco descer junto. x = distância,
// y e z = distância às beiras oeste e leste, w = à do norte.
vec4 sf_rock(ivec2 ap, ivec2 w, out float foot) {
	vec2 q = vec2(ap - w * 16) + 0.5;
	foot = clamp(sf_wave(ap.x, w.y), -4.5, 4.5);
	float dn = kind_at(w + ivec2(0, -1)) == WALL ? 99.0 : q.y + clamp(sf_wave(ap.x, w.y + 511), -4.0, 4.5);
	float ds = kind_at(w + ivec2(0, 1)) == WALL ? 99.0 : 16.0 - q.y + foot;
	float dw = kind_at(w + ivec2(-1, 0)) == WALL ? 99.0 : q.x + clamp(sf_wave(ap.y, w.x + 1023), -4.5, 4.5);
	float de = kind_at(w + ivec2(1, 0)) == WALL ? 99.0 : 16.0 - q.x + clamp(sf_wave(ap.y, w.x + 2047), -4.5, 4.5);
	float d = min(min(dn, ds), min(dw, de));
	const float R = 11.0;
	vec2 k = vec2(min(dw, de), min(dn, ds));
	if (k.x < R && k.y < R) d = min(d, R - length(vec2(R) - k));
	return vec4(d, dw, de, dn);
}

// Margem do lago: quanto o ponto está dentro da água (px de arte). Segue o campo contínuo que faz o lago (WorldGen), preso a
// 5 px do quadrado do tile. `edge`: distância à borda do tile de água, positiva dentro dele.
float sf_lake(vec2 p, float edge) {
	float far = length(p / 16.0);
	float rim = 0.04 + 0.23 * clamp((far - 9.0) / 8.0, 0.0, 1.0);
	float deep = (rim + 0.004 - sc_fbm((p / 16.0 - 0.5) / 13.0, 102)) * 330.0;
	return clamp(deep, edge - 7.0, edge + 4.5) + (sc_noise(p / 9.0, 1550) - 0.5) * 5.0 + (sc_noise(p / 3.0, 1551) - 0.5) * 2.4;
}

// Terra batida: placas de poeira em três tons, grumos e pegadas de casco. `worn`: 0 na beira, 1 no meio da trilha.
vec3 sf_earth(ivec2 ap, float b, float worn) {
	vec2 p = vec2(ap);
	float n = sc_fbm(p / vec2(34.0, 22.0), 1510);
	float tone = n * 3.0 - 0.45 + worn * 0.55 + (b - 0.5) * 0.45 + (sc_hash(ap >> 1, 1511) - 0.5) * 0.5;
	int i = clamp(int(floor(tone)), 0, 3);
	vec3 col = i == 0 ? f_litter[0] : (i == 1 ? mix(f_litter[0], f_litter[1], 0.5) : (i == 2 ? f_litter[1] : mix(f_litter[1], f_litter[2], 0.42)));
	// Pedrisco com luz em cima e sombra embaixo.
	ivec2 c = ap >> 2;
	if (sc_hash(c, 1512) < 0.035) {
		ivec2 l = ap - c * 4;
		if (l.x >= 1 && l.x <= 2) col = l.y == 1 ? f_litter[2] : (l.y == 2 ? f_litter[0] * 0.6 : col);
	}
	// Casco fendido: duas gotas lado a lado, apontadas para um de quatro lados, com o lábio de terra empurrado.
	ivec2 hc = ivec2(floor_div(ap.x + floor_div(ap.y, 14) * 5, 15), floor_div(ap.y, 14));
	float hk = sc_hash(hc, 1513);
	// As marcas vêm em passadas: trechos pisados e trechos lisos.
	if (hk < (sc_noise(p / 27.0, 1517) - 0.42) * 1.5) {
		ivec2 l = ap + ivec2(hc.y * 5, 0) - hc * ivec2(15, 14) - ivec2(int(sc_hash(hc, 1514) * 10.0), int(sc_hash(hc, 1515) * 9.0));
		if (sc_noise(p / 60.0, 1516) > 0.5) l = l.yx;
		if (l.x >= 0 && l.x <= 4 && l.y >= 0 && l.y <= 4 && l.x != 2) {
			if (l.y == 4) return mix(col, f_litter[2], 0.28);
			bool tip = l.y == 0 && (l.x == 0 || l.x == 4);
			if (!tip) return col * (l.y == 3 ? 0.74 : 0.58);
		}
	}
	return col;
}

// Barro da margem: placas rachadas de borda levantada; perto da água fica molhado e liso. v: 0 na água, 1 onde acaba.
// Células irregulares (Voronoi): x = folga até a vizinha, y = chave da célula, zw = posição dentro dela.
vec4 sf_cells(vec2 p, int seed) {
	vec2 cell = floor(p);
	float d1 = 9.0;
	float d2 = 9.0;
	vec2 who = vec2(0.0);
	vec2 off = vec2(0.0);
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 c = cell + vec2(float(i), float(j));
			vec2 o = c + 0.1 + 0.8 * vec2(sc_hash(ivec2(c), seed), sc_hash(ivec2(c), seed + 1));
			vec2 v = p - o;
			float d = dot(v, v);
			if (d < d1) {
				d2 = d1;
				d1 = d;
				who = c;
				off = v;
			} else if (d < d2) d2 = d;
		}
	}
	return vec4(sqrt(d2) - sqrt(d1), sc_hash(ivec2(who), seed + 2), off);
}

vec3 sf_mud(ivec2 ap, float b, float v) {
	// As placas são grandes no barro seco e se partem em lascas perto da beira do capim.
	vec4 c = sf_cells(vec2(ap) / vec2(11.0, 8.0), 1520);
	vec3 dry = mix(f_litter[1], f_litter[2], 0.62 + floor(c.y * 3.0) * 0.15);
	vec3 col = dry;
	float crack = 0.05 + v * 0.05;
	if (c.x < crack) col = f_litter[0] * 0.82;
	else if (c.x < crack + 0.13) col = dot(c.zw, vec2(-0.6, -0.8)) > 0.0 ? dry * 1.12 : dry * 0.84;
	else if (sc_hash(ap >> 1, 1523) < 0.10) col = dry * 0.92;
	if (v > 0.72 && sc_noise(vec2(ap) / 5.0, 1524) > 0.55) col = mix(col, f_litter[1], 0.7); // poeira por cima
	if (v < 0.40 + (b - 0.5) * 0.14) {
		// Barro mole: escuro, com a rachadura ainda fechando e um fio de brilho.
		col = mix(f_litter[0] * 0.80, f_litter[1] * 0.92, v * 1.9);
		if (c.x < 0.05) col *= 0.82;
		else if (v < 0.22 && c.x < 0.12 && c.w < 0.0) col = mix(col, f_litter[2], 0.35);
	}
	return col;
}

// `land`: -1 beira do lago (capim verde e vivo), 0 savana, 1 mata (mato escuro com folha caída).
vec3 sf_straw(ivec2 ap, float t, float dense, float land) {
	vec2 p = vec2(ap);
	float b = sc_bayer(ap);
	// Massas largas de cor, com a borda desfiada na direção das lâminas.
	vec2 lick = vec2(p.x + p.y * 0.35, p.y + sc_hash(ivec2(ap.x + (ap.y >> 1), 3), 1506) * 7.0);
	float n = sc_fbm(lick / vec2(46.0, 26.0), 1501);
	float tone = n * 3.2 - 0.05 - dense * 1.7;
	// Palha deitada pelo vento: traços de 4 a 6 px, inclinados, de ponta clara e pé escuro; fora deles o tom é chapado.
	int lean = ap.x + (ap.y >> 1);
	int off = int(sc_hash(ivec2(lean, 7), 1503) * 6.0);
	int cy = floor_div(ap.y + off, 6);
	int r = ap.y + off - cy * 6;
	float bl = sc_hash(ivec2(lean, cy), 1504);
	float thick = 0.10 + 0.24 * sc_noise(p / 19.0, 1507);
	if (bl < thick) tone += r == 0 ? 1.7 : (r < 3 ? 1.0 : (r == 5 ? -1.0 : 0.0));
	int i = clamp(int(floor(tone)), 0, 4);
	float edge = land + sign(land) * ((b - 0.5) * 0.3 + (sc_noise(p / 8.0, 1508) - 0.5) * 0.7);
	if (land > 0.02 && edge > 0.5) {
		vec3 wood = SF_WOOD[clamp(i - (dense > 0.5 ? 1 : 0), 0, 4)];
		// Folha caída: pares de pixels em três tons de ferrugem, mais juntos ao pé das árvores.
		ivec2 lc = ivec2(ap.x + (ap.y & 1), ap.y) >> ivec2(1, 0);
		float leaf = sc_hash(lc, 1571);
		if (leaf < 0.05 + 0.13 * smoothstep(0.52, 0.68, sc_noise(p / 13.0, 1572))) wood = leaf < 0.03 ? vec3(0.52, 0.27, 0.15) : (leaf < 0.08 ? vec3(0.37, 0.22, 0.13) : vec3(0.25, 0.16, 0.11));
		// Réstia de sol que passa pela copa.
		float ray = sc_noise(vec2(p.x - p.y * 0.6, p.y) / vec2(15.0, 10.0), 1573);
		if (ray > 0.80 && b < 0.72) wood *= vec3(1.55, 1.42, 1.02);
		return wood;
	}
	vec3 col = land < -0.02 && edge < -0.5 ? SF_LUSH[i] : f_moss[i];
	if (land < -0.02 && edge < -0.5) return col;
	// Manchas ainda verdes, oliva, onde o lençol de água é raso.
	float green = sc_fbm(lick / 80.0 + vec2(11.0, 5.0), 1505);
	if (green > 0.66) col *= vec3(0.80, 0.93, 0.80);
	else if (green > 0.63) col *= vec3(0.90, 0.97, 0.90);
	return col;
}

// Lago raso e turvo: faixas de céu dourado que andam em passos, espuma parada na linha e mato afogado. `shore`: px de arte para
// dentro da margem.
vec3 sf_pond(ivec2 ap, float shore, float t) {
	float b = sc_bayer(ap);
	vec2 p = vec2(ap);
	float step_t = floor(t * 5.0);
	if (shore < 2.7) return mix(f_litter[3], f_litter[2], mod(step_t + floor(p.x / 5.0), 7.0) < 3.0 ? 0.75 : 0.4);
	float n = sc_fbm(p / vec2(30.0, 15.0) + vec2(step_t * 0.012, 0.0), 1551) + (b - 0.5) * 0.12;
	vec3 col = f_litter[3] * (shore < 6.0 ? 0.98 : (n > 0.56 ? 0.88 : (n > 0.40 ? 0.74 : 0.62)));
	if (shore < 6.0 && b > 0.5) col = mix(col, f_litter[0], 0.35);
	int slide = ap.x + (ap.y & 7) * 5 + int(step_t) * ((ap.y & 1) * 2 - 1);
	float dash = sc_hash(ivec2(floor_div(slide, 9), ap.y), 1552);
	if (dash < (n > 0.54 ? 0.15 : 0.03)) col = n > 0.60 ? vec3(0.98, 0.80, 0.46) : mix(f_litter[3], vec3(0.93, 0.66, 0.40), 0.45);
	return col;
}

vec3 safari_ground(ivec2 ap, ivec2 tile, ivec2 lp, float t) {
	vec2 p = vec2(ap);
	float b = sc_bayer(ap);
	// O campo é lido num ponto deslocado por um ruído largo: a beira da trilha e dos ambientes serpenteia, sem reta de tile.
	ivec2 off = ap + ivec2((vec2(sc_noise(p / 21.0, 1580), sc_noise(p / 17.0, 1581)) - 0.5) * 30.0);
	ivec2 ot = off >> 4;
	vec3 field = sf_field(ot, (vec2(off - ot * 16) + 0.5) / 16.0);
	float land = field.z * 2.0 - 1.0;
	float ragged = sc_noise(p / 7.0, 1530) * 0.6 + sc_noise(p / 2.6, 1531) * 0.4 - 0.5;
	// Terra: o eixo das trilhas, clareiras do ruído largo e o terreiro da chegada.
	float bare = field.x * 1.5 - 0.62;
	bare = max(bare, (sc_fbm(p / 104.0, 304) - 0.62) * 5.0);
	bare = max(bare, (8.4 - length(p + 0.5) / 16.0) * 0.32);
	bare += ragged * 0.62;
	vec3 col;
	if (bare > 0.0) {
		col = sf_earth(ap, b, clamp(bare * 1.2, 0.0, 1.0));
		if (land + (b - 0.5) * 0.3 > 0.45) {
			// Terra da mata: úmida, escura, com folha pisada.
			col *= vec3(0.66, 0.70, 0.76);
			if (sc_hash(ivec2(ap.x >> 1, ap.y), 1574) < 0.05) col = vec3(0.42, 0.23, 0.14);
		}
		// O capim ainda resiste na beira: tufos ralos sobre a terra.
		if (bare < 0.13 && sc_hash(ivec2(ap.x, ap.y >> 2), 1532) < 0.42) col = land > 0.5 ? SF_WOOD[(ap.y & 3) == 0 ? 3 : 1] : f_moss[(ap.y & 3) == 0 ? 3 : 1];
	} else {
		col = sf_straw(ap, t, smoothstep(0.42, 0.62, field.y + ragged * 0.2), land);
		if (bare > -0.10 && land < 0.5) col = mix(col, f_litter[1], b > 0.5 ? 0.5 : 0.2); // poeira que a trilha joga no capim
	}
	// Barro em volta da água: o mesmo campo que faz o lago (WorldGen._raw_terrain), com o limiar um pouco acima.
	float far = length(vec2(tile));
	float rim = 0.04 + 0.23 * clamp((far - 9.0) / 8.0, 0.0, 1.0);
	float wet = (sc_fbm((p / 16.0 - 0.5) / 13.0, 102) - rim) / (0.062 + 0.016 * max(0.0, -land));
	if (wet < 1.25) {
		// A água passa um pouco da linha do tile.
		float edge = -99.0;
		if (kind_at(tile + ivec2(0, -1)) == LIQUID) edge = max(edge, -float(lp.y) - 0.5);
		if (kind_at(tile + ivec2(0, 1)) == LIQUID) edge = max(edge, float(lp.y) - 15.5);
		if (kind_at(tile + ivec2(-1, 0)) == LIQUID) edge = max(edge, -float(lp.x) - 0.5);
		if (kind_at(tile + ivec2(1, 0)) == LIQUID) edge = max(edge, float(lp.x) - 15.5);
		if (edge > -9.0) {
			float shore = sf_lake(p, edge);
			if (shore > 1.6) return sf_pond(ap, shore, t);
		}
		float v = wet + ragged * 0.34;
		if (v < 1.0) col = sf_mud(ap, b, clamp(v, 0.0, 1.0));
		else if (v < 1.12) col = mix(col, f_litter[2], b > 0.4 ? 0.55 : 0.2);
	}
	// Pé do barranco: terra lavada, blocos caídos e a sombra comprida, tudo a partir da beira ondulada da rocha.
	float s = 0.0;
	if (kind_at(tile + ivec2(0, -1)) == WALL) {
		float foot = clamp(sf_wave(ap.x, tile.y - 1), -4.5, 4.5);
		float ends = 0.0;
		if (kind_at(tile + ivec2(-1, -1)) != WALL) ends = max(ends, 7.0 - float(lp.x));
		if (kind_at(tile + ivec2(1, -1)) != WALL) ends = max(ends, float(lp.x) - 9.0);
		float below = float(lp.y) - foot;
		float fall = below + ragged * 7.0 + ends;
		if (fall < 7.0) col = mix(col, f_litter[1] * (fall < 3.0 ? 0.72 : 0.95), fall < 5.0 ? 0.85 : 0.5);
		ivec2 rc = ivec2(floor_div(ap.x, 13), tile.y);
		float rk = sc_hash(rc, 1533);
		float size = 2.0 + rk * 5.0;
		vec2 r = vec2(ap - ivec2(rc.x * 13, tile.y * 16)) - vec2(4.0 + rk * 9.0, 4.0 + sc_hash(rc, 1534) * 6.0);
		float rr = length(r * vec2(1.0, 1.45)) + (sc_hash(ap, 1535) - 0.5) * 0.5;
		if (rk < 0.5 && rr < size) col = rr > size - 1.0 && r.y > 0.0 ? SF_INK * 1.3 : (r.y - r.x * 0.4 < -0.6 ? f_litter[1] * 1.26 : f_litter[1] * 0.80);
		if (below < 9.0 + ragged * 6.0 - b * 2.0 - ends) s = 1.0;
	}
	if (kind_at(tile + ivec2(-1, 0)) == WALL && float(lp.x) - clamp(sf_wave(ap.y, tile.x + 2046), -4.5, 4.5) < 6.0 + ragged * 5.0 - b * 2.0) s = 1.0;
	else if (kind_at(tile + ivec2(-1, -1)) == WALL && float(lp.x + lp.y) < 8.0 + ragged * 9.0 - b * 2.0) s = 1.0;
	return col * mix(vec3(1.0), SF_DUSK, s);
}

// Barranco de arenito: o alto é chão de capim seco com lajes à mostra; a cara, 15 px de estratos vermelhos em blocos. A
// borda é roída e as quinas são redondas: onde a rocha falta aparece o chão (`hole`).
vec3 safari_wall(ivec2 ap, ivec2 tile, ivec2 lp, float t, out bool hole) {
	hole = false;
	float foot_px;
	vec4 rock_d = sf_rock(ap, tile, foot_px);
	float d = rock_d.x;
	if (d < 0.0) {
		hole = true;
		return vec3(0.0);
	}
	bool s = kind_at(tile + ivec2(0, 1)) == WALL;
	float dw = rock_d.y;
	float de = rock_d.z;
	float dn = rock_d.w;
	float land = texelFetch(map_tex, wrap_tile(tile), 0).g * 2.0 - 1.0;
	float b = sc_bayer(ap);
	int drop = int(floor(foot_px));
	int up = 99;
	if (!s) up = 15 - lp.y + drop;
	else if (kind_at(tile + ivec2(0, 2)) != WALL) up = 31 - lp.y + int(floor(clamp(sf_wave(ap.x, tile.y + 1), -4.5, 4.5)));
	vec3 col;
	if (up < 16 + int(sc_noise(vec2(float(ap.x) / 5.0, 3.0), 1541) * 4.0)) {
		int foot = (tile.y + (s ? 2 : 1)) * 16;
		// Matacões de arenito empilhados: blocos redondos, luz de cima-esquerda, estratos que atravessam todos.
		vec4 c = sf_cells(vec2(float(ap.x) / 10.0, float(up) / 7.5 + float(foot) * 0.37), 1542);
		float lit = dot(c.zw, vec2(-0.75, 0.95)) + (c.y - 0.5) * 0.5 + (b - 0.5) * 0.12;
		vec3 rock = lit > 0.34 ? mix(f_litter[1], f_litter[2], 0.55) : (lit > 0.05 ? f_litter[1] * 1.12 : (lit > -0.30 ? f_litter[1] * 0.80 : f_litter[0] * 0.95));
		int seam = up + int(sc_noise(vec2(float(ap.x) / 9.0, float(foot)), 1543) * 4.0);
		if (seam == 7 || seam == 13) rock *= 0.80;
		else if (seam == 8) rock *= 1.12;
		col = c.x < 0.10 ? SF_INK * 1.25 : (c.x < 0.20 && c.w < 0.0 ? rock * 0.72 : rock);
		if (up < 3) col *= 0.62;
		// Capim que pende do alto.
		int hang = int(sc_hash(ivec2(ap.x, foot), 1546) * 7.0) - 1;
		int from_top = 16 - up;
		if (from_top <= hang) col = land > 0.4 ? SF_WOOD[clamp(4 - from_top / 2, 1, 4)] : f_moss[clamp(3 - from_top / 2, 1, 3)];
		else if (land > 0.4) col *= vec3(0.66, 0.76, 0.74);
		if (de < 4.0) col *= 0.74;
	} else {
		col = sf_straw(ap, t, 0.0, land) * 1.10;
		// Lajedo aflorado no alto: placas irregulares gastas, com capim nas frestas e terra na beira.
		float slab = sc_fbm(vec2(ap) / vec2(19.0, 13.0), 1547);
		if (slab > (land > 0.4 ? 0.50 : 0.57)) {
			vec4 c = sf_cells(vec2(ap) / vec2(10.0, 6.5), 1548);
			float lit = dot(c.zw, vec2(-0.5, -1.0)) + (c.y - 0.5) * 0.4 + (b - 0.5) * 0.15;
			col = mix(f_litter[1], f_litter[2], lit > 0.3 ? 0.62 : (lit > -0.1 ? 0.40 : 0.18));
			if (sc_hash(ap >> 1, 1554) < 0.08) col *= 0.86;
			if (land > 0.4) col *= vec3(0.80, 0.90, 0.84);
			if (c.x < 0.10) col = land > 0.4 ? SF_WOOD[2] : f_moss[slab > 0.63 ? 0 : 1];
			else if (c.x < 0.20 && c.w > 0.0) col = f_litter[0] * 1.05;
		} else if (slab > 0.54) col = b > 0.45 ? f_litter[1] * 0.92 : col * 0.9;
		// Beira do alto: sol a oeste e ao norte, sombra a leste.
		if (d < 1.4) col = SF_INK;
		else if (d < 3.0) col = de < dw && de < dn ? f_litter[0] : (land > 0.4 ? SF_WOOD[4] : mix(f_litter[2], f_moss[4], 0.5));
	}
	if (d < 1.0) col = SF_INK;
	return col;
}

// Chão ao lado de um barranco: a rocha avança sobre ele até onde a beira ondula. `out_rock`: true quando o ponto é rocha.
vec3 safari_ledge(ivec2 ap, ivec2 tile, ivec2 lp, float t, out bool out_rock) {
	out_rock = false;
	ivec2 w = tile;
	if (lp.y < 5 && kind_at(tile + ivec2(0, -1)) == WALL) w.y -= 1;
	else if (lp.y > 10 && kind_at(tile + ivec2(0, 1)) == WALL) w.y += 1;
	else if (lp.x < 5 && kind_at(tile + ivec2(-1, 0)) == WALL) w.x -= 1;
	else if (lp.x > 10 && kind_at(tile + ivec2(1, 0)) == WALL) w.x += 1;
	if (w == tile) return vec3(0.0);
	bool gone;
	vec3 col = safari_wall(ap, w, ap - w * 16, t, gone);
	out_rock = !gone;
	return col;
}

// Tile de água: `d` é a distância à borda do tile. O que a margem deixa de fora é o mesmo barro do chão em volta.
vec3 safari_water(ivec2 ap, float d, float t) {
	float shore = sf_lake(vec2(ap), d);
	if (shore > 1.6) return sf_pond(ap, shore, t);
	return sf_mud(ap, sc_bayer(ap), clamp(0.10 - shore * 0.012, 0.0, 0.3));
}
