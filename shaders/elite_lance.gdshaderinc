// Skins da Liga de Lance (plano 2026-12-12-elite-quatro-ataques §6 e §21, fatia E4v). Incluído por
// shaders/elite_hazard_lance.gdshader depois de elite_common (EPal, BC, e4_warn, e4_rim, e4_spr, e4_limb). A ordem L_* é
// a de GymMon.E4_SKINS[3] (n = skin − SK_E4_0 − 3 × E4_PER_STAGE).
//
// Método do §17: cada golpe tem um DESENHO reconhecível, tirado do atlas `motifs`
// (assets/vfx/elite_lance_motifs.png, feito por tools/make_elite_lance_motifs.py): as mandíbulas do Gyarados, o orbe que
// carrega na boca e o feixe do Hiper-raio, a chama de dragão com cara, o funil do tornado, a nuvem e o raio, a cauda do
// Dragonair com as pérolas, a coroa d'água, as garras, o Aerodactyl visto de cima (sombra e mergulho), a pedra com
// runa, o meteoro com cauda de fogo e o Dragonite voando. O atlas guarda o índice de cor; `la_put` troca pela rampa do
// golpe e gira o desenho, na grade de arte (PX = 2), a 12 quadros por segundo. Três tempos: AVISO (contorno exato da
// área que fere e o desenho do que vem), GOLPE (o desenho bate) e ECO (`aft`, LegendHazards.echo: fumaça, cratera,
// brasas; não fere). Nada de área cheia: o feixe tem núcleo fino cheio e o resto em pontilhado.
//
// HIPER-RAIO (regra Céu): as cinco formas têm a mesma assinatura (orbe que carrega na boca, núcleo claro, borda laranja,
// faíscas laterais; depois, fumaça) e mudam na faixa do meio e na estrutura: reto (Gyarados, amarelo, borda em dentes),
// varredura (Dragonair, azul, setas do sentido e rastro), duplo (Dragonair 2, dois fios trançados), aéreo (Aerodactyl,
// lilás, anéis de vento) e triplo (Dragonite, ouro, faíscas verdes).
// Paleta: contorno #1a2140, cor #8caaff, fogo de dragão #ff9a3c, núcleo do raio #fff6d0, céu #eef6fa, mais LA_RAMP.

const vec3 LA_O = vec3(0.102, 0.129, 0.251); // #1a2140
const vec3 LA_D = vec3(0.20, 0.27, 0.52);
const vec3 LA_M = vec3(0.36, 0.46, 0.80);
const vec3 LA_C = vec3(0.549, 0.667, 1.0); // #8caaff
const vec3 LA_F = vec3(1.0, 0.604, 0.235); // #ff9a3c fogo de dragão
const vec3 LA_K = vec3(1.0, 0.965, 0.816); // #fff6d0 núcleo do raio
const vec3 LA_S = vec3(0.933, 0.965, 0.98); // #eef6fa céu
const vec3 LA_ZAP = vec3(1.0, 0.90, 0.35);

const int L_BEAM = 0;
const int L_SWEEP = 1;
const int L_TWIN = 2;
const int L_SKY = 3;
const int L_TRIPLE = 4;
const int L_RAGE = 5;
const int L_TWISTER = 6;
const int L_BITE = 7;
const int L_HURRICANE = 8;
const int L_TWAVE = 9;
const int L_TAIL = 10;
const int L_AQUA = 11;
const int L_SPLASH = 12;
const int L_CLAW = 13;
const int L_DIVE = 14;
const int L_ANCIENT = 15;
const int L_ROCK = 16;
const int L_THUNDER = 17;
const int L_METEOR = 18;
const int L_SPEED = 19;

// Células do atlas (ordem de SPRITES em tools/make_elite_lance_motifs.py; --consts imprime).
const int M_JAW_UP = 0;
const int M_JAW_LO = 1;
const int M_ORB0 = 2;
const int M_ORBB0 = 4;
const int M_RAGE0 = 6;
const int M_FUNNEL0 = 8;
const int M_CLOUD = 11;
const int M_BOLT0 = 12;
const int M_SPARK = 14;
const int M_TAIL = 15;
const int M_SPLASH0 = 16;
const int M_DROP = 18;
const int M_CLAW0 = 19;
const int M_CLAW1 = 20;
const int M_PTERO_SH = 21;
const int M_PTERO_SH_S = 22;
const int M_PTERO = 23;
const int M_ROCK_B = 24;
const int M_ROCK_M = 25;
const int M_ROCK_S = 26;
const int M_RUNE = 27;
const int M_METEOR0 = 28;
const int M_POW_A = 30;
const int M_POW_B = 31;
const int M_CRATER = 32;
const int M_PUFF0 = 33;
const int M_SPEEDER = 36;
const int M_LEAF = 37;
const int M_FEATHER = 38;
const int M_FLAME0 = 39;
const int M_SHIELD = 41;

// Rampas: sombra, meio, luz (índices 2..4 do atlas), acento A (6) e acento B (7).
const int R_BEAM = 0;
const int R_GYA = 1;
const int R_CREAM = 2;
const int R_RAGE = 3;
const int R_WIND = 4;
const int R_STORM = 5;
const int R_ZAP = 6;
const int R_NAIR = 7;
const int R_WATER = 8;
const int R_CLAW = 9;
const int R_AERO = 10;
const int R_ROCK = 11;
const int R_METEOR = 12;
const int R_NITE = 13;
const int R_DUST = 14;
const int R_FIRE = 15;
const vec3 LA_RAMP[80] = vec3[80](
	vec3(0.86, 0.40, 0.10), vec3(1.0, 0.62, 0.24), vec3(1.0, 0.88, 0.52), vec3(1.0, 0.50, 0.16), vec3(1.0, 0.92, 0.55), // energia do raio
	vec3(0.10, 0.28, 0.62), vec3(0.22, 0.50, 0.88), vec3(0.50, 0.76, 1.0), vec3(0.86, 0.24, 0.32), vec3(1.0, 0.86, 0.30), // Gyarados (gengiva, olho)
	vec3(0.72, 0.60, 0.40), vec3(0.94, 0.86, 0.62), vec3(1.0, 0.97, 0.82), vec3(0.86, 0.24, 0.32), vec3(1.0, 0.86, 0.30), // barriga creme
	vec3(0.22, 0.22, 0.66), vec3(0.36, 0.48, 1.0), vec3(0.64, 0.82, 1.0), vec3(1.0, 0.60, 0.22), vec3(1.0, 0.93, 0.56), // chama de dragão
	vec3(0.36, 0.44, 0.60), vec3(0.58, 0.68, 0.82), vec3(0.80, 0.87, 0.94), vec3(0.50, 0.38, 0.26), vec3(0.42, 0.70, 0.34), // vento (entulho, folha)
	vec3(0.19, 0.22, 0.36), vec3(0.34, 0.40, 0.58), vec3(0.58, 0.64, 0.80), vec3(1.0, 0.90, 0.35), vec3(1.0, 1.0, 1.0), // nuvem de tempestade
	vec3(0.86, 0.60, 0.10), vec3(1.0, 0.86, 0.28), vec3(1.0, 0.96, 0.66), vec3(1.0, 0.90, 0.35), vec3(0.55, 0.67, 1.0), // raio
	vec3(0.14, 0.28, 0.72), vec3(0.28, 0.48, 0.94), vec3(0.56, 0.76, 1.0), vec3(0.95, 0.97, 1.0), vec3(0.20, 0.40, 0.95), // Dragonair (barriga, pérola)
	vec3(0.10, 0.38, 0.78), vec3(0.24, 0.62, 0.96), vec3(0.60, 0.88, 1.0), vec3(0.93, 0.98, 1.0), vec3(0.10, 0.30, 0.66), // água
	vec3(0.60, 0.20, 0.46), vec3(0.92, 0.40, 0.30), vec3(1.0, 0.76, 0.42), vec3(1.0, 0.46, 0.18), vec3(0.72, 0.42, 1.0), // garras
	vec3(0.38, 0.36, 0.52), vec3(0.58, 0.56, 0.74), vec3(0.80, 0.78, 0.92), vec3(0.52, 0.38, 0.76), vec3(0.35, 0.92, 0.55), // Aerodactyl (membrana, olho)
	vec3(0.36, 0.30, 0.26), vec3(0.56, 0.48, 0.40), vec3(0.78, 0.70, 0.58), vec3(0.62, 1.0, 0.92), vec3(1.0, 1.0, 1.0), // pedra (runa)
	vec3(0.25, 0.15, 0.42), vec3(0.44, 0.30, 0.68), vec3(0.68, 0.54, 0.90), vec3(1.0, 0.54, 0.16), vec3(1.0, 0.90, 0.46), // meteoro
	vec3(0.80, 0.42, 0.10), vec3(0.99, 0.63, 0.22), vec3(1.0, 0.87, 0.56), vec3(0.24, 0.62, 0.60), vec3(0.60, 0.92, 0.86), // Dragonite (asa)
	vec3(0.42, 0.44, 0.54), vec3(0.66, 0.68, 0.78), vec3(0.87, 0.89, 0.95), vec3(1.0, 0.60, 0.22), vec3(1.0, 1.0, 1.0), // fumaça e escudo
	vec3(0.82, 0.24, 0.10), vec3(1.0, 0.55, 0.14), vec3(1.0, 0.86, 0.42), vec3(1.0, 0.54, 0.16), vec3(1.0, 0.90, 0.46)); // fogo

