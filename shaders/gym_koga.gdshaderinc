// Skins dos golpes do Koga (plano 2026-12-14-lideres-padrao-elite, fatia K1v), no método que o dono aprovou no Brock.
// Incluído por shaders/gym_hazard_koga.gdshader depois de elite_common, elite_bruno, gym_brock e elite_agatha: servem
// aqui sem cópia as peças sem atlas do Bruno (divisas, saída do anel, referencial), o gb_snap do Brock e os desenhos de
// veneno da Agatha (a poça `ag_puddle`, a sombra `ag_shadow`, os riscos `ag_speed`; a bola de lodo, o respingo, a gota,
// as bolhas e a fumaça são células do atlas dela). A ordem KG_* é a de GymMon.E4_SKINS[GymMon.KOGA]
// (n = skin − SK_E4_0 − 8 × E4_PER_STAGE).
//
// Cada golpe é um DESENHO reconhecível em três tempos (aviso com o que vem, golpe, eco), na grade de arte (PX = 2), a 12
// quadros por segundo, sem área cheia:
//   Koffing  — Lodo: a bola de lodo roxo sai da boca em arco, estoura em respingo verde e deixa a poça que borbulha;
//              Poluição: a nuvem de gás AMARELO (o gás dele) de borda em gomos com a CAVEIRA; Explosão de Gás: bolas de
//              gás em chamas que saem em roda.
//   Venomoth — Raio Psíquico: aros rosa e ciano que correm pelo feixe a partir dos olhos; Pó Venenoso: escamas das asas
//              que caem girando e levantam o pó lilás; Vento Prateado: meias-luas de prata que correm pelo cone, com
//              brilhos e divisas do empurrão.
//   Muk      — Onda de Lodo: a faixa de lodo de crista em gomos que abre do corpo; Pancada: a sombra que cresce, os
//              pingos e os riscos da queda, e a coroa de lodo no impacto; Armadura Ácida: a película verde que escorre em
//              volta dele com o brilho que passa, e o estouro de gotas de ácido.
//   Weezing  — Tóxico: estrepes ninja (makibishi) de ponta envenenada que caem e ficam; Golpe de Fumaça: a bomba de
//              fumaça de onde ele sai, o clarão e a caveira; Explosão: ele PISCA cada vez mais rápido e estoura em bola de
//              fogo; Arte Ninja: os estrepes com o SELO, a shuriken grande saindo da fumaça e o anel de shurikens.
// O dojo tem o tatame verde-oliva, o gás roxo liso e sem contorno e as poças roxas da arena: aqui todo desenho tem
// contorno quase preto, o aviso é VERDE-LIMÃO (rosa no psíquico, prata no vento, laranja no fogo, vermelho na Arte
// Ninja), o gás do Koffing é amarelo e a poça que fere é verde.
// O atlas (assets/vfx/gym_koga_motifs.png, tools/make_gym_koga_motifs.py) repete as células da Agatha e acrescenta as KS_*.
// Nenhum desenho usa a tinta do perigo: o golpe repetido pelo clone de fumaça sai idêntico ao do verdadeiro.

const int KG_SLUDGE = 0;
const int KG_POOL = 1;
const int KG_SMOG = 2;
const int KG_GAS = 3;
const int KG_PSY = 4;
const int KG_POWDER = 5;
const int KG_WIND = 6;
const int KG_WAVE = 7;
const int KG_SLAM = 8;
const int KG_ARMOR = 9;
const int KG_ABURST = 10;
const int KG_MINE = 11;
const int KG_STRIKE = 12;
const int KG_FUSE = 13;
const int KG_BOOM = 14;
const int KG_NMINE = 15;
const int KG_NSTRIKE = 16;
const int KG_NNOVA = 17;

const int KS_SKULL = 42;
const int KS_FLAME_A = 43;
const int KS_FLAME_B = 44;
const int KS_SCALE_A = 45;
const int KS_SCALE_B = 46;
const int KS_CRESC = 47;
const int KS_SPARK = 48;
const int KS_SPARK_S = 49;
const int KS_CALTROP = 50;
const int KS_SHUR_A = 51;
const int KS_SHUR_B = 52;
const int KS_SHUR_L = 53;
const int KS_SEAL = 54;
const int KS_SEAL_L = 55;
const int KS_STAR = 56;
const int KS_BLAST0 = 57;
const int KS_BLAST1 = 58;

// Rampas: sombra, meio, luz (índices 2..4 do atlas), acento A (6) e acento B (7).
const int KP_SLUDGE = 0;
const int KP_VENOM = 1;
const int KP_GAS = 2;
const int KP_FIRE = 3;
const int KP_PSY = 4;
const int KP_POWDER = 5;
const int KP_SILVER = 6;
const int KP_BONE = 7;
const int KP_STEEL = 8;
const int KP_SEAL = 9;
const int KP_SMOKE = 10;
const vec3 KG_RAMP[55] = vec3[55](
	vec3(0.32, 0.10, 0.46), vec3(0.62, 0.25, 0.82), vec3(0.87, 0.58, 0.99), vec3(0.72, 1.0, 0.35), vec3(0.95, 1.0, 0.75), // lodo roxo
	vec3(0.14, 0.42, 0.10), vec3(0.48, 0.92, 0.28), vec3(0.84, 1.0, 0.64), vec3(0.62, 0.25, 0.82), vec3(1.0, 1.0, 1.0), // veneno verde
	vec3(0.60, 0.44, 0.06), vec3(0.95, 0.80, 0.20), vec3(1.0, 0.95, 0.58), vec3(0.50, 0.20, 0.62), vec3(1.0, 1.0, 1.0), // gás do Koffing
	vec3(0.78, 0.22, 0.06), vec3(1.0, 0.56, 0.10), vec3(1.0, 0.86, 0.36), vec3(1.0, 1.0, 0.86), vec3(0.42, 0.10, 0.05), // fogo
	vec3(0.72, 0.16, 0.58), vec3(1.0, 0.42, 0.80), vec3(1.0, 0.78, 0.94), vec3(0.36, 0.94, 1.0), vec3(1.0, 1.0, 1.0), // psíquico
	vec3(0.42, 0.22, 0.64), vec3(0.74, 0.50, 0.94), vec3(0.93, 0.82, 1.0), vec3(0.72, 1.0, 0.35), vec3(1.0, 1.0, 1.0), // pó da Venomoth
	vec3(0.46, 0.52, 0.68), vec3(0.78, 0.84, 0.95), vec3(1.0, 1.0, 1.0), vec3(0.60, 0.90, 1.0), vec3(0.86, 0.74, 1.0), // prata
	vec3(0.62, 0.60, 0.74), vec3(0.93, 0.93, 0.98), vec3(1.0, 1.0, 1.0), vec3(0.72, 1.0, 0.35), vec3(0.32, 0.10, 0.46), // caveira
	vec3(0.25, 0.29, 0.42), vec3(0.52, 0.58, 0.73), vec3(0.85, 0.90, 1.0), vec3(0.72, 1.0, 0.35), vec3(0.95, 0.24, 0.30), // aço ninja
	vec3(0.58, 0.07, 0.12), vec3(0.92, 0.17, 0.20), vec3(1.0, 0.52, 0.44), vec3(1.0, 0.93, 0.74), vec3(0.07, 0.03, 0.11), // selo
	vec3(0.30, 0.28, 0.40), vec3(0.54, 0.52, 0.66), vec3(0.80, 0.78, 0.90), vec3(1.0, 1.0, 1.0), vec3(0.62, 0.25, 0.82)); // fumaça

const vec3 KG_INK = vec3(0.07, 0.03, 0.11);

// Paleta do aviso: 0 veneno (verde-limão), 1 psíquico (rosa), 2 vento (prata), 3 fogo (laranja), 4 Arte Ninja (vermelho).
EPal kg_pal(int ty) {
	EPal P;
	P.o = KG_INK;
	P.d = vec3(0.22, 0.09, 0.34);
	P.m = vec3(0.50, 0.78, 0.28);
	P.c = vec3(0.76, 1.0, 0.26);
	P.w = vec3(0.97, 1.0, 0.82);
	P.a1 = vec3(0.62, 0.25, 0.82);
	P.a2 = vec3(1.0, 0.56, 0.10);
	if (ty == 1) {
		P.m = vec3(0.80, 0.42, 0.72);
		P.c = vec3(1.0, 0.45, 0.84);
		P.w = vec3(0.86, 1.0, 1.0);
	} else if (ty == 2) {
		P.d = vec3(0.20, 0.22, 0.36);
		P.m = vec3(0.62, 0.68, 0.84);
		P.c = vec3(0.88, 0.94, 1.0);
		P.w = vec3(1.0);
	} else if (ty == 3) {
		P.d = vec3(0.36, 0.10, 0.06);
		P.m = vec3(0.86, 0.46, 0.14);
		P.c = vec3(1.0, 0.64, 0.14);
		P.w = vec3(1.0, 1.0, 0.86);
	} else if (ty == 4) {
		P.d = vec3(0.34, 0.06, 0.10);
		P.m = vec3(0.80, 0.30, 0.30);
		P.c = vec3(1.0, 0.36, 0.34);
		P.w = vec3(1.0, 0.95, 0.86);
	}
	return P;
}

