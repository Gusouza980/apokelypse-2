// Skins dos golpes do Giovanni (plano 2026-12-14-lideres-padrao-elite, fatia G1v), no método que o dono aprovou no Brock.
// Incluído por shaders/gym_hazard_giovanni.gdshader depois de elite_common, elite_bruno e gym_brock: servem aqui sem cópia
// a estrela de impacto, a poeira, as pedras que saltam, as rachaduras em zigue-zague, a cratera, as divisas e a saída do
// anel do Bruno, e o `gb_snap` / `gb_front` do Brock. A ordem GV_* é a de GymMon.E4_SKINS[GymMon.GIOVANNI]
// (n = skin − SK_E4_0 − 11 × E4_PER_STAGE).
//
// Cada golpe é um DESENHO reconhecível em três tempos (aviso com o que vem, golpe, eco), na grade de arte (PX = 2), a 12
// quadros por segundo, sem área cheia:
//   Rhyhorn   — Investida de Chifre: o CHIFRE na frente da corrida, poeira e os sulcos das patas; Terraplenar: as duas
//               PATAS que sobem e batem, e a roda de montes de terra empurrada para fora; Rajada de Pedras: pedras que
//               giram com rastro de poeira; Estouro: as duas investidas e a pisada.
//   Dugtrio   — Cavar: o monte de terra que anda e as TRÊS CABEÇAS que sobem do chão; Bomba de Lama: a bola de lama que
//               cai e respinga; Magnitude: a onda em zigue-zague de sismógrafo com pedras pulando; Ataque Triplo: uma
//               cabeça de toupeira por golpe, e as fendas com a toupeira correndo embaixo e saindo na ponta.
//   Nidoqueen — Pancada: o alvo que fecha, a sombra e a estrela grande; Ferroada Venenosa: os FERRÕES em roda no corpo
//               que disparam; Poder da Terra: fendas de onde brotam colunas de luz dourada; Cerco Tóxico: a cerca de
//               ESPINHOS que brota em volta do jogador, pingando veneno.
//   Nidoking  — Megachifre: o chifre grande com divisas verdes; Bomba de Lodo: a bola de lodo, o respingo e a poça;
//               Frenesi: as quatro GARRAS que giram com três riscos cada e a veia de raiva; Tremor Venenoso: fendas que
//               borbulham veneno e a onda de lodo em gomos.
//   Rhydon    — Broca: a BROCA que gira na frente do focinho e a rosca que corre pela faixa; Demolidor: o pedregulho que
//               cai com ele e estilhaça; Lâmina de Pedra: fileiras de LÂMINAS que brotam do chão, uma a uma; Abalo: o
//               chão que racha em todo o setor e joga as pedras para cima, e o aro de pedras que fecha; Terra Arrasada:
//               os mesmos em brasa.
// Viridian é o salão de TERRA: granito escuro, terra solta marrom, fita amarela e preta nas zonas que desabam, poeira
// bege e luz quente das lâmpadas (vermelha na fúria). Por isso aqui o AVISO de terra e pedra é VERDE-ÁGUA (quartzo),
// creme nos golpes de tipo Normal e inseto, magenta nos de veneno; a pedra do golpe é cinza-clara e a terra é clara, com
// contorno quase preto e fio branco tracejado na borda da área. O atlas (assets/vfx/gym_giovanni_motifs.png,
// tools/make_gym_giovanni_motifs.py) repete as células do Bruno e acrescenta as VS_*.
// Custo: os anéis (Magnitude, onda de lodo, Terra Arrasada, o aro do Abalo) e os setores do Abalo são do tamanho da
// tela; saem cedo (antes do ângulo e da distância à forma) e leem o atlas no máximo duas vezes por pixel.

const int GV_HORN = 0;
const int GV_STOMP = 1;
const int GV_BLAST = 2;
const int GV_DIG = 3;
const int GV_MUD = 4;
const int GV_MAGN = 5;
const int GV_TRIPLE = 6;
const int GV_TCRACK = 7;
const int GV_SLAM = 8;
const int GV_STING = 9;
const int GV_POWER = 10;
const int GV_CAGE = 11;
const int GV_MEGA = 12;
const int GV_SLUDGE = 13;
const int GV_POOL = 14;
const int GV_THRASH = 15;
const int GV_PCRACK = 16;
const int GV_PRING = 17;
const int GV_DRILL = 18;
const int GV_WRECK = 19;
const int GV_EDGE = 20;
const int GV_ABALO = 21;
const int GV_ARING = 22;
const int GV_ELEAP = 23;
const int GV_ECRACK = 24;
const int GV_ERING = 25;

const int VS_RHORN = 35;
const int VS_RFOOT = 36;
const int VS_MOLE = 37;
const int VS_MOUND = 38;
const int VS_MUD = 39;
const int VS_SPLAT0 = 40;
const int VS_SPLAT1 = 41;
const int VS_BUB0 = 42;
const int VS_BUB1 = 43;
const int VS_BUB2 = 44;
const int VS_DROP = 45;
const int VS_STING = 46;
const int VS_THORN = 47;
const int VS_KHORN = 48;
const int VS_CLAW = 49;
const int VS_ANGER = 50;
const int VS_DRILL0 = 51;
const int VS_DRILL1 = 52;
const int VS_BLADE = 53;
const int VS_FLAME_L0 = 54;
const int VS_FLAME_L1 = 55;
const int VS_SKULL = 56;
const int VS_CRATER = 33; // a cratera do Bruno desenhada em dobro (S_CRATER + 1)

// Rampas: sombra, meio, luz (índices 2..4 do atlas), acento A (6) e acento B (7).
const int GP_STONE = 0;
const int GP_EARTH = 1;
const int GP_TEAL = 2;
const int GP_VIOLET = 3;
const int GP_IVORY = 4;
const int GP_STEEL = 5;
const int GP_MUD = 6;
const int GP_GOLD = 7;
const int GP_FIRE = 8;
const int GP_RED = 9;
const int GP_CREAM = 10;
const int GP_PINK = 11;
const int GP_KING = 12;
const vec3 GV_RAMP[65] = vec3[65](
	vec3(0.38, 0.35, 0.34), vec3(0.62, 0.58, 0.54), vec3(0.87, 0.83, 0.75), vec3(1.0, 0.86, 0.50), vec3(0.95, 0.92, 0.82), // pedra
	vec3(0.46, 0.32, 0.21), vec3(0.74, 0.57, 0.39), vec3(0.95, 0.84, 0.64), vec3(0.98, 0.56, 0.64), vec3(0.56, 0.42, 0.28), // terra, toupeira
	vec3(0.06, 0.36, 0.36), vec3(0.26, 0.84, 0.76), vec3(0.82, 1.0, 0.95), vec3(0.26, 0.84, 0.76), vec3(0.82, 1.0, 0.95), // aviso de terra
	vec3(0.38, 0.15, 0.52), vec3(0.64, 0.32, 0.84), vec3(0.87, 0.64, 1.0), vec3(0.62, 1.0, 0.36), vec3(0.90, 1.0, 0.60), // veneno
	vec3(0.56, 0.50, 0.44), vec3(0.86, 0.82, 0.72), vec3(1.0, 1.0, 0.94), vec3(0.62, 1.0, 0.36), vec3(0.50, 1.0, 0.42), // chifre
	vec3(0.42, 0.44, 0.50), vec3(0.68, 0.71, 0.76), vec3(0.93, 0.95, 0.98), vec3(1.0, 0.90, 0.40), vec3(1.0, 1.0, 1.0), // broca
	vec3(0.25, 0.22, 0.24), vec3(0.47, 0.42, 0.41), vec3(0.76, 0.71, 0.66), vec3(0.92, 0.88, 0.80), vec3(0.92, 0.88, 0.80), // lama (argila cinzenta: a terra solta do salão é marrom)
	vec3(1.0, 0.62, 0.10), vec3(1.0, 0.86, 0.30), vec3(1.0, 0.98, 0.75), vec3(1.0, 0.50, 0.10), vec3(1.0, 0.90, 0.40), // luz da terra
	vec3(0.90, 0.22, 0.05), vec3(1.0, 0.58, 0.10), vec3(1.0, 0.92, 0.50), vec3(0.84, 0.14, 0.04), vec3(1.0, 0.88, 0.30), // brasa
	vec3(0.62, 0.05, 0.05), vec3(0.96, 0.16, 0.12), vec3(1.0, 0.56, 0.44), vec3(0.96, 0.16, 0.12), vec3(1.0, 0.56, 0.44), // raiva
	vec3(0.34, 0.31, 0.28), vec3(0.70, 0.67, 0.60), vec3(0.97, 0.94, 0.84), vec3(0.70, 0.67, 0.60), vec3(0.97, 0.94, 0.84), // aviso Normal
	vec3(0.46, 0.10, 0.46), vec3(0.96, 0.42, 0.96), vec3(1.0, 0.82, 1.0), vec3(0.96, 0.42, 0.96), vec3(1.0, 0.82, 1.0), // aviso de veneno
	vec3(0.40, 0.20, 0.52), vec3(0.64, 0.38, 0.80), vec3(0.84, 0.66, 0.98), vec3(1.0, 1.0, 1.0), vec3(0.98, 0.96, 0.88)); // mão do Nidoking

