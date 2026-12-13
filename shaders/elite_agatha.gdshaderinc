// Skins da Liga de Agatha (plano 2026-12-12-elite-quatro-ataques §6 e §19, fatia E3v). Incluído por
// shaders/elite_hazard_agatha.gdshader depois de elite_common (EPal, BC, e4_warn, e4_rim, e4_spr, e4_limb). A ordem A_* é
// a de GymMon.E4_SKINS[2] (n = skin − SK_E4_0 − 2 × E4_PER_STAGE).
//
// Método do §17: cada golpe tem um DESENHO reconhecível, tirado do atlas `motifs`
// (assets/vfx/elite_agatha_motifs.png, feito por tools/make_elite_agatha_motifs.py): punho espectral, olhos que abrem,
// língua, espiral hipnótica, bola das sombras, chama-fantasma, presas, mandíbula, morcego, bolhas e caveira de veneno,
// lodo, saco de lixo, cabeça/gomos/ponta da cobra, lascas de pele, escudo rachado (dano fixo) e o fantasma do Desfile. O
// atlas guarda o índice de cor; `ag_put` troca pela rampa do golpe e gira o desenho, na grade de arte (PX = 2), a 12
// quadros por segundo. Três tempos: AVISO (contorno exato da área que fere e o desenho do que vem), GOLPE (o desenho
// bate) e ECO (`aft`, LegendHazards.echo: fumaça, respingo, chamas que sobem; não fere). Nada de área cheia.
//
// ENGANO (regra da Agatha): a isca (F_FAKE) é o MESMO desenho da verdadeira, quadro a quadro, com duas diferenças e só
// elas: sai em pontilhado que tremula (densidade Rule.fake_alpha, em elite_hazard_agatha.gdshader) e não tem a sombra
// elíptica no chão (`ag_shadow`, que só a verdadeira desenha: parâmetro `fake`).
// Paleta: contorno #0e0814, fundo #2a1840, cor #c09aff, veneno #8cff6a, olho #ff4fa0, mais as rampas AG_RAMP.

const vec3 AG_O = vec3(0.055, 0.031, 0.078); // #0e0814
const vec3 AG_D = vec3(0.165, 0.094, 0.251); // #2a1840
const vec3 AG_M = vec3(0.47, 0.33, 0.72);
const vec3 AG_C = vec3(0.753, 0.604, 1.0); // #c09aff
const vec3 AG_W = vec3(0.93, 0.87, 1.0);
const vec3 AG_V = vec3(0.549, 1.0, 0.416); // #8cff6a veneno
const vec3 AG_E = vec3(1.0, 0.31, 0.627); // #ff4fa0 olho

const int A_PUNCH = 0;
const int A_RAY = 1;
const int A_TOXIC = 2;
const int A_TEAM = 3;
const int A_SONIC = 4;
const int A_POOL = 5;
const int A_FANG = 6;
const int A_BAT = 7;
const int A_NIGHT = 8;
const int A_LICK = 9;
const int A_HYPNO = 10;
const int A_LOOK = 11;
const int A_GLARE = 12;
const int A_WRAP = 13;
const int A_GUNK = 14;
const int A_SHED = 15;
const int A_BALL = 16;
const int A_SLUDGE = 17;
const int A_BITE = 18;
const int A_PARADE = 19;

// Células do atlas (ordem de SPRITES em tools/make_elite_agatha_motifs.py; --consts imprime).
const int G_FIST_2 = 1;
const int G_EYE0 = 2;
const int G_EYES0 = 5;
const int G_TONGUE = 8;
const int G_CURL = 9;
const int G_SWIRL = 10;
const int G_SWIRL_S = 11;
const int G_ORB0 = 12;
const int G_WISP0 = 14;
const int G_WISPB0 = 16;
const int G_FANGS = 18;
const int G_JAW = 19;
const int G_BAT0 = 20;
const int G_BUB0 = 22;
const int G_SKULL = 25;
const int G_SLUDGE = 26;
const int G_SPLAT0 = 27;
const int G_GUNK = 29;
const int G_HEAD = 30;
const int G_SEG = 31;
const int G_TAIL = 32;
const int G_FLAKE = 33;
const int G_SHIELD = 34;
const int G_GHOST = 35;
const int G_PUFF0 = 36;
const int G_DROP = 39;
const int G_GHOST_2 = 40;
const int G_FANGS_SHUT = 41;

// Rampas: sombra, meio, luz (índices 2..4 do atlas), acento A (6) e acento B (7).
const int R_SHADE = 0;
const int R_GHOST = 1;
const int R_VENOM = 2;
const int R_SLUDGE = 3;
const int R_TONGUE = 4;
const int R_EYE = 5;
const int R_SNAKE_EYE = 6;
const int R_ARBOK = 7;
const int R_BAT = 8;
const int R_BONE = 9;
const int R_PSY = 10;
const int R_SKIN = 11;
const vec3 AG_RAMP[60] = vec3[60](
	vec3(0.26, 0.15, 0.46), vec3(0.50, 0.35, 0.80), vec3(0.78, 0.64, 1.0), vec3(1.0, 0.31, 0.63), vec3(0.75, 0.60, 1.0), // sombra (punho, bola, Gengar): clara o bastante para o chão roxo da cripta
	vec3(0.42, 0.28, 0.66), vec3(0.75, 0.60, 1.0), vec3(0.93, 0.87, 1.0), vec3(1.0, 0.25, 0.38), vec3(1.0, 1.0, 1.0), // fantasma claro (chamas)
	vec3(0.18, 0.47, 0.16), vec3(0.55, 1.0, 0.42), vec3(0.86, 1.0, 0.72), vec3(0.58, 0.27, 0.72), vec3(1.0, 1.0, 1.0), // veneno verde
	vec3(0.30, 0.12, 0.42), vec3(0.58, 0.27, 0.72), vec3(0.82, 0.54, 0.94), vec3(0.55, 1.0, 0.42), vec3(0.90, 1.0, 0.75), // lodo roxo
	vec3(0.72, 0.20, 0.38), vec3(1.0, 0.40, 0.58), vec3(1.0, 0.70, 0.78), vec3(0.85, 0.95, 1.0), vec3(0.55, 0.12, 0.28), // língua
	vec3(0.72, 0.66, 0.84), vec3(0.96, 0.94, 1.0), vec3(1.0, 1.0, 1.0), vec3(1.0, 0.22, 0.45), vec3(0.06, 0.03, 0.08), // olho
	vec3(0.72, 0.52, 0.08), vec3(1.0, 0.86, 0.25), vec3(1.0, 0.96, 0.62), vec3(0.95, 0.45, 0.10), vec3(0.06, 0.03, 0.08), // olho de cobra
	vec3(0.33, 0.20, 0.48), vec3(0.56, 0.38, 0.72), vec3(0.76, 0.60, 0.88), vec3(0.96, 0.82, 0.35), vec3(0.86, 0.22, 0.24), // Arbok
	vec3(0.15, 0.25, 0.50), vec3(0.30, 0.48, 0.82), vec3(0.54, 0.74, 0.98), vec3(0.58, 0.34, 0.78), vec3(1.0, 1.0, 1.0), // morcego
	vec3(0.60, 0.58, 0.70), vec3(0.90, 0.90, 0.96), vec3(1.0, 1.0, 1.0), vec3(0.55, 1.0, 0.42), vec3(0.80, 0.28, 0.45), // presas
	vec3(0.70, 0.25, 0.55), vec3(1.0, 0.45, 0.75), vec3(1.0, 0.76, 0.90), vec3(1.0, 0.90, 0.40), vec3(1.0, 1.0, 1.0), // hipnose
	vec3(0.52, 0.47, 0.58), vec3(0.78, 0.74, 0.83), vec3(0.94, 0.92, 0.97), vec3(0.96, 0.82, 0.35), vec3(0.60, 0.40, 0.75)); // pele trocada