// Cor do índice `ix` na rampa `rp`. Modo 0 cheio; 1 fantasma (o aviso: contorno inteiro e miolo em xadrez, com o chão
// aparecendo); 2 clarão.
vec4 kg_ink(Hz h, int ix, int rp, int mode) {
	if (ix == 0) {
		return vec4(0.0);
	}
	if (ix == 1) {
		return vec4(KG_INK, 1.0);
	}
	if (mode == 1) {
		return bayer2(h.cell) < 0.5 ? vec4(KG_RAMP[rp * 5 + 1], 1.0) : vec4(0.0);
	}
	if (mode == 2) {
		return vec4(ix == 2 ? KG_RAMP[rp * 5 + 2] : vec3(1.0), 1.0);
	}
	if (ix <= 4) {
		return vec4(KG_RAMP[rp * 5 + ix - 2], 1.0);
	}
	return vec4(ix == 5 ? vec3(1.0) : KG_RAMP[rp * 5 + ix - 3], 1.0);
}

// Motivo `id` (célula exata do atlas) em `c`, apontado para `dir`.
vec4 kg_put(Hz h, vec2 c, vec2 dir, int id, int rp, int mode) {
	return kg_ink(h, e4_spr_raw(h, c, dir, id, false), rp, mode);
}

// O motivo mais perto do pixel entre `n` iguais numa elipse (rx, ry) em volta de `c`, a partir do ângulo `a0`. `aim`: 0
// em pé, 1 apontado para fora, −1 para dentro.
vec4 kg_around(Hz h, vec2 c, float n, float a0, float rx, float ry, int id, int rp, int mode, int aim) {
	vec2 d = h.cw - c;
	float sec = TAU / n;
	float an = a0 + floor((ang(vec2(d.x, d.y * rx / max(ry, 1.0))) - a0) / sec + 0.5) * sec;
	vec2 dir = vec2(cos(an), sin(an));
	return kg_put(h, gb_snap(c + dir * vec2(rx, ry)), aim == 0 ? BR_E : dir * float(aim), id, rp, mode);
}

vec4 kg_warn(Hz h, EPal P, BC b, bool locked) {
	return e4_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, locked, 0.0);
}

// Contorno da área que fere: no aviso com a frente do tempo; no golpe o tracejado; no eco, nada.
vec4 kg_base(Hz h, EPal P, BC b, bool locked) {
	if (b.warn) {
		return kg_warn(h, P, b, locked);
	}
	if (!b.live) {
		return vec4(0.0);
	}
	return e4_rim(P, b.sd, h.cell, 1.0);
}

bool kg_locked(Hz h) {
	return h.lock_t > 0.0 && h.tm >= h.tele - h.lock_t;
}

bool kg_hot(BC b) {
	return b.u > 0.72 && mod(b.fr, 2.0) < 1.0;
}

// Distância angular (rad, com sinal) de `a` até o raio mais perto entre `n` iguais.
float kg_spoke(float a, float n) {
	float sec = TAU / n;
	float ak = floor(a / sec + 0.5) * sec;
	return atan(sin(a - ak), cos(a - ak));
}

// Borda em gomos de uma nuvem de raio `R` (os gomos nunca passam do círculo que fere): distância com sinal até ela.
float kg_lumps(float r, float wa, float R, float ph) {
	float nb = max(6.0, floor(TAU * R / 22.0));
	return r - (R - 7.0 + 7.0 * abs(sin(wa * nb * 0.5 + ph)));
}

// --- Koffing ---

// Lodo (círculos no jogador; o quad vai do corpo ao alvo: `ax` aponta de quem lança para o círculo, `len` é a distância
// e `thick` a altura da boca; quem lança pode ser o clone de fumaça): no aviso, bolhas na BOCA, e a bola de lodo roxo sai
// dela e voa em arco até a sombra que cresce no alvo, pingando; no golpe estoura num clarão, abre o respingo verde e as
// gotas voam; no eco o respingo desmancha em fumaça (a poça que fica é a KG_POOL).
vec4 kg_sludge(Hz h, EPal P, BC b) {
	vec2 mouth = h.o - h.ax * h.len - vec2(0.0, h.thick);
	vec2 land = h.o - vec2(0.0, 10.0);
	if (b.warn) {
		if (b.u < 0.28) {
			vec4 bb = kg_put(h, gb_snap(mouth), BR_E, G_BUB0 + int(min(2.0, floor(b.u / 0.094))), KP_SLUDGE, 0);
			if (bb.a > 0.0) {
				return bb;
			}
		} else {
			for (int k = 0; k < 3; k++) {
				float q = clamp((b.u - 0.28) / 0.72 - 0.09 * float(k), 0.0, 1.0);
				vec2 at = gb_snap(mix(mouth, land, q) - vec2(0.0, sin(q * PI) * 56.0));
				vec4 g = kg_put(h, at, BR_E, k == 0 ? G_SLUDGE : G_DROP, KP_SLUDGE, k == 0 && kg_hot(b) ? 2 : 0);
				if (g.a > 0.0 && q > 0.0) {
					return g;
				}
			}
		}
		vec4 sh = ag_shadow(h, h.o, h.rad * (0.3 + 0.5 * b.u), false);
		if (sh.a > 0.0) {
			return sh;
		}
		return kg_warn(h, P, b, false);
	}
	if (b.f < 1.0) {
		vec4 s = kg_put(h, gb_snap(land), BR_E, G_SLUDGE, KP_SLUDGE, 2);
		if (s.a > 0.0) {
			return s;
		}
	}
	float age = b.sq;
	if (age < 0.5) {
		float q = age / 0.5;
		float rr = h.rad * (0.5 + 0.7 * q);
		vec4 d = kg_around(h, h.o - vec2(0.0, floor(sin(q * PI) * 10.0) * PX), 7.0, h.seed, rr, rr, G_DROP, KP_VENOM, 0, 0);
		if (d.a > 0.0) {
			return d;
		}
	}
	if (b.aft > 0.1) {
		vec4 pf = kg_around(h, h.o - vec2(0.0, b.aft * 40.0), 4.0, h.seed + 0.6, h.rad * 0.5, h.rad * 0.4, G_PUFF0 + (b.aft < 0.28 ? 1 : 2), KP_SLUDGE, 0, 0);
		if (pf.a > 0.0) {
			return pf;
		}
	}
	if (b.aft < 0.0 || bayer4(h.cell) > b.aft / 0.45) {
		vec4 sp = kg_put(h, gb_snap(h.o), BR_E, G_SPLAT0 + (age < 0.17 ? 0 : 1), age < 0.17 ? KP_SLUDGE : KP_VENOM, 0);
		if (sp.a > 0.0) {
			return sp;
		}
	}
	return kg_base(h, P, b, false);
}

