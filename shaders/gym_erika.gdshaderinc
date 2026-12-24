// Skins dos golpes da Erika (plano 2026-12-14-lideres-padrao-elite, fatia E1v), no método que o dono aprovou no Brock.
// Incluído por shaders/gym_hazard_erika.gdshader depois de elite_common, elite_bruno, gym_brock e elite_agatha: servem
// aqui sem cópia as peças sem atlas do Bruno (divisas, saída do anel, referencial) e do Brock (gb_snap), e os desenhos de
// veneno da Agatha (a poça `ag_puddle`, a sombra `ag_shadow`; a bola de lodo, o respingo, a gota, as bolhas e a fumaça
// são células do atlas dela). A ordem EK_* é a de GymMon.E4_SKINS[GymMon.ERIKA] (n = skin − SK_E4_0 − 7 × E4_PER_STAGE).
//
// Cada golpe é um DESENHO reconhecível em três tempos (aviso com o que vem, golpe, eco), na grade de arte (PX = 2), a 12
// quadros por segundo, sem área cheia:
//   Tangela    — Chicote de Vinha: de um tufo de vinhas AZUIS (a cor dela) sai o chicote ondulado com a ponta em caracol,
//                que estala; Enredar: a cerca de duas vinhas trançadas com folhas, que cresce em volta e deixa a saída
//                marcada; Fotossíntese: o sol em cima dela, fachos de luz, o corpo com o aro que pulsa e cruzes verdes.
//   Victreebel — Folha Navalha: a folha que gira com os cortes atrás; Ácido: a bola de lodo roxo sai da boca em arco,
//                respinga e deixa a poça; Sucção: a BOCA aberta de presas em cima dele, espirais e folhas puxadas.
//   Vileplume  — Dança das Pétalas: fileiras das pétalas vermelhas de pintas brancas que correm pelos braços que giram;
//                Pó Paralisante: a nuvem laranja de borda em gomos com brilhos que piscam; Raio Solar: o sol que cresce
//                na flor juntando brilhos e o feixe branco e dourado; Jardim Furioso: a cerca florida e o raio com pétalas.
// O ginásio de Celadon é verde, com as trepadeiras verdes e as nuvens de pólen amarelas e sem contorno da arena: aqui todo
// desenho tem contorno AMEIXA escuro, o aviso é ROSA (ou roxo, no veneno), as vinhas são azuis e o pó é laranja.
// O atlas (assets/vfx/gym_erika_motifs.png, tools/make_gym_erika_motifs.py) repete as células da Agatha e acrescenta as ES_*.

const int EK_WHIP = 0;
const int EK_CAGE = 1;
const int EK_GLOW = 2;
const int EK_LEAF = 3;
const int EK_ACID = 4;
const int EK_POOL = 5;
const int EK_SUCK = 6;
const int EK_PETAL = 7;
const int EK_SPORE = 8;
const int EK_SOLAR = 9;
const int EK_GCAGE = 10;
const int EK_GBEAM = 11;

const int ES_LEAF = 42;
const int ES_LEAF_B = 43;
const int ES_LEAF_S = 44;
const int ES_VTIP = 45;
const int ES_TUFT = 46;
const int ES_FLOWER = 47;
const int ES_BUD = 48;
const int ES_PETAL_A = 49;
const int ES_PETAL_B = 50;
const int ES_SPARK = 51;
const int ES_SPARK_S = 52;
const int ES_SUN_A = 53;
const int ES_SUN_B = 54;
const int ES_SUN_L_A = 55;
const int ES_SUN_L_B = 56;
const int ES_MAW = 57;
const int ES_CROSS = 58;

// Rampas: sombra, meio, luz (índices 2..4 do atlas), acento A (6) e acento B (7).
const int EP_VINE = 0;
const int EP_LEAF = 1;
const int EP_PETAL = 2;
const int EP_PINK = 3;
const int EP_SPORE = 4;
const int EP_SUN = 5;
const int EP_ACID = 6;
const int EP_MAW = 7;
const int EP_HEAL = 8;
const vec3 ER_RAMP[45] = vec3[45](
#ifdef SPROUT_VINES
	vec3(0.14, 0.36, 0.12), vec3(0.34, 0.66, 0.20), vec3(0.68, 0.92, 0.36), vec3(0.96, 0.76, 0.30), vec3(0.92, 1.0, 0.70), // vinha do Bellsprout
#else
	vec3(0.17, 0.24, 0.56), vec3(0.30, 0.44, 0.82), vec3(0.56, 0.72, 1.0), vec3(1.0, 0.48, 0.62), vec3(0.86, 0.95, 1.0), // vinha da Tangela
#endif
	vec3(0.22, 0.52, 0.10), vec3(0.62, 0.90, 0.20), vec3(0.88, 1.0, 0.52), vec3(1.0, 1.0, 0.86), vec3(0.14, 0.36, 0.08), // folha
	vec3(0.70, 0.14, 0.14), vec3(0.96, 0.34, 0.24), vec3(1.0, 0.62, 0.46), vec3(1.0, 0.96, 0.90), vec3(1.0, 0.86, 0.30), // pétala do Vileplume
	vec3(0.76, 0.20, 0.50), vec3(1.0, 0.45, 0.72), vec3(1.0, 0.76, 0.88), vec3(1.0, 0.88, 0.30), vec3(0.20, 0.50, 0.14), // flor
	vec3(0.74, 0.36, 0.05), vec3(1.0, 0.62, 0.12), vec3(1.0, 0.86, 0.42), vec3(1.0, 1.0, 0.80), vec3(0.50, 0.24, 0.04), // pó paralisante
	vec3(1.0, 0.66, 0.12), vec3(1.0, 0.86, 0.30), vec3(1.0, 0.98, 0.70), vec3(1.0, 1.0, 1.0), vec3(0.95, 0.50, 0.10), // sol
	vec3(0.34, 0.12, 0.50), vec3(0.62, 0.27, 0.82), vec3(0.86, 0.58, 0.98), vec3(0.72, 1.0, 0.35), vec3(0.95, 1.0, 0.75), // ácido
	vec3(0.58, 0.08, 0.12), vec3(0.88, 0.18, 0.20), vec3(1.0, 0.50, 0.42), vec3(1.0, 1.0, 0.90), vec3(0.30, 0.04, 0.12), // boca do Victreebel
	vec3(0.10, 0.52, 0.30), vec3(0.36, 0.92, 0.56), vec3(0.78, 1.0, 0.84), vec3(1.0, 1.0, 1.0), vec3(0.10, 0.52, 0.30)); // cura