const vec2 AG_UP = vec2(1.0, 0.0); // desenho em pé (sem giro)

EPal ag_pal() {
	EPal P;
	P.o = AG_O;
	P.d = AG_D;
	P.m = AG_M;
	P.c = AG_C;
	P.w = AG_W;
	P.a1 = AG_V;
	P.a2 = AG_E;
	return P;
}

// Ponto do referencial do perigo (l.x ao longo de ax) no mundo.
vec2 ag_w(Hz h, vec2 l) {
	return h.o + h.ax * l.x + h.ay * l.y;
}

// Cor do índice `ix` na rampa `rp`. Modo 0 cheio; 1 fantasma (o aviso: só o contorno, no meio-tom; sem miolo
// pontilhado, porque na Agatha pontilhado quer dizer isca); 2 clarão.
vec4 ag_ink(Hz h, int ix, int rp, int mode) {
	if (ix == 0) {
		return vec4(0.0);
	}
	if (mode == 1) {
		return ix == 1 ? vec4(AG_RAMP[rp * 5 + 1], 1.0) : vec4(0.0);
	}
	if (ix == 1) {
		return vec4(AG_O, 1.0);
	}
	if (mode == 2) {
		return vec4(ix == 2 ? AG_C : vec3(1.0), 1.0);
	}
	if (ix <= 4) {
		return vec4(AG_RAMP[rp * 5 + ix - 2], 1.0);
	}
	return vec4(ix == 5 ? vec3(1.0) : AG_RAMP[rp * 5 + ix - 3], 1.0);
}

// Motivo `cell` em `c`, apontado para `dir` (espelhado se aponta para a esquerda).
vec4 ag_put(Hz h, vec2 c, vec2 dir, int cell, int rp, int mode) {
	return ag_ink(h, e4_spr(h, c, dir, cell), rp, mode);
}

// O mesmo sem o espelho automático (`flip` escolhe): giros contínuos e o par de olhos.
vec4 ag_putr(Hz h, vec2 c, vec2 dir, int cell, int rp, int mode, bool flip) {
	return ag_ink(h, e4_spr_raw(h, c, dir, cell, flip), rp, mode);
}

// SOMBRA ELÍPTICA NO CHÃO (regra Engano): xadrez escuro de 50% com a borda fechada, meio-eixo `rx` em `c`. Só o que fere
// tem; a isca nunca (`fake`). É a mesma de assets/vfx/elite_agatha_signs.png (a do corpo, GymMon).
vec4 ag_shadow(Hz h, vec2 c, float rx, bool fake) {
	if (fake) {
		return vec4(0.0);
	}
	vec2 d = (h.cw - c) * vec2(1.0, 2.7);
	float q = dot(d, d) / (rx * rx);
	if (q > 1.0) {
		return vec4(0.0);
	}
	return (q > 0.72 || mod(h.cell.x + h.cell.y, 2.0) < 1.0) ? vec4(0.04, 0.02, 0.06, 0.84) : vec4(0.0);
}

// `n` motivos iguais em volta de `c` no raio `rr` (o mais perto do pixel), erguidos `up` px.
vec4 ag_ring(Hz h, vec2 c, float n, float a0, float rr, float up, int cell, int rp, int mode) {
	vec2 d = h.cw - c + vec2(0.0, up);
	float sec = TAU / n;
	float an = a0 + floor((ang(d) - a0) / sec + 0.5) * sec;
	return ag_put(h, c - vec2(0.0, up) + vec2(cos(an), sin(an)) * rr, AG_UP, cell, rp, mode);
}

// Motivo em pé virado para o lado de `ax` (espelho de lado, sem girar): fantasmas que correm.
vec4 ag_side(Hz h, vec2 c, vec2 ax, int cell, int rp, int mode) {
	bool left = ax.x < 0.0;
	return ag_putr(h, c, left ? vec2(-1.0, 0.0) : AG_UP, cell, rp, mode, left);
}

// Fumaça roxa: `n` nuvens que nascem, incham e sobem desmanchando, do raio r0 ao r1 em `life` s.
vec4 ag_puffs(Hz h, vec2 c, float n, float a0, float r0, float r1, float age, float life, int rp) {
	if (age < 0.0 || age >= life) {
		return vec4(0.0);
	}
	float q = age / life;
	return ag_ring(h, c, n, a0, mix(r0, r1, 1.0 - (1.0 - q) * (1.0 - q)), floor(q * 5.0) * PX,
			G_PUFF0 + (q < 0.3 ? 0 : (q < 0.62 ? 1 : 2)), rp, 0);
}

// Chamas-fantasma pequenas que sobem em volta de `c` e somem em pontilhado.
vec4 ag_wisps(Hz h, vec2 c, float n, float a0, float r0, float r1, float age, float life, float fr) {
	if (age < 0.0 || age >= life) {
		return vec4(0.0);
	}
	float q = age / life;
	if (bayer4(h.cell) < q * q) {
		return vec4(0.0);
	}
	return ag_ring(h, c, n, a0, mix(r0, r1, q), floor(q * 9.0) * PX, G_WISP0 + int(mod(fr, 2.0)), R_GHOST, 0);
}

// Pixel de arte exato em `c`; e uma cruz de 3 pixels (faísca).
bool ag_dot(Hz h, vec2 c) {
	return art_off(h.cw, c) == vec2(0.0);
}

bool ag_plus(Hz h, vec2 c) {
	vec2 o = abs(art_off(h.cw, c));
	return o.x + o.y <= 1.0;
}

// Contorno da área que fere: aviso com a frente do tempo; golpe tracejado; no eco, nada.
vec4 ag_base(Hz h, EPal P, BC b, bool locked) {
	if (b.warn) {
		return e4_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, locked, 0.0);
	}
	if (!b.live) {
		return vec4(0.0);
	}
	return e4_rim(P, b.sd, h.cell, 1.0);
}