// Poluição (zonas que andam devagar): a NUVEM DE GÁS amarelo do Koffing, de borda em gomos com contorno (a medida do
// círculo que fere), a CAVEIRA com os ossos cruzados no meio, tufos que giram por dentro e grãos que sobem. No aviso a
// caveira aparece em fantasma e três tufos fecham sobre ela; no fim a nuvem desmancha em pontilhado e os tufos sobem.
// O gás da arena é roxo, liso e sem contorno.
vec4 kg_smog(Hz h, EPal P, BC b) {
	float R = h.rad;
	float wa = ang(h.rel);
	vec2 c = gb_snap(h.o);
	if (b.warn) {
		vec4 sk = kg_put(h, c, BR_E, KS_SKULL, KP_BONE, kg_hot(b) ? 2 : 1);
		if (sk.a > 0.0) {
			return sk;
		}
		float rr = R * (1.1 - 0.6 * floor(b.u * 6.0) / 6.0);
		vec4 pf = kg_around(h, h.o, 3.0, b.fr * 0.2, rr, rr * 0.8, b.u < 0.5 ? G_PUFF0 : (G_PUFF0 + 1), KP_GAS, 0, 0);
		if (pf.a > 0.0 && b.r < R - 6.0) {
			return pf;
		}
		return kg_warn(h, P, b, false);
	}
	if (b.aft >= 0.0) {
		vec4 pf = kg_around(h, h.o - vec2(0.0, b.aft * 36.0), 5.0, h.seed, R * 0.6, R * 0.5, G_PUFF0 + (b.aft < 0.2 ? 1 : 2), KP_GAS, 0, 0);
		return pf.a > 0.0 && bayer4(h.cell) > b.aft / 0.45 ? pf : vec4(0.0);
	}
	if (b.r > R + PX) {
		return vec4(0.0);
	}
	float rem = (h.act - b.sq) / 0.5;
	float born = b.sq / 0.2;
	if ((rem < 1.0 && bayer4(h.cell) > rem) || (born < 1.0 && bayer4(h.cell) > born)) {
		return vec4(0.0);
	}
	vec4 sk = kg_put(h, c - vec2(0.0, mod(floor(b.fr / 4.0), 2.0) * PX), BR_E, KS_SKULL, KP_BONE, b.f < 1.0 ? 2 : 0);
	if (sk.a > 0.0) {
		return sk;
	}
	float sd = kg_lumps(b.r, wa, R, h.seed + floor(b.fr / 4.0) * 0.4);
	if (sd >= 0.0 && sd < PX) {
		return vec4(KG_INK, 1.0);
	}
	if (sd > 0.0) {
		return vec4(0.0);
	}
	bool top = h.rel.y < -R * 0.15;
	if (sd >= -PX) {
		return vec4(KG_RAMP[KP_GAS * 5 + (top ? 2 : 1)], 1.0);
	}
	if (sd >= -PX * 2.0) {
		return top ? vec4(KG_RAMP[KP_GAS * 5 + 1], 1.0) : (fract(wa * R / 10.0) < 0.6 ? vec4(KG_RAMP[KP_GAS * 5], 1.0) : vec4(0.0));
	}
	// tufos que giram devagar em volta da caveira
	vec4 pf = kg_around(h, h.o, 4.0, h.seed + floor(b.fr / 3.0) * 0.2, R * 0.62, R * 0.52, G_PUFF0, KP_GAS, 0, 0);
	if (pf.a > 0.0) {
		return pf;
	}
	// grãos de gás que sobem
	vec2 g = floor(h.rel / PX) + vec2(0.0, floor(b.fr / 2.0));
	if (mod(g.x, 5.0) == 0.0 && mod(g.y + floor(h21(vec2(g.x, 2.0)) * 9.0), 9.0) < 1.0) {
		return vec4(KG_RAMP[KP_GAS * 5 + 2], 1.0);
	}
	return bayer4(h.cell) < 0.06 ? vec4(KG_RAMP[KP_GAS * 5 + 1], 0.9) : vec4(0.0);
}

// Explosão de Gás (ondas de bolas em roda): cada bola é o GÁS EM CHAMAS, a cabeça de fogo com as línguas para trás (dois
// quadros) e a esteira de fumaça amarela. No aviso, as bolas-fantasma apontam em roda no corpo com o rumo pontilhado (uma
// estrela de chamas em volta do Koffing); no fim, um tufo.
vec4 kg_gas(Hz h, EPal P, BC b) {
	vec2 c = gb_snap(h.o);
	if (b.aft >= 0.0) {
		return kg_put(h, c - vec2(0.0, floor(b.aft * 12.0) * PX), BR_E, G_PUFF0 + (b.aft < 0.12 ? 0 : (b.aft < 0.28 ? 1 : 2)), KP_GAS, 0);
	}
	int id = mod(b.fr, 2.0) < 1.0 ? KS_FLAME_A : KS_FLAME_B;
	if (b.warn) {
		vec4 g = kg_put(h, gb_snap(h.o + h.ax * (10.0 + 10.0 * floor(b.u * 3.0))), h.ax, id, KP_FIRE, kg_hot(b) ? 2 : 1);
		if (g.a > 0.0) {
			return g;
		}
		if (h.lp.x > 44.0 && h.lp.x < 44.0 + 36.0 * b.u && abs(h.lp.y) < PX && fract((h.lp.x - b.tq * 40.0) / 10.0) < 0.5) {
			return vec4(kg_hot(b) ? P.w : P.c, 1.0);
		}
		return vec4(0.0);
	}
	vec4 s = kg_put(h, c, h.ax, id, KP_FIRE, b.f < 1.0 ? 2 : 0);
	if (s.a > 0.0) {
		return s;
	}
	// esteira de fumaça: três bolinhas que encolhem
	for (int k = 1; k <= 3; k++) {
		vec2 at = h.o - h.ax * (12.0 + 11.0 * float(k)) + h.ay * (mod(b.fr + float(k), 2.0) < 1.0 ? 3.0 : -3.0);
		float rr = 9.0 - 2.0 * float(k);
		float d = length(h.cw - at);
		if (d < rr) {
			return d > rr - PX ? vec4(KG_INK, 0.9) : (bayer4(h.cell) < 0.8 - 0.18 * float(k) ? vec4(KG_RAMP[KP_GAS * 5 + (k == 1 ? 2 : 1)], 1.0) : vec4(0.0));
		}
	}
	return vec4(0.0);
}

// --- Venomoth ---

// Aro do Raio Psíquico no referencial da linha: elipse em pé (meio-eixos rx, ry) no ponto `cx` do eixo. 0 nada, 1
// contorno, 2 o aro.
int kg_hoop(vec2 lp, float cx, float rx, float ry) {
	float e = (lp.x - cx) * (lp.x - cx) / (rx * rx) + lp.y * lp.y / (ry * ry);
	if (e > 1.45 || e < 0.42) {
		return 0;
	}
	return e > 1.0 ? 1 : 2;
}

// Raio Psíquico (linha que mira e trava; o GymMon manda a altura dos olhos em `h.thick`; pode sair do clone): no aviso,
// dois aros que pulsam nos OLHOS da Venomoth, aros-fantasma que andam devagar pela faixa, o fio-guia e os colchetes; no
// golpe o feixe enche a faixa em 2 quadros: AROS rosa e ciano alternados que correm para fora, o fio branco no meio e a
// borda tracejada na largura que fere, com a estrela na ponta; depois os aros somem em pontilhado.
vec4 kg_psy(Hz h, EPal P, BC b) {
	vec2 lp = h.lp;
	vec2 o = vec2(floor(lp.x / PX + 0.5), floor(lp.y / PX + 0.5));
	float hw = h.rad * 0.5;
	float len = h.len;
	bool locked = kg_locked(h);
	vec2 src = gb_snap(h.o - vec2(0.0, max(h.thick - 14.0, 0.0)));
	float sr = length(h.cw - src);
	float ry = hw - 3.0;
	if (b.warn) {
		bool hot = (locked || b.u > 0.72) && mod(b.fr, 2.0) < 1.0;
		// aros que pulsam nos olhos: dois, um dentro do outro, fechando
		if (sr < 30.0) {
			for (int k = 0; k < 2; k++) {
				float rr = 6.0 + 18.0 * (1.0 - fract(b.tq * 2.0 + float(k) * 0.5));
				if (abs(sr - rr) < PX) {
					return vec4(hot ? vec3(1.0) : KG_RAMP[KP_PSY * 5 + (k == 0 ? 1 : 3)], 1.0);
				}
				if (sr >= rr + PX && sr < rr + PX * 2.0) {
					return vec4(KG_INK, 1.0);
				}
			}
		}
		float front = len * min(1.0, b.u * 1.2);
		if (lp.x > 30.0 && lp.x < front - 8.0) {
			float kk = floor((lp.x - b.fr * 2.0) / 52.0 + 0.5);
			if (kg_hoop(lp, kk * 52.0 + b.fr * 2.0, 5.0, ry) == 2 && bayer2(h.cell) < 0.5) {
				return vec4(hot ? P.w : P.c, 1.0);
			}
			if (o.y == 0.0 && mod(o.x - b.fr * 3.0, 12.0) < 6.0) {
				return vec4(hot ? P.w : P.c, 1.0);
			}
		}
		if (h.lock_t > 0.0 && warn_brackets(lp, hw, h.len, b.tq, h.tele, h.lock_t)) {
			return vec4(P.d, 1.0);
		}
		return kg_warn(h, P, b, locked);
	}
	float hx = len * (b.live ? min(1.0, (b.f + 1.0) / 2.0) : 1.0);
	float ay = abs(o.y);
	float wy = floor(hw / PX);
	if (b.live) {
		if (sr < 14.0) {
			return sr < 8.0 ? vec4(1.0) : (sr < 12.0 ? vec4(KG_RAMP[KP_PSY * 5 + 1], 1.0) : vec4(KG_INK, 1.0));
		}
		vec2 q = abs(art_off(h.cw, gb_snap(br_w(h, vec2(hx, 0.0)))));
		if ((q.x == 0.0 && q.y <= 9.0) || (q.y == 0.0 && q.x <= 9.0) || (q.x == q.y && q.x <= 5.0)) {
			return vec4(1.0);
		}
	}
	if (lp.x > 6.0 && lp.x < hx && ay <= wy) {
		float flow = b.live ? b.fr * 10.0 : 0.0;
		float kk = floor((lp.x - flow) / 30.0 + 0.5);
		int hp = kg_hoop(lp, kk * 30.0 + flow, 7.0, ry);
		bool cyan = mod(kk, 2.0) < 1.0;
		if (b.live) {
			if (b.f < 1.0) {
				return bayer2(h.cell) < 0.5 || ay < 2.0 ? vec4(1.0) : vec4(0.0); // clarão em xadrez: o chão aparece
			}
			if (hp == 2) {
				return vec4(KG_RAMP[KP_PSY * 5 + (cyan ? 3 : (ay > wy * 0.6 ? 1 : 2))], 1.0);
			}
			if (hp == 1) {
				return vec4(KG_INK, 1.0);
			}
			if (ay == wy) {
				return mod(o.x, 6.0) < 4.0 ? vec4(KG_INK, 1.0) : vec4(0.0);
			}
			if (ay < 1.0) {
				return vec4(1.0);
			}
			if (ay == 1.0) {
				return mod(o.x - b.fr * 9.0, 11.0) < 7.0 ? vec4(KG_RAMP[KP_PSY * 5 + 2], 1.0) : vec4(0.0);
			}
			return bayer4(h.cell) < 0.1 ? vec4(KG_RAMP[KP_PSY * 5 + (cyan ? 3 : 1)], 1.0) : vec4(0.0);
		}
		if (hp == 2 && bayer4(h.cell) > b.aft / 0.4) {
			return vec4(KG_RAMP[KP_PSY * 5 + (cyan ? 3 : 1)], 1.0);
		}
		if (ay < 1.0 && mod(o.x, 5.0) < 3.0 && bayer4(h.cell) > b.aft / 0.4) {
			return vec4(KG_RAMP[KP_PSY * 5 + 2], 1.0);
		}
	}
	return kg_base(h, P, b, false);
}