const vec3 ER_INK = vec3(0.13, 0.04, 0.16); // contorno ameixa
const vec3 ER_ROSE = vec3(1.0, 0.36, 0.66); // aviso: rosa

// Paleta do aviso: 0 planta (rosa), 1 veneno (roxo).
EPal er_pal(int ty) {
	EPal P;
	P.o = ER_INK;
	P.d = vec3(0.46, 0.10, 0.34);
	P.m = vec3(1.0, 0.80, 0.90);
	P.c = ER_ROSE;
	P.w = vec3(1.0, 0.93, 0.97);
	P.a1 = vec3(1.0, 0.86, 0.30);
	P.a2 = vec3(0.62, 0.90, 0.20);
	if (ty == 1) {
		P.d = vec3(0.30, 0.12, 0.46);
		P.m = vec3(0.86, 0.72, 1.0);
		P.c = vec3(0.74, 0.40, 0.98);
		P.w = vec3(0.90, 1.0, 0.72);
	}
	return P;
}

// Cor do índice `ix` na rampa `rp`. Modo 0 cheio; 1 fantasma (o aviso: contorno inteiro e miolo em xadrez, com o chão
// aparecendo); 2 clarão.
vec4 er_ink(Hz h, int ix, int rp, int mode) {
	if (ix == 0) {
		return vec4(0.0);
	}
	if (ix == 1) {
		return vec4(ER_INK, 1.0);
	}
	if (mode == 1) {
		return bayer2(h.cell) < 0.5 ? vec4(ER_RAMP[rp * 5 + 1], 1.0) : vec4(0.0);
	}
	if (mode == 2) {
		return vec4(ix == 2 ? ER_RAMP[rp * 5 + 2] : vec3(1.0), 1.0);
	}
	if (ix <= 4) {
		return vec4(ER_RAMP[rp * 5 + ix - 2], 1.0);
	}
	return vec4(ix == 5 ? vec3(1.0) : ER_RAMP[rp * 5 + ix - 3], 1.0);
}

// Motivo `id` (célula exata do atlas) em `c`, apontado para `dir`.
vec4 er_put(Hz h, vec2 c, vec2 dir, int id, int rp, int mode) {
	return er_ink(h, e4_spr_raw(h, c, dir, id, false), rp, mode);
}

// O motivo mais perto do pixel entre `n` iguais numa elipse (rx, ry) em volta de `c`, a partir do ângulo `a0`. `aim`: 0
// em pé, 1 apontado para fora, −1 para dentro.
vec4 er_around(Hz h, vec2 c, float n, float a0, float rx, float ry, int id, int rp, int mode, int aim) {
	vec2 d = h.cw - c;
	float sec = TAU / n;
	float an = a0 + floor((ang(vec2(d.x, d.y * rx / max(ry, 1.0))) - a0) / sec + 0.5) * sec;
	vec2 dir = vec2(cos(an), sin(an));
	return er_put(h, gb_snap(c + dir * vec2(rx, ry)), aim == 0 ? BR_E : dir * float(aim), id, rp, mode);
}

// Borda do aviso em serrilha de folha: um traço em cada 4 sai 1 pixel de arte.
float er_jag(float m) {
	return mod(floor(m / (2.0 * PX)), 4.0) < 1.0 ? PX : 0.0;
}

vec4 er_warn(Hz h, EPal P, BC b, bool locked) {
	return e4_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, locked, b.sd > -PX && b.sd < PX * 2.0 ? er_jag(b.m) : 0.0);
}

// Contorno da área que fere: no aviso o serrilhado com a frente do tempo; no golpe o tracejado; no eco, nada.
vec4 er_base(Hz h, EPal P, BC b, bool locked) {
	if (b.warn) {
		return er_warn(h, P, b, locked);
	}
	if (!b.live) {
		return vec4(0.0);
	}
	return e4_rim(P, b.sd, h.cell, 1.0);
}

bool er_locked(Hz h) {
	return h.lock_t > 0.0 && h.tm >= h.tele - h.lock_t;
}

bool er_hot(BC b) {
	return b.u > 0.72 && mod(b.fr, 2.0) < 1.0;
}

// Estrela de estalo: cruz e diagonais de 1 pixel de arte, de raio `r` pixels, em `c`.
bool er_star(Hz h, vec2 c, float r) {
	vec2 q = abs(art_off(h.cw, c));
	return (q.x == 0.0 && q.y <= r) || (q.y == 0.0 && q.x <= r) || (q.x == q.y && q.x <= floor(r * 0.6));
}

// Vinha ondulada ao longo de +x, no referencial `o` (pixels de arte: ao longo, de través): onda de `amp` pixels e
// comprimento `wl`, fase `ph`, meia-espessura `w`. Devolve 0 nada, 1 contorno, 2 sombra, 3 meio, 4 luz.
int er_vine(vec2 o, float amp, float wl, float ph, float w) {
	float d = o.y - floor(amp * sin(o.x * TAU / wl + ph) + 0.5);
	if (abs(d) <= w) {
		return d < -w + 0.9 ? 4 : (d > w - 0.9 ? 2 : 3);
	}
	return abs(d) <= w + 1.0 ? 1 : 0;
}

vec4 er_vine_col(int lv, int rp) {
	if (lv == 0) {
		return vec4(0.0);
	}
	return vec4(lv == 1 ? ER_INK : ER_RAMP[rp * 5 + lv - 2], 1.0);
}

// --- Tangela ---