// Linhas de velocidade de 1 pixel atrás de `c` no rumo `dir` (referencial em pixels de arte).
bool ag_speed(Hz h, vec2 c, vec2 dir, float t0, float t1, float hw, float fr) {
	vec2 d = (h.cw - c) / PX;
	vec2 o = floor(vec2(dot(d, dir), dot(d, vec2(-dir.y, dir.x))) + 0.5);
	if (o.x > -t0 || o.x < -t1 || abs(o.y) > hw || mod(o.y, 3.0) != 0.0) {
		return false;
	}
	return mod(o.x - fr * 5.0 + floor(h21(vec2(o.y, 3.0)) * 13.0), 13.0) < 7.0;
}

// Fim de uma bola (acabou a vida ou bateu): uma nuvem de fumaça no lugar.
vec4 ag_poof(Hz h, BC b, int rp) {
	if (b.aft < 0.0) {
		return vec4(0.0);
	}
	return ag_put(h, h.o - vec2(0.0, floor(b.aft * 12.0) * PX), AG_UP, G_PUFF0 + (b.aft < 0.12 ? 0 : (b.aft < 0.28 ? 1 : 2)), rp, 0);
}

// Rumo pontilhado da bola no aviso (ela ainda está parada).
bool ag_aim(Hz h, BC b, float x0, float x1) {
	return b.warn && h.lp.x > x0 && h.lp.x < x1 && abs(h.lp.y) < 1.0 && fract((h.lp.x - b.fr * 4.0) / 10.0) < 0.5;
}

// --- Gengar ---

// Soco Sombrio (círculo; `ax` = do corpo para o alvo): o PUNHO de sombra. No aviso, armado na borda do lado do Gengar,
// recuando em degraus e piscando antes de sair, com a sombra elíptica embaixo (só o verdadeiro); no golpe atravessa o
// círculo com riscos e chamas-fantasma saltam; no eco, fumaça roxa.
vec4 ag_punch(Hz h, EPal P, BC b, bool fake) {
	vec2 dir = h.ax;
	vec2 hit = h.o + dir * 16.0;
	if (b.warn) {
		bool hot = b.u > 0.72;
		// armado atrás do corpo (que reaparece a `len` px do centro do círculo), na altura do ombro
		vec2 c0 = h.o - dir * (h.len + 64.0 + 12.0 * floor(b.u * 4.0) / 3.0) - vec2(0.0, 18.0 + (mod(b.fr, 4.0) < 2.0 ? 0.0 : PX));
		vec4 f = ag_put(h, c0, dir, G_FIST_2, R_SHADE, hot && mod(b.fr, 2.0) < 1.0 ? 2 : 0);
		if (f.a > 0.0) {
			return f;
		}
		vec4 s = ag_shadow(h, c0 + vec2(0.0, 50.0), 30.0, fake);
		if (s.a > 0.0) {
			return s;
		}
		return e4_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, false, 0.0);
	}
	if (b.live || b.aft < 0.09) {
		vec2 c = b.f < 1.0 ? h.o - dir * h.rad * 0.5 : hit;
		vec4 f = ag_put(h, c, dir, G_FIST_2, R_SHADE, b.f < 1.0 ? 2 : 0);
		if (f.a > 0.0) {
			return f;
		}
		if (ag_speed(h, c, dir, 26.0, 62.0, 10.0, b.fr)) {
			return vec4(AG_W, 1.0);
		}
		vec4 s = ag_shadow(h, c + vec2(0.0, 34.0), 30.0, fake);
		if (s.a > 0.0) {
			return s;
		}
	}
	vec4 w = ag_wisps(h, h.o, 6.0, h.seed, h.rad * 0.5, h.rad * 1.15, b.sq - 0.08, 0.5, b.fr);
	if (w.a > 0.0) {
		return w;
	}
	vec4 pf = ag_puffs(h, h.o, 4.0, h.seed + 0.5, h.rad * 0.3, h.rad * 0.8, b.sq - 0.16, 0.45, R_GHOST);
	if (pf.a > 0.0) {
		return pf;
	}
	return ag_base(h, P, b, false);
}

// Raio Confuso (bola que persegue): a espiral hipnótica girando, três faíscas em órbita e a sombra embaixo.
vec4 ag_ray(Hz h, EPal P, BC b, bool fake) {
	vec4 pf = ag_poof(h, b, R_PSY);
	if (b.aft >= 0.0) {
		return pf;
	}
	float a = b.fr * 0.52;
	vec4 s = ag_putr(h, h.o, vec2(cos(a), sin(a)), G_SWIRL_S, R_PSY, b.warn && mod(b.fr, 2.0) < 1.0 ? 1 : 0, false);
	if (s.a > 0.0) {
		return s;
	}
	for (int k = 0; k < 3; k++) {
		float ak = -a * 0.7 + float(k) * TAU / 3.0;
		if (ag_plus(h, h.o + vec2(cos(ak), sin(ak) * 0.7) * 24.0)) {
			return vec4(k == 0 ? vec3(1.0) : AG_RAMP[R_PSY * 5 + 3], 1.0);
		}
	}
	return ag_shadow(h, h.o + vec2(0.0, 26.0), 14.0, fake);
}

// Poça que fica (Tóxico: lodo roxo com a caveira; poça de veneno: verde): borda irregular na medida do círculo que fere,
// miolo ralo, bolhas que crescem e estouram. No aviso do Tóxico, gotas caem do alto. Some em pontilhado no fim.
vec4 ag_puddle(Hz h, EPal P, BC b, int rp, bool skull) {
	if (b.aft >= 0.0) {
		return vec4(0.0);
	}
	if (b.warn) {
		if (h.tele > 0.2) {
			for (int k = 0; k < 3; k++) {
				float ak = h.seed + float(k) * 2.1;
				float q = clamp(b.u * 1.25 - float(k) * 0.12, 0.0, 1.0);
				vec4 d = ag_put(h, h.o + vec2(cos(ak), sin(ak) * 0.6) * h.rad * 0.45 - vec2(0.0, floor((1.0 - q * q) * 60.0) * PX), AG_UP, G_DROP, rp, 0);
				if (d.a > 0.0 && q < 1.0) {
					return d;
				}
			}
			if (skull) {
				vec4 sk = ag_put(h, h.o, AG_UP, G_SKULL, R_BONE, 1);
				if (sk.a > 0.0) {
					return sk;
				}
			}
		}
		return e4_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, false, 0.0);
	}
	float rem = (h.act - b.sq) / 0.5;
	float born = b.sq / 0.16;
	if ((rem < 1.0 && bayer4(h.cell) > rem) || (born < 1.0 && bayer4(h.cell) > born)) {
		return vec4(0.0);
	}
	if (skull) {
		vec4 sk = ag_put(h, h.o - vec2(0.0, mod(floor(b.fr / 3.0), 2.0) * PX), AG_UP, G_SKULL, R_BONE, 0);
		if (sk.a > 0.0) {
			return sk;
		}
	}
	for (int k = 0; k < 3; k++) {
		float ph = fract(b.tq * 0.9 + float(k) * 0.37 + h.seed);
		if (ph > 0.85) {
			continue;
		}
		float ak = h.seed * 3.0 + float(k) * 2.2 + floor(b.tq * 0.9 + float(k) * 0.37 + h.seed) * 1.3;
		vec2 c = h.o + vec2(cos(ak), sin(ak) * 0.7) * h.rad * 0.55 - vec2(0.0, floor(ph * 4.0) * PX);
		vec4 bb = ag_put(h, c, AG_UP, G_BUB0 + (ph < 0.35 ? 0 : (ph < 0.72 ? 1 : 2)), rp, 0);
		if (bb.a > 0.0) {
			return bb;
		}
	}
	float wob = (vnoise(vec2(b.a * 2.4 + h.seed * 9.0, floor(b.tq * 3.0) * 0.37)) - 0.5) * 5.0;
	float sd = b.r - (h.rad - 3.0 + wob);
	if (sd >= 0.0 && sd < PX) {
		return fract(b.a * h.rad / 26.0) < 0.82 ? vec4(AG_O, 1.0) : vec4(0.0);
	}
	if (sd < 0.0 && sd >= -PX * 2.0) {
		return vec4(AG_RAMP[rp * 5 + (h.rel.y < 0.0 ? 2 : 1)], 1.0);
	}
	if (sd < 0.0 && bayer4(h.cell + vec2(mod(floor(b.fr / 4.0), 2.0), 0.0)) < 0.2) {
		return vec4(AG_RAMP[rp * 5], 0.9);
	}
	return vec4(0.0);
}

