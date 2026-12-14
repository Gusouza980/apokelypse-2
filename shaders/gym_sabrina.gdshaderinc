// Skins dos golpes da Sabrina (plano 2026-12-14-lideres-padrao-elite, fatia Sa1v), no método que o dono aprovou no Brock.
// Incluído por shaders/gym_hazard_sabrina.gdshader depois de elite_common, elite_bruno, gym_brock, elite_agatha e
// gym_koga: servem aqui sem cópia as peças sem atlas do Bruno (divisas, saída do anel), o gb_snap do Brock, a sombra da
// Agatha (`ag_shadow`) e, do Koga, o Raio Psíquico inteiro (`kg_psy`: os aros que correm pelo feixe), o aviso, o
// contorno e a borda em gomos. A ordem SB_* é a de GymMon.E4_SKINS[GymMon.SABRINA]
// (n = skin − SK_E4_0 − 9 × E4_PER_STAGE).
//
// Cada golpe é um DESENHO reconhecível em três tempos (aviso com o que vem, golpe, eco), na grade de arte (PX = 2), a 12
// quadros por segundo, sem área cheia:
//   Kadabra  — Raio Psíquico: a COLHER em pé que ENTORTA enquanto carrega, e os aros do feixe; Teletransporte: o corpo se
//              desmancha em fios que sobem, remonta no ponto de chegada e solta três arcos; Cinese: COLHERES que giram
//              em volta dele e saem rodopiando; Previsão: o RELÓGIO no chão com o ponteiro que dá a volta e a coluna de
//              luz que cai na hora marcada.
//   Mr. Mime — Parede Invisível: o vidro com as MÃOS ESPALMADAS que batem nele uma a uma; Confusão: a mão que empurra,
//              os arcos que correm até o alvo e a espiral com estrelas tontas; Espelho: a moldura oval em volta de cada
//              imagem, com o reflexo que passa; Cena Muda: a parede e a MÃO GIGANTE que desce espalmada.
//   Venomoth — Feixe Sinal: duas ondas em ziguezague (verde e rosa) trançadas, com as setas de para onde varre; Pó do
//              Sono: a nuvem azulada de borda em gomos com os Z que sobem; Zumbido: arcos de som que tremem; Dança
//              Trêmula: as escamas em roda e os arcos do tremor dos dois lados do corpo.
//   Alakazam — Onda Mental: as DUAS colheres que entortam e o anel de três fios que ondulam; Colheres: a salva de
//              colheres retas com risco dourado; Recuperação: as cruzes que sobem e o aro que fecha; Sala dos Truques: a
//              parede de ladrilhos que trocam de cor e fecha a sala; Profecia: as marcas com o OLHO, o salto e a onda,
//              em laranja.
// O salão de Saffron é escuro, com portais e a linha ROSA da mecânica: aqui todo desenho tem contorno quase preto, o aviso
// é DOURADO (ciano no Mr. Mime, verde na Venomoth, laranja na Profecia) e o rosa só aparece como acento dentro de um
// desenho com contorno. O atlas (assets/vfx/gym_sabrina_motifs.png, tools/make_gym_sabrina_motifs.py) repete as células
// do Koga e acrescenta as SS_*. Nenhum desenho usa a tinta do perigo: o golpe repetido pelas imagens do Espelho sai
// idêntico ao do verdadeiro, nascendo na imagem.

const int SB_BEAM = 0;
const int SB_TELE = 1;
const int SB_VANISH = 2;
const int SB_KINESIS = 3;
const int SB_MARK = 4;
const int SB_WALL = 5;
const int SB_CONF = 6;
const int SB_MIRROR = 7;
const int SB_MIMEHIT = 8;
const int SB_SIGNAL = 9;
const int SB_SLEEP = 10;
const int SB_BUZZ = 11;
const int SB_QUIVER = 12;
const int SB_WAVE = 13;
const int SB_VOLLEY = 14;
const int SB_RECOVER = 15;
const int SB_ROOM = 16;
const int SB_PMARK = 17;
const int SB_PTELE = 18;
const int SB_PWAVE = 19;

const int SS_SPOON = 59;
const int SS_SPOON_U0 = 60;
const int SS_HAND = 63;
const int SS_HAND_L = 64;
const int SS_CLOCK = 65;
const int SS_SHARD = 66;
const int SS_ZED = 67;
const int SS_PLUS = 68;
const int SS_MIRROR = 69;
const int SS_BUZZ = 70;

// Rampas: sombra, meio, luz (índices 2..4 do atlas), acento A (6) e acento B (7).
const int SP_SPOON = 0;
const int SP_PSI = 1;
const int SP_GLOVE = 2;
const int SP_GLASS = 3;
const int SP_GOLD = 4;
const int SP_BUG = 5;
const int SP_SLEEP = 6;
const int SP_HEAL = 7;
const int SP_FIRE = 8;
const vec3 SB_RAMP[45] = vec3[45](
	vec3(0.42, 0.46, 0.62), vec3(0.80, 0.85, 0.95), vec3(1.0, 1.0, 1.0), vec3(1.0, 0.84, 0.26), vec3(0.66, 0.40, 1.0), // colher (prata)
	vec3(0.36, 0.16, 0.68), vec3(0.66, 0.42, 1.0), vec3(0.89, 0.78, 1.0), vec3(0.40, 0.95, 1.0), vec3(1.0, 0.84, 0.26), // força psíquica
	vec3(0.58, 0.64, 0.84), vec3(0.93, 0.95, 1.0), vec3(1.0, 1.0, 1.0), vec3(1.0, 0.50, 0.62), vec3(0.40, 0.95, 1.0), // luva do Mr. Mime
	vec3(0.18, 0.48, 0.70), vec3(0.45, 0.86, 1.0), vec3(0.86, 1.0, 1.0), vec3(1.0, 1.0, 1.0), vec3(1.0, 0.84, 0.26), // vidro
	vec3(0.62, 0.40, 0.08), vec3(0.98, 0.78, 0.20), vec3(1.0, 0.95, 0.60), vec3(1.0, 1.0, 1.0), vec3(0.66, 0.40, 1.0), // ouro
	vec3(0.14, 0.44, 0.14), vec3(0.50, 0.92, 0.30), vec3(0.86, 1.0, 0.62), vec3(1.0, 0.42, 0.66), vec3(1.0, 1.0, 0.62), // inseto
	vec3(0.16, 0.34, 0.60), vec3(0.44, 0.74, 0.94), vec3(0.84, 0.96, 1.0), vec3(1.0, 1.0, 1.0), vec3(0.66, 0.40, 1.0), // pó do sono
	vec3(0.12, 0.50, 0.30), vec3(0.40, 0.95, 0.56), vec3(0.84, 1.0, 0.88), vec3(1.0, 1.0, 1.0), vec3(1.0, 0.84, 0.26), // cura
	vec3(0.70, 0.22, 0.06), vec3(1.0, 0.56, 0.14), vec3(1.0, 0.88, 0.50), vec3(1.0, 1.0, 1.0), vec3(1.0, 0.84, 0.26)); // Profecia

const vec3 SB_INK = vec3(0.07, 0.03, 0.12);