// Faixa do meio e faísca de cada forma do Hiper-raio: reto, varredura, duplo, aéreo, triplo.
const vec3 LA_BAND[5] = vec3[5](vec3(1.0, 0.86, 0.42), vec3(0.50, 0.70, 1.0), vec3(0.96, 0.56, 0.96), vec3(0.80, 0.74, 1.0), vec3(1.0, 0.76, 0.26));
const vec3 LA_SPK[5] = vec3[5](vec3(1.0, 0.96, 0.82), vec3(0.75, 0.90, 1.0), vec3(1.0, 0.80, 1.0), vec3(0.93, 0.965, 0.98), vec3(0.45, 0.95, 0.85));

const vec2 LA_UP = vec2(1.0, 0.0); // desenho em pé (sem giro)

// Paleta dos avisos: azul do céu (golpes de dragão, vento e água) ou a do Hiper-raio (laranja: custa Recarga).
EPal la_pal(bool beam) {
	EPal P;
	P.o = LA_O;
	P.d = beam ? vec3(0.45, 0.22, 0.08) : LA_D;
	P.m = beam ? vec3(0.80, 0.42, 0.14) : LA_M;
	P.c = beam ? LA_F : LA_C;
	P.w = beam ? LA_K : LA_S;
	P.a1 = LA_F;
	P.a2 = LA_K;
	return P;
}

vec2 la_w(Hz h, vec2 l) {
	return h.o + h.ax * l.x + h.ay * l.y;
}

vec2 la_rot(vec2 v, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(v.x * c - v.y * s, v.x * s + v.y * c);
}

// Cor do índice `ix` na rampa `rp`. Modo 0 cheio; 1 fantasma (o aviso: contorno claro e miolo ralo); 2 clarão; 3 sombra
// no chão (xadrez escuro); 4 imagem residual (contorno e miolo claro em pontilhado de 50%).
vec4 la_ink(Hz h, int ix, int rp, int mode) {
	if (ix == 0) {
		return vec4(0.0);
	}
	if (mode == 3) {
		return mod(h.cell.x + h.cell.y, 2.0) < 1.0 ? vec4(0.03, 0.04, 0.10, 0.82) : vec4(0.0);
	}
	if (mode == 1) {
		if (ix == 1) {
			return vec4(LA_RAMP[rp * 5 + 2], 1.0);
		}
		return bayer4(h.cell) < 0.2 ? vec4(LA_RAMP[rp * 5], 0.9) : vec4(0.0);
	}
	if (mode == 4) {
		if (ix == 1) {
			return vec4(LA_RAMP[rp * 5 + 1], 1.0);
		}
		return mod(h.cell.x + h.cell.y, 2.0) < 1.0 ? vec4(LA_K, 1.0) : vec4(0.0);
	}
	if (ix == 1) {
		return vec4(LA_O, 1.0);
	}
	if (mode == 2) {
		return vec4(ix == 2 ? LA_K : vec3(1.0), 1.0);
	}
	if (ix <= 4) {
		return vec4(LA_RAMP[rp * 5 + ix - 2], 1.0);
	}
	return vec4(ix == 5 ? vec3(1.0) : LA_RAMP[rp * 5 + ix - 3], 1.0);
}

// Motivo `cell` em `c`, apontado para `dir` (espelhado se aponta para a esquerda: a luz fica em cima).
vec4 la_put(Hz h, vec2 c, vec2 dir, int cell, int rp, int mode) {
	return la_ink(h, e4_spr(h, c, dir, cell), rp, mode);
}

// O mesmo sem o espelho automático.
vec4 la_putr(Hz h, vec2 c, vec2 dir, int cell, int rp, int mode, bool flip) {
	return la_ink(h, e4_spr_raw(h, c, dir, cell, flip), rp, mode);
}

// Sombra elíptica no chão (o que voa ou cai tem sombra): xadrez escuro com a borda fechada, meio-eixo `rx`.
vec4 la_shadow(Hz h, vec2 c, float rx) {
	vec2 d = (h.cw - c) * vec2(1.0, 2.7);
	float q = dot(d, d) / (rx * rx);
	if (q > 1.0) {
		return vec4(0.0);
	}
	return (q > 0.72 || mod(h.cell.x + h.cell.y, 2.0) < 1.0) ? vec4(0.03, 0.04, 0.10, 0.82) : vec4(0.0);
}

// `n` motivos iguais em volta de `c` no raio `rr` (o mais perto do pixel), erguidos `up` px.
vec4 la_ring(Hz h, vec2 c, float n, float a0, float rr, float up, int cell, int rp, int mode) {
	vec2 d = h.cw - c + vec2(0.0, up);
	float sec = TAU / n;
	float an = a0 + floor((ang(d) - a0) / sec + 0.5) * sec;
	return la_put(h, c - vec2(0.0, up) + vec2(cos(an), sin(an)) * rr, LA_UP, cell, rp, mode);
}

// Fumaça: `n` nuvens que nascem, incham e sobem desmanchando, do raio r0 ao r1 em `life` s.
vec4 la_puffs(Hz h, vec2 c, float n, float a0, float r0, float r1, float age, float life, int rp) {
	if (age < 0.0 || age >= life) {
		return vec4(0.0);
	}
	float q = age / life;
	return la_ring(h, c, n, a0, mix(r0, r1, 1.0 - (1.0 - q) * (1.0 - q)), floor(q * 5.0) * PX,
			M_PUFF0 + (q < 0.3 ? 0 : (q < 0.62 ? 1 : 2)), rp, 0);
}

bool la_dot(Hz h, vec2 c) {
	return art_off(h.cw, c) == vec2(0.0);
}

bool la_plus(Hz h, vec2 c) {
	vec2 o = abs(art_off(h.cw, c));
	return o.x + o.y <= 1.0;
}

// Contorno da área que fere: aviso com a frente do tempo; golpe tracejado; no eco, nada.
vec4 la_base(Hz h, EPal P, BC b, bool locked) {
	if (b.warn) {
		return e4_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, locked, 0.0);
	}
	if (!b.live) {
		return vec4(0.0);
	}
	return e4_rim(P, b.sd, h.cell, 1.0);
}

// Estrela de impacto em `c`: clarão no 1º quadro, coroa, depois a coroa oca.
vec4 la_pow(Hz h, vec2 c, float age, int rp) {
	if (age < 0.0 || age >= 0.3) {
		return vec4(0.0);
	}
	return la_putr(h, c, LA_UP, age < 0.17 ? M_POW_A : M_POW_B, rp, age < 0.085 ? 2 : 0, false);
}