// Corrida de um Gengar pela linha (Duplicata; Desfile Fantasma): no aviso, os trilhos e a silhueta fantasma que mostra o
// caminho andando até a frente do tempo; no golpe, o fantasma dispara pela faixa em 3 quadros com rastro e sombra; no
// eco, chamas-fantasma ao longo da linha.
vec4 ag_rush(Hz h, EPal P, BC b, int cell, int rp, bool fake) {
	if (h.lp.x < -40.0 || h.lp.x > h.len + 46.0) {
		return vec4(0.0);
	}
	bool locked = h.lock_t > 0.0 && h.tm >= h.tele - h.lock_t;
	vec2 up = vec2(0.0, 14.0);
	if (b.warn) {
		// a silhueta do que vem, um passo à frente do corpo, inclinando para a largada
		float x = 56.0 + 8.0 * floor(b.u * 4.0);
		vec4 g = ag_side(h, ag_w(h, vec2(x, 0.0)) - up, h.ax, cell, rp, locked && mod(b.fr, 2.0) < 1.0 ? 2 : 1);
		if (g.a > 0.0) {
			return g;
		}
		return e4_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, locked, 0.0);
	}
	if (b.live) {
		float q = clamp((b.f + 0.5) / max(floor(h.act * E4_FPS), 1.0), 0.0, 1.0);
		float x = mix(30.0, h.len - 20.0, q);
		vec2 c = ag_w(h, vec2(x, 0.0));
		vec4 g = ag_side(h, c - up, h.ax, cell, rp, b.f < 1.0 ? 2 : 0);
		if (g.a > 0.0) {
			return g;
		}
		for (int k = 1; k <= 2; k++) {
			vec4 t = ag_side(h, ag_w(h, vec2(x - 54.0 * float(k), 0.0)) - up, h.ax, cell, rp, 1);
			if (t.a > 0.0 && x - 54.0 * float(k) > 0.0) {
				return t;
			}
		}
		vec4 s = ag_shadow(h, c + vec2(0.0, 22.0), 26.0, fake);
		if (s.a > 0.0) {
			return s;
		}
		if (h.lp.x < x - 20.0 && h.lp.x > 0.0 && abs(h.lp.y) < h.rad * 0.5 - 2.0 && mod(floor(h.lp.y / PX), 4.0) == 0.0
				&& fract((h.lp.x - b.fr * 26.0) / 44.0) < 0.55) {
			return vec4(AG_W, 1.0);
		}
		return e4_rim(P, b.sd, h.cell, 1.0);
	}
	float seg = 60.0;
	float k = floor(h.lp.x / seg + 0.5);
	float q = b.aft / 0.45;
	if (k < 1.0 || k * seg > h.len || bayer4(h.cell) < q) {
		return vec4(0.0);
	}
	return ag_put(h, ag_w(h, vec2(k * seg, 0.0)) - vec2(0.0, floor(q * 8.0) * PX), AG_UP, G_WISP0 + int(mod(b.fr + k, 2.0)), R_GHOST, 0);
}

// Bola Sombria (salvas): a esfera escura com o redemoinho, rastro de fiapos e a sombra no chão.
vec4 ag_ball(Hz h, EPal P, BC b, bool fake) {
	if (b.aft >= 0.0) {
		return ag_poof(h, b, R_SHADE);
	}
	vec4 s = ag_put(h, h.o, AG_UP, G_ORB0 + int(mod(floor(b.fr / 2.0), 2.0)), R_SHADE, b.warn ? (mod(b.fr, 2.0) < 1.0 ? 1 : 0) : 0);
	if (s.a > 0.0) {
		return s;
	}
	if (ag_aim(h, b, 22.0, 80.0)) {
		return vec4(AG_C, 1.0);
	}
	if (!b.warn) {
		for (int k = 1; k <= 3; k++) {
			vec2 c = h.o - h.ax * (10.0 + 13.0 * float(k)) + h.ay * (mod(b.fr + float(k), 2.0) < 1.0 ? 3.0 : -3.0);
			float rr = 11.0 - 2.5 * float(k);
			float d = length(h.cw - c);
			if (d < rr) {
				return d > rr - PX ? vec4(AG_O, 0.9) : (bayer4(h.cell) < 0.75 - 0.15 * float(k) ? vec4(AG_RAMP[R_SHADE * 5 + (k == 1 ? 2 : 1)], 1.0) : vec4(0.0));
			}
		}
	}
	return ag_shadow(h, h.o + vec2(0.0, 26.0), 14.0, fake);
}

// --- Golbat ---

// Supersônico (cone que confunde): arcos de som ondulados que saem da boca. No aviso, arcos finos tracejados andando
// devagar; no golpe, arcos grossos claros e rosa correndo para fora; no eco, os últimos somem em pontilhado.
vec4 ag_sonic(Hz h, EPal P, BC b) {
	bool locked = h.lock_t > 0.0 && h.tm >= h.tele - h.lock_t;
	if (b.warn) {
		vec4 e = e4_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, locked, 0.0);
		if (e.a > 0.0 || b.sd >= 0.0) {
			return e;
		}
		float rw = b.r + sin(b.a * 16.0) * 3.0;
		if (mod(rw - b.fr * 4.0, 46.0) < PX && fract(b.a * b.r / 16.0) < 0.55 && b.r > 24.0) {
			return vec4(locked ? P.w : P.c, 0.95);
		}
		return vec4(0.0);
	}
	if (b.sd >= PX) {
		return vec4(0.0);
	}
	float fade = b.live ? 1.0 : 1.0 - b.aft / 0.45;
	if (fade < 1.0 && bayer4(h.cell) > fade) {
		return vec4(0.0);
	}
	if (b.sd < 0.0 && b.r > 18.0) {
		float rw = b.r + sin(b.a * 16.0) * 5.0 - floor(h.tm * E4_FPS) * 16.0;
		float ph = mod(rw, 36.0);
		if (ph < PX * 2.0) {
			return vec4(mod(floor(rw / 36.0), 2.0) < 1.0 ? vec3(1.0) : AG_E, 1.0);
		}
		if (ph < PX * 3.0) {
			return vec4(AG_O, 0.95);
		}
		return vec4(0.0);
	}
	return b.live ? e4_rim(P, b.sd, h.cell, 1.0) : vec4(0.0);
}