// Chicote de Vinha (duas linhas em X no jogador): na origem de cada linha brota o TUFO de vinhas azuis da Tangela. No
// aviso, a vinha-fantasma fina cresce pela faixa com a ponta em caracol na frente; no golpe o chicote grosso estala de
// uma vez (clarão no 1º quadro), ondulando, com folhas, riscos nas bordas e a estrela do estalo na ponta; depois a vinha
// recolhe para o tufo em pontilhado.
vec4 er_whip(Hz h, EPal P, BC b) {
	vec2 lp = h.lp;
	vec2 o = vec2(floor(lp.x / PX + 0.5), floor(lp.y / PX + 0.5));
	float hw = h.rad * 0.5;
	float len = h.len;
	float ph = h.ax.y * 4.0 + floor(b.fr / 2.0) * 0.9;
	if (lp.x < 40.0 && b.aft < 0.35) {
		vec4 t = er_put(h, gb_snap(h.o) - vec2(0.0, 6.0), BR_E, ES_TUFT, EP_VINE, b.warn ? (b.u < 0.25 ? 1 : (er_hot(b) ? 2 : 0)) : 0);
		if (t.a > 0.0) {
			return t;
		}
	}
	if (b.warn) {
		float front = max(44.0, len * min(1.0, b.u * 1.15));
		vec4 tp = er_put(h, gb_snap(br_w(h, vec2(front - 20.0, 0.0))), h.ax, ES_VTIP, EP_VINE, er_hot(b) ? 2 : 1);
		if (tp.a > 0.0) {
			return tp;
		}
		if (lp.x > 14.0 && lp.x < front - 48.0 && er_vine(o, 3.0, 28.0, ph, 0.0) >= 2 && mod(o.x - b.fr, 4.0) < 3.0) {
			return vec4(er_hot(b) ? P.w : P.c, 1.0);
		}
		return er_warn(h, P, b, false);
	}
	float pull = b.live ? 1.0 : clamp(1.0 - b.aft / 0.35, 0.0, 1.0); // no eco a vinha recolhe
	float tip = len * pull;
	if (b.live) {
		if (b.f < 2.0 && er_star(h, gb_snap(br_w(h, vec2(len - 6.0, 0.0))), b.f < 1.0 ? 9.0 : 6.0)) {
			return vec4(1.0);
		}
		vec4 tp = er_put(h, gb_snap(br_w(h, vec2(len - 22.0, 0.0))), h.ax, ES_VTIP, EP_VINE, b.f < 1.0 ? 2 : 0);
		if (tp.a > 0.0) {
			return tp;
		}
	}
	if (lp.x > 10.0 && lp.x < tip - (b.live ? 50.0 : 0.0)) {
		// folhas a cada 44 px, de um lado e do outro
		float kk = floor(lp.x / 44.0);
		float sd = mod(kk, 2.0) < 1.0 ? -1.0 : 1.0;
		vec4 lf = er_put(h, gb_snap(br_w(h, vec2((kk + 0.5) * 44.0, sd * 9.0))), normalize(h.ax * 0.7 + h.ay * sd), ES_LEAF_S, EP_LEAF, b.live ? 0 : 1);
		if (lf.a > 0.0 && (kk + 0.5) * 44.0 < tip - 30.0) {
			return lf;
		}
		int lv = er_vine(o, b.live ? (b.f < 1.0 ? 5.0 : 3.0) : 2.0, 28.0, ph, 1.0);
		if (lv > 0 && (b.live || bayer4(h.cell) < pull)) {
			return b.live && b.f < 1.0 && lv > 1 ? vec4(1.0) : er_vine_col(lv, EP_VINE);
		}
		// riscos do estalo nas duas bordas
		if (b.live && abs(abs(o.y) - (floor(hw / PX) - 2.0)) < 0.5 && mod(o.x + b.fr * 5.0, 14.0) < 8.0) {
			return vec4(P.m, 1.0);
		}
	}
	return er_base(h, P, b, false);
}

