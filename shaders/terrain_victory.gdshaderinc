// Estrada Vitória (ground_style 17 de terrain.gdshader; plano 2026-12-22-kanto-mapas-secretos, S4v): a última subida antes da
// Liga. Uma via cerimonial de pedra clara, em lances de degraus gastos e patamares, sobe por dentro de uma montanha escura e
// se divide para as duas portas; o tronco velho segue reto e some na parede trincada. f_moss: rocha da montanha, 5 tons.
// f_litter: pedra da via, 4 tons. Quanto mais ao norte, mais fendas acesas (vi_heat).
// Canal R: o que se vê (a sala fechada aparece como rocha; VictoryArt.unseen). Canal B: sala + 1 (0 fora de sala). Canal A:
// bit 0 entulho do desabamento. A via, os lances e as salas saem só da posição, com os números de VictoryLayout.

const vec3 VI_INK = vec3(0.055, 0.040, 0.047);
const vec3 VI_HOT[4] = vec3[4](vec3(0.290, 0.085, 0.063), vec3(0.620, 0.190, 0.082), vec3(0.930, 0.450, 0.140), vec3(1.000, 0.800, 0.400));
const vec3 VI_GOLD[3] = vec3[3](vec3(0.290, 0.215, 0.120), vec3(0.560, 0.425, 0.200), vec3(0.860, 0.710, 0.380));
const vec3 VI_CLAY[4] = vec3[4](vec3(0.235, 0.165, 0.130), vec3(0.385, 0.280, 0.205), vec3(0.470, 0.350, 0.255), vec3(0.580, 0.450, 0.330));
const vec3 VI_STRAW[4] = vec3[4](vec3(0.225, 0.150, 0.075), vec3(0.440, 0.320, 0.150), vec3(0.640, 0.490, 0.245), vec3(0.810, 0.680, 0.400));
const vec3 VI_WOOD[4] = vec3[4](vec3(0.105, 0.065, 0.055), vec3(0.200, 0.120, 0.085), vec3(0.310, 0.190, 0.120), vec3(0.440, 0.290, 0.180));
// Portões (VictoryLayout.GATE_Y) e chegada de cada salão pelo sul, em tiles.
const float VI_GATE[3] = float[3](-30.0, -116.0, -202.0);
const float VI_SOUTH[3] = float[3](30.0, -52.0, -138.0);
const float VI_FLIGHT = 96.0; // px de arte de um lance e um patamar
const float VI_STEPS = 40.0; // destes, os do lance: cinco degraus de 8

ivec2 vi_data(ivec2 t) {
	vec2 v = texelFetch(map_tex, wrap_tile(t), 0).ba;
	return ivec2(v * 255.0 + 0.5);
}

int vi_hall(float ty) {
	return ty > -41.0 ? 0 : (ty > -127.0 ? 1 : 2);
}

// Calor da montanha: nada na chegada, um fio de brasa junto do primeiro portão, fendas no segundo salão, muito no terceiro.
float vi_heat(vec2 p) {
	return clamp((-22.0 - p.y / 16.0) / 150.0, 0.0, 1.0);
}

float vi_seg(vec2 q, vec2 a, vec2 b) {
	vec2 ab = b - a;
	return distance(q, a + ab * clamp(dot(q - a, ab) / dot(ab, ab), 0.0, 1.0));
}

// Tom da pedra em cada salão: cinza na chegada, ferrugem quente no segundo, carvão e cinza fria no alto.
vec3 vi_tone(int h) {
	return h == 0 ? vec3(1.0) : (h == 1 ? vec3(1.24, 0.96, 0.82) : vec3(0.80, 0.77, 0.84));
}

// A volta larga do segundo salão: a trilha das carroças sai da via antes da crista e entra nela de novo ao norte. Px até a beira.
float vi_track(vec2 p) {
	if (p.y < -1720.0 || p.y > -1250.0 || p.x < 20.0) return -99.0;
	vec2 q = (p + (vec2(sc_noise(p / 34.0, 1920), sc_noise(p / 34.0, 1921)) - 0.5) * 14.0) / 16.0;
	float d = min(vi_seg(q, vec2(2.0, -80.0), vec2(20.0, -83.0)), vi_seg(q, vec2(20.0, -83.0), vec2(31.5, -88.5)));
	d = min(d, min(vi_seg(q, vec2(31.5, -88.5), vec2(31.5, -97.0)), vi_seg(q, vec2(31.5, -97.0), vec2(19.0, -104.0))));
	return (2.7 - d) * 16.0;
}

// Terra batida pelas rodas: dois sulcos com a beira levantada, travessas onde o chão afundava e cascalho varrido para fora.
vec3 vi_cart(ivec2 ap, float inside, float b, vec3 tone, vec3 col) {
	vec2 p = vec2(ap);
	float mid = 43.0 - inside; // px do eixo da trilha
	vec3 dirt = VI_CLAY[sc_fbm(p / vec2(26.0, 17.0), 1922) + (b - 0.5) * 0.1 > 0.52 ? 1 : 0] * 1.05;
	if (inside < 9.0 && inside < 9.0 * sc_noise(p / 6.0, 1923) + 2.0) return b < 0.5 ? mix(col, dirt, 0.5) : col;
	float r = abs(mid - 15.0) + (sc_noise(p / 9.0, 1924) - 0.5) * 2.0;
	float worn = sc_noise(p / vec2(15.0, 12.0), 1926); // o sulco some onde a terra endureceu e alarga onde a roda patinou
	float cut = 0.8 + worn * 3.4;
	if (worn > 0.30) {
		if (r < cut) return VI_CLAY[0] * (r < cut - 1.2 ? 0.62 : 0.80);
		if (r < cut + 1.4 && sc_hash(ap >> 1, 1927) > 0.25) return VI_CLAY[2] * 0.92;
	}
	if (mid < 13.0 && sc_noise(p / vec2(5.0, 3.0), 1928) > 0.80) return VI_CLAY[1] * 0.80; // cascos

	if (sc_hash(ap >> 1, 1925) < 0.035) return f_moss[3] * tone;
	return dirt;
}

// Quadra de treino do primeiro salão: o campo de batalha riscado a cal, gasto por gerações. Devolve alfa 0 fora dos riscos.
vec4 vi_court(ivec2 ap, float b) {
	vec2 q = vec2(ap) + 0.5 - vec2(392.0, 236.0);
	vec2 a = abs(q);
	if (a.x > 150.0 || a.y > 84.0) return vec4(0.0);
	float rim = min(140.0 - a.x, 74.0 - a.y) + (sc_noise(vec2(ap) / 13.0, 1930) - 0.5) * 16.0;
	if (rim < 0.0) return vec4(0.0);
	float n = sc_fbm(vec2(ap) / vec2(40.0, 26.0), 1931) + (b - 0.5) * 0.1;
	vec4 col = vec4(VI_CLAY[n > 0.52 ? 1 : 0] * (n > 0.36 ? 0.98 : 0.84), rim < 5.0 ? (b < 0.5 ? 1.0 : 0.0) : 1.0);
	float r = length(q);
	// O campo e, no meio, a Poké Bola partida pela linha central; a caixa de cada treinador fica do lado de fora.
	float line = min(abs(a.x - 100.0) + (a.y > 58.0 ? 99.0 : 0.0), abs(a.y - 58.0) + (a.x > 101.0 ? 99.0 : 0.0));
	line = min(line, min(abs(r - 33.0), abs(r - 10.0)));
	if (r > 10.0) line = min(line, a.x);
	vec2 k = abs(a - vec2(118.0, 0.0)) - vec2(9.0, 16.0);
	line = min(line, abs(max(k.x, k.y)));
	if (r < 32.0 && r > 11.0 && q.x < 0.0 && n < 0.60 && sc_noise(vec2(ap) / 5.0, 1933) < 0.72) col.rgb = vec3(0.370, 0.150, 0.110) * (b < 0.5 ? 1.0 : 0.92);
	if (line < 1.5 && sc_noise(vec2(ap) / vec2(9.0, 7.0), 1932) + b * 0.12 < 0.70) col = vec4(f_litter[3] * (line < 0.8 ? 0.98 : 0.80), 1.0);
	return col;
}

