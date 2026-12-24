// Desenhos dos golpes dos cinco raros da Zona Safari (S2v), no método da Liga: cada golpe é um desenho que se reconhece,
// em três tempos (aviso, golpe, eco), na grade de arte (PX = 2), a 12 quadros por segundo, com o contorno exato da área
// que fere. A ordem SF_* é a de GymMon.E4_SKINS[GymMon.SAFARI]. Atlas: assets/vfx/safari_motifs.png
// (tools/make_safari_motifs.py). O chão do recinto é terra vermelha escura: avisos em creme e na cor do bicho, com o
// contorno quase preto; o eco é o que fica na terra (pegada, sulco, casca, corte).

const int SF_TCHARGE = 0;
const int SF_STOMP = 1;
const int SF_QUAKE = 2;
const int SF_HERD = 3;
const int SF_PUNCH = 4;
const int SF_KCHARGE = 5;
const int SF_SLAM = 6;
const int SF_FURY = 7;
const int SF_EGGS = 8;
const int SF_BASH = 9;
const int SF_HEAL = 10;
const int SF_ROLL = 11;
const int SF_SLASH = 12;
const int SF_SDASH = 13;
const int SF_WING = 14;
const int SF_DANCE = 15;
const int SF_VISE = 16;
const int SF_PCHARGE = 17;
const int SF_BIND = 18;
const int SF_THROW = 19;

const int ZS_BULL_0_0 = 44;
const int ZS_BULL_0_1 = 45;
const int ZS_BULL_0_2 = 46;
const int ZS_BULL_0_3 = 47;
const int ZS_BULL_0_4 = 48;
const int ZS_BULL_0_5 = 49;
const int ZS_BULL_0_6 = 50;
const int ZS_BULL_0_7 = 51;
const int ZS_BULL_1_0 = 52;
const int ZS_BULL_1_1 = 53;
const int ZS_BULL_1_2 = 54;
const int ZS_BULL_1_3 = 55;
const int ZS_BULL_1_4 = 56;
const int ZS_BULL_1_5 = 57;
const int ZS_BULL_1_6 = 58;
const int ZS_BULL_1_7 = 59;
const int ZS_HORNS_X = 60;
const int ZS_HOOF_S = 61;
const int ZS_HOOF = 62;
const int ZS_HOOF_X = 63;
const int ZS_LEG = 64;
const int ZS_SLAB_A = 65;
const int ZS_SLAB_B = 66;
const int ZS_FIST = 67;
const int ZS_FIST_X = 68;
const int ZS_FOOT_S = 69;
const int ZS_FOOT = 70;
const int ZS_FOOT_X = 71;
const int ZS_ANGER = 72;
const int ZS_EGG = 73;
const int ZS_EGG_S = 74;
const int ZS_EGG_M = 75;
const int ZS_SHELL_T = 76;
const int ZS_SHELL_B = 77;
const int ZS_YOLK = 78;
const int ZS_YOLK_S = 79;
const int ZS_BELLY = 80;
const int ZS_PLUS = 81;
const int ZS_SCYTHE = 82;
const int ZS_SCYTHE_X = 83;
const int ZS_AIR = 84;
const int ZS_CUT = 85;
const int ZS_PINCER_O = 86;
const int ZS_PINCER_M = 87;
const int ZS_BOULDER = 88;
const int ZS_POW = 8; // estrela de impacto do Bruno (8 grande, 11 aberta)
const int ZS_POW_B = 11;
const int ZS_DUST0 = 14;
const int ZS_ROCK_M = 19;
const int ZS_ROCK_S = 20;
const int ZS_CRATER = 33;

const int R_HORN = 0;
const int R_HIDE = 1;
const int R_EARTH = 2;
const int R_PRINT = 3;
const int R_MOM = 4;
const int R_PINK = 5;
const int R_RED = 6;
const int R_BLADE = 7;
const int R_WIND = 8;
const int R_CLAW = 9;
const int R_ROCK = 10;
const int R_YOLK = 11;
const int R_POW = 12;
const int R_GRASS = 13;
// contorno, sombra, meio, luz, acento A, acento B
const vec3 SF_RAMP[84] = vec3[84](
	vec3(0.11, 0.05, 0.04), vec3(0.56, 0.40, 0.29), vec3(0.87, 0.75, 0.55), vec3(1.0, 0.95, 0.80), vec3(0.42, 0.21, 0.10), vec3(0.62, 0.35, 0.16), // chifre e topete
	vec3(0.11, 0.05, 0.04), vec3(0.45, 0.22, 0.10), vec3(0.76, 0.46, 0.19), vec3(0.96, 0.74, 0.40), vec3(0.72, 0.74, 0.76), vec3(0.28, 0.14, 0.08), // pelo do Tauros
	vec3(0.09, 0.04, 0.04), vec3(0.34, 0.16, 0.10), vec3(0.68, 0.41, 0.25), vec3(0.95, 0.72, 0.47), vec3(0.95, 0.72, 0.47), vec3(0.34, 0.16, 0.10), // terra levantada
	vec3(0.07, 0.03, 0.03), vec3(0.14, 0.06, 0.05), vec3(0.78, 0.52, 0.32), vec3(1.0, 0.83, 0.58), vec3(1.0, 0.83, 0.58), vec3(0.14, 0.06, 0.05), // pegada afundada
	vec3(0.10, 0.05, 0.04), vec3(0.42, 0.20, 0.08), vec3(0.72, 0.40, 0.15), vec3(0.94, 0.66, 0.34), vec3(1.0, 0.95, 0.82), vec3(0.42, 0.20, 0.08), // couro da mãe, garra creme
	vec3(0.24, 0.05, 0.13), vec3(0.78, 0.33, 0.50), vec3(0.97, 0.62, 0.72), vec3(1.0, 0.86, 0.89), vec3(1.0, 0.16, 0.16), vec3(0.32, 0.02, 0.09), // casca rosa, olho vermelho, fenda
	vec3(0.16, 0.02, 0.03), vec3(0.58, 0.07, 0.07), vec3(0.93, 0.22, 0.14), vec3(1.0, 0.62, 0.38), vec3(1.0, 0.95, 0.82), vec3(0.58, 0.07, 0.07), // fúria
	vec3(0.04, 0.10, 0.06), vec3(0.44, 0.54, 0.44), vec3(0.83, 0.90, 0.76), vec3(0.98, 1.0, 0.90), vec3(0.38, 0.72, 0.30), vec3(0.15, 0.42, 0.20), // lâmina e braço verde
	vec3(0.04, 0.12, 0.13), vec3(0.32, 0.64, 0.62), vec3(0.66, 0.93, 0.88), vec3(0.94, 1.0, 0.98), vec3(0.66, 0.93, 0.88), vec3(0.32, 0.64, 0.62), // vento
	vec3(0.08, 0.06, 0.07), vec3(0.40, 0.40, 0.44), vec3(0.70, 0.70, 0.71), vec3(0.95, 0.95, 0.92), vec3(0.80, 0.46, 0.14), vec3(0.50, 0.25, 0.08), // pinça
	vec3(0.09, 0.06, 0.06), vec3(0.32, 0.24, 0.23), vec3(0.55, 0.45, 0.40), vec3(0.79, 0.69, 0.58), vec3(0.55, 0.45, 0.40), vec3(0.30, 0.15, 0.09), // pedra e terra presa
	vec3(0.22, 0.07, 0.07), vec3(0.88, 0.47, 0.08), vec3(1.0, 0.72, 0.16), vec3(1.0, 0.90, 0.45), vec3(1.0, 0.97, 0.88), vec3(0.88, 0.74, 0.68), // gema e clara
	vec3(0.18, 0.06, 0.04), vec3(0.96, 0.56, 0.16), vec3(1.0, 0.84, 0.38), vec3(1.0, 0.97, 0.80), vec3(1.0, 0.84, 0.38), vec3(0.96, 0.56, 0.16), // batida
	vec3(0.08, 0.09, 0.03), vec3(0.42, 0.42, 0.14), vec3(0.74, 0.68, 0.26), vec3(0.95, 0.90, 0.52), vec3(0.95, 0.90, 0.52), vec3(0.42, 0.42, 0.14)); // capim cortado