// Pó Venenoso (chuva de círculos em volta do jogador): no aviso, as ESCAMAS das asas da Venomoth caem do alto girando
// (de frente, de lado) em ziguezague, com grãos lilás, sobre o contorno; no golpe o pó levanta: tufos lilás que abrem em
// roda, escamas que saltam e brilhos verdes de veneno; depois os tufos sobem e somem.
vec4 kg_powder(Hz h, EPal P, BC b) {
	float R = h.rad;
	if (b.warn) {
		for (int k = 0; k < 4; k++) {
			float fk = float(k);
			float q = fract(b.tq * 1.5 + fk * 0.27 + h.seed);
			vec2 at = h.o + vec2((fk - 1.5) * R * 0.38 + (mod(floor(q * 6.0) + fk, 2.0) < 1.0 ? 6.0 : -6.0), -86.0 * (1.0 - q) - 6.0);
			vec4 s = kg_put(h, gb_snap(at), BR_E, mod(floor(q * 6.0) + fk, 2.0) < 1.0 ? KS_SCALE_A : KS_SCALE_B, KP_POWDER, kg_hot(b) ? 2 : 0);
			if (s.a > 0.0) {
				return s;
			}
		}
		// grãos que caem dentro do contorno
		vec2 g = floor(h.rel / PX) + vec2(0.0, -b.fr);
		if (b.r < R - 4.0 && mod(g.x, 6.0) == 0.0 && mod(g.y + floor(h21(vec2(g.x, 2.0)) * 8.0), 8.0) < 1.0) {
			return vec4(KG_RAMP[KP_POWDER * 5 + 1], 1.0);
		}
		return kg_warn(h, P, b, false);
	}
	float age = b.sq;
	if (b.aft >= 0.0) {
		vec4 pf = kg_around(h, h.o - vec2(0.0, b.aft * 40.0), 6.0, h.seed, R * 0.8, R * 0.66, G_PUFF0 + (b.aft < 0.2 ? 1 : 2), KP_POWDER, 0, 0);
		if (pf.a > 0.0 && bayer4(h.cell) > b.aft / 0.45) {
			return pf;
		}
		return kg_around(h, h.o - vec2(0.0, 10.0 + b.aft * 30.0), 5.0, h.seed + 0.9, R * 0.5, R * 0.4, KS_SPARK_S, KP_VENOM, 0, 0);
	}
	float q = clamp(age / max(h.act, 0.05), 0.0, 1.0);
	vec4 sc = kg_around(h, h.o - vec2(0.0, floor(sin(q * PI) * 8.0) * PX), 5.0, h.seed + 0.5, R * (0.3 + 0.5 * q), R * (0.25 + 0.4 * q),
			mod(b.fr, 2.0) < 1.0 ? KS_SCALE_A : KS_SCALE_B, KP_POWDER, b.f < 1.0 ? 2 : 0, 0);
	if (sc.a > 0.0) {
		return sc;
	}
	vec4 pf = kg_around(h, h.o, 6.0, h.seed, R * (0.45 + 0.35 * q), R * (0.38 + 0.28 * q), b.f < 2.0 ? G_PUFF0 : (G_PUFF0 + 1), KP_POWDER, b.f < 1.0 ? 2 : 0, 0);
	if (pf.a > 0.0) {
		return pf;
	}
	vec4 sp = kg_put(h, gb_snap(h.o), BR_E, b.f < 1.0 ? KS_SPARK : KS_SPARK_S, KP_VENOM, 0);
	if (sp.a > 0.0) {
		return sp;
	}
	return kg_base(h, P, b, false);
}

// Vento Prateado (cone com mira que empurra para fora; pode sair do clone): no aviso, arcos finos tracejados andam
// devagar para fora e divisas em três raios mostram o empurrão; no golpe, fileiras de MEIAS-LUAS de prata correm pelo
// cone (uma, duas, três por fileira), com riscos de vento e os brilhos das escamas; depois somem em pontilhado.
vec4 kg_wind(Hz h, EPal P, BC b) {
	bool locked = kg_locked(h);
	float R = h.reach;
	if (b.warn) {
		vec4 e = kg_warn(h, P, b, locked);
		if (e.a > 0.0 || b.sd >= 0.0) {
			return e;
		}
		bool hot = (locked || b.u > 0.72) && mod(b.fr, 2.0) < 1.0;
		for (int k = -1; k <= 1; k++) {
			float ak = float(k) * h.rad * 0.6;
			vec2 dir = vec2(cos(ak), sin(ak));
			vec2 po = vec2(floor(dot(h.lp, dir) / PX), floor(dot(h.lp, vec2(-dir.y, dir.x)) / PX + 0.5));
			if (po.x * PX > 50.0 && po.x * PX < R * min(1.0, b.u * 1.3) - 8.0 && br_chev(vec2(mod(po.x - b.fr * 2.0, 18.0), po.y), 10.0, 3.0)) {
				return vec4(hot ? P.w : P.c, 1.0);
			}
		}
		if (b.r > 30.0 && mod(b.r - b.fr * 4.0, 46.0) < PX && fract(b.a * b.r / 18.0) < 0.5) {
			return vec4(P.m, 1.0);
		}
		return e;
	}
	if (b.sd >= PX) {
		return vec4(0.0);
	}
	float fade = b.live ? 1.0 : 1.0 - b.aft / 0.45;
	if (fade < 1.0 && bayer4(h.cell) > fade) {
		return vec4(0.0);
	}
	if (b.sd < 0.0 && b.r > 22.0) {
		float sp = 52.0;
		float flow = floor(h.tm * E4_FPS) * 14.0;
		float kk = floor((b.r - flow) / sp + 0.5);
		float rc = kk * sp + flow;
		if (rc > 44.0 && rc < R - 22.0) {
			float na = rc < 110.0 ? 1.0 : (rc < 200.0 ? 2.0 : 3.0);
			float seca = 2.0 * h.rad / na;
			float ja = (clamp(floor((b.a + h.rad) / seca), 0.0, na - 1.0) + 0.5) * seca - h.rad;
			vec2 dir = h.ax * cos(ja) + h.ay * sin(ja);
			vec4 cr = kg_put(h, gb_snap(h.o + dir * rc), dir, KS_CRESC, KP_SILVER, b.live && b.f < 1.0 ? 2 : 0);
			if (cr.a > 0.0) {
				return cr;
			}
		}
		// brilhos das escamas levadas pelo vento
		for (int k = 0; k < 3; k++) {
			float fk = float(k);
			float life = fract(b.tq * 1.6 + fk * 0.37);
			float ak = (h21(vec2(fk + 1.3, floor(b.tq * 1.6 + fk * 0.37) + h.seed)) - 0.5) * 1.7 * h.rad;
			vec4 gl = kg_put(h, gb_snap(h.o + (h.ax * cos(ak) + h.ay * sin(ak)) * (40.0 + (R - 60.0) * life)), BR_E,
					mod(b.fr + fk, 2.0) < 1.0 ? KS_SPARK : KS_SPARK_S, KP_SILVER, 0);
			if (gl.a > 0.0) {
				return gl;
			}
		}
		// riscos de vento ao longo dos raios
		float ka = floor(b.a / 0.11 + 0.5);
		if (abs((b.a - ka * 0.11) * b.r) < 1.0 && mod(ka, 2.0) < 1.0 && mod(b.r - flow * 1.5 + ka * 17.0, 64.0) < 20.0) {
			return vec4(KG_RAMP[KP_SILVER * 5 + 1], 1.0);
		}
	}
	return b.live ? e4_rim(P, b.sd, h.cell, 1.0) : vec4(0.0);
}