const vec3 GV_INK = vec3(0.06, 0.04, 0.035);
const float GV_ECHO = 0.45; // = GymMon.E4_ECHO

// Paleta do aviso: 0 terra e pedra (verde-água), 1 Normal e inseto (creme), 2 veneno (magenta).
EPal gv_pal(int ty) {
	EPal P;
	P.o = GV_INK;
	P.d = vec3(0.05, 0.30, 0.30);
	P.m = vec3(0.16, 0.62, 0.58);
	P.c = vec3(0.30, 0.92, 0.82);
	P.w = vec3(1.0);
	P.a1 = GV_RAMP[GP_EARTH * 5 + 2];
	P.a2 = GV_RAMP[GP_EARTH * 5 + 1];
	if (ty == 1) {
		P.d = vec3(0.34, 0.31, 0.28);
		P.m = vec3(0.70, 0.67, 0.60);
		P.c = vec3(0.97, 0.94, 0.84);
	} else if (ty == 2) {
		P.d = vec3(0.40, 0.08, 0.42);
		P.m = vec3(0.72, 0.26, 0.76);
		P.c = vec3(1.0, 0.50, 1.0);
	}
	return P;
}

// Rampa do fantasma do aviso de cada paleta.
int gv_gr(int ty) {
	return ty == 1 ? GP_CREAM : (ty == 2 ? GP_PINK : GP_TEAL);
}

// Cor do índice `ix` na rampa `rp`. Modo 0 cheio; 1 fantasma (contorno inteiro e miolo em xadrez); 2 clarão; 3 fantasma
// ralo (contorno em xadrez e miolo com um pixel em quatro: o começo do aviso).
vec4 gv_ink(Hz h, int ix, int rp, int mode) {
	if (ix == 0) {
		return vec4(0.0);
	}
	if (mode == 3) {
		if (ix == 1) {
			return bayer2(h.cell) < 0.5 ? vec4(GV_INK, 1.0) : vec4(0.0);
		}
		return bayer4(h.cell) < 0.25 ? vec4(GV_RAMP[rp * 5 + clamp(ix - 2, 0, 2)], 1.0) : vec4(0.0);
	}
	if (ix == 1) {
		return vec4(GV_INK, 1.0);
	}
	if (mode == 1) {
		return bayer2(h.cell) < 0.5 ? vec4(GV_RAMP[rp * 5 + clamp(ix - 2, 0, 2)], 1.0) : vec4(0.0);
	}
	if (mode == 2) {
		return vec4(ix == 2 ? GV_RAMP[rp * 5 + 2] : vec3(1.0), 1.0);
	}
	if (ix <= 4) {
		return vec4(GV_RAMP[rp * 5 + ix - 2], 1.0);
	}
	return vec4(ix == 5 ? vec3(1.0) : GV_RAMP[rp * 5 + ix - 3], 1.0);
}

// Motivo `id` (célula exata do atlas) em `c`, apontado para `dir` (espelhado quando aponta para a esquerda).
vec4 gv_put(Hz h, vec2 c, vec2 dir, int id, int rp, int mode) {
	return gv_ink(h, e4_spr(h, c, dir, id), rp, mode);
}

// Fim do aviso: pisca.
bool gv_hot(BC b) {
	return b.u > 0.72 && mod(b.fr, 2.0) < 1.0;
}

vec4 gv_warn(Hz h, EPal P, BC b, bool locked) {
	return e4_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, locked, 0.0);
}

// Pedra que rola: o desenho vira um quarto de volta a cada quadro.
vec2 gv_turn(float fr) {
	float t = mod(fr, 4.0);
	return t < 1.0 ? vec2(1.0, 0.0) : (t < 2.0 ? vec2(0.0, 1.0) : (t < 3.0 ? vec2(-1.0, 0.0) : vec2(0.0, -1.0)));
}

// `n` motivos em roda em volta de `c`, no raio `rr` (cada pixel só testa o do seu setor).
vec4 gv_round(Hz h, vec2 c, float n, float a0, float rr, vec2 lift, int id, int rp, int mode) {
	vec2 d = h.cw - c - lift;
	float sec = TAU / n;
	float an = a0 + floor((ang(d) - a0) / sec + 0.5) * sec;
	return gv_put(h, gb_snap(c + vec2(cos(an), sin(an)) * rr + lift), BR_E, id, rp, mode);
}

// Cabeça de toupeira saindo do chão em `base`: `rise` 0 (embaixo da terra) a 1 (toda para fora).
vec4 gv_mole(Hz h, vec2 base, float rise, int rp, int mode) {
	if (h.cw.y > base.y + 8.0) {
		return vec4(0.0);
	}
	return gv_put(h, gb_snap(base - vec2(0.0, 13.0 - floor((1.0 - rise) * 17.0) * PX)), BR_E, VS_MOLE, rp, mode);
}

// --- Pistas das investidas (linha de dano 0: só desenho; quem fere é o corpo, na mesma faixa) ---

// Investida de Chifre e Estouro (Rhyhorn) e Megachifre (Nidoking, `mega`): no aviso o CHIFRE-fantasma corre pela pista,
// de novo e de novo, com as divisas; na corrida o chifre vai na frente do corpo. O Rhyhorn levanta poeira e deixa os dois
// sulcos das patas; o Megachifre pisca e arrasta três divisas verdes e riscos brancos. No eco, a estrela onde parou.
vec4 gv_lane(Hz h, EPal P, BC b, bool mega) {
	vec2 lp = h.lp;
	if (lp.x < -10.0) {
		return vec4(0.0);
	}
	vec2 o = floor(lp / PX + 0.5);
	float hw = h.rad * 0.5;
	float hh = max(floor(hw / PX) - 2.0, 3.0);
	int id = mega ? VS_KHORN : VS_RHORN;
	int rp = mega ? GP_IVORY : GP_STONE;
	if (b.warn) {
		bool hot = gv_hot(b);
		float run = floor(fract(b.tq * 1.4) * 8.0) / 8.0;
		vec4 g = gv_put(h, gb_snap(br_w(h, vec2(40.0 + (h.len - 40.0) * run, 0.0))), h.ax, id, hot ? rp : (mega ? GP_CREAM : GP_TEAL),
				hot ? 2 : 1);
		if (g.a > 0.0) {
			return g;
		}
		if (lp.x > 20.0 && lp.x < h.len && abs(o.y) <= 3.0 && br_chev(vec2(mod(o.x - b.fr * 2.0, 16.0), o.y), 9.0, 3.0)) {
			return vec4(hot ? P.w : P.c, 1.0);
		}
		return gv_warn(h, P, b, false);
	}
	float front = gb_front(h);
	if (b.live) {
		vec4 g = gv_put(h, gb_snap(br_w(h, vec2(front + hw + (mega ? 18.0 : 10.0), 0.0)) - vec2(0.0, 14.0)), h.ax, id, rp,
				mega && mod(b.fr, 2.0) < 1.0 ? 2 : 0);
		if (g.a > 0.0) {
			return g;
		}
		if (mega) {
			for (int i = 1; i <= 3; i++) {
				float t0 = floor((front - 30.0 * float(i)) / PX);
				if (t0 > 6.0 && (br_chev(o, t0, hh) || br_chev(o - vec2(1.0, 0.0), t0, hh))) {
					return vec4(GV_RAMP[GP_IVORY * 5 + (i == 1 ? 4 : 3)], 1.0);
				}
			}
			if (lp.x > 0.0 && lp.x < front - hw && abs(o.y) < hh && br_speed(o, b.fr, 3.0, 8.0, 14.0, 5.0, 3.0)) {
				return vec4(1.0);
			}
		} else {
			for (int i = 0; i < 3; i++) {
				float fi = float(i);
				float px = front - 30.0 - 30.0 * fi;
				if (px > 0.0) {
					vec2 c = br_w(h, vec2(px, (mod(fi + b.fr, 2.0) < 1.0 ? -1.0 : 1.0) * (hw * 0.4 + 6.0 * fi))) - vec2(0.0, 6.0 + 6.0 * fi);
					vec4 pf = br_put(h, gb_snap(c), BR_E, i == 0 ? S_DUST0 : (i == 1 ? S_DUST1 : S_DUST2), 1.0, R_DUST, 0);
					if (pf.a > 0.0) {
						return pf;
					}
				}
			}
		}
	}
	if (!mega && lp.x > 4.0 && lp.x < min(front - 8.0, h.len) && (b.live || bayer4(h.cell) >= b.aft / GV_ECHO)) {
		// os dois sulcos das patas: terra clara por cima, tinta por baixo
		float ay = abs(o.y) - floor(hw * 0.55 / PX);
		if (mod(o.x, 7.0) < 4.0 && (ay == 0.0 || ay == 1.0)) {
			return vec4(ay == 0.0 ? GV_RAMP[GP_EARTH * 5 + 2] : GV_INK, 1.0);
		}
	}
	if (b.live) {
		return e4_rim(P, b.sd, h.cell, 1.0);
	}
	vec2 tip = gb_snap(br_w(h, vec2(h.len + hw, 0.0)) - vec2(0.0, 10.0));
	vec4 pw = br_pow(h, tip, 2.0, b.aft, R_IMPACT);
	if (pw.a > 0.0) {
		return pw;
	}
	return br_puffs(h, tip + vec2(0.0, 10.0), 4.0, h.seed, 10.0, 30.0, b.aft, 0.42, R_DUST);
}