EPal sf_pal(vec3 dark, vec3 mid, vec3 main_c) {
	EPal P;
	P.o = vec3(0.09, 0.04, 0.04);
	P.d = dark;
	P.m = mid;
	P.c = main_c;
	P.w = vec3(1.0, 0.98, 0.86);
	P.a1 = main_c;
	P.a2 = mid;
	return P;
}

// Cor do índice `ix` na rampa `rp`. Modo 0 cheio; 1 fantasma (contorno na cor da luz, miolo em xadrez); 2 clarão;
// 3 sombra no chão (pontilhado escuro); 4 vulto (contorno escuro, miolo claro em xadrez).
vec4 sf_ink(vec2 cell, int ix, int rp, int mode) {
	if (ix == 0) {
		return vec4(0.0);
	}
	if (mode == 3) {
		return ix == 1 || bayer2(cell) < 0.5 ? vec4(0.05, 0.02, 0.02, 0.8) : vec4(0.0);
	}
	if (mode == 1) {
		return ix == 1 ? vec4(SF_RAMP[rp * 6 + 3], 1.0) : (bayer2(cell) < 0.5 ? vec4(SF_RAMP[rp * 6 + 2], 1.0) : vec4(0.0));
	}
	if (ix == 1) {
		return vec4(SF_RAMP[rp * 6], 1.0);
	}
	if (mode == 4) {
		return bayer2(cell) < 0.5 ? vec4(ix == 7 || ix == 2 ? SF_RAMP[rp * 6 + 2] : vec3(1.0, 0.90, 0.66), 1.0) : vec4(0.0);
	}
	if (mode == 2) {
		return vec4(ix == 2 || ix == 7 ? vec3(1.0, 0.92, 0.62) : vec3(1.0), 1.0);
	}
	if (ix <= 4) {
		return vec4(SF_RAMP[rp * 6 + ix - 1], 1.0);
	}
	return vec4(ix == 5 ? vec3(1.0) : SF_RAMP[rp * 6 + ix - 2], 1.0);
}

vec4 sf_put(Hz h, vec2 c, vec2 dir, int id, int rp, int mode) {
	return sf_ink(h.cell, e4_spr_raw(h, c, dir, id, false), rp, mode);
}

vec4 sf_flip(Hz h, vec2 c, vec2 dir, int id, int rp, int mode) {
	return sf_ink(h.cell, e4_spr_raw(h, c, dir, id, true), rp, mode);
}

vec2 sf_snap(vec2 p) {
	return floor(p / PX) * PX;
}

vec2 sf_w(Hz h, vec2 l) {
	return h.o + h.ax * l.x + h.ay * l.y;
}

bool sf_hot(BC b) {
	return b.u > 0.72 && mod(b.fr, 2.0) < 1.0;
}

bool sf_locked(Hz h) {
	return h.lock_t > 0.0 && h.tm >= h.tele - h.lock_t;
}

vec4 sf_base(Hz h, EPal P, BC b, bool locked) {
	if (b.warn) {
		return e4_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, locked, 0.0);
	}
	return b.live ? e4_rim(P, b.sd, h.cell, 1.0) : vec4(0.0);
}

// O motivo mais perto entre `n` iguais num círculo de raio `r` em volta de `c`. `aim`: 0 em pé, 1 para fora, −1 para dentro.
vec4 sf_around(Hz h, vec2 c, float n, float a0, float r, int id, int rp, int mode, int aim) {
	float sec = TAU / n;
	float an = a0 + floor((ang(h.cw - c) - a0) / sec + 0.5) * sec;
	vec2 dir = vec2(cos(an), sin(an));
	return sf_put(h, sf_snap(c + dir * r), aim == 0 ? vec2(1.0, 0.0) : dir * float(aim), id, rp, mode);
}

// Poeira de terra: a nuvem `f` (0, 1, 2) do atlas do Bruno.
vec4 sf_dust(Hz h, vec2 c, float f) {
	int ix = e4_spr_raw(h, sf_snap(c), vec2(1.0, 0.0), ZS_DUST0 + int(clamp(f, 0.0, 2.0)), false);
	return ix == 0 ? vec4(0.0) : vec4(ix == 1 ? vec3(0.33, 0.17, 0.11) : (ix == 2 ? vec3(0.62, 0.40, 0.25) : (ix == 3 ? vec3(0.80, 0.58, 0.37) : vec3(0.95, 0.77, 0.53))), 1.0);
}

// Estrela de impacto, `sq` s depois da batida.
vec4 sf_pow(Hz h, vec2 c, float sq) {
	float f = floor(sq * E4_FPS + 0.001);
	if (sq < 0.0 || f > 3.0) {
		return vec4(0.0);
	}
	return sf_put(h, c, vec2(1.0, 0.0), f < 2.0 ? ZS_POW : ZS_POW_B, R_POW, f < 1.0 ? 2 : 0);
}

// Fenda ao longo de +x no referencial `o` (pixels de arte): nós a cada `seg`, alternando até `amp`, meia-largura `w`.
// 3 fundo, 2 parede, 1 beira clara, 0 nada.
int sf_crack(vec2 o, float seg, float amp, float seed, float w) {
	float k = floor(o.x / seg);
	float s = mod(k, 2.0) < 1.0 ? 1.0 : -1.0;
	float a = s * amp * (0.35 + 0.65 * h21(vec2(k, seed)));
	float b = -s * amp * (0.35 + 0.65 * h21(vec2(k + 1.0, seed)));
	float y = o.y - mix(a, b, (o.x - k * seg) / seg);
	float d = abs(y);
	return d < w ? 3 : (d < w + 1.0 ? 2 : (y > 0.0 && d < w + 2.0 ? 1 : 0));
}

vec4 sf_crack_ink(int lv) {
	return lv == 0 ? vec4(0.0) : vec4(lv == 3 ? vec3(0.05, 0.02, 0.02) : (lv == 2 ? vec3(0.22, 0.09, 0.06) : vec3(0.94, 0.70, 0.45)), 1.0);
}

// `n` rachaduras do centro até `r1` px, afinando.
vec4 sf_star_cracks(Hz h, float r, float a, float n, float r0, float r1) {
	if (r < r0 || r > r1) {
		return vec4(0.0);
	}
	float sec = TAU / n;
	float kk = floor((a - h.seed) / sec + 0.5);
	float da = a - h.seed - kk * sec;
	if (abs(da * r) > 16.0) {
		return vec4(0.0);
	}
	return sf_crack_ink(sf_crack(vec2(floor(r / PX), floor(da * r / PX + 0.5)), 6.0, 2.6, h.seed + kk, 1.6 * (1.0 - r / r1)));
}