// Paleta do aviso: 0 Kadabra e Alakazam (dourado), 1 Mr. Mime (ciano), 2 Venomoth (verde), 3 Profecia (laranja).
EPal sb_pal(int ty) {
	EPal P;
	P.o = SB_INK;
	P.d = vec3(0.22, 0.10, 0.36);
	P.m = vec3(0.80, 0.66, 0.30);
	P.c = vec3(1.0, 0.84, 0.24);
	P.w = vec3(1.0, 1.0, 0.86);
	P.a1 = vec3(0.66, 0.42, 1.0);
	P.a2 = vec3(0.40, 0.95, 1.0);
	if (ty == 1) {
		P.m = vec3(0.36, 0.64, 0.82);
		P.c = vec3(0.45, 0.92, 1.0);
		P.w = vec3(1.0);
	} else if (ty == 2) {
		P.d = vec3(0.10, 0.26, 0.14);
		P.m = vec3(0.46, 0.74, 0.30);
		P.c = vec3(0.64, 1.0, 0.34);
		P.w = vec3(0.96, 1.0, 0.82);
	} else if (ty == 3) {
		P.d = vec3(0.36, 0.10, 0.06);
		P.m = vec3(0.86, 0.46, 0.16);
		P.c = vec3(1.0, 0.58, 0.16);
		P.w = vec3(1.0, 1.0, 0.86);
	}
	return P;
}

// Cor do índice `ix` na rampa `rp`. Modo 0 cheio; 1 fantasma (contorno inteiro e miolo em xadrez); 2 clarão.
vec4 sb_ink(Hz h, int ix, int rp, int mode) {
	if (ix == 0) {
		return vec4(0.0);
	}
	if (ix == 1) {
		return vec4(SB_INK, 1.0);
	}
	if (mode == 1) {
		return bayer2(h.cell) < 0.5 ? vec4(SB_RAMP[rp * 5 + 1], 1.0) : vec4(0.0);
	}
	if (mode == 2) {
		return vec4(ix == 2 ? SB_RAMP[rp * 5 + 2] : vec3(1.0), 1.0);
	}
	if (ix <= 4) {
		return vec4(SB_RAMP[rp * 5 + ix - 2], 1.0);
	}
	return vec4(ix == 5 ? vec3(1.0) : SB_RAMP[rp * 5 + ix - 3], 1.0);
}

// Motivo `id` (célula exata do atlas) em `c`, apontado para `dir`.
vec4 sb_put(Hz h, vec2 c, vec2 dir, int id, int rp, int mode) {
	return sb_ink(h, e4_spr_raw(h, c, dir, id, false), rp, mode);
}

// O mesmo, em pé e espelhado na horizontal (a outra mão, a outra colher).
vec4 sb_mir(Hz h, vec2 c, int id, int rp, int mode) {
	return sb_ink(h, e4_spr_raw(h, c, vec2(-1.0, 0.0), id, true), rp, mode);
}

// O motivo mais perto do pixel entre `n` iguais numa elipse (rx, ry) em volta de `c`, a partir do ângulo `a0`, em pé.
vec4 sb_around(Hz h, vec2 c, float n, float a0, float rx, float ry, int id, int rp, int mode) {
	vec2 d = h.cw - c;
	float sec = TAU / n;
	float an = a0 + floor((ang(vec2(d.x, d.y * rx / max(ry, 1.0))) - a0) / sec + 0.5) * sec;
	return sb_put(h, gb_snap(c + vec2(cos(an), sin(an)) * vec2(rx, ry)), BR_E, id, rp, mode);
}

// Onda triangular −1..1 de período 1.
float sb_tri(float t) {
	return abs(fract(t) * 2.0 - 1.0) * 2.0 - 1.0;
}

// Fio de `n` pixels de arte saindo de `c` no rumo `a` (rad): o ponteiro do relógio.
bool sb_hand_px(Hz h, vec2 c, float a, float n) {
	vec2 d = (h.cw - c) / PX;
	vec2 hd = vec2(cos(a), sin(a));
	float t = dot(d, hd);
	return t >= 0.0 && t <= n && abs(dot(d, vec2(-hd.y, hd.x))) < 0.75;
}

// A colher em pé que entorta com `u` (0..1), com o cabo em `foot`; `left`: entorta para o outro lado.
vec4 sb_bend(Hz h, vec2 foot, float u, bool left, bool hot) {
	int id = SS_SPOON_U0 + (u < 0.4 ? 0 : (u < 0.72 ? 1 : 2));
	vec2 c = gb_snap(foot - vec2(0.0, 24.0));
	int mode = hot && u >= 0.72 ? 2 : 0;
	return left ? sb_mir(h, c, id, SP_SPOON, mode) : sb_put(h, c, BR_E, id, SP_SPOON, mode);
}

// --- Kadabra ---

// Raio Psíquico (linha que mira e trava; o GymMon manda a altura da mão em `h.thick`; pode sair de uma imagem): no aviso
// a COLHER em pé na mão do Kadabra entorta aos poucos, dentro dos aros que pulsam; o feixe é o do Koga (aros rosa e ciano
// que correm, fio branco, borda tracejada na largura que fere), com o aviso dourado.
vec4 sb_beam(Hz h, EPal P, BC b) {
	if (b.warn || b.f < 3.0) {
		vec2 src = h.o - vec2(0.0, max(h.thick - 14.0, 0.0));
		vec4 s = sb_bend(h, src + vec2(0.0, 12.0), b.warn ? b.u : 1.0, h.ax.x < 0.0, b.warn && kg_hot(b));
		if (s.a > 0.0) {
			return s;
		}
	}
	return kg_psy(h, P, b);
}

// O corpo em fios: colunas de pixels de arte numa caixa de (2·hw+1) × 28 em volta de `c`, que sobem e rareiam com `k`
// (0 inteiro, 1 sumido). Ciano, violeta e branco alternados.
vec4 sb_strips(Hz h, vec2 c, float hw, float k) {
	vec2 q = art_off(h.cw, c);
	if (abs(q.x) > hw || mod(q.x, 2.0) != 0.0) {
		return vec4(0.0);
	}
	float hx = h21(vec2(q.x, 3.0));
	float y = q.y + floor(k * (6.0 + 22.0 * hx));
	if (abs(y) > 14.0 - floor(k * 8.0 * hx) || bayer4(h.cell) < k * 0.8) {
		return vec4(0.0);
	}
	float ci = mod(q.x * 0.5 + floor(y / 4.0), 3.0);
	return vec4(ci < 1.0 ? SB_RAMP[SP_PSI * 5 + 3] : (ci < 2.0 ? SB_RAMP[SP_PSI * 5 + 1] : vec3(1.0)), 1.0);
}

// Teletransporte, a saída (círculo de dano 0 onde o corpo estava, só desenho; `h.thick` = altura do meio do corpo): o
// corpo se DESMANCHA em fios que sobem, com dois brilhos.
vec4 sb_vanish(Hz h, BC b) {
	if (!b.warn) {
		return vec4(0.0);
	}
	vec2 c = gb_snap(h.o - vec2(0.0, h.thick));
	vec4 s = sb_strips(h, c, 9.0, b.u);
	if (s.a > 0.0) {
		return s;
	}
	return sb_around(h, c - vec2(0.0, b.u * 30.0), 3.0, 0.5, 26.0, 16.0, b.u < 0.5 ? KS_SPARK : KS_SPARK_S, SP_PSI, 0);
}

