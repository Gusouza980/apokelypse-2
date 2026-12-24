// Ilhas Espuma (ground_style 16 de terrain.gdshader; plano 2026-12-22-kanto-mapas-secretos, S3v): gruta marinha na maré
// baixa. Calçada de colunas de basalto (hexágonos, como a dos costões vulcânicos) que afunda em areia preta; gelo do mar por
// cima; canais fundos com a espuma correndo no sentido da água. f_moss: basalto, 5 tons, cinza quente. f_litter: areia
// escura, areia clara, sal, espuma. O gelo e a água têm rampas próprias (FO_ICE, FO_SEA): só eles são frios, e é isso que
// separa chão firme de chão perigoso sem HUD.
// Canal B de map_tex: efeito do tile × 32 (SeafoamLayout.ground). Canal A (SeafoamArt.mark): bits 0-1 estágio da rachadura,
// bits 2-3 canal + 1 (cheio ou seco), bit 4 galeria de baixo, bits 5-7 lugar (SeafoamArt.biome: 1 cemitério de barcos, 2 jardim
// de coral, 3 órgão de basalto, 4 praia de espuma, 5 floresta de gelo; 0 é a mistura de sempre).
// O desenho passa da borda do tile em até FO_REACH px de arte, para a margem não ser uma régua; a colisão é a do tile.

const vec3 FO_INK = vec3(0.055, 0.050, 0.078);
const vec3 FO_ICE[5] = vec3[5](vec3(0.247, 0.420, 0.494), vec3(0.361, 0.553, 0.627), vec3(0.490, 0.682, 0.741), vec3(0.655, 0.816, 0.851), vec3(0.910, 0.976, 0.980));
const vec3 FO_SEA[5] = vec3[5](vec3(0.027, 0.082, 0.129), vec3(0.039, 0.133, 0.188), vec3(0.063, 0.200, 0.255), vec3(0.122, 0.318, 0.365), vec3(0.322, 0.557, 0.573));
const vec3 FO_FOAM = vec3(0.890, 0.965, 0.945);
const vec3 FO_ALGA = vec3(0.137, 0.196, 0.145);

const vec3 FO_WOOD[3] = vec3[3](vec3(0.180, 0.115, 0.088), vec3(0.341, 0.220, 0.157), vec3(0.545, 0.369, 0.247));
const vec3 FO_CRUST[4] = vec3[4](vec3(0.420, 0.165, 0.247), vec3(0.655, 0.290, 0.349), vec3(0.373, 0.243, 0.455), vec3(0.557, 0.388, 0.635));
const float FO_REACH = 3.0;

const int FO_NONE = 0;
const int FO_SLICK = 1;
const int FO_THIN = 2;
const int FO_EAST = 3;
const int FO_SOUTH = 4;
const int FO_DEEP = 5;
const int FO_HOLE = 6;

// Trilho de cada pedra (px de arte: de onde sai e onde para), quanto ela já andou e o quanto as setas do sulco acendem.
uniform vec4 foam_rail[3];
uniform vec3 foam_gone = vec3(0.0);
uniform vec3 foam_call = vec3(0.0);
// Frente do congelamento de cada canal represado, em px de arte a partir da pedra. A colisão muda na hora.
uniform vec3 foam_front = vec3(-1.0); // -1: canal cheio
const float FO_DAM[3] = float[3](-128.0, -80.0, -80.0); // SeafoamLayout.DAM_AT × 16

ivec2 fo_data(ivec2 t) {
	vec2 v = texelFetch(map_tex, wrap_tile(t), 0).ba;
	return ivec2(int(v.x * 255.0 + 0.5) >> 5, int(v.y * 255.0 + 0.5));
}

// Hexágonos deitados: xy = posição no hexágono (px de arte), zw = a célula. `edge` = px até a junta.
vec4 fo_hex(vec2 p, float size, out float edge) {
	const vec2 S = vec2(1.0, 1.7320508);
	vec2 q = vec2(p.x, p.y * 1.22) / size;
	vec4 c = floor(vec4(q, q - vec2(0.5, 0.8660254)) / S.xyxy) + 0.5;
	vec4 h = vec4(q - c.xy * S, q - vec2(0.5, 0.8660254) - c.zw * S);
	bool a = dot(h.xy, h.xy) < dot(h.zw, h.zw);
	vec2 l = a ? h.xy : h.zw;
	vec2 id = a ? c.xy * 2.0 : c.zw * 2.0 + 1.0;
	vec2 m = abs(l);
	edge = (0.5 - max(dot(m, S * 0.5), m.x)) * size;
	return vec4(l * size, id);
}

// Réstia da luz que entra pelas fendas do teto: riscos compridos e tortos, em trechos. 0 a 2.
float fo_ray(vec2 p, float b) {
	float zone = sc_noise(p / 120.0, 1690);
	if (zone < 0.52) return 0.0;
	float r = abs(sc_noise(vec2(p.x + p.y * 0.7, p.y * 0.5 - p.x * 0.2) / vec2(54.0, 70.0), 1691) - 0.5);
	return r < 0.045 + (b - 0.5) * 0.03 ? 2.0 : (r < 0.10 + (b - 0.5) * 0.05 ? 1.0 : 0.0);
}

// Lugar do pixel: o do tile, lido num ponto que o ruído e o pontilhado deslocam. A troca de um chão para o outro é aos poucos.
int fo_place(vec2 p, float b) {
	vec2 q = p + (vec2(sc_noise(p / 19.0, 1720), sc_noise(p / 19.0, 1721)) - 0.5) * 38.0 + (b - 0.5) * 13.0;
	return fo_data(ivec2(floor(q / 16.0))).y >> 5;
}