// Presa Venenosa (bolas rápidas): a dentadura de presas que voa mordendo (abre e fecha), pingando veneno, com a sombra.
vec4 ag_fang(Hz h, EPal P, BC b, bool fake) {
	if (b.aft >= 0.0) {
		return ag_poof(h, b, R_VENOM);
	}
	vec4 s = ag_put(h, h.o, AG_UP, !b.warn && mod(floor(b.fr / 2.0), 2.0) < 1.0 ? G_FANGS_SHUT : G_FANGS, R_BONE, b.warn && mod(b.fr, 2.0) < 1.0 ? 2 : 0);
	if (s.a > 0.0) {
		return s;
	}
	if (ag_aim(h, b, 30.0, 76.0)) {
		return vec4(AG_V, 1.0);
	}
	if (!b.warn) {
		for (int k = 1; k <= 3; k++) {
			if (ag_plus(h, h.o - h.ax * (24.0 + 10.0 * float(k)) + h.ay * (mod(b.fr + float(k), 2.0) < 1.0 ? 4.0 : -4.0))) {
				return vec4(k == 1 ? AG_RAMP[R_VENOM * 5 + 2] : AG_V, 1.0);
			}
		}
	}
	return ag_shadow(h, h.o + vec2(0.0, 28.0), 16.0, fake);
}

// Revoada (bolas da borda): o MORCEGO batendo as asas. O verdadeiro tem a sombra no chão; a isca não.
vec4 ag_bat(Hz h, EPal P, BC b, bool fake) {
	if (b.aft >= 0.0) {
		return ag_poof(h, b, R_BAT);
	}
	bool down = mod(b.fr, 2.0) < 1.0;
	vec4 s = ag_put(h, h.o - vec2(0.0, down ? 0.0 : PX * 2.0), AG_UP, G_BAT0 + (down ? 1 : 0), R_BAT, 0);
	if (s.a > 0.0) {
		return s;
	}
	if (ag_aim(h, b, 30.0, 76.0)) {
		return vec4(AG_C, 1.0);
	}
	if (!b.warn && ag_speed(h, h.o, h.ax, 14.0, 34.0, 4.0, b.fr)) {
		return vec4(AG_C, 1.0);
	}
	return ag_shadow(h, h.o + vec2(0.0, 30.0), 18.0, fake);
}

// --- Haunter ---

// Par de olhos em `c` (centros a ±`gap`), quadro `open` (0 fechado, 1 meio, 2 aberto) a partir da célula `cell`.
vec4 ag_eyes(Hz h, vec2 c, float gap, int cell, int open, int rp, int mode) {
	vec4 l = ag_putr(h, c - vec2(gap, 0.0), AG_UP, cell + open, rp, mode, false);
	if (l.a > 0.0) {
		return l;
	}
	// o outro olho: a mesma célula virada 180° e espelhada de través = espelho de lado
	return ag_putr(h, c + vec2(gap, 0.0), vec2(-1.0, 0.0), cell + open, rp, mode, true);
}

// Sombra Noturna (círculo de dano fixo): um par de OLHOS abre sobre o círculo (fechados, meio, abertos) e o escudo
// rachado embaixo diz que defesa não ajuda; no golpe, uma chama-fantasma grande e duas pequenas sobem do chão; no eco, chamas pequenas
// que somem. A verdadeira tem a sombra elíptica no chão embaixo dos olhos; a isca não.
vec4 ag_night(Hz h, EPal P, BC b, bool fake) {
	vec2 ec = h.o - vec2(0.0, 30.0);
	if (b.warn || b.live) {
		int open = b.warn ? (b.u < 0.3 ? 0 : (b.u < 0.62 ? 1 : 2)) : 2;
		vec4 e = ag_eyes(h, ec, 23.0, G_EYES0, open, R_EYE, !b.warn && b.f < 1.0 ? 2 : 0);
		if (e.a > 0.0) {
			return e;
		}
		vec4 sh = ag_put(h, h.o + vec2(0.0, h.rad - 16.0), AG_UP, G_SHIELD, R_SKIN, b.warn && mod(floor(b.fr / 2.0), 2.0) < 1.0 ? 1 : 0);
		if (sh.a > 0.0) {
			return sh;
		}
	}
	if (b.warn) {
		vec4 s = ag_shadow(h, h.o + vec2(0.0, 6.0), 34.0, fake);
		if (s.a > 0.0) {
			return s;
		}
		return e4_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, false, 0.0);
	}
	if (b.live) {
		// a chama grande no meio e duas pequenas dos lados
		vec4 w = ag_put(h, h.o - vec2(0.0, 4.0 + b.f * 4.0), AG_UP, G_WISPB0 + int(mod(b.fr, 2.0)), R_SHADE, b.f < 1.0 ? 2 : 0);
		if (w.a > 0.0) {
			return w;
		}
		for (int k = 0; k < 2; k++) {
			vec4 w2 = ag_put(h, h.o + vec2(k == 0 ? -34.0 : 34.0, 14.0 - b.f * 2.0), AG_UP, G_WISP0 + int(mod(b.fr + float(k), 2.0)), R_GHOST, 0);
			if (w2.a > 0.0) {
				return w2;
			}
		}
		vec4 s = ag_shadow(h, h.o + vec2(0.0, 6.0), 34.0, fake);
		if (s.a > 0.0) {
			return s;
		}
		return e4_rim(P, b.sd, h.cell, 1.0);
	}
	return ag_wisps(h, h.o, 5.0, h.seed, h.rad * 0.4, h.rad * 0.8, b.aft, 0.45, b.fr);
}

// Língua no ângulo `at` do cone, até `len` px: a faixa rosa com sulco e a ponta larga.
vec4 ag_tongue(Hz h, float at, float len, int mode) {
	vec2 d = h.ax * cos(at) + h.ay * sin(at);
	float tip = max(len - 22.0, 24.0);
	vec4 tp = ag_put(h, h.o + d * tip, d, G_TONGUE, R_TONGUE, mode);
	if (tp.a > 0.0) {
		return tp;
	}
	return e4_limb(h, h.o, d, 4.0, tip - 38.0, 8.0, AG_O, AG_RAMP[R_TONGUE * 5], AG_RAMP[R_TONGUE * 5 + 1], AG_RAMP[R_TONGUE * 5 + 2],
			mode, 0.0, AG_W);
}