// Teletransporte, a chegada (cone que sai do ponto onde o corpo reaparece; `h.thick` = altura do meio do corpo): no
// aviso o corpo REMONTA em fios que descem, brilhos fecham sobre ele e três arcos-fantasma mostram o golpe; no golpe o
// clarão em estrela e os três arcos de força, um atrás do outro, até o alcance; depois somem em pontilhado. `pro`
// (Profecia): em laranja.
vec4 sb_tele(Hz h, EPal P, BC b, bool pro) {
	bool locked = kg_locked(h);
	int rp = pro ? SP_FIRE : SP_PSI;
	vec2 body = gb_snap(h.o - vec2(0.0, h.thick));
	float R = h.reach;
	if (b.warn) {
		vec4 s = sb_strips(h, body, 9.0, 1.0 - b.u);
		if (s.a > 0.0) {
			return s;
		}
		float rr = 44.0 * (1.0 - floor(b.u * 6.0) / 6.0) + 6.0;
		vec4 sp = sb_around(h, body, 4.0, b.fr * 0.3, rr, rr * 0.7, KS_SPARK_S, rp, 0);
		if (sp.a > 0.0) {
			return sp;
		}
	} else if (b.live && b.f < 1.0) {
		vec4 st = sb_put(h, body, BR_E, KS_STAR, rp, 2);
		if (st.a > 0.0) {
			return st;
		}
	}
	if (b.aft >= 0.0 && bayer4(h.cell) < b.aft / 0.45) {
		return vec4(0.0);
	}
	for (int k = 0; k < 3; k++) {
		float rc = R * (0.34 + 0.27 * float(k));
		if (b.live) {
			rc += min(b.f, 3.0) * 4.0 - 8.0;
		}
		if (b.warn && b.u < 0.2 + 0.2 * float(k)) {
			continue;
		}
		vec4 cr = sb_put(h, gb_snap(h.o + h.ax * (rc - 16.0)), h.ax, KS_CRESC, rp, b.warn ? ((locked || kg_hot(b)) && k == 2 ? 2 : 1) : (b.f < 1.0 ? 2 : 0));
		if (cr.a > 0.0 && b.sd < 0.0) {
			return cr;
		}
	}
	return kg_base(h, P, b, locked);
}

// Colheres (bolas). `orbit` (Cinese; o GymMon manda o raio da roda em `h.reach`): no aviso as colheres GIRAM em volta do
// Kadabra, cada vez mais devagar, até parar no ponto de onde saem, com o rumo pontilhado; no golpe saem RODOPIANDO.
// Sem `orbit` (a salva do Alakazam): a colher recua apontada para o alvo e sai reta, com o risco dourado atrás. Somem
// num brilho.
vec4 sb_spoon(Hz h, EPal P, BC b, bool orbit) {
	if (b.aft >= 0.0) {
		return sb_put(h, gb_snap(h.o), BR_E, b.aft < 0.2 ? KS_SPARK : KS_SPARK_S, SP_SPOON, 0);
	}
	if (b.warn) {
		vec2 at = h.o - h.ax * floor((1.0 - b.u) * 4.0) * PX;
		vec2 dir = h.ax;
		if (orbit) {
			float a = ang(h.ax) - (1.0 - b.u) * (1.0 - b.u) * 4.0;
			dir = vec2(cos(a), sin(a));
			at = h.o - h.ax * h.reach + dir * h.reach;
		}
		vec4 s = sb_put(h, gb_snap(at), dir, SS_SPOON, SP_SPOON, kg_hot(b) ? 2 : 0);
		if (s.a > 0.0) {
			return s;
		}
		if (h.lp.x > 18.0 && h.lp.x < 18.0 + 50.0 * b.u && abs(h.lp.y) < PX && fract((h.lp.x - b.tq * 40.0) / 10.0) < 0.5) {
			return vec4(kg_hot(b) ? P.w : P.c, 1.0);
		}
		return vec4(0.0);
	}
	if (abs(h.lp.y) > 40.0) {
		return vec4(0.0);
	}
	float sa = b.fr * 1.1;
	vec4 s = sb_put(h, gb_snap(h.o), orbit ? h.ax * cos(sa) + h.ay * sin(sa) : h.ax, SS_SPOON, SP_SPOON, b.f < 1.0 ? 2 : 0);
	if (s.a > 0.0) {
		return s;
	}
	vec2 o = floor(h.lp / PX + 0.5);
	if (o.x < -8.0 && o.x > -24.0) {
		if (o.y == 0.0 && mod(o.x + b.fr * 2.0, 6.0) < 3.0) {
			return vec4(SB_RAMP[SP_SPOON * 5 + 3], 1.0);
		}
		if (abs(o.y) == 3.0 && mod(o.x + b.fr * 2.0 + 3.0, 8.0) < 2.0) {
			return vec4(SB_RAMP[SP_PSI * 5 + (orbit ? 3 : 1)], 1.0);
		}
	}
	return vec4(0.0);
}

// O OLHO da Profecia em `c`: amêndoa de 33 pixels de arte que abre com `open` (0 fechado, 1 aberto), pálpebra dourada
// com contorno, o branco, a íris dourada e a pupila com o brilho.
vec4 sb_eye(Hz h, vec2 c, float open, bool hot) {
	vec2 q = art_off(h.cw, c);
	if (abs(q.x) > 17.0 || abs(q.y) > 11.0) {
		return vec4(0.0);
	}
	float edge = floor(open * 9.0 * (1.0 - q.x * q.x / 289.0) + 0.5);
	float a = abs(q.y);
	if (a > edge + 1.0 || abs(q.x) > 16.0) {
		return a <= edge + 1.0 ? vec4(SB_INK, 1.0) : vec4(0.0);
	}
	if (a == edge + 1.0) {
		return vec4(SB_INK, 1.0);
	}
	if (a == edge) {
		return vec4(hot ? vec3(1.0) : SB_RAMP[SP_GOLD * 5 + (q.y < 0.0 ? 2 : 1)], 1.0);
	}
	float r = length(q);
	if (r > 6.5) {
		return vec4(1.0);
	}
	if (r > 5.5 || r < 2.5) {
		return q == vec2(-1.0, -1.0) ? vec4(1.0) : vec4(SB_INK, 1.0);
	}
	return vec4(SB_RAMP[SP_FIRE * 5 + (q.y < 0.0 ? 2 : 1)], 1.0);
}