// Praia de espuma: a maré rala vai e volta por cima da areia, em línguas; cada uma deixa um fio branco e a areia molhada atrás.
vec3 fo_swash(vec2 p, float b, float t, vec3 col) {
	float bend = p.y + (sc_noise(p / vec2(46.0, 30.0), 1722) - 0.5) * 44.0 + (sc_noise(p / 9.0, 1723) - 0.5) * 7.0;
	float lane = floor(bend / 54.0);
	float go = 27.0 + floor(sin(floor(t * 6.0) / 6.0 * 0.7 + lane * 2.1) * 9.0);
	float d = go - (bend - lane * 54.0); // 0 na frente da língua, cresce para trás
	float full = sc_noise(vec2(p.x / 60.0, lane * 7.0), 1724);
	if (d < 0.0 || d > min(27.0, (full - 0.34) * 110.0)) return col; // a língua acaba afinando
	float lace = sc_noise(p / vec2(5.0, 3.5) + vec2(0.0, lane), 1725);
	if (d < 1.0 + lace * 2.4) return FO_FOAM;
	if (d < 3.4 + lace * 2.0) return FO_SEA[4];
	if (lace > 0.70 && d < 15.0) return b < 0.7 ? FO_FOAM * 0.93 : FO_SEA[4]; // renda que fica
	return d < 9.0 + b * 16.0 ? mix(col, FO_SEA[3], d < 9.0 ? 0.55 : 0.34) : col;
}

// Basalto e areia preta. As cabeças das colunas aparecem em conjuntos e somem na areia, coluna por coluna.
vec3 fo_rock(ivec2 ap, float b, float frost, float t) {
	vec2 p = vec2(ap);
	int place = fo_place(p, b);
	float bend = sc_noise(p / 23.0, 1601) - 0.5;
	vec2 w = p + vec2(bend, -bend) * 7.0;
	float edge;
	vec4 h = fo_hex(w, place == 3 ? 23.0 : 15.0, edge);
	vec2 mid = p - h.xy;
	float lift = sc_fbm(mid / 78.0, 1603);
	if (place == 3) lift = lift * 0.7 + 0.30; // o órgão: quase tudo pedra, em colunas largas
	else if (place == 1) lift -= 0.09;
	else if (place == 4) lift -= 0.24;
	float key = sc_hash(ivec2(h.zw), 1604);
	float ray = fo_ray(p, b);
	vec3 col;
	if (lift + (key - 0.5) * 0.16 > 0.50) {
		// Coluna: topo gasto em dois planos, quina clara a noroeste e a face do degrau a sudeste.
		int tone = 1 + int(floor(key * 1.99)) + (lift > 0.62 ? 1 : 0);
		float lit = dot(h.xy, vec2(-0.5, -0.86));
		if (edge < 0.75) return f_moss[0] * (frost > b ? 1.9 : 0.9);
		if (edge < 1.9) tone += lit > 1.0 ? 1 : (lit < -1.5 ? -1 : 0);
		else if (sc_noise(w / 4.0, 1605) > 0.70) tone -= 1;
		tone += int(ray);
		col = f_moss[clamp(tone, 0, 4)];
		if (key > 0.90 && edge > 3.0) col = mix(FO_SEA[3], f_moss[1], 0.35); // topo côncavo: água da última onda
		if (key > 0.90 && edge > 3.0 && edge < 4.0 && lit < 0.0) col = FO_SEA[4];
		// Sal seco na borda das colunas altas.
		if (lift > 0.60 && edge < 2.8 && sc_hash(ap >> 1, 1606) < 0.13) col = f_litter[2];
		if (place == 3 && edge > 4.0 && edge < 5.0 && key < 0.45) col = f_moss[clamp(tone - 1, 0, 4)]; // anel da fratura
		if (place == 2 && edge > 1.0) {
			// Crosta de alga calcária: manchas que sobem de uma coluna para a outra, com a borda comida; roxa num canto, rosa no resto.
			float crust = sc_fbm(p / vec2(21.0, 15.0), 1726) + (sc_noise(p / 4.0, 1730) - 0.5) * 0.24;
			if (crust > 0.53) {
				int dye = (sc_noise(p / 58.0, 1727) > 0.56 ? 2 : 0) + (tone > 2 || crust > 0.66 ? 1 : 0);
				col = mix(col, FO_CRUST[dye], crust > 0.57 ? 0.74 : 0.42);
			}
		}
		if (place == 5 && edge < 3.4 && sc_noise(p / 8.0, 1728) > 0.42 + (b - 0.5) * 0.3) col = edge < 2.0 ? FO_ICE[3] : FO_ICE[2] * 0.86; // geada nas juntas
	} else {
		// Areia preta: ondinhas que a maré deixou, em faixas curvas, e os topos quase cobertos.
		float n = sc_fbm(p / vec2(48.0, 30.0), 1607);
		float rip = p.y + (sc_noise(p / vec2(26.0, 17.0), 1608) - 0.5) * 24.0;
		float r = mod(rip, 7.0);
		int tone = n + (b - 0.5) * 0.10 > 0.52 ? 1 : 0;
		col = tone == 1 ? mix(f_litter[0], f_litter[1], 0.42) : mix(f_litter[0], f_litter[1], 0.16);
		if (place == 4) col = mix(f_litter[1], f_litter[2], tone == 1 ? 0.36 : 0.16); // areia clara
		else if (place == 1) col = mix(col, FO_WOOD[1], tone == 1 ? 0.42 : 0.30); // lodo cor de madeira podre
		else if (place == 2) col = mix(col, FO_CRUST[1], tone == 1 ? 0.26 : 0.14);
		if (n > 0.44 && sc_noise(p / 15.0, 1609) > 0.36) {
			if (r < 1.0) col = place == 0 || place == 5 ? mix(f_litter[0], f_litter[1], 0.72) : col * 1.22;
			else if (r < 2.0) col = place == 0 || place == 5 ? f_litter[0] : col * 0.74;
		}
		if (lift > 0.42 && edge < 0.8) col = mix(col, f_moss[0], 0.6);
		if (ray > 0.0) col *= ray > 1.0 ? 1.42 : 1.22;
		// Caco de concha e seixo, em punhados.
		if (place == 4) col = fo_swash(p, b, t, col);
		else if (place == 1) {
			// Lascas de casco e pregos com a ferrugem escorrida.
			ivec2 wc = ivec2(floor(p / vec2(13.0, 9.0)));
			float wk = sc_hash(wc, 1729);
			vec2 wl = p - vec2(wc) * vec2(13.0, 9.0) - vec2(2.0 + wk * 9.0, 3.0);
			float slant = wl.y - floor(wl.x * (wk > 0.12 ? 0.34 : -0.34));
			if (wk < 0.24 && wl.x >= 0.0 && wl.x < 4.0 + wk * 22.0) {
				if (slant == 0.0) col = FO_WOOD[2];
				else if (slant == 1.0) col = FO_WOOD[0];
			}
		}
		ivec2 c = ap >> 2;
		float s = sc_hash(c, 1610) * (place == 4 || place == 2 ? 0.45 : 1.0);
		if (s < 0.09 * smoothstep(0.55, 0.75, sc_noise(p / 21.0, 1611))) {
			ivec2 l = ap - c * 4;
			if (l.y == 1 && l.x >= 1 && l.x <= 2) col = s < 0.03 ? f_litter[2] : f_moss[3];
			else if (l.y == 2 && l.x >= 1 && l.x <= 2) col = f_litter[0] * 0.6;
		}
	}
	if (frost > b + 0.12) col = mix(col, FO_ICE[2], 0.55); // geada que o gelo empurra para a pedra
	return col;
}

