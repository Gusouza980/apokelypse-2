// Aldeia do Koga, Ginásio de Fuchsia (ground_style 6 de terrain.gdshader; plano 2026-12-28-fuchsia-visual). f_moss: brejo, 5 tons do
// escuro ao claro. f_litter: tábua escura, média e clara, violeta do pântano. Canais de map_tex (FuchsiaLayout): B = distância à
// beira do terreiro (128 na beira, 25 por tile, cresce para dentro), G = passarela × 64 + mata (0 a 63), A = musgo por perto.
// sf_wave, sf_rock, sf_lake e sf_cells são de terrain_safari.gdshaderinc: paliçada e pântano têm contorno próprio, que sai até 5 px
// de arte do quadrado do tile; a colisão continua no tile. Só o pântano parece líquido: o chão não tem poça nem mancha roxa.

const vec3 FU_INK = vec3(0.065, 0.060, 0.070);
const vec3 FU_SHADE = vec3(0.60, 0.63, 0.74);
const vec3 FU_PEAT[4] = vec3[4](vec3(0.130, 0.115, 0.112), vec3(0.180, 0.155, 0.142), vec3(0.240, 0.205, 0.178), vec3(0.320, 0.272, 0.225));
const vec3 FU_EARTH[5] = vec3[5](vec3(0.245, 0.205, 0.185), vec3(0.325, 0.272, 0.238), vec3(0.405, 0.340, 0.290), vec3(0.485, 0.412, 0.345), vec3(0.580, 0.505, 0.420));
const vec3 FU_LOG[6] = vec3[6](vec3(0.095, 0.072, 0.066), vec3(0.165, 0.125, 0.108), vec3(0.250, 0.190, 0.155), vec3(0.355, 0.270, 0.212), vec3(0.475, 0.370, 0.285), vec3(0.615, 0.495, 0.380));
const vec3 FU_LEAF[6] = vec3[6](vec3(0.045, 0.085, 0.090), vec3(0.070, 0.135, 0.125), vec3(0.105, 0.200, 0.165), vec3(0.160, 0.285, 0.205), vec3(0.240, 0.385, 0.245), vec3(0.370, 0.500, 0.300));
const vec3 FU_ROPE = vec3(0.720, 0.590, 0.390);
const vec3 FU_SCUM[3] = vec3[3](vec3(0.235, 0.330, 0.110), vec3(0.440, 0.600, 0.160), vec3(0.720, 0.880, 0.320));

int fu_deck_at(ivec2 tile) {
	return kind_at(tile) == FLOOR ? int(texelFetch(map_tex, wrap_tile(tile), 0).g * 255.0 + 0.5) >> 6 : 0;
}

// x = beira do terreiro, y = musgo, z = mata (0 a 1), interpolados entre centros de tile.
vec3 fu_field(ivec2 tile, vec2 u) {
	vec2 g = u - 0.5;
	ivec2 o = ivec2(floor(g));
	vec2 f = g - vec2(o);
	vec3 v[4];
	for (int k = 0; k < 4; k++) {
		vec3 s = texelFetch(map_tex, wrap_tile(tile + o + ivec2(k & 1, k >> 1)), 0).bag;
		v[k] = vec3(s.xy, mod(floor(s.z * 255.0 + 0.5), 64.0) / 63.0);
	}
	return mix(mix(v[0], v[1], f.x), mix(v[2], v[3], f.x), f.y);
}

// Terra batida do terreiro: placas de poeira largas, pegada de sandália, pedrisco e palha. `inside`: px de arte da beira.
vec3 fu_earth(ivec2 ap, float inside, float b) {
	vec2 p = vec2(ap);
	float tone = sc_fbm(p / vec2(40.0, 26.0), 7401) * 3.4 + 0.35 + smoothstep(0.0, 26.0, inside) * 0.75 + (b - 0.5) * 0.45 + (sc_hash(ap >> 1, 7402) - 0.5) * 0.45;
	int i = clamp(int(floor(tone)), 0, 4);
	vec3 col = FU_EARTH[i];
	ivec2 c = ap >> 2;
	float h = sc_hash(c, 7403);
	ivec2 l = ap - c * 4;
	if (h < 0.030 && l.x >= 1 && l.x <= 2 && l.y >= 1 && l.y <= 2) col = l.y == 1 ? FU_EARTH[4] * 1.12 : FU_EARTH[0] * 0.85;
	else if (h > 0.985 && l.y == 2) col = FU_ROPE * 0.80; // fiapo de palha
	// Vassoura: riscos rasos em leque, falhados.
	float sweep = mod(p.y * 0.8 + 5.0 * sin(p.x * 0.05) + sc_noise(p / 9.0, 7404) * 2.0, 7.0);
	if (sweep < 1.1 && sc_noise(p / 19.0, 7405) > 0.56) col = mix(col, FU_EARTH[max(i - 1, 0)], 0.6);
	return col;
}