// --- Rhyhorn ---

// Terraplenar e a pisada do Estouro (pulso no corpo): no aviso as duas PATAS da frente sobem dos lados do corpo, com a
// sombra embaixo e as rachaduras crescendo até a borda; no golpe batem com a estrela e a terra é empurrada para fora numa
// roda de montes, com o aro de choque; no eco, os montes ficam na borda e somem.
vec4 gv_stomp(Hz h, EPal P, BC b) {
	vec2 d = h.cw - h.o;
	vec2 base = h.o + vec2(d.x < 0.0 ? -30.0 : 30.0, 8.0);
	if (b.warn) {
		if (b.r < 120.0) {
			float lift = b.u > 0.86 ? 18.0 : 10.0 + floor(b.u * 4.0) / 4.0 * 40.0;
			vec4 f = gv_put(h, gb_snap(base - vec2(0.0, 22.0 + lift)), BR_E, VS_RFOOT, GP_STONE, gv_hot(b) ? 2 : 0);
			if (f.a > 0.0) {
				return f;
			}
			if (br_shadow(h, base + vec2(0.0, 2.0), 14.0 - lift * 0.1, 0.5)) {
				return vec4(GV_INK, 0.75);
			}
		}
		float ry = br_rays(b.r, b.a, 9.0, h.rad * b.u, h.seed, 0.0);
		if (ry > 0.5) {
			return vec4(ry < 1.5 ? P.o : P.c, 1.0);
		}
		return gv_warn(h, P, b, false);
	}
	if (b.r < 120.0 && (b.live || b.aft < 0.2)) {
		vec4 f = gv_put(h, gb_snap(base - vec2(0.0, 22.0)), BR_E, VS_RFOOT, GP_STONE, b.f < 1.0 ? 2 : 0);
		if (f.a > 0.0) {
			return f;
		}
		vec4 pw = br_pow(h, base + vec2(0.0, 4.0), 2.0, b.sq, R_IMPACT);
		if (pw.a > 0.0) {
			return pw;
		}
	}
	float q = b.live ? clamp((h.tm - h.tele) / max(h.act, 0.01), 0.0, 1.0) : 1.0;
	q = floor(q * 4.0 + 0.5) / 4.0;
	if (b.live || bayer4(h.cell) >= b.aft / GV_ECHO) {
		vec4 m = gv_round(h, h.o, 14.0, h.seed, h.rad * (0.3 + 0.62 * q), vec2(0.0, -6.0), VS_MOUND, GP_EARTH, b.f < 1.0 ? 2 : 0);
		if (m.a > 0.0) {
			return m;
		}
	}
	if (b.live) {
		if (br_shock(h, b.r, h.rad * q) || br_shock(h, b.r, h.rad * q * 0.6)) {
			return vec4(1.0);
		}
		return e4_rim(P, b.sd, h.cell, 1.0);
	}
	return br_puffs(h, h.o, 8.0, h.seed, h.rad * 0.8, h.rad, b.aft, 0.42, R_DUST);
}

// Rajada de Pedras (salva de bolas): no aviso cada pedra-fantasma treme na boca e o rumo pontilhado cresce, com a seta;
// no golpe a PEDRA voa girando, com grãos de poeira para trás; no eco, uma estrela de lascas.
vec4 gv_blast(Hz h, EPal P, BC b) {
	if (b.aft >= 0.0) {
		return b.aft < 0.25 ? gv_put(h, gb_snap(h.o), BR_E, S_STAR, GP_STONE, 0) : vec4(0.0);
	}
	vec2 o = floor(h.lp / PX + 0.5);
	if (b.warn) {
		bool hot = gv_hot(b);
		vec4 s = gv_put(h, gb_snap(h.o + vec2(mod(b.fr, 2.0) < 1.0 ? 0.0 : PX, 0.0)), BR_E, S_ROCK_M, hot ? GP_STONE : GP_TEAL, hot ? 2 : 1);
		if (s.a > 0.0) {
			return s;
		}
		float tip = floor((24.0 + 52.0 * b.u) / PX);
		if (o.x > 9.0 && o.x < tip && o.y == 0.0 && mod(o.x - b.fr, 5.0) < 3.0) {
			return vec4(hot ? P.w : P.c, 1.0);
		}
		if (br_chev(o, tip, 3.0)) {
			return vec4(hot ? P.w : P.c, 1.0);
		}
		return vec4(0.0);
	}
	if (abs(h.lp.y) > 30.0) {
		return vec4(0.0);
	}
	vec4 s = gv_put(h, gb_snap(h.o), gv_turn(b.fr), S_ROCK_M, GP_STONE, b.f < 1.0 ? 2 : 0);
	if (s.a > 0.0) {
		return s;
	}
	if (o.x < -8.0 && o.x > -24.0) {
		float q = o.x + b.fr * 3.0;
		if (mod(q, 6.0) < 1.0 && o.y == (mod(floor(q / 6.0), 3.0) - 1.0) * 3.0) {
			return vec4(o.x < -16.0 ? BR_M : vec3(1.0), 1.0);
		}
	}
	return vec4(0.0);
}

// --- Dugtrio ---

// Cavar (o círculo anda embaixo da terra atrás do jogador e trava): no aviso o MONTE de terra revolvida anda no meio,
// pulando, com as rachaduras em volta; com a mira travada, as TRÊS CABEÇAS-fantasma sobem do chão; no golpe o Dugtrio
// sai (o corpo dele), com a estrela, pedras para o alto, montes em volta e o aro de choque; no eco, cratera e poeira.
vec4 gv_dig(Hz h, EPal P, BC b) {
	bool locked = b.warn && h.tm > h.tele - h.lock_t;
	if (b.warn) {
		if (locked) {
			bool hot = mod(b.fr, 2.0) < 1.0;
			float rise = floor(clamp((h.tm - h.tele + h.lock_t) / max(h.lock_t, 0.01), 0.0, 1.0) * 3.0 + 1.0) / 4.0;
			for (int i = 0; i < 3; i++) {
				vec2 at = h.o + (i == 0 ? vec2(-18.0, 14.0) : (i == 1 ? vec2(18.0, 14.0) : vec2(0.0, 4.0)));
				vec4 m = gv_mole(h, at, rise * (i == 2 ? 0.85 : 0.65), hot ? GP_EARTH : GP_TEAL, hot ? 2 : 1);
				if (m.a > 0.0) {
					return m;
				}
			}
		} else {
			vec4 m = gv_put(h, gb_snap(h.o - vec2(0.0, 8.0 + (mod(b.fr, 4.0) < 2.0 ? PX : 0.0))), BR_E, VS_MOUND, GP_EARTH, 0);
			if (m.a > 0.0) {
				return m;
			}
		}
		float ry = br_rays(b.r, b.a, 7.0, h.rad * (0.45 + 0.5 * b.u), h.seed, 0.0);
		if (ry > 0.5) {
			return vec4(ry < 1.5 ? P.o : P.c, 1.0);
		}
		return gv_warn(h, P, b, locked);
	}
	if (b.live || b.aft < 0.2) {
		vec4 db = br_debris(h, h.o, 8.0, h.seed, h.rad * 1.05, b.sq, 0.45, R_EARTH);
		if (db.a > 0.0) {
			return db;
		}
		vec4 m = gv_round(h, h.o + vec2(0.0, 6.0), 6.0, h.seed, 44.0, vec2(0.0, -4.0), VS_MOUND, GP_EARTH, b.f < 1.0 ? 2 : 0);
		if (m.a > 0.0) {
			return m;
		}
	}
	if (b.live) {
		float q = clamp(b.sq / max(h.act, 0.01), 0.0, 1.0);
		if (br_shock(h, b.r, h.rad * q) || br_shock(h, b.r, h.rad * q * 0.6)) {
			return vec4(1.0);
		}
		return e4_rim(P, b.sd, h.cell, 1.0);
	}
	vec4 pf = br_puffs(h, h.o, 6.0, h.seed, h.rad * 0.5, h.rad * 0.95, b.aft, 0.42, R_DUST);
	if (pf.a > 0.0) {
		return pf;
	}
	return br_crater(h, h.o + vec2(0.0, 6.0), 3.0, b.aft, GV_ECHO);
}