// --- Muk ---

// Onda de Lodo e o anel da Arte Ninja (anel com abertura que abre do corpo; pode sair do clone). No aviso: o alcance
// final pontilhado, divisas claras na saída e ondas-fantasma que correm do centro até a frente do tempo. No golpe, a
// FAIXA DE LODO: a crista em gomos do lado de fora (luz verde na ponta, lodo roxo, sombra), bolhas no dorso, a borda de
// trás tracejada e pingos que ficam. `ninja` (Arte Ninja): no aviso o SELO vermelho no chão à frente dele, e o anel é uma roda de
// SHURIKENS que giram, com o fio de aço entre elas.
vec4 kg_wave(Hz h, EPal P, BC b, bool ninja) {
	if (b.aft >= 0.0) {
		return vec4(0.0);
	}
	float top = h.reach + h.thick * 0.5;
	if (b.r > top + 30.0) {
		return vec4(0.0);
	}
	if (br_exit(h, 30.0, top, b.fr)) {
		return vec4(b.warn ? P.c : P.w, 1.0);
	}
	if (b.warn) {
		if (ninja && b.r < 130.0) {
			vec4 sl = kg_put(h, gb_snap(h.o + vec2(0.0, 70.0)), BR_E, KS_SEAL_L, KP_SEAL, b.u < 0.25 ? 1 : (kg_hot(b) ? 2 : 0));
			if (sl.a > 0.0) {
				return sl;
			}
		}
		vec4 acc = kg_warn(h, P, b, false);
		if (acc.a > 0.0) {
			return acc;
		}
		if (abs(b.a) > h.extra) {
			if (abs(b.r - top) < 1.0 && fract((h.cell.x + h.cell.y) / 6.0) < 0.5) {
				return vec4(P.m, 1.0);
			}
			if (b.r > 40.0 && b.r < h.reach * b.u) {
				float rw = b.r + floor(sin(b.a * 9.0) * 2.0) * PX - b.fr * 6.0;
				if (mod(rw, 40.0) < PX && fract(b.a * b.r / 20.0) < 0.6) {
					return vec4(kg_hot(b) ? P.w : P.c, 1.0);
				}
			}
		}
		return acc;
	}
	float L = max(h.len, 1.0);
	float behind = h.len - h.thick * 0.5 - b.r;
	if (behind >= 44.0 || abs(b.a) <= h.extra + 0.04) {
		return vec4(0.0);
	}
	vec2 po = vec2(floor(b.a * L / PX), floor((b.r - h.len) / PX + 0.5)); // (ao longo do anel, para fora), em pixels de arte
	float T = floor(h.thick * 0.5 / PX);
	if (ninja) {
		float sp = 46.0;
		float kk = floor(b.a * L / sp + 0.5);
		float ak = kk * sp / L;
		if (abs(ak) > h.extra + 20.0 / L) {
			float sa = b.fr * 0.7 + kk;
			vec4 s = kg_put(h, gb_snap(h.o + (h.ax * cos(ak) + h.ay * sin(ak)) * h.len), vec2(cos(sa), sin(sa)),
					mod(kk + b.fr, 2.0) < 1.0 ? KS_SHUR_A : KS_SHUR_B, KP_STEEL, b.f < 1.0 ? 2 : 0);
			if (s.a > 0.0) {
				return s;
			}
		}
		vec4 rim = e4_rim(P, b.sd, h.cell, 1.0);
		if (rim.a > 0.0 || b.sd >= 0.0) {
			return rim;
		}
		// o fio de aço entre as shurikens e os riscos do corte atrás
		if (po.y == 0.0 && mod(po.x - b.fr * 3.0, 9.0) < 5.0) {
			return vec4(1.0);
		}
		if (po.y == -4.0 && mod(po.x + b.fr * 2.0, 13.0) < 4.0) {
			return vec4(P.c, 1.0);
		}
		return vec4(0.0);
	}
	if (behind > 2.0) {
		// pingos e bolhas que ficam para trás da onda
		float k2 = floor(b.a * L / 36.0 + 0.5);
		float a2 = k2 * 36.0 / L;
		float lag = 10.0 + mod(k2 * 7.0 + b.fr * 3.0, 24.0);
		vec4 d = kg_put(h, gb_snap(h.o + (h.ax * cos(a2) + h.ay * sin(a2)) * (h.len - h.thick * 0.5 - lag)), BR_E,
				G_BUB0 + int(mod(k2 + floor(b.fr / 2.0), 3.0)), KP_SLUDGE, 0);
		return abs(a2) > h.extra + 0.06 ? d : vec4(0.0);
	}
	// crista em gomos na borda de fora
	float d = T - 3.0 + floor(3.0 * abs(sin(po.x * PI / 9.0 + floor(b.fr / 2.0) * 0.8)) + 0.5) - po.y;
	if (d < -1.0) {
		return vec4(0.0);
	}
	if (d < 0.0) {
		return vec4(KG_INK, 1.0);
	}
	if (b.f < 1.0 && d < 5.0) {
		return vec4(1.0);
	}
	if (d < 1.0) {
		return vec4(KG_RAMP[KP_SLUDGE * 5 + 3], 1.0);
	}
	if (d < 2.0) {
		return vec4(KG_RAMP[KP_SLUDGE * 5 + 2], 1.0);
	}
	if (d < 4.0) {
		return vec4(KG_RAMP[KP_SLUDGE * 5 + 1], 1.0);
	}
	if (d < 5.0) {
		return vec4(KG_RAMP[KP_SLUDGE * 5], 1.0);
	}
	if (po.y <= -T) {
		return po.y == -T && mod(po.x, 6.0) < 4.0 ? vec4(KG_INK, 1.0) : vec4(0.0);
	}
	// bolhas verdes e lodo ralo no dorso
	vec2 cell = floor(vec2(po.x, po.y + T) / 5.0);
	if (h21(cell + floor(b.fr / 3.0) * 0.13) < 0.2 && mod(po.x, 5.0) < 2.0 && mod(po.y + T, 5.0) < 2.0) {
		return vec4(KG_RAMP[KP_SLUDGE * 5 + 3], 1.0);
	}
	return bayer4(h.cell) < 0.3 ? vec4(KG_RAMP[KP_SLUDGE * 5], 1.0) : vec4(0.0);
}

// Pancada (salto: a sombra segue o jogador e trava; o corpo cai nela): no aviso a SOMBRA cresce, pingos de lodo caem na
// frente da massa e, com a mira travada, os riscos da queda descem sobre o círculo; no golpe, o clarão em estrela, a
// coroa de lodo (respingo e gotas grossas que saltam para fora) e o anel de choque; no eco o respingo desmancha (a poça
// que fica é a KG_POOL).
vec4 kg_slam(Hz h, EPal P, BC b) {
	float R = h.rad;
	bool locked = kg_locked(h);
	if (b.warn) {
		if (locked) {
			vec2 q = art_off(h.cw, h.o);
			if (abs(q.x) <= floor(R * 0.4) && mod(q.x, 8.0) == 0.0 && q.y < -4.0 && q.y > -64.0
					&& mod(q.y - b.fr * 6.0 + floor(h21(vec2(q.x, 1.0)) * 12.0), 12.0) < 7.0) {
				return vec4(1.0);
			}
		}
		for (int k = 0; k < 3; k++) {
			float ak = h.seed + float(k) * 2.1;
			float q = fract(b.tq * 1.5 + float(k) * 0.33);
			vec4 d = kg_put(h, gb_snap(h.o + vec2(cos(ak), sin(ak) * 0.6) * R * 0.5 - vec2(0.0, floor((1.0 - q * q) * 56.0) * PX)), BR_E, G_DROP, KP_SLUDGE, 0);
			if (d.a > 0.0) {
				return d;
			}
		}
		vec4 sh = ag_shadow(h, h.o, R * (0.35 + 0.6 * b.u), false);
		if (sh.a > 0.0) {
			return sh;
		}
		return kg_warn(h, P, b, locked);
	}
	float age = b.sq;
	if (b.f < 1.0) {
		vec4 st = kg_put(h, gb_snap(h.o), BR_E, KS_STAR, KP_SLUDGE, 2);
		if (st.a > 0.0) {
			return st;
		}
	}
	if (age < 0.6) {
		float q = age / 0.6;
		float rr = R * (0.5 + 0.7 * q);
		vec4 d = kg_around(h, h.o - vec2(0.0, floor(sin(q * PI) * 14.0) * PX), 9.0, h.seed, rr, rr * 0.8, q < 0.5 ? G_SLUDGE : G_DROP, KP_SLUDGE, 0, 0);
		if (d.a > 0.0) {
			return d;
		}
	}
	if (b.aft < 0.0 || bayer4(h.cell) > b.aft / 0.45) {
		vec4 sp = kg_put(h, gb_snap(h.o), BR_E, G_SPLAT0 + (age < 0.17 ? 0 : 1), KP_SLUDGE, 0);
		if (sp.a > 0.0) {
			return sp;
		}
	}
	float ring = age * 520.0;
	if (abs(b.r - ring) < PX && ring > 8.0 && ring < R && fract((h.cell.x + h.cell.y) / 6.0) < 0.67) {
		return vec4(1.0);
	}
	return kg_base(h, P, b, false);
}