// Brejo: capim ralo em massas largas, língua de turfa nua com raiz à mostra, folha caída na mata e húmus em volta do musgo.
vec3 fu_marsh(ivec2 ap, vec3 field, float b) {
	vec2 p = vec2(ap);
	vec2 lick = vec2(p.x + p.y * 0.25, p.y + sc_hash(ivec2(ap.x, 3), 7411) * 5.0);
	float n = sc_fbm(lick / vec2(56.0, 34.0), 7412);
	float bare = sc_fbm(lick / vec2(74.0, 40.0) + vec2(7.0, 3.0), 7413) + (sc_noise(p / 6.0, 7414) - 0.5) * 0.10 + field.y * 0.22 - field.z * 0.05;
	if (bare > 0.565) {
		float tone = n * 2.6 + 0.10 + (sc_hash(ap >> 1, 7415) - 0.5) * 0.8 + (b - 0.5) * 0.4 - field.y * 0.5;
		if (bare < 0.585) tone -= 1.0; // o capim faz sombra na beira
		vec3 col = FU_PEAT[clamp(int(floor(tone)), 0, 3)];
		// Raiz à mostra: fio claro que serpenteia, com sombra.
		float vein = sc_noise(p / vec2(23.0, 13.0), 7416) - 0.5;
		if (sc_noise(p / 40.0, 7417) > 0.60) {
			if (abs(vein) < 0.018) col = FU_LOG[3];
			else if (vein > 0.0 && vein < 0.050) col = FU_PEAT[0];
		}
		if (field.y > 0.25 && sc_hash(ap, 7418) < field.y * 0.10) col = vec3(0.345, 0.225, 0.350); // liquen do musgo
		return col;
	}
	float tone = n * 3.6 - 0.05 - field.z * 0.45;
	int off = int(sc_hash(ivec2(ap.x, 7), 7419) * 5.0);
	int cy = floor_div(ap.y + off, 5);
	int r = ap.y + off - cy * 5;
	if (sc_hash(ivec2(ap.x, cy), 7420) < 0.08 + 0.28 * sc_noise(p / 21.0, 7421)) tone += r == 0 ? 1.4 : (r < 3 ? 0.7 : (r == 4 ? -0.9 : 0.0));
	if (bare > 0.55) tone += 0.7; // a borda do tapete de capim pega luz
	vec3 col = f_moss[clamp(int(floor(tone)), 0, 4)];
	float hue = sc_fbm(lick / 80.0 + vec2(9.0, 4.0), 7422);
	if (hue > 0.60) col *= vec3(0.84, 0.98, 1.10);
	else if (hue < 0.40) col *= vec3(1.16, 1.05, 0.86);
	// Folha morta: pares de pixels em ferrugem, mais juntos na mata.
	ivec2 lc = ivec2(ap.x + (ap.y & 1), ap.y) >> ivec2(1, 0);
	float leaf = sc_hash(lc, 7423);
	if (leaf < (0.012 + field.z * 0.13) * smoothstep(0.38, 0.66, sc_noise(p / 14.0, 7424))) col = leaf < 0.02 ? vec3(0.50, 0.30, 0.17) : (leaf < 0.05 ? vec3(0.35, 0.22, 0.15) : vec3(0.235, 0.160, 0.130));
	return col;
}