// Gelo grosso: leitoso, com riscos diagonais de brilho, bolhas presas e veios brancos. `rim`: px até a beira.
vec3 fo_ice(ivec2 ap, float b, float rim, float t) {
	vec2 p = vec2(ap);
	float n = sc_fbm(p / vec2(40.0, 26.0), 1620);
	float tone = 0.9 + n * 1.9 + (b - 0.5) * 0.5;
	// Brilho: faixas inclinadas, retas, em pares, que é o que o olho lê como liso.
	float d = p.x + p.y * 1.5;
	float lane = floor(d / 37.0);
	float at = d - lane * 37.0;
	float len = sc_noise(vec2(p.y - p.x * 0.6, lane * 9.0) / vec2(17.0, 1.0), 1621);
	if (len > 0.50 && (at < 5.0 || (at > 7.0 && at < 9.0))) tone += len > 0.62 ? 1.1 : 0.7;
	float vein = abs(sc_fbm(p / 33.0 + 7.0, 1622) - 0.5);
	int i = clamp(int(floor(tone)), 0, 3);
	vec3 col = FO_ICE[i];
	if (vein < 0.007) col = FO_ICE[4];
	else if (vein < 0.016 && n > 0.4) col = FO_ICE[max(0, i - 1)];
	ivec2 c = ap / 5 - ivec2(ap.x < 0 ? 1 : 0, ap.y < 0 ? 1 : 0);
	if (sc_hash(c, 1623) < 0.05 && sc_noise(p / 30.0, 1624) > 0.5) {
		ivec2 l = ap - c * 5;
		if (l == ivec2(2, 1) || l == ivec2(1, 2)) col = FO_ICE[4];
		else if (l == ivec2(3, 2) || l == ivec2(2, 3)) col = FO_ICE[0];
	}
	// A cintilação anda por passos, devagar.
	if (sc_hash(ap >> 1, 1625) < 0.006 && fract(floor(t * 5.0) * 0.09 + sc_hash(ap >> 1, 1626)) < 0.14) col = vec3(1.0);
	if (rim < 1.0) col = FO_ICE[4];
	else if (rim < 2.3) col = FO_ICE[3];
	return col;
}

// Gelo fino: placas de água-viva coladas, transparentes, com a borda branca levantada; embaixo, o mar escuro se mexe.
vec3 fo_thin(ivec2 ap, float b, float rim, float t) {
	vec2 p = vec2(ap);
	float st = floor(t * 4.0) * 0.25;
	vec4 c = sf_cells(p / vec2(25.0, 20.0), 1630);
	float deep = sc_fbm(p / vec2(28.0, 13.0) + vec2(st * 0.16, st * 0.05), 1633);
	vec3 col = FO_SEA[deep + (b - 0.5) * 0.12 > 0.56 ? 3 : (deep > 0.40 ? 2 : 1)];
	col = mix(col, FO_ICE[1], 0.16);
	// Reflexo curto em cada placa, sempre no alto à esquerda.
	float g = c.z + c.w * 1.2;
	if (g > -0.52 && g < -0.42 && c.x > 0.18) col = mix(col, FO_ICE[3], 0.62);
	if (c.x < 0.030) return FO_SEA[0];
	if (c.x < 0.085) col = c.w < 0.05 ? FO_ICE[3] : FO_ICE[1];
	else if (c.x < 0.13) col = mix(col, FO_ICE[1], 0.45);
	if (rim < 1.2) col = FO_ICE[4];
	else if (rim < 4.0 && b < 0.62) col = FO_ICE[2];
	return col;
}

// Rachaduras do gelo fino. Passam da borda do tile: com um corpo em cima ainda se vê a ponta dos riscos. Estágio 1: estrela de
// riscos brancos com sombra. 2: o tile inteiro solto em cacos, com água subindo no meio.
void fo_cracks(ivec2 ap, ivec2 tile, inout vec3 col, float t) {
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			ivec2 tt = tile + ivec2(i, j);
			int stage = fo_data(tt).y & 3;
			if (stage == 0) continue;
			vec2 v = vec2(ap - tt * 16) + 0.5 - vec2(8.0) - vec2(sc_hash(tt, 1640) - 0.5, sc_hash(tt, 1641) - 0.5) * 3.0;
			float r = length(v * vec2(1.0, 1.12));
			float n = stage == 1 ? 6.0 : 9.0;
			float a = (atan(v.y, v.x) / 6.2831853 + 0.5) * n + sc_hash(tt, 1642) * 3.0;
			float k = mod(floor(a), n);
			float reach = (stage == 1 ? 9.0 : 14.0) + sc_hash(ivec2(tt.x * 7 + int(k), tt.y), 1643) * 6.0;
			float bend = (sc_noise(vec2(r / 3.0, k * 5.0 + float(tt.x)), 1644) - 0.5) * 4.5 * smoothstep(1.0, 5.0, r);
			float off = (fract(a) - 0.5) * 6.2831853 / n * r + bend;
			bool ray = r < reach && abs(off) < (r < reach * 0.55 ? 1.05 : 0.6);
			bool under = r < reach && off > 0.0 && off < 2.4;
			if (stage == 2) {
				float ring = r + (sc_hash(ivec2(int(k), tt.x + tt.y), 1645) - 0.5) * 3.0;
				float slab = sc_hash(ivec2(int(k) + int(ring > 6.0) * 11, tt.x * 3 + tt.y), 1646);
				if (r < 12.5) col = slab < 0.36 ? FO_SEA[1] : (slab < 0.7 ? mix(col, FO_ICE[2], 0.45) : mix(col, FO_ICE[0], 0.4));
				if (ring < 2.6) {
					col = FO_SEA[0];
					continue;
				}
				if (abs(ring - 6.5) < 0.7 || abs(ring - 12.0) < 0.6) ray = true;
			}
			if (ray) col = FO_ICE[4];
			else if (under) col = mix(col, FO_SEA[0], 0.75);
		}
	}
}