// Pista das investidas (linha de dano 0; quem fere é o corpo, que tem a largura dela). No aviso o motivo `id` recua na
// frente do corpo e o fantasma corre a pista por cima das pegadas `foot`; na corrida ele vai na ponta, com poeira e
// pegadas afundadas atrás; no eco ficam as pegadas. `step` px entre pegadas, `side` px do eixo; `pup` > 0: um segundo par
// miúdo (o filhote).
vec4 sf_charge(Hz h, EPal P, BC b, int id, int rp, float ahead, int foot, float step, float side, float pup) {
	vec2 lp = h.lp;
	float front = h.len * clamp((h.tm - h.tele) / max(h.act, 0.01), 0.0, 1.0);
	float nose = h.rad * 0.5 + ahead;
	if (b.warn) {
		vec4 g = sf_put(h, sf_w(h, vec2(nose - floor(b.u * 4.0) * 3.0, 0.0)), h.ax, id, rp, sf_hot(b) ? 2 : 0);
		if (g.a > 0.0) {
			return g;
		}
		float run = floor(fract(b.tq * 1.3) * 10.0) / 10.0;
		g = sf_put(h, sf_w(h, vec2(nose + 60.0 + max(0.0, h.len - nose - 90.0) * run, 0.0)), h.ax, id, rp, 1);
		if (g.a > 0.0) {
			return g;
		}
	} else if (b.live) {
		vec4 g = sf_put(h, sf_w(h, vec2(front + nose, 0.0)), h.ax, id, rp, 0);
		if (g.a > 0.0) {
			return g;
		}
		for (int k = 0; k < 3; k++) {
			float kk = float(k);
			vec4 s = sf_dust(h, sf_w(h, vec2(front - 26.0 - kk * 34.0, (mod(kk + b.fr, 2.0) < 1.0 ? -1.0 : 1.0) * (h.rad * 0.34))), kk);
			if (s.a > 0.0 && lp.x > 0.0) {
				return s;
			}
		}
	}
	if (rp == R_PINK && b.aft < 0.0) { // a Chansey sorri; a veia de raiva não
		vec4 g = sf_put(h, sf_snap(sf_w(h, vec2(b.warn ? 0.0 : front, 0.0)) + vec2(h.ax.x < 0.0 ? 30.0 : -30.0, -84.0)), vec2(1.0, 0.0), ZS_ANGER, R_RED, mod(b.fr, 4.0) < 1.0 ? 2 : 0);
		if (g.a > 0.0) {
			return g;
		}
	}
	float upto = b.warn ? h.len * min(1.0, b.u * 1.4) : front;
	if (lp.x > 26.0 && lp.x < upto) {
		float kk = floor(lp.x / step);
		float sd = mod(kk, 2.0) < 1.0 ? -1.0 : 1.0;
		vec4 g = sf_put(h, sf_w(h, vec2((kk + 0.5) * step, sd * side)), h.ax, foot, b.warn ? R_HORN : R_PRINT, b.warn ? 1 : 0);
		if (g.a == 0.0 && pup > 0.0) {
			float k2 = floor(lp.x / (step * 0.6));
			g = sf_put(h, sf_w(h, vec2((k2 + 0.5) * step * 0.6, pup + (mod(k2, 2.0) < 1.0 ? -7.0 : 7.0))), h.ax, ZS_FOOT_S, b.warn ? R_HORN : R_PRINT, 0);
		}
		if (g.a > 0.0 && (b.aft < 0.0 || bayer4(h.cell) > b.aft / 0.45 - 0.15)) {
			return g;
		}
	}
	return sf_base(h, P, b, false);
}

// --- Tauros ---

// Pisão: duas patas enormes descem dos dois lados do corpo e cravam o casco; a terra afunda e racha até a borda.
vec4 sf_stomp(Hz h, EPal P, BC b) {
	vec2 up = vec2(0.0, -1.0);
	float s = h.rel.x < 0.0 ? -1.0 : 1.0;
	vec2 c = sf_snap(h.o + vec2(s * 82.0, 10.0));
	if (b.warn) {
		// a pata sobe com o empinar e desce no fim
		float hgt = b.u < 0.72 ? 24.0 + 12.0 * floor(b.u * 4.0) : 48.0;
		vec4 g = sf_put(h, c + vec2(0.0, -46.0 - hgt), -up, ZS_LEG, R_HIDE, sf_hot(b) ? 2 : (b.u < 0.3 ? 4 : 0));
		if (g.a > 0.0) {
			return g;
		}
		g = sf_put(h, c, up, ZS_HOOF, R_HORN, 3);
		if (g.a > 0.0) {
			return g;
		}
		return sf_base(h, P, b, false);
	}
	float q = max(0.0, b.aft) / 0.45;
	if (b.live) {
		vec4 g = sf_put(h, c + vec2(0.0, -46.0), -up, ZS_LEG, R_HIDE, b.f < 1.0 ? 2 : 0);
		if (g.a > 0.0) {
			return g;
		}
		g = sf_put(h, sf_snap(c + vec2(0.0, 14.0)), up, ZS_POW, R_POW, b.f < 1.0 ? 2 : 0);
		if (g.a > 0.0 && b.f < 3.0) {
			return g;
		}
	} else {
		vec4 g = sf_put(h, c, up, ZS_HOOF_X, R_PRINT, 0);
		if (g.a > 0.0 && bayer4(h.cell) > q - 0.3) {
			return g;
		}
	}
	vec4 z = sf_around(h, h.o - vec2(0.0, 40.0 * sin(min(1.0, b.sq / 0.6) * PI)), 8.0, 0.4, 100.0 + b.sq * 50.0, mod(floor(b.a * 1.27 + 9.0), 2.0) < 1.0 ? ZS_ROCK_M : ZS_ROCK_S, R_EARTH, 0, 0);
	if (z.a > 0.0 && bayer4(h.cell) > q - 0.2) {
		return z;
	}
	if (b.sd < 0.0 && bayer4(h.cell) > q - 0.1) {
		vec4 k = sf_star_cracks(h, b.r, b.a, 9.0, 20.0, h.rad - 2.0);
		if (k.a > 0.0) {
			return k;
		}
	}
	return sf_base(h, P, b, false);
}

// Terremoto: a fenda corre do casco; na batida ela abre e as lajes saltam dos dois lados; no eco, fecha.
vec4 sf_quake(Hz h, EPal P, BC b) {
	vec2 lp = h.lp;
	vec2 o = vec2(floor(lp.x / PX), floor(lp.y / PX + 0.5));
	float hw = h.rad * 0.5 / PX;
	bool in_lane = lp.x > 0.0 && lp.x < h.len;
	if (b.warn) {
		if (in_lane && lp.x < h.len * b.u) {
			int lv = sf_crack(o, 9.0, 5.0, h.seed + h.ax.x, 0.9);
			if (lv > 0) {
				return sf_hot(b) && lv == 3 ? vec4(P.w, 1.0) : sf_crack_ink(lv);
			}
		}
		// pedrinhas que pulam ao longo da linha: a terra treme
		if (in_lane) {
			float kk = floor(lp.x / 52.0);
			float hop = mod(b.fr + kk, 3.0) * 4.0;
			vec4 z = sf_put(h, sf_snap(sf_w(h, vec2((kk + 0.5) * 52.0, (mod(kk, 2.0) < 1.0 ? -1.0 : 1.0) * 14.0)) - vec2(0.0, hop)), vec2(1.0, 0.0), ZS_ROCK_S, R_EARTH, 0);
			if (z.a > 0.0) {
				return z;
			}
		}
		return sf_base(h, P, b, false);
	}
	float q = max(0.0, b.aft) / 0.45;
	float run = h.len; // a linha inteira fere de uma vez: a fenda abre inteira e só as lajes saltam em onda
	if (in_lane) {
		float kk = floor(lp.x / 46.0);
		float sd = mod(kk, 2.0) < 1.0 ? -1.0 : 1.0;
		float cx = (kk + 0.5) * 46.0;
		if (cx < run) {
			float born = b.sq - floor(cx / h.len * 3.0) / E4_FPS;
			float hop = b.live && born > 0.0 ? 26.0 * sin(clamp(born / 0.34, 0.0, 1.0) * PI) : 0.0;
			vec4 z = sf_put(h, sf_snap(sf_w(h, vec2(cx, sd * 15.0)) - vec2(0.0, 6.0 + hop)), vec2(1.0, 0.0), sd < 0.0 ? ZS_SLAB_A : ZS_SLAB_B, R_EARTH, born < 0.05 && b.live ? 2 : 0);
			if (z.a > 0.0 && bayer4(h.cell) > q * 1.2 - 0.2) {
				return z;
			}
		}
		if (lp.x < run) {
			float w = b.live ? 5.0 : 5.0 * (1.0 - q);
			int lv = sf_crack(o, 9.0, 5.0, h.seed + h.ax.x, min(w, (h.len - lp.x) * 0.05 + 0.5));
			if (lv > 0) {
				return sf_crack_ink(lv);
			}
			if (b.live && abs(o.y) < hw && bayer4(h.cell) < 0.12) {
				return vec4(SF_RAMP[R_EARTH * 6 + 3], 1.0);
			}
		}
	}
	return sf_base(h, P, b, false);
}