// Ataque Triplo, as cabeças (três círculos em sequência no jogador): em cada um, no aviso, a CABEÇA-fantasma de toupeira
// vai subindo do chão no meio das rachaduras; no golpe ela salta para fora com pedras e o aro de choque; no eco, afunda.
vec4 gv_triple(Hz h, EPal P, BC b) {
	vec2 base = h.o + vec2(0.0, 14.0);
	if (b.warn) {
		bool hot = gv_hot(b);
		vec4 m = gv_mole(h, base, 0.2 + 0.4 * floor(b.u * 4.0) / 4.0, hot ? GP_EARTH : GP_TEAL, hot ? 2 : 1);
		if (m.a > 0.0) {
			return m;
		}
		float ry = br_rays(b.r, b.a, 6.0, h.rad * b.u, h.seed, 0.0);
		if (ry > 0.5) {
			return vec4(ry < 1.5 ? P.o : P.c, 1.0);
		}
		return gv_warn(h, P, b, false);
	}
	float rise = b.live ? 1.0 : 1.0 - floor(b.aft / 0.25 * 4.0) / 4.0;
	if (rise > 0.0) {
		vec4 m = gv_mole(h, base, rise, GP_EARTH, b.f < 1.0 ? 2 : 0);
		if (m.a > 0.0) {
			return m;
		}
	}
	if (b.live) {
		vec4 db = br_debris(h, h.o, 6.0, h.seed, h.rad * 1.1, b.sq, 0.3, R_EARTH);
		if (db.a > 0.0) {
			return db;
		}
		if (br_shock(h, b.r, h.rad * clamp(b.sq / max(h.act, 0.01), 0.0, 1.0))) {
			return vec4(1.0);
		}
		return e4_rim(P, b.sd, h.cell, 1.0);
	}
	return br_puffs(h, h.o, 5.0, h.seed, h.rad * 0.4, h.rad * 0.9, b.aft, 0.42, R_DUST);
}

// Bomba de Lama (Dugtrio) e Bomba de Lodo (Nidoking, `sludge`): círculos no jogador e em volta. No aviso a BOLA cai do
// alto sobre a sombra que cresce (a de lodo, com a caveira-fantasma no chão); no golpe respinga numa coroa que abre, com
// gotas saltando; no eco, bolhas que estouram. A poça de veneno que fica é do GV_POOL.
vec4 gv_lob(Hz h, EPal P, BC b, bool sludge) {
	int rp = sludge ? GP_VIOLET : GP_MUD;
	if (b.warn) {
		float q = b.u * b.u;
		vec4 s = gv_put(h, gb_snap(h.o - vec2(0.0, 12.0 + 150.0 * (1.0 - q))), BR_E, VS_MUD, rp, gv_hot(b) ? 2 : 0);
		if (s.a > 0.0) {
			return s;
		}
		if (b.r > h.rad + 4.0) {
			return vec4(0.0);
		}
		if (sludge) {
			vec4 k = gv_put(h, gb_snap(h.o), BR_E, VS_SKULL, GP_PINK, 1);
			if (k.a > 0.0) {
				return k;
			}
		}
		if (br_shadow(h, h.o, h.rad * (0.3 + 0.5 * b.u), 0.2 + 0.3 * b.u)) {
			return vec4(GV_INK, 0.75);
		}
		return gv_warn(h, P, b, false);
	}
	if (b.r > h.rad + 40.0) {
		return vec4(0.0);
	}
	if (b.live || bayer4(h.cell) >= b.aft / 0.3) {
		float hop = floor(sin(clamp(b.sq / 0.4, 0.0, 1.0) * PI) * 6.0) * PX;
		vec4 dp = gv_round(h, h.o, 7.0, h.seed, h.rad * (0.55 + 0.6 * clamp(b.sq / 0.4, 0.0, 1.0)), vec2(0.0, -4.0 - hop), VS_DROP, rp, 0);
		if (dp.a > 0.0) {
			return dp;
		}
		vec4 sp = gv_put(h, gb_snap(h.o), BR_E, b.f < 2.0 ? VS_SPLAT0 : VS_SPLAT1, rp, b.f < 1.0 ? 2 : 0);
		if (sp.a > 0.0) {
			return sp;
		}
	}
	if (b.live) {
		return e4_rim(P, b.sd, h.cell, 1.0);
	}
	return gv_round(h, h.o, 3.0, h.seed + 1.0, h.rad * 0.4, vec2(0.0, -b.aft * 20.0), b.aft < 0.2 ? VS_BUB1 : VS_BUB2, rp, 0);
}

// --- Anéis que saem do corpo (Magnitude, a onda de lodo do Tremor Venenoso, a onda da Terra Arrasada) ---

// O pixel fica vazio? Teste só com o raio e o referencial, antes do ângulo e da distância à forma (o anel cobre a tela).
// Desenha só na saída, na faixa atual e, no aviso, nos arcos-fantasma por onde a onda vai passar.
bool gv_nova_idle(Hz h, float r) {
	if (h.tm >= h.tele + h.act) {
		return true;
	}
	if (h.lp.x > 0.0 && abs(h.lp.y) < 12.0) {
		return false;
	}
	if (h.tm < h.tele) {
		float gp = h.reach / 4.0;
		return r > h.len + h.thick * 0.5 + 6.0 && abs(r - floor(r / gp + 0.5) * gp) > 4.0 * PX;
	}
	return abs(r - h.len) > h.thick * 0.5 + 30.0;
}

// `var` 0 Magnitude: arcos em zigue-zague de sismógrafo no aviso; a onda é uma crista de terra dentada com PEDRAS pulando
// na frente. 1 onda de lodo: crista roxa em gomos com fio verde e bolhas (uma caveira a cada quatro). 2 Terra Arrasada:
// crista em brasa com chamas na frente. Divisas claras na saída; nada no eco.
vec4 gv_nova(Hz h, EPal P, BC b, int var) {
	float half_t = h.thick * 0.5;
	bool lane = h.lp.x > 0.0 && abs(h.lp.y) < 12.0;
	int rp = var == 1 ? GP_VIOLET : (var == 2 ? GP_FIRE : GP_EARTH);
	if (b.warn) {
		bool hot = gv_hot(b);
		if (lane && br_exit(h, 44.0, h.reach, b.fr)) {
			return vec4(P.w, 1.0);
		}
		float gp = h.reach / 4.0;
		float kq = floor(b.r / gp + 0.5);
		float arc = b.a * kq * gp;
		float zz = (var == 1 ? floor(abs(sin(arc / 12.0)) * 3.0) : floor(abs(fract(arc / 20.0) - 0.5) * 6.0)) * PX;
		if (kq >= 1.0 && kq <= 4.0 && abs(b.r - kq * gp + zz) < PX && abs(b.a) > h.extra && kq / 4.0 <= b.u * 1.4 + 0.1
				&& fract((arc + b.fr * 4.0) / 40.0) < 0.7) {
			return vec4(hot ? P.w : P.c, 1.0);
		}
		if (b.r > h.len + half_t + 6.0) {
			return vec4(0.0);
		}
		return gv_warn(h, P, b, false);
	}
	if (lane && br_exit(h, max(h.len - half_t, 20.0), min(h.len + 70.0, h.reach), b.fr)) {
		return vec4(1.0);
	}
	float n = h.len < 90.0 ? 8.0 : (h.len < 200.0 ? 12.0 : 18.0);
	float sec = TAU / n;
	float ka = floor(b.a / sec + 0.5);
	float an = ka * sec;
	if (abs(an) > h.extra + 0.14 && h.len < h.reach - 6.0) {
		vec2 c = h.o + (h.ax * cos(an) + h.ay * sin(an)) * (h.len + half_t - 4.0);
		float hop = mod(b.fr + ka, 3.0) < 1.0 ? 10.0 : (mod(b.fr + ka, 3.0) < 2.0 ? 4.0 : 0.0);
		vec4 f;
		if (var == 0) {
			f = gv_put(h, gb_snap(c - vec2(0.0, 4.0 + hop)), gv_turn(b.fr + ka), mod(ka, 2.0) < 1.0 ? S_ROCK_M : S_ROCK_S, GP_STONE, b.f < 1.0 ? 2 : 0);
		} else if (var == 1) {
			f = gv_put(h, gb_snap(c - vec2(0.0, 2.0 + hop)), BR_E, mod(ka, 4.0) < 1.0 ? VS_SKULL : (mod(b.fr + ka, 6.0) < 3.0 ? VS_BUB0 : VS_BUB1),
					GP_VIOLET, b.f < 1.0 ? 2 : 0);
		} else {
			f = gv_put(h, gb_snap(c - vec2(0.0, 8.0)), BR_E, mod(b.fr + ka, 4.0) < 2.0 ? S_FLAME0 : S_FLAME1, GP_FIRE, b.f < 1.0 ? 2 : 0);
		}
		if (f.a > 0.0) {
			return f;
		}
	}
	if (b.sd < 0.0) {
		// a crista: dentes (terra, brasa) ou gomos (lodo) na frente da faixa, miolo em xadrez atrás, luz no fio
		float arc = b.a * h.len;
		float tooth = var == 1 ? abs(sin(arc / 12.0)) : abs(fract(arc / 18.0) - 0.5) * 2.0;
		float e = b.r - h.len - half_t + 4.0 + floor(tooth * 5.0) * PX;
		if (e > -PX && e <= 0.0) {
			return vec4(GV_INK, 1.0);
		}
		if (e > -2.0 * PX && e <= -PX) {
			return vec4(var == 1 ? GV_RAMP[GP_VIOLET * 5 + 3] : GV_RAMP[rp * 5 + 2], 1.0);
		}
		if (e > -5.0 * PX && e <= -2.0 * PX) {
			return vec4(GV_RAMP[rp * 5 + 1], 1.0);
		}
		if (e > -9.0 * PX && e <= -5.0 * PX && bayer2(h.cell) < 0.5) {
			return vec4(GV_RAMP[rp * 5], 1.0);
		}
		if (e <= -9.0 * PX && bayer4(h.cell) < 0.12) {
			return vec4(var == 0 ? BR_M : GV_RAMP[rp * 5 + 1], 1.0);
		}
	}
	return e4_rim(P, b.sd, h.cell, 1.0);
}