// Espuma que corre: `s` anda com a água, `c` atravessa. Cordões com cabeça clara e cauda pontilhada, e blocos de gelo à deriva.
// Tudo desliza por pixels inteiros. `fast`: a corrente da galeria.
vec3 fo_stream(vec2 s_c, float bank, float b, float t, bool fast) {
	float v = fast ? 60.0 : 35.0; // px de arte por s: a velocidade com que o jogador é levado
	float go = floor(t * v);
	vec2 q = vec2(s_c.x - go, s_c.y);
	float n = sc_fbm(vec2(q.x / 44.0, q.y / 7.0), 1650) + (b - 0.5) * 0.10;
	vec3 col = FO_SEA[n > 0.60 ? 3 : (n > 0.42 ? 2 : 1)];
	if (bank < 5.0) col = FO_SEA[n > 0.5 ? 2 : 0];
	// Cordões: uma faixa por linha de 5 px, cada um com o seu compasso.
	float row = floor((q.y + sin(s_c.x * 0.05) * 2.0) / 5.0);
	float ry = q.y + sin(s_c.x * 0.05) * 2.0 - row * 5.0;
	float span = 46.0 + sc_hash(ivec2(int(row), 3), 1651) * 34.0;
	float lead = fract(row * 0.618) * 80.0 + sc_hash(ivec2(int(row), 5), 1652) * 9.0; // vizinhas nunca emparelham
	float cell = floor((q.x + lead) / span);
	float u = q.x + lead - cell * span;
	float key = sc_hash(ivec2(int(cell), int(row)), 1653);
	float size = (fast ? 30.0 : 20.0) + key * 16.0;
	if (key < (fast ? 0.80 : 0.62)) {
		float back = size - u; // 0 na cabeça, cresce para trás
		if (back >= 0.0 && back < size) {
			float wide = back < 3.0 ? 1.0 + back * 0.5 : (back < size * 0.4 ? 1.6 : 0.8);
			if (abs(ry - 2.5) < wide) {
				bool solid = back < size * 0.45 || b < 1.0 - back / size;
				if (solid) col = back < size * 0.35 ? FO_FOAM : FO_SEA[4];
			}
		}
	}
	// Bloco de gelo solto, um a cada tanto, com sombra e a esteira atrás.
	vec2 g = vec2(floor(q.x / 58.0), floor(s_c.y / 21.0));
	float gk = sc_hash(ivec2(g), 1654);
	if (gk < 0.42) {
		vec2 l = vec2(q.x - g.x * 58.0 - 14.0 - gk * 60.0, s_c.y - g.y * 21.0 - 10.0);
		float bob = mod(floor(t * 3.0 + gk * 20.0), 4.0) < 2.0 ? 0.0 : 1.0;
		float d = max(abs(l.x) + abs(l.y) * 0.45, abs(l.y) * 1.5 + abs(l.x) * 0.25) - 5.0 - gk * 6.0;
		if (d < 0.0) return d > -1.4 ? (l.y < 0.0 ? FO_FOAM : FO_ICE[1]) : (l.x + l.y < -1.0 ? FO_ICE[3] : FO_ICE[2]);
		if (d < 1.6 + bob && l.y > 0.0) return FO_SEA[0];
	}
	return col;
}

// Quanto a margem entra na água (> 0) ou recua para o chão (< 0), em px de arte: enseadas largas mais o dente de cada coluna.
// `edge`: qual das margens. O mesmo valor serve aos dois lados da linha do tile.
float fo_lip(int along, int edge) {
	int k = floor_div(along + (edge & 3) * 2, 6);
	float wide = sc_noise(vec2(float(k) * 6.0 / 25.0, float(edge) * 5.0), 1660);
	return clamp(floor((wide - 0.5) * 11.0 + (sc_hash(ivec2(k, edge), 1661) - 0.5) * 2.6 + 0.5), -FO_REACH, FO_REACH);
}