// Enredar (cela: anel de raio fixo com abertura, zona): a CERCA de duas vinhas trançadas, com folhas para dentro e para
// fora e a ponta em caracol nos dois lados da saída, marcada por divisas. No aviso a trança-fantasma cresce do fundo até
// a saída; no golpe as vinhas se mexem; depois murcham em pontilhado. `garden` (Jardim Furioso): a cerca dá botões no
// aviso, que abrem em flores rosa no golpe.
vec4 er_cage(Hz h, EPal P, BC b, bool garden) {
	float R = max(h.len, 30.0);
	float half_t = h.thick * 0.5;
	if (b.aft < 0.0 && br_exit(h, R - half_t - 6.0, R + half_t + 30.0, b.fr)) {
		return vec4(b.warn ? P.c : P.w, 1.0);
	}
	float dr = b.r - R;
	if (abs(dr) > half_t + 24.0) {
		return vec4(0.0);
	}
	float ag = h.extra + 4.0 / R; // onde a cerca acaba (a ponta fica rente à saída)
	float aa = abs(b.a);
	float grown = b.warn ? b.u * 1.3 : 1.0;
	bool shown = (PI - aa) / max(PI - ag, 0.01) < grown;
	float fade = b.aft < 0.0 ? 1.0 : clamp(1.0 - b.aft / 0.45, 0.0, 1.0);
	bool hot = b.warn && er_hot(b);
	if (b.aft < 0.0 && grown >= 1.0) {
		// pontas em caracol, uma de cada lado da saída
		float at = ag + 22.0 / R;
		vec2 hd = vec2(cos(at), sin(at));
		vec4 t1 = er_put(h, gb_snap(br_w(h, hd * R)), h.ax * hd.y - h.ay * hd.x, ES_VTIP, EP_VINE, b.warn ? (hot ? 2 : 1) : 0);
		if (t1.a > 0.0) {
			return t1;
		}
		vec2 td = vec2(hd.x, -hd.y);
		vec4 t2 = er_put(h, gb_snap(br_w(h, td * R)), -h.ax * td.y + h.ay * td.x, ES_VTIP, EP_VINE, b.warn ? (hot ? 2 : 1) : 0);
		if (t2.a > 0.0) {
			return t2;
		}
	}
	float circ = TAU * R / PX;
	float nw = max(4.0, floor(circ / 30.0));
	float wl = circ / nw;
	float sx = b.a * R / PX;
	if (shown && aa > ag + 50.0 / R) {
		// folhas (e flores, no jardim) nos nós da trança, alternando o lado
		float kk = floor(sx / wl + 0.5);
		float ak = kk * wl * PX / R;
		if (abs(ak) > ag + 56.0 / R && abs(ak) < PI - 8.0 / R) {
			float sd = mod(kk, 2.0) < 1.0 ? -1.0 : 1.0;
			vec2 rd = vec2(cos(ak), sin(ak));
			vec2 c = gb_snap(br_w(h, rd * (R + sd * (half_t * 0.5 + 5.0))));
			vec2 out_d = (h.ax * rd.x + h.ay * rd.y) * sd;
			vec4 s;
			if (garden && sd > 0.0) {
				s = b.warn ? er_put(h, c, BR_E, ES_BUD, EP_PINK, hot ? 2 : 0)
						: er_put(h, c - vec2(0.0, mod(kk + floor(b.fr / 3.0), 2.0) * PX), BR_E, ES_FLOWER, EP_PINK, b.live && b.f < 1.0 ? 2 : 0);
			} else {
				s = er_put(h, c, out_d, ES_LEAF_S, EP_LEAF, b.warn ? 1 : 0);
			}
			if (s.a > 0.0 && (b.aft < 0.0 || bayer4(h.cell) < fade)) {
				return s;
			}
		}
		// as duas vinhas da trança: a de cima troca a cada meia onda
		vec2 po = vec2(sx, floor(dr / PX + 0.5));
		float ph = b.live ? floor(b.fr / 3.0) * 0.7 : 0.0;
		float amp = max(2.0, half_t / PX - 4.0);
		bool a_top = cos(sx * TAU / wl + ph) > 0.0;
		int la = er_vine(po, amp, wl, ph, 1.0);
		int lb = er_vine(po, amp, wl, ph + PI, 1.0);
		int lv = a_top ? (la > 0 ? la : lb) : (lb > 0 ? lb : la);
		if (lv > 0) {
			if (b.warn) {
				if (lv == 1 || bayer2(h.cell) < 0.5) {
					return vec4(lv == 1 ? (hot ? P.w : P.c) : ER_RAMP[EP_VINE * 5 + 1], 1.0);
				}
			} else if (b.live) {
				return b.f < 1.0 && lv > 1 ? vec4(1.0) : er_vine_col(lv, EP_VINE);
			} else if (bayer4(h.cell) < fade) {
				return vec4(lv == 1 ? ER_INK : P.d, 1.0);
			}
		}
	}
	return er_base(h, P, b, false);
}

// Fotossíntese, o canal (círculo de dano 0 em volta do corpo, só desenho: não tem contorno de aviso porque não fere; o
// GymMon manda a altura do meio do corpo em `h.len` e o raio dele em `h.thick`): o SOL em cima da Tangela, três fachos de
// luz que descem, o aro dourado que pulsa em volta do corpo cada vez mais rápido, brilhos que acendem nela e cruzes
// verdes que sobem. No fim, se o canal completou, o clarão e o anel de cruzes; se foi quebrado (`lock_t` = 1), o sol
// apaga em brilhos azulados.
vec4 er_glow(Hz h, BC b) {
	float br = max(h.thick, 14.0);
	vec2 c = gb_snap(h.o - vec2(0.0, h.len)) + vec2(1.0);
	vec2 q = art_off(h.cw, c);
	float r = length(h.cw - c);
	vec2 sun = c - vec2(0.0, br + 28.0);
	if (!b.warn) {
		if (b.aft < 0.0) {
			return vec4(0.0);
		}
		if (h.lock_t > 0.5) {
			return er_around(h, sun, 6.0, 0.3, 10.0 + b.aft * 50.0, 10.0 + b.aft * 50.0, ES_SPARK_S, EP_VINE, 0, 0);
		}
		if (abs(r - (br + b.aft * 130.0)) < PX && fract((h.cell.x + h.cell.y) / 6.0) < 0.6) {
			return vec4(ER_RAMP[EP_HEAL * 5 + 2], 1.0);
		}
		return er_around(h, c, 6.0, 0.5, br + 6.0 + b.aft * 70.0, br + 6.0 + b.aft * 70.0, b.aft < 0.3 ? ES_CROSS : ES_SPARK, EP_HEAL, 0, 0);
	}
	if (r > h.rad + 10.0 && h.cw.y > sun.y - 30.0) {
		return vec4(0.0);
	}
	float beat = b.u < 0.5 ? 6.0 : (b.u < 0.8 ? 4.0 : 2.0);
	bool lit = mod(b.fr, beat) < beat * 0.5;
	vec4 s = er_put(h, sun, BR_E, mod(floor(b.fr / 3.0), 2.0) < 1.0 ? ES_SUN_A : ES_SUN_B, EP_SUN, lit && b.u > 0.5 ? 2 : 0);
	if (s.a > 0.0) {
		return s;
	}
	// fachos de luz: três colunas tracejadas que descem do sol até o corpo
	float top = -(br + 14.0) / PX;
	if (q.y > top && q.y < -br / PX * 0.5 && (q.x == 0.0 || abs(q.x) == 6.0) && mod(q.y - b.fr, 5.0) < 3.0) {
		return vec4(q.x == 0.0 ? vec3(1.0) : ER_RAMP[EP_SUN * 5 + 1], 1.0);
	}
	// brilhos que acendem no corpo
	for (int k = 0; k < 2; k++) {
		float slot = floor(b.fr / 3.0) + float(k) * 5.0;
		vec2 at = c + (vec2(h21(vec2(slot, 1.3)), h21(vec2(slot, 4.1))) - 0.5) * br * 1.5;
		vec4 sp = er_put(h, gb_snap(at), BR_E, mod(b.fr, 3.0) < 1.0 ? ES_SPARK_S : ES_SPARK, EP_SUN, 0);
		if (sp.a > 0.0) {
			return sp;
		}
	}
	// o aro que pulsa em volta do corpo
	float rr = br + 4.0 + (lit ? 4.0 : 0.0);
	float wa = ang(h.cw - c);
	if (abs(r - rr) < PX && fract(wa * rr / 12.0 + b.fr * 0.08) < 0.6) {
		return vec4(lit ? vec3(1.0) : ER_RAMP[EP_SUN * 5 + 1], 1.0);
	}
	if (r >= rr + PX && r < rr + PX * 2.0 && fract(wa * rr / 12.0 + b.fr * 0.08) < 0.6) {
		return vec4(ER_INK, 1.0);
	}
	// cruzes da cura que sobem
	for (int k = 0; k < 3; k++) {
		float fk = float(k);
		float life = fract(b.tq * 0.9 + fk * 0.37);
		float x = (fk - 1.0) * (br + 10.0) + (mod(floor(b.tq * 0.9 + fk * 0.37), 2.0) < 1.0 ? 8.0 : -8.0);
		vec4 cr = er_put(h, gb_snap(c + vec2(x, 24.0 - life * 56.0)), BR_E, ES_CROSS, EP_HEAL, life > 0.75 ? 1 : 0);
		if (cr.a > 0.0) {
			return cr;
		}
	}
	return vec4(0.0);
}