// O sinal dele no terceiro salão: a sombra das asas abertas, queimada na pedra quando pousou. x: 0 fora, 1 carvão, 2 beira, 3 raque.
int vi_wings(vec2 p) {
	vec2 q = p - vec2(0.0, -2872.0);
	vec2 a = vec2(abs(q.x), q.y);
	if (a.x > 176.0 || a.y < -92.0 || a.y > 118.0) return 0;
	a += (vec2(sc_noise(p / 7.0, 1940), sc_noise(p / 7.0, 1941)) - 0.5) * 4.0;
	int best = 0;
	// Penas da asa: da mais alta e comprida, quase deitada, à curta junto do corpo.
	for (int k = 0; k < 8; k++) {
		float f = float(k);
		float ang = -0.62 + f * 0.235;
		vec2 dir = vec2(cos(ang), sin(ang));
		vec2 d = a - vec2(16.0 + f * 1.5, -14.0 + f * 3.4);
		float len = 164.0 - f * f * 1.35 - f * 6.0;
		float u = dot(d, dir) / len;
		float v = abs(d.x * dir.y - d.y * dir.x);
		if (u < 0.0 || u > 1.0) continue;
		float w = (6.0 + 9.0 * sin(min(1.0, u * 1.06) * 2.7)) * sqrt(max(0.0, 1.0 - pow(u, 5.0)));
		if (v < w) best = max(best, v < 1.0 ? 3 : (v > w - 2.0 ? 2 : 1));
	}
	// Corpo, pescoço, crista e cauda de três plumas.
	float body = length((a - vec2(0.0, 4.0)) / vec2(17.0, 34.0));
	if (body < 1.0) best = body > 0.90 ? 2 : 1;
	if (length((a - vec2(0.0, -40.0)) / vec2(8.0, 13.0)) < 1.0 || (a.y < -44.0 && a.y > -74.0 && a.x < 3.0 + (a.y + 74.0) * 0.16)) best = max(best, 1);
	for (int k = 0; k < 2; k++) {
		vec2 dir = k == 0 ? vec2(0.0, 1.0) : vec2(0.42, 0.907);
		float u = dot(a - vec2(0.0, 30.0), dir) / 84.0;
		float v = abs((a.x) * dir.y - (a.y - 30.0) * dir.x);
		if (u > 0.0 && u < 1.0 && v < 3.0 + 8.0 * u * sqrt(1.0 - u * u)) best = max(best, v < 1.0 ? 3 : 1);
	}
	return best;
}

// Luz do céu que entra pelas rachas do teto do terceiro salão: clarões tortos no chão, em três degraus. 0 a 3.
const vec4 VI_SKY[7] = vec4[7](vec4(-300.0, -2600.0, 74.0, 34.0), vec4(300.0, -2660.0, 60.0, 40.0), vec4(-60.0, -2440.0, 66.0, 26.0), vec4(-470.0, -2900.0, 58.0, 40.0),
	vec4(430.0, -2980.0, 76.0, 34.0), vec4(-250.0, -3060.0, 82.0, 36.0), vec4(150.0, -3030.0, 54.0, 24.0));

float vi_sky(vec2 p, float b) {
	float best = 0.0;
	for (int k = 0; k < 7; k++) {
		vec2 q = p - VI_SKY[k].xy;
		q.x += q.y * 0.7; // a luz entra inclinada
		q /= VI_SKY[k].zw;
		if (abs(q.x) > 1.3 || abs(q.y) > 1.3) continue;
		best = max(best, 1.0 - max(abs(q.x) * 0.72 + abs(q.y) * 0.62, length(q)) + (sc_noise(p / vec2(11.0, 6.0), 1945) - 0.5) * 0.16);
	}
	return floor(clamp(best * 3.4 + (b - 0.5) * 0.3, 0.0, 3.0));
}

// Px de arte para dentro da beira da via (negativo: fora). `trunk`: o tronco do meio, que segue até a parede trincada.
float vi_way(vec2 p, out bool trunk) {
	int h = vi_hall(p.y / 16.0);
	vec2 q = vec2(abs(p.x), p.y) / 16.0;
	float g = VI_GATE[h];
	float s = VI_SOUTH[h];
	float mid = 2.7 - vi_seg(q, vec2(0.0, h == 0 ? 26.0 : s - 19.0), vec2(0.0, h == 1 ? g + 20.0 : g - 12.0));
	float arm = 2.0 - min(vi_seg(q, vec2(0.0, g + 22.0), vec2(20.0, g + 8.0)), vi_seg(q, vec2(20.0, g + 8.0), vec2(20.0, g - 5.0)));
	if (h > 0) arm = max(arm, 2.0 - min(vi_seg(q, vec2(20.0, s + 6.0), vec2(20.0, s - 6.0)), vi_seg(q, vec2(20.0, s - 6.0), vec2(0.0, s - 19.0))));
	if (h == 2) arm = -9.0;
	trunk = mid > arm;
	return max(mid, arm) * 16.0;
}

// Junta entre duas lâminas de ardósia: escura, ou acesa por dentro onde o calor da montanha já chegou. Respira em passos.
vec3 vi_seam(ivec2 ap, float b, float t, float heat) {
	vec3 dark = f_moss[0] * 0.8;
	if (heat <= 0.0) return dark;
	vec2 p = vec2(ap);
	float open = sc_noise(p / vec2(64.0, 46.0), 1820) + (sc_noise(p / 9.0, 1823) - 0.5) * 0.25 - (0.88 - heat * 0.46);
	if (open < 0.0) return dark;
	float beat = sc_noise(p / 21.0 + vec2(0.0, floor(t * 5.0) * 0.07), 1824) + min(open, 0.2) + (b - 0.5) * 0.1;
	// Brasa funda, só vermelho escuro: laranja e amarelo são da lava que queima, dos avisos e dos golpes.
	return VI_HOT[beat > 0.62 ? 1 : 0] * (beat > 0.34 ? 1.0 : 0.62);
}

// Rocha da montanha: lâminas de ardósia inclinadas que afloram em conjuntos, partidas em lascas; entre elas, cascalho batido.
vec3 vi_rock(ivec2 ap, float b, float t, float heat) {
	vec2 p = vec2(ap);
	float n = sc_fbm(p / vec2(86.0, 60.0), 1801);
	vec2 w = p + (vec2(sc_noise(p / 27.0, 1803), sc_noise(p / 27.0, 1804)) - 0.5) * 15.0;
	float s = (w.x * 0.42 + w.y * 0.91) / 10.0;
	float along = w.x * 0.91 - w.y * 0.42;
	float layer = floor(s);
	float f = s - layer;
	float span = 26.0 + sc_hash(ivec2(int(layer), 3), 1805) * 34.0;
	float bit = along / span + sc_hash(ivec2(int(layer), 5), 1806);
	ivec2 id = ivec2(int(floor(bit)), int(layer));
	float key = sc_hash(id, 1807);
	float end = (bit - floor(bit)) * span;
	vec3 col;
	if (n + (key - 0.5) * 0.30 > 0.59) {
		int tone = key > 0.62 ? 3 : 2;
		if (sc_noise(vec2(along / 9.0, s * 4.0), 1808) > 0.66) tone -= 1;
		if (f < 0.13) tone = 4;
		else if (f > 0.84 || end < 1.2) return vi_seam(ap, b, t, heat);
		else if (f > 0.70) tone = 1;
		else if (end < 2.4) tone = min(4, tone + 1);
		col = f_moss[tone] * (tone == 4 ? 0.74 : 0.88);
	} else {
		float g = sc_fbm(p / vec2(34.0, 24.0), 1809) + (b - 0.5) * 0.10;
		col = g > 0.56 ? mix(f_moss[1], f_moss[2], 0.45) : (g > 0.38 ? f_moss[1] : mix(f_moss[0], f_moss[1], 0.55));
		// Cascalho em punhados, com luz em cima e sombra embaixo.
		ivec2 c = ivec2(floor(p / vec2(6.0, 5.0)));
		float r = sc_hash(c, 1810);
		if (r < 0.30 * smoothstep(0.46, 0.70, sc_noise(p / 24.0, 1811))) {
			ivec2 l = ap - c * ivec2(6, 5) - ivec2(int(r * 40.0) & 1, 1);
			int wide = r < 0.10 ? 3 : 2;
			if (l.x >= 0 && l.x < wide) {
				if (l.y == 0) col = f_moss[r < 0.05 ? 4 : 3];
				else if (l.y == 1) col = f_moss[2];
				else if (l.y == 2) col = f_moss[0] * 0.8;
			}
		}
	}
	return col;
}