// Armadura Ácida, a guarda (círculo de dano 0 em volta do corpo, só desenho: não tem contorno de aviso porque não fere;
// o GymMon manda a altura do meio do corpo em `h.len` e o raio dele em `h.thick`): a PELÍCULA de ácido verde em volta do
// Muk (dois arcos tracejados que giram), gotas que escorrem por ela, bolhas que estouram e o brilho que passa pelo corpo
// em faixas pontilhadas (ele endurece). No fim a película se solta em gotas.
vec4 kg_armor(Hz h, BC b) {
	float br = max(h.thick, 14.0);
	vec2 c = gb_snap(h.o - vec2(0.0, h.len)) + vec2(1.0);
	vec2 d = h.cw - c;
	float r = length(d);
	float wa = ang(d);
	if (!b.warn) {
		if (b.aft < 0.0) {
			return vec4(0.0);
		}
		float rr = br + 8.0 + b.aft * 60.0;
		return kg_around(h, c + vec2(0.0, b.aft * 30.0), 7.0, 0.4, rr, rr, G_DROP, KP_VENOM, 0, 0);
	}
	if (r > br + 30.0) {
		return vec4(0.0);
	}
	// gotas que escorrem pela película
	for (int k = 0; k < 4; k++) {
		float fk = float(k);
		float q = fract(b.tq * 0.9 + fk * 0.27);
		float x = (fk - 1.5) * br * 0.62;
		float half_h = sqrt(max((br + 8.0) * (br + 8.0) - x * x, 1.0));
		vec4 dr = kg_put(h, gb_snap(c + vec2(x, -half_h + q * half_h * 2.0)), BR_E, G_DROP, KP_VENOM, 0);
		if (dr.a > 0.0) {
			return dr;
		}
	}
	// bolhas que estouram em volta
	for (int k = 0; k < 2; k++) {
		float ph = fract(b.tq * 1.3 + float(k) * 0.5);
		float ak = floor(b.tq * 1.3 + float(k) * 0.5) * 2.4 + float(k) * 1.7;
		vec4 bb = kg_put(h, gb_snap(c + vec2(cos(ak), sin(ak) * 0.8) * (br + 14.0)), BR_E, G_BUB0 + (ph < 0.4 ? 0 : (ph < 0.8 ? 1 : 2)), KP_VENOM, 0);
		if (bb.a > 0.0) {
			return bb;
		}
	}
	// a película: dois arcos tracejados que giram em sentidos opostos
	float grow = min(1.0, b.u * 4.0);
	float r1 = br + 6.0;
	if (abs(r - r1) < PX && fract(wa * r1 / 16.0 + b.fr * 0.08) < 0.62 * grow) {
		return vec4(KG_RAMP[KP_VENOM * 5 + (d.y < 0.0 ? 2 : 1)], 1.0);
	}
	if (r >= r1 + PX && r < r1 + PX * 2.0 && fract(wa * r1 / 16.0 + b.fr * 0.08) < 0.62 * grow) {
		return vec4(KG_INK, 1.0);
	}
	float r2 = br + 12.0;
	if (abs(r - r2) < PX && fract(wa * r2 / 22.0 - b.fr * 0.06) < 0.3 * grow) {
		return vec4(KG_RAMP[KP_VENOM * 5 + 2], 1.0);
	}
	// o brilho que passa pelo corpo
	if (r < br) {
		vec2 q = art_off(h.cw, c);
		float band = mod(q.x + q.y - b.fr * 3.0, 44.0);
		if (band < 3.0 && bayer2(h.cell) < 0.5) {
			return vec4(band < 1.0 ? vec3(1.0) : KG_RAMP[KP_VENOM * 5 + 2], 1.0);
		}
	}
	return vec4(0.0);
}

// Armadura Ácida, o estouro (círculo em volta do corpo): no aviso, doze fios de ácido tracejados correm do corpo até a
// borda; no golpe, o clarão, duas coroas de GOTAS de ácido que voam para fora e o anel de choque verde; depois, bolhas
// que estouram no chão e fumaça.
vec4 kg_aburst(Hz h, EPal P, BC b) {
	float R = h.rad;
	float wa = ang(h.rel);
	if (b.warn) {
		vec4 acc = kg_warn(h, P, b, false);
		if (acc.a > 0.0 || b.sd >= 0.0) {
			return acc;
		}
		if (b.r > 34.0 && b.r < R * b.u && abs(kg_spoke(wa, 12.0)) * b.r < PX && mod(floor(b.r / PX) - b.fr * 2.0, 9.0) < 5.0) {
			return vec4(kg_hot(b) ? P.w : P.c, 1.0);
		}
		return acc;
	}
	if (b.r > R + 30.0) {
		return vec4(0.0);
	}
	if (b.aft >= 0.0) {
		vec4 bb = kg_around(h, h.o, 9.0, h.seed, R * 0.7, R * 0.56, G_BUB0 + (b.aft < 0.15 ? 0 : (b.aft < 0.3 ? 1 : 2)), KP_VENOM, 0, 0);
		if (bb.a > 0.0) {
			return bb;
		}
		vec4 pf = kg_around(h, h.o - vec2(0.0, b.aft * 40.0), 5.0, h.seed + 0.5, R * 0.36, R * 0.28, G_PUFF0 + (b.aft < 0.2 ? 1 : 2), KP_VENOM, 0, 0);
		return pf.a > 0.0 && bayer4(h.cell) > b.aft / 0.45 ? pf : vec4(0.0);
	}
	float k = min(1.0, (b.f + 1.0) / max(1.0, floor(h.act * E4_FPS + 0.5)));
	if (b.f < 1.0) {
		vec4 st = kg_put(h, gb_snap(h.o - vec2(0.0, 14.0)), BR_E, KS_STAR, KP_VENOM, 2);
		if (st.a > 0.0) {
			return st;
		}
	}
	for (int j = 0; j < 2; j++) {
		float rj = R * (j == 0 ? 0.28 + 0.24 * k : 0.56 + 0.36 * k);
		vec4 dr = kg_around(h, h.o - vec2(0.0, floor(sin(k * PI) * 8.0) * PX), j == 0 ? 7.0 : 13.0, 0.2 + float(j) * 0.4, rj, rj * 0.84, j == 0 ? G_SLUDGE : G_DROP, KP_VENOM, b.f < 1.0 ? 2 : 0, j == 0 ? 0 : 1);
		if (dr.a > 0.0) {
			return dr;
		}
	}
	vec4 rim = e4_rim(P, b.sd, h.cell, 1.0);
	if (rim.a > 0.0 || b.sd >= 0.0) {
		return rim;
	}
	float ring = R * k;
	if (abs(b.r - ring + 8.0) < PX && fract(wa * b.r / 16.0) < 0.7) {
		return vec4(KG_RAMP[KP_VENOM * 5 + 2], 1.0);
	}
	if (b.r > ring - 46.0 && b.r < ring - 12.0 && abs(kg_spoke(wa, 16.0)) * b.r < PX && mod(floor(b.r / PX) + floor(wa * 5.0), 5.0) < 3.0) {
		return vec4(KG_RAMP[KP_VENOM * 5 + 1], 1.0);
	}
	return vec4(0.0);
}

// --- Weezing ---