// --- Fendas que saem do corpo (linhas em sequência) ---

// Uma rachadura em zigue-zague pela faixa e, de 52 em 52 px (40 nas lâminas), o que brota dela, em pé, um depois do
// outro, do corpo para a ponta. `var` 0 Ataque Triplo: montes de terra (a toupeira correndo embaixo) e a CABEÇA que sai
// na ponta; 1 Poder da Terra: colunas de luz dourada; 2 Tremor Venenoso: bolhas de veneno e caveiras, fio verde na fenda;
// 3 Lâmina de Pedra: LÂMINAS de pedra que sobem do chão; 4 Terra Arrasada: labaredas, fenda em brasa. No aviso a
// rachadura cresce até a frente do tempo e o que vai brotar aparece em fantasma, só a ponta; no eco some em pontilhado.
vec4 gv_fiss(Hz h, EPal P, BC b, int var, int ty) {
	vec2 lp = h.lp;
	float hw = h.rad * 0.5;
	if (lp.x < -24.0 || lp.x > h.len + 40.0) {
		return vec4(0.0);
	}
	float tall = var == 3 ? 92.0 : 56.0;
	if (abs(lp.y) > hw + 26.0) {
		// só o que está em pé chega aqui: o pé dele fica na faixa, até `tall` px abaixo deste pixel
		float t = -lp.y / (abs(h.ax.x) < 0.25 ? (h.ax.x < 0.0 ? -0.25 : 0.25) : h.ax.x);
		if (t < -8.0 || t > tall) {
			return vec4(0.0);
		}
	}
	vec2 o = floor(lp / PX + 0.5);
	float sd0 = h.seed * 7.0 + 1.0;
	float sp = var == 3 ? 40.0 : 52.0;
	float up = var == 3 ? 38.0 : (var == 0 ? 8.0 : (var == 2 ? 10.0 : 20.0)); // do pé ao meio da célula
	float since = h.tm - h.tele;
	float k0 = floor((lp.x + up * h.ax.y) / sp + 0.5);
	float fwd = h.ax.y >= 0.0 ? 1.0 : -1.0;
	for (int j = 0; j < 3; j++) {
		float kk = k0 + (j == 0 ? fwd : (j == 1 ? 0.0 : -fwd)); // o de baixo na tela primeiro (fica na frente)
		float x = kk * sp;
		if (kk < 1.0 || x > h.len - 6.0) {
			continue;
		}
		bool last = x + sp > h.len - 6.0;
		vec2 base = gb_snap(br_w(h, vec2(x, (mod(kk, 2.0) < 1.0 ? 1.0 : -1.0) * hw * 0.3)));
		if (h.cw.y > base.y + 6.0) {
			continue;
		}
		int id = VS_MOUND;
		int rp = GP_EARTH;
		if (var == 0 && last) {
			id = VS_MOLE;
		} else if (var == 1) {
			id = mod(kk, 2.0) < 1.0 ? S_ROCK_L : (mod(b.fr + kk, 4.0) < 2.0 ? S_POW_A : S_POW_B);
			rp = mod(kk, 2.0) < 1.0 ? GP_STONE : GP_GOLD;
		} else if (var == 4) {
			id = mod(b.fr + kk, 4.0) < 2.0 ? VS_FLAME_L0 : VS_FLAME_L1;
			rp = GP_FIRE;
		} else if (var == 2) {
			id = mod(kk, 3.0) < 1.0 ? VS_SKULL : (mod(b.fr + kk * 2.0, 6.0) < 3.0 ? VS_BUB0 : VS_BUB1);
			rp = GP_VIOLET;
		} else if (var == 3) {
			id = VS_BLADE;
			rp = GP_STONE;
		}
		float cup = id == VS_MOLE ? 13.0 : (id == S_POW_A || id == S_POW_B ? 14.0 : up);
		vec4 s = vec4(0.0);
		if (b.warn) {
			if (x < h.len * b.u + 4.0) {
				bool hot = gv_hot(b);
				s = gv_put(h, base - vec2(0.0, cup - tall * 0.5), BR_E, id, hot ? rp : gv_gr(ty), hot ? 2 : 1); // só a ponta fora do chão
			}
		} else {
			float age = since - x / max(h.len, 1.0) * 0.2;
			if (age >= 0.0) {
				float rise = clamp(floor(age / 0.1 * 3.0 + 1.0) / 3.0, 0.0, 1.0);
				float sink = b.aft < 0.0 ? 0.0 : floor(b.aft / GV_ECHO * 4.0) / 4.0;
				if (var == 2) {
					s = gv_put(h, base - vec2(0.0, cup + floor(mod(age, 0.5) * 24.0) * PX * (id == VS_SKULL ? 0.3 : 1.0)), BR_E,
							id != VS_SKULL && mod(age, 0.5) > 0.4 ? VS_BUB2 : id, rp, age < 0.09 ? 2 : 0);
				} else {
					s = gv_put(h, base - vec2(0.0, cup - floor((1.0 - rise + sink) * tall * 0.5 / PX) * PX), BR_E, id, rp, age < 0.09 ? 2 : 0);
				}
				if (b.aft >= 0.0 && bayer4(h.cell) < b.aft / GV_ECHO) {
					s = vec4(0.0);
				}
			}
		}
		if (s.a > 0.0) {
			return s;
		}
	}
	if (abs(lp.y) > hw + 4.0 || lp.x > h.len + hw) {
		return vec4(0.0);
	}
	if (abs(o.y) > 5.0) {
		// longe da rachadura (o zigue-zague não passa de 2 pixels de arte do eixo): só o contorno, sem os sorteios dela
		if (b.warn) {
			return gv_warn(h, P, b, false);
		}
		return b.live ? e4_rim(P, b.sd, h.cell, 1.0) : vec4(0.0);
	}
	bool core = o.x > 1.0 && (br_crack(o, sd0) || br_crack(o + vec2(0.0, 1.0), sd0));
	if (b.warn) {
		if (o.x * PX < h.len * b.u) {
			if (core) {
				return vec4(P.o, 1.0);
			}
			if (o.x > 1.0 && br_crack(o - vec2(0.0, 1.0), sd0)) {
				return vec4(gv_hot(b) ? P.w : P.c, 1.0);
			}
		}
		return gv_warn(h, P, b, false);
	}
	if (b.aft >= 0.0 && bayer4(h.cell) < b.aft / GV_ECHO) {
		return vec4(0.0);
	}
	if (o.x * PX < h.len * clamp(since / 0.2, 0.0, 1.0) && o.x * PX < h.len) {
		if (core || (o.x > 1.0 && br_crack(o - vec2(0.0, 1.0), sd0))) {
			return vec4(GV_INK, 1.0);
		}
		if (o.x > 1.0 && (br_crack(o - vec2(0.0, 2.0), sd0) || br_crack(o + vec2(0.0, 2.0), sd0))) {
			vec3 edge = var == 1 ? GV_RAMP[GP_GOLD * 5 + 1] : (var == 2 ? GV_RAMP[GP_VIOLET * 5 + 3]
					: (var == 4 ? GV_RAMP[GP_FIRE * 5 + (mod(b.fr + o.x, 6.0) < 3.0 ? 1 : 0)] : GV_RAMP[GP_EARTH * 5 + 2]));
			return vec4(edge, 1.0);
		}
	}
	return b.live ? e4_rim(P, b.sd, h.cell, 1.0) : vec4(0.0);
}