// Previsão (marcas no jogador, uma a cada batida): no aviso o RELÓGIO no chão (o aro, as marcas), com o ponteiro que dá a
// volta inteira e chega ao alto na hora do golpe, e doze traços na borda que acendem um a um (a contagem); no golpe a
// COLUNA DE LUZ cai do alto, com a estrela e o anel de choque; depois o relógio some em pontilhado. `eye` (Profecia): no
// lugar do relógio, o OLHO que abre.
vec4 sb_mark(Hz h, EPal P, BC b, bool eye) {
	float R = h.rad;
	vec2 c = gb_snap(h.o) + vec2(1.0);
	float wa = ang(h.rel);
	bool hot = kg_hot(b);
	int rp = eye ? SP_FIRE : SP_PSI;
	if (b.live) {
		vec2 q = art_off(h.cw, c);
		float hw = floor(R * 0.26 / PX);
		if (abs(q.x) <= hw && q.y < 0.0 && q.y > -62.0) {
			if (abs(q.x) == hw) {
				return mod(q.y + b.fr * 3.0, 6.0) < 4.0 ? vec4(SB_INK, 1.0) : vec4(0.0);
			}
			if (abs(q.x) < 2.0) {
				return vec4(1.0);
			}
			return bayer2(h.cell) < 0.5 ? vec4(SB_RAMP[rp * 5 + (abs(q.x) < hw * 0.5 ? 2 : 1)], 1.0) : vec4(0.0);
		}
		vec4 st = sb_put(h, c, BR_E, KS_STAR, rp, b.f < 1.0 ? 2 : 0);
		if (st.a > 0.0) {
			return st;
		}
	}
	if (b.warn || bayer4(h.cell) > max(b.aft, 0.0) / 0.45) {
		if (eye) {
			vec4 e = sb_eye(h, c, b.warn ? min(1.0, floor(b.u * 5.0) / 3.0) : 1.0, b.warn && hot);
			if (e.a > 0.0) {
				return e;
			}
		} else {
			float turn = b.warn ? floor(b.u * 12.0) / 12.0 : 1.0;
			if (sb_hand_px(h, c, -PI * 0.5 + TAU * turn, 13.0)) {
				return vec4(b.warn && hot ? vec3(1.0) : SB_RAMP[SP_PSI * 5 + 3], 1.0);
			}
			if (sb_hand_px(h, c, -PI * 0.5, 8.0)) {
				return vec4(1.0);
			}
			vec4 k = sb_put(h, c, BR_E, SS_CLOCK, SP_GOLD, b.warn && hot ? 2 : 0);
			if (k.a > 0.0) {
				return k;
			}
		}
	}
	if (b.warn) {
		float kt = floor(wa / (TAU / 12.0) + 0.5);
		if (abs(wa - kt * TAU / 12.0) * b.r < 1.5 && b.r > R - 12.0 && b.r < R - 3.0) {
			return vec4(mod(kt + 15.0, 12.0) < b.u * 12.0 ? P.w : P.m, 1.0);
		}
		return kg_warn(h, P, b, false);
	}
	float ring = b.sq * 420.0;
	if (abs(b.r - ring) < PX && ring > 10.0 && ring < R && fract((h.cell.x + h.cell.y) / 6.0) < 0.67) {
		return vec4(1.0);
	}
	return kg_base(h, P, b, false);
}

// --- Mr. Mime ---

// Parede Invisível e a parede da Cena Muda (cela: anel parado com abertura, em volta do jogador): o VIDRO que não se vê,
// só os reflexos em risco e as MÃOS ESPALMADAS do Mr. Mime apoiadas nele. No aviso as mãos batem no vidro uma a uma, em
// volta (clarão e fantasma), com as divisas na saída; no golpe ficam cheias e empurram (vão e voltam), com os riscos de
// reflexo na faixa que fere e o fio do vidro no meio; no fim o vidro quebra em cacos.
vec4 sb_wall(Hz h, EPal P, BC b) {
	float R = h.len;
	float T = h.thick * 0.5;
	if (b.r > R + T + 40.0 || b.r < R - T - 26.0) {
		return vec4(0.0);
	}
	float n = max(6.0, floor(TAU * R / 80.0));
	float sec = TAU / n;
	float kk = floor(b.a / sec + 0.5);
	float ak = kk * sec;
	bool slot = abs(ak) > h.extra + 22.0 / R;
	vec2 dir = h.ax * cos(ak) + h.ay * sin(ak);
	if (b.aft >= 0.0) {
		if (!slot) {
			return vec4(0.0);
		}
		for (int j = 0; j < 2; j++) {
			float aj = ak + (j == 0 ? -0.18 : 0.2);
			vec2 at = h.o + (h.ax * cos(aj) + h.ay * sin(aj)) * (R + b.aft * (50.0 + 40.0 * float(j))) + vec2(0.0, b.aft * b.aft * 160.0);
			vec4 s = sb_put(h, gb_snap(at), br_rot(BR_E, kk + float(j) * 2.0 + b.fr * 0.5), SS_SHARD, SP_GLASS, b.aft < 0.09 ? 2 : 0);
			if (s.a > 0.0) {
				return s;
			}
		}
		return vec4(0.0);
	}
	if (br_exit(h, R - T - 20.0, R + T + 30.0, b.fr)) {
		return vec4(b.warn ? P.c : P.w, 1.0);
	}
	if (slot) {
		float idx = mod(kk + n, n);
		float due = 0.1 + 0.6 * idx / n;
		if (!b.warn || b.u >= due) {
			float press = b.live && mod(floor(b.fr / 3.0) + kk, 2.0) < 1.0 ? PX : 0.0;
			int mode = b.warn ? ((b.u - due) * h.tele < 0.1 || kg_hot(b) ? 2 : 1) : (b.f < 1.0 ? 2 : 0);
			vec2 at = gb_snap(h.o + dir * (R - press));
			vec4 hd = mod(kk, 2.0) < 1.0 ? sb_put(h, at, BR_E, SS_HAND, SP_GLOVE, mode) : sb_mir(h, at, SS_HAND, SP_GLOVE, mode);
			if (hd.a > 0.0) {
				return hd;
			}
		}
	}
	if (b.warn) {
		return kg_warn(h, P, b, false);
	}
	vec4 rim = e4_rim(P, b.sd, h.cell, 1.0);
	if (rim.a > 0.0 || b.sd >= 0.0) {
		return rim;
	}
	vec2 po = vec2(floor(b.a * R / PX), floor((b.r - R) / PX + 0.5));
	if (po.y == 0.0) {
		return mod(po.x - b.fr, 10.0) < 6.0 ? vec4(SB_RAMP[SP_GLASS * 5 + 1], 1.0) : vec4(0.0);
	}
	float sl = mod(po.x + po.y, 22.0);
	if (sl < 2.0 && abs(po.y) < T / PX - 2.0) {
		return vec4(sl < 1.0 ? vec3(1.0) : SB_RAMP[SP_GLASS * 5 + 2], 1.0);
	}
	return vec4(0.0);
}

// Confusão (círculos; o quad vai de quem lança ao alvo: `ax` aponta de lá para cá, `len` é a distância e `thick` a
// altura da mão; quem lança pode ser uma imagem do Espelho): no aviso a MÃO que empurra em quem lança, arcos de força que
// correm dela até o círculo e a espiral-fantasma que gira no alvo; no golpe a espiral cheia gira e as estrelas tontas
// rodam em volta; depois as estrelas fecham e somem.
vec4 sb_conf(Hz h, EPal P, BC b) {
	float R = h.rad;
	vec2 c = gb_snap(h.o);
	vec2 turn = br_rot(BR_E, b.fr * (b.warn ? 0.35 : 0.8));
	if (b.warn) {
		if (h.len > R + 30.0) {
			vec2 src = h.o - h.ax * h.len - vec2(0.0, h.thick);
			vec4 hd = sb_put(h, gb_snap(src + h.ax * (18.0 + (mod(b.fr, 4.0) < 2.0 ? 4.0 : 0.0))), BR_E, SS_HAND, SP_GLOVE, kg_hot(b) ? 2 : 0);
			if (hd.a > 0.0) {
				return hd;
			}
			for (int k = 0; k < 3; k++) {
				float q = fract(b.tq * 1.8 + float(k) / 3.0);
				vec2 at = mix(src + h.ax * 34.0, h.o - h.ax * (R - 6.0), q);
				vec4 w = sb_put(h, gb_snap(at), h.ax, SS_BUZZ, SP_PSI, 0);
				if (w.a > 0.0) {
					return w;
				}
			}
		}
		vec4 sw = sb_put(h, c, turn, G_SWIRL, SP_PSI, kg_hot(b) ? 2 : 1);
		if (sw.a > 0.0 && b.sd < -PX) {
			return sw;
		}
		return kg_warn(h, P, b, false);
	}
	float k = b.aft < 0.0 ? 1.0 : 1.0 - b.aft / 0.45;
	vec4 st = sb_around(h, h.o - vec2(0.0, 8.0), 4.0, b.fr * 0.5, R * 0.72 * k, R * 0.36 * k, mod(b.fr, 2.0) < 1.0 ? KS_SPARK : KS_SPARK_S, SP_GOLD, 0);
	if (st.a > 0.0) {
		return st;
	}
	if (b.aft < 0.0 || bayer4(h.cell) > b.aft / 0.45) {
		vec4 sw = sb_put(h, c, turn, G_SWIRL, SP_PSI, b.f < 1.0 ? 2 : 0);
		if (sw.a > 0.0) {
			return sw;
		}
	}
	return kg_base(h, P, b, false);
}