// Anel de choque de 1 pixel que abre a `spd` px/s até `lim`.
bool la_shock(Hz h, BC b, float spd, float lim) {
	float ring = b.sq * spd;
	return abs(b.r - ring) < PX && ring > 6.0 && ring < lim && fract((h.cell.x + h.cell.y) / 6.0) < 0.67;
}

// Cratera que fica no eco e some em pontilhado.
vec4 la_crater(Hz h, vec2 c, float aft) {
	if (aft < 0.0 || bayer4(h.cell) > 1.0 - aft / 0.45) {
		return vec4(0.0);
	}
	return la_putr(h, c, LA_UP, M_CRATER, R_ROCK, 0, false);
}

// Fim de uma bola (acabou a vida ou bateu): uma nuvem no lugar.
vec4 la_poof(Hz h, BC b, int rp) {
	if (b.aft < 0.0) {
		return vec4(0.0);
	}
	return la_put(h, h.o - vec2(0.0, floor(b.aft * 12.0) * PX), LA_UP, M_PUFF0 + (b.aft < 0.12 ? 0 : (b.aft < 0.28 ? 1 : 2)), rp, 0);
}

// --- Hiper-raio (linha): reto, varredura, duplo, aéreo e triplo (`st`) ---

// AVISO: o contorno laranja do feixe, o fio da mira correndo no eixo e o ORBE de energia que carrega na boca (cresce na
// metade do aviso, faíscas convergem, pisca com a mira travada). GOLPE: clarão de 1 quadro; núcleo claro cheio, faixa do
// meio em pontilhado na cor da forma, borda laranja em dentes que correm, pulsos em divisa e faíscas laterais de 4
// quadros. ECO: o núcleo apaga em pontilhado e sobe fumaça ao longo do feixe (a Recarga começa).
vec4 la_beam(Hz h, EPal P, BC b, int st) {
	float hw = h.rad * 0.5;
	float x = h.lp.x;
	float y = h.lp.y;
	float ay = hw + b.sd; // distância ao eixo (nas pontas redondas, ao centro da ponta)
	bool locked = h.lock_t > 0.0 && h.tm >= h.tele - h.lock_t;
	vec2 mz = la_w(h, vec2(18.0, 0.0)); // a boca
	if (b.warn) {
		if (abs(x - 18.0) < 64.0 && abs(y) < 64.0) {
			vec4 o = la_putr(h, mz, LA_UP, (b.u > 0.5 ? M_ORBB0 : M_ORB0) + int(mod(b.fr, 2.0)), R_BEAM,
					locked && mod(b.fr, 2.0) < 1.0 ? 2 : 0, false);
			if (o.a > 0.0) {
				return o;
			}
			for (int k = 0; k < 6; k++) {
				float ak = float(k) * 1.047 + floor(b.fr / 2.0) * 0.4;
				float q = fract(b.u * 3.0 + float(k) * 0.37);
				if (la_plus(h, mz + vec2(cos(ak), sin(ak)) * (16.0 + 42.0 * (1.0 - q)))) {
					return vec4(k % 2 == 0 ? LA_K : LA_F, 1.0);
				}
			}
		}
		if (b.sd < -PX) {
			float yy = st == L_TWIN ? abs(y) - hw * 0.45 : y;
			if (abs(yy) < 1.0 && x > 34.0 && x < h.len && fract((x - b.fr * 10.0) / 20.0) < 0.5) {
				return vec4(locked ? LA_K : LA_F, 1.0);
			}
		} else if (st == L_SWEEP && x > 60.0 && x < h.len - 20.0) {
			// setas do sentido da varredura, do lado para onde o feixe vai
			float u2 = y * (h.spin < 0.0 ? -1.0 : 1.0) - hw - 5.0;
			float v = abs(mod(x, 110.0) - 55.0);
			float lift = mod(b.fr, 4.0) < 2.0 ? 0.0 : PX;
			if (v < 9.0 && u2 > 0.0 && (abs(u2 - lift - (9.0 - v)) < 1.3 || abs(u2 - lift - (15.0 - v)) < 1.3)) {
				return vec4(locked ? LA_K : LA_F, 1.0);
			}
		}
		return e4_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, locked, 0.0);
	}
	if (b.live) {
		if (b.sd > 16.0) {
			return vec4(0.0);
		}
		if (x < 70.0) {
			vec4 o = la_putr(h, mz, LA_UP, M_ORBB0 + int(mod(b.fr, 2.0)), R_BEAM, b.f < 2.0 ? 2 : 0, false);
			if (o.a > 0.0) {
				return o;
			}
		}
		float run = b.fr * 14.0;
		float tooth = st == L_BEAM ? 2.0 * PX : PX;
		float edge = hw - mod(floor((x - run) / 10.0), 2.0) * tooth; // a borda em dentes que correm
		if (ay >= edge) {
			if (ay < edge + PX) {
				return vec4(LA_O, 1.0);
			}
			// faíscas laterais: nascem na borda e saltam para fora em 4 quadros
			float kx = floor(x / 24.0);
			float hv = h21(vec2(kx, 4.7 + h.seed));
			float ph = mod(b.fr + floor(hv * 4.0), 4.0);
			float side = y < 0.0 ? -1.0 : 1.0;
			if (h21(vec2(kx, side + floor((b.fr + floor(hv * 4.0)) / 4.0))) < 0.55
					&& la_plus(h, la_w(h, vec2((kx + 0.3 + 0.4 * hv) * 24.0, side * (hw + 4.0 + ph * 3.0))))) {
				return vec4(ph < 2.0 ? LA_SPK[st] : LA_F, 1.0);
			}
			return vec4(0.0);
		}
		if (ay > edge - 2.0 * PX) {
			return vec4(LA_F, 1.0);
		}
		if (b.f < 1.0) {
			// clarão de 1 quadro: o miolo branco cheio e o resto em xadrez
			return ay < hw * 0.5 || mod(h.cell.x + h.cell.y, 2.0) < 1.0 ? vec4(1.0) : vec4(0.0);
		}
		float core = max(3.0, hw * 0.16);
		if (st == L_TWIN) {
			// dois fios trançados
			float ph = (x - b.fr * 18.0) / 22.0;
			float y1 = sin(ph) * hw * 0.42;
			bool front = cos(ph) > 0.0;
			if (abs(y - (front ? y1 : -y1)) < core) {
				return vec4(front ? LA_K : LA_BAND[st], 1.0);
			}
			if (abs(y + (front ? y1 : -y1)) < core) {
				return vec4(front ? LA_BAND[st] : LA_K, 1.0);
			}
		} else if (ay < core) {
			return vec4(LA_K, 1.0);
		}
		// pulsos em divisa ">" que correm pelo feixe (aéreo: anéis de vento mais juntos, virados ao contrário)
		float per = st == L_SKY ? 40.0 : 64.0;
		float pz = fract((x + (st == L_SKY ? -ay : ay) * 0.9 - b.fr * 26.0) / per);
		if (pz < 0.09 && x > 8.0) {
			return vec4(st == L_SKY ? LA_S : vec3(1.0), 1.0);
		}
		float t = (ay - core) / max(edge - 2.0 * PX - core, 1.0); // 0 junto ao núcleo, 1 na borda
		if (t < 0.33) {
			return bayer4(h.cell) < 0.8 ? vec4(mix(LA_BAND[st], vec3(1.0), 0.45), 1.0) : vec4(0.0);
		}
		if (t < 0.7) {
			return bayer4(h.cell) < 0.55 ? vec4(LA_BAND[st], 1.0) : vec4(0.0);
		}
		return bayer4(h.cell) < 0.3 ? vec4(mix(LA_BAND[st], LA_F, 0.5), 1.0) : vec4(0.0);
	}
	// eco
	float q = b.aft / 0.45;
	if (abs(y) < PX && x > 0.0 && x < h.len && bayer4(h.cell) > q && fract(x / 10.0) < 0.7) {
		return vec4(q < 0.35 ? LA_K : LA_F, 1.0);
	}
	float seg = 104.0;
	float kk = floor(x / seg + 0.5);
	if (kk >= 1.0 && kk * seg < h.len) {
		vec4 pf = la_putr(h, la_w(h, vec2(kk * seg, mod(kk, 2.0) < 1.0 ? 8.0 : -8.0)) - vec2(0.0, floor(q * 9.0) * PX), LA_UP,
				M_PUFF0 + (q < 0.3 ? 0 : (q < 0.62 ? 1 : 2)), R_DUST, 0, false);
		if (pf.a > 0.0) {
			return pf;
		}
	}
	if (abs(x - 18.0) < 50.0) {
		return la_putr(h, mz - vec2(0.0, floor(q * 12.0) * PX), LA_UP, M_PUFF0 + (q < 0.3 ? 0 : (q < 0.62 ? 1 : 2)), R_DUST, 0, false);
	}
	return vec4(0.0);
}