// Um boi da manada em pé no ponto `c`, virado para o rumo da linha.
vec4 sf_bull(Hz h, vec2 c, float step, int mode) {
	int row = int(mod(2.0 - floor(ang(h.ax) / (PI * 0.25) + 0.5) + 8.0, 8.0));
	return sf_put(h, sf_snap(c), vec2(1.0, 0.0), (mod(step, 2.0) < 1.0 ? ZS_BULL_0_0 : ZS_BULL_1_0) + row, R_HIDE, mode);
}

// Estouro: a manada inteira atravessa a faixa. Aviso: os vultos dos bois galopam sobre os rastros de casco; golpe: a
// coluna de bois enche a faixa, com poeira; eco: rastros e poeira.
vec4 sf_herd(Hz h, EPal P, BC b) {
	vec2 lp = h.lp;
	const float GAP = 58.0;
	if (lp.x > -30.0 && lp.x < h.len + 30.0) {
		if (b.aft < 0.0) {
			float run = b.warn ? b.fr * 14.0 : b.fr * 30.0;
			float gap = b.warn ? GAP * 2.0 : GAP;
			float kk = floor((lp.x - run) / gap + 0.5);
			for (int j = 1; j >= -1; j--) { // o de trás na tela fica embaixo
				float k = kk + float(j) * (h.ax.y >= 0.0 ? 1.0 : -1.0);
				float cx = k * gap + run;
				float hv = mod(k, 2.0) < 1.0 ? -1.0 : 1.0;
				if (cx > 10.0 && cx < h.len - 10.0) {
					vec4 g = sf_bull(h, sf_w(h, vec2(cx, hv * 13.0)) - vec2(0.0, mod(b.fr + k, 2.0) * 4.0), b.fr + k, b.warn ? (sf_hot(b) ? 2 : 4) : 0);
					if (g.a > 0.0) {
						return g;
					}
				}
			}
		}
		float q = max(0.0, b.aft) / 0.45;
		if (!b.warn) {
			float kk = floor(lp.x / 40.0);
			vec4 s = sf_dust(h, sf_w(h, vec2((kk + 0.5) * 40.0, (mod(kk, 2.0) < 1.0 ? -1.0 : 1.0) * 24.0)) - vec2(0.0, q * 14.0), floor(q * 3.0) + mod(kk, 2.0));
			if (s.a > 0.0 && bayer4(h.cell) > q - 0.1) {
				return s;
			}
		}
		float kk = floor(lp.x / 30.0);
		vec4 g = sf_put(h, sf_w(h, vec2((kk + 0.5) * 30.0, (mod(kk, 2.0) < 1.0 ? -1.0 : 1.0) * (10.0 + 12.0 * h21(vec2(kk, 3.0))))), h.ax, ZS_HOOF_S, R_PRINT, 0);
		if (g.a > 0.0 && bayer4(h.cell) > q - 0.3) {
			return g;
		}
	}
	return sf_base(h, P, b, false);
}

// --- Kangaskhan ---

// Soco Cometa: o punho com garras vem do corpo, riscando o ar, e afunda no ponto marcado.
vec4 sf_punch(Hz h, EPal P, BC b) {
	vec2 c = sf_snap(h.o);
	vec2 d = h.ax;
	vec2 sd = vec2(-d.y, d.x);
	vec2 rl = vec2(dot(h.cw - c, d), dot(h.cw - c, sd));
	if (b.warn) {
		float back = 44.0 - 11.0 * floor(b.u * 4.0);
		vec4 g = sf_put(h, sf_snap(c - d * back), d, ZS_FIST, R_MOM, b.u < 0.4 ? 1 : (sf_hot(b) ? 2 : 0));
		if (g.a > 0.0) {
			return g;
		}
		return sf_base(h, P, b, false);
	}
	if (b.live) {
		vec4 g = sf_put(h, sf_snap(c + d * (b.f < 1.0 ? 0.0 : 6.0)), d, ZS_FIST_X, R_MOM, b.f < 1.0 ? 2 : 0);
		if (g.a > 0.0) {
			return g;
		}
		// cauda do cometa
		float t = -rl.x;
		if (t > 40.0 && t < 118.0) {
			float k = floor(rl.y / 14.0 + 0.5);
			float ln = 118.0 - abs(k) * 16.0;
			if (abs(k) < 3.0 && t < ln && abs(rl.y - k * 14.0) < (t < ln - 30.0 ? 3.0 : 1.5)) {
				return vec4(SF_RAMP[R_POW * 6 + (t < 70.0 ? 3 : (t < 94.0 ? 2 : 1))], 1.0);
			}
		}
		g = sf_around(h, c, 8.0, h.seed, 50.0 + b.f * 5.0, ZS_ROCK_S, R_EARTH, 0, 0);
		if (g.a > 0.0) {
			return g;
		}
	}
	float q = max(0.0, b.aft) / 0.45;
	if (bayer4(h.cell) > q - 0.15) {
		// a marca: quatro nós dos dedos fundos na terra e rachaduras
		float k = clamp(floor(rl.y / 18.0), -2.0, 1.0);
		vec2 e = (vec2(rl.x - 8.0, rl.y - (k + 0.5) * 18.0)) / vec2(20.0, 8.0);
		float dd = dot(e, e);
		if (dd < 1.0) {
			return vec4(dd < 0.62 ? SF_RAMP[R_PRINT * 6 + 1] : SF_RAMP[R_PRINT * 6 + 2], 1.0);
		}
		vec4 z = b.sd < 0.0 ? sf_star_cracks(h, b.r, b.a, 7.0, 26.0, h.rad) : vec4(0.0);
		if (z.a > 0.0) {
			return z;
		}
	}
	return sf_base(h, P, b, false);
}

// Pancada: o salto pesado. A sombra dos dois pés cresce onde ela vai cair; o chão afunda no formato deles.
vec4 sf_slam(Hz h, EPal P, BC b) {
	vec2 up = vec2(0.0, -1.0);
	float s = h.rel.x < 0.0 ? -1.0 : 1.0;
	vec2 c = sf_snap(h.o + vec2(s * 46.0, 4.0));
	bool locked = sf_locked(h);
	if (b.warn) {
		vec4 g = sf_put(h, c, up, b.u < 0.35 ? ZS_FOOT : ZS_FOOT_X, R_HORN, locked ? (mod(b.fr, 2.0) < 1.0 ? 2 : 0) : (b.u < 0.35 ? 3 : 4));
		if (g.a > 0.0) {
			return g;
		}
		vec4 e = sf_base(h, P, b, locked);
		if (e.a > 0.0) {
			return e;
		}
		float gr = 34.0 + 12.0 * floor(b.u * 4.0);
		return length(h.rel / vec2(1.0, 0.6)) < gr && bayer2(h.cell) < 0.5 ? vec4(0.05, 0.02, 0.02, 0.7) : vec4(0.0);
	}
	float q = max(0.0, b.aft) / 0.45;
	vec4 g = sf_put(h, c, up, ZS_FOOT_X, R_PRINT, b.live && b.f < 1.0 ? 2 : 0);
	if (g.a > 0.0 && bayer4(h.cell) > q - 0.3) {
		return g;
	}
	vec4 z = sf_around(h, h.o - vec2(0.0, 30.0 * sin(min(1.0, b.sq / 0.5) * PI)), 6.0, h.seed, 84.0 + b.sq * 60.0, mod(floor(b.a * 1.27 + 9.0), 2.0) < 1.0 ? ZS_SLAB_A : ZS_ROCK_M, R_EARTH, 0, 0);
	if (z.a > 0.0 && bayer4(h.cell) > q - 0.1) {
		return z;
	}
	if (b.live) {
		z = sf_around(h, h.o, 7.0, 0.3, h.rad - 6.0, ZS_DUST0 + 1 + int(min(1.0, b.f)), R_EARTH, 0, 0);
		if (z.a > 0.0) {
			return z;
		}
	}
	z = b.sd < 0.0 && bayer4(h.cell) > q - 0.1 ? sf_star_cracks(h, b.r, b.a, 9.0, 30.0, h.rad) : vec4(0.0);
	return z.a > 0.0 ? z : sf_base(h, P, b, false);
}