// --- Saltos (o círculo segue o jogador e trava; o corpo cai nele) ---

// `var` 0 Pancada (Nidoqueen): no aviso a sombra cresce e um alvo tracejado fecha; travada, riscos da queda; no golpe a
// estrela grande, dois aros de choque, rachaduras e pedras. 1 Demolidor (Rhydon): o PEDREGULHO cai do alto junto com ele
// e estilhaça em seis pedras que voam. 2 Terra Arrasada: o mesmo em brasa, com chamas no eco. No eco, cratera e poeira.
vec4 gv_leap(Hz h, EPal P, BC b, int var) {
	bool locked = b.warn && h.tm > h.tele - h.lock_t;
	vec2 d = h.cw - h.o;
	if (b.warn) {
		bool hot = locked && mod(b.fr, 2.0) < 1.0;
		if (var >= 1) {
			float q = floor(b.u * b.u * 10.0) / 10.0;
			vec4 s = gv_put(h, gb_snap(h.o - vec2(0.0, 44.0 + 170.0 * (1.0 - q))), BR_E, S_ROCK_L + 1, var == 2 && hot ? GP_FIRE : GP_STONE, hot ? 2 : 0);
			if (s.a > 0.0) {
				return s;
			}
		}
		if (b.r > h.rad + 4.0) {
			return vec4(0.0);
		}
		if (var == 0) {
			float rr = h.rad * (1.0 - 0.6 * floor(fract(b.tq * 1.6) * 6.0) / 6.0);
			if (abs(b.r - rr) < PX && fract(b.a * 4.0 / TAU + 0.125) < 0.5) {
				return vec4(hot ? P.w : P.c, 1.0);
			}
			if (locked) {
				vec2 o = floor(d / PX + 0.5);
				if (mod(o.x, 8.0) == 0.0 && mod(o.y - b.fr * 6.0 + floor(h21(vec2(o.x, 2.0)) * 14.0), 14.0) < 6.0) {
					return vec4(P.w, 1.0);
				}
			}
		}
		if (br_shadow(h, h.o, h.rad * (0.35 + 0.55 * b.u), 0.25 + 0.3 * b.u)) {
			return vec4(GV_INK, 0.75);
		}
		return gv_warn(h, P, b, locked);
	}
	if (b.r > h.rad * 1.3 + 50.0) {
		return vec4(0.0);
	}
	float since = h.tm - h.tele;
	if (b.live || b.aft < 0.2) {
		if (var >= 1) {
			float q = clamp(since / 0.4, 0.0, 1.0);
			float sec = TAU / 6.0;
			float kk = floor((ang(d + vec2(0.0, sin(q * PI) * 34.0)) - h.seed) / sec + 0.5);
			float an = h.seed + kk * sec;
			vec2 c = h.o + vec2(cos(an), sin(an)) * h.rad * (0.3 + 0.85 * q) - vec2(0.0, floor(sin(q * PI) * 17.0) * PX);
			vec4 s = gv_put(h, gb_snap(c), gv_turn(b.fr + kk), S_ROCK_L, var == 2 ? GP_FIRE : GP_STONE, b.f < 1.0 ? 2 : 0);
			if (s.a > 0.0) {
				return s;
			}
		} else {
			vec4 db = br_debris(h, h.o, 10.0, h.seed, h.rad * 1.05, b.sq, 0.4, R_EARTH);
			if (db.a > 0.0) {
				return db;
			}
		}
		vec4 pw = br_pow(h, h.o, 3.0, b.sq, var == 2 ? R_FIRE : R_IMPACT);
		if (pw.a > 0.0) {
			return pw;
		}
	}
	if (b.live) {
		float q = clamp(since / max(h.act, 0.01), 0.0, 1.0);
		if (br_shock(h, b.r, h.rad * q) || br_shock(h, b.r, h.rad * q * 0.6)) {
			return vec4(1.0);
		}
		float ry = br_rays(b.r, b.a, 9.0, h.rad * 0.95, h.seed, 0.0);
		if (ry > 0.5) {
			return vec4(ry < 1.5 ? GV_INK : (var == 2 ? GV_RAMP[GP_FIRE * 5 + 1] : P.c), 1.0);
		}
		return e4_rim(P, b.sd, h.cell, 1.0);
	}
	if (var == 2 && bayer4(h.cell) >= b.aft / GV_ECHO) {
		vec4 f = gv_round(h, h.o, 7.0, h.seed, h.rad * 0.7, vec2(0.0, -8.0), mod(b.fr, 4.0) < 2.0 ? S_FLAME0 : S_FLAME1, GP_FIRE, 0);
		if (f.a > 0.0) {
			return f;
		}
	}
	vec4 pf = br_puffs(h, h.o, 7.0, h.seed, h.rad * 0.6, h.rad, b.aft, 0.42, R_DUST);
	if (pf.a > 0.0) {
		return pf;
	}
	return br_crater(h, h.o, 3.0, b.aft, GV_ECHO);
}

// --- Nidoqueen ---

// Ferroada Venenosa (ondas de bolas em roda): no aviso os FERRÕES-fantasma ficam em roda no corpo, apontados para fora,
// recuando, com o rumo pontilhado; no golpe cada ferrão voa de ponta, roxo com a ponta verde de veneno e um fio de
// pingos atrás; no eco, a bolha que estoura.
vec4 gv_sting(Hz h, EPal P, BC b) {
	if (b.aft >= 0.0) {
		return b.aft < 0.2 ? gv_put(h, gb_snap(h.o), BR_E, VS_BUB2, GP_VIOLET, 0) : vec4(0.0);
	}
	vec2 o = floor(h.lp / PX + 0.5);
	if (b.warn) {
		bool hot = gv_hot(b);
		vec4 s = gv_put(h, gb_snap(h.o + h.ax * (30.0 - 6.0 * floor(b.u * 3.0) / 3.0)), h.ax, VS_STING, hot ? GP_VIOLET : GP_PINK, hot ? 2 : 1);
		if (s.a > 0.0) {
			return s;
		}
		if (o.x > 27.0 && o.x < 27.0 + floor(14.0 * b.u) && o.y == 0.0 && mod(o.x - b.fr, 4.0) < 2.0) {
			return vec4(hot ? P.w : P.c, 1.0);
		}
		return vec4(0.0);
	}
	if (abs(h.lp.y) > 14.0) {
		return vec4(0.0);
	}
	vec4 s = gv_put(h, gb_snap(h.o), h.ax, VS_STING, GP_VIOLET, b.f < 1.0 ? 2 : 0);
	if (s.a > 0.0) {
		return s;
	}
	if (o.x < -11.0 && o.x > -19.0 && o.y == 0.0 && mod(o.x + b.fr * 2.0, 4.0) < 2.0) {
		return vec4(GV_RAMP[GP_VIOLET * 5 + 3], 1.0);
	}
	return vec4(0.0);
}