// --- Gyarados ---

// Fúria do Dragão (bola que persegue, dano fixo): a CHAMA DE DRAGÃO, azul por fora e laranja por dentro, com focinho,
// chifres e olho, a cauda em línguas, com o escudo rachado flutuando em cima (dano fixo: nenhuma defesa ajuda); no
// aviso pisca parada com o rumo pontilhado; sombra no chão; no fim, fumaça.
vec4 la_rage(Hz h, EPal P, BC b) {
	if (b.aft >= 0.0) {
		return la_poof(h, b, R_RAGE);
	}
	vec4 s = la_put(h, h.o - h.ax * 9.0, h.ax, M_RAGE0 + int(mod(floor(b.fr / 2.0), 2.0)), R_RAGE, b.warn && b.u > 0.7 && mod(b.fr, 2.0) < 1.0 ? 2 : 0);
	if (s.a > 0.0) {
		return s;
	}
	// o escudo rachado acompanha a chama: dano fixo, nenhuma defesa ajuda
	vec4 sh = la_putr(h, h.o - vec2(0.0, 30.0 + mod(floor(b.fr / 3.0), 2.0) * PX), LA_UP, M_SHIELD, R_DUST, 0, false);
	if (sh.a > 0.0) {
		return sh;
	}
	if (b.warn) {
		if (h.lp.x > 24.0 && h.lp.x < 78.0 && abs(h.lp.y) < 1.0 && fract((h.lp.x - b.fr * 4.0) / 10.0) < 0.5) {
			return vec4(LA_F, 1.0);
		}
	} else {
		for (int k = 0; k < 2; k++) {
			float ak = b.fr * 0.7 + float(k) * PI;
			if (la_plus(h, h.o + vec2(cos(ak), sin(ak) * 0.6) * 20.0)) {
				return vec4(k == 0 ? LA_K : LA_F, 1.0);
			}
		}
	}
	return la_shadow(h, h.o + vec2(0.0, 24.0), 12.0);
}

// Tornado (zona que anda e puxa): o FUNIL em pé sobre o círculo, em 3 quadros, com entulho girando na frente; no aviso
// ele aparece em fantasma; no chão, o contorno da zona e riscos em espiral; no eco desmancha.
vec4 la_twister(Hz h, EPal P, BC b) {
	float q = b.aft >= 0.0 ? b.aft / 0.45 : 0.0;
	vec2 base = h.o + vec2(0.0, 10.0);
	if (h.rel.y < h.rad + 12.0) {
		if (!b.warn && q < 0.5) {
			for (int k = 0; k < 3; k++) {
				float ak = b.fr * 0.5 + float(k) * 2.094;
				if (sin(ak) > 0.0) {
					vec2 c = base + vec2(cos(ak) * h.rad * 0.8, sin(ak) * 8.0 - 26.0 - 26.0 * float(k));
					vec4 d = la_put(h, c, LA_UP, k == 1 ? M_LEAF : M_ROCK_S, k == 1 ? R_WIND : R_ROCK, 0);
					if (d.a > 0.0) {
						return d;
					}
				}
			}
		}
		// no aviso, o funil em fantasma (contorno e miolo ralo), piscando cheio quando vai começar
		vec4 f = la_putr(h, base - vec2(0.0, 56.0), LA_UP, M_FUNNEL0 + int(mod(floor(b.fr / 2.0), 3.0)), R_WIND,
				b.warn && !(b.u > 0.75 && mod(b.fr, 2.0) < 1.0) ? 1 : 0, false);
		if (f.a > 0.0 && bayer4(h.cell) >= q) {
			return f;
		}
	}
	if (b.live && b.sd < 0.0 && b.r > 8.0) {
		float sp = fract((b.a + b.r * 0.05 - b.fr * 0.3) / (TAU / 4.0));
		if (sp < 0.07 && fract(b.r / 8.0) < 0.6) {
			return vec4(LA_S, 0.9);
		}
	}
	return la_base(h, P, b, false);
}

// Mordida (cone no fim da corrida): as MANDÍBULAS do Gyarados com a dobradiça na origem do cone. No aviso, abertas nas
// duas bordas do cone (a de cima azul com a crista e o olho, a de baixo creme), tremendo; no golpe fecham num clarão
// com a estrela no meio; no eco reabrem e somem.
vec4 la_bite(Hz h, EPal P, BC b) {
	float th = h.rad;
	int mode = 0;
	if (b.warn) {
		th = h.rad + (b.u > 0.6 && mod(b.fr, 2.0) < 1.0 ? 0.05 : 0.0);
		mode = b.u > 0.82 && mod(b.fr, 2.0) < 1.0 ? 2 : 0;
	} else if (b.live) {
		th = b.f < 1.0 ? h.rad * 0.5 : 0.17;
		mode = b.f < 1.0 ? 2 : 0;
	} else {
		th = 0.17 + 0.26 * floor(clamp(b.aft / 0.3, 0.0, 1.0) * 3.0) / 3.0;
	}
	if (b.aft < 0.25 || bayer4(h.cell) > (b.aft - 0.25) / 0.2) {
		float s = h.ax.x >= 0.0 ? 1.0 : -1.0;
		vec2 da = la_rot(h.ax, -th * s);
		vec2 db = la_rot(h.ax, th * s);
		vec4 up = la_put(h, h.o + da * 60.0, da, M_JAW_UP, R_GYA, mode);
		if (up.a > 0.0) {
			return up;
		}
		vec4 lo = la_putr(h, h.o + db * 60.0, db, M_JAW_LO, R_CREAM, mode, !(db.x < -0.01));
		if (lo.a > 0.0) {
			return lo;
		}
	}
	if (b.warn) {
		return e4_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, false, 0.0);
	}
	vec4 pw = la_pow(h, h.o + h.ax * h.reach * 0.62, b.sq, R_ZAP);
	if (pw.a > 0.0) {
		return pw;
	}
	return la_base(h, P, b, false);
}

// Furacão (zona grande que puxa e persegue): a tempestade vista de cima. Três braços de nuvem em espiral que giram em
// volta do olho, crista clara na frente de cada braço e pontilhado atrás; folhas, penas e pedras rodando. No aviso, só
// as cristas tracejadas crescendo do centre; no eco, os braços somem em pontilhado.
vec4 la_hurricane(Hz h, EPal P, BC b) {
	float q = b.aft >= 0.0 ? b.aft / 0.45 : 0.0;
	float rot = b.fr * 0.26;
	if (!b.warn && q < 0.6) {
		for (int k = 0; k < 5; k++) {
			float ak = rot * (1.9 - 0.2 * float(k)) + float(k) * 1.257;
			vec2 t = vec2(cos(ak), sin(ak));
			vec4 d = la_put(h, h.o + t * vec2(1.0, 0.82) * h.rad * (0.34 + 0.13 * float(k)), vec2(-t.y, t.x),
					k == 1 ? M_ROCK_S : (k == 3 ? M_FEATHER : M_LEAF), k == 1 ? R_ROCK : (k == 3 ? R_AERO : R_WIND), 0);
			if (d.a > 0.0) {
				return d;
			}
		}
	}
	float lim = h.rad * (b.warn ? floor(b.u * 6.0 + 1.0) / 7.0 : 1.0);
	if (b.r < lim - PX && b.r > 9.0) {
		if (b.r < 13.0) {
			return fract(b.a * 2.2) < 0.7 ? vec4(LA_O, 0.95) : vec4(0.0); // o olho
		}
		float s = fract((b.a - rot + log(b.r) * 1.9) / (TAU / 3.0));
		if (b.warn) {
			if (s < 0.05 && fract(b.r / 12.0) < 0.6) {
				return vec4(b.u > 0.72 && mod(b.fr, 2.0) < 1.0 ? P.w : P.c, 1.0);
			}
		} else if (s < 0.5) {
			if (s < 0.035) {
				return bayer4(h.cell) >= q ? vec4(LA_O, 0.95) : vec4(0.0);
			}
			if (s < 0.1) {
				return bayer4(h.cell) >= q ? vec4(LA_S, 1.0) : vec4(0.0);
			}
			if (bayer4(h.cell) < (0.62 - 1.3 * (s - 0.1)) * (1.0 - q)) {
				return vec4(LA_RAMP[R_WIND * 5 + (s < 0.24 ? 1 : 0)], 1.0);
			}
		}
	}
	return la_base(h, P, b, false);
}