// Fúria Materna: a veia de raiva pulsa no chão; o punho vermelho cai do alto, um atrás do outro.
vec4 sf_fury(Hz h, EPal P, BC b) {
	vec2 c = sf_snap(h.o);
	vec2 down = vec2(0.0, 1.0);
	if (b.warn) {
		float hgt = 150.0 - 22.0 * floor(b.u * 4.0);
		vec4 g = sf_put(h, c - vec2(0.0, hgt), down, ZS_FIST, R_RED, b.u < 0.35 ? 1 : (sf_hot(b) ? 2 : 0));
		if (g.a > 0.0) {
			return g;
		}
		g = sf_put(h, c, vec2(1.0, 0.0), ZS_ANGER, R_RED, mod(b.fr, 4.0) < 1.0 ? 2 : 0);
		if (g.a > 0.0) {
			return g;
		}
		return sf_base(h, P, b, false);
	}
	float q = max(0.0, b.aft) / 0.45;
	if (b.live) {
		vec4 g = sf_put(h, c - vec2(0.0, b.f < 1.0 ? 26.0 : 18.0), down, ZS_FIST_X, R_RED, b.f < 1.0 ? 2 : 0);
		if (g.a > 0.0) {
			return g;
		}
		if (h.rel.y < -84.0 && h.rel.y > -150.0 && mod(floor(h.rel.x / PX) + 40.0, 9.0) < 2.0 && abs(h.rel.x) < 40.0) {
			return vec4(P.c, 1.0); // riscos da queda
		}
		g = sf_put(h, c, vec2(1.0, 0.0), ZS_POW, R_POW, b.f < 1.0 ? 2 : 0);
		if (g.a > 0.0) {
			return g;
		}
	} else {
		vec4 g = sf_put(h, c - vec2(0.0, 40.0 + 26.0 * q), vec2(1.0, 0.0), ZS_ANGER, R_RED, 0);
		if (g.a > 0.0 && bayer4(h.cell) > q - 0.3) {
			return g;
		}
	}
	if (bayer4(h.cell) > q - 0.2) {
		vec4 g = sf_put(h, c, vec2(1.0, 0.0), ZS_CRATER, R_PRINT, 0);
		if (g.a == 0.0 && b.sd < 0.0) {
			g = sf_star_cracks(h, b.r, b.a, 8.0, 24.0, h.rad);
		}
		if (g.a > 0.0) {
			return g;
		}
	}
	return sf_base(h, P, b, false);
}

// --- Chansey ---

// Bomba-Ovo: o ovo rachado cai do alto olhando para baixo; estoura em clara, gema e casca.
vec4 sf_eggs(Hz h, EPal P, BC b) {
	vec2 c = sf_snap(h.o);
	vec2 rt = vec2(1.0, 0.0);
	if (b.warn) {
		float n = floor(b.u * 8.0) / 8.0;
		float hgt = 170.0 * (1.0 - n * n);
		float tip = sf_hot(b) ? 0.16 : (mod(b.fr, 4.0) < 2.0 ? 0.09 : -0.09);
		vec4 g = sf_put(h, sf_snap(c - vec2(0.0, hgt + 26.0)), normalize(vec2(1.0, tip)), ZS_EGG, R_PINK, sf_hot(b) ? 2 : 0);
		if (g.a > 0.0) {
			return g;
		}
		vec4 e = sf_base(h, P, b, false);
		if (e.a > 0.0) {
			return e;
		}
		return length(h.rel / vec2(1.0, 0.5)) < 12.0 + 26.0 * n && bayer2(h.cell) < 0.5 ? vec4(0.05, 0.02, 0.02, 0.8) : vec4(0.0);
	}
	float q = max(0.0, b.aft) / 0.45;
	float t = b.sq;
	// as duas metades da casca saltam, girando em passos
	float a = floor(t * 10.0) * 0.5;
	vec2 jump = vec2(18.0 + t * 90.0, -20.0 - 40.0 * sin(min(1.0, t / 0.5) * PI));
	vec4 g = sf_put(h, sf_snap(c + jump), vec2(cos(a), sin(a)), ZS_SHELL_T, R_PINK, b.live && b.f < 1.0 ? 2 : 0);
	if (g.a == 0.0) {
		g = sf_put(h, sf_snap(c + vec2(-jump.x, jump.y * 0.7)), vec2(cos(a), -sin(a)), ZS_SHELL_B, R_PINK, b.live && b.f < 1.0 ? 2 : 0);
	}
	if (g.a > 0.0 && bayer4(h.cell) > q - 0.2) {
		return g;
	}
	if (b.live && b.f < 2.0) {
		g = sf_put(h, c, rt, ZS_POW, R_POW, b.f < 1.0 ? 2 : 0);
		if (g.a > 0.0) {
			return g;
		}
	}
	g = sf_put(h, c, rt, ZS_YOLK, R_YOLK, 0);
	if (g.a > 0.0 && bayer4(h.cell) > q - 0.3) {
		return g;
	}
	if (b.live) {
		g = sf_around(h, c, 7.0, h.seed, 34.0 + b.f * 7.0, ZS_YOLK_S, R_YOLK, 0, 0);
		if (g.a > 0.0) {
			return g;
		}
	}
	return sf_base(h, P, b, false);
}

// Ovo Macio: o ovo cresce acima da cabeça dela, de cara fechada, puxando os sinais de cura; o relógio é o arco de ovinhos no
// chão. Quebrar o canal estoura o ovo.
vec4 sf_heal(Hz h, EPal P, BC b) {
	vec2 rt = vec2(1.0, 0.0);
	vec2 c = sf_snap(h.o - vec2(0.0, 104.0));
	if (h.lock_t > 0.5) {
		float t = fract(b.tq * 1.0);
		vec4 g = sf_put(h, c + vec2(-34.0, t * 30.0), normalize(vec2(1.0, -0.5)), ZS_SHELL_B, R_PINK, 0);
		return g.a > 0.0 ? g : sf_put(h, c + vec2(34.0, t * 30.0), normalize(vec2(1.0, 0.5)), ZS_SHELL_T, R_PINK, 0);
	}
	if (b.aft >= 0.0) {
		return sf_around(h, h.o - vec2(0.0, 30.0 + b.aft * 90.0), 6.0, 0.5, 40.0 + b.aft * 60.0, ZS_PLUS, R_GRASS, 0, 0);
	}
	bool hot = sf_hot(b);
	vec4 g = sf_put(h, c + vec2(hot ? 2.0 : 0.0, mod(b.fr, 6.0) < 3.0 ? 0.0 : -2.0), rt, b.u < 0.15 ? ZS_EGG_S : (b.u < 0.4 ? ZS_EGG_M : ZS_EGG), R_PINK, hot || b.live ? 2 : 0);
	if (g.a > 0.0) {
		return g;
	}
	// sinais de cura que sobem do chão para o ovo
	for (int k = 0; k < 4; k++) {
		float t = fract(b.tq * 0.8 + float(k) * 0.25);
		float s = mod(float(k), 2.0) < 1.0 ? -1.0 : 1.0;
		g = sf_put(h, sf_snap(h.o + vec2(s * (62.0 - 40.0 * t * t), 6.0 - 104.0 * t)), rt, ZS_PLUS, R_GRASS, 0);
		if (g.a > 0.0) {
			return g;
		}
	}
	// o relógio: 9 ovinhos no arco da frente (atrás do corpo não se leriam), da esquerda para a direita
	const float SEC = PI / 8.0;
	float an = clamp(floor((PI - ang(h.rel / vec2(1.0, 0.5))) / SEC + 0.5), 0.0, 8.0);
	float ta = PI - an * SEC;
	return sf_put(h, sf_snap(h.o + vec2(cos(ta), sin(ta) * 0.5) * 92.0 + vec2(0.0, 10.0)), rt, ZS_EGG_S, R_PINK, an / 9.0 < b.u ? 0 : 1);
}