// Cerco Tóxico, a cerca (anel parado em volta do jogador, com a saída do lado oposto ao corpo): os ESPINHOS da Nidoqueen
// em pé, lado a lado. No aviso sobem do chão em fantasma magenta; no golpe ficam de pé, roxos, com a gota verde na ponta,
// tremendo; divisas na saída; no eco afundam.
vec4 gv_cage(Hz h, EPal P, BC b) {
	float R = h.len;
	if (abs(b.r - R) > h.thick * 0.5 + 64.0) {
		return vec4(0.0);
	}
	if (b.aft < 0.0 && h.lp.x > 0.0 && abs(h.lp.y) < 12.0 && br_exit(h, R - 30.0, R + 34.0, b.fr)) {
		return vec4(b.warn ? P.c : P.w, 1.0);
	}
	float n = floor(TAU * R / 34.0);
	float sec = TAU / n;
	vec2 d = h.cw - h.o + vec2(0.0, 22.0);
	float k0 = floor(ang(d) / sec + 0.5);
	float fwd = cos(k0 * sec) >= 0.0 ? 1.0 : -1.0;
	bool hot = b.warn && gv_hot(b);
	float rise = b.warn ? 0.25 + 0.5 * floor(b.u * 4.0) / 4.0 : (b.live ? 1.0 : 1.0 - floor(b.aft / GV_ECHO * 4.0) / 4.0);
	for (int j = 0; j < 3; j++) {
		float kk = k0 + (j == 0 ? fwd : (j == 1 ? 0.0 : -fwd)); // o de baixo na tela primeiro
		float an = kk * sec;
		vec2 rd = vec2(cos(an), sin(an));
		if (abs(atan(dot(rd, h.ay), dot(rd, h.ax))) < h.extra + 0.07) {
			continue;
		}
		vec2 base = gb_snap(h.o + rd * R);
		if (h.cw.y > base.y + 6.0) {
			continue;
		}
		vec2 shake = b.live && mod(b.fr + kk, 4.0) < 1.0 ? vec2(PX, 0.0) : vec2(0.0);
		vec4 t = gv_put(h, base + shake - vec2(0.0, 22.0 - floor((1.0 - rise) * 28.0) * PX), vec2(mod(kk, 2.0) < 1.0 ? 1.0 : -1.0, 0.0), VS_THORN,
				b.warn && !hot ? GP_PINK : GP_VIOLET, b.warn ? (hot ? 2 : 1) : (b.f < 1.0 ? 2 : 0));
		if (t.a > 0.0) {
			return t;
		}
	}
	if (b.warn) {
		return gv_warn(h, P, b, false);
	}
	return b.live ? e4_rim(P, b.sd, h.cell, 1.0) : vec4(0.0);
}

// --- Nidoking ---

// Poça de veneno que fica no chão (Bomba de Lodo): borda ondulada com contorno e fio verde tracejado que corre, miolo
// roxo ralo e três bolhas que crescem e estouram; nasce crescendo e some em pontilhado. O chão aparece entre os pontos.
vec4 gv_pool(Hz h, BC b) {
	if (b.warn || b.aft >= 0.0 || br_gone(h, b.sq, 0.5)) {
		return vec4(0.0);
	}
	float R = h.rad * (0.4 + 0.6 * floor(clamp(b.sq / 0.2, 0.0, 1.0) * 4.0) / 4.0);
	float rr = b.r - floor(sin(b.a * 5.0 + h.seed * 9.0) * 1.5 + 0.5) * PX;
	if (rr > R) {
		return vec4(0.0);
	}
	if (rr > R - PX) {
		return vec4(GV_INK, 1.0);
	}
	if (rr > R - 2.0 * PX) {
		return vec4(fract((b.a * b.r + b.fr * 3.0) / 14.0) < 0.5 ? GV_RAMP[GP_VIOLET * 5 + 3] : GV_RAMP[GP_VIOLET * 5 + 1], 1.0);
	}
	float sec = TAU / 3.0;
	float kk = floor((b.a - h.seed * 6.0) / sec + 0.5);
	float an = h.seed * 6.0 + kk * sec;
	float ph = mod(b.fr + kk * 3.0, 9.0);
	vec4 bub = gv_put(h, gb_snap(br_w(h, R * 0.5 * vec2(cos(an), sin(an)))), BR_E, ph < 4.0 ? VS_BUB0 : (ph < 7.0 ? VS_BUB1 : VS_BUB2), GP_VIOLET, 0);
	if (bub.a > 0.0) {
		return bub;
	}
	return bayer4(h.cell) < 0.3 ? vec4(GV_RAMP[GP_VIOLET * 5 + (bayer4(h.cell) < 0.1 ? 1 : 0)], 1.0) : vec4(0.0);
}

// Frenesi (quatro linhas que giram em volta do corpo e invertem): cada linha é um golpe de GARRA: a mão do Nidoking na
// ponta e os três riscos das unhas correndo por ela; a veia de raiva pula em cima da cabeça. No aviso, garras-fantasma e
// riscos pontilhados; no eco, as garras somem em pontilhado.
vec4 gv_thrash(Hz h, EPal P, BC b) {
	vec2 lp = h.lp;
	if (lp.x < -30.0) {
		return vec4(0.0);
	}
	if (b.aft < 0.0) {
		bool pop = mod(b.fr, 6.0) < 3.0;
		vec4 a = gv_put(h, gb_snap(h.o + vec2(pop ? 20.0 : -18.0, pop ? -46.0 : -52.0)), BR_E, VS_ANGER, GP_RED, b.warn && !pop ? 1 : 0);
		if (a.a > 0.0) {
			return a;
		}
	}
	bool hot = b.warn && gv_hot(b);
	if (b.aft < 0.0 || bayer4(h.cell) >= b.aft / GV_ECHO) {
		vec4 c = gv_put(h, gb_snap(br_w(h, vec2(h.len - 22.0, 0.0))), h.ax, VS_CLAW, b.warn && !hot ? GP_CREAM : GP_KING,
				b.warn ? (hot ? 2 : 1) : (b.f < 1.0 ? 2 : 0));
		if (c.a > 0.0) {
			return c;
		}
	}
	if (b.aft >= 0.0) {
		return vec4(0.0);
	}
	vec2 o = floor(lp / PX + 0.5);
	if (lp.x > 34.0 && lp.x < h.len - 44.0 && (o.y == 0.0 || abs(o.y) == 4.0)) {
		if (b.warn) {
			if (mod(o.x, 6.0) < 2.0) {
				return vec4(hot ? P.w : P.c, 1.0);
			}
		} else if (mod(o.x - b.fr * 5.0 + o.y * 1.5, 16.0) < 10.0) {
			return vec4(o.y == 0.0 ? vec3(1.0) : GV_RAMP[GP_KING * 5 + 2], 1.0);
		}
	}
	if (b.warn) {
		return gv_warn(h, P, b, false);
	}
	return e4_rim(P, b.sd, h.cell, clamp((h.act - b.sq) / 0.2, 0.0, 1.0));
}

// --- Rhydon ---

// Broca (feixe que mira, trava e varre): a BROCA do chifre gira na frente do focinho (dois quadros da rosca) e a rosca
// corre pela faixa em riscos inclinados, com a faísca na ponta. No aviso, a broca-fantasma gira devagar, a rosca é
// pontilhada e os traços do lado para onde vai varrer correm pela borda; no eco, uns grãos.
vec4 gv_drill(Hz h, EPal P, BC b) {
	vec2 lp = h.lp;
	if (lp.x < -10.0 || lp.x > h.len + 30.0) {
		return vec4(0.0);
	}
	vec2 o = floor(lp / PX + 0.5);
	float hw = h.rad * 0.5;
	bool locked = b.warn && h.tm > h.tele - h.lock_t;
	bool hot = locked && mod(b.fr, 2.0) < 1.0;
	if (b.aft >= 0.0) {
		if (abs(lp.y) < hw && lp.x > 90.0 && lp.x < h.len && mod(o.x, 9.0) == 0.0 && abs(o.y) <= 1.0 && bayer4(h.cell) >= b.aft / GV_ECHO) {
			return vec4(P.m, 1.0);
		}
		return vec4(0.0);
	}
	float turn = b.warn && !locked ? floor(b.fr / 3.0) : b.fr;
	vec4 g = gv_put(h, gb_snap(br_w(h, vec2(36.0, 0.0))), h.ax, mod(turn, 2.0) < 1.0 ? VS_DRILL0 : VS_DRILL1, b.warn && !hot ? GP_CREAM : GP_STEEL,
			b.warn ? (hot ? 2 : 1) : (b.f < 1.0 ? 2 : 0));
	if (g.a > 0.0) {
		return g;
	}
	if (lp.x > 72.0 && lp.x < h.len - 6.0 && abs(lp.y) < hw - 2.0) {
		float amp = floor((hw - 4.0) / PX);
		float y = floor((mod(o.x - turn * (b.warn ? 2.0 : 5.0), 24.0) / 24.0 * 2.0 - 1.0) * amp + 0.5);
		float e = o.y - y;
		if (b.warn) {
			if (e == 0.0 && mod(o.x, 2.0) < 1.0) {
				return vec4(hot ? P.w : P.c, 1.0);
			}
		} else if (e == 0.0 || e == 1.0) {
			return vec4(e == 0.0 ? vec3(1.0) : GV_RAMP[GP_STEEL * 5 + 1], 1.0);
		} else if (e == 2.0) {
			return vec4(GV_INK, 1.0);
		}
	}
	if (b.warn) {
		float sd = lp.y * (h.spin < 0.0 ? -1.0 : 1.0);
		if (sd > hw + 4.0 && sd < hw + 9.0 && lp.x > 60.0 && lp.x < h.len && fract((lp.x - b.fr * 6.0) / 40.0) < 0.3) {
			return vec4(P.w, 1.0);
		}
		return gv_warn(h, P, b, locked);
	}
	if (mod(b.fr, 2.0) < 1.0) {
		vec4 st = gv_put(h, gb_snap(br_w(h, vec2(h.len, 0.0))), BR_E, S_STAR, GP_GOLD, 0);
		if (st.a > 0.0) {
			return st;
		}
	}
	return e4_rim(P, b.sd, h.cell, 1.0);
}