// Lambida (cone curto saindo de onde o Haunter reaparece): a LÍNGUA. No aviso, enrolada na boca, tremendo; no golpe sai
// inteira e lambe o cone de um lado ao outro em 3 quadros, com rastro e baba; no eco, recolhe.
vec4 ag_lick(Hz h, EPal P, BC b) {
	bool locked = h.lock_t > 0.0 && h.tm >= h.tele - h.lock_t;
	float half_a = h.rad * 0.78;
	if (b.warn) {
		vec4 c = ag_put(h, h.o + h.ax * 22.0 + vec2(0.0, mod(b.fr, 2.0) < 1.0 ? 0.0 : PX), AG_UP, G_CURL, R_TONGUE,
				locked && mod(b.fr, 2.0) < 1.0 ? 2 : 0);
		if (c.a > 0.0) {
			return c;
		}
		return e4_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, locked, 0.0);
	}
	float steps = max(floor(h.act * E4_FPS) - 1.0, 1.0);
	float q = clamp(b.f / steps, 0.0, 1.0);
	float at = mix(-half_a, half_a, q);
	if (b.live) {
		vec4 t = ag_tongue(h, at, h.reach, 0);
		if (t.a > 0.0) {
			return t;
		}
		// rastro da lambida: riscos em arco de onde ela veio
		if (b.sd < 0.0 && b.a < at && b.a > at - 0.7 && b.r > h.reach * 0.45) {
			float k = (b.a - (at - 0.7)) / 0.7;
			if (mod(floor((h.reach - b.r) / PX), 4.0) < 1.0) {
				return k > 0.3 ? vec4(AG_RAMP[R_TONGUE * 5 + 2], 1.0) : vec4(0.0);
			}
			if (bayer4(h.cell) < k * 0.3) {
				return vec4(AG_RAMP[R_TONGUE * 5 + 3], 1.0);
			}
		}
		return e4_rim(P, b.sd, h.cell, 1.0);
	}
	float back = b.aft / 0.3;
	if (back < 1.0) {
		vec4 t = ag_tongue(h, half_a, h.reach * (1.0 - floor(back * 4.0) / 4.0), 0);
		if (t.a > 0.0) {
			return t;
		}
	}
	// baba que ficou no chão
	if (b.sd < 0.0 && b.r > h.reach * 0.4 && bayer4(h.cell) > b.aft / 0.45
			&& grain(h.cw, vec2(0.0), 0.3, h.seed, false, 0.0) > 0.0) {
		return vec4(AG_RAMP[R_TONGUE * 5 + 3], 1.0);
	}
	return vec4(0.0);
}

// Hipnose (anel que abre do corpo, com a abertura girando): a ESPIRAL hipnótica. No aviso, a espiral grande gira no corpo
// e cresce; no golpe, o anel é uma faixa de riscos em espiral de duas cores alternadas que gira, com uma espiral pequena
// em cada ponta da abertura; a espiral do centro continua girando.
vec4 ag_hypno(Hz h, EPal P, BC b) {
	if (b.aft >= 0.0) {
		return vec4(0.0);
	}
	vec2 disc = h.o - vec2(0.0, 74.0); // o disco hipnótico gira em cima da cabeça dele
	if (abs(h.cw.x - disc.x) < 46.0 && abs(h.cw.y - disc.y) < 46.0) {
		float a = b.fr * 0.5;
		vec4 s = ag_putr(h, disc, vec2(cos(a), sin(a)), G_SWIRL, R_PSY, b.warn && b.u < 0.3 ? 1 : 0, false);
		if (s.a > 0.0) {
			return s;
		}
	}
	float off = abs(b.r - h.len) - h.thick * 0.5;
	if (off > 22.0) {
		return vec4(0.0);
	}
	if (b.warn) {
		return e4_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, false, 0.0);
	}
	for (int k = 0; k < 2; k++) {
		float ak = (k == 0 ? 1.0 : -1.0) * (h.extra + 14.0 / max(h.len, 30.0));
		float sa = b.fr * 0.6;
		vec4 s = ag_putr(h, ag_w(h, vec2(cos(ak), sin(ak)) * h.len), vec2(cos(sa), sin(sa)), G_SWIRL_S, R_PSY, 0, false);
		if (s.a > 0.0) {
			return s;
		}
	}
	if (b.sd < 0.0) {
		float st = fract((b.a * h.len + (b.r - h.len) * 1.3) / 22.0 - b.tq * 1.6);
		if (st < 0.2) {
			return vec4(AG_RAMP[R_PSY * 5 + 1], 1.0);
		}
		if (st > 0.5 && st < 0.7) {
			return vec4(AG_RAMP[R_PSY * 5 + 3], 1.0);
		}
		return vec4(0.0);
	}
	return e4_rim(P, b.sd, h.cell, 1.0);
}

// Olhar Malicioso (dois anéis sem abertura, do tamanho da arena: o que fecha e o que fica). O que fere é a faixa de FORA
// da borda de dentro. Desenho: uma roda de OLHOS enormes encostados nessa borda, que abrem no aviso (fechados, meio,
// abertos) e encaram; a borda em fio rosa tracejado e uma faixa rala escura logo depois dela. Só essa coroa de 96 px é
// pintada: `ag_look_idle` solta o resto do quad (≈ 1100 px de lado) antes de qualquer conta (medido no §18.4: era o golpe
// mais caro da Agatha).
const float AG_LOOK_BAND = 96.0;

// Quanto a roda de olhos fica para dentro da borda (px): no começo (a faixa ainda fora da arena) os olhos aparecem
// dentro da arena, na beira; conforme o anel fecha, voltam a encostar na borda por fora.
float ag_look_in(Hz h) {
	float span = h.lock_t - h.reach; // anel: `lock_t` guarda o raio inicial
	return span > 1.0 ? 100.0 * clamp((h.len - h.reach) / span, 0.0, 1.0) : 0.0;
}

bool ag_look_idle(Hz h, float r) {
	float edge = h.len - h.thick * 0.5;
	return r < edge - 6.0 - ag_look_in(h) * 1.5 || r > edge + AG_LOOK_BAND || h.tm >= h.tele + h.act + 0.45;
}