// Passarela: tábuas atravessadas de 6 px, viga e estaca nas beiras, corda entre as estacas. `code`: 1 corre leste-oeste, senão norte-sul.
vec3 fu_planks(ivec2 ap, ivec2 tile, ivec2 lp, int code) {
	bool n = fu_deck_at(tile + ivec2(0, -1)) == 0;
	bool s = fu_deck_at(tile + ivec2(0, 1)) == 0;
	bool w = fu_deck_at(tile + ivec2(-1, 0)) == 0;
	bool e = fu_deck_at(tile + ivec2(1, 0)) == 0;
	int dn = n ? lp.y : 99;
	int ds = s ? 15 - lp.y : 99;
	int dw = w ? lp.x : 99;
	int de = e ? 15 - lp.x : 99;
	bool across = code == 1;
	int a = across ? ap.x : ap.y;
	int c = across ? ap.y : ap.x;
	int rail = across ? min(dn, ds) : min(dw, de);
	int sill = across ? min(dw, de) : min(dn, ds);
	vec2 p = vec2(ap);
	int k = floor_div(a, 6);
	int r = a - k * 6;
	int lane = (across ? tile.y : tile.x) >> 3;
	float h = sc_hash(ivec2(k, lane), 7431);
	float grain = sc_noise(vec2(float(a) * 0.9, float(c) / 9.0) + h * 40.0, 7432);
	float tone = 0.55 + h * 1.5 + grain * 1.1 + (sc_noise(p / 26.0, 7433) - 0.5) * 0.9 + (sc_bayer(ap) - 0.5) * 0.25;
	vec3 col = tone < 1.0 ? mix(f_litter[0], f_litter[1], 0.55) : (tone < 1.75 ? f_litter[1] : (tone < 2.4 ? mix(f_litter[1], f_litter[2], 0.5) : f_litter[2]));
	if (h > 0.90) col *= vec3(0.80, 0.86, 0.92); // tábua velha, cinza
	if (r == 0) col = mix(col, f_litter[2] * 1.10, 0.45);
	if (r == 5) col = FU_INK * 1.3;
	// Ponta quebrada: a tábua acaba antes, e o vão mostra o escuro de baixo.
	if (sc_hash(ivec2(k, lane), 7434) < 0.07 && r < 5 && rail < 13 && rail > 3 && float(rail) < 6.0 + sc_hash(ivec2(a, lane), 7435) * 6.0) return FU_PEAT[0] * (r == 0 ? 0.6 : 0.85);
	if ((rail == 5 || rail == 6) && r == 2) col = vec3(0.60, 0.60, 0.64) * (rail == 5 ? 1.0 : 0.6); // prego
	// Musgo verde nas tábuas da sombra.
	if (sc_noise(p / 12.0, 7436) > 0.80 && sc_hash(ap, 7437) < 0.55 && r != 5) col = f_moss[3];
	if (sill < 3) col = sill == 0 ? FU_INK : (sill == 1 ? f_litter[2] * 1.08 : f_litter[0]);
	// Viga da beira, com a corda que barriga entre as estacas.
	if (rail < 4) {
		col = rail == 0 ? FU_INK : (rail == 1 ? FU_LOG[4] : (rail == 2 ? FU_LOG[3] : FU_LOG[0]));
		if (sc_hash(ivec2(a >> 2, c), 7438) < 0.2 && rail > 0) col *= 0.82;
	}
	int m = a - floor_div(a, 24) * 24;
	if (m > 5 && rail == 2 + int(2.6 * sin(float(m - 6) / 18.0 * 3.14159))) col = (m & 2) == 0 ? FU_ROPE : FU_ROPE * 0.72;
	if (m < 6 && rail < 6) {
		bool ink = m == 0 || m == 5 || rail == 0 || rail == 5;
		col = ink ? FU_INK : (m < 3 && rail < 4 ? FU_LOG[5] : FU_LOG[4]);
	}
	return col;
}

// true quando a paliçada cobre o px de arte.
bool fu_under(ivec2 ap) {
	ivec2 tile = ap >> 4;
	float foot_px;
	return kind_at(tile) == WALL && sf_rock(ap, tile, foot_px).x >= 0.0;
}

// Margem do pântano; a poça de um tile só enche pelo menos o miolo dele, para o veneno sempre se ver.
float fu_shore(vec2 p, float edge) {
	return max(sf_lake(p, edge) + 1.0, edge - 1.5 + (sc_noise(p / 4.0, 7440) - 0.5) * 2.0);
}