// Ovos Rolantes: o ovo do tamanho exato da bola gira no rumo dele; no aviso, treme antes de sair.
vec4 sf_roll(Hz h, EPal P, BC b) {
	vec2 c = sf_snap(h.o);
	if (b.warn) {
		vec4 g = sf_put(h, c, normalize(vec2(1.0, mod(b.fr, 2.0) < 1.0 ? 0.3 : -0.3)), ZS_EGG_S, R_PINK, sf_hot(b) ? 2 : 0);
		if (g.a > 0.0) {
			return g;
		}
		return h.lp.x > 16.0 && h.lp.x < 66.0 && abs(h.lp.y) < PX && mod(floor(h.lp.x / PX) - b.fr * 2.0, 6.0) < 3.0 ? vec4(P.c, 1.0) : vec4(0.0);
	}
	float a = floor(b.fr) * PI * 0.25 * (h.ax.x < 0.0 ? -1.0 : 1.0);
	vec4 g = sf_put(h, c, vec2(cos(a), sin(a)), ZS_EGG_S, R_PINK, 0);
	if (g.a > 0.0) {
		return g;
	}
	if (h.lp.x < -14.0 && abs(h.lp.y) < 7.0 && mod(floor(h.cell.x + h.cell.y), 5.0) < 1.0) {
		return vec4(SF_RAMP[R_EARTH * 6 + 3], 1.0); // terra que o ovo levanta
	}
	return e4_rim(P, b.sd, h.cell, 1.0);
}

// --- Scyther ---

// Corte em X: cada linha é uma foice que risca do começo ao fim; o golpe é a lâmina de luz que enche a faixa; no chão
// fica o talho, com o capim cortado no ar.
vec4 sf_slash(Hz h, EPal P, BC b) {
	vec2 lp = h.lp;
	vec2 o = vec2(floor(lp.x / PX), floor(lp.y / PX + 0.5));
	float hw = h.rad * 0.5 / PX;
	if (b.warn) {
		// a foice encosta na ponta da linha e puxa para trás
		vec4 g = sf_put(h, sf_w(h, vec2(8.0 - 6.0 * floor(b.u * 3.0), 0.0)), h.ax, ZS_SCYTHE_X, R_BLADE, sf_hot(b) ? 2 : 0);
		if (g.a > 0.0) {
			return g;
		}
		// por onde ela vai passar: o contorno fino do talho
		if (lp.x > 0.0 && lp.x < h.len) {
			float w = floor((hw - 1.0) * sin(PI * lp.x / h.len));
			if (abs(abs(o.y) - w) < 1.0 && mod(o.x - b.fr * 5.0, 14.0) < 9.0) {
				return vec4(sf_hot(b) ? P.w : P.c, 1.0);
			}
		}
		return sf_base(h, P, b, false);
	}
	float run = h.len; // a faixa inteira fere desde o primeiro quadro: a lâmina de luz também
	if (b.live) {
		vec4 g = sf_put(h, sf_w(h, vec2(run - (b.f < 1.0 ? 90.0 : 10.0), 0.0)), h.ax, ZS_SCYTHE_X, R_BLADE, 0);
		if (g.a > 0.0) {
			return g;
		}
		if (lp.x > 0.0 && lp.x < run) {
			// lua fina: cheia no meio, fio branco de um lado, verde do outro
			float w = hw * min(1.0, 7.0 * min(lp.x, h.len - lp.x) / h.len + 0.3);
			float y = o.y / max(w, 1.0);
			if (abs(y) <= 1.0) {
				if (abs(o.y) > w - 1.0) {
					return vec4(P.o, 1.0);
				}
				return vec4(y < -0.2 ? vec3(1.0) : (y < 0.35 ? SF_RAMP[R_BLADE * 6 + 2] : (y < 0.7 ? SF_RAMP[R_BLADE * 6 + 4] : SF_RAMP[R_BLADE * 6 + 5])), 1.0);
			}
		}
		return sf_base(h, P, b, false);
	}
	float q = b.aft / 0.45;
	if (lp.x > 0.0 && lp.x < h.len) {
		float kk = floor(lp.x / 34.0);
		float a = floor(b.fr * 0.5 + kk) * 0.8;
		vec4 g = sf_put(h, sf_snap(sf_w(h, vec2((kk + 0.5) * 34.0, (h21(vec2(kk, 1.0)) - 0.5) * 60.0)) - vec2(0.0, 12.0 + 26.0 * q)), vec2(cos(a), sin(a)), ZS_CUT, R_GRASS, 0);
		if (g.a > 0.0 && bayer4(h.cell) > q - 0.2) {
			return g;
		}
		float w = 3.0 * sin(PI * lp.x / h.len) * (1.0 - q * 0.5);
		if (abs(o.y) < w) {
			return vec4(0.06, 0.02, 0.02, 1.0);
		}
		if (o.y > 0.0 && o.y < w + 1.0) {
			return vec4(0.95, 0.74, 0.50, 1.0);
		}
	}
	return vec4(0.0);
}

// Ataque Rápido: as duas foices abertas na frente do corpo; a pista fica riscada de talhos.
vec4 sf_sdash(Hz h, EPal P, BC b) {
	vec2 lp = h.lp;
	vec2 o = vec2(floor(lp.x / PX), floor(lp.y / PX + 0.5));
	float hw = h.rad * 0.5 / PX;
	float front = h.len * clamp((h.tm - h.tele) / max(h.act, 0.01), 0.0, 1.0);
	float s = lp.y < 0.0 ? -1.0 : 1.0;
	float nose = h.rad * 0.5 + 24.0;
	if (b.aft < 0.0) {
		vec2 c = sf_w(h, vec2(b.warn ? nose - 8.0 * floor(b.u * 4.0) * 0.5 : front + nose, s * 36.0));
		vec4 g = s > 0.0 ? sf_flip(h, c, h.ax, ZS_SCYTHE, R_BLADE, sf_hot(b) && b.warn ? 2 : 0) : sf_put(h, c, h.ax, ZS_SCYTHE, R_BLADE, sf_hot(b) && b.warn ? 2 : 0);
		if (g.a > 0.0) {
			return g;
		}
	}
	if (b.warn) {
		float run = floor(fract(b.tq * 1.8) * 10.0) / 10.0;
		vec2 c = sf_w(h, vec2(nose + 60.0 + max(0.0, h.len - nose - 80.0) * run, s * 36.0));
		vec4 g = s > 0.0 ? sf_flip(h, c, h.ax, ZS_SCYTHE, R_BLADE, 1) : sf_put(h, c, h.ax, ZS_SCYTHE, R_BLADE, 1);
		if (g.a > 0.0) {
			return g;
		}
		return sf_base(h, P, b, false);
	}
	if (lp.x > 0.0 && lp.x < front && abs(o.y) < hw) {
		float d = front - lp.x;
		if (b.live && d < 170.0 && mod(o.y + 40.0, 7.0) < 1.0 && mod(o.x + o.y * 13.0, 40.0) < 30.0) {
			return vec4(d < 70.0 ? vec3(1.0) : SF_RAMP[R_WIND * 6 + 2], 1.0); // riscos de velocidade
		}
		float q = max(0.0, b.aft) / 0.45;
		// talhos cruzados na terra
		float ph = mod(o.x + (mod(floor(lp.x / 60.0), 2.0) < 1.0 ? 1.0 : -1.0) * o.y * 0.9, 30.0);
		if (ph < 3.0 && abs(o.y) < hw - 3.0 && bayer4(h.cell) > q - 0.1) {
			return vec4(ph < 2.0 ? vec3(0.06, 0.02, 0.02) : vec3(0.95, 0.74, 0.50), 1.0);
		}
	}
	return sf_base(h, P, b, false);
}

// Corte de Ar: meia-lua de vento do tamanho exato da bola.
vec4 sf_wing(Hz h, EPal P, BC b) {
	vec4 g = sf_put(h, sf_snap(h.o), h.ax, ZS_AIR, R_WIND, b.warn && !sf_hot(b) ? 1 : (b.warn ? 2 : 0));
	if (g.a > 0.0) {
		return g;
	}
	float oy = floor(h.lp.y / PX + 0.5);
	float ox = floor(h.lp.x / PX);
	if (b.warn) {
		return h.lp.x > 20.0 && h.lp.x < 74.0 && abs(oy) < 1.0 && mod(ox - b.fr * 3.0, 9.0) < 5.0 ? vec4(P.c, 1.0) : vec4(0.0);
	}
	if (h.lp.x < -8.0 && h.lp.x > -46.0 && (abs(oy) == 5.0 || oy == 0.0) && mod(ox + b.fr * 3.0 + oy * 3.0, 11.0) < 7.0) {
		return vec4(SF_RAMP[R_WIND * 6 + 1], 1.0);
	}
	return e4_rim(P, b.sd, h.cell, 1.0);
}