// --- Victreebel ---

// Folha Navalha (salvas de bolas): a FOLHA que gira, um oitavo de volta por quadro (duas células × quatro quartos), com
// dois cortes em meia-lua atrás. No aviso, a folha-fantasma gira devagar no lugar com o rumo pontilhado; no fim, lascas.
vec4 er_leaf(Hz h, EPal P, BC b) {
	vec2 c = gb_snap(h.o);
	float st = mod((b.warn ? floor(b.fr / 2.0) : b.fr) + floor(h.seed * 3.0), 8.0); // cada folha num ponto do giro
	float qt = floor(st / 2.0);
	vec2 dq = qt < 1.0 ? vec2(1.0, 0.0) : (qt < 2.0 ? vec2(0.0, 1.0) : (qt < 3.0 ? vec2(-1.0, 0.0) : vec2(0.0, -1.0)));
	int id = mod(st, 2.0) < 1.0 ? ES_LEAF : ES_LEAF_B;
	if (b.warn) {
		vec4 g = er_put(h, c, dq, id, EP_LEAF, er_hot(b) ? 2 : 1);
		if (g.a > 0.0) {
			return g;
		}
		if (h.lp.x > 16.0 && h.lp.x < 16.0 + 70.0 * b.u && abs(h.lp.y) < PX && fract((h.lp.x - b.tq * 40.0) / 10.0) < 0.5) {
			return vec4(er_hot(b) ? P.w : P.c, 1.0);
		}
		return vec4(0.0);
	}
	if (b.aft >= 0.0) {
		float rr = 4.0 + b.aft * 46.0;
		return er_around(h, c, 3.0, h.seed, rr, rr, b.aft < 0.2 ? ES_LEAF_S : ES_SPARK_S, EP_LEAF, 0, 1);
	}
	vec4 s = er_put(h, c, dq, id, EP_LEAF, 0);
	if (s.a > 0.0) {
		return s;
	}
	// cortes: duas meias-luas finas atrás da folha
	vec2 o = h.lp / PX;
	for (int k = 0; k < 2; k++) {
		float fk = float(k);
		float x = o.x + 9.0 + 5.0 * fk - o.y * o.y / 7.0;
		if (abs(o.y) <= 5.5 - 2.0 * fk && abs(x) <= 0.75) {
			return vec4(k == 0 ? vec3(1.0) : P.m, 1.0);
		}
	}
	return vec4(0.0);
}

// Ácido (círculo no jogador; o quad vai do corpo ao alvo: `ax` aponta do Victreebel para o círculo, `len` é a distância
// e `thick` a altura da boca): no aviso, bolhas na BOCA, e a bola de lodo roxo sai dela e voa em arco até a sombra que
// cresce no alvo, pingando; no golpe estoura num clarão, abre o respingo e as gotas voam; no eco o respingo desmancha em
// fumaça roxa (a poça que fica é a EK_POOL).
vec4 er_acid(Hz h, EPal P, BC b) {
	vec2 mouth = h.o - h.ax * h.len - vec2(0.0, h.thick);
	vec2 land = h.o - vec2(0.0, 10.0);
	if (b.warn) {
		if (b.u < 0.3) {
			vec4 bb = er_put(h, gb_snap(mouth - vec2(0.0, 4.0)), BR_E, G_BUB0 + int(min(2.0, floor(b.u / 0.1))), EP_ACID, 0);
			if (bb.a > 0.0) {
				return bb;
			}
		} else {
			for (int k = 0; k < 3; k++) {
				float q = clamp((b.u - 0.3) / 0.7 - 0.09 * float(k), 0.0, 1.0);
				vec2 at = gb_snap(mix(mouth, land, q) - vec2(0.0, sin(q * PI) * 56.0));
				vec4 g = er_put(h, at, BR_E, k == 0 ? G_SLUDGE : G_DROP, EP_ACID, k == 0 && er_hot(b) ? 2 : 0);
				if (g.a > 0.0 && q > 0.0) {
					return g;
				}
			}
		}
		vec4 sh = ag_shadow(h, h.o, h.rad * (0.3 + 0.5 * b.u), false);
		if (sh.a > 0.0) {
			return sh;
		}
		return er_warn(h, P, b, false);
	}
	if (b.f < 1.0) {
		vec4 s = er_put(h, gb_snap(land), BR_E, G_SLUDGE, EP_ACID, 2);
		if (s.a > 0.0) {
			return s;
		}
	}
	float age = b.sq;
	if (age < 0.5) {
		float q = age / 0.5;
		float rr = h.rad * (0.5 + 0.7 * q);
		vec4 d = er_around(h, h.o - vec2(0.0, floor(sin(q * PI) * 10.0) * PX), 7.0, h.seed, rr, rr, G_DROP, EP_ACID, 0, 0);
		if (d.a > 0.0) {
			return d;
		}
	}
	if (b.aft > 0.1) {
		vec4 pf = er_around(h, h.o - vec2(0.0, b.aft * 40.0), 4.0, h.seed + 0.6, h.rad * 0.5, h.rad * 0.4, G_PUFF0 + (b.aft < 0.28 ? 1 : 2), EP_ACID, 0, 0);
		if (pf.a > 0.0) {
			return pf;
		}
	}
	if (b.aft < 0.0 || bayer4(h.cell) > b.aft / 0.45) {
		vec4 sp = er_put(h, gb_snap(h.o), BR_E, G_SPLAT0 + (age < 0.17 ? 0 : 1), EP_ACID, 0);
		if (sp.a > 0.0) {
			return sp;
		}
	}
	return er_base(h, P, b, false);
}