// --- Dragonair ---

// Onda de Trovão (anel que abre, com abertura; paralisa): dois fios de RAIO em ziguezague que mudam a cada 2 quadros,
// faíscas saltando para fora e o contorno tracejado da faixa. No aviso, faíscas estalam em volta do corpo e duas linhas
// tracejadas marcam a saída (as bordas da abertura).
vec4 la_twave(Hz h, EPal P, BC b) {
	float d = b.r - h.len;
	float gapd = (h.extra - abs(b.a)) * max(b.r, 1.0); // > 0 dentro da abertura
	if (b.warn) {
		if (b.r < 70.0) {
			vec4 sp = la_ring(h, h.o, 6.0, floor(b.fr / 2.0) * 0.9, 42.0, 0.0, M_SPARK, R_ZAP, mod(b.fr, 2.0) < 1.0 ? 0 : 2);
			if (sp.a > 0.0) {
				return sp;
			}
		}
		if (abs(gapd) < 1.2 && b.r > 34.0 && b.r < 160.0 && fract((b.r - b.fr * 6.0) / 14.0) < 0.5) {
			return vec4(LA_S, 1.0);
		}
		return e4_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, false, 0.0);
	}
	if (b.aft >= 0.0 || gapd > 2.0) {
		return vec4(0.0);
	}
	float m = b.a * h.len;
	float sd2 = floor(b.fr / 2.0);
	float z1 = zig(vec2(m, d), h.thick * 0.3, 12.0, sd2 + 1.0, 0.0);
	if (z1 < 1.4) {
		return vec4(1.0);
	}
	if (z1 < 3.4) {
		return vec4(LA_ZAP, 1.0);
	}
	if (z1 < 5.0) {
		return vec4(LA_O, 0.95);
	}
	if (zig(vec2(m + 5.0, d), h.thick * 0.42, 9.0, sd2 + 7.0, 0.0) < 1.2) {
		return vec4(LA_C, 1.0);
	}
	float sec = TAU / 12.0;
	float kk = floor(b.a / sec + 0.5);
	if (h21(vec2(kk, sd2)) < 0.5) {
		vec2 t = vec2(cos(kk * sec), sin(kk * sec));
		vec4 sp = la_put(h, la_w(h, t * (h.len + h.thick * 0.5 + 12.0)), h.ax * t.x + h.ay * t.y, M_SPARK, R_ZAP, 0);
		if (sp.a > 0.0) {
			return sp;
		}
	}
	return e4_rim(P, b.sd, h.cell, 1.0);
}

// Pancada de Cauda (meia-lua com mira que empurra): a CAUDA do Dragonair, azul em cima e branca embaixo, com as duas
// pérolas na ponta. No aviso, erguida numa borda do cone com o arco tracejado do sentido; no golpe varre o cone de uma
// borda à outra com rastro em arco; no eco, poeira na borda e o rastro some.
vec4 la_tail(Hz h, EPal P, BC b) {
	bool locked = h.lock_t > 0.0 && h.tm >= h.tele - h.lock_t;
	float s = h.ax.x >= 0.0 ? 1.0 : -1.0; // começa em cima na tela
	float th = -h.rad;
	int mode = 0;
	if (b.warn) {
		mode = locked && mod(b.fr, 2.0) < 1.0 ? 2 : 0;
	} else if (b.live) {
		// quatro passos de uma borda à outra, contados do golpe (o aviso não cai na grade dos quadros)
		float into = (h.tm - h.tele) / max(h.act, 0.01);
		th = mix(-h.rad, h.rad, floor(clamp(into, 0.0, 0.999) * 4.0) / 3.0);
		mode = into < 0.2 ? 2 : 0;
	} else {
		th = h.rad;
	}
	if (b.aft < 0.2) {
		vec2 d = la_rot(h.ax, th * s);
		float root = h.reach - 122.0;
		vec4 t = la_put(h, h.o + d * (root + 62.0), d, M_TAIL, R_NAIR, mode);
		if (t.a > 0.0) {
			return t;
		}
		vec4 l = e4_limb(h, h.o, d, 14.0, root, 6.0, LA_O, LA_RAMP[R_NAIR * 5 + 3], LA_RAMP[R_NAIR * 5 + 1], LA_RAMP[R_NAIR * 5 + 2], mode, 0.0, vec3(0.0));
		if (l.a > 0.0) {
			return l;
		}
	}
	float ar = b.a * s;
	if (b.warn) {
		if (abs(b.r - h.reach * 0.72) < 1.0 && abs(ar) < h.rad - 0.06 && fract((ar * b.r - b.fr * 8.0) / 18.0) < 0.5) {
			return vec4(locked ? P.w : P.c, 1.0);
		}
		return e4_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, locked, 0.0);
	}
	if (b.sd < 0.0 && b.r > h.reach * 0.42) {
		float back = th - ar; // quanto a cauda já passou daqui
		if (back > 0.0 && back < 1.3) {
			float fade = back / 1.3 + max(b.aft, 0.0) / 0.3;
			if (mod(floor(b.r / PX), 4.0) < 1.0 && bayer4(h.cell) > fade) {
				return vec4(fade < 0.3 ? LA_S : LA_C, 1.0);
			}
		}
	}
	if (b.aft >= 0.0) {
		for (int k = -1; k <= 1; k++) {
			vec2 d = la_rot(h.ax, float(k) * 0.75);
			float qq = b.aft / 0.45;
			vec4 pf = la_put(h, h.o + d * (h.reach * (0.86 + 0.14 * qq)) - vec2(0.0, floor(qq * 5.0) * PX), LA_UP,
					M_PUFF0 + (qq < 0.3 ? 0 : (qq < 0.62 ? 1 : 2)), R_DUST, 0);
			if (pf.a > 0.0) {
				return pf;
			}
		}
		return vec4(0.0);
	}
	return e4_rim(P, b.sd, h.cell, 1.0);
}

// --- Dragonair 2 ---

// Cauda Aquática, o pouso (círculo): no aviso, a sombra do salto cresce e gotas giram fechando; no golpe a cauda
// d'água bate do lado do corpo num clarão e abre a COROA de água, gotas voam em arco; no eco, ondas no chão.
vec4 la_aqua(Hz h, EPal P, BC b) {
	bool locked = b.warn && b.u > 0.56;
	if (b.warn) {
		vec4 d = la_ring(h, h.o, 6.0, b.fr * 0.21, h.rad * (1.0 - 0.55 * b.u), 0.0, M_DROP, R_WATER, 0);
		if (d.a > 0.0) {
			return d;
		}
		vec4 sh = la_shadow(h, h.o, h.rad * (0.25 + 0.45 * b.u));
		if (sh.a > 0.0) {
			return sh;
		}
		return e4_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, locked, 0.0);
	}
	if (b.live) {
		vec4 t = la_put(h, h.o - h.ax * 26.0, h.ax, M_TAIL, R_WATER, b.f < 1.0 ? 2 : 0);
		if (t.a > 0.0) {
			return t;
		}
	}
	float q = clamp(b.sq / 0.5, 0.0, 1.0);
	if (b.sq < 0.5) {
		vec4 d = la_ring(h, h.o, 8.0, h.seed, h.rad * (0.45 + 0.75 * q), floor(sin(q * PI) * 13.0) * PX, M_DROP, R_WATER, 0);
		if (d.a > 0.0) {
			return d;
		}
	}
	if (b.aft < 0.0 || bayer4(h.cell) > b.aft / 0.45) {
		vec4 sp = la_putr(h, h.o, LA_UP, M_SPLASH0 + (b.sq < 0.17 ? 0 : 1), R_WATER, b.f < 1.0 && b.live ? 2 : 0, false);
		if (sp.a > 0.0) {
			return sp;
		}
	}
	if (la_shock(h, b, 300.0, h.rad * 1.15) || la_shock(h, b, 170.0, h.rad)) {
		return vec4(LA_RAMP[R_WATER * 5 + 2], 1.0);
	}
	return la_base(h, P, b, false);
}