// Pântano tóxico: violeta azulado e fundo, que gira devagar, com espuma verde-ácida na linha, película em farrapos e bolhas que
// estouram. `shore`: px de arte para dentro da margem.
vec3 fu_ooze(ivec2 ap, float shore, float t) {
	vec2 p = vec2(ap);
	float b = sc_bayer(ap);
	float st = floor(t * 6.0) / 6.0;
	if (shore < 3.0) return FU_SCUM[mod(floor(t * 3.0) + floor(p.x / 4.0) + floor(p.y / 5.0), 5.0) < 2.0 ? 2 : 1];
	vec2 swirl = vec2(sc_noise(p / 15.0 + vec2(st * 0.10, 0.0), 7441), sc_noise(p / 15.0 + vec2(0.0, st * 0.08), 7442));
	float n = sc_fbm(p / vec2(26.0, 17.0) + swirl * 1.5, 7443) + (b - 0.5) * 0.12;
	vec3 deep = f_litter[3] * vec3(0.36, 0.34, 0.32);
	vec3 mid = f_litter[3] * vec3(0.56, 0.50, 0.48);
	vec3 col = n > 0.62 ? f_litter[3] * 0.80 : (n > 0.50 ? mid : (n > 0.36 ? mix(deep, mid, 0.40) : deep));
	if (shore < 6.0) col = shore < 4.4 || b > 0.5 ? FU_SCUM[0] : deep;
	// Película esverdeada em farrapos.
	float film = sc_fbm(p / vec2(13.0, 8.0) - vec2(st * 0.10, 0.0) + swirl, 7444);
	if (film > 0.70 && shore > 9.0) col = film > 0.72 ? mix(FU_SCUM[0], deep, 0.35) : FU_SCUM[0];
	// Bolhas: crescem, brilham e estouram em anel.
	ivec2 bc = ivec2(floor_div(ap.x, 11), floor_div(ap.y, 9));
	float bh = sc_hash(bc, 7445);
	if (bh < 0.30 && shore > 6.5) {
		float ph = fract(t * (0.22 + bh * 0.6) + sc_hash(bc, 7446));
		vec2 q = p + 0.5 - vec2(bc) * vec2(11.0, 9.0) - vec2(4.0 + sc_hash(bc, 7447) * 3.0, 4.0 + sc_hash(bc, 7448) * 2.0);
		float d = length(q);
		float r = 1.2 + ph * 2.8;
		if (ph < 0.82) {
			if (d < r) col = d > r - 1.1 ? (q.y < 0.0 ? vec3(0.86, 0.70, 1.0) : f_litter[3] * 0.55) : f_litter[3] * 1.05;
			if (length(q + vec2(r * 0.4)) < 0.8 && r > 2.0) col = vec3(0.98, 0.94, 1.0);
		} else if (ph < 0.92 && abs(d - 3.2) < 0.6) col = vec3(0.70, 0.52, 0.92);
	}
	return col;
}

// Margem: lama preta e lisa, com raiz que desce para a água e um seixo aqui e ali.
vec3 fu_bank(ivec2 ap, float shore) {
	vec2 p = vec2(ap);
	float n = sc_noise(p / vec2(9.0, 5.0), 7451);
	vec3 col = FU_PEAT[shore > -1.6 ? 0 : (n > 0.62 ? 2 : (n > 0.30 ? 1 : 0))];
	if (shore > -0.4) return FU_INK;
	if (shore < -4.3) col = FU_PEAT[3]; // lábio do barranco, na luz
	float root = sc_noise(vec2(p.x + p.y * 0.4, p.y * 0.3) / 4.5, 7452);
	if (root > 0.70) col = FU_LOG[root > 0.77 ? 4 : 2];
	return col;
}