// Espelho (círculo de dano 0 em cada imagem, só desenho: não tem contorno de aviso porque não fere): a MOLDURA oval em
// pé em volta da imagem. No aviso sobe em fantasma e fecha num clarão; enquanto a imagem dura, o reflexo passa em risco
// pelo vidro; no fim quebra em cacos.
vec4 sb_mirror(Hz h, BC b) {
	vec2 c = gb_snap(h.o - vec2(0.0, 36.0));
	if (b.aft >= 0.0) {
		float rr = 30.0 + b.aft * 90.0;
		return sb_around(h, c + vec2(0.0, b.aft * b.aft * 140.0), 6.0, 0.4, rr, rr * 1.3, SS_SHARD, SP_GLASS, b.aft < 0.09 ? 2 : 0);
	}
	vec4 f = sb_put(h, c + vec2(0.0, b.warn ? floor((1.0 - b.u) * 6.0) * PX : 0.0), BR_E, SS_MIRROR, SP_GOLD, b.warn ? (b.u > 0.8 ? 2 : 1) : (b.f < 1.0 ? 2 : 0));
	if (f.a > 0.0) {
		return f;
	}
	if (b.live) {
		vec2 q = art_off(h.cw, c - vec2(0.0, 3.0));
		if (q.x * q.x / 196.0 + q.y * q.y / 400.0 < 1.0) {
			float band = mod(q.x + q.y - b.fr * 3.0, 70.0);
			if (band < 3.0 && bayer2(h.cell) < 0.5) {
				return vec4(band < 1.0 ? vec3(1.0) : SB_RAMP[SP_GLASS * 5 + 2], 1.0);
			}
		}
	}
	return vec4(0.0);
}

// Cena Muda, o golpe (círculo dentro da parede; o quad vai de quem lança ao alvo, como na Confusão): no aviso a mão sai
// de quem lança, vira a MÃO GIGANTE que paira sobre o círculo com a sombra crescendo e desce; no golpe bate espalmada no
// chão (clarão, estrela, anel de choque); depois a marca da mão some em pontilhado.
vec4 sb_slap(Hz h, EPal P, BC b) {
	float R = h.rad;
	vec2 over = h.o - vec2(0.0, 74.0);
	vec2 rest = h.o - vec2(0.0, 14.0);
	if (b.warn) {
		float q1 = clamp(b.u / 0.35, 0.0, 1.0);
		if (q1 < 1.0) {
			vec2 src = h.o - h.ax * h.len - vec2(0.0, h.thick);
			vec4 hd = sb_put(h, gb_snap(mix(src, over, q1)), BR_E, SS_HAND, SP_GLOVE, 0);
			if (hd.a > 0.0) {
				return hd;
			}
		} else {
			float drop = clamp((b.u - 0.7) / 0.3, 0.0, 1.0);
			vec4 hd = sb_put(h, gb_snap(mix(over, rest, drop * drop)), BR_E, SS_HAND_L, SP_GLOVE, kg_hot(b) ? 2 : (b.u < 0.7 ? 1 : 0));
			if (hd.a > 0.0) {
				return hd;
			}
		}
		vec4 sh = ag_shadow(h, h.o + vec2(0.0, 10.0), R * (0.3 + 0.6 * b.u), false);
		if (sh.a > 0.0) {
			return sh;
		}
		return kg_warn(h, P, b, false);
	}
	if (b.aft < 0.0 || bayer4(h.cell) > b.aft / 0.45) {
		vec4 hd = sb_put(h, gb_snap(rest), BR_E, SS_HAND_L, SP_GLOVE, b.f < 1.0 ? 2 : (b.f < 2.0 ? 0 : 1)); // depois do tapa, vazada: o jogador aparece
		if (hd.a > 0.0) {
			return hd;
		}
	}
	if (b.sq < 0.35) {
		float rr = R * (0.6 + 0.9 * b.sq);
		vec4 st = sb_around(h, h.o - vec2(0.0, floor(sin(b.sq / 0.35 * PI) * 8.0) * PX), 7.0, h.seed, rr, rr * 0.7, KS_SPARK, SP_GOLD, 0);
		if (st.a > 0.0) {
			return st;
		}
	}
	float ring = b.sq * 460.0;
	if (abs(b.r - ring) < PX && ring > 10.0 && ring < R && fract((h.cell.x + h.cell.y) / 6.0) < 0.67) {
		return vec4(1.0);
	}
	return kg_base(h, P, b, false);
}

// --- Venomoth ---