vec4 ag_look(Hz h, EPal P, BC b) {
	float edge = h.len - h.thick * 0.5;
	float out_d = b.r - edge;
	// o anel que fecha não deixa eco (o que fica já está no lugar)
	if (b.aft >= 0.0 && h.tele > 0.0) {
		return vec4(0.0);
	}
	int open = 2;
	if (b.warn) {
		open = b.u < 0.4 ? 0 : (b.u < 0.72 ? 1 : 2);
	} else if (b.aft >= 0.0) {
		open = b.aft < 0.2 ? 1 : 0;
	}
	float n = 12.0;
	float sec = TAU / n;
	float kk = floor(b.a / sec + 0.5);
	// pisca: cada olho fecha um quadro de vez em quando
	if (open == 2 && h21(vec2(kk, floor(b.tq * 2.0))) > 0.9 && mod(b.fr, 6.0) < 1.0) {
		open = 1;
	}
	float ak = kk * sec;
	vec2 c = ag_w(h, vec2(cos(ak), sin(ak)) * (edge + 40.0 - ag_look_in(h)));
	bool right = dot(c - h.o, vec2(1.0, 0.0)) > 0.0;
	vec4 e = ag_putr(h, c, right ? vec2(-1.0, 0.0) : AG_UP, G_EYE0 + open, R_EYE, !b.warn && b.f < 1.0 ? 2 : 0, right);
	if (e.a > 0.0) {
		return e;
	}
	if (out_d >= 0.0 && out_d < PX) {
		bool hot = b.warn && b.u > 0.72 && mod(b.fr, 2.0) < 1.0;
		return fract((b.a * edge - b.tq * 40.0) / 18.0) < 0.6 ? vec4(hot ? vec3(1.0) : AG_E, 1.0) : vec4(AG_O, 0.9);
	}
	if (out_d < 0.0 && out_d >= -PX) {
		return fract(b.a * edge / 28.0) < 0.78 ? vec4(AG_O, 0.9) : vec4(0.0);
	}
	if (out_d > 0.0 && !b.warn && b.aft < 0.0) {
		float dens = 0.3 * (1.0 - out_d / AG_LOOK_BAND);
		if (bayer4(h.cell) < dens) {
			return vec4(AG_D, 0.9);
		}
	}
	return vec4(0.0);
}

// --- Arbok ---

// Olhar Paralisante (cone com mira): dois OLHOS de cobra amarelos, de pupila em fenda, abrem no meio do cone; no golpe
// arregalam num clarão e raios finos saem pelo cone; no eco, fecham.
vec4 ag_glare(Hz h, EPal P, BC b) {
	bool locked = h.lock_t > 0.0 && h.tm >= h.tele - h.lock_t;
	vec2 mid = h.o + h.ax * h.reach * 0.62;
	int open = b.warn ? (b.u < 0.3 ? 0 : (b.u < 0.6 ? 1 : 2)) : (b.live ? 2 : (b.aft < 0.2 ? 1 : 0));
	if (b.aft < 0.4) {
		vec4 e = ag_eyes(h, mid, 42.0, G_EYE0, open, R_SNAKE_EYE, (b.live && b.f < 1.0) || (locked && mod(b.fr, 2.0) < 1.0) ? 2 : 0);
		if (e.a > 0.0) {
			return e;
		}
	}
	if (b.warn) {
		return e4_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, locked, 0.0);
	}
	if (!b.live) {
		return vec4(0.0);
	}
	if (b.sd < 0.0 && b.r > 26.0) {
		float ka = floor(b.a / 0.125 + 0.5) * 0.125;
		if (abs((b.a - ka) * b.r) < 1.2 && fract((b.r - b.fr * 12.0) / 28.0) < 0.5) {
			return vec4(mod(floor(b.a / 0.125 + 0.5), 2.0) < 1.0 ? AG_RAMP[R_SNAKE_EYE * 5 + 1] : vec3(1.0), 1.0);
		}
	}
	return e4_rim(P, b.sd, h.cell, 1.0);
}

// Enrolar (anel que fecha em volta do corpo, com a abertura girando ao contrário): o CORPO da Arbok, gomos roxos de
// barriga amarela em corrente, ondulando, com a cabeça de capelo numa ponta da abertura e a ponta da cauda na outra. No
// aviso os gomos aparecem um a um; no eco viram fumaça.
vec4 ag_wrap(Hz h, EPal P, BC b) {
	if (abs(b.r - h.len) > h.thick * 0.5 + 36.0) {
		return vec4(0.0);
	}
	float len = max(h.len, 30.0);
	float ah = h.extra + 20.0 / len;
	vec2 hd = vec2(cos(ah), sin(ah));
	vec2 td = vec2(cos(-ah), sin(-ah));
	if (b.aft < 0.0) {
		vec4 hh = ag_put(h, ag_w(h, hd * len), h.ax * hd.y - h.ay * hd.x, G_HEAD, R_ARBOK,
				b.warn && b.u > 0.72 && mod(b.fr, 2.0) < 1.0 ? 2 : 0);
		if (hh.a > 0.0) {
			return hh;
		}
		vec4 tt = ag_put(h, ag_w(h, td * len), -h.ax * td.y + h.ay * td.x, G_TAIL, R_ARBOK, 0);
		if (tt.a > 0.0) {
			return tt;
		}
	}
	float sp = 26.0;
	float kk = floor(b.a * len / sp + 0.5);
	float ak = kk * sp / len;
	if (abs(ak) > ah + 22.0 / len && abs(ak) < PI - 6.0 / len) {
		float wave = mod(kk + floor(b.fr / 3.0), 2.0) < 1.0 ? 4.0 : -4.0;
		vec2 c = ag_w(h, vec2(cos(ak), sin(ak)) * (len + wave));
		if (b.warn) {
			if (abs(ak) / PI < b.u * 1.3) {
				vec4 s = ag_put(h, c, AG_UP, G_SEG, R_ARBOK, b.u > 0.72 ? 0 : 1);
				if (s.a > 0.0) {
					return s;
				}
			}
		} else if (b.live) {
			vec4 s = ag_put(h, c, AG_UP, G_SEG, R_ARBOK, 0);
			if (s.a > 0.0) {
				return s;
			}
		} else if (mod(kk, 2.0) < 1.0) {
			vec4 s = ag_put(h, c - vec2(0.0, floor(b.aft * 14.0) * PX), AG_UP, G_PUFF0 + (b.aft < 0.15 ? 0 : (b.aft < 0.3 ? 1 : 2)), R_ARBOK, 0);
			if (s.a > 0.0) {
				return s;
			}
		}
	}
	return ag_base(h, P, b, false);
}

// O que cai do alto e respinga (Lixo Tóxico: o saco de lixo; Bomba de Lodo: a bola de lodo): no aviso desce em arco sobre
// a sombra que cresce; no golpe estoura num clarão e abre o respingo com gotas voando; no eco o respingo desmancha.
vec4 ag_lob(Hz h, EPal P, BC b, int cell, int rp, bool fake) {
	if (b.warn) {
		float q = b.u * b.u;
		float side = h21(vec2(h.seed, 3.0)) < 0.5 ? -1.0 : 1.0;
		vec4 s = ag_put(h, h.o - vec2(0.0, 12.0) + floor(vec2(side * 46.0, -190.0) * (1.0 - q) / PX) * PX, AG_UP, cell, rp, 0);
		if (s.a > 0.0) {
			return s;
		}
		vec4 sh = ag_shadow(h, h.o, h.rad * (0.3 + 0.5 * b.u), fake);
		if (sh.a > 0.0) {
			return sh;
		}
		return e4_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, false, 0.0);
	}
	if (b.f < 1.0) {
		vec4 s = ag_put(h, h.o - vec2(0.0, 12.0), AG_UP, cell, rp, 2);
		if (s.a > 0.0) {
			return s;
		}
	}
	float age = b.sq;
	if (age < 0.5) {
		float q = age / 0.5;
		vec4 d = ag_ring(h, h.o, 7.0, h.seed, h.rad * (0.5 + 0.7 * q), floor(sin(q * PI) * 10.0) * PX, G_DROP, rp, 0);
		if (d.a > 0.0) {
			return d;
		}
	}
	if (b.aft < 0.0 || bayer4(h.cell) > b.aft / 0.45) {
		vec4 sp = ag_put(h, h.o, AG_UP, G_SPLAT0 + (age < 0.17 ? 0 : 1), rp, 0);
		if (sp.a > 0.0) {
			return sp;
		}
	}
	return ag_base(h, P, b, false);
}