vec3 fuchsia_ground(ivec2 ap, ivec2 tile, ivec2 lp) {
	vec2 p = vec2(ap);
	float b = sc_bayer(ap);
	int deck = fu_deck_at(tile);
	vec3 col;
	float edge = -99.0;
	if (kind_at(tile + ivec2(0, -1)) == LIQUID) edge = max(edge, -float(lp.y) - 0.5);
	if (kind_at(tile + ivec2(0, 1)) == LIQUID) edge = max(edge, float(lp.y) - 15.5);
	if (kind_at(tile + ivec2(-1, 0)) == LIQUID) edge = max(edge, -float(lp.x) - 0.5);
	if (kind_at(tile + ivec2(1, 0)) == LIQUID) edge = max(edge, float(lp.x) - 15.5);
	if (deck > 0) {
		col = fu_planks(ap, tile, lp, deck);
	} else {
		float shore = -99.0;
		if (edge > -14.0) shore = fu_shore(p, edge);
		if (shore > 1.6) return fu_ooze(ap, shore, TIME);
		if (shore > -5.5) return fu_bank(ap, shore);
		vec3 field = fu_field(tile, (vec2(lp) + 0.5) / 16.0);
		float inside = (field.x * 255.0 - 128.0) / 25.0 * 16.0 + (sc_noise(p / 13.0, 7461) - 0.5) * 9.0 + (sc_noise(p / 4.0, 7462) - 0.5) * 4.0;
		if (inside > 0.0) {
			col = inside < 1.6 ? FU_EARTH[0] : fu_earth(ap, inside, b);
			if (inside < 9.0 && sc_hash(ivec2(ap.x, ap.y >> 2), 7463) < 0.16 - inside * 0.016) col = f_moss[(ap.y & 3) == 0 ? 4 : 2]; // capim que invade
		} else {
			col = fu_marsh(ap, field, b);
			if (inside > -2.0) col *= 0.80;
		}
		if (shore > -8.0) col *= vec3(0.70, 0.74, 0.72);
		// A passarela fica no alto: na beira de baixo aparece a viga, a ponta das estacas e a sombra; a leste, só a sombra.
		int up = fu_deck_at(tile + ivec2(0, -1));
		if (up > 0) {
			int m = ap.x - floor_div(ap.x, 24) * 24;
			if (lp.y < 3) col = lp.y == 2 ? FU_INK : (up == 1 && (ap.x - floor_div(ap.x, 6) * 6) == 5 ? FU_INK : FU_LOG[lp.y == 0 ? 3 : 2]);
			else if (m < 5 && lp.y < 8) col = m == 0 || m == 4 || lp.y == 7 ? FU_INK : FU_LOG[m == 1 ? 4 : 2];
			else if (lp.y < 8 + int(b * 3.0)) col *= FU_SHADE * (lp.y < 6 ? 0.72 : 1.0);
		} else if (fu_deck_at(tile + ivec2(-1, 0)) > 0 && lp.x < 4 + int(b * 2.0)) col *= FU_SHADE;
		else if (fu_deck_at(tile + ivec2(-1, -1)) > 0 && lp.x < 4 && lp.y < 8) col *= FU_SHADE;
	}
	// Pé da paliçada: turfa revolvida e a sombra, que é a silhueta dela deslocada para baixo e à direita.
	if (kind_at(tile + ivec2(0, -1)) == WALL || kind_at(tile + ivec2(-1, 0)) == WALL || kind_at(tile + ivec2(-1, -1)) == WALL) {
		int ragged = int(sc_hash(ap >> ivec2(1, 0), 7464) * 2.5);
		if (fu_under(ap - ivec2(0, 2 + ragged))) col = sc_hash(ap >> 1, 7465) < 0.3 ? FU_PEAT[2] : FU_PEAT[1];
		if (fu_under(ap - ivec2(4, 8 + int(b * 2.0)))) col *= FU_SHADE;
	}
	return col;
}