// Laje da via: tom por pedra, quina clara a noroeste, junta a sudeste, lascada. `l` dentro da pedra, `size` dela.
vec3 vi_slab(ivec2 ap, vec2 l, vec2 size, float key, float worn, float b) {
	vec2 e = size - l;
	float chip = sc_hash(ap >> 1, 1831);
	if (e.x < 1.0 || e.y < 1.0) return chip < 0.12 ? f_litter[0] : f_litter[0] * 0.52;
	int tone = key < 0.24 ? 1 : (key < 0.84 ? 2 : 3);
	float base = key < 0.24 ? 1.10 : 0.90 + floor(key * 5.0) * 0.022;
	if (key >= 0.84) base = 0.80;
	vec3 col = f_litter[tone] * base;
	if ((l.y < 1.0 || l.x < 1.0) && chip > 0.18) col *= 1.17;
	else if (e.y < 2.0 && chip > 0.25) col *= 0.80;
	else if (sc_noise(vec2(ap) / vec2(7.0, 4.0), 1832) > 0.70) col *= 0.89;
	// Trinca atravessando algumas pedras.
	if (key > 0.42 && key < 0.60) {
		float c = l.x - size.x * 0.5 - (sc_noise(vec2(l.y / 4.0, key * 60.0), 1833) - 0.5) * 13.0;
		if (abs(c) < 0.6) col = f_litter[0] * 0.66;
		else if (c > 0.0 && c < 1.6) col *= 1.12;
	}
	return mix(col, f_litter[2] * 0.95, worn * 0.42);
}

// A via cerimonial. `inside`: px até a beira. O centro é gasto: os degraus afundam ali, e as juntas somem.
vec3 vi_road(ivec2 ap, float inside, bool trunk, float b, float t, float heat, vec3 col) {
	vec2 p = vec2(ap);
	float half_w = trunk ? 43.0 : 32.0;
	float worn = smoothstep(0.42, 0.95, inside / half_w);
	float sag = floor(worn * worn * 3.6 + (sc_noise(vec2(p.x / 6.0, floor(p.y / 24.0)), 1834) - 0.5) * 1.6);
	float y = p.y - sag;
	float flight = floor(y / VI_FLIGHT);
	float v = y - flight * VI_FLIGHT; // 0 ao norte
	vec3 stone;
	if (v < VI_STEPS) {
		// Lance: degraus de 8 px, com espelho escuro de 2 e quina clara.
		float k = floor(v / 8.0);
		float r = v - k * 8.0;
		float row = flight * 5.0 + k;
		float wide = 27.0 + sc_hash(ivec2(int(row), 1), 1835) * 16.0;
		float u = p.x + sc_hash(ivec2(int(row), 2), 1836) * 40.0;
		float id = floor(u / wide);
		float key = sc_hash(ivec2(int(id), int(row)), 1837);
		float chip = sc_hash(ivec2(int(floor(p.x / 3.0)), int(row)), 1838);
		if (r >= 6.0) stone = r < 7.0 ? f_litter[0] * 0.86 : f_litter[0] * 0.50;
		else if (r >= 5.0) stone = chip < 0.10 ? f_litter[1] : f_litter[3] * (0.92 + worn * 0.10);
		else {
			stone = vi_slab(ap, vec2(u - id * wide, r + 1.0), vec2(wide, 9.0), key, worn, b);
			if (r < 1.0) stone *= 0.70;
		}
	} else {
		// Patamar: duas fiadas de lajes grandes, desencontradas.
		float q = v - VI_STEPS;
		float k = floor(q / 28.0);
		float row = flight * 2.0 + k + 700.0;
		float wide = 32.0 + sc_hash(ivec2(int(row), 1), 1839) * 14.0;
		float u = p.x + sc_hash(ivec2(int(row), 2), 1840) * 44.0;
		float id = floor(u / wide);
		stone = vi_slab(ap, vec2(u - id * wide, q - k * 28.0), vec2(wide, 28.0), sc_hash(ivec2(int(id), int(row)), 1841), worn, b);
	}
	// Filete de bronze embutido, a 7 px da beira, com pedaços arrancados. Aceso de leve onde a montanha esquenta.
	float line = inside - 7.0;
	if (line >= 0.0 && line < 2.0 && sc_noise(p / 13.0, 1842) > 0.36) {
		stone = line < 1.0 ? VI_GOLD[0] : VI_GOLD[sc_hash(ap >> 1, 1843) > 0.72 ? 2 : 1];
		if (heat > 0.18 && line >= 1.0) stone = mix(stone, VI_HOT[2], 0.5);
	}
	// Meio-fio.
	if (inside < 3.0) stone = inside < 1.0 ? f_litter[0] * 0.5 : f_litter[inside < 2.0 ? 3 : 1] * 0.92;
	// Pó da montanha por cima, mais nas bordas e nos cantos que ninguém pisa.
	float dust = sc_fbm(p / vec2(30.0, 19.0), 1844) + (b - 0.5) * 0.12 - worn * 0.22;
	if (dust > 0.60) stone = mix(stone, f_moss[2], dust > 0.66 ? 0.72 : 0.42);
	return stone;
}

// Onde a via perdeu pedras: positivo no buraco, em px até a beira dele. O tronco velho, depois da bifurcação, é o mais comido.
float vi_missing(ivec2 ap, float inside, bool trunk) {
	vec2 p = vec2(ap);
	int h = vi_hall(p.y / 16.0);
	bool old = trunk && h == 0 && p.y < -200.0;
	float hole = sc_noise(p / vec2(38.0, 27.0), 1850) + (sc_noise(p / vec2(9.0, 6.0), 1851) - 0.5) * 0.24 + (sc_noise(p / 3.0, 1852) - 0.5) * 0.10;
	return (hole - (old ? 0.70 : 0.83) - min(inside, 30.0) * 0.003) * 45.0;
}