// Tóxico (minas: zonas que ficam em volta do jogador): ESTREPES ninja (makibishi) de aço com a ponta molhada de veneno.
// No aviso, três caem do alto, um depois do outro, sobre o contorno; no golpe ficam cravados, com o brilho que pisca
// nas pontas, uma bolha de veneno e o contorno tracejado da área que fere; somem em pontilhado e fumaça. `ninja` (Arte
// Ninja): o SELO vermelho no meio, com os estrepes em volta.
vec4 kg_mine(Hz h, EPal P, BC b, bool ninja) {
	float R = h.rad;
	if (b.aft >= 0.0) {
		return kg_put(h, gb_snap(h.o) - vec2(0.0, floor(b.aft * 12.0) * PX), BR_E, G_PUFF0 + (b.aft < 0.12 ? 0 : (b.aft < 0.28 ? 1 : 2)), KP_SMOKE, 0);
	}
	if (!b.warn) {
		float rem = (h.act - b.sq) / 0.5;
		if (rem < 1.0 && bayer4(h.cell) > rem) {
			return vec4(0.0);
		}
	}
	if (ninja) {
		vec4 sl = kg_put(h, gb_snap(h.o) - vec2(0.0, b.warn ? 0.0 : mod(floor(b.fr / 4.0), 2.0) * PX), BR_E, KS_SEAL, KP_SEAL,
				b.warn ? (b.u < 0.4 ? 1 : (kg_hot(b) ? 2 : 0)) : (b.f < 1.0 ? 2 : 0));
		if (sl.a > 0.0) {
			return sl;
		}
	}
	for (int k = 0; k < 3; k++) {
		float ak = h.seed * 3.0 + float(k) * 2.094;
		float q = b.warn ? clamp(b.u * 1.4 - float(k) * 0.15, 0.0, 1.0) : 1.0;
		vec2 at = h.o + vec2(cos(ak), sin(ak) * 0.7) * R * (ninja ? 0.62 : 0.48);
		vec4 s = kg_put(h, gb_snap(at - vec2(0.0, floor((1.0 - q * q) * 34.0) * PX)), BR_E, KS_CALTROP, KP_STEEL,
				b.warn ? (q >= 1.0 && kg_hot(b) ? 2 : 0) : (b.f < 1.0 ? 2 : 0));
		if (s.a > 0.0 && q > 0.0) {
			return s;
		}
		if (!b.warn && mod(b.fr + float(k) * 4.0, 12.0) < 2.0) {
			vec4 gl = kg_put(h, gb_snap(at - vec2(0.0, 12.0)), BR_E, KS_SPARK_S, KP_VENOM, 0);
			if (gl.a > 0.0) {
				return gl;
			}
		}
	}
	if (b.warn) {
		return kg_warn(h, P, b, false);
	}
	float ph = fract(b.tq * 0.8 + h.seed);
	float ab = h.seed * 5.0 + floor(b.tq * 0.8 + h.seed) * 1.9;
	vec4 bb = kg_put(h, gb_snap(h.o + vec2(cos(ab), sin(ab) * 0.7) * R * 0.3), BR_E, G_BUB0 + (ph < 0.4 ? 0 : (ph < 0.8 ? 1 : 2)), KP_VENOM, 0);
	if (bb.a > 0.0) {
		return bb;
	}
	vec4 rim = e4_rim(P, b.sd, h.cell, 1.0);
	if (rim.a > 0.0 || b.sd >= 0.0) {
		return rim;
	}
	if (b.sd >= -PX * 2.0 && b.sd < -PX) {
		return fract(b.a * R / 12.0 + floor(b.fr / 3.0) * 0.25) < 0.5 ? vec4(P.c, 1.0) : vec4(0.0);
	}
	return bayer4(h.cell) < 0.05 ? vec4(P.d, 0.9) : vec4(0.0);
}

// Golpe de Fumaça (ele some e reaparece atrás do jogador; o círculo fica à frente do ponto de chegada: `ax` aponta da
// chegada para o círculo e `len` é a distância): no aviso, a BOMBA DE FUMAÇA no ponto de chegada (nuvens cinza que giram
// e fecham) e divisas dela até o círculo; no golpe, o clarão em estrela, a CAVEIRA de gás no meio, riscos de velocidade
// e a fumaça soprada em roda; depois a fumaça sobe. `ninja` (Arte Ninja): uma SHURIKEN grande gira na fumaça e atravessa
// o círculo.
vec4 kg_strike(Hz h, EPal P, BC b, bool ninja) {
	float R = h.rad;
	vec2 src = h.o - h.ax * h.len - vec2(0.0, 14.0);
	if (b.warn) {
		if (ninja) {
			float sa = b.fr * 0.5;
			vec4 sh = kg_put(h, gb_snap(src), vec2(cos(sa), sin(sa)), KS_SHUR_L, KP_STEEL, kg_hot(b) ? 2 : (b.u < 0.4 ? 1 : 0));
			if (sh.a > 0.0) {
				return sh;
			}
		}
		float q = floor(b.u * 6.0) / 6.0;
		vec4 pc = kg_put(h, gb_snap(src), BR_E, b.u < 0.5 ? (G_PUFF0 + 1) : G_PUFF0, KP_SMOKE, kg_hot(b) ? 2 : 0);
		if (pc.a > 0.0) {
			return pc;
		}
		vec4 pf = kg_around(h, src, 5.0, b.fr * 0.3, 40.0 - 18.0 * q, 30.0 - 12.0 * q, b.u < 0.6 ? (G_PUFF0 + 1) : G_PUFF0, KP_SMOKE, 0, 0);
		if (pf.a > 0.0) {
			return pf;
		}
		vec2 po = vec2(floor(h.lp.x / PX), floor(h.lp.y / PX + 0.5));
		if (h.lp.x > -h.len + 26.0 && h.lp.x < R * 0.5 && br_chev(vec2(mod(po.x - b.fr * 2.0, 12.0), po.y), 8.0, 3.0)) {
			return vec4(kg_hot(b) ? P.w : P.c, 1.0);
		}
		return kg_warn(h, P, b, false);
	}
	float age = b.sq;
	if (b.live || b.aft < 0.1) {
		if (ninja) {
			float sa = b.fr * 0.9;
			vec4 sh = kg_put(h, gb_snap(h.o + h.ax * (b.f < 1.0 ? -R * 0.4 : 6.0)), vec2(cos(sa), sin(sa)), KS_SHUR_L, KP_STEEL, b.f < 1.0 ? 2 : 0);
			if (sh.a > 0.0) {
				return sh;
			}
		} else {
			vec4 st = b.f < 1.0 ? kg_put(h, gb_snap(h.o), BR_E, KS_STAR, KP_GAS, 2)
					: kg_put(h, gb_snap(h.o) - vec2(0.0, mod(b.fr, 2.0) * PX), BR_E, KS_SKULL, KP_BONE, 0);
			if (st.a > 0.0) {
				return st;
			}
		}
		if (ag_speed(h, h.o + h.ax * 4.0, h.ax, 22.0, 22.0 + h.len * 0.5 + R * 0.5, 10.0, b.fr)) {
			return vec4(1.0);
		}
	}
	if (age < 0.6) {
		float q = age / 0.6;
		vec4 pf = kg_around(h, h.o - vec2(0.0, floor(q * 6.0) * PX), 7.0, h.seed, R * (0.4 + 0.5 * q), R * (0.34 + 0.4 * q),
				G_PUFF0 + (q < 0.3 ? 0 : (q < 0.65 ? 1 : 2)), KP_SMOKE, 0, 0);
		if (pf.a > 0.0) {
			return pf;
		}
		vec4 tr = kg_put(h, gb_snap(src - vec2(0.0, floor(q * 8.0) * PX)), BR_E, q < 0.5 ? (G_PUFF0 + 1) : (G_PUFF0 + 2), KP_SMOKE, 0);
		if (tr.a > 0.0) {
			return tr;
		}
	}
	return kg_base(h, P, b, false);
}

// O Weezing piscando: disco pontilhado claro por cima da cabeça grande e da pequena, com o aro (o GymMon manda a altura
// do meio do corpo em `h.len` e o raio dele em `h.thick`, na escala do sprite).
vec4 kg_blink(Hz h, vec2 c, float br) {
	float r = min(length(h.cw - c + vec2(br * 0.18, 0.0)) / 0.82, length(h.cw - c - vec2(br * 0.72, -br * 0.42)) / 0.56);
	if (r < br - PX) {
		return bayer2(h.cell) < 0.5 ? vec4(1.0) : vec4(0.0);
	}
	return r < br + PX ? vec4(1.0, 0.94, 0.84, 1.0) : vec4(0.0);
}