// Abalo, os setores (três quartos da arena): o chão racha por toda parte. Uma grade larga presa ao centro da arena, com
// o chão aparecendo entre as peças: no aviso, as rachaduras em estrela em fantasma (ralo e depois firme); no golpe, cada
// uma joga a PEDRA para cima, com o buraco embaixo; no eco, os buracos somem. No máximo duas leituras do atlas por pixel.
vec4 gv_abalo(Hz h, EPal P, BC b) {
	if (b.sd > 36.0) {
		return vec4(0.0);
	}
	float row = floor(h.rel.y / 96.0);
	float brick = mod(row, 2.0) * 48.0; // fiadas desencontradas, como tijolo
	vec2 id = vec2(floor((h.rel.x + brick) / 96.0), row);
	float hv = h21(id + 3.0);
	vec2 cr = (id + vec2(0.27 + 0.46 * fract(hv * 17.0), 0.58 + 0.26 * fract(hv * 31.0))) * 96.0 - vec2(brick, 0.0);
	if (hv < 0.8 && sd_cone(vec2(dot(cr, h.ax), dot(cr, h.ay)), h.rad, h.reach) < -1.0) {
		vec2 at = gb_snap(h.o + cr);
		vec4 f = vec4(0.0);
		if (b.warn) {
			bool hot = gv_hot(b);
			// as rachaduras são fios finos: no fantasma saem inteiras (ralas na 1ª metade do aviso) e o buraco, escuro
			int ix = e4_spr(h, at, BR_E, VS_CRATER);
			if (ix == 1) {
				f = vec4(P.d, 1.0);
			} else if (ix > 1 && (b.u >= 0.5 || bayer2(h.cell) < 0.5)) {
				f = vec4(hot ? P.w : P.c, 1.0);
			}
		} else if (b.live) {
			float q = clamp((h.tm - h.tele) / max(h.act, 0.01), 0.0, 1.0);
			f = gv_put(h, at - vec2(0.0, 12.0 + floor(sin(q * PI) * 16.0) * PX), gv_turn(b.fr + floor(hv * 4.0)), S_ROCK_L, GP_STONE, b.f < 1.0 ? 2 : 0);
			if (f.a <= 0.0) {
				f = gv_put(h, at, BR_E, VS_CRATER, GP_EARTH, 0);
			}
		} else if (bayer4(h.cell) >= b.aft / GV_ECHO) {
			f = gv_put(h, at, BR_E, VS_CRATER, GP_EARTH, 0);
		}
		if (f.a > 0.0) {
			return f;
		}
	}
	if (b.warn) {
		return gv_warn(h, P, b, false);
	}
	return b.live ? e4_rim(P, b.sd, h.cell, 1.0) : vec4(0.0);
}

// Abalo, o aro que fecha (anel do tamanho da arena, com a saída no setor que ficou livre): o pixel fica vazio? Só com o
// raio e o referencial, antes do ângulo e da distância à forma.
bool gv_ring_idle(Hz h, float r) {
	if (h.tm >= h.tele + h.act) {
		return true;
	}
	if (h.lp.x > 0.0 && abs(h.lp.y) < 12.0 && r > h.len - 80.0) {
		return false;
	}
	return abs(r - h.len) > h.thick * 0.5 + 30.0;
}

// PEDRAS em roda na faixa do anel, rolando para dentro (verde-água no aviso, na borda da arena), e as divisas na saída.
vec4 gv_ring(Hz h, EPal P, BC b) {
	bool hot = b.warn && gv_hot(b);
	if (h.lp.x > 0.0 && abs(h.lp.y) < 12.0 && br_exit(h, max(h.len - 76.0, 20.0), h.len + 30.0, b.fr)) {
		return vec4(1.0);
	}
	float n = h.len > 250.0 ? 48.0 : (h.len > 130.0 ? 28.0 : 14.0);
	float sec = TAU / n;
	float ka = floor(b.a / sec + 0.5);
	float an = ka * sec;
	if (abs(an) > h.extra + sec * 0.5) {
		vec2 c = h.o + (h.ax * cos(an) + h.ay * sin(an)) * h.len;
		vec4 f = gv_put(h, gb_snap(c - vec2(0.0, 6.0)), b.warn ? BR_E : gv_turn(b.fr + ka), S_ROCK_M, b.warn && !hot ? GP_TEAL : GP_STONE,
				b.warn ? (hot ? 2 : 1) : 0);
		if (f.a > 0.0) {
			return f;
		}
	}
	if (b.warn) {
		return gv_warn(h, P, b, false);
	}
	return e4_rim(P, b.sd, h.cell, 1.0);
}

vec4 gym_giovanni(Hz h, int n) {
	float r = length(h.lp);
	if (h.kind == K_RING) {
		if (r > max(h.len, h.reach) + h.thick * 0.5 + 70.0) {
			return vec4(0.0); // anéis: o quad é quadrado e nenhum desenho passa do raio maior
		}
		if (n != GV_CAGE && (n == GV_ARING ? gv_ring_idle(h, r) : gv_nova_idle(h, r))) {
			return vec4(0.0);
		}
	} else if (n == GV_ABALO && (r > h.reach + 36.0 || h.tm >= h.tele + h.act + GV_ECHO
			|| abs(h.lp.y) * 0.7 - h.lp.x * 0.74 > 40.0)) {
		return vec4(0.0); // setores do Abalo (3/4 da tela): fora do raio ou longe da cunha (meio-ângulo de ~46°), antes do resto
	}
	int ty = (n == GV_SLAM || n == GV_MEGA || n == GV_THRASH || n == GV_DRILL) ? 1
			: ((n == GV_STING || n == GV_CAGE || n == GV_SLUDGE || n == GV_POOL || n == GV_PCRACK || n == GV_PRING) ? 2 : 0);
	EPal P = gv_pal(ty);
	BC b = e4_bc(h, r);
	if (n == GV_HORN || n == GV_MEGA) {
		return gv_lane(h, P, b, n == GV_MEGA);
	}
	if (n == GV_STOMP) {
		return gv_stomp(h, P, b);
	}
	if (n == GV_BLAST) {
		return gv_blast(h, P, b);
	}
	if (n == GV_DIG) {
		return gv_dig(h, P, b);
	}
	if (n == GV_MUD || n == GV_SLUDGE) {
		return gv_lob(h, P, b, n == GV_SLUDGE);
	}
	if (n == GV_MAGN || n == GV_PRING || n == GV_ERING) {
		return gv_nova(h, P, b, n == GV_MAGN ? 0 : (n == GV_PRING ? 1 : 2));
	}
	if (n == GV_TRIPLE) {
		return gv_triple(h, P, b);
	}
	if (n == GV_TCRACK || n == GV_POWER || n == GV_PCRACK || n == GV_EDGE || n == GV_ECRACK) {
		return gv_fiss(h, P, b, n == GV_TCRACK ? 0 : (n == GV_POWER ? 1 : (n == GV_PCRACK ? 2 : (n == GV_EDGE ? 3 : 4))), ty);
	}
	if (n == GV_SLAM || n == GV_WRECK || n == GV_ELEAP) {
		return gv_leap(h, P, b, n == GV_SLAM ? 0 : (n == GV_WRECK ? 1 : 2));
	}
	if (n == GV_STING) {
		return gv_sting(h, P, b);
	}
	if (n == GV_CAGE) {
		return gv_cage(h, P, b);
	}
	if (n == GV_POOL) {
		return gv_pool(h, b);
	}
	if (n == GV_THRASH) {
		return gv_thrash(h, P, b);
	}
	if (n == GV_DRILL) {
		return gv_drill(h, P, b);
	}
	if (n == GV_ABALO) {
		return gv_abalo(h, P, b);
	}
	if (n == GV_ARING) {
		return gv_ring(h, P, b);
	}
	return sk_basic(h);
}