// Salas do portão. `c` no centro da sala, em px de arte.
vec3 vi_room(ivec2 ap, int room, float b, float t, vec3 base) {
	vec2 mid = room == 5 ? vec2(8.0, -648.0) : vec2(room == 1 || room == 3 ? -312.0 : 328.0, room < 3 ? -648.0 : -2024.0);
	vec2 p = vec2(ap) + 0.5 - mid;
	vec2 half_r = room == 5 ? vec2(104.0, 72.0) : vec2(136.0, 88.0);
	vec2 a = abs(p);
	float rim = min(half_r.x - a.x, half_r.y - a.y);
	float worn_rim = rim - floor(sc_noise(vec2(ap) / 8.0, 1859) * 6.0);
	if (rim < 0.0) return vec3(-1.0); // passagem: segue a via
	vec3 col;
	if (room == 2) {
		// Lutador: o dohyo. Barro batido, a corda de fardos de palha em círculo, as duas marcas de partida e o arrasto dos pés.
		float r = length(p * vec2(1.0, 1.10));
		float n = sc_fbm(vec2(ap) / vec2(30.0, 20.0), 1860) + (b - 0.5) * 0.10;
		col = VI_CLAY[n > 0.60 ? 3 : (n > 0.40 ? 2 : 1)] * 0.86;
		if (r < 70.0) {
			col = VI_CLAY[n > 0.46 ? 3 : 2] * 0.90;
			// Arrasto: sulcos em arco em volta do centro.
			float arc = sc_noise(vec2(atan(p.y, p.x) * 5.0, floor(r / 2.0)), 1861);
			if (arc > 0.74 && r > 13.0) col = VI_CLAY[1];
			else if (arc > 0.68 && r > 13.0) col = VI_CLAY[3] * 1.04;
			if (abs(a.x - 13.0) < 1.5 && a.y < 9.0) col = f_litter[3];
			else if (abs(a.x - 14.0) < 1.6 && a.y < 10.0) col = VI_CLAY[0];
		}
		float rope = r - 70.0;
		if (rope > -4.5 && rope < 4.5) {
			float u = (atan(p.y, p.x) / 6.2831853 + 0.5) * 28.0;
			float k = fract(u);
			float tone = 2.0 - rope * -0.0 + (dot(normalize(p), vec2(-0.6, -0.8)) * rope > 0.5 ? 1.0 : 0.0) - (abs(rope) > 3.2 ? 1.6 : 0.0);
			if (k < 0.07) tone = 0.0;
			else if (abs(k - 0.36) < 0.035 || abs(k - 0.72) < 0.035) tone = 0.6;
			else if (sc_hash(ivec2(int(u * 9.0), int(rope + 9.0)), 1862) > 0.72) tone -= 1.0;
			col = VI_STRAW[clamp(int(tone), 0, 3)];
		} else if (rope >= 4.5 && rope < 7.0 && p.y + p.x * 0.4 > 0.0) col *= 0.62;
		else if (rope >= 7.0 && rope < 13.0) col = VI_CLAY[2] * (sc_hash(ap >> 1, 1863) < 0.16 ? 1.10 : 0.98); // faixa de areia varrida
		// Beirada do barro: quina e degrau para a rocha.
		if (worn_rim < 9.0) {
			col = base;
			if (worn_rim > 6.0) col = worn_rim > 8.0 ? VI_CLAY[3] * 0.95 : VI_CLAY[0];
		}
	} else if (room == 1) {
		// Pedra: placas grandes de calcário e, no meio, o fóssil de um caracol gigante, exposto pela escovação de gerações.
		vec4 c = sf_cells((vec2(ap) + (vec2(sc_noise(vec2(ap) / 9.0, 1870), sc_noise(vec2(ap) / 9.0, 1871)) - 0.5) * 5.0) / vec2(41.0, 31.0), 1872);
		float tone = c.y * 0.24 + 0.72;
		col = mix(f_litter[1], f_litter[2], 0.45) * tone;
		if (c.x < 0.035) col = f_moss[0];
		else if (c.x < 0.09) col *= dot(c.zw, vec2(-0.6, -0.8)) > 0.0 ? 1.24 : 0.74;
		else if (sc_noise(vec2(ap) / vec2(6.0, 4.0), 1873) > 0.74) col *= 0.88;
		vec2 q = p * vec2(1.0, 1.16) + vec2(6.0, 4.0);
		float r = length(q);
		if (r < 62.0) {
			float ang = atan(q.y, q.x) / 6.2831853;
			float turn = log(max(r, 1.5) / 3.0) / log(2.05); // cada volta dobra o raio
			float w = fract(turn - ang);
			float whorl = floor(turn - ang);
			float edge = min(w, 1.0 - w) * r * 0.70;
			float rib = fract((ang + whorl) * (13.0 + whorl * 3.0) + w * 0.55);
			float outer = turn - ang;
			if (outer < 4.0) {
				vec3 bone = mix(f_litter[2], f_litter[3], 0.55);
				col = bone * (rib < 0.24 ? 0.62 : (rib < 0.46 ? 1.02 : 0.86));
				if (w > 0.74) col *= 0.82;
				if (edge < 1.3) col = f_moss[0];
				else if (edge < 2.6 && w < 0.5) col = f_litter[3] * 1.02;
				if (sc_noise(vec2(ap) / 7.0, 1874) > 0.76) col = mix(col, f_moss[2], 0.7); // ainda enterrado
			} else if (outer < 4.10) col = f_moss[0];
		}
		if (worn_rim < 6.0) col = worn_rim > 5.0 ? f_moss[0] : mix(base, f_litter[1], 0.35);
	} else if (room == 3) {
		// Fogo: a fornalha. Tijolos refratários em anéis e, no meio, o sol de cobre fosco; nada aqui brilha como um golpe.
		vec2 q = p * vec2(1.0, 1.14);
		float r = length(q);
		float turn = atan(q.y, q.x) / 6.2831853 + 0.5;
		float ring = floor(r / 11.0);
		float g = r - ring * 11.0;
		float many = floor(6.0 + ring * 5.0);
		float u = turn * many + mod(ring, 2.0) * 0.5;
		float key = sc_hash(ivec2(int(mod(floor(u), many)), int(ring)), 1955);
		float arc = fract(u) * 6.2831853 * r / many;
		const vec3 BRICK[4] = vec3[4](vec3(0.130, 0.082, 0.078), vec3(0.245, 0.150, 0.128), vec3(0.320, 0.196, 0.160), vec3(0.420, 0.268, 0.210));
		col = BRICK[key < 0.3 ? 1 : 2] * (key > 0.8 ? 0.82 : 0.96);
		if (g < 1.0 || arc < 1.0) col = BRICK[0];
		else if (g < 2.0) col = BRICK[3] * 0.92;
		else if (sc_noise(vec2(ap) / vec2(6.0, 4.0), 1956) > 0.70) col *= 0.82;
		if (r < 64.0) {
			// Sol: disco e doze chamas alternadas, embutidas em cobre com a linha de tinta em volta.
			float s12 = abs(fract(turn * 12.0 + sin(r / 9.0) * 0.22) - 0.5) * 2.0; // chamas que serpenteiam
			float reach = mod(floor(turn * 12.0 + sin(r / 9.0) * 0.22), 2.0) < 0.5 ? 60.0 : 45.0;
			float edge = r < 21.0 ? 21.0 - r : ((reach - r) / (reach - 21.0) - s12) * r * 0.26;
			if (r > 21.0 && r < 24.0) edge = 0.5;
			if (edge > 1.2) {
				col = edge > 2.4 ? vec3(0.560, 0.330, 0.190) : vec3(0.720, 0.470, 0.280);
				if (dot(q, vec2(0.6, 0.8)) > r * 0.35) col *= 0.80;
				if (r < 21.0 && abs(r - 13.0) < 1.0) col = BRICK[0];
				if (sc_noise(vec2(ap) / 6.0, 1957) > 0.72) col = mix(col, BRICK[2], 0.6);
			} else if (edge > -0.8) col = VI_INK;
		}
		if (worn_rim < 7.0) col = worn_rim > 5.6 ? VI_INK : mix(base, BRICK[1], 0.4);
	} else if (room == 4) {
		// Terra: a cova. Areia em degraus que descem para o centro e o rastro de quem cavou, em caracol, com as marcas das garras.
		vec2 q = p * vec2(1.0, 1.22);
		float r = length(q) + (sc_noise(vec2(ap) / 23.0, 1960) - 0.5) * 15.0;
		const vec3 SAND[5] = vec3[5](vec3(0.250, 0.170, 0.092), vec3(0.400, 0.285, 0.155), vec3(0.500, 0.368, 0.206), vec3(0.590, 0.448, 0.262), vec3(0.720, 0.575, 0.360));
		float n = sc_noise(vec2(ap) / vec2(14.0, 5.0) + vec2(0.0, r * 0.05), 1961);
		float step_r = floor(r / 24.0);
		float g = r - step_r * 24.0;
		int tone = clamp(int(step_r) - (step_r > 3.0 ? int(step_r) - 3 : 0), 1, 3);
		col = SAND[tone] * (0.94 + 0.04 * mod(step_r, 2.0));
		if (n > 0.66) col *= 1.09;
		else if (n < 0.28) col *= 0.91;
		// Degrau: a beira clara do lado da luz e o talude na sombra do outro.
		bool south = dot(q, vec2(0.5, 0.86)) > 0.0;
		if (step_r < 5.0 && step_r > 0.0) {
			if (g < 1.0) col = south ? SAND[4] * 0.98 : SAND[0];
			else if (g < 4.0) col = south ? SAND[3] : SAND[0] * (g < 2.0 ? 1.0 : 1.25);
		}
		float ang = atan(q.y, q.x) / 6.2831853;
		float coil = fract(length(q) / 34.0 - ang); // caracol
		float trail = abs(coil - 0.5) * 34.0;
		if (length(q) > 12.0 && length(q) < 88.0) {
			float claw = fract(ang * (length(q) * 0.42));
			if (trail < 5.0) col = trail > 4.0 ? SAND[4] * 0.9 : SAND[1] * (claw < 0.22 ? 0.66 : 0.92);
			else if (trail < 6.4) col = SAND[4] * 0.96;
		}
		if (length(q) < 12.0) col = length(q) > 10.5 ? SAND[4] : VI_INK * (length(q) > 7.0 ? 2.2 : 1.0);
		if (worn_rim < 8.0) col = worn_rim > 6.6 ? SAND[0] : (b < 0.4 ? SAND[1] : base);
	} else {
		// Sala do eco: a pedra da via, inteira, que ninguém gastou.
		vec2 s = vec2(ap) - mid + 400.0;
		float row = floor(s.y / 20.0);
		s.x += mod(row, 2.0) * 17.0;
		float id = floor(s.x / 34.0);
		col = vi_slab(ap, vec2(s.x - id * 34.0, s.y - row * 20.0), vec2(34.0, 20.0), sc_hash(ivec2(int(id), int(row)), 1880), 0.0, b) * 0.86;
		if (room == 5) {
			// Anéis do eco talhados em volta do baú: um passo de luz corre do centro para fora.
			float r = length((p - vec2(0.0, 4.0)) * vec2(1.0, 1.25));
			float k = floor(r / 13.0);
			float g = r - k * 13.0;
			if (k > 0.0 && k < 7.0 && g < 2.0) {
				float beat = mod(floor(t * 7.0), 11.0);
				col = beat == k ? VI_GOLD[2] : (beat == k + 1.0 ? VI_GOLD[1] : f_litter[0] * 0.6);
			} else if (k > 0.0 && k < 7.0 && g < 3.0) col = f_litter[3] * 0.9;
		}
	}
	return col;
}