// Cauda Aquática, o respingo (anel que abre do pouso): a ONDA em anel, crista de espuma recortada por fora, miolo azul
// em pontilhado com riscos claros, gotas saltando à frente. No aviso, o círculo fino tracejado até onde ela chega.
vec4 la_splash(Hz h, EPal P, BC b) {
	float d = b.r - h.len;
	float ht = h.thick * 0.5;
	bool in_gap = h.extra - abs(b.a) > 0.0;
	if (b.warn) {
		if (abs(b.r - (h.reach + ht)) < 1.0 && !in_gap && fract((b.a * h.reach - b.fr * 4.0) / 14.0) < 0.4) {
			return vec4(P.c, 0.95);
		}
		return e4_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, false, 0.0);
	}
	if (in_gap || abs(d) > ht + 24.0) {
		return vec4(0.0);
	}
	float m = b.a * h.len;
	if (b.aft >= 0.0) {
		return abs(d) < ht && bayer4(h.cell) < 0.14 * (1.0 - b.aft / 0.45) ? vec4(LA_RAMP[R_WATER * 5 + 3], 1.0) : vec4(0.0);
	}
	float fo = ht - abs(fract(m / 18.0) - 0.5) * 8.0; // a crista recortada
	if (d > fo && d <= fo + PX) {
		return vec4(LA_O, 0.95);
	}
	if (d > fo - 2.0 * PX && d <= fo) {
		return vec4(LA_RAMP[R_WATER * 5 + 3], 1.0);
	}
	if (d <= fo - 2.0 * PX && d > -ht) {
		if (d < -ht + PX) {
			return fract(m / 10.0) < 0.6 ? vec4(LA_RAMP[R_WATER * 5 + 4], 1.0) : vec4(0.0);
		}
		if (mod(floor(d / PX), 4.0) < 1.0 && fract((m + b.fr * 6.0) / 22.0) < 0.55) {
			return vec4(LA_RAMP[R_WATER * 5 + 2], 1.0);
		}
		return bayer4(h.cell) < 0.4 ? vec4(LA_RAMP[R_WATER * 5 + 1], 1.0) : vec4(0.0);
	}
	if (d > ht) {
		return la_ring(h, h.o, 10.0, h.seed, h.len + ht + 12.0, mod(b.fr, 2.0) * 2.0 * PX, M_DROP, R_WATER, 0);
	}
	return vec4(0.0);
}

// Ultraje, a onda de impacto no fim da última investida (círculo): as GARRAS. No aviso, três talhos finos em fantasma
// sobre o círculo; no golpe, os talhos cheios num clarão, estrela, anel de choque e pedras; no eco, os talhos ficam
// escuros no chão e somem.
vec4 la_claw(Hz h, EPal P, BC b) {
	if (b.warn) {
		vec4 g = la_put(h, h.o, h.ax, M_CLAW0, R_CLAW, b.u > 0.75 && mod(b.fr, 2.0) < 1.0 ? 2 : 0);
		if (g.a > 0.0) {
			return g;
		}
		return e4_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, false, 0.0);
	}
	if (b.live || b.aft < 0.1) {
		vec4 g = la_put(h, h.o, h.ax, M_CLAW1, R_CLAW, b.f < 1.0 ? 2 : 0);
		if (g.a > 0.0) {
			return g;
		}
	} else if (bayer4(h.cell) > (b.aft - 0.1) / 0.35) {
		int ix = e4_spr(h, h.o, h.ax, M_CLAW1);
		if (ix != 0) {
			return vec4(ix == 5 ? vec3(0.26, 0.12, 0.2) : LA_O, 0.92);
		}
	}
	float q = clamp(b.sq / 0.5, 0.0, 1.0);
	if (b.sq < 0.5) {
		vec4 d = la_ring(h, h.o, 6.0, h.seed, h.rad * (0.5 + 0.8 * q), floor(sin(q * PI) * 11.0) * PX, M_ROCK_S, R_ROCK, 0);
		if (d.a > 0.0) {
			return d;
		}
	}
	vec4 pf = la_puffs(h, h.o, 4.0, h.seed + 0.6, h.rad * 0.4, h.rad * 0.95, b.sq - 0.1, 0.5, R_DUST);
	if (pf.a > 0.0) {
		return pf;
	}
	if (la_shock(h, b, 420.0, h.rad * 1.2)) {
		return vec4(LA_F, 1.0);
	}
	return la_base(h, P, b, false);
}

// --- Aerodactyl ---

// Mergulho (círculo que segue o jogador, com o corpo sumido no céu): a SOMBRA do Aerodactyl de asas abertas no chão,
// pequena e depois grande (ele desce), riscos de vento caindo; nos últimos quadros ele aparece mergulhando de cima. No
// golpe (o corpo já pousou): estrela, anel de choque, penas e pedras em arco; no eco, cratera e poeira.
vec4 la_dive(Hz h, EPal P, BC b) {
	vec2 dd = normalize(vec2(h.ax.x * 0.55, 1.0)); // mergulha de cima, inclinado para o lado do alvo
	if (b.warn) {
		bool locked = h.tele - h.tm < h.lock_t;
		float left = h.tele - b.tq;
		if (left < 0.26) {
			float q = 1.0 - left / 0.26;
			vec4 p = la_putr(h, h.o - dd * (20.0 + floor((1.0 - q * q) * 150.0 / PX) * PX), dd, M_PTERO, R_AERO, 0, false);
			if (p.a > 0.0) {
				return p;
			}
		}
		vec4 e = e4_edge(P, b.sd, b.m, b.tq, b.u, locked, 0.0);
		if (e.a > 0.0) {
			return e;
		}
		vec4 s = la_putr(h, h.o, dd, b.u < 0.45 ? M_PTERO_SH_S : M_PTERO_SH, R_AERO, 3, false);
		if (s.a > 0.0) {
			return s;
		}
		if (b.sd < 0.0) {
			float col = floor(h.rel.x / 14.0);
			float hv = h21(vec2(col, 5.0 + h.seed));
			if (abs(h.rel.x - (col + 0.5) * 14.0 - (hv - 0.5) * 8.0) < 1.0
					&& fract((h.rel.y - b.fr * 16.0 * (0.6 + hv)) / 64.0 + hv) < 0.2) {
				return vec4(LA_S, 0.95);
			}
		}
		return vec4(0.0);
	}
	vec4 pw = la_pow(h, h.o, b.sq, R_ZAP);
	if (pw.a > 0.0) {
		return pw;
	}
	float q = clamp(b.sq / 0.5, 0.0, 1.0);
	if (b.sq < 0.5) {
		float hop = floor(sin(q * PI) * 12.0) * PX;
		vec4 f = la_ring(h, h.o, 5.0, h.seed + 0.5, h.rad * (0.45 + 0.75 * q), hop, M_FEATHER, R_AERO, 0);
		if (f.a > 0.0) {
			return f;
		}
		vec4 d = la_ring(h, h.o, 6.0, h.seed, h.rad * (0.35 + 0.6 * q), hop * 0.6, M_ROCK_S, R_ROCK, 0);
		if (d.a > 0.0) {
			return d;
		}
	}
	vec4 pf = la_puffs(h, h.o, 5.0, h.seed + 0.3, h.rad * 0.4, h.rad, b.sq - 0.08, 0.5, R_DUST);
	if (pf.a > 0.0) {
		return pf;
	}
	vec4 cr = la_crater(h, h.o, b.aft);
	if (cr.a > 0.0) {
		return cr;
	}
	if (la_shock(h, b, 440.0, h.rad * 1.2)) {
		return vec4(LA_S, 1.0);
	}
	return la_base(h, P, b, false);
}