// Paliçada: estacas apontadas de madeira queimada, amarradas com corda, em volta de um pedaço de mata fechada. A cara sul mostra a
// estaca inteira (17 px), os lados mostram as pontas em fila e o norte só as pontas, por dentro. Fora da silhueta há chão (`hole`).
vec3 fuchsia_palisade(ivec2 ap, ivec2 tile, ivec2 lp, out bool hole) {
	float foot_px;
	vec4 d4 = sf_rock(ap, tile, foot_px);
	float d = d4.x;
	hole = d < 0.0;
	if (hole) return vec3(0.0);
	float b = sc_bayer(ap);
	vec2 p = vec2(ap);
	int up = 99;
	if (kind_at(tile + ivec2(0, 1)) != WALL) up = 15 - lp.y + int(floor(foot_px));
	else if (kind_at(tile + ivec2(0, 2)) != WALL) up = 31 - lp.y + int(floor(clamp(sf_wave(ap.x, tile.y + 1), -4.5, 4.5)));
	int k = floor_div(ap.x, 5);
	int r = ap.x - k * 5;
	int tip = abs(r - 2);
	float h = sc_hash(ivec2(k, tile.y >> 2), 7471);
	int tall = 17 + int(h * 4.0) - tip * 2;
	if (up <= tall) {
		if (up == tall || r == 0 || d < 1.0) return FU_INK;
		if (up > tall - 5 && r < 4) return FU_LOG[r < 2 ? 5 : (r == 2 ? 4 : 3)]; // ponta aparada, madeira viva
		float tone = (r == 1 ? 3.7 : (r == 2 ? 3.0 : (r == 3 ? 2.2 : 1.2))) + (h - 0.5) * 1.1 + (sc_noise(vec2(float(ap.x) * 1.7, p.y / 4.0), 7472) - 0.5) * 1.6;
		if (up < 3) tone -= 1.4;
		if (up == 11 || up == 5) return FU_ROPE * ((ap.x + up & 1) == 0 ? 0.92 : 0.68);
		if (up == 10 || up == 4) return FU_LOG[0];
		if (up < 5 && sc_hash(ivec2(ap.x, 5), 7473) < 0.35 && up < 1 + int(sc_hash(ivec2(ap.x, 6), 7474) * 5.0)) return f_moss[up == 0 ? 1 : 3]; // capim no pé
		return FU_LOG[clamp(int(floor(tone)), 0, 5)];
	}
	// Lados: as estacas vistas em fila, uma ponta a cada 5 px.
	float side = min(d4.y, d4.z);
	if (side < 6.0 && d4.w > 3.0) {
		int kr = ap.y - floor_div(ap.y, 5) * 5;
		int q = int(side);
		if (q == 0 || q == 5 || kr == 4) return FU_INK;
		bool lit = d4.y < d4.z;
		return FU_LOG[clamp((kr == 0 ? 5 : (kr == 1 ? 4 : 2)) - (q > 3 ? 1 : 0) - (lit ? 0 : 1), 0, 5)];
	}
	// Norte: a fila de trás, só a ponta.
	if (d4.w < 8.0) {
		int q = int(d4.w) - tip;
		if (q < 0) return FU_INK;
		if (r == 0 || q == 0 || d4.w > 7.0) return FU_INK;
		return FU_LOG[q < 3 ? (r < 3 ? 5 : 3) : (r < 3 ? 3 : 2)];
	}
	// Dentro: copas baixas e fechadas, na sombra das árvores.
	vec4 c = sf_cells((p + vec2(sc_noise(p / 4.0, 7475), sc_noise(p / 4.0, 7476)) * 5.0) / vec2(18.0, 12.0), 7477);
	float leaf = sc_hash(ivec2((ap.x + (ap.y >> 1)) / 2, ap.y >> 1), 7478);
	float tone = 1.9 + dot(c.zw, vec2(-0.9, -1.4)) * 1.5 + (c.y - 0.5) * 0.8 + (leaf - 0.5) * 1.7 + (b - 0.5) * 0.4;
	if (c.x < 0.08) tone -= 1.0;
	if (up < tall + 5 || side < 9.0 || d4.w < 12.0) tone -= 1.0; // sombra da cerca
	return FU_LEAF[clamp(int(floor(tone)), 0, 5)];
}

// Chão ao lado da paliçada: a estaca avança sobre ele até onde a beira ondula (como celadon_eave).
vec3 fuchsia_eave(ivec2 ap, ivec2 tile, ivec2 lp, out bool covered) {
	covered = false;
	ivec2 w = tile;
	if (lp.y < 5 && kind_at(tile + ivec2(0, -1)) == WALL) w.y -= 1;
	else if (lp.y > 10 && kind_at(tile + ivec2(0, 1)) == WALL) w.y += 1;
	else if (lp.x < 5 && kind_at(tile + ivec2(-1, 0)) == WALL) w.x -= 1;
	else if (lp.x > 10 && kind_at(tile + ivec2(1, 0)) == WALL) w.x += 1;
	if (w == tile) return vec3(0.0);
	bool gone;
	vec3 col = fuchsia_palisade(ap, w, ap - w * 16, gone);
	covered = !gone;
	return col;
}

// Tile de pântano: `d` é a distância à borda do tile. O que a margem deixa de fora é lama.
vec3 fuchsia_swamp(ivec2 ap, float d, float t) {
	float shore = fu_shore(vec2(ap), d);
	return shore > 1.6 ? fu_ooze(ap, shore, t) : fu_bank(ap, shore);
}