// Água num canal, num buraco ou na galeria. `frozen`: canal represado (chão). A margem é pintada aqui.
vec3 fo_canal(ivec2 ap, ivec2 tile, ivec2 lp, ivec2 data, bool frozen, float b, float t) {
	int id = ((data.y >> 2) & 3) - 1;
	bool deep = data.x == FO_DEEP;
	ivec2 dn = fo_data(tile + ivec2(0, -1));
	ivec2 ds = fo_data(tile + ivec2(0, 1));
	ivec2 dw = fo_data(tile + ivec2(-1, 0));
	ivec2 de = fo_data(tile + ivec2(1, 0));
	#define FO_IN(d) (deep ? d.x == FO_DEEP : ((d.y >> 2) & 3) != 0)
	vec2 p = vec2(ap);
	float top = FO_IN(dn) ? 99.0 : float(lp.y) + 0.5;
	float low = FO_IN(ds) ? 99.0 : 15.5 - float(lp.y);
	float left = FO_IN(dw) ? 99.0 : float(lp.x) + 0.5;
	float right = FO_IN(de) ? 99.0 : 15.5 - float(lp.x);
	#undef FO_IN
	// Margem: cabeças de coluna de 6 px que avançam na água ou recuam para o chão, em enseadas (fo_lip).
	int step_x = floor_div(ap.x + (tile.y & 1) * 3, 6);
	float face = 9.0; // altura da parede do canal vista de frente, só na margem do norte
	float lip_n = fo_lip(ap.x, tile.y * 2);
	float lip_s = fo_lip(ap.x, tile.y * 2 + 1);
	float lip_w = fo_lip(ap.y, tile.x * 2 + 907);
	float lip_e = fo_lip(ap.y, tile.x * 2 + 908);
	// Fim do canal: a água some debaixo de uma laje de colunas, mais funda no meio.
	bool mouth = id > 0 && low < 90.0;
	if (mouth) lip_s += 3.0 + floor(sc_hash(ivec2(floor_div(ap.x, 9), 7), 1669) * 5.0);
	if (top < lip_n || low < lip_s || left < lip_w || right < lip_e) {
		// Onde o gelo do chão chega à beira, quem avança é a plataforma de gelo, com a quina branca.
		ivec2 side = top < lip_n ? dn : (low < lip_s ? ds : (left < lip_w ? dw : de));
		if (side.x == FO_SLICK) {
			float cut = min(min(top < lip_n ? lip_n - top : 99.0, low < lip_s ? lip_s - low : 99.0), min(left < lip_w ? lip_w - left : 99.0, right < lip_e ? lip_e - right : 99.0));
			return cut < 1.0 ? FO_ICE[4] : FO_ICE[b < 0.5 ? 3 : 2];
		}
		// Topo das colunas da beira: molhado, com fio de luz e sal.
		float in_px = min(min(top < lip_n ? lip_n - top : 99.0, low < lip_s ? lip_s - low : 99.0), min(left < lip_w ? lip_w - left : 99.0, right < lip_e ? lip_e - right : 99.0));
		if (in_px < 1.0) return low < lip_s || right < lip_e ? f_moss[3] : f_moss[0];
		return sc_hash(ap >> 1, 1664) < 0.10 ? f_litter[2] : f_moss[2];
	}
	float wall_y = top - lip_n;
	if (wall_y < face && min(left, right) > 3.0) {
		// Cara das colunas até a linha da água.
		int lx = ap.x + (tile.y & 1) * 3 - step_x * 6;
		int tone = lx == 0 ? 3 : (lx < 3 ? 2 : (lx < 5 ? 1 : 0));
		if (wall_y > face - 3.0) tone = max(0, tone - 1);
		vec3 rock = f_moss[tone];
		// Com gelo em cima, a espessura dele e os pingentes.
		if (dn.x == FO_SLICK && wall_y < 3.0 + floor(sc_hash(ivec2(ap.x >> 1, tile.y), 1677) * 5.0)) return FO_ICE[wall_y < 1.5 ? 3 : (wall_y < 3.0 ? 1 : ((ap.x & 1) == 0 ? 4 : 0))];
		if (wall_y > face - 4.0 && wall_y < face - 2.0 && sc_hash(ap, 1665) < 0.45) rock = f_litter[2] * 0.85; // linha de cracas
		else if (wall_y > face - 2.0) rock = mix(rock, FO_ALGA, 0.7);
		return rock;
	}
	float bank = min(min(wall_y - face, low - lip_s), min(left - lip_w, right - lip_e));
	bool east = id == 0 || deep;
	vec2 sc = east ? p : vec2(p.y, -p.x);
	if (frozen) {
		float run = sc.x - FO_DAM[id];
		float front = foam_front[id] + (sc_noise(p / 5.0, 1666) - 0.5) * 14.0;
		if (run < front) {
			if (front - run < 3.0 && foam_front[id] < 9.0e5) return FO_FOAM;
			// A água parou no meio do movimento: os cordões viraram cristas de gelo.
			vec3 ice = fo_ice(ap, b, bank < 0.0 ? 0.0 : bank + 1.2, t);
			float sway = sc.y + sin(sc.x * 0.05) * 2.0 + (sc_noise(vec2(sc.x / 11.0, 3.0), 1676) - 0.5) * 7.0;
			float row = floor(sway / 7.0);
			float rib = sway - row * 7.0;
			float bit = sc_noise(vec2(sc.x / 15.0, row * 7.0), 1667);
			if (bit > 0.58 && rib < 3.0) return rib < 1.0 ? FO_ICE[4] : (rib < 2.0 ? FO_ICE[3] : FO_ICE[0]);
			if (run < 7.0 && b < 0.7) return FO_ICE[4];
			return ice;
		}
	}
	vec3 col = fo_stream(sc, bank, b, t, deep);
	// Raso: do pé da margem saem cabeças de coluna afogadas, em línguas largas ou nenhuma. É água como a outra.
	float shelf = (sc_noise(p / vec2(25.0, 21.0), 1683) - 0.36) * 34.0 + (sc_noise(p / 5.0, 1684) - 0.5) * 6.0;
	if (bank < shelf && bank > 0.0 && col != FO_FOAM) {
		float seam;
		vec4 hx = fo_hex(p, 11.0, seam);
		float lit = dot(hx.xy, vec2(-0.5, -0.86));
		if (seam < 0.8) col = FO_SEA[1];
		else if (seam < 2.0 && lit > 0.8) col = mix(FO_SEA[4], FO_SEA[3], 0.5);
		else col = mix(FO_SEA[3], f_moss[sc_hash(ivec2(hx.zw), 1685) > 0.5 ? 2 : 1], 0.40);
		if (shelf - bank < 1.6) col = b < 0.5 ? FO_SEA[4] : FO_SEA[3];
	}
	// Espuma na margem: engrossa e afina andando com a corrente.
	float lace = sc_noise(vec2((sc.x - floor(t * (deep ? 60.0 : 35.0))) / 7.0, sc.y / 9.0), 1668);
	// Remanso: em alguns trechos a espuma se junta e avança pela água.
	float pool = max(0.0, sc_noise(vec2(sc.x / 23.0, bank == wall_y - face || bank == left - lip_w ? 3.0 : 9.0), 1678) - 0.60) * 26.0;
	if (bank < 1.0 + lace * (2.6 + pool)) col = bank < 1.0 || lace > 0.45 ? FO_FOAM : FO_SEA[4];
	// Encontro de dois canais: a corrente de um bate na do outro e ferve, em vez de emendar numa linha.
	if (id >= 0) {
		int ow = ((dw.y >> 2) & 3) - 1;
		int oe = ((de.y >> 2) & 3) - 1;
		float seam = min(ow >= 0 && ow != id ? float(lp.x) + 0.5 : 99.0, oe >= 0 && oe != id ? 15.5 - float(lp.x) : 99.0);
		if (seam < 13.0) {
			float churn = sc_noise(p / vec2(3.5, 2.6) + vec2(floor(t * 8.0) * 0.6, floor(t * 6.0) * 0.8), 1675);
			if (churn > 0.36 + seam * 0.032) col = churn > 0.60 ? FO_FOAM : FO_SEA[4];
			else if (seam < 8.0) col = FO_SEA[2];
		}
	}
	if (id >= 0 && !frozen) {
		float gap = FO_DAM[id] - sc.x;
		// Represado: a água sobe contra o gelo, em arcos que voltam.
		if (gap >= 0.0 && gap < 22.0 && foam_front[id] >= 0.0) {
			float arc = gap + sin(sc.y * 0.35) * 2.0 - mod(floor(t * 9.0), 7.0);
			if (gap < 2.5 + lace * 3.0 || (mod(arc, 7.0) < 1.6 && b < 1.1 - gap / 24.0)) col = FO_FOAM;
		}
		// Na laje do fim a água bate e revira; embaixo dela, só o escuro.
		float gulp = low - lip_s;
		if (mouth && gulp < 2.5) col = FO_SEA[0];
		else if (mouth && gulp < 6.0 + lace * 5.0) col = sc_noise(p / 2.5 + vec2(0.0, floor(t * 8.0) * 0.7), 1674) > 0.42 ? FO_FOAM : FO_SEA[4];
	}
	return col;
}