// Explosão, o canal (círculo de dano 0 em volta do corpo, só desenho: não tem contorno de aviso porque não fere): o
// Weezing PISCA cada vez mais rápido, anéis laranja tracejados fecham sobre ele, faíscas correm para dentro e os traços
// de perigo crescem em volta. Se o canal quebra (`lock_t` = 1, GymMon), o gás escapa em fumaça.
vec4 kg_fuse(Hz h, EPal P, BC b) {
	float br = max(h.thick, 14.0);
	vec2 c = gb_snap(h.o - vec2(0.0, h.len)) + vec2(1.0);
	vec2 d = h.cw - c;
	float r = length(d);
	if (!b.warn) {
		if (b.aft < 0.0 || h.lock_t < 0.5 || r > br + 60.0) {
			return vec4(0.0);
		}
		float rr = br * 0.6 + b.aft * 60.0;
		return kg_around(h, c - vec2(0.0, b.aft * 40.0), 5.0, 0.3, rr, rr * 0.8, G_PUFF0 + (b.aft < 0.15 ? 0 : (b.aft < 0.3 ? 1 : 2)), KP_SMOKE, 0, 0);
	}
	if (r > h.rad + 16.0) {
		return vec4(0.0);
	}
	float beat = b.u < 0.4 ? 6.0 : (b.u < 0.75 ? 4.0 : 2.0);
	bool lit = mod(b.fr, beat) < beat * 0.5;
	if (lit && r < br * 1.5) {
		vec4 bl = kg_blink(h, c, br);
		if (bl.a > 0.0) {
			return bl;
		}
	}
	float wa = ang(d);
	// traços de perigo: oito, crescem com o canal
	if (r > br + 8.0 && r < br + 10.0 + 26.0 * floor(b.u * 6.0) / 6.0 + (lit ? 4.0 : 0.0)) {
		if (abs(kg_spoke(wa, 8.0)) * r < PX && mod(floor(r / PX) - b.fr, 4.0) < 3.0) {
			return vec4(lit ? P.w : P.c, 1.0);
		}
	}
	// anéis que fecham sobre o corpo, cada vez mais depressa
	float rate = b.u < 0.4 ? 1.0 : (b.u < 0.75 ? 1.6 : 2.6);
	float rr = br + 10.0 + (h.rad - br - 10.0) * (1.0 - floor(fract(b.tq * rate) * 8.0) / 8.0);
	if (abs(r - rr) < PX && fract(wa * rr / 14.0) < 0.55) {
		return vec4(P.c, 1.0);
	}
	if (r >= rr + PX && r < rr + PX * 2.0 && fract(wa * rr / 14.0) < 0.55) {
		return vec4(P.o, 1.0);
	}
	// faíscas que correm para dentro
	float q = fract(b.tq * 1.7);
	float zr = h.rad - (h.rad - br - 16.0) * q;
	return kg_around(h, c, 5.0, b.fr * 0.17, zr, zr, q < 0.5 ? KS_SPARK_S : KS_SPARK, KP_FIRE, 0, 0);
}

// Explosão, o estouro (círculo grande em volta do corpo): no aviso o Weezing pisca a cada quadro e doze traços de perigo
// correm do corpo até a borda; no golpe, o CLARÃO em estrela, a bola de fogo (vazada no 2º quadro), duas coroas de
// labaredas que abrem até a borda, o anel de choque e as brasas; depois, a fumaça que sobe em duas coroas.
vec4 kg_boom(Hz h, EPal P, BC b) {
	float R = h.rad;
	float br = max(h.thick, 14.0);
	vec2 c = gb_snap(h.o - vec2(0.0, h.len)) + vec2(1.0);
	float wa = ang(h.rel);
	if (b.warn) {
		if (mod(b.fr, 2.0) < 1.0 && b.r < br * 2.4) {
			vec4 bl = kg_blink(h, c, br);
			if (bl.a > 0.0) {
				return bl;
			}
		}
		vec4 acc = kg_warn(h, P, b, false);
		if (acc.a > 0.0 || b.sd >= 0.0) {
			return acc;
		}
		if (b.r > br + 12.0 && b.r < R * b.u && abs(kg_spoke(wa, 12.0)) * b.r < PX && mod(floor(b.r / PX) - b.fr * 2.0, 9.0) < 5.0) {
			return vec4(kg_hot(b) ? P.w : P.c, 1.0);
		}
		return acc;
	}
	if (b.r > R + 40.0) {
		return vec4(0.0);
	}
	if (b.aft >= 0.0) {
		for (int k = 0; k < 2; k++) {
			float rk = R * (k == 0 ? 0.42 : 0.82);
			vec4 sm = kg_around(h, h.o - vec2(0.0, 8.0 + b.aft * 50.0), k == 0 ? 6.0 : 11.0, 0.3 + float(k), rk, rk * 0.8, b.aft < 0.2 ? (G_PUFF0 + 1) : (G_PUFF0 + 2), KP_SMOKE, 0, 0);
			if (sm.a > 0.0) {
				return sm;
			}
		}
		return vec4(0.0);
	}
	float k = min(1.0, (b.f + 1.0) / max(1.0, floor(h.act * E4_FPS + 0.5))); // 0..1 pelo golpe
	if (b.r < 90.0) {
		vec4 st = b.f < 1.0 ? kg_put(h, c, BR_E, KS_STAR, KP_FIRE, 2) : vec4(0.0);
		if (st.a > 0.0) {
			return st;
		}
		vec4 bl = kg_put(h, c, BR_E, b.f < 2.0 ? KS_BLAST0 : KS_BLAST1, KP_FIRE, b.f < 1.0 ? 2 : 0);
		if (bl.a > 0.0) {
			return bl;
		}
	}
	for (int j = 0; j < 2; j++) {
		float rj = R * (j == 0 ? 0.30 + 0.22 * k : 0.55 + 0.33 * k);
		vec4 fl = kg_around(h, h.o - vec2(0.0, 6.0), j == 0 ? 7.0 : 13.0, 0.2 + float(j) * 0.4, rj, rj * 0.86, b.f < 2.0 ? G_PUFF0 : (G_PUFF0 + 1), KP_FIRE, b.f < 1.0 ? 2 : 0, 0);
		if (fl.a > 0.0) {
			return fl;
		}
	}
	vec4 rim = e4_rim(P, b.sd, h.cell, 1.0);
	if (rim.a > 0.0 || b.sd >= 0.0) {
		return rim;
	}
	float ring = R * k;
	if (abs(b.r - ring + 6.0) < PX && fract(wa * b.r / 16.0) < 0.7) {
		return vec4(1.0);
	}
	if (b.r > ring - 44.0 && b.r < ring - 10.0 && abs(kg_spoke(wa, 16.0)) * b.r < PX && mod(floor(b.r / PX) + floor(wa * 5.0), 5.0) < 3.0) {
		return vec4(KG_RAMP[KP_FIRE * 5 + 2], 1.0);
	}
	return vec4(0.0);
}

vec4 gym_koga(Hz h, int n) {
	float r = length(h.lp);
	if (h.kind == K_RING && r > max(h.len, h.reach) + h.thick * 0.5 + 44.0) {
		return vec4(0.0); // anéis: o quad é quadrado e nenhum desenho passa do raio maior
	}
	EPal P = kg_pal(n == KG_PSY ? 1 : (n == KG_WIND ? 2 : (n == KG_GAS || n == KG_FUSE || n == KG_BOOM ? 3 : (n >= KG_NMINE ? 4 : 0))));
	BC b = e4_bc(h, r);
	if (n == KG_SLUDGE) {
		return kg_sludge(h, P, b);
	}
	if (n == KG_POOL) {
		return ag_puddle(h, P, b, R_VENOM, false);
	}
	if (n == KG_SMOG) {
		return kg_smog(h, P, b);
	}
	if (n == KG_GAS) {
		return kg_gas(h, P, b);
	}
	if (n == KG_PSY) {
		return kg_psy(h, P, b);
	}
	if (n == KG_POWDER) {
		return kg_powder(h, P, b);
	}
	if (n == KG_WIND) {
		return kg_wind(h, P, b);
	}
	if (n == KG_WAVE || n == KG_NNOVA) {
		return kg_wave(h, P, b, n == KG_NNOVA);
	}
	if (n == KG_SLAM) {
		return kg_slam(h, P, b);
	}
	if (n == KG_ARMOR) {
		return kg_armor(h, b);
	}
	if (n == KG_ABURST) {
		return kg_aburst(h, P, b);
	}
	if (n == KG_MINE || n == KG_NMINE) {
		return kg_mine(h, P, b, n == KG_NMINE);
	}
	if (n == KG_STRIKE || n == KG_NSTRIKE) {
		return kg_strike(h, P, b, n == KG_NSTRIKE);
	}
	if (n == KG_FUSE) {
		return kg_fuse(h, P, b);
	}
	if (n == KG_BOOM) {
		return kg_boom(h, P, b);
	}
	return sk_basic(h);
}