// Lava dos salões de cima: placas de crosta que derivam devagar, cada uma com a quina clara e o miolo rachado; as juntas abrem e
// fecham. A margem é um fio de tinta com o fio aceso por dentro, recortada dos cantos dos tiles; fora dela volta x = -1.
vec3 vi_lava(ivec2 ap, ivec2 tile, ivec2 lp, float b, float t) {
	vec2 p = vec2(ap);
	float st = floor(t * 4.0) * 0.25;
	vec2 w = p + vec2(st * 1.5, 0.0) + (vec2(sc_noise(p / 13.0 + vec2(st * 0.05, 0.0), 1890), sc_noise(p / 13.0, 1892)) - 0.5) * 17.0;
	vec4 c = sf_cells(w / vec2(30.0, 19.0), 1891);
	float flow = sc_noise(p / vec2(31.0, 20.0) + vec2(-st * 0.10, st * 0.07), 1893);
	float gap = 0.03 + max(0.0, flow - 0.34) * 0.72; // junta: um fio aqui, uma poça aberta ali
	float lit = dot(c.zw, vec2(-0.6, -0.8));
	vec3 col;
	if (c.x < gap) {
		float deep = c.x / gap;
		col = gap > 0.10 && deep < 0.42 ? VI_HOT[3] : (deep < 0.74 || gap < 0.06 ? VI_HOT[2] : VI_HOT[1]);
	} else if (c.x < gap + 0.05) col = lit > 0.0 ? VI_HOT[1] * 0.85 : VI_INK;
	else {
		col = c.y > 0.45 ? f_moss[0] * 0.95 : f_moss[1] * 0.72;
		if (sc_noise(w / vec2(6.0, 4.0), 1895) > 0.74) col = VI_HOT[0];
	}
	bool n = kind_at(tile + ivec2(0, -1)) != LIQUID;
	bool s = kind_at(tile + ivec2(0, 1)) != LIQUID;
	bool e = kind_at(tile + ivec2(1, 0)) != LIQUID;
	bool o = kind_at(tile + ivec2(-1, 0)) != LIQUID;
	vec2 l = vec2(lp);
	float edge = 99.0;
	if (n) edge = min(edge, l.y - 1.0);
	if (s) edge = min(edge, 15.0 - l.y);
	if (o) edge = min(edge, l.x);
	if (e) edge = min(edge, 15.0 - l.x);
	// Canto vivo em diagonal; canto de dentro com um dente de pedra.
	if (n && o) edge = min(edge, (l.x + l.y - 8.0) * 0.7);
	if (n && e) edge = min(edge, (15.0 - l.x + l.y - 8.0) * 0.7);
	if (s && o) edge = min(edge, (l.x + 15.0 - l.y - 8.0) * 0.7);
	if (s && e) edge = min(edge, (30.0 - l.x - l.y - 8.0) * 0.7);
	for (int k = 0; k < 4; k++) {
		ivec2 d = ivec2((k & 1) * 2 - 1, (k >> 1) * 2 - 1);
		if (kind_at(tile + d) == LIQUID) continue;
		vec2 m = vec2(d.x > 0 ? 15.0 - l.x : l.x, d.y > 0 ? 15.0 - l.y : l.y);
		edge = min(edge, length(m) - 4.0);
	}
	edge -= sc_noise(p / 8.0, 1894) * 3.4 + sc_noise(p / 3.0, 1889) * 1.4 - 1.0;
	if (edge < 0.0) return edge < -1.6 ? vec3(-1.0) : VI_INK; // -1: aqui já é a rocha do piso
	return edge < 1.5 ? VI_HOT[3] : (edge < 3.5 ? VI_HOT[2] : col);
}

// Matacões amontoados, o de baixo na frente do de cima, cada um com o tampo claro, a face e a sombra; no meio, lajes da via.
// `dense` (0 a 1): quantos há e o tamanho deles. Serve ao entulho e às pedras que rolaram para o chão livre: é a mesma malha, então
// a pedra que cruza a divisa continua inteira do outro lado.
bool vi_boulder(ivec2 ap, float dense, vec3 tint, out vec3 col) {
	vec2 p = vec2(ap);
	const vec2 SIZE = vec2(23.0, 14.0);
	vec2 cell = floor(p / SIZE);
	float front = -1.0e6;
	bool hit = false;
	col = VI_INK;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			ivec2 k = ivec2(cell) + ivec2(i, j);
			float h = sc_hash(k, 1897);
			float g = sc_hash(k, 1898);
			vec2 c = floor((vec2(k) + vec2(0.1 + h * 0.8, 0.2 + g * 0.6)) * SIZE);
			if (c.y <= front || sc_hash(k, 1951) > dense * 1.25) continue;
			float r = (5.0 + fract(h * 7.0) * fract(g * 5.0) * 19.0) * (0.45 + 0.55 * min(1.0, dense * 1.3));
			vec2 d = p - c;
			d.x += d.y * (h - 0.5) * 0.7; // cada um tombado para um lado
			float e = max(abs(d.x) * 0.86 + abs(d.y) * 0.52, abs(d.y) * 1.22);
			if (e > r + 1.0) {
				// Sombra de contato à direita e embaixo.
				vec2 u = d - vec2(2.0, 2.0);
				if (!hit && max(abs(u.x) * 0.86 + abs(u.y) * 0.52, abs(u.y) * 1.22) < r) {
					hit = true;
					col = VI_INK;
				}
				continue;
			}
			hit = true;
			front = c.y;
			if (e > r - 0.6) {
				col = VI_INK;
				continue;
			}
			// Planos: tampo, quina, face esquerda e face direita.
			float ridge = d.y + r * (0.18 + g * 0.2) - abs(d.x) * 0.22;
			int tone = ridge < 0.0 ? 3 : (ridge < 1.2 ? 4 : (d.x < r * (h - 0.4) * 0.6 ? 2 : 1));
			if (e > r - 1.8 && d.y < 0.0) tone = 4;
			if (sc_noise(p / 3.0, 1899) > 0.74) tone -= 1;
			col = g > 0.86 ? f_litter[clamp(tone - 1, 0, 3)] * 0.85 : f_moss[tone] * tint;
		}
	}
	return hit;
}