// Poder Ancestral (bolas que orbitam e saem em espiral): PEDRAS antigas com a runa acesa, três faíscas em órbita, rastro
// de brilho e a sombra no chão; no aviso flutuam piscando; no fim viram poeira.
vec4 la_ancient(Hz h, EPal P, BC b) {
	if (b.aft >= 0.0) {
		return la_poof(h, b, R_ROCK);
	}
	vec2 c = h.o - vec2(0.0, b.warn ? mod(floor(b.fr / 3.0), 2.0) * PX : 0.0);
	vec4 s = la_putr(h, c, LA_UP, M_RUNE, R_ROCK, b.warn && b.u > 0.7 && mod(b.fr, 2.0) < 1.0 ? 2 : 0, false);
	if (s.a > 0.0) {
		return s;
	}
	for (int k = 0; k < 3; k++) {
		float ak = b.fr * 0.5 + float(k) * 2.094;
		if (la_plus(h, c + vec2(cos(ak), sin(ak) * 0.7) * 17.0)) {
			return vec4(k == 0 ? vec3(1.0) : LA_RAMP[R_ROCK * 5 + 3], 1.0);
		}
	}
	if (!b.warn) {
		for (int k = 1; k <= 3; k++) {
			if (la_dot(h, h.o - h.ax * (10.0 + 7.0 * float(k)) + h.ay * (mod(b.fr + float(k), 2.0) < 1.0 ? 2.0 : -2.0))) {
				return vec4(LA_RAMP[R_ROCK * 5 + 3], 1.0);
			}
		}
	}
	return la_shadow(h, h.o + vec2(0.0, 20.0), 9.0);
}

// Deslize de Pedras (chuva de círculos): o PEDREGULHO cai do alto sobre a sombra que cresce, crava num clarão, racha em
// pedras que saltam; no eco, cratera e poeira.
vec4 la_rock(Hz h, EPal P, BC b) {
	float side = h21(vec2(h.seed, 3.0)) < 0.5 ? -1.0 : 1.0;
	vec2 rest = h.o - vec2(0.0, 12.0);
	if (b.warn) {
		float q = b.u * b.u;
		vec4 s = la_putr(h, rest + floor(vec2(side * 26.0, -190.0) * (1.0 - q) / PX) * PX, LA_UP, M_ROCK_B, R_ROCK, 0, false);
		if (s.a > 0.0) {
			return s;
		}
		vec4 sh = la_shadow(h, h.o, h.rad * (0.3 + 0.55 * b.u));
		if (sh.a > 0.0) {
			return sh;
		}
		return e4_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, false, 0.0);
	}
	if (b.live) {
		vec4 s = la_putr(h, rest + vec2(0.0, 6.0), LA_UP, M_ROCK_B, R_ROCK, b.f < 1.0 ? 2 : 0, false);
		if (s.a > 0.0) {
			return s;
		}
	}
	float q = clamp(b.sq / 0.5, 0.0, 1.0);
	if (b.sq < 0.5) {
		vec4 d = la_ring(h, h.o, 5.0, h.seed, h.rad * (0.4 + 0.8 * q), floor(sin(q * PI) * 12.0) * PX, M_ROCK_M, R_ROCK, 0);
		if (d.a > 0.0) {
			return d;
		}
	}
	vec4 pf = la_puffs(h, h.o, 4.0, h.seed + 0.3, h.rad * 0.3, h.rad * 0.9, b.sq - 0.08, 0.5, R_DUST);
	if (pf.a > 0.0) {
		return pf;
	}
	vec4 cr = la_crater(h, h.o, b.aft);
	if (cr.a > 0.0) {
		return cr;
	}
	return la_base(h, P, b, false);
}

// --- Dragonite ---

// Trovão (círculos em sequência): a NUVEM de tempestade se junta em cima do círculo e pisca por dentro; um fio
// pontilhado mostra por onde o raio desce; no golpe o RAIO grande cai da nuvem (clarão, duas formas alternadas), estrela
// e faíscas no chão; no eco a nuvem desmancha e fica a marca.
vec4 la_thunder(Hz h, EPal P, BC b) {
	if (h.rel.y < -h.rad - 6.0 || !b.warn) {
		float cd = b.warn ? 0.25 + 0.75 * b.u : (b.aft >= 0.0 ? 1.0 - b.aft / 0.45 : 1.0);
		bool flick = (b.warn && b.u > 0.8 && mod(b.fr, 2.0) < 1.0) || (b.live && b.f < 1.0);
		vec4 c = la_putr(h, h.o - vec2(0.0, 158.0), LA_UP, M_CLOUD, R_STORM, flick ? 2 : 0, false);
		if (c.a > 0.0 && bayer4(h.cell) < cd) {
			return c;
		}
	}
	if (b.warn) {
		if (b.u > 0.45 && h.rel.y < -4.0 && h.rel.y > -134.0 && abs(h.rel.x) < 14.0) {
			if (zig(vec2(-h.rel.y, h.rel.x), 7.0, 22.0, h.seed + 2.0, 134.0) < 1.0 && mod(floor(h.rel.y / PX) + b.fr, 4.0) < 2.0) {
				return vec4(b.u > 0.75 ? vec3(1.0) : LA_ZAP, 1.0);
			}
		}
		return e4_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, false, 0.0);
	}
	if (b.live) {
		vec4 bo = la_putr(h, h.o - vec2(0.0, 64.0), LA_UP, M_BOLT0 + int(mod(b.f, 2.0)), R_ZAP, b.f < 1.0 ? 2 : 0, false);
		if (bo.a > 0.0) {
			return bo;
		}
	}
	vec4 pw = la_pow(h, h.o, b.sq, R_ZAP);
	if (pw.a > 0.0) {
		return pw;
	}
	float q = clamp(b.sq / 0.4, 0.0, 1.0);
	if (b.sq < 0.4) {
		vec4 sp = la_ring(h, h.o, 6.0, h.seed, h.rad * (0.5 + 0.6 * q), 0.0, M_SPARK, R_ZAP, mod(b.fr, 2.0) < 1.0 ? 0 : 2);
		if (sp.a > 0.0) {
			return sp;
		}
	}
	if (b.aft >= 0.0 && b.r < h.rad * 0.6 && bayer4(h.cell) > b.aft / 0.45 && cracks(h.rel, 16.0, h.seed) < 1.3) {
		return vec4(LA_O, 0.9);
	}
	if (la_shock(h, b, 400.0, h.rad * 1.15)) {
		return vec4(LA_ZAP, 1.0);
	}
	return la_base(h, P, b, false);
}