// Feixe Sinal (linha que mira, trava e varre; `h.thick` = altura das antenas; `h.spin` = para que lado varre): no aviso
// o brilho que pisca nas antenas, o ziguezague-fantasma, os colchetes e as SETAS do lado para onde o feixe vai varrer; no
// golpe duas ondas em ziguezague TRANÇADAS (verde e rosa, com contorno) correm pela faixa, com nós brancos onde cruzam e
// a borda tracejada na largura que fere; depois somem em pontilhado.
vec4 sb_signal(Hz h, EPal P, BC b) {
	vec2 lp = h.lp;
	vec2 o = vec2(floor(lp.x / PX + 0.5), floor(lp.y / PX + 0.5));
	float hw = h.rad * 0.5;
	float wy = floor(hw / PX);
	bool locked = kg_locked(h);
	vec2 src = gb_snap(h.o - vec2(0.0, max(h.thick - 14.0, 0.0)));
	float sr = length(h.cw - src);
	float w1 = floor(sb_tri((o.x - (b.warn ? b.fr : b.fr * 5.0)) / 18.0) * (wy - 2.0) + 0.5);
	bool in_x = lp.x > 10.0 && lp.x < h.len;
	if (b.warn) {
		bool hot = (locked || b.u > 0.72) && mod(b.fr, 2.0) < 1.0;
		if (sr < 14.0) {
			vec4 sp = sb_put(h, src, BR_E, mod(b.fr, 2.0) < 1.0 ? KS_SPARK : KS_SPARK_S, SP_BUG, 0);
			if (sp.a > 0.0) {
				return sp;
			}
		}
		float sgn = h.spin < 0.0 ? -1.0 : 1.0;
		if (in_x && br_chev(vec2(sgn * o.y, mod(o.x, 32.0) - 16.0), wy + 7.0 + mod(b.fr, 3.0), 3.0)) {
			return vec4(hot ? P.w : P.c, 1.0);
		}
		if (in_x && lp.x < h.len * min(1.0, b.u * 1.3) && (o.y == w1 || o.y == -w1) && bayer2(h.cell) < 0.5) {
			return vec4(hot ? P.w : (o.y == w1 ? P.c : SB_RAMP[SP_BUG * 5 + 3]), 1.0);
		}
		if (h.lock_t > 0.0 && warn_brackets(lp, hw, h.len, b.tq, h.tele, h.lock_t)) {
			return vec4(P.d, 1.0);
		}
		return kg_warn(h, P, b, locked);
	}
	if (b.aft >= 0.0 && bayer4(h.cell) < b.aft / 0.4) {
		return vec4(0.0);
	}
	if (b.live && sr < 12.0) {
		return sr < 6.0 ? vec4(1.0) : (sr < 10.0 ? vec4(SB_RAMP[SP_BUG * 5 + 1], 1.0) : vec4(SB_INK, 1.0));
	}
	if (in_x && abs(o.y) <= wy) {
		if (b.live && b.f < 1.0) {
			return bayer2(h.cell) < 0.5 || abs(o.y) < 2.0 ? vec4(1.0) : vec4(0.0);
		}
		float d1 = abs(o.y - w1);
		float d2 = abs(o.y + w1);
		if (d1 < 1.0 && d2 < 3.0) {
			return vec4(1.0);
		}
		if (d1 < 2.0) {
			return vec4(SB_RAMP[SP_BUG * 5 + (d1 < 1.0 ? 2 : 1)], 1.0);
		}
		if (d2 < 2.0) {
			return vec4(d2 < 1.0 ? vec3(1.0, 0.76, 0.86) : SB_RAMP[SP_BUG * 5 + 3], 1.0);
		}
		if (b.live && (d1 < 3.0 || d2 < 3.0)) {
			return vec4(SB_INK, 1.0);
		}
		if (b.live && abs(o.y) == wy) {
			return mod(o.x, 6.0) < 4.0 ? vec4(SB_INK, 1.0) : vec4(0.0);
		}
		return vec4(0.0);
	}
	return kg_base(h, P, b, false);
}

// Pó do Sono (zonas que andam devagar e puxam): a NUVEM azulada de borda em gomos com contorno (a medida do círculo que
// fere), os Z que sobem dentro dela e os grãos que caem. No aviso, as escamas das asas caem girando sobre o Z-fantasma;
// no fim a nuvem desmancha em pontilhado e os Z sobem.
vec4 sb_sleep(Hz h, EPal P, BC b) {
	float R = h.rad;
	float wa = ang(h.rel);
	if (b.warn) {
		for (int k = 0; k < 3; k++) {
			float fk = float(k);
			float q = fract(b.tq * 1.5 + fk * 0.33 + h.seed);
			float side = mod(floor(q * 6.0) + fk, 2.0);
			vec4 s = sb_put(h, gb_snap(h.o + vec2((fk - 1.0) * R * 0.5 + (side < 1.0 ? 6.0 : -6.0), -40.0 * (1.0 - q) - 4.0)), BR_E, side < 1.0 ? KS_SCALE_A : KS_SCALE_B, SP_SLEEP, 0);
			if (s.a > 0.0 && b.sd < 0.0) {
				return s;
			}
		}
		vec4 z = sb_put(h, gb_snap(h.o), BR_E, SS_ZED, SP_SLEEP, kg_hot(b) ? 2 : 0);
		if (z.a > 0.0) {
			return z;
		}
		return kg_warn(h, P, b, false);
	}
	if (b.aft >= 0.0) {
		vec4 z = sb_around(h, h.o - vec2(0.0, b.aft * 44.0), 3.0, h.seed, R * 0.5, R * 0.3, SS_ZED, SP_SLEEP, 0);
		return z.a > 0.0 && bayer4(h.cell) > b.aft / 0.45 ? z : vec4(0.0);
	}
	if (b.r > R + PX) {
		return vec4(0.0);
	}
	float rem = (h.act - b.sq) / 0.5;
	float born = b.sq / 0.2;
	if ((rem < 1.0 && bayer4(h.cell) > rem) || (born < 1.0 && bayer4(h.cell) > born)) {
		return vec4(0.0);
	}
	for (int k = 0; k < 3; k++) {
		float fk = float(k);
		float q = fract(b.tq * 0.55 + fk / 3.0);
		vec2 at = h.o + vec2((fk - 1.0) * R * 0.42 + (mod(floor(q * 8.0), 2.0) < 1.0 ? 2.0 : -2.0), R * 0.4 - q * R * 1.0);
		vec4 z = sb_put(h, gb_snap(at), BR_E, SS_ZED, SP_SLEEP, 0);
		if (z.a > 0.0 && (q < 0.8 || bayer2(h.cell) < 0.5)) {
			return z;
		}
	}
	float sd = kg_lumps(b.r, wa, R, h.seed + floor(b.fr / 4.0) * 0.4);
	if (sd >= 0.0 && sd < PX) {
		return vec4(SB_INK, 1.0);
	}
	if (sd > 0.0) {
		return vec4(0.0);
	}
	bool top = h.rel.y < -R * 0.15;
	if (sd >= -PX) {
		return vec4(SB_RAMP[SP_SLEEP * 5 + (top ? 2 : 1)], 1.0);
	}
	if (sd >= -PX * 2.0) {
		return top ? vec4(SB_RAMP[SP_SLEEP * 5 + 1], 1.0) : (fract(wa * R / 10.0) < 0.6 ? vec4(SB_RAMP[SP_SLEEP * 5], 1.0) : vec4(0.0));
	}
	vec2 g = floor(h.rel / PX) - vec2(0.0, floor(b.fr / 2.0));
	if (mod(g.x, 5.0) == 0.0 && mod(g.y + floor(h21(vec2(g.x, 2.0)) * 9.0), 9.0) < 1.0) {
		return vec4(SB_RAMP[SP_SLEEP * 5 + 2], 1.0);
	}
	return bayer4(h.cell) < 0.06 ? vec4(SB_RAMP[SP_SLEEP * 5 + 1], 0.9) : vec4(0.0);
}

// Zumbido (ondas de bolas em roda): cada bola é um ARCO DE SOM duplo que TREME de lado a cada quadro, com dois fios
// atrás. No aviso os arcos-fantasma abrem em roda no corpo (as asas vibrando) com o rumo pontilhado; no fim, um brilho.
vec4 sb_buzz(Hz h, EPal P, BC b) {
	if (b.aft >= 0.0) {
		return b.aft < 0.2 ? sb_put(h, gb_snap(h.o), BR_E, KS_SPARK_S, SP_BUG, 0) : vec4(0.0);
	}
	vec2 jit = h.ay * (mod(b.fr, 2.0) < 1.0 ? 2.0 : -2.0);
	if (b.warn) {
		vec4 g = sb_put(h, gb_snap(h.o + h.ax * (14.0 + 8.0 * floor(b.u * 3.0)) + jit), h.ax, SS_BUZZ, SP_BUG, kg_hot(b) ? 2 : 0);
		if (g.a > 0.0) {
			return g;
		}
		if (h.lp.x > 46.0 && h.lp.x < 46.0 + 30.0 * b.u && abs(h.lp.y) < PX && fract((h.lp.x - b.tq * 40.0) / 10.0) < 0.5) {
			return vec4(kg_hot(b) ? P.w : P.c, 1.0);
		}
		return vec4(0.0);
	}
	vec4 s = sb_put(h, gb_snap(h.o + jit), h.ax, SS_BUZZ, SP_BUG, b.f < 1.0 ? 2 : 0);
	if (s.a > 0.0) {
		return s;
	}
	vec2 o = floor(h.lp / PX + 0.5);
	if (o.x < -3.0 && o.x > -15.0 && abs(o.y) == 2.0 && mod(o.x + b.fr * 2.0, 5.0) < 2.0) {
		return vec4(SB_RAMP[SP_BUG * 5 + 1], 1.0);
	}
	return vec4(0.0);
}