// `under`: no recorte da beira de uma parede, a distância até ela em px (99 fora de recorte): só o contato fica na sombra.
vec3 vi_floor(ivec2 ap, ivec2 tile, ivec2 lp, float t, float under) {
	float b = sc_bayer(ap);
	vec2 p = vec2(ap);
	float heat = vi_heat(p);
	int level = vi_hall(float(tile.y));
	vec3 tone = vi_tone(level);
	vec3 col = vi_rock(ap, b, t, heat) * tone;
	int room = vi_data(tile).x;
	if (level == 0) {
		vec4 court = vi_court(ap, b);
		if (court.a > 0.0) col = court.rgb;
	} else if (level == 1) {
		float track = vi_track(p + 0.5);
		if (track > 0.0) col = vi_cart(ap, track, b, tone, col);
	} else {
		// Cinza que se juntou em línguas, com a crista clara a noroeste.
		float ash = sc_fbm(p / vec2(58.0, 30.0) + vec2(p.y * 0.006, 0.0), 1946) + (sc_noise(p / 5.0, 1948) - 0.5) * 0.05 + (b - 0.5) * 0.018;
		if (ash > 0.55) col = mix(col, vec3(0.330, 0.310, 0.325) * (ash > 0.64 ? 1.12 : (ash > 0.59 ? 0.98 : 0.84)), 0.72);
	}
	vec3 hall = vec3(-1.0);
	if (room > 0) hall = vi_room(ap, room, b, t, col);
	if (hall.x >= 0.0) col = hall;
	else {
		bool trunk;
		float inside = vi_way(p + 0.5, trunk) + (sc_noise(p / 11.0, 1845) - 0.5) * 5.0;
		if (inside > 0.0) {
			float gone = vi_missing(ap, inside, trunk);
			if (gone < 0.0) {
				col = vi_road(ap, inside, trunk, b, t, heat, col);
				if (gone > -1.0) col = f_litter[3] * 0.92;
				// A via encardida pela altura: ferrugem no segundo salão, fuligem no terceiro.
				if (level == 1) col *= vec3(1.03, 0.92, 0.82);
				else if (level == 2) col *= vec3(0.74, 0.70, 0.74) * (sc_fbm(p / vec2(44.0, 30.0), 1947) + b * 0.06 > 0.56 ? 0.72 : 1.0);
			} else col = gone < 1.6 ? VI_INK : mix(col, f_moss[1], 0.5) * 0.86; // o leito, mais fundo
		}
		else if (inside > -4.0 && b > -inside / 5.0) col *= 0.72; // sombra do meio-fio e terra pisada
	}
	if (level == 2 && room == 0) {
		int wing = vi_wings(p);
		if (wing > 0) col = wing == 3 ? vec3(0.300, 0.275, 0.285) : (wing == 2 ? (b < 0.4 ? VI_HOT[0] * 0.9 : VI_INK) : mix(VI_INK, col, b < 0.35 ? 0.42 : 0.24));
		float sky = vi_sky(p, b);
		if (sky > 0.0) col = col * (1.0 + sky * 0.17) + vec3(0.026, 0.033, 0.047) * sky;
	}
	// Perto da lava a rocha escurece e recebe o clarão: o que queima avisa antes da margem.
	if (level > 0) {
		float glow = kind_at(tile) == LIQUID ? 0.0 : 99.0;
		for (int k = 0; k < 8; k++) {
			ivec2 d = ivec2(k % 3 - 1, k / 3 - 1);
			if (k == 4) d = ivec2(1, 1);
			if (kind_at(tile + d) == LIQUID) glow = min(glow, length(max(vec2(0.0), max(vec2(d * 16) - vec2(lp), vec2(lp) - vec2(d * 16 + 15)))));
		}
		if (glow < 16.0) {
			float near = floor((16.0 - glow) / 4.0 + b);
			col = mix(col, VI_HOT[1], near * 0.085) * (near > 3.0 ? 0.84 : 1.0);
		}
	}
	// Pé da parede: sombra em planos e pedras que rolaram dela.
	// A sombra acaba em ponta onde a parede acaba, para não desenhar o quadrado do tile.
	const vec3 GLOOM = vec3(0.50, 0.46, 0.50);
	bool nw = kind_at(tile + ivec2(-1, -1)) == WALL;
	bool north = kind_at(tile + ivec2(0, -1)) == WALL;
	if (under < 99.0) return under < 4.0 - b * 2.5 ? col * GLOOM : col;
	if (north) {
		float s = float(lp.y) + (sc_noise(p / 5.0, 1855) - 0.5) * 5.0;
		float run = min(nw ? 99.0 : float(lp.x) - 1.0, kind_at(tile + ivec2(1, -1)) == WALL ? 99.0 : 19.0 - float(lp.x));
		if (s < min(9.0, run) - b * 3.0) col *= GLOOM;
		ivec2 rc = ivec2(floor_div(ap.x, 13), tile.y);
		float rk = sc_hash(rc, 1856);
		vec2 r = vec2(ap - ivec2(rc.x * 13, tile.y * 16)) - vec2(4.0 + rk * 5.0, 2.0 + sc_hash(rc, 1857) * 5.0);
		float rr = max(abs(r.x) * 0.8 + abs(r.y) * 0.5, abs(r.y) * 1.25);
		float size = 2.0 + rk * 6.0;
		if (rk < 0.62 && rr < size) col = rr > size - 1.1 ? (r.y > 0.0 ? VI_INK : f_moss[4]) : (r.x + r.y > 0.4 ? f_moss[1] : f_moss[3]);
	}
	if (!north && kind_at(tile + ivec2(-1, 0)) == WALL) {
		float s = float(lp.x) + (sc_noise(p / 5.0, 1858) - 0.5) * 5.0;
		if (s < min(7.0, nw ? 99.0 : float(lp.y) - 1.0) - b * 3.0) col *= GLOOM;
	}
	// Beira do entulho: matacões que rolaram para cá, menores e mais raros quanto mais longe, sobre o pó que assentou.
	for (int k = 1; k <= 4; k++) {
		ivec2 below = tile + ivec2(0, k);
		if (kind_at(below) != WALL) continue;
		if ((vi_data(below).y & 1) == 0) break;
		float far = float(k * 16 - lp.y) + (sc_noise(p / vec2(19.0, 11.0), 1950) - 0.5) * 22.0; // px até o entulho
		float powder = 1.0 - far / 58.0;
		if (powder > b * 0.9 + 0.05) col = mix(col, f_moss[2] * tone, 0.45);
		vec3 rock;
		if (vi_boulder(ap, max(0.0, 1.0 - far / 50.0), tone, rock)) col = rock;
		break;
	}
	return col;
}