// Meteoro do Dragão (chuva de círculos escalonada): o METEORO, rocha roxa envolta em fogo com a cauda em línguas, desce
// em diagonal com o rastro pontilhado de 3 pixels e a sombra crescendo no chão; no golpe explode num clarão, chamas sobem
// em roda, pedras saltam e o anel de fogo abre; no eco, cratera, brasa e fumaça.
vec4 la_meteor(Hz h, EPal P, BC b) {
	float side = h21(vec2(h.seed, 3.0)) < 0.5 ? -1.0 : 1.0;
	vec2 from = vec2(side * 54.0, -196.0);
	vec2 dir = normalize(-from);
	if (b.warn) {
		float q = b.u * b.u;
		vec2 head = h.o + floor(from * (1.0 - q) / PX) * PX;
		vec2 c = head - dir * 30.0;
		vec4 s = la_putr(h, c, dir, M_METEOR0 + int(mod(b.fr, 2.0)), R_METEOR, 0, false);
		if (s.a > 0.0) {
			return s;
		}
		vec2 rel = h.cw - c;
		float t = dot(rel, dir);
		float n = dot(rel, vec2(-dir.y, dir.x));
		if (t < -58.0 && t > -150.0 && abs(n) < 3.0 * PX * 0.5 + 1.0 && mod(floor(t / PX) + b.fr * 2.0, 4.0) < 2.0
				&& mod(floor(n / PX) + floor(t / PX), 2.0) < 1.0) {
			return vec4(t > -100.0 ? LA_RAMP[R_METEOR * 5 + 4] : LA_F, 1.0);
		}
		vec4 sh = la_shadow(h, h.o, h.rad * (0.25 + 0.6 * b.u));
		if (sh.a > 0.0) {
			return sh;
		}
		return e4_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, false, 0.0);
	}
	vec4 pw = la_pow(h, h.o, b.sq, R_FIRE);
	if (pw.a > 0.0) {
		return pw;
	}
	float q = clamp(b.sq / 0.55, 0.0, 1.0);
	if (b.sq < 0.55 && bayer4(h.cell) >= q * q) {
		vec4 f = la_ring(h, h.o, 6.0, h.seed, h.rad * (0.35 + 0.45 * q), floor(q * 9.0) * PX, M_FLAME0 + int(mod(b.fr, 2.0)), R_FIRE, 0);
		if (f.a > 0.0) {
			return f;
		}
	}
	if (b.sq < 0.5) {
		float q2 = b.sq / 0.5;
		vec4 d = la_ring(h, h.o, 5.0, h.seed + 0.6, h.rad * (0.5 + 0.8 * q2), floor(sin(q2 * PI) * 13.0) * PX, M_ROCK_S, R_METEOR, 0);
		if (d.a > 0.0) {
			return d;
		}
	}
	vec4 pf = la_puffs(h, h.o, 4.0, h.seed + 0.3, h.rad * 0.3, h.rad * 0.8, b.sq - 0.2, 0.45, R_DUST);
	if (pf.a > 0.0) {
		return pf;
	}
	vec4 cr = la_crater(h, h.o, b.aft);
	if (cr.a > 0.0) {
		return cr;
	}
	if (la_shock(h, b, 380.0, h.rad * 1.2)) {
		return vec4(LA_F, 1.0);
	}
	return la_base(h, P, b, false);
}

// Velocidade Extrema (corda de borda a borda; o corpo está sumido): no aviso, divisas correndo no rumo da travessia e o
// DRAGONITE em fantasma na entrada; no golpe ele cruza a faixa em 3 quadros, deitado, com imagens residuais atrás,
// linhas de velocidade e a sombra no chão (voa); no eco, poeira ao longo da linha.
vec4 la_speed(Hz h, EPal P, BC b) {
	float hw = h.rad * 0.5;
	float x = h.lp.x;
	float y = h.lp.y;
	if (x < -44.0 || x > h.len + 44.0) {
		return vec4(0.0);
	}
	vec2 up = vec2(0.0, 14.0);
	if (b.warn) {
		bool hot = b.u > 0.72 && mod(b.fr, 2.0) < 1.0;
		vec4 g = la_put(h, la_w(h, vec2(34.0, 0.0)) - up, h.ax, M_SPEEDER, R_NITE, hot ? 2 : 1);
		if (g.a > 0.0) {
			return g;
		}
		if (abs(y) < hw - 6.0 && x > 70.0 && x < h.len && fract((x + abs(y) - b.fr * 18.0) / 54.0) < 0.06) {
			return vec4(hot ? LA_K : LA_F, 1.0);
		}
		return e4_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, false, 0.0);
	}
	if (b.live) {
		float nf = max(floor(h.act * E4_FPS + 0.5), 1.0);
		float xs = mix(50.0, h.len - 50.0, clamp((b.f + 0.5) / nf, 0.0, 1.0));
		vec4 g = la_put(h, la_w(h, vec2(xs, 0.0)) - up, h.ax, M_SPEEDER, R_NITE, b.f < 1.0 ? 2 : 0);
		if (g.a > 0.0) {
			return g;
		}
		float kk = floor((xs - x) / 78.0 + 0.5);
		if (kk >= 1.0 && kk <= 4.0 && xs - kk * 78.0 > 10.0) {
			vec4 t = la_put(h, la_w(h, vec2(xs - kk * 78.0, 0.0)) - up, h.ax, M_SPEEDER, R_NITE, kk < 2.5 ? 4 : 1);
			if (t.a > 0.0) {
				return t;
			}
		}
		vec4 s = la_shadow(h, la_w(h, vec2(xs, 0.0)) + vec2(0.0, 22.0), 28.0);
		if (s.a > 0.0) {
			return s;
		}
		if (x < xs - 20.0 && x > 0.0 && abs(y) < hw - 2.0 && mod(floor(y / PX), 4.0) == 0.0
				&& fract((x - b.fr * 30.0) / 52.0 + h21(vec2(floor(y / PX), 2.0))) < 0.6) {
			return vec4(LA_S, 1.0);
		}
		return e4_rim(P, b.sd, h.cell, 1.0);
	}
	float q = b.aft / 0.45;
	if (x > 0.0 && x < h.len && abs(y) < hw - 2.0 && mod(floor(y / PX), 8.0) == 0.0 && bayer4(h.cell) > q + 0.3
			&& fract(x / 52.0 + h21(vec2(floor(y / PX), 2.0))) < 0.5) {
		return vec4(LA_S, 1.0);
	}
	float kk = floor(x / 96.0 + 0.5);
	if (kk >= 1.0 && kk * 96.0 < h.len) {
		return la_putr(h, la_w(h, vec2(kk * 96.0, 0.0)) - vec2(0.0, floor(q * 6.0) * PX), LA_UP, M_PUFF0 + (q < 0.3 ? 0 : (q < 0.62 ? 1 : 2)), R_DUST, 0, false);
	}
	return vec4(0.0);
}

vec4 e4_lance(Hz h, int n) {
	float r = length(h.lp);
	// Saídas cedo (os quads são grandes): o anel só tem desenho na coroa do raio atual; o que cai do alto só na coluna
	// em cima do círculo.
	if (h.kind == K_RING && h.tm >= h.tele && abs(r - h.len) > h.thick * 0.5 + 26.0) {
		return vec4(0.0);
	}
	if (h.kind == K_CIRCLE && (n == L_THUNDER || n == L_ROCK || n == L_METEOR || n == L_TWISTER)
			&& r > h.rad + 30.0 && (h.rel.y > 0.0 || abs(h.rel.x) > 96.0)) {
		return vec4(0.0);
	}
	BC b = e4_bc(h, r);
	if (n <= L_TRIPLE) {
		return la_beam(h, la_pal(true), b, n);
	}
	EPal P = la_pal(false);
	if (n == L_RAGE) {
		return la_rage(h, P, b);
	}
	if (n == L_TWISTER) {
		return la_twister(h, P, b);
	}
	if (n == L_BITE) {
		return la_bite(h, P, b);
	}
	if (n == L_HURRICANE) {
		return la_hurricane(h, P, b);
	}
	if (n == L_TWAVE) {
		return la_twave(h, P, b);
	}
	if (n == L_TAIL) {
		return la_tail(h, P, b);
	}
	if (n == L_AQUA) {
		return la_aqua(h, P, b);
	}
	if (n == L_SPLASH) {
		return la_splash(h, P, b);
	}
	if (n == L_CLAW) {
		return la_claw(h, la_pal(true), b);
	}
	if (n == L_DIVE) {
		return la_dive(h, P, b);
	}
	if (n == L_ANCIENT) {
		return la_ancient(h, P, b);
	}
	if (n == L_ROCK) {
		return la_rock(h, P, b);
	}
	if (n == L_THUNDER) {
		return la_thunder(h, P, b);
	}
	if (n == L_METEOR) {
		return la_meteor(h, la_pal(true), b);
	}
	if (n == L_SPEED) {
		return la_speed(h, la_pal(true), b);
	}
	return sk_basic(h);
}