// Buraco no gelo: dente de gelo quebrado em volta, a espessura à vista do lado de lá e cacos boiando na água preta.
vec3 fo_hole(ivec2 ap, ivec2 tile, ivec2 lp, float b, float t) {
	ivec4 near = ivec4(fo_data(tile + ivec2(0, -1)).x, fo_data(tile + ivec2(0, 1)).x, fo_data(tile + ivec2(-1, 0)).x, fo_data(tile + ivec2(1, 0)).x);
	// Do lado do gelo o dente come até FO_REACH px do vizinho. Do lado da pedra não há dente: a água vai até ela.
	vec4 gap = vec4(float(lp.y) + 0.5, 15.5 - float(lp.y), float(lp.x) + 0.5, 15.5 - float(lp.x));
	float shore = 99.0;
	for (int k = 0; k < 4; k++) {
		if (near[k] == FO_THIN || near[k] == FO_SLICK) gap[k] += FO_REACH;
		else {
			if (near[k] != FO_HOLE) shore = min(shore, gap[k] - floor(sc_noise(vec2(ap) / 4.0, 1679) * 3.4));
			gap[k] = 99.0;
		}
	}
	if (shore < 0.0) return vec3(-1.0); // pedra
	float top = gap.x;
	float low = gap.y;
	float left = gap.z;
	float right = gap.w;
	// Dentes: duas ondas de serra desencontradas.
	float tx = abs(mod(float(ap.x) + sc_hash(ivec2(ap.x / 9, tile.y), 1670) * 4.0, 9.0) - 4.5) * 0.62;
	float ty = abs(mod(float(ap.y) + sc_hash(ivec2(tile.x, ap.y / 8), 1671) * 4.0, 8.0) - 4.0) * 0.62;
	float d = min(min(top - tx, low - tx), min(left - ty, right - ty));
	vec2 k = vec2(min(left, right), min(top, low));
	if (k.x < 16.0 && k.y < 16.0) d = min(d, (k.x + k.y) * 0.72 - 8.5);
	d += (sc_noise(vec2(ap) / 4.0, 1674) - 0.5) * 3.0 - sc_noise(vec2(ap) / 11.0, 1686) * 2.6;
	if (d >= 0.0 && shore < 2.0) return shore < 1.0 ? FO_INK : FO_FOAM; // beira da pedra: linha de tinta e espuma
	if (d < 0.0) return d > -1.2 ? FO_ICE[4] : (d > -3.0 ? FO_ICE[2] : vec3(-1.0)); // -1: ainda é o piso em volta
	if (top < 90.0 && top - tx < 3.6) return top - tx < 1.2 ? FO_ICE[3] : FO_ICE[top - tx < 2.6 ? 1 : 0];
	float st = floor(t * 5.0) * 0.2;
	vec2 p = vec2(ap);
	float n = sc_fbm(p / vec2(13.0, 7.0) + vec2(st * 0.22, sin(st) * 0.2), 1672);
	vec3 col = n > 0.62 ? FO_SEA[2] : FO_SEA[0];
	if (d < 1.4 && b < 0.6) col = FO_SEA[4];
	vec2 g = floor((p + vec2(floor(st * 1.3), 0.0)) / 11.0);
	float key = sc_hash(ivec2(g), 1673);
	if (key < 0.34) {
		vec2 l = p + vec2(floor(st * 1.3), 0.0) - g * 11.0 - 5.5;
		float e = abs(l.x + l.y * (key > 0.17 ? 0.5 : -0.4)) + abs(l.y) * 1.3 - 1.6 - key * 7.0;
		if (e < 0.0) col = l.y < 0.0 ? FO_ICE[4] : FO_ICE[2];
	}
	return col;
}

// Sulco por onde a pedra corre: a rocha foi gasta em calha, com riscos de arrasto e entalhes em V cheios de sal que apontam
// para o canal. O que ela já percorreu fica raspado, com lascas. As setas acendem em sequência com o jogador por perto.
bool fo_groove(ivec2 ap, float b, float t, inout vec3 col) {
	for (int i = 0; i < 3; i++) {
		vec4 r = foam_rail[i];
		vec2 run = r.zw - r.xy;
		vec2 dir = sign(run) * step(vec2(1.0), abs(run));
		float len = abs(run.x) + abs(run.y);
		vec2 v = vec2(ap) + 0.5 - r.xy;
		float a = dot(v, dir);
		float c = dot(v, vec2(-dir.y, dir.x));
		if (len < 1.0 || a < -20.0 || a > len || abs(c) > 16.0) continue;
		float wob = (sc_noise(vec2(a / 9.0, float(i) * 7.0 + sign(c)), 1680) - 0.5) * 4.0;
		float side = 12.5 + wob - abs(c);
		if (a < -8.0) side -= (-8.0 - a) * 0.9; // ponta arredondada, atrás de onde a pedra dormia
		if (side < 0.0) {
			if (side > -2.0 && sc_hash(ap >> 1, 1681) < 0.35) col = f_moss[3]; // terra que a pedra empurrou para fora
			return false;
		}
		bool shade = dir.x != 0.0 ? c * dir.x < 0.0 : c * dir.y > 0.0; // parede do norte ou do oeste: na sombra
		if (side < 1.3) {
			col = shade ? f_moss[0] : f_moss[4];
			return true;
		}
		float line = sc_noise(vec2(a / 24.0, floor(c) * 3.0), 1682);
		int tone = side < 3.0 && shade ? 0 : 1;
		if (line > 0.66) tone += 1;
		else if (line < 0.22) tone = 0;
		col = f_moss[tone];
		float gone = foam_gone[i];
		if (a < gone) {
			// Raspado agora: pó de gelo e lascas.
			if (line > 0.38) col = mix(f_moss[2], FO_ICE[3], line > 0.62 ? 0.62 : 0.28);
			ivec2 q = ivec2(floor(vec2(ap) / 3.0));
			if (sc_hash(q, 1683) < 0.07) {
				ivec2 l = ap - q * 3;
				if (l.y == 0 && l.x < 2) col = f_litter[3];
				else if (l.y == 1 && l.x < 2) col = f_moss[0];
			}
			return true;
		}
		float seg = floor(a / 17.0);
		float u = a - seg * 17.0 + abs(c) * 0.85 - 11.0;
		if (abs(c) < 8.5 && u > 0.0 && u < 3.6 && a > 15.0) {
			float beat = mod(floor(t * 7.0) - seg, 7.0);
			bool hot = foam_call[i] > 0.5 && beat < 2.0;
			col = u < 1.0 ? FO_INK : (hot ? vec3(1.0, 0.93, 0.62) : (foam_call[i] > 0.5 ? f_litter[3] : f_litter[2]));
		}
		return true;
	}
	return false;
}