// Troca de Pele (círculo na pele que ficou; a pele é a cópia do corpo desenhada pelo GymMon, com sombra): no aviso, o
// contorno e lascas de pele que se soltam em volta e giram cada vez mais perto; no golpe a pele estoura: lascas voam em
// arco, anel de choque e fumaça; no eco, lascas no chão que somem.
vec4 ag_shed(Hz h, EPal P, BC b) {
	if (b.warn) {
		float rr = h.rad * (0.95 - 0.5 * b.u);
		vec4 f = ag_ring(h, h.o, 6.0, h.seed + b.fr * 0.12 * (0.5 + b.u), rr, 0.0, G_FLAKE, R_SKIN, b.u > 0.75 && mod(b.fr, 2.0) < 1.0 ? 2 : 1);
		if (f.a > 0.0) {
			return f;
		}
		return e4_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, false, 0.0);
	}
	float q = clamp(b.sq / 0.5, 0.0, 1.0);
	if (b.aft < 0.0 || bayer4(h.cell) > b.aft / 0.45) {
		vec4 f = ag_ring(h, h.o, 8.0, h.seed, h.rad * (0.25 + 0.85 * q), floor(sin(q * PI) * 14.0) * PX, G_FLAKE, R_SKIN, b.f < 1.0 ? 2 : 0);
		if (f.a > 0.0) {
			return f;
		}
	}
	vec4 pf = ag_puffs(h, h.o, 5.0, h.seed + 0.4, h.rad * 0.2, h.rad * 0.7, b.sq, 0.5, R_SKIN);
	if (pf.a > 0.0) {
		return pf;
	}
	float ring = b.sq * 380.0;
	if (abs(b.r - ring) < PX && ring > 6.0 && ring < h.rad * 1.2 && fract((h.cell.x + h.cell.y) / 6.0) < 0.67) {
		return vec4(AG_W, 1.0);
	}
	return ag_base(h, P, b, false);
}

// --- Gengar ás ---

// Comedor de Sonhos (mordida no jogador confuso): a MANDÍBULA. No aviso, as duas arcadas de presas abertas em cima e
// embaixo do círculo, fechando em degraus; no golpe batem no meio num clarão; no eco abrem e chamas-fantasma (o sonho
// comido) sobem.
vec4 ag_bite(Hz h, EPal P, BC b) {
	float open = b.warn ? 74.0 - 30.0 * floor(b.u * 4.0) / 4.0 : (b.live ? (b.f < 1.0 ? 22.0 : 14.0) : 14.0 + 40.0 * clamp(b.aft / 0.3, 0.0, 1.0));
	if (b.aft < 0.3) {
		int mode = (b.live && b.f < 1.0) || (b.warn && b.u > 0.75 && mod(b.fr, 2.0) < 1.0) ? 2 : 0;
		vec4 up = ag_putr(h, h.o - vec2(0.0, open), AG_UP, G_JAW, R_BONE, mode, false);
		if (up.a > 0.0) {
			return up;
		}
		vec4 dn = ag_putr(h, h.o + vec2(0.0, open), vec2(-1.0, 0.0), G_JAW, R_BONE, mode, false);
		if (dn.a > 0.0) {
			return dn;
		}
	}
	if (b.warn) {
		return e4_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, false, 0.0);
	}
	vec4 w = ag_wisps(h, h.o, 5.0, h.seed, h.rad * 0.3, h.rad * 0.7, b.sq - 0.1, 0.55, b.fr);
	if (w.a > 0.0) {
		return w;
	}
	float ring = b.sq * 420.0;
	if (abs(b.r - ring) < PX && ring > 6.0 && ring < h.rad && fract((h.cell.x + h.cell.y) / 6.0) < 0.67) {
		return vec4(AG_W, 1.0);
	}
	return ag_base(h, P, b, false);
}

vec4 e4_agatha(Hz h, int n, bool fake) {
	float r = length(h.lp);
	if (n == A_LOOK && ag_look_idle(h, r)) {
		return vec4(0.0);
	}
	if (h.kind == K_RING && abs(r - h.len) > h.thick * 0.5 + 40.0
			&& !(n == A_HYPNO && abs(h.rel.x) < 46.0 && abs(h.rel.y + 74.0) < 46.0)) {
		// anéis (Hipnose, Enrolar): o quad é o quadrado do raio final e só a coroa do anel atual tem desenho (mais o disco
		// hipnótico em cima da cabeça); o resto sai aqui, antes do ângulo e da distância à forma.
		return vec4(0.0);
	}
	EPal P = ag_pal();
	BC b = e4_bc(h, r);
	if (n == A_PUNCH) {
		return ag_punch(h, P, b, fake);
	}
	if (n == A_RAY) {
		return ag_ray(h, P, b, fake);
	}
	if (n == A_TOXIC) {
		return ag_puddle(h, P, b, R_SLUDGE, true);
	}
	if (n == A_POOL) {
		return ag_puddle(h, P, b, R_VENOM, false);
	}
	if (n == A_TEAM) {
		return ag_rush(h, P, b, G_GHOST, R_SHADE, fake);
	}
	if (n == A_PARADE) {
		return ag_rush(h, P, b, G_GHOST_2, R_GHOST, fake);
	}
	if (n == A_SONIC) {
		return ag_sonic(h, P, b);
	}
	if (n == A_FANG) {
		return ag_fang(h, P, b, fake);
	}
	if (n == A_BAT) {
		return ag_bat(h, P, b, fake);
	}
	if (n == A_NIGHT) {
		return ag_night(h, P, b, fake);
	}
	if (n == A_LICK) {
		return ag_lick(h, P, b);
	}
	if (n == A_HYPNO) {
		return ag_hypno(h, P, b);
	}
	if (n == A_LOOK) {
		return ag_look(h, P, b);
	}
	if (n == A_GLARE) {
		return ag_glare(h, P, b);
	}
	if (n == A_WRAP) {
		return ag_wrap(h, P, b);
	}
	if (n == A_GUNK) {
		return ag_lob(h, P, b, G_GUNK, R_SLUDGE, fake);
	}
	if (n == A_SLUDGE) {
		return ag_lob(h, P, b, G_SLUDGE, R_SLUDGE, fake);
	}
	if (n == A_SHED) {
		return ag_shed(h, P, b);
	}
	if (n == A_BALL) {
		return ag_ball(h, P, b, fake);
	}
	if (n == A_BITE) {
		return ag_bite(h, P, b);
	}
	return sk_basic(h);
}