// Sucção (vórtice no corpo, zona que puxa; o GymMon manda a altura da boca em `h.len`): a BOCA do Victreebel aberta, de
// presas, em cima dele. No aviso ela surge em fantasma e firma, e divisas correm para dentro pelos oito raios; no golpe a
// boca treme, três braços de espiral giram para dentro e folhas são puxadas em roda; depois a boca fecha em fumaça.
vec4 er_suck(Hz h, EPal P, BC b) {
	float R = h.rad;
	vec2 c = gb_snap(h.o - vec2(0.0, h.len));
	if (b.aft < 0.2) {
		int mode = b.warn ? (b.u < 0.35 ? 1 : (er_hot(b) ? 2 : 0)) : (b.live ? (b.f < 1.0 ? 2 : 0) : 1);
		vec4 m = er_put(h, c + (b.live && mod(b.fr, 2.0) < 1.0 ? vec2(0.0, PX) : vec2(0.0)), BR_E, ES_MAW, EP_MAW, mode);
		if (m.a > 0.0) {
			return m;
		}
	}
	float wa = ang(h.rel);
	if (b.warn) {
		vec4 acc = er_warn(h, P, b, false);
		if (acc.a > 0.0 || b.sd >= 0.0) {
			return acc;
		}
		float sec = TAU / 8.0;
		float ak = floor(wa / sec + 0.5) * sec;
		vec2 po = vec2(floor(b.r / PX), floor(atan(sin(wa - ak), cos(wa - ak)) * b.r / PX + 0.5));
		if (b.r > 56.0 && b.r < R - 8.0 && abs(po.y) <= 3.0 && br_chev(vec2(mod(-po.x - b.fr * 2.0, 14.0), po.y), 9.0, 3.0)) {
			return vec4(er_hot(b) ? P.w : P.c, 1.0);
		}
		return acc;
	}
	if (b.aft >= 0.0) {
		return er_around(h, c - vec2(0.0, b.aft * 30.0), 3.0, 0.5, 26.0, 16.0, G_PUFF0 + (b.aft < 0.15 ? 0 : (b.aft < 0.3 ? 1 : 2)), EP_LEAF, 0, 0);
	}
	if (b.r > R + 4.0) {
		return vec4(0.0);
	}
	// folhas puxadas: duas rodas que fecham girando
	for (int k = 0; k < 2; k++) {
		float q = fract(b.tq * 0.9 + float(k) * 0.5);
		float rr = 36.0 + (R - 40.0) * (1.0 - q);
		vec4 lf = er_around(h, h.o, 5.0, h.seed + q * 2.6 + float(k) * 0.6, rr, rr * 0.9, ES_LEAF_S, EP_LEAF, 0, -1);
		if (lf.a > 0.0) {
			return lf;
		}
	}
	vec4 rim = e4_rim(P, b.sd, h.cell, 1.0);
	if (rim.a > 0.0 || b.sd >= 0.0) {
		return rim;
	}
	// espiral: três braços tracejados que giram, com o traço correndo para o centro
	if (b.r > 40.0) {
		float turn = (wa + b.r * 0.03 + b.fr * 0.26) * 3.0 / TAU;
		float da = (fract(turn + 0.5) - 0.5) * TAU / 3.0 * b.r;
		if (abs(da) < PX * 2.6 && mod(floor(b.r / PX) + b.fr * 3.0, 11.0) < 8.0) {
			return vec4(abs(da) < PX * 1.6 ? (b.r < R * 0.55 ? vec3(1.0) : P.m) : ER_INK, 1.0);
		}
	}
	return vec4(0.0);
}

// --- Vileplume ---

// Dança das Pétalas (três linhas que giram em volta do corpo, zona): cada braço é uma FILEIRA DE PÉTALAS do Vileplume
// (vermelhas, de pintas brancas) que correm para fora tombando (dois quadros), com brilhos do lado de trás do giro. No
// aviso as pétalas-fantasma aparecem do corpo para a ponta e duas divisas na ponta mostram para que lado gira; no eco
// as pétalas somem em pontilhado.
vec4 er_petal(Hz h, EPal P, BC b) {
	vec2 lp = h.lp;
	vec2 o = vec2(floor(lp.x / PX + 0.5), floor(lp.y / PX + 0.5));
	float hw = h.rad * 0.5;
	float len = h.len;
	float sgn = h.spin < 0.0 ? -1.0 : 1.0;
	float flow = b.warn ? 0.0 : b.fr * 6.0;
	float sp = 34.0;
	float kk = floor((lp.x - flow) / sp + 0.5);
	float cx = kk * sp + flow;
	float fade = b.aft < 0.0 ? 1.0 : clamp(1.0 - b.aft / 0.45, 0.0, 1.0);
	if (cx > 30.0 && cx < len - 8.0 && (!b.warn || cx < len * (0.25 + b.u)) && (b.aft < 0.0 || bayer4(h.cell) < fade)) {
		float wob = mod(kk + floor(b.fr / 3.0), 2.0) < 1.0 ? 4.0 : -4.0;
		int id = mod(kk + floor(b.fr / 2.0), 2.0) < 1.0 ? ES_PETAL_A : ES_PETAL_B;
		vec4 p = er_put(h, gb_snap(br_w(h, vec2(cx, wob))), normalize(h.ax + h.ay * sgn * 0.7), id, EP_PETAL,
				b.warn ? (er_hot(b) ? 2 : 1) : (b.live && b.f < 1.0 ? 2 : 0));
		if (p.a > 0.0) {
			return p;
		}
	}
	if (b.warn) {
		// para que lado gira: duas divisas ao lado da ponta
		vec2 t = vec2(o.y * sgn - floor(hw / PX) - mod(b.fr, 4.0), o.x - floor((len - 14.0) / PX));
		if (br_chev(t, 5.0, 3.0) || br_chev(t, 9.0, 3.0)) {
			return vec4(er_hot(b) ? P.w : P.c, 1.0);
		}
		return er_warn(h, P, b, false);
	}
	if (b.live && lp.x > 24.0 && lp.x < len) {
		// brilhos do lado de trás do giro
		float back = -o.y * sgn;
		if (back == floor(hw / PX) + 2.0 && mod(o.x + b.fr * 2.0, 9.0) < 2.0) {
			return vec4(ER_RAMP[EP_PETAL * 5 + 3], 1.0);
		}
		if (back == floor(hw / PX) + 5.0 && mod(o.x + b.fr * 3.0 + 4.0, 13.0) < 2.0) {
			return vec4(ER_RAMP[EP_PETAL * 5 + 2], 1.0);
		}
	}
	return er_base(h, P, b, false);
}