// Dança das Lâminas: quatro espadas do tamanho da faixa giram em volta dele.
vec4 sf_dance(Hz h, EPal P, BC b) {
	vec2 lp = h.lp;
	vec2 o = vec2(floor(lp.x / PX), floor(lp.y / PX + 0.5));
	float hw = floor(h.rad * 0.5 / PX);
	float grow = b.warn ? min(1.0, 0.35 + floor(b.u * 5.0) / 5.0) : 1.0;
	float len = h.len * grow + h.rad * 0.5;
	float q = max(0.0, b.aft) / 0.45;
	float ay = abs(o.y);
	if (lp.x > 26.0 && lp.x < len && ay <= hw + 4.0 && bayer4(h.cell) >= (b.aft < 0.0 ? 0.0 : 0.45 + q * 0.6)) {
		int v = 0; // 1 contorno 2 sombra 3 meio 4 luz 6 guarda 7 cabo
		if (lp.x < 46.0) {
			v = ay <= 3.0 ? (ay == 3.0 ? 1 : (mod(o.x, 3.0) < 1.0 ? 1 : 7)) : 0;
		} else if (lp.x < 54.0) {
			v = ay == hw + 4.0 || lp.x < 48.0 || lp.x >= 52.0 ? 1 : 6;
		} else {
			float w = min(hw, floor((len - lp.x) / PX * 0.42));
			if (ay <= w) {
				v = ay == w ? 1 : (ay < 1.0 ? 2 : (o.y < 0.0 ? 4 : 3));
				float sh = mod(o.x + o.y - b.fr * 9.0, 60.0);
				if (v > 1 && sh < 5.0) {
					v = 5; // o brilho corre a lâmina
				}
			}
		}
		vec4 g = sf_ink(h.cell, v, R_BLADE, b.warn ? (sf_hot(b) ? 2 : 1) : (b.live && b.f < 1.0 ? 2 : 0));
		if (g.a > 0.0) {
			return g;
		}
	}
	if (b.warn) {
		// para onde vão girar: divisas do lado
		if (lp.x > 90.0 && lp.x < len - 20.0 && h.spin != 0.0) {
			float y = o.y * sign(h.spin) - hw;
			if (y > 0.0 && y < 5.0 && mod(abs(mod(o.x, 28.0) - 14.0) + y, 28.0) < 6.0 && mod(abs(mod(o.x, 28.0) - 14.0) + y, 28.0) > 3.0) {
				return vec4(sf_hot(b) ? P.w : P.c, 1.0);
			}
		}
		return sf_base(h, P, b, false);
	}
	return sf_base(h, P, b, false);
}

// --- Pinsir ---

// Meio do braço da pinça na distância `t` (0 base … 1 ponta) ao longo do golpe, em px de lado: aberto, incha até a borda do
// leque e volta na ponta; fechado, os dois se tocam na ponta.
float sf_claw_y(float t, float open) {
	// mínimo suave entre a barriga e a borda do leque: sem quina
	float a = 104.0 * sin(PI * 0.86 * pow(t, 0.85));
	float b = 6.0 + 196.0 * t;
	float k = clamp(0.5 + 0.5 * (b - a) / 46.0, 0.0, 1.0);
	float wide = mix(b, a, k) - 46.0 * k * (1.0 - k);
	return mix(4.0 + 24.0 * sin(PI * min(t * 1.1, 1.0)), wide, open);
}

// Guilhotina: a pinça do tamanho do leque, aberta até a borda da área, fecha no meio num estalo.
vec4 sf_vise(Hz h, EPal P, BC b) {
	float r = b.r;
	bool locked = sf_locked(h);
	float q = max(0.0, b.aft) / 0.45;
	float x0 = 22.0;
	float span = h.reach * 0.96 - x0;
	float t = (h.lp.x - x0) / span;
	float open = b.warn ? (locked ? 1.0 : 0.80 + 0.20 * floor(b.u * 4.0) / 4.0) : (b.live && b.f < 1.0 ? 0.42 : 0.0);
	if (t > 0.0 && t < 1.0 && b.aft < 0.3) {
		float yc = sf_claw_y(t, open);
		float sl = (sf_claw_y(min(t + 0.02, 1.0), open) - sf_claw_y(max(t - 0.02, 0.0), open)) / (0.04 * span);
		float y = floor((abs(h.lp.y) - yc) / sqrt(1.0 + sl * sl) / PX + 0.5); // + para fora
		float w = floor(mix(10.0, 2.0, t * t) * min(1.0, 0.4 + t * 8.0));
		float tooth = t > 0.18 && t < 0.94 ? max(0.0, 8.0 - abs(mod(h.lp.x / PX, 15.0) - 7.5) * 1.7) : 0.0;
		if (open < 0.1) {
			tooth = min(tooth, max(0.0, yc / PX - w));
		}
		if (y <= w && y >= -w - tooth) {
			bool top = h.lp.y < 0.0 == h.ax.x >= 0.0; // a luz vem de cima
			float k = (y + w) / max(2.0 * w, 1.0);
			int v = y >= w || y <= -w - tooth + 1.0 ? 1 : (top ? (k > 0.72 ? 5 : (k > 0.4 ? 4 : (k > 0.1 ? 3 : 2))) : (k > 0.75 ? 2 : (k > 0.35 ? 3 : 4)));
			vec4 g = sf_ink(h.cell, v, R_CLAW, b.warn ? (sf_hot(b) || (locked && mod(b.fr, 2.0) < 1.0) ? 2 : (b.u < 0.25 ? 4 : 0)) : (b.live && b.f < 1.0 ? 2 : 0));
			if (g.a > 0.0 && bayer4(h.cell) > (b.aft >= 0.0 ? b.aft / 0.3 - 0.2 : -1.0)) {
				return g;
			}
		}
	}
	if (!b.warn) {
		if (b.live) {
			vec4 g = sf_pow(h, sf_snap(sf_w(h, vec2(h.reach * 0.6, 0.0))), b.sq - 0.08);
			if (g.a > 0.0) {
				return g;
			}
			// o ar varrido pelos braços, da borda até o meio
			if (b.sd < 0.0 && b.f < 3.0 && abs(b.a) > h.rad * open && mod(floor(r / PX), 11.0) < 1.0 && fract(abs(b.a) * 6.0 + b.f * 0.3) < 0.7) {
				return vec4(P.c, 1.0);
			}
		}
		// a marca da mordida: o corte no meio e os furos dos dentes
		if (r > 50.0 && r < h.reach - 8.0 && bayer4(h.cell) > q - 0.1) {
			float y = floor(h.lp.y / PX + 0.5);
			int lv = sf_crack(vec2(floor(h.lp.x / PX), y), 7.0, 2.0, 3.0, 1.4);
			if (lv > 0) {
				return sf_crack_ink(lv);
			}
			vec2 e = vec2(mod(h.lp.x, 26.0) - 13.0, abs(h.lp.y) - 18.0) / vec2(4.0, 7.0);
			float dd = dot(e, e);
			if (dd < 1.0) {
				return vec4(dd < 0.5 ? SF_RAMP[R_PRINT * 6 + 1] : SF_RAMP[R_PRINT * 6 + 2], 1.0);
			}
		}
	}
	return sf_base(h, P, b, locked);
}