// Canal em volta do corpo (círculo de dano 0, só desenho; o GymMon manda a altura do meio do corpo em `h.len` e o raio
// dele em `h.thick`; `h.lock_t` > 0: o canal quebrou). Dança Trêmula: as escamas das asas giram em roda achatada que
// TREME de um lado para o outro, três arcos de tremor de cada lado do corpo piscam e brilhos rosa sobem. Recuperação
// (`heal`): as CRUZES verdes sobem em volta, o aro de luz fecha sobre o corpo e os brilhos sobem. Completo, solta uma
// coroa (brilhos ou cruzes) para cima.
vec4 sb_aura(Hz h, BC b, bool heal) {
	float br = max(h.thick, 14.0);
	vec2 c = gb_snap(h.o - vec2(0.0, h.len)) + vec2(1.0);
	if (!b.warn) {
		if (b.aft < 0.0 || h.lock_t > 0.5) {
			return vec4(0.0);
		}
		float rr = br + 10.0 + b.aft * 70.0;
		return sb_around(h, c - vec2(0.0, b.aft * 50.0), 8.0, 0.3, rr, rr * 0.7, heal ? SS_PLUS : KS_SPARK, heal ? SP_HEAL : SP_BUG, b.aft < 0.09 ? 2 : 0);
	}
	vec2 d = h.cw - c;
	float r = length(d);
	if (r > br + 48.0) {
		return vec4(0.0);
	}
	int rp = heal ? SP_HEAL : SP_BUG;
	if (heal) {
		for (int k = 0; k < 4; k++) {
			float fk = float(k);
			float q = fract(b.tq * 0.8 + fk * 0.25);
			vec4 p = sb_put(h, gb_snap(c + vec2((fk - 1.5) * br * 0.8, br * 0.9 - q * br * 2.4)), BR_E, SS_PLUS, SP_HEAL, 0);
			if (p.a > 0.0 && (q < 0.8 || bayer2(h.cell) < 0.5)) {
				return p;
			}
		}
		float rr = br + 6.0 + 34.0 * (1.0 - floor(fract(b.tq * 1.2) * 8.0) / 8.0);
		if (abs(r - rr) < PX && fract(ang(d) * rr / 14.0) < 0.6) {
			return vec4(SB_RAMP[SP_HEAL * 5 + 2], 1.0);
		}
		if (r >= rr + PX && r < rr + PX * 2.0 && fract(ang(d) * rr / 14.0) < 0.6) {
			return vec4(SB_INK, 1.0);
		}
	} else {
		float sway = mod(floor(b.fr / 2.0), 2.0) < 1.0 ? 4.0 : -4.0;
		vec4 sc = sb_around(h, c + vec2(sway, 0.0), 6.0, b.fr * 0.35, br + 18.0, (br + 18.0) * 0.5, mod(b.fr, 2.0) < 1.0 ? KS_SCALE_A : KS_SCALE_B, SP_PSI, 0);
		if (sc.a > 0.0) {
			return sc;
		}
		float ax = abs(d.x) - (br + 4.0);
		float k = floor(ax / 8.0);
		float bow = floor(d.y * d.y / (br * 2.4));
		if (ax >= 0.0 && k < 3.0 && floor(mod(ax, 8.0) / PX) == min(bow, 3.0) && abs(d.y) < br * (0.9 - 0.2 * k) && mod(b.fr + k, 3.0) < 2.0) {
			return vec4(k < 1.0 ? vec3(1.0) : SB_RAMP[SP_BUG * 5 + (k < 2.0 ? 2 : 1)], 1.0);
		}
	}
	vec2 g = floor(d / PX) + vec2(0.0, b.fr);
	if (mod(g.x, 7.0) == 0.0 && mod(g.y + floor(h21(vec2(g.x, 3.0)) * 11.0), 11.0) < 1.0 && r < br + 30.0) {
		return vec4(SB_RAMP[rp * 5 + 3], 1.0);
	}
	return vec4(0.0);
}

// --- Alakazam ---

// Onda Mental (anel com abertura que abre do corpo; o GymMon manda os px de mundo por pixel de arte do sprite em
// `h.rad`). No aviso: as DUAS COLHERES nas mãos do Alakazam entortam, uma para cada lado; o alcance final pontilhado,
// divisas na saída e ondas-fantasma que correm até a frente do tempo. No golpe, o anel de TRÊS FIOS que ondulam (branco
// na frente, violeta, violeta escuro tracejado) entre as bordas tracejadas da faixa que fere, com brilhos dourados e os
// arcos pontilhados que ficam para trás. `pro` (Profecia): em laranja.
vec4 sb_wave(Hz h, EPal P, BC b, bool pro) {
	if (b.aft >= 0.0) {
		return vec4(0.0);
	}
	float top = h.reach + h.thick * 0.5;
	if (b.r > top + 20.0) {
		return vec4(0.0);
	}
	int rp = pro ? SP_FIRE : SP_PSI;
	if (b.warn || b.f < 3.0) {
		float px = max(h.rad, 1.0);
		for (int k = 0; k < 2; k++) {
			vec2 foot = h.o + vec2((k == 0 ? 13.0 : -13.0) * px, 14.0 - 8.0 * px);
			vec4 s = sb_bend(h, foot, b.warn ? b.u : 1.0, k == 1, b.warn && kg_hot(b));
			if (s.a > 0.0) {
				return s;
			}
		}
	}
	if (br_exit(h, 30.0, top, b.fr)) {
		return vec4(b.warn ? P.c : P.w, 1.0);
	}
	if (b.warn) {
		vec4 acc = kg_warn(h, P, b, false);
		if (acc.a > 0.0) {
			return acc;
		}
		if (abs(b.a) > h.extra) {
			if (abs(b.r - top) < 1.0 && fract((h.cell.x + h.cell.y) / 6.0) < 0.5) {
				return vec4(P.m, 1.0);
			}
			if (b.r > 50.0 && b.r < h.reach * b.u) {
				float rw = b.r + floor(sin(b.a * 12.0) * 1.5) * PX - b.fr * 6.0;
				if (mod(rw, 44.0) < PX && fract(b.a * b.r / 20.0) < 0.6) {
					return vec4(kg_hot(b) ? P.w : P.c, 1.0);
				}
			}
		}
		return acc;
	}
	if (abs(b.a) <= h.extra + 0.03) {
		return vec4(0.0);
	}
	float L = max(h.len, 1.0);
	vec2 po = vec2(floor(b.a * L / PX), floor((b.r - h.len) / PX + 0.5));
	float T = floor(h.thick * 0.5 / PX);
	if (po.y < -T) {
		return po.y > -T - 20.0 && mod(po.y + T, 7.0) == 0.0 && mod(po.x + po.y, 5.0) < 2.0 ? vec4(SB_RAMP[rp * 5 + 1], 1.0) : vec4(0.0);
	}
	vec4 rim = e4_rim(P, b.sd, h.cell, 1.0);
	if (rim.a > 0.0 || b.sd >= 0.0) {
		return rim;
	}
	if (b.f < 1.0) {
		return bayer2(h.cell) < 0.5 ? vec4(1.0) : vec4(0.0);
	}
	float wob = floor(sin(po.x * 0.45 + b.fr * 1.3) * 1.5 + 0.5);
	float y = po.y - wob;
	if (y == 3.0) {
		return vec4(1.0);
	}
	if (y == 4.0 || y == 2.0) {
		return vec4(SB_RAMP[rp * 5 + 2], 1.0);
	}
	if (y == 0.0 || y == -1.0) {
		return vec4(SB_RAMP[rp * 5 + 1], 1.0);
	}
	if (y == 1.0 || y == -2.0) {
		return vec4(SB_INK, 1.0);
	}
	if (y == -4.0) {
		return mod(po.x, 5.0) < 3.0 ? vec4(SB_RAMP[rp * 5], 1.0) : vec4(0.0);
	}
	vec2 cell = floor(vec2(po.x, po.y + T) / 6.0);
	if (h21(cell + floor(b.fr / 3.0) * 0.17) < 0.12 && mod(po.x, 6.0) < 1.0 && mod(po.y + T, 6.0) < 1.0) {
		return vec4(SB_RAMP[SP_GOLD * 5 + 1], 1.0);
	}
	return vec4(0.0);
}