// Quanto do entulho se lê aqui: 1 na beira do chão que sobrou, 0 a uns cinco tiles dela (ou se entre os dois há montanha
// inteira): dali em diante o desabamento é maciço como o resto e não há emenda para ver.
float vi_fallen(ivec2 tile, vec2 p, float b) {
	float deep = 999.0;
	for (int k = 0; k < 7; k++) {
		ivec2 q = tile - ivec2(0, k);
		if (kind_at(q) != WALL) {
			deep = p.y - float((q.y + 1) * 16);
			break;
		}
		if (k > 0 && (vi_data(q).y & 1) == 0 && (vi_data(q + ivec2(1, 0)).y & 1) == 0 && (vi_data(q - ivec2(1, 0)).y & 1) == 0) {
			// Pilar de pé acima do entulho: a beira é onde ele é engolido. Montanha dos dois lados: não há beira.
			if (kind_at(q + ivec2(2, 0)) != WALL || kind_at(q - ivec2(2, 0)) != WALL) deep = p.y - float((q.y + 1) * 16);
			break;
		}
	}
	return clamp(1.0 - (deep + (sc_noise(p / vec2(23.0, 13.0), 1952) - 0.5) * 34.0) / 82.0, 0.0, 1.0);
}

// Montanha. De frente: penhasco facetado de até dois tiles, com veios inclinados e a crista acesa. De cima: cristas de rocha
// junto da beira, que mergulham no escuro para dentro do maciço. `hole`: o recorte da beira deixa ver o chão, e então a cor devolvida é a distância até a rocha.
vec3 vi_wall(ivec2 ap, ivec2 tile, ivec2 lp, float t, out bool hole) {
	hole = false;
	float b = sc_bayer(ap);
	vec2 p = vec2(ap);
	// Abertura: quanto de chão há em volta, lido em dois anéis a partir de um ponto que o ruído desloca.
	vec2 q = p + (vec2(sc_noise(p / 15.0, 1900), sc_noise(p / 15.0, 1901)) - 0.5) * 26.0 + (b - 0.5) * 9.0;
	float open = 0.0;
	for (int k = 0; k < 8; k++) {
		vec2 d = vec2(k == 0 || k == 4 ? 0.0 : (k < 4 ? 1.0 : -1.0), k == 2 || k == 6 ? 0.0 : (k > 2 && k < 6 ? 1.0 : -1.0));
		if (kind_at(ivec2(floor((q + d * 20.0) / 16.0))) != WALL) open = 1.0;
		else if (open < 0.5 && kind_at(ivec2(floor((q + d * 44.0) / 16.0))) != WALL) open = 0.45;
	}
	bool debris = (vi_data(tile).y & 1) == 1;
	// Pilar solto que o desabamento cercou: some debaixo dele, em vez de sobrar como um quadrado de rocha limpa.
	if (!debris) debris = ((vi_data(tile + ivec2(-1, 0)).y | vi_data(tile + ivec2(-2, 0)).y) & (vi_data(tile + ivec2(1, 0)).y | vi_data(tile + ivec2(2, 0)).y) & 1) == 1;
	float fallen = debris ? vi_fallen(tile, p, b) : 0.0;
	float pile = min(1.0, fallen * 4.0); // densidade dos matacões; no fim do entulho e para os lados eles rareiam sobre a rocha
	bool n = kind_at(tile + ivec2(0, -1)) == WALL;
	bool s = kind_at(tile + ivec2(0, 1)) == WALL;
	int up = 99;
	int base_y = tile.y;
	if (!s) up = 15 - lp.y;
	else if (kind_at(tile + ivec2(0, 2)) != WALL) {
		up = 31 - lp.y;
		base_y += 1;
	}
	// Beira: reentrâncias de até 5 px, em lascas inclinadas. Nada de linha de tile.
	bool w = kind_at(tile + ivec2(-1, 0)) == WALL;
	bool e = kind_at(tile + ivec2(1, 0)) == WALL;
	int foot = up < 90 ? int(sc_noise(vec2(p.x / 6.0, float(base_y) * 3.0), 1903) * 5.0) : 0;
	float bite = floor(sc_noise(vec2(p.y / 10.0, float(tile.x) * 5.0), 1904) * 6.0 + sc_noise(vec2(p.y / 3.0, float(tile.x) * 5.0), 1916) * 3.0);
	float d = min(n ? 99.0 : float(lp.y) - floor(sc_noise(vec2(p.x / 7.0, float(tile.y) * 5.0), 1905) * 5.0), min(w ? 99.0 : float(lp.x) - bite, e ? 99.0 : 15.0 - float(lp.x) - bite));
	up -= foot;
	// Canto vivo comido em diagonal.
	if (!s && !w) d = min(d, float(lp.x + up) - 8.0);
	if (!s && !e) d = min(d, float(15 - lp.x + up) - 8.0);
	if (!n && !w) d = min(d, float(lp.x + lp.y) - 9.0);
	if (!n && !e) d = min(d, float(15 - lp.x + lp.y) - 9.0);
	if (debris) d = 99.0; // quem recorta a beira são os próprios matacões
	if (d < 0.0 || (up < 0 && !debris)) {
		hole = true;
		return vec3(-min(d, debris ? 0.0 : float(up)));
	}
	bool thick = kind_at(ivec2(tile.x, base_y - 1)) == WALL;
	int tall = (thick ? 23 : 8) + int(sc_noise(vec2(p.x / 9.0, float(base_y)), 1906) * 8.0);
	vec3 tint = vi_tone(vi_hall(float(tile.y)));
	if (!debris) {
		for (int k = -1; k <= 1; k += 2) {
			ivec2 side = tile + ivec2(k, 0);
			if (kind_at(side) != WALL || (vi_data(side).y & 1) == 0) continue;
			fallen = max(fallen, vi_fallen(side, p, b));
			pile = max(pile, min(1.0, fallen * 4.0) * (1.0 - float(k < 0 ? lp.x : 15 - lp.x) / 18.0));
		}
	}
	vec3 rock;
	if (pile > 0.0 && vi_boulder(ap, pile, tint, rock)) return d < 1.0 ? VI_INK : mix(VI_INK, rock, 0.50 + max(fallen, open * 0.7) * 0.50);
	// Junto da beira o vão entre eles é o próprio chão que sobrou; mais para dentro, terra e pó da mesma cor.
	if (debris && fallen > 0.62 + b * 0.22) {
		hole = true;
		return vec3(50.0);
	}
	if (debris && fallen > 0.30 + b * 0.25) return d < 1.0 ? VI_INK : mix(VI_INK, mix(f_moss[1], f_moss[2], b < 0.5 ? 0.5 : 0.2) * tint, 0.35 + fallen * 0.6);
	// Uma busca de células só, com a escala de cada coisa: contraforte da face ou crista do alto.
	bool face = up < tall && !debris;
	vec2 at = (p + (vec2(sc_noise(p / 12.0, 1913), sc_noise(p / 12.0, 1914)) - 0.5) * 9.0 + vec2(p.y * 0.35, 0.0)) / vec2(38.0, 27.0);
	if (face) at = vec2(p.x + float(up) * 0.35 + (sc_noise(vec2(p.x / 9.0, float(up) / 7.0), 1907) - 0.5) * 5.0, float(up) + float(base_y) * 97.0) / vec2(13.0, 21.0);
	vec4 c = sf_cells(at, 1908);
	vec3 col;
	if (face) {
		int room = vi_data(ivec2(tile.x, base_y + 1)).x;
		// Contrafortes: facetas altas que descem até o chão, cada uma num plano de luz.
		int tone = c.y > 0.66 ? 3 : (c.y > 0.26 ? 2 : 1);
		float lit = c.z * 0.9 - c.w * 0.4;
		if (lit < -0.20) tone += 1;
		else if (lit > 0.24) tone -= 1;
		if (c.x < 0.07) tone = lit > 0.0 ? 0 : 1;
		// Veio inclinado que atravessa a parede inteira: a mesma ardósia do chão.
		float seam = mod(float(up) - p.x * 0.33 + (sc_noise(vec2(p.x / 13.0, float(base_y)), 1909) - 0.5) * 7.0, 11.0);
		if (seam < 1.0) tone -= 1;
		else if (seam < 2.0) tone += 1;
		if (up < 5) tone = min(tone - 1, 1);
		else if (up < 9 && b < 0.5) tone -= 1;
		if (up >= tall - 2) tone = up == tall - 1 ? 4 : 3;
		col = f_moss[clamp(tone, 0, 4)] * (up > 8 ? 1.14 : 1.0) * tint;
		if (tone < 0) col *= 0.75;
		// Nos salões de cima, um veio de brasa funda atravessa o penhasco.
		if (room == 0 && base_y < -52 && seam < 1.0 && up > 3 && up < tall - 3 && sc_noise(vec2(p.x / 21.0, float(base_y) + float(up) / 16.0), 1953) > 0.60) col = VI_HOT[sc_noise(p / 5.0 + vec2(floor(t * 4.0) * 0.3, 0.0), 1954) > 0.62 ? 1 : 0];
		if (room == 2) {
			// Dojo: esteio de madeira a cada dois tiles e a corda grossa de palha esticada entre eles.
			int k = floor_div(ap.x + 8, 32);
			int lx = ap.x + 8 - k * 32;
			float hang = 17.0 - sin(float(lx) / 32.0 * 3.14159) * 4.0;
			float rope = float(up) - floor(hang);
			if (lx < 6) col = up == 0 ? VI_INK : VI_WOOD[lx == 0 ? 0 : (lx < 2 ? 3 : (lx < 4 ? 2 : 1))] * ((up & 7) == 3 && lx > 1 ? 0.8 : 1.0);
			else if (rope >= 0.0 && rope < 4.0) col = VI_STRAW[((ap.x + int(rope)) & 3) == 0 ? 0 : (rope > 2.0 ? 3 : (rope > 0.5 ? 2 : 1))];
			else if (rope >= -7.0 && rope < 0.0 && (lx == 14 || lx == 15 || lx == 23 || lx == 24)) col = f_litter[3] * (rope < -5.0 && (lx & 1) == 0 ? 0.7 : 1.05); // papel dobrado
			else if (rope >= -2.0 && rope < 0.0) col *= 0.6;
		} else if (room == 3) {
			// Fornalha: tijolo refratário queimado, com arcos cegos e uma faixa de cobre.
			int row = up / 5;
			int bx = ap.x + (row & 1) * 6;
			int k = floor_div(bx, 12);
			float key = sc_hash(ivec2(k, row + base_y * 9), 1958);
			col = (key < 0.3 ? vec3(0.215, 0.118, 0.105) : (key < 0.8 ? vec3(0.300, 0.165, 0.138) : vec3(0.375, 0.215, 0.170)));
			if (up - row * 5 == 0 || bx - k * 12 == 0) col = vec3(0.105, 0.062, 0.062);
			else if (up - row * 5 == 4) col *= 1.24;
			if (up >= tall - 5) col = up == tall - 1 ? vec3(0.820, 0.560, 0.340) : (up == tall - 5 ? VI_INK : vec3(0.560, 0.330, 0.190) * (key > 0.5 ? 1.0 : 0.84));
			if (up < 4) col *= 0.62;
		} else if (room == 4) {
			// Barranco de areia: camadas deitadas, tocas redondas e a areia que escorre em fios.
			int wave = up + int(sc_noise(vec2(p.x / 19.0, 4.0), 1962) * 7.0);
			int band = floor_div(wave, 5);
			float key = sc_hash(ivec2(band, base_y), 1963);
			col = mix(vec3(0.360, 0.245, 0.135), vec3(0.640, 0.485, 0.285), floor(key * 4.0) / 3.0);
			if (wave - band * 5 == 0) col *= 0.70;
			else if (wave - band * 5 == 4) col *= 1.10;
			if (sc_noise(vec2(p.x / 2.0, float(up) / 9.0 + floor(t * 6.0) * 0.35), 1964) > 0.80 && sc_noise(vec2(p.x / 17.0, 8.0), 1965) > 0.55) col = vec3(0.760, 0.610, 0.385);
			int k = floor_div(ap.x, 37);
			vec2 l = vec2(float(ap.x - k * 37) - 12.0 - sc_hash(ivec2(k, 1), 1966) * 12.0, float(up) - 11.0 - sc_hash(ivec2(k, 2), 1966) * 4.0);
			float r = length(l * vec2(1.0, 1.15));
			if (sc_hash(ivec2(k, 3), 1966) < 0.6 && r < 5.6) col = r > 4.4 ? (l.y > 0.0 ? vec3(0.250, 0.165, 0.090) : vec3(0.760, 0.610, 0.385)) : VI_INK;
			if (up < 4) col *= 0.68;
			if (up >= tall - 1) col = vec3(0.780, 0.630, 0.400);
		} else if (room == 1) {
			// Corte de calcário: camadas claras com conchas presas.
			int band = floor_div(up + int(sc_noise(vec2(p.x / 25.0, 9.0), 1910) * 5.0), 6);
			if ((band & 1) == 1) col = mix(col, f_litter[2], 0.42);
			ivec2 k = ivec2(floor_div(ap.x, 15), band);
			vec2 l = vec2(float(ap.x - k.x * 15) - 5.0 - sc_hash(k, 1911) * 5.0, float(up) - float(band) * 6.0 - 1.0);
			float r = length(l);
			if (sc_hash(k, 1912) < 0.34 && r < 3.6 && up > 4 && up < tall - 2) col = r > 2.6 || r < 0.8 ? f_litter[3] : f_litter[0] * 0.7;
		}
	} else {
		// Alto do maciço: cristas grandes; a face noroeste pega luz, a outra cai na sombra. Pedra fria, que não se confunde com o
		// chão; junto da beira é clara, e para dentro do maciço baixa em três degraus, sem perder o relevo.
		float lit = dot(c.zw, vec2(-0.62, -0.78));
		int tone = (lit > 0.10 ? 3 : 2) + (c.y > 0.7 ? 1 : 0) - (lit < -0.22 ? 1 : 0);
		if (c.x < 0.05) tone = lit > 0.0 ? tone + 1 : 0;
		else if (sc_noise(p / vec2(7.0, 5.0), 1917) > 0.70) tone -= 1;
		// Muro estreito: uma crista só, de ponta a ponta, com um lado na luz e o outro na sombra. Não é um toco.
		int west = w ? (kind_at(tile + ivec2(-2, 0)) == WALL ? 9 : 1) : 0;
		int east = e ? (kind_at(tile + ivec2(2, 0)) == WALL ? 9 : 1) : 0;
		if (west + east < 3) {
			float span = float(west + east + 1) * 16.0;
			float x = float(west * 16 + lp.x);
			float back = x - span * (0.52 + (sc_noise(vec2(p.y / 11.0, float(tile.x - west)), 1918) - 0.5) * 0.34);
			float rib = mod(p.y + abs(back) * 0.8 + sc_noise(vec2(p.y / 17.0, 3.0), 1919) * 6.0, 13.0); // costelas que descem da crista
			tone = back < -1.0 ? 3 : (back < 1.0 ? 4 : 1);
			if (abs(back) >= 1.0) tone += rib < 1.5 ? -1 : (rib < 3.0 ? 1 : 0);
			if (back < 0.0 && sc_noise(p / vec2(5.0, 4.0), 1917) > 0.68) tone -= 1;
		}
		col = f_moss[clamp(tone, 0, 4)] * mix(tint, vec3(0.88, 0.94, 1.12), 0.6) * (open > 0.9 ? 0.86 : (open > 0.4 ? 0.62 : 0.44));
		if (d < 2.0) col = f_moss[4] * mix(tint, vec3(0.92, 0.96, 1.08), 0.5) * 0.92;
	}
	if (d < 1.0 || up == 0) col = VI_INK;
	return col;
}