// Pé da parede: sombra e lascas de coluna.
vec3 fo_wall_foot(ivec2 ap, ivec2 tile, ivec2 lp, float b, vec3 col) {
	vec2 p = vec2(ap);
	if (kind_at(tile + ivec2(0, -1)) == WALL) {
		float s = float(lp.y) + (sc_noise(p / 5.0, 1617) - 0.5) * 5.0;
		if (s < 8.0 - b * 3.0) col *= vec3(0.50, 0.50, 0.60);
		ivec2 rc = ivec2(floor_div(ap.x, 11), tile.y);
		float rk = sc_hash(rc, 1618);
		vec2 r = vec2(ap - ivec2(rc.x * 11, tile.y * 16)) - vec2(3.0 + rk * 6.0, 4.0 + sc_hash(rc, 1619) * 5.0);
		float rr = max(abs(r.x), abs(r.x) * 0.5 + abs(r.y) * 1.1);
		float size = 2.0 + rk * 5.0;
		if (rk < 0.55 && rr < size) col = rr > size - 1.0 ? (r.y > 0.0 ? FO_INK : f_moss[4]) : (r.y > 0.6 ? f_moss[1] : f_moss[3]);
	}
	if (kind_at(tile + ivec2(-1, 0)) == WALL && float(lp.x) + (sc_noise(p / 5.0, 1619) - 0.5) * 5.0 < 5.0 - b * 3.0) col *= vec3(0.55, 0.55, 0.65);
	return col;
}

// Chão e água das ilhas. Uma função só, com um fo_canal e um fo_hole: cada chamada a mais custa segundos ao compilar o shader.
vec3 foam_floor(ivec2 ap, ivec2 tile, ivec2 lp, bool water, float t) {
	float b = sc_bayer(ap);
	vec2 p = vec2(ap);
	ivec2 here = fo_data(tile);
	ivec2 from = ivec2(0); // o tile (vizinho ou este) que manda no pixel
	bool canal = ((here.y >> 2) & 3) != 0 || (water && here.x != FO_HOLE);
	bool pit = water && !canal;
	float brink = 99.0; // px até o canal vizinho
	if (!canal && !pit) {
		// A menos de FO_REACH px de um canal ou de um buraco, o vizinho pode passar para cá.
		ivec2 to = ivec2(lp.x < 8 ? -1 : 1, lp.y < 8 ? -1 : 1);
		for (int k = 0; k < 2; k++) {
			ivec2 o = k == 0 ? ivec2(to.x, 0) : ivec2(0, to.y);
			ivec2 at = fo_data(tile + o);
			int l = k == 0 ? lp.x : lp.y;
			float past = to[k] < 0 ? float(l) + 0.5 : 15.5 - float(l);
			if (((at.y >> 2) & 3) != 0 || at.x == FO_DEEP) {
				float lip = k == 0 ? fo_lip(ap.y, (tile.x + o.x) * 2 + (o.x < 0 ? 908 : 907)) : fo_lip(ap.x, (tile.y + o.y) * 2 + (o.y < 0 ? 1 : 0));
				if (k == 0 || o.y < 0) brink = min(brink, past + lip); // a margem do norte é alta: o respingo não chega em cima dela
				if (past < -lip) {
					canal = true;
					from = o;
				}
			} else if (at.x == FO_HOLE && past < FO_REACH && (here.x == FO_THIN || here.x == FO_SLICK)) {
				pit = true;
				from = o;
			}
		}
	}
	if (canal) return fo_canal(ap, tile + from, lp - from * 16, fo_data(tile + from), kind_at(tile + from) == FLOOR, b, t);
	if (pit) {
		vec3 bite = fo_hole(ap, tile + from, lp - from * 16, b, t);
		if (bite.x >= 0.0) return bite;
	}
	// O contorno dos materiais é lido num ponto deslocado pelo ruído: nada de quina de tile.
	vec2 q = p + 0.5 + (vec2(sc_noise(p / 9.0, 1613), sc_noise(p / 9.0, 1614)) - 0.5) * 9.0 + (vec2(sc_noise(p / 3.0, 1615), sc_noise(p / 3.0, 1616)) - 0.5) * 2.5;
	vec2 g = q / 16.0 - 0.5;
	ivec2 o = ivec2(floor(g));
	vec2 f = g - vec2(o);
	float ice = 0.0;
	float thin = 0.0;
	for (int k = 0; k < 4; k++) {
		ivec2 c = ivec2(k & 1, k >> 1);
		int e = fo_data(o + c).x;
		float w = (c.x == 1 ? f.x : 1.0 - f.x) * (c.y == 1 ? f.y : 1.0 - f.y);
		if (e == FO_SLICK) ice += w;
		else if (e == FO_THIN || e == FO_HOLE) thin += w;
	}
	float rock = 1.0 - ice - thin;
	vec3 col;
	if (thin > max(ice, rock)) {
		col = fo_thin(ap, b, (thin - max(ice, rock)) * 8.0, t);
		fo_cracks(ap, tile, col, t);
	} else if (ice > rock) {
		col = fo_ice(ap, b, (ice - rock) * 8.0, t);
		if (rock < 0.02 && thin < 0.02 && fo_ray(p, b) > 1.0) col = min(col * 1.12, vec3(1.0));
		fo_groove(ap, b, t, col);
	} else {
		float near = max(ice, thin);
		col = fo_rock(ap, b, near * 2.2 - 0.2, t);
		if (rock - near < 0.16 && near > 0.0) col = f_moss[0]; // sombra da espessura do gelo
		fo_groove(ap, b, t, col);
	}
	// Beira do canal: a água que respinga escurece a pedra, embranquece o gelo e deixa restos de espuma, mais longe aqui que ali.
	if (brink < 14.0) {
		float splash = 1.0 + (sc_noise(p / vec2(17.0, 15.0), 1731) - 0.22) * 17.0 + (sc_noise(p / 3.0, 1732) - 0.5) * 4.0;
		if (brink < splash) {
			if (ice > rock) col = brink < splash - 2.0 ? mix(col, FO_ICE[4], 0.42) : FO_ICE[3];
			else col *= vec3(0.62, 0.66, 0.74);
			if (sc_noise(p / 2.6, 1733) > 0.80 - max(0.0, 4.0 - brink) * 0.05) col = brink < 5.0 ? FO_FOAM : FO_SEA[4];
		}
	}
	return fo_wall_foot(ap, tile, lp, b, col);
}