// Pó Paralisante (zonas que andam devagar e deixam lento): a NUVEM DE PÓ laranja, de borda em gomos com contorno ameixa
// (a medida do círculo que fere: os gomos nunca passam dele), tufos por dentro, grãos e brilhos de quatro pontas que
// piscam (a paralisia). No aviso, grãos caem dentro do contorno; no fim a nuvem desmancha em pontilhado e tufos sobem.
// A nuvem de pólen da arena é amarela, lisa e sem contorno.
vec4 er_spore(Hz h, EPal P, BC b) {
	float R = h.rad;
	float wa = ang(h.rel);
	if (b.warn) {
		for (int k = 0; k < 3; k++) {
			float fk = float(k);
			float q = fract(b.tq * 1.6 + fk * 0.37);
			vec4 s = er_put(h, gb_snap(h.o + vec2((fk - 1.0) * R * 0.45, -R * 0.8 + q * R)), BR_E, q < 0.5 ? ES_SPARK_S : ES_SPARK, EP_SPORE, 0);
			if (s.a > 0.0) {
				return s;
			}
		}
		return er_warn(h, P, b, false);
	}
	if (b.aft >= 0.0) {
		vec4 pf = er_around(h, h.o - vec2(0.0, b.aft * 36.0), 5.0, h.seed, R * 0.6, R * 0.5, G_PUFF0 + (b.aft < 0.2 ? 1 : 2), EP_SPORE, 0, 0);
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
	// brilhos que piscam (a paralisia): três de cada vez, em pontos sorteados
	for (int k = 0; k < 3; k++) {
		float slot = floor((b.fr + float(k) * 2.0) / 6.0) + float(k) * 7.0;
		float ph = mod(b.fr + float(k) * 2.0, 6.0);
		vec2 at = h.o + (vec2(h21(vec2(slot, 1.3 + h.seed)), h21(vec2(slot, 4.1 + h.seed))) - 0.5) * R * 1.1;
		vec4 sp = er_put(h, gb_snap(at), BR_E, ph < 2.0 || ph >= 4.0 ? ES_SPARK_S : ES_SPARK, EP_SPORE, ph >= 2.0 && ph < 4.0 ? 0 : 2);
		if (sp.a > 0.0) {
			return sp;
		}
	}
	// borda em gomos
	float nb = max(6.0, floor(TAU * R / 24.0));
	float edge = R - 6.0 + 6.0 * abs(sin(wa * nb * 0.5 + h.seed));
	float sd = b.r - edge;
	if (sd >= 0.0 && sd < PX) {
		return vec4(ER_INK, 1.0);
	}
	bool top = h.rel.y < -R * 0.2;
	if (sd < 0.0 && sd >= -PX) {
		return vec4(ER_RAMP[EP_SPORE * 5 + (top ? 3 : 1)], 1.0);
	}
	if (sd < -PX && sd >= -PX * 2.0) {
		return top ? vec4(ER_RAMP[EP_SPORE * 5 + 2], 1.0) : (fract(wa * R / 10.0) < 0.6 ? vec4(ER_RAMP[EP_SPORE * 5], 1.0) : vec4(0.0));
	}
	if (sd > 0.0) {
		return vec4(0.0);
	}
	// tufos por dentro, que balançam
	vec4 pf = er_around(h, h.o - vec2(0.0, mod(floor(b.fr / 4.0), 2.0) * PX), 3.0, h.seed + 0.7, R * 0.5, R * 0.42, G_PUFF0, EP_SPORE, 0, 0);
	if (pf.a > 0.0) {
		return pf;
	}
	// grãos que caem devagar
	vec2 g = floor(h.rel / PX) + vec2(0.0, -floor(b.fr / 2.0));
	if (mod(g.x, 5.0) == 0.0 && mod(g.y + floor(h21(vec2(g.x, 2.0)) * 9.0), 9.0) < 1.0) {
		return vec4(ER_RAMP[EP_SPORE * 5 + 2], 1.0);
	}
	return bayer4(h.cell) < 0.06 ? vec4(ER_RAMP[EP_SPORE * 5 + 1], 0.9) : vec4(0.0);
}

// Raio Solar (linha que mira e trava; o GymMon manda a altura da flor em `h.thick`): no aviso longo, o SOL nasce em
// cima da FLOR e cresce em três tamanhos enquanto brilhos chegam de fora, com o fio-guia tracejado e os colchetes; no
// golpe o feixe enche a faixa em 2 quadros: fio branco no meio, traços brancos que correm, pulsos dourados em divisa e a
// borda tracejada na largura que fere, com a estrela na ponta; depois fica o fio pontilhado e brilhos que sobem.
// `garden` (Jardim Furioso): pétalas correm pelas duas bordas do feixe.
vec4 er_solar(Hz h, EPal P, BC b, bool garden) {
	vec2 lp = h.lp;
	vec2 o = vec2(floor(lp.x / PX + 0.5), floor(lp.y / PX + 0.5));
	float hw = h.rad * 0.5;
	float len = h.len;
	bool locked = er_locked(h);
	vec2 src = gb_snap(h.o - vec2(0.0, max(h.thick - 14.0, 0.0)));
	bool alt = mod(floor(b.fr / 2.0), 2.0) < 1.0;
	if (b.warn) {
		float st = floor(b.u * 4.0);
		bool hot = (locked || b.u > 0.72) && mod(b.fr, 2.0) < 1.0;
		int id = st < 1.0 ? ES_SPARK : (st < 2.0 ? (alt ? ES_SUN_A : ES_SUN_B) : (alt ? ES_SUN_L_A : ES_SUN_L_B));
		vec4 s = er_put(h, src, BR_E, id, EP_SUN, hot ? 2 : 0);
		if (s.a > 0.0) {
			return s;
		}
		float q = fract(b.tq * 2.0);
		float rr = 70.0 - 46.0 * q;
		vec4 sp = er_around(h, src, 6.0, b.fr * 0.21, rr, rr, q < 0.5 ? ES_SPARK_S : ES_SPARK, EP_SUN, 0, 0);
		if (sp.a > 0.0) {
			return sp;
		}
		if (lp.x > 30.0 && lp.x < len - 4.0 && o.y == 0.0 && mod(o.x - b.fr * 3.0, 12.0) < 6.0) {
			return vec4(hot ? P.w : P.c, 1.0);
		}
		if (h.lock_t > 0.0 && warn_brackets(lp, hw, h.len, b.tq, h.tele, h.lock_t)) {
			return vec4(P.d, 1.0);
		}
		return er_warn(h, P, b, locked);
	}
	float hx = len * (b.live ? min(1.0, (b.f + 1.0) / 2.0) : 1.0);
	float ay = abs(o.y);
	float wy = floor(hw / PX);
	if (b.live) {
		vec4 s = er_put(h, src, BR_E, alt ? ES_SUN_L_A : ES_SUN_L_B, EP_SUN, b.f < 2.0 ? 2 : 0);
		if (s.a > 0.0) {
			return s;
		}
		if (er_star(h, gb_snap(br_w(h, vec2(hx, 0.0))), 9.0)) {
			return vec4(1.0);
		}
		if (garden && lp.x > 30.0 && lp.x < hx) {
			float kk = floor((lp.x - b.fr * 8.0) / 64.0 + 0.5);
			float sd = mod(kk, 2.0) < 1.0 ? -1.0 : 1.0;
			vec4 p = er_put(h, gb_snap(br_w(h, vec2(kk * 64.0 + b.fr * 8.0, sd * (hw + 8.0)))), h.ax, mod(kk + b.fr, 2.0) < 1.0 ? ES_PETAL_A : ES_PETAL_B, EP_PETAL, 0);
			if (p.a > 0.0) {
				return p;
			}
		}
	}
	if (lp.x > 6.0 && lp.x < hx && ay <= wy) {
		if (b.live) {
			if (ay == wy) {
				return mod(o.x, 6.0) < 4.0 ? vec4(ER_INK, 1.0) : vec4(0.0);
			}
			if (b.f < 1.0) {
				return bayer2(h.cell) < 0.5 || ay < 2.0 ? vec4(1.0) : vec4(0.0); // clarão em xadrez: o chão aparece
			}
			if (ay >= wy - 2.0) {
				return vec4(ER_RAMP[EP_SUN * 5 + (ay == wy - 1.0 ? 0 : 1)], 1.0);
			}
			if (ay < 1.0) {
				return vec4(1.0);
			}
			if (ay <= wy * 0.34) {
				return mod(o.x - b.fr * 9.0 + ay * 2.0, 11.0) < 7.0 ? vec4(1.0) : vec4(0.0);
			}
			if (mod(o.x - b.fr * 7.0 + ay, 16.0) < 3.0) {
				return vec4(ER_RAMP[EP_SUN * 5 + 2], 1.0);
			}
			return bayer4(h.cell) < 0.14 ? vec4(ER_RAMP[EP_SUN * 5 + 1], 1.0) : vec4(0.0);
		}
		if (ay < 1.0 && mod(o.x, 5.0) < 3.0 && bayer4(h.cell) > b.aft / 0.4) {
			return vec4(ER_RAMP[EP_SUN * 5 + 2], 1.0);
		}
		float kk = floor(lp.x / 60.0);
		vec4 sp = er_put(h, gb_snap(br_w(h, vec2((kk + 0.5) * 60.0, mod(kk, 2.0) < 1.0 ? -8.0 : 8.0)) - vec2(0.0, b.aft * 40.0)), BR_E, b.aft < 0.2 ? ES_SPARK : ES_SPARK_S, EP_SUN, 0);
		if (sp.a > 0.0) {
			return sp;
		}
	}
	return er_base(h, P, b, false);
}

vec4 gym_erika(Hz h, int n) {
	float r = length(h.lp);
	if (h.kind == K_RING && abs(r - h.len) > h.thick * 0.5 + 40.0 && !(h.lp.x > 0.0 && abs(h.lp.y) < 10.0)) {
		// cerca: o quad é o quadrado do raio e só a coroa do anel (e a saída) tem desenho
		return vec4(0.0);
	}
	EPal P = er_pal(n == EK_ACID || n == EK_POOL ? 1 : 0);
	BC b = e4_bc(h, r);
	if (n == EK_WHIP) {
		return er_whip(h, P, b);
	}
	if (n == EK_CAGE || n == EK_GCAGE) {
		return er_cage(h, P, b, n == EK_GCAGE);
	}
	if (n == EK_GLOW) {
		return er_glow(h, b);
	}
	if (n == EK_LEAF) {
		return er_leaf(h, P, b);
	}
	if (n == EK_ACID) {
		return er_acid(h, P, b);
	}
	if (n == EK_POOL) {
		return ag_puddle(h, P, b, R_SLUDGE, false);
	}
	if (n == EK_SUCK) {
		return er_suck(h, P, b);
	}
	if (n == EK_PETAL) {
		return er_petal(h, P, b);
	}
	if (n == EK_SPORE) {
		return er_spore(h, P, b);
	}
	if (n == EK_SOLAR || n == EK_GBEAM) {
		return er_solar(h, P, b, n == EK_GBEAM);
	}
	return sk_basic(h);
}