// Sala dos Truques (arena que encolhe: dois anéis sem abertura, o que fecha e o que fica; fere quem está FORA da borda
// de dentro). No aviso: a parede final tracejada que pisca no raio onde a sala vai parar e divisas que correm para
// dentro. No golpe: a PAREDE DE LADRILHOS (duas fileiras em xadrez, dourado e violeta, que trocam de cor) na borda de
// dentro, e do lado de fora só um pontilhado ralo. Dentro da sala, nada.
vec4 sb_room(Hz h, EPal P, BC b) {
	if (b.aft >= 0.0) {
		return vec4(0.0);
	}
	float ri = h.len - h.thick * 0.5;
	float wa = ang(h.rel);
	if (b.warn) {
		float sp = kg_spoke(wa, 24.0) * b.r;
		float rf = h.reach - h.thick * 0.5;
		if (b.r < rf - PX || b.r > ri + 4.0) {
			return vec4(0.0);
		}
		bool hot = kg_hot(b);
		if (b.r < rf + PX) {
			return fract(wa * rf / 20.0 - b.tq * 2.0) < 0.6 ? vec4(hot ? P.w : P.c, 1.0) : vec4(0.0);
		}
		if (b.r < rf + PX * 2.0) {
			return vec4(SB_INK, 1.0);
		}
		float t = floor((b.r - rf) / PX);
		float n = abs(floor(sp / PX + 0.5));
		if (n <= 3.0 && t > 5.0 && t * PX < (ri - rf) * min(1.0, b.u * 1.4) && mod(t + b.fr, 14.0) == 2.0 + n) {
			return vec4(hot ? P.w : P.c, 1.0);
		}
		return vec4(0.0);
	}
	if (b.r < ri - PX) {
		return vec4(0.0);
	}
	float t = floor((b.r - ri) / PX);
	if (t < 0.0 || t == 8.0) {
		return t < 0.0 || mod(floor(wa * ri / PX), 6.0) < 4.0 ? vec4(SB_INK, 1.0) : vec4(0.0);
	}
	if (t < 8.0) {
		float row = floor(t / 4.0);
		float ix = floor(wa * ri / (PX * 4.0));
		if (mod(ix + row + floor(b.fr / 4.0), 2.0) < 1.0) {
			return vec4(0.0);
		}
		return vec4(b.f < 1.0 ? vec3(1.0) : SB_RAMP[(row < 1.0 ? SP_GOLD : SP_PSI) * 5 + (mod(t, 4.0) < 1.0 ? 2 : 1)], 1.0);
	}
	return vec4(0.0); // o pontilhado de fora sai em gym_sabrina, antes das contas
}

vec4 gym_sabrina(Hz h, int n) {
	float r = length(h.lp);
	if (h.kind == K_RING && r > max(h.len, h.reach) + h.thick * 0.5 + 44.0) {
		return vec4(0.0); // anéis: o quad é quadrado e nenhum desenho passa do raio maior
	}
	// Os anéis do tamanho da arena saem cedo, antes da conta do ângulo e da distância à forma (medido: eram o custo do
	// Alakazam): a Sala dos Truques não desenha dentro da sala nem no eco; a Onda Mental, no golpe, só perto da faixa (e as
	// colheres no corpo).
	if (n == SB_ROOM && (h.tm >= h.tele + h.act || r < (h.tm < h.tele ? h.reach : h.len) - h.thick * 0.5 - PX)) {
		return vec4(0.0);
	}
	if (n == SB_ROOM && h.tm >= h.tele && r > h.len - h.thick * 0.5 + 9.0 * PX) {
		return bayer4(h.cell) < 0.05 ? vec4(SB_RAMP[SP_PSI * 5], 0.9) : vec4(0.0); // fora da parede: só o pontilhado ralo
	}
	if ((n == SB_WAVE || n == SB_PWAVE) && h.tm >= h.tele && (h.tm >= h.tele + h.act || (r > 100.0 && abs(r - h.len) > h.thick * 0.5 + 44.0))) {
		return vec4(0.0);
	}
	EPal P = sb_pal(n >= SB_PMARK ? 3 : (n >= SB_SIGNAL && n <= SB_QUIVER ? 2 : (n >= SB_WALL && n <= SB_MIMEHIT ? 1 : 0)));
	BC b = e4_bc(h, r);
	if (n == SB_BEAM) {
		return sb_beam(h, P, b);
	}
	if (n == SB_TELE || n == SB_PTELE) {
		return sb_tele(h, P, b, n == SB_PTELE);
	}
	if (n == SB_VANISH) {
		return sb_vanish(h, b);
	}
	if (n == SB_KINESIS || n == SB_VOLLEY) {
		return sb_spoon(h, P, b, n == SB_KINESIS);
	}
	if (n == SB_MARK || n == SB_PMARK) {
		return sb_mark(h, P, b, n == SB_PMARK);
	}
	if (n == SB_WALL) {
		return sb_wall(h, P, b);
	}
	if (n == SB_CONF) {
		return sb_conf(h, P, b);
	}
	if (n == SB_MIRROR) {
		return sb_mirror(h, b);
	}
	if (n == SB_MIMEHIT) {
		return sb_slap(h, P, b);
	}
	if (n == SB_SIGNAL) {
		return sb_signal(h, P, b);
	}
	if (n == SB_SLEEP) {
		return sb_sleep(h, P, b);
	}
	if (n == SB_BUZZ) {
		return sb_buzz(h, P, b);
	}
	if (n == SB_QUIVER || n == SB_RECOVER) {
		return sb_aura(h, b, n == SB_RECOVER);
	}
	if (n == SB_WAVE || n == SB_PWAVE) {
		return sb_wave(h, P, b, n == SB_PWAVE);
	}
	if (n == SB_ROOM) {
		return sb_room(h, P, b);
	}
	return sk_basic(h);
}