// Parede da gruta: órgão de colunas de basalto. Pés desencontrados na areia, topo em degraus, linha da maré com cracas,
// limo embaixo e pingentes de gelo pendurados. No alto, as mesmas colunas vistas de cima, no escuro e com geada.
vec3 foam_wall(ivec2 ap, ivec2 tile, ivec2 lp, float t, out bool hole) {
	hole = false;
	float b = sc_bayer(ap);
	vec2 p = vec2(ap);
	bool s = kind_at(tile + ivec2(0, 1)) == WALL;
	int col_x = floor_div(ap.x + int(sc_noise(vec2(p.x / 17.0, 3.0), 1700) * 4.0), 7);
	int lx = ap.x + int(sc_noise(vec2(p.x / 17.0, 3.0), 1700) * 4.0) - col_x * 7;
	int up = 99;
	int base_y = tile.y;
	if (!s) up = 15 - lp.y;
	else if (kind_at(tile + ivec2(0, 2)) != WALL) {
		up = 31 - lp.y;
		base_y += 1;
	}
	float key = sc_hash(ivec2(col_x, base_y), 1701);
	// Pés em degraus de até 5 px e cantos comidos: a parede sai da areia coluna por coluna, sem régua.
	int foot = up < 90 ? int(floor(key * 6.0)) : 0;
	up -= foot;
	if (up < 0 || (up < 2 && (lx == 0 || lx == 6)) || (up == 0 && (lx == 1 || lx == 5))) {
		hole = true;
		return vec3(0.0);
	}
	bool n = kind_at(tile + ivec2(0, -1)) == WALL;
	bool w = kind_at(tile + ivec2(-1, 0)) == WALL;
	bool e = kind_at(tile + ivec2(1, 0)) == WALL;
	float cut_n = n ? 99.0 : float(lp.y) - floor(sc_hash(ivec2(col_x, tile.y), 1702) * 5.0);
	int row = floor_div(ap.y, 5);
	float cut_w = w ? 99.0 : float(lp.x) - floor(sc_hash(ivec2(tile.x, row), 1703) * 4.0);
	float cut_e = e ? 99.0 : 15.0 - float(lp.x) - floor(sc_hash(ivec2(tile.x, row), 1704) * 4.0);
	float d = min(cut_n, min(cut_w, cut_e));
	if (d < 0.0) {
		hole = true;
		return vec3(0.0);
	}
	int tall = (kind_at(ivec2(tile.x, base_y - 1)) == WALL ? 21 : 9) + int(sc_hash(ivec2(col_x, base_y), 1705) * 7.0);
	vec3 col;
	if (up < tall) {
		int tone = lx == 0 ? 4 : (lx < 3 ? 3 : (lx < 5 ? 2 : (lx < 6 ? 1 : 0)));
		if (key > 0.62) tone = max(0, tone - 1);
		int band = up + int(key * 9.0);
		if (band - (band / 9) * 9 == 0 && lx < 6) tone = max(0, tone - 2); // fratura horizontal
		if (up < 7) tone = max(0, tone - 1);
		col = f_moss[tone];
		if (up < 6 + int(sc_hash(ivec2(ap.x >> 1, base_y), 1706) * 3.0)) col = mix(col, FO_ALGA, up < 3 ? 0.75 : 0.5);
		else if (up < 10 && sc_hash(ap, 1707) < 0.30) col = f_litter[2] * 0.9;
		if (up == 0 || (up < 3 && (lx == 0 || lx == 6))) col = FO_INK;
		if (up >= tall - 2) col = up == tall - 1 ? f_moss[4] : f_moss[3];
		// Pingentes: feixes, não uma franja.
		int ic = floor_div(ap.x, 4);
		float cold = sc_noise(vec2(p.x / 26.0, float(base_y)), 1708);
		int len = int((cold - 0.42) * 34.0 * (0.35 + sc_hash(ivec2(ic, base_y), 1709)));
		int down = tall - 1 - up;
		if (len > 2 && down < len) {
			int ix = ap.x - ic * 4;
			int half_w = down < len / 2 ? 1 : 0;
			if (ix >= 1 - half_w && ix <= 1 + half_w) col = ix == 1 ? FO_ICE[4] : (ix == 0 ? FO_ICE[3] : FO_ICE[1]);
			else if (ix == 2 + half_w) col = FO_INK;
		}
	} else {
		float edge;
		vec4 h = fo_hex(p, 13.0, edge);
		float k = sc_hash(ivec2(h.zw), 1710);
		int tone = k > 0.55 ? 1 : 0;
		float lit = dot(h.xy, vec2(-0.5, -0.86));
		if (edge < 0.8) tone = -1;
		else if (edge < 2.0) tone += lit > 0.8 ? 1 : 0;
		col = tone < 0 ? FO_INK : f_moss[tone] * 0.86;
		float frost = sc_fbm((p - h.xy) / 40.0, 1711);
		if (frost > 0.55 && edge > 1.0 && lit > -3.0) col = mix(col, FO_ICE[1], edge > 2.4 ? 0.42 : 0.62);
		if (d < 2.0) col = f_moss[3];
	}
	if (d < 1.0) col = FO_INK;
	return col;
}