// Aperto: o anel que fecha é a própria pinça; as duas pontas ficam nos lados da abertura (a saída).
vec4 sf_bind(Hz h, EPal P, BC b) {
	float half_t = h.thick * 0.5;
	float r = b.r;
	float aa = abs(b.a);
	// saída: setas para fora na abertura
	if (aa < h.extra && b.aft < 0.0 && h.lp.x > 40.0 && h.lp.x < h.len + half_t + 10.0) {
		float oy = abs(floor(h.lp.y / PX + 0.5));
		float ph = mod(floor(h.lp.x / PX) + oy - b.fr * 2.0, 16.0);
		return oy < 7.0 && ph < 3.0 ? vec4(ph < 1.0 ? vec3(0.95, 1.0, 0.70) : vec3(0.62, 0.86, 0.36), 1.0) : vec4(0.0);
	}
	float dr = r - h.len;
	if (dr > half_t + PX || dr < -half_t - PX || aa < h.extra - 0.02) {
		// no aviso, os aros por onde a pinça vai fechar
		if (b.warn && aa > h.extra && abs(r - mix(h.len, h.reach, fract(b.tq * 1.2))) < PX && mod(floor(aa * 24.0), 2.0) < 1.0) {
			return vec4(P.c, 1.0);
		}
		return vec4(0.0);
	}
	float along = (aa - h.extra) * h.len / PX; // pixels de arte desde a ponta
	float w = min(half_t / PX, 2.0 + along * 0.42);
	float y = floor(dr / PX + 0.5);
	// encosta por fora; dentes por dentro
	float out_y = floor(half_t / PX);
	float d = out_y - y; // 0 na borda de fora
	float body_w = w * 1.25;
	float tooth = max(0.0, 5.0 - abs(mod(along, 18.0) - 9.0) * 0.9);
	float lim = min(2.0 * out_y, body_w + (along > 10.0 ? tooth * 1.4 : 0.0));
	if (d >= 0.0 && d <= lim) {
		float k = d / max(body_w, 1.0);
		int v = d < 1.0 || d > lim - 1.0 ? 1 : (k < 0.2 ? 5 : (k < 0.5 ? 4 : (k < 0.8 ? 3 : 2)));
		float q = max(0.0, b.aft) / 0.45;
		vec4 g = sf_ink(h.cell, v, R_CLAW, b.warn ? (sf_hot(b) ? 2 : (b.u < 0.5 ? 1 : 0)) : (b.live && b.f < 1.0 ? 2 : 0));
		return bayer4(h.cell) > q - 0.1 ? g : vec4(0.0);
	}
	return sf_base(h, P, b, false);
}

// Arremesso Vital: o pedregulho arrancado do chão cai girando em cima do alvo e parte.
vec4 sf_throw(Hz h, EPal P, BC b) {
	vec2 c = sf_snap(h.o);
	vec2 rt = vec2(1.0, 0.0);
	if (b.warn) {
		float n = floor(b.u * 8.0) / 8.0;
		float a = floor(b.fr * 0.5) * PI * 0.25;
		vec2 from = -h.ax * 60.0 * (1.0 - n) - vec2(0.0, 176.0 * (1.0 - n * n) + 24.0);
		vec4 g = sf_put(h, sf_snap(c + from), vec2(cos(a), sin(a)), ZS_BOULDER, R_ROCK, sf_hot(b) ? 2 : 0);
		if (g.a > 0.0) {
			return g;
		}
		vec4 e = sf_base(h, P, b, false);
		if (e.a > 0.0) {
			return e;
		}
		return length(h.rel / vec2(1.0, 0.55)) < 16.0 + 40.0 * n && bayer2(h.cell) < 0.5 ? vec4(0.05, 0.02, 0.02, 0.8) : vec4(0.0);
	}
	float q = max(0.0, b.aft) / 0.45;
	if (b.live && b.f < 2.0) {
		vec4 g = sf_put(h, c - vec2(0.0, 8.0), rt, ZS_BOULDER, R_ROCK, b.f < 1.0 ? 2 : 0);
		if (g.a > 0.0) {
			return g;
		}
		g = sf_around(h, c, 8.0, 0.2, h.rad - 10.0, ZS_DUST0, R_EARTH, 0, 0);
		if (g.a > 0.0) {
			return g;
		}
	} else {
		float t = b.sq - 0.16;
		vec4 g = sf_around(h, c - vec2(0.0, 34.0 * sin(clamp(t / 0.4, 0.0, 1.0) * PI)), 6.0, h.seed, 24.0 + min(t, 0.4) * 90.0, 17 + int(mod(floor((b.a - h.seed) / (TAU / 6.0) + 0.5) + 12.0, 3.0)), R_ROCK, 0, 0);
		if (g.a > 0.0 && bayer4(h.cell) > q - 0.2) {
			return g;
		}
	}
	if (bayer4(h.cell) > q - 0.2) {
		vec4 g = sf_put(h, c, rt, ZS_CRATER, R_PRINT, 0);
		if (g.a == 0.0 && b.sd < 0.0) {
			g = sf_star_cracks(h, b.r, b.a, 8.0, 26.0, h.rad);
		}
		if (g.a > 0.0) {
			return g;
		}
	}
	return sf_base(h, P, b, false);
}

vec4 gym_safari(Hz h, int n) {
	float r = length(h.lp);
	if (n == SF_BIND && r > max(h.len, h.reach) + h.thick) {
		return vec4(0.0);
	}
	BC b = e4_bc(h, r);
	if (n < SF_PUNCH) {
		EPal P = sf_pal(vec3(0.36, 0.16, 0.08), vec3(0.95, 0.62, 0.26), vec3(1.0, 0.84, 0.50));
		if (n == SF_TCHARGE) {
			return sf_charge(h, P, b, ZS_HORNS_X, R_HORN, 22.0, ZS_HOOF, 40.0, h.rad * 0.22, 0.0);
		}
		return n == SF_STOMP ? sf_stomp(h, P, b) : (n == SF_QUAKE ? sf_quake(h, P, b) : sf_herd(h, P, b));
	}
	if (n < SF_EGGS) {
		EPal P = sf_pal(vec3(0.42, 0.10, 0.06), vec3(0.94, 0.46, 0.24), vec3(1.0, 0.72, 0.44));
		if (n == SF_KCHARGE) {
			return sf_charge(h, P, b, ZS_FIST_X, R_MOM, 30.0, ZS_FOOT, 58.0, -h.rad * 0.18, h.rad * 0.30);
		}
		return n == SF_PUNCH ? sf_punch(h, P, b) : (n == SF_SLAM ? sf_slam(h, P, b) : sf_fury(h, P, b));
	}
	if (n < SF_SLASH) {
		EPal P = sf_pal(vec3(0.45, 0.08, 0.18), vec3(0.96, 0.44, 0.60), vec3(1.0, 0.74, 0.82));
		if (n == SF_BASH) {
			return sf_charge(h, P, b, ZS_BELLY, R_PINK, 20.0, ZS_YOLK_S, 40.0, h.rad * 0.20, 0.0);
		}
		return n == SF_EGGS ? sf_eggs(h, P, b) : (n == SF_HEAL ? sf_heal(h, P, b) : sf_roll(h, P, b));
	}
	if (n < SF_VISE) {
		EPal P = sf_pal(vec3(0.12, 0.30, 0.12), vec3(0.55, 0.82, 0.36), vec3(0.84, 1.0, 0.62));
		if (n == SF_SLASH) {
			return sf_slash(h, P, b);
		}
		return n == SF_SDASH ? sf_sdash(h, P, b) : (n == SF_WING ? sf_wing(h, P, b) : sf_dance(h, P, b));
	}
	EPal P = sf_pal(vec3(0.34, 0.20, 0.10), vec3(0.90, 0.70, 0.40), vec3(1.0, 0.90, 0.66));
	if (n == SF_PCHARGE) {
		return sf_charge(h, P, b, b.warn ? (mod(b.fr, 4.0) < 2.0 ? ZS_PINCER_O : ZS_PINCER_M) : ZS_PINCER_O, R_CLAW, 40.0, ZS_FOOT_S, 34.0, h.rad * 0.22, 0.0);
	}
	if (n == SF_VISE) {
		return sf_vise(h, P, b);
	}
	return n == SF_BIND ? sf_bind(h, P, b) : (n == SF_THROW ? sf_throw(h, P, b) : sk_basic(h));
}
