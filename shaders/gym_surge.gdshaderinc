// Skins dos golpes do Lt. Surge (plano 2026-12-14-lideres-padrao-elite, fatia S1v), no método que o dono aprovou no Brock.
// Incluído por shaders/gym_hazard_surge.gdshader depois de elite_common, elite_bruno e gym_brock: servem aqui sem cópia a
// leitura do atlas e as peças do Bruno (estrela de impacto, nuvens, cratera, rastro em meia-lua, divisas, saída do anel)
// e as do Brock (gb_snap, gb_front). A ordem SG_* é a de GymMon.E4_SKINS[GymMon.SURGE] (n = skin − SK_E4_0 − 6 × E4_PER_STAGE).
//
// Cada golpe é um DESENHO reconhecível em três tempos (aviso com o que vem, golpe, eco), na grade de arte (PX = 2), a 12
// quadros por segundo, sem área cheia:
//   Voltorb — Rolamento: a bola-fantasma rola pela pista; na corrida o corpo gira e deixa o trilho com faíscas de
//             estática; Bola Elétrica: a esfera junta faíscas na frente do corpo e sai atrás do jogador, com rastro;
//             Autodestruição: o Voltorb PISCA cada vez mais rápido enquanto os anéis fecham sobre ele, e estoura em
//             clarão, bola de fogo, coroa de labaredas e fumaça.
//   Pikachu — Ataque Rápido: o cometa branco e os riscos de velocidade; Trovão: a nuvem, o raio-guia que desce e o RAIO
//             que cai do céu sobre a mira, com arcos no chão e a marca queimada; Cauda de Ferro: a cauda de aço em raio
//             erguida e a varrida em meia-lua.
//   Raichu  — Raio: o zigue-zague grosso pela faixa; Descarga: o anel de ARCOS (corrente de raios) que abre, com a saída
//             marcada; Investida Trovão: o corpo envolto num aro de eletricidade, com raios nas bordas do rastro;
//             Tempestade: trovões com chuva e raio duplo, e a descarga com raios caindo sobre o anel.
// O piso de Vermilion é de aço e as placas da arena acendem em AMARELO e depois em BRANCO: o aviso dos golpes é
// azul-violeta (elétrico) ou vermelho (o corpo do Voltorb), sempre com contorno anil; o amarelo só aparece no miolo do
// raio, no instante do golpe.
// O atlas (assets/vfx/gym_surge_motifs.png, tools/make_gym_surge_motifs.py) repete as células do Brock e acrescenta as SS_*.

const int SG_ROLL = 0;
const int SG_BALL = 1;
const int SG_FUSE = 2;
const int SG_BOOM = 3;
const int SG_QUICK = 4;
const int SG_THUNDER = 5;
const int SG_TAIL = 6;
const int SG_BEAM = 7;
const int SG_DISCHARGE = 8;
const int SG_TACKLE = 9;
const int SG_STORM = 10;
const int SG_STORM_RING = 11;

const int SS_VOLT = 44;
const int SS_VOLT_L = 45;
const int SS_EBALL_A = 46;
const int SS_EBALL_B = 47;
const int SS_SPARK = 48;
const int SS_SPARK_S = 49;
const int SS_ZAP = 50;
const int SS_DART = 51;
const int SS_CLOUD = 52;
const int SS_TAIL = 53;
const int SS_BLAST0 = 54;
const int SS_BLAST1 = 55;
const int SS_CRATER_2 = 33; // a cratera do Bruno (× 2): aqui, a marca queimada
const int SS_CRATER_X = 34;

// Rampas (contorno, sombra, meio, luz) dos índices 1..4 do atlas.
const int SR_VOLT = 0;
const int SR_RED = 1;
const int SR_STEEL = 2;
const int SR_FIRE = 3;
const int SR_SMOKE = 4;
const int SR_CLOUD = 5;
const int SR_SPEED = 6;
const int SR_SCORCH = 7;
const vec3 SG_RAMP[32] = vec3[32](
	vec3(0.07, 0.05, 0.30), vec3(0.30, 0.24, 0.86), vec3(0.46, 0.62, 1.0), vec3(0.72, 0.92, 1.0), // eletricidade
	vec3(0.22, 0.03, 0.05), vec3(0.60, 0.08, 0.10), vec3(0.90, 0.17, 0.15), vec3(1.0, 0.48, 0.38), // Voltorb
	vec3(0.07, 0.08, 0.18), vec3(0.40, 0.45, 0.58), vec3(0.68, 0.74, 0.84), vec3(0.92, 0.95, 1.0), // aço
	vec3(0.30, 0.05, 0.02), vec3(0.86, 0.20, 0.05), vec3(1.0, 0.52, 0.10), vec3(1.0, 0.86, 0.36), // fogo
	vec3(0.17, 0.17, 0.22), vec3(0.40, 0.40, 0.47), vec3(0.56, 0.56, 0.63), vec3(0.74, 0.74, 0.80), // fumaça
	vec3(0.04, 0.04, 0.13), vec3(0.17, 0.17, 0.33), vec3(0.30, 0.31, 0.52), vec3(0.50, 0.53, 0.76), // nuvem de trovoada
	vec3(0.07, 0.05, 0.30), vec3(0.56, 0.64, 1.0), vec3(0.82, 0.90, 1.0), vec3(1.0, 1.0, 1.0), // velocidade
	vec3(0.03, 0.03, 0.05), vec3(0.11, 0.09, 0.13), vec3(0.24, 0.20, 0.30), vec3(0.42, 0.36, 0.58)); // queimado

const vec3 SG_INK = vec3(0.07, 0.05, 0.30); // contorno anil
const vec3 SG_VIO = vec3(0.44, 0.34, 1.0); // aviso: azul-violeta
const vec3 SG_CYAN = vec3(0.62, 0.90, 1.0);
const vec3 SG_YEL = vec3(1.0, 0.90, 0.28); // acento A: o miolo do raio (só no golpe)
const vec3 SG_GREY = vec3(0.72, 0.75, 0.83); // acento B: a sombra da metade branca do Voltorb
const float SG_SKY = 100.0; // px de arte: altura da nuvem do Trovão (LegendHazardArt.SURGE_SKY cobre)

// Paleta do aviso: 0 elétrico (azul-violeta), 1 o corpo do Voltorb (vermelho).
EPal sg_pal(int ty) {
	EPal P;
	P.o = SG_INK;
	P.d = vec3(0.24, 0.18, 0.64);
	P.m = vec3(0.80, 0.90, 1.0);
	P.c = SG_VIO;
	P.w = vec3(1.0, 0.84, 1.0); // o pisca do fim do aviso é lilás: o branco é das placas carregadas
	P.a1 = SG_YEL;
	P.a2 = SG_CYAN;
	if (ty == 1) {
		P.o = vec3(0.22, 0.03, 0.05);
		P.d = vec3(0.56, 0.08, 0.10);
		P.m = vec3(1.0, 0.80, 0.76);
		P.c = vec3(1.0, 0.20, 0.18);
		P.w = vec3(1.0, 0.80, 0.78);
	}
	return P;
}

// Cor do índice `ix` na rampa `rp`. Modo 0 cheio; 1 fantasma (o aviso: contorno inteiro e miolo em xadrez, com o chão
// aparecendo); 2 clarão.
vec4 sg_ink(Hz h, int ix, int rp, int mode) {
	if (ix == 0) {
		return vec4(0.0);
	}
	if (ix == 1) {
		return vec4(SG_RAMP[rp * 4], 1.0);
	}
	if (mode == 1) {
		return bayer2(h.cell) < 0.5 ? vec4(SG_RAMP[rp * 4 + 2], 1.0) : vec4(0.0);
	}
	if (mode == 2) {
		return vec4(ix == 2 ? SG_RAMP[rp * 4 + 3] : vec3(1.0), 1.0);
	}
	if (ix <= 4) {
		return vec4(SG_RAMP[rp * 4 + ix - 1], 1.0);
	}
	return vec4(ix == 5 ? vec3(1.0) : (ix == 6 ? SG_YEL : SG_GREY), 1.0);
}

// Motivo `id` (célula exata do atlas) em `c`, apontado para `dir`.
vec4 sg_put(Hz h, vec2 c, vec2 dir, int id, int rp, int mode) {
	return sg_ink(h, e4_spr_raw(h, c, dir, id, false), rp, mode);
}

// O motivo mais perto do pixel entre `n` iguais numa elipse (rx, ry) em volta de `c`, a partir do ângulo `a0`. `aim`: 0
// em pé, 1 apontado para fora, −1 para dentro.
vec4 sg_around(Hz h, vec2 c, float n, float a0, float rx, float ry, int id, int rp, int mode, int aim) {
	vec2 d = h.cw - c;
	float sec = TAU / n;
	float an = a0 + floor((ang(vec2(d.x, d.y * rx / max(ry, 1.0))) - a0) / sec + 0.5) * sec;
	vec2 dir = vec2(cos(an), sin(an));
	return sg_put(h, gb_snap(c + dir * vec2(rx, ry)), aim == 0 ? BR_E : dir * float(aim), id, rp, mode);
}

// Raio em zigue-zague ao longo de +x, no referencial `o` (pixels de arte: ao longo, de través): nós a cada `seg` pixels,
// alternando de lado até `amp`, ligados por retas; meia-espessura do miolo `w`. Devolve 3 miolo, 2 brilho, 1 contorno, 0
// nada. `wrap` > 0: os nós repetem a cada `wrap` (número par): o raio fecha em anel.
int sg_bolt(vec2 o, float seg, float amp, float seed, float w, float wrap) {
	float k = floor(o.x / seg);
	float s = mod(k, 2.0) < 1.0 ? 1.0 : -1.0;
	float k0 = wrap > 0.0 ? mod(k, wrap) : k;
	float k1 = wrap > 0.0 ? mod(k + 1.0, wrap) : k + 1.0;
	float a = s * amp * (0.4 + 0.6 * h21(vec2(k0, seed)));
	float b = -s * amp * (0.4 + 0.6 * h21(vec2(k1, seed)));
	float sl = (b - a) / seg;
	float d = abs(o.y - mix(a, b, (o.x - k * seg) / seg)) / sqrt(1.0 + sl * sl);
	return d < w ? 3 : (d < w + 1.0 ? 2 : (d < w + 2.0 ? 1 : 0));
}

// Cor do raio no golpe: miolo branco, brilho amarelo, contorno anil. `flash`: o primeiro quadro, todo claro.
vec4 sg_volt(int lv, bool flash) {
	if (lv == 0) {
		return vec4(0.0);
	}
	return vec4(lv == 3 ? vec3(1.0) : (lv == 2 ? (flash ? vec3(1.0, 1.0, 0.8) : SG_YEL) : SG_INK), 1.0);
}

// Borda do aviso em dente de raio: um traço em cada 3 sai 1 pixel de arte.
float sg_jag(float m) {
	return mod(floor(m / (2.0 * PX)), 3.0) < 1.0 ? PX : 0.0;
}

vec4 sg_warn(Hz h, EPal P, BC b, bool locked) {
	return e4_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, locked, b.sd > -PX && b.sd < PX * 2.0 ? sg_jag(b.m) : 0.0);
}

// Contorno da área que fere: no aviso o de dentes com a frente do tempo; no golpe o tracejado; no eco, nada.
vec4 sg_base(Hz h, EPal P, BC b, bool locked) {
	if (b.warn) {
		return sg_warn(h, P, b, locked);
	}
	if (!b.live) {
		return vec4(0.0);
	}
	return e4_rim(P, b.sd, h.cell, 1.0);
}

bool sg_locked(Hz h) {
	return h.lock_t > 0.0 && h.tm >= h.tele - h.lock_t;
}

bool sg_hot(BC b) {
	return b.u > 0.72 && mod(b.fr, 2.0) < 1.0;
}

// Giro em passos de 90° (a bola que rola): um quarto de volta a cada quadro.
vec2 sg_quarter(float fr) {
	float turn = mod(fr, 4.0);
	return turn < 1.0 ? vec2(1.0, 0.0) : (turn < 2.0 ? vec2(0.0, 1.0) : (turn < 3.0 ? vec2(-1.0, 0.0) : vec2(0.0, -1.0)));
}

// Divisas que correm pelo eixo da pista (aviso das investidas).
bool sg_lane_chev(Hz h, vec2 o, float fr) {
	return h.lp.x > 20.0 && h.lp.x < h.len && abs(o.y) <= 3.0 && br_chev(vec2(mod(o.x - fr * 2.0, 16.0), o.y), 9.0, 3.0);
}

// Aro de eletricidade de raio `rad` em volta de `c` (a Investida Trovão envolve o corpo): um raio fechado em anel, que
// troca de forma a cada 2 quadros, e quatro raiozinhos que saltam para fora. `ghost`: o do aviso, fino e na cor do aviso.
vec4 sg_aura(Hz h, EPal P, vec2 c, float rad, float fr, float seed, bool ghost, bool hot) {
	vec2 d = h.cw - c;
	float r = length(d);
	if (abs(r - rad) > 26.0) {
		return vec4(0.0);
	}
	if (!ghost) {
		vec4 z = sg_around(h, c, 4.0, fr * 0.8, rad + 13.0, rad + 13.0, SS_ZAP, SR_VOLT, 0, 1);
		if (z.a > 0.0) {
			return z;
		}
	}
	if (abs(r - rad) > 10.0) {
		return vec4(0.0);
	}
	float n = max(4.0, 2.0 * floor(TAU * rad / (5.0 * PX) * 0.5));
	vec2 po = vec2(ang(d) / TAU * n * 5.0, floor((r - rad) / PX + 0.5));
	int lv = sg_bolt(po, 5.0, 3.0, seed + floor(fr / 2.0) * 1.7, ghost ? 0.4 : 0.9, n);
	if (ghost) {
		return lv >= 2 && bayer2(h.cell + fr) < 0.5 ? vec4(hot ? P.w : P.c, 1.0) : vec4(0.0);
	}
	return sg_volt(lv, false);
}

// --- Voltorb ---

// Rolamento (pista da investida: linha de dano 0, quem fere é o corpo): no aviso, o VOLTORB-fantasma rola pela pista, um
// quarto de volta por quadro, e as divisas correm; na corrida o corpo gira (GymMon) e deixa o trilho: duas marcas
// escuras, riscos de velocidade e faíscas de estática que saltam para os lados; depois o trilho some em pontilhado.
vec4 sg_roll(Hz h, EPal P, BC b) {
	vec2 lp = h.lp;
	vec2 o = vec2(floor(lp.x / PX + 0.5), floor(lp.y / PX + 0.5));
	float hw = h.rad * 0.5;
	if (b.warn) {
		float run = floor(fract(b.tq * 1.15) * 8.0) / 8.0;
		vec4 g = sg_put(h, br_w(h, vec2(30.0 + (h.len - 30.0) * run, 0.0)) - vec2(0.0, hw * 0.8), sg_quarter(b.fr), hw > 21.0 ? SS_VOLT_L : SS_VOLT, SR_RED, 1);
		if (g.a > 0.0) {
			return g;
		}
		if (sg_lane_chev(h, o, b.fr)) {
			return vec4(sg_hot(b) ? P.w : P.c, 1.0);
		}
		return sg_warn(h, P, b, false);
	}
	float front = gb_front(h);
	float fade = b.aft < 0.0 ? 1.0 : clamp(1.0 - b.aft / 0.45, 0.0, 1.0);
	float d = front - lp.x;
	if (lp.x > 0.0 && d > 0.0) {
		// estática: um raiozinho a cada 28 px, de um lado e do outro, que salta e some
		float kk = floor(lp.x / 28.0);
		float cx = (kk + 0.5) * 28.0;
		float age = (front - cx) / max(h.len, 1.0) * h.act + max(b.aft, 0.0);
		if (front > cx && age < 0.4) {
			float sd = mod(kk, 2.0) < 1.0 ? -1.0 : 1.0;
			float hop = floor(sin(age / 0.4 * PI) * 6.0) * PX;
			vec4 z = sg_put(h, gb_snap(br_w(h, vec2(cx, sd * (hw + 8.0))) - vec2(0.0, hop)), normalize(h.ay * sd - h.ax * 0.5), age < 0.25 ? SS_ZAP : SS_SPARK_S, SR_VOLT, 0);
			if (z.a > 0.0) {
				return z;
			}
		}
		if (d > 6.0 && bayer4(h.cell) < fade) {
			float ay = abs(o.y);
			float wy = floor(hw * 0.6 / PX);
			if (ay == wy || ay == wy + 1.0) {
				return mod(o.x, 7.0) < 5.0 ? vec4(ay == wy ? P.o : P.d, 1.0) : vec4(0.0);
			}
			if (ay < wy && d < 96.0 && mod(o.y, 3.0) == 0.0 && mod(o.x - b.fr * 3.0 + floor(h21(vec2(o.y, 2.0)) * 11.0), 11.0) < 4.0) {
				return vec4(P.m, 1.0);
			}
		}
	}
	return sg_base(h, P, b, false);
}

// Bola Elétrica (bola que persegue): no aviso, a ESFERA-fantasma na frente do corpo, com faíscas chegando de fora e o
// rumo tracejado; solta, é a esfera de miolo branco com os arcos que trocam de lugar (2 quadros), raiozinho e faíscas
// atrás; no fim estoura em faíscas. A bola desenhada tem o raio que fere.
vec4 sg_ball(Hz h, EPal P, BC b) {
	vec2 c = gb_snap(h.o);
	int id = mod(b.fr, 2.0) < 1.0 ? SS_EBALL_A : SS_EBALL_B;
	if (b.warn) {
		float q = fract(b.tq * 2.4);
		vec4 z = sg_around(h, c, 4.0, b.fr * 0.4, 28.0 - 16.0 * q, 28.0 - 16.0 * q, q < 0.5 ? SS_SPARK_S : SS_SPARK, SR_VOLT, 0, 0);
		if (z.a > 0.0) {
			return z;
		}
		vec4 g = sg_put(h, c, BR_E, id, SR_VOLT, sg_hot(b) ? 2 : 1);
		if (g.a > 0.0) {
			return g;
		}
		if (h.lp.x > h.rad + 4.0 && h.lp.x < h.rad + 4.0 + 44.0 * b.u && abs(h.lp.y) < PX && fract((h.lp.x - b.tq * 40.0) / 10.0) < 0.5) {
			return vec4(sg_hot(b) ? P.w : P.c, 1.0);
		}
		return vec4(0.0);
	}
	if (b.aft >= 0.0) {
		float rr = 6.0 + b.aft * 50.0;
		return sg_around(h, c, 4.0, 0.6, rr, rr, b.aft < 0.2 ? SS_SPARK : SS_SPARK_S, SR_VOLT, 0, 0);
	}
	vec4 s = sg_put(h, c, BR_E, id, SR_VOLT, 0);
	if (s.a > 0.0) {
		return s;
	}
	if (mod(b.fr, 3.0) < 2.0) {
		vec4 z = sg_put(h, gb_snap(h.o - h.ax * (h.rad + 12.0)), -h.ax, SS_ZAP, SR_VOLT, 0);
		if (z.a > 0.0) {
			return z;
		}
	}
	for (int k = 0; k < 2; k++) {
		float fk = float(k);
		if (mod(b.fr + fk, 3.0) < 2.0) {
			vec4 t = sg_put(h, gb_snap(h.o - h.ax * (h.rad + 26.0 + 10.0 * fk) + h.ay * (k == 0 ? 4.0 : -3.0)), BR_E, k == 0 ? SS_SPARK : SS_SPARK_S, SR_VOLT, 0);
			if (t.a > 0.0) {
				return t;
			}
		}
	}
	return vec4(0.0);
}

// O Voltorb piscando: disco pontilhado claro por cima do corpo e o aro (o GymMon manda a altura do meio da bola em
// `h.len` e o raio dela em `h.thick`, na escala do sprite).
vec4 sg_blink(Hz h, vec2 c, float br) {
	float r = length(h.cw - c);
	if (r < br - PX) {
		return bayer2(h.cell) < 0.5 ? vec4(1.0) : vec4(0.0);
	}
	return r < br + PX ? vec4(1.0, 0.92, 0.88, 1.0) : vec4(0.0);
}

// Autodestruição, o canal (círculo de dano 0 em volta do corpo, só desenho: não tem contorno de aviso porque não fere):
// o Voltorb PISCA cada vez mais rápido, anéis vermelhos tracejados fecham sobre ele (junta carga), raiozinhos correm
// para dentro e os traços de perigo crescem em volta. Se o canal quebra (`lock_t` = 1, GymMon), sai fumaça e faíscas.
vec4 sg_fuse(Hz h, EPal P, BC b) {
	float br = max(h.thick, 12.0);
	vec2 c = gb_snap(h.o - vec2(0.0, h.len)) + vec2(1.0);
	vec2 d = h.cw - c;
	float r = length(d);
	if (!b.warn) {
		if (b.aft < 0.0 || h.lock_t < 0.5 || r > br + 50.0) {
			return vec4(0.0);
		}
		vec4 sm = sg_put(h, gb_snap(c - vec2(0.0, br + b.aft * 40.0)), BR_E, S_DUST2, SR_SMOKE, 0);
		if (sm.a > 0.0) {
			return sm;
		}
		return sg_around(h, c, 5.0, 0.3, br + 4.0 + b.aft * 50.0, br + 4.0 + b.aft * 50.0, SS_SPARK_S, SR_VOLT, 0, 0);
	}
	if (r > h.rad + 16.0) {
		return vec4(0.0);
	}
	float beat = b.u < 0.4 ? 6.0 : (b.u < 0.75 ? 4.0 : 2.0);
	bool lit = mod(b.fr, beat) < beat * 0.5;
	if (lit && r < br + PX) {
		vec4 bl = sg_blink(h, c, br);
		if (bl.a > 0.0) {
			return bl;
		}
	}
	float wa = ang(d);
	// traços de perigo: oito, crescem com o canal
	if (r > br + 6.0 && r < br + 8.0 + 26.0 * floor(b.u * 6.0) / 6.0 + (lit ? 4.0 : 0.0)) {
		float sec = TAU / 8.0;
		float ak = floor(wa / sec + 0.5) * sec;
		if (abs(atan(sin(wa - ak), cos(wa - ak))) * r < PX && mod(floor(r / PX) - b.fr, 4.0) < 3.0) {
			return vec4(lit ? P.w : P.c, 1.0);
		}
	}
	// anéis que fecham sobre o corpo, cada vez mais depressa
	float rate = b.u < 0.4 ? 1.0 : (b.u < 0.75 ? 1.6 : 2.6);
	float rr = br + 8.0 + (h.rad - br - 8.0) * (1.0 - floor(fract(b.tq * rate) * 8.0) / 8.0);
	if (abs(r - rr) < PX && fract(wa * rr / 14.0) < 0.55) {
		return vec4(P.c, 1.0);
	}
	if (r >= rr + PX && r < rr + PX * 2.0 && fract(wa * rr / 14.0) < 0.55) {
		return vec4(P.o, 1.0);
	}
	// raiozinhos que correm para dentro
	float q = fract(b.tq * 1.7);
	float zr = h.rad - (h.rad - br - 14.0) * q;
	return sg_around(h, c, 5.0, b.fr * 0.17, zr, zr, SS_ZAP, SR_VOLT, lit ? 2 : 0, -1);
}

// Autodestruição, o estouro (círculo grande em volta do corpo): no aviso o Voltorb pisca a cada quadro e doze traços de
// perigo correm do corpo até a borda; no golpe, o CLARÃO em estrela, a bola de fogo vazada no meio, duas coroas de
// labaredas que abrem até a borda e o anel de choque; depois, a marca queimada e a fumaça que sobe.
vec4 sg_boom(Hz h, EPal P, BC b) {
	float R = h.rad;
	float br = max(h.thick, 12.0);
	vec2 c = gb_snap(h.o - vec2(0.0, h.len)) + vec2(1.0);
	float wa = ang(h.rel);
	if (b.warn) {
		if (mod(b.fr, 2.0) < 1.0) {
			vec4 bl = sg_blink(h, c, br);
			if (bl.a > 0.0) {
				return bl;
			}
		}
		vec4 acc = sg_warn(h, P, b, false);
		if (acc.a > 0.0 || b.sd >= 0.0) {
			return acc;
		}
		float sec = TAU / 12.0;
		float ak = floor(wa / sec + 0.5) * sec;
		if (b.r > br + 10.0 && b.r < R * b.u && abs(atan(sin(wa - ak), cos(wa - ak))) * b.r < PX && mod(floor(b.r / PX) - b.fr * 2.0, 9.0) < 5.0) {
			return vec4(sg_hot(b) ? P.w : P.c, 1.0);
		}
		return acc;
	}
	if (b.r > R + 40.0) {
		return vec4(0.0);
	}
	if (b.aft >= 0.0) {
		// fumaça que sobe em duas coroas e a marca queimada
		float q = b.aft / 0.45;
		for (int k = 0; k < 2; k++) {
			float rk = R * (k == 0 ? 0.42 : 0.82);
			vec4 sm = sg_around(h, h.o - vec2(0.0, 8.0 + b.aft * 50.0), k == 0 ? 6.0 : 11.0, 0.3 + float(k), rk, rk * 0.8, S_DUST2, SR_SMOKE, 0, 0);
			if (sm.a > 0.0) {
				return sm;
			}
		}
		vec4 cr = sg_put(h, gb_snap(h.o), BR_E, SS_CRATER_X, SR_SCORCH, 0);
		return cr.a > 0.0 && bayer4(h.cell) > q - 0.3 ? cr : vec4(0.0);
	}
	float k = min(1.0, (b.f + 1.0) / max(1.0, floor(h.act * E4_FPS + 0.5))); // 0..1 pelo golpe
	if (b.r < 80.0) {
		vec4 bl = sg_put(h, c, BR_E, b.f < 2.0 ? SS_BLAST0 : SS_BLAST1, SR_FIRE, b.f < 1.0 ? 2 : 0);
		if (bl.a > 0.0) {
			return bl;
		}
	}
	// coroas de labaredas que abrem
	for (int j = 0; j < 2; j++) {
		float rj = R * (j == 0 ? 0.30 + 0.22 * k : 0.55 + 0.33 * k);
		vec4 fl = sg_around(h, h.o - vec2(0.0, 6.0), j == 0 ? 7.0 : 13.0, 0.2 + float(j) * 0.4, rj, rj * 0.86, b.f < 2.0 ? S_DUST0 : S_DUST1, SR_FIRE, b.f < 1.0 ? 2 : 0, 0);
		if (fl.a > 0.0) {
			return fl;
		}
	}
	vec4 rim = e4_rim(P, b.sd, h.cell, 1.0);
	if (rim.a > 0.0 || b.sd >= 0.0) {
		return rim;
	}
	// anel de choque e brasas que voam
	float ring = R * k;
	if (abs(b.r - ring + 6.0) < PX && fract(wa * b.r / 16.0) < 0.7) {
		return vec4(1.0);
	}
	float sec = TAU / 16.0;
	float ak = floor(wa / sec + 0.5) * sec;
	if (b.r > ring - 44.0 && b.r < ring - 10.0 && abs(atan(sin(wa - ak), cos(wa - ak))) * b.r < PX && mod(floor(b.r / PX) + floor(ak * 5.0), 5.0) < 3.0) {
		return vec4(SG_RAMP[SR_FIRE * 4 + 3], 1.0);
	}
	return vec4(0.0);
}

// --- Pikachu ---

// Ataque Rápido (pista da investida): no aviso, o COMETA-fantasma corre a pista duas vezes por segundo e as divisas
// correm; na corrida o cometa branco vai na frente do corpo e ficam os riscos de velocidade, longos e claros, com dois
// cometas residuais; depois os riscos somem em pontilhado.
vec4 sg_quick(Hz h, EPal P, BC b) {
	vec2 lp = h.lp;
	vec2 o = vec2(floor(lp.x / PX + 0.5), floor(lp.y / PX + 0.5));
	float hw = h.rad * 0.5;
	vec2 up = vec2(0.0, hw * 0.6);
	if (b.warn) {
		float run = floor(fract(b.tq * 2.0) * 8.0) / 8.0;
		vec4 g = sg_put(h, br_w(h, vec2(36.0 + (h.len - 36.0) * run, 0.0)) - up, h.ax, SS_DART, SR_SPEED, 1);
		if (g.a > 0.0) {
			return g;
		}
		if (sg_lane_chev(h, o, b.fr * 2.0)) {
			return vec4(sg_hot(b) ? P.w : P.c, 1.0);
		}
		return sg_warn(h, P, b, false);
	}
	float front = gb_front(h);
	float fade = b.aft < 0.0 ? 1.0 : clamp(1.0 - b.aft / 0.35, 0.0, 1.0);
	float d = front - lp.x;
	if (b.live) {
		vec4 g = sg_put(h, br_w(h, vec2(front + hw + 28.0, 0.0)) - up, h.ax, SS_DART, SR_SPEED, b.f < 1.0 ? 2 : 0);
		if (g.a > 0.0) {
			return g;
		}
	}
	if (lp.x > 0.0 && d > 0.0) {
		// cometas residuais
		float kk = floor(lp.x / 64.0);
		float cx = (kk + 0.5) * 64.0;
		float age = (front - cx) / max(h.len, 1.0) * h.act + max(b.aft, 0.0);
		if (front > cx + 30.0 && age < 0.22) {
			vec4 g = sg_put(h, br_w(h, vec2(cx, 0.0)) - up, h.ax, SS_DART, SR_SPEED, 1);
			if (g.a > 0.0) {
				return g;
			}
		}
		// riscos de velocidade: longos, mais cheios perto do corpo
		float ay = abs(o.y);
		float wy = floor(hw / PX) - 1.0;
		float near = clamp(1.0 - d / max(h.len, 1.0), 0.0, 1.0);
		if (ay <= wy && mod(o.y, 2.0) == 0.0 && bayer4(h.cell) < fade * (0.35 + 0.65 * near)) {
			float ph = mod(o.x - b.fr * 5.0 + floor(h21(vec2(o.y, 4.0)) * 19.0), 19.0);
			if (ph < 13.0) {
				return vec4(ay <= 2.0 ? vec3(1.0) : (ph < 4.0 ? P.c : P.m), 1.0);
			}
		}
	}
	return sg_base(h, P, b, false);
}

// Trovão (círculo no jogador): no aviso, a NUVEM escura em cima, o raio-guia fino que desce dela até tocar o chão no fim
// do aviso e a mira em cruz no círculo; no golpe o RAIO cai do céu (grosso no primeiro quadro, com um ramo), a estrela
// abre no chão e seis arcos correm do centro à borda; depois ficam a marca queimada, a fumaça e faíscas. `storm`
// (Tempestade): chuva dentro do círculo e raio duplo.
vec4 sg_thunder(Hz h, EPal P, BC b, bool storm) {
	float R = h.rad;
	vec2 rel = h.rel;
	float r = length(rel);
	vec2 o = vec2(floor(-rel.y / PX), floor(rel.x / PX + 0.5)); // (altura, través) em pixels de arte
	if (o.x > SG_SKY - 22.0 && b.aft < 0.2) {
		vec4 cl = sg_put(h, gb_snap(h.o - vec2(0.0, SG_SKY * PX)), BR_E, SS_CLOUD, SR_CLOUD, b.warn ? (b.u < 0.3 ? 1 : 0) : (b.f < 1.0 ? 2 : 0));
		if (cl.a > 0.0) {
			return cl;
		}
	}
	if (storm && b.aft < 0.0 && o.x > 2.0 && o.x < SG_SKY - 10.0 && abs(rel.x) < R * 0.85 && mod(o.y, 4.0) < 1.0) {
		// chuva: traços que caem, uma coluna sim, outra não
		float col = floor(o.y / 4.0);
		if (h21(vec2(col, 9.0)) < 0.55 && mod(o.x + b.fr * 5.0 + floor(h21(vec2(col, 3.0)) * 14.0), 14.0) < 4.0) {
			return vec4(SG_CYAN, 1.0);
		}
	}
	if (b.warn) {
		float tip = SG_SKY * (1.0 - min(1.0, b.u / 0.85));
		if (o.x > max(tip, 1.0) && o.x < SG_SKY - 8.0 && abs(o.y) < 9.0) {
			int lv = sg_bolt(o, 7.0, 4.0, h.seed, 0.5, 0.0);
			if (lv >= 2 && mod(o.x + b.fr, 3.0) < 2.0) {
				return vec4(sg_hot(b) ? P.w : P.c, 1.0);
			}
			if (lv == 1 && o.x < tip + 6.0) {
				return vec4(P.o, 1.0); // a ponta que desce, mais firme
			}
		}
		if (r > R + 12.0) {
			return vec4(0.0);
		}
		vec2 q = abs(art_off(h.cw, h.o));
		if ((q.x == 0.0 || q.y == 0.0) && q.x + q.y >= 2.0 && q.x + q.y <= 6.0) {
			return vec4(sg_hot(b) ? P.w : P.c, 1.0);
		}
		return sg_warn(h, P, b, false);
	}
	if (b.aft >= 0.0) {
		float q = b.aft / 0.45;
		if (r > R + 20.0) {
			return vec4(0.0);
		}
		vec4 sm = sg_put(h, gb_snap(h.o - vec2(0.0, 12.0 + b.aft * 44.0)), BR_E, S_DUST2, SR_SMOKE, 0);
		if (sm.a > 0.0) {
			return sm;
		}
		vec4 sp = sg_around(h, h.o, 5.0, h.seed, R * (0.5 + 0.5 * q), R * (0.4 + 0.4 * q), q < 0.5 ? SS_SPARK : SS_SPARK_S, SR_VOLT, 0, 0);
		if (sp.a > 0.0) {
			return sp;
		}
		vec4 cr = sg_put(h, gb_snap(h.o), BR_E, SS_CRATER_2, SR_SCORCH, 0);
		return cr.a > 0.0 && bayer4(h.cell) > q - 0.35 ? cr : vec4(0.0);
	}
	// o raio
	if (o.x >= 0.0 && o.x < SG_SKY - 6.0 && abs(o.y) < 26.0) {
		float w = b.f < 1.0 ? 2.4 : (b.f < 3.0 ? 1.4 : 0.6);
		float sdv = h.seed + floor(b.f / 2.0) * 3.1;
		int lv = sg_bolt(o, 8.0, 5.0, sdv, w, 0.0);
		if (lv == 0 && o.x > 28.0 && o.x < 62.0) {
			float side = fract(sdv * 0.37) < 0.5 ? -1.0 : 1.0;
			lv = sg_bolt(vec2(o.x, o.y + side * (62.0 - o.x) * 0.45), 6.0, 2.5, sdv + 7.0, 0.4, 0.0); // o ramo
		}
		if (lv == 0 && storm) {
			lv = sg_bolt(vec2(o.x, o.y - 12.0 + o.x * 0.06), 7.0, 4.0, sdv + 13.0, 0.8, 0.0); // raio duplo
		}
		if (lv > 0) {
			return sg_volt(lv, b.f < 1.0);
		}
	}
	if (r > R + 30.0) {
		return vec4(0.0);
	}
	vec4 pw = br_pow(h, h.o, 2.0, b.sq, R_VOLT);
	if (pw.a > 0.0) {
		return pw;
	}
	vec4 rim = e4_rim(P, b.sd, h.cell, 1.0);
	if (rim.a > 0.0 || b.sd >= 0.0) {
		return rim;
	}
	// arcos no chão, do centro à borda
	float sec = TAU / 6.0;
	float wa = ang(rel);
	float kk = floor((wa - h.seed) / sec + 0.5);
	float da = atan(sin(wa - h.seed - kk * sec), cos(wa - h.seed - kk * sec));
	vec2 po = vec2(floor(r / PX), floor(da * r / PX + 0.5));
	if (r > 14.0 && r < R - 4.0 && abs(po.y) < 6.0) {
		int lv = sg_bolt(po, 5.0, 2.5, h.seed + kk + b.f, 0.5, 0.0);
		if (lv >= 2) {
			return vec4(lv == 3 ? vec3(1.0) : SG_YEL, 1.0);
		}
	}
	return vec4(0.0);
}

// A cauda de aço do Pikachu no ângulo `at` do cone: a haste fina que sai do corpo e a cauda em raio na ponta.
vec4 sg_tail_at(Hz h, float at, int mode) {
	vec2 dT = h.ax * cos(at) + h.ay * sin(at);
	int ix = e4_spr(h, h.o + dT * (h.reach - 54.0), dT, SS_TAIL);
	if (ix > 0) {
		return sg_ink(h, ix, SR_STEEL, mode);
	}
	return e4_limb(h, h.o, dT, 16.0, h.reach - 96.0, 1.0, SG_RAMP[SR_STEEL * 4], SG_RAMP[SR_STEEL * 4 + 1], SG_RAMP[SR_STEEL * 4 + 2], SG_RAMP[SR_STEEL * 4 + 3], mode, 0.0, vec3(1.0));
}

// Cauda de Ferro (cone largo que empurra): no aviso, a CAUDA de aço erguida na borda de onde parte a varrida, com o
// brilho correndo por ela, a faísca na ponta e as divisas no arco; no golpe a cauda cruza o cone em 3 quadros com o
// rastro em meia-lua prateado e a estrela de impacto no fim; depois, o risco no chão e faíscas de metal.
vec4 sg_tail(Hz h, EPal P, BC b) {
	float half_a = h.rad;
	bool locked = sg_locked(h);
	if (b.warn) {
		vec4 t = sg_tail_at(h, -half_a, (locked || sg_hot(b)) && mod(b.fr, 2.0) < 1.0 ? 2 : 0);
		if (t.a > 0.0) {
			float gl = fract(b.tq * 1.6) * h.reach;
			return abs(b.r - gl) < 5.0 && t.rgb != SG_RAMP[SR_STEEL * 4] ? vec4(1.0) : t;
		}
		if (mod(b.fr, 4.0) < 2.0) {
			vec4 sp = sg_put(h, gb_snap(br_w(h, br_rot(vec2(h.reach - 10.0, 0.0), -half_a)) - vec2(0.0, 8.0)), BR_E, SS_SPARK, SR_STEEL, 0);
			if (sp.a > 0.0) {
				return sp;
			}
		}
		vec4 acc = sg_warn(h, P, b, locked);
		if (acc.a > 0.0 || b.sd >= 0.0) {
			return acc;
		}
		vec2 po = vec2(floor(b.a * h.reach * 0.7 / PX), floor((b.r - h.reach * 0.7) / PX));
		if (abs(po.y) <= 3.0 && br_chev(vec2(mod(po.x - b.fr * 2.0, 16.0), po.y), 9.0, 3.0)) {
			return vec4(locked ? P.w : P.c, 1.0);
		}
		return acc;
	}
	float k = b.live ? min(1.0, (b.f + 0.6) / 2.6) : 1.0;
	float at = half_a * (-1.0 + 2.0 * k);
	if (b.live || b.aft < 0.17) {
		vec4 t = sg_tail_at(h, at, b.live ? (b.f < 1.0 ? 2 : 0) : 1);
		if (t.a > 0.0) {
			return t;
		}
	}
	float fade = b.live ? 1.0 : clamp(1.0 - b.aft / 0.3, 0.0, 1.0);
	if (b.r < h.reach + 4.0 && b.r > 24.0) {
		vec4 sw = br_swoosh(h, b.a, b.r, max(-half_a, at - 1.7), at, h.reach, h.reach * 0.45, SG_RAMP[SR_STEEL * 4 + 2], fade);
		if (sw.a > 0.0) {
			return sw;
		}
		if (abs(b.r - h.reach + 8.0) < PX && b.a > -half_a && b.a < at && fract(b.a * b.r / 14.0) < 0.6 && fade > 0.0) {
			return vec4(P.o, 0.9);
		}
	}
	vec4 pw = br_pow(h, br_w(h, br_rot(vec2(h.reach - 10.0, 0.0), at)), 1.0, b.sq - 2.0 / E4_FPS, R_STEEL);
	if (pw.a > 0.0) {
		return pw;
	}
	// faíscas de metal ao longo do arco
	for (int i = 0; i < 3; i++) {
		float age = b.sq - 0.08 * float(i);
		if (age >= 0.0 && age < 0.45) {
			vec2 c = br_w(h, br_rot(vec2(h.reach * (0.82 + 0.3 * age), 0.0), half_a * (float(i) - 1.0) * 0.7));
			vec4 sp = sg_put(h, gb_snap(c - vec2(0.0, age * 30.0)), BR_E, age < 0.22 ? SS_SPARK : SS_SPARK_S, SR_STEEL, 0);
			if (sp.a > 0.0) {
				return sp;
			}
		}
	}
	return sg_base(h, P, b, false);
}

// --- Raichu ---

// Raio (linha que mira e trava): no aviso, faíscas juntam na bochecha, o raio-guia fino corre a faixa em trechos e os
// colchetes fecham; no golpe o RAIO grosso em zigue-zague enche a faixa em 2 quadros (troca de forma a cada quadro), com
// um segundo raio fino cruzando, raiozinhos que saltam de lado e a estrela na ponta; depois fica o fio pontilhado.
vec4 sg_beam(Hz h, EPal P, BC b) {
	vec2 lp = h.lp;
	vec2 o = vec2(floor(lp.x / PX + 0.5), floor(lp.y / PX + 0.5));
	float hw = h.rad * 0.5;
	float amp = max(2.0, hw / PX - 4.0);
	bool locked = sg_locked(h);
	if (b.warn) {
		vec2 mouth = br_w(h, vec2(14.0, 0.0));
		if (b.r < 60.0) {
			vec4 sp = sg_put(h, gb_snap(mouth), BR_E, SS_SPARK, SR_VOLT, 0);
			if (sp.a > 0.0 && ((locked || sg_hot(b)) || mod(b.fr, 3.0) < 2.0)) {
				return sp;
			}
			float q = fract(b.tq * 2.2);
			vec4 z = sg_around(h, mouth, 4.0, b.fr * 0.5, 34.0 - 20.0 * q, 34.0 - 20.0 * q, SS_ZAP, SR_VOLT, (locked || sg_hot(b)) && mod(b.fr, 2.0) < 1.0 ? 2 : 0, -1);
			if (z.a > 0.0) {
				return z;
			}
		}
		if (lp.x > 30.0 && lp.x < h.len - 4.0 && abs(o.y) <= amp + 2.0 && mod(o.x - b.fr * 7.0, 54.0) < 30.0) {
			int lv = sg_bolt(o, 9.0, amp, h.seed, 0.4, 0.0);
			if (lv >= 2) {
				return vec4(locked || sg_hot(b) ? P.w : P.c, 1.0);
			}
		}
		if (h.lock_t > 0.0 && warn_brackets(lp, hw, h.len, b.tq, h.tele, h.lock_t)) {
			return vec4(P.d, 1.0);
		}
		return sg_warn(h, P, b, locked);
	}
	float hx = h.len * (b.live ? min(1.0, (b.f + 1.0) / 2.0) : 1.0);
	if (b.live) {
		vec4 pw = br_pow(h, br_w(h, vec2(hx - 6.0, 0.0)), 1.0, mod(b.sq, 0.25), R_VOLT);
		if (pw.a > 0.0) {
			return pw;
		}
		for (int i = 0; i < 3; i++) {
			float fi = float(i);
			float sd = mod(fi + b.fr, 2.0) < 1.0 ? -1.0 : 1.0;
			float x = hx * (0.2 + 0.28 * fi) + mod(b.fr, 3.0) * 14.0;
			vec4 z = sg_put(h, gb_snap(br_w(h, vec2(x, sd * (hw + 10.0)))), normalize(h.ay * sd + h.ax * 0.6), SS_ZAP, SR_VOLT, 0);
			if (z.a > 0.0) {
				return z;
			}
		}
	}
	if (lp.x > 4.0 && lp.x < hx && abs(o.y) <= amp + 4.0) {
		if (b.live) {
			float sdv = h.seed + b.f * 2.3;
			int lv = sg_bolt(o, 9.0, amp, sdv, b.f < 1.0 ? 2.4 : 1.6, 0.0);
			if (lv == 0) {
				lv = min(sg_bolt(o + vec2(4.0, 0.0), 7.0, amp, sdv + 5.0, 0.5, 0.0), 2);
			}
			if (lv > 0) {
				return sg_volt(lv, b.f < 1.0);
			}
		} else if (bayer4(h.cell) > b.aft / 0.4) {
			int lv = sg_bolt(o, 9.0, amp, h.seed + 9.0, 0.4, 0.0);
			if (lv >= 2) {
				return vec4(lv == 3 ? vec3(1.0) : P.c, 1.0);
			}
		}
	}
	return sg_base(h, P, b, false);
}

// Descarga (anel com abertura que corre para fora): no aviso, raiozinhos chegam ao corpo, raios-guia finos correm do
// corpo ao alcance (pontilhado) e as divisas marcam a saída; no golpe é o ANEL DE ARCOS: uma corrente de raios fechada
// em volta, grossa, com outra fina cruzando e faíscas nos nós; depois, faíscas no alcance. `storm` (Tempestade): raios
// curtos caem do alto sobre o anel.
vec4 sg_discharge(Hz h, EPal P, BC b, bool storm) {
	float R = h.len;
	float half_t = h.thick * 0.5;
	bool in_gap = abs(b.a) < h.extra + 0.04;
	if (b.aft < 0.0 && br_exit(h, 30.0, h.reach + half_t, b.fr)) {
		return vec4(b.warn ? P.c : P.w, 1.0);
	}
	if (b.warn) {
		if (b.r < 76.0) {
			float q = fract(b.tq * 2.0);
			vec4 z = sg_around(h, h.o - vec2(0.0, 14.0), 5.0, b.fr * 0.3, 60.0 - 36.0 * q, (60.0 - 36.0 * q) * 0.75, SS_ZAP, SR_VOLT, sg_hot(b) ? 2 : 0, -1);
			if (z.a > 0.0) {
				return z;
			}
		}
		vec4 acc = sg_warn(h, P, b, false);
		if (acc.a > 0.0 || in_gap) {
			return acc;
		}
		if (abs(b.r - h.reach) < 1.0 && fract((h.cell.x + h.cell.y) / 6.0) < 0.5) {
			return vec4(P.c, 1.0);
		}
		float front = h.reach * b.u;
		if (b.r < front && b.r > front - 80.0 && b.r > R + half_t + 2.0) {
			float sec = TAU / 10.0;
			float kk = floor((b.a - 0.31) / sec + 0.5);
			float ak = 0.31 + kk * sec;
			if (abs(atan(sin(ak), cos(ak))) > h.extra + 0.14) {
				vec2 po = vec2(floor(b.r / PX), floor((b.a - ak) * b.r / PX + 0.5));
				if (abs(po.y) < 6.0 && sg_bolt(po, 6.0, 2.5, kk + floor(b.fr / 2.0), 0.4, 0.0) >= 2) {
					return vec4(sg_hot(b) ? P.w : P.c, 1.0);
				}
			}
		}
		return acc;
	}
	if (b.aft >= 0.0) {
		if (abs(b.r - h.reach) > 24.0) {
			return vec4(0.0);
		}
		vec4 sp = sg_around(h, h.o, 16.0, h.seed, h.reach, h.reach, b.aft < 0.2 ? SS_SPARK : SS_SPARK_S, SR_VOLT, 0, 0);
		return in_gap ? vec4(0.0) : sp;
	}
	float dr = b.r - R;
	if (abs(dr) > half_t + (storm ? 56.0 : 16.0)) {
		return vec4(0.0);
	}
	float sdv = h.seed + floor(b.fr / 2.0) * 1.3;
	if (storm) {
		// raios curtos que caem do alto sobre seis pontos do anel
		float sec = TAU / 6.0;
		float kk = floor((b.a - sdv) / sec + 0.5);
		float ak = sdv + kk * sec;
		if (abs(atan(sin(ak), cos(ak))) > h.extra + 0.2) {
			vec2 q = (h.cw - br_w(h, R * vec2(cos(ak), sin(ak)))) / PX;
			if (q.y <= 0.0 && q.y > -26.0 && abs(q.x) < 6.0) {
				int lv = sg_bolt(vec2(floor(-q.y), floor(q.x + 0.5)), 5.0, 2.0, sdv + kk, 0.7, 0.0);
				if (lv > 0) {
					return sg_volt(lv, false);
				}
			}
		}
	}
	vec4 rim = e4_rim(P, b.sd, h.cell, 1.0);
	if (rim.a > 0.0 || b.sd >= 0.0) {
		return rim;
	}
	if (mod(b.fr, 2.0) < 1.0) {
		vec4 sp = sg_around(h, h.o, 10.0, sdv, R, R, SS_SPARK, SR_VOLT, 0, 0);
		if (sp.a > 0.0) {
			return sp;
		}
	}
	// a corrente de arcos: nós em número par, para o raio fechar a volta
	float seg = 9.0;
	float n = max(4.0, 2.0 * floor(TAU * R / (seg * PX) * 0.5));
	vec2 po = vec2(b.a / TAU * n * seg, floor(dr / PX + 0.5));
	float amp = max(2.0, half_t / PX - 3.0);
	int lv = sg_bolt(po, seg, amp, sdv, 1.2, n);
	if (lv == 0) {
		lv = min(sg_bolt(po + vec2(seg * 0.5, 0.0), seg, amp, sdv + 4.0, 0.4, n), 2);
	}
	return sg_volt(lv, b.f < 1.0);
}

// Investida Trovão (pista da investida): no aviso, raiozinhos chegam ao corpo, que ganha o ARO de eletricidade, e o
// aro-fantasma corre a pista; na corrida o corpo vai envolto no aro (que troca de forma) com raiozinhos saltando, e o
// rastro leva dois raios nas bordas, o risco queimado no meio e faíscas; depois some em pontilhado.
vec4 sg_tackle(Hz h, EPal P, BC b) {
	vec2 lp = h.lp;
	vec2 o = vec2(floor(lp.x / PX + 0.5), floor(lp.y / PX + 0.5));
	float hw = h.rad * 0.5;
	vec2 up = vec2(0.0, hw * 0.9);
	float ar = hw + 8.0;
	if (b.warn) {
		vec2 body = h.o - up;
		if (length(h.cw - body) < ar + 44.0) {
			float q = fract(b.tq * 2.0);
			float zr = ar + 34.0 - 26.0 * q;
			vec4 z = sg_around(h, body, 6.0, b.fr * 0.3, zr, zr, SS_ZAP, SR_VOLT, sg_hot(b) ? 2 : 0, -1);
			if (z.a > 0.0) {
				return z;
			}
			if (b.u > 0.3) {
				vec4 au = sg_aura(h, P, body, ar, b.fr, h.seed, b.u < 0.6, sg_hot(b));
				if (au.a > 0.0) {
					return au;
				}
			}
		}
		float run = floor(fract(b.tq * 1.25) * 8.0) / 8.0;
		vec4 g = sg_aura(h, P, br_w(h, vec2(50.0 + (h.len - 50.0) * run, 0.0)) - up, ar, b.fr, h.seed + 3.0, true, sg_hot(b));
		if (g.a > 0.0) {
			return g;
		}
		if (sg_lane_chev(h, o, b.fr)) {
			return vec4(sg_hot(b) ? P.w : P.c, 1.0);
		}
		return sg_warn(h, P, b, false);
	}
	float front = gb_front(h);
	float fade = b.aft < 0.0 ? 1.0 : clamp(1.0 - b.aft / 0.45, 0.0, 1.0);
	float d = front - lp.x;
	if (b.live) {
		vec4 au = sg_aura(h, P, br_w(h, vec2(front, 0.0)) - up, ar, b.fr, h.seed, false, false);
		if (au.a > 0.0) {
			return au;
		}
	}
	if (lp.x > 0.0 && d > 0.0) {
		// faíscas que ficam para trás, de um lado e do outro
		float kk = floor(lp.x / 30.0);
		float cx = (kk + 0.5) * 30.0;
		float age = (front - cx) / max(h.len, 1.0) * h.act + max(b.aft, 0.0);
		if (front > cx && age < 0.5) {
			float sd = mod(kk, 2.0) < 1.0 ? -1.0 : 1.0;
			vec4 s = sg_put(h, gb_snap(br_w(h, vec2(cx, sd * (hw + 8.0))) - vec2(0.0, age * 24.0)), BR_E, age < 0.25 ? SS_SPARK : SS_SPARK_S, SR_VOLT, 0);
			if (s.a > 0.0) {
				return s;
			}
		}
		float ay = abs(o.y);
		float wy = floor(hw / PX);
		if (bayer4(h.cell) < fade * clamp(1.4 - d / 220.0, 0.25, 1.0)) {
			if (ay <= wy + 1.0 && ay >= wy - 7.0) {
				int lv = sg_bolt(vec2(o.x, ay - (wy - 3.0)), 6.0, 2.2, h.seed + (o.y < 0.0 ? 3.0 : 0.0) + floor(b.fr / 2.0), 0.5, 0.0);
				if (lv > 0) {
					return sg_volt(lv, false);
				}
			}
			if (ay <= 1.0 && d > 10.0 && mod(o.x, 7.0) < 4.0) {
				return vec4(ay < 1.0 ? SG_RAMP[SR_SCORCH * 4 + 1] : P.o, 0.95);
			}
		}
	}
	return sg_base(h, P, b, false);
}

// Descarga: o pixel fica vazio? Teste só com o raio, antes do ângulo e da distância à forma (o quad do anel cobre quase a
// tela; a mesma ideia do br_quake_idle do Bruno). Desenha só na saída, em volta do corpo e na faixa dos raios-guia
// (aviso), na faixa do anel (golpe) e no alcance final (eco).
bool sg_ring_idle(Hz h, float r) {
	if (r > max(h.len, h.reach) + h.thick * 0.5 + 60.0) {
		return true;
	}
	if (h.lp.x > 0.0 && abs(h.lp.y) < 10.0) {
		return false;
	}
	if (h.tm < h.tele) {
		float front = h.reach * clamp(e4_q(h.tm) / max(h.tele, 0.01), 0.0, 1.0);
		return r > 80.0 && abs(r - h.reach) > 2.0 && (r > front + 2.0 || r < front - 82.0);
	}
	if (h.tm >= h.tele + h.act) {
		return abs(r - h.reach) > 26.0;
	}
	return abs(r - h.len) > h.thick * 0.5 + 60.0;
}

vec4 gym_surge(Hz h, int n) {
	float r = length(h.lp);
	if (h.kind == K_RING && sg_ring_idle(h, r)) {
		return vec4(0.0);
	}
	EPal P = sg_pal(n == SG_ROLL || n == SG_FUSE || n == SG_BOOM ? 1 : 0);
	BC b = e4_bc(h, r);
	if (n == SG_ROLL) {
		return sg_roll(h, P, b);
	}
	if (n == SG_BALL) {
		return sg_ball(h, P, b);
	}
	if (n == SG_FUSE) {
		return sg_fuse(h, P, b);
	}
	if (n == SG_BOOM) {
		return sg_boom(h, P, b);
	}
	if (n == SG_QUICK) {
		return sg_quick(h, P, b);
	}
	if (n == SG_THUNDER || n == SG_STORM) {
		return sg_thunder(h, P, b, n == SG_STORM);
	}
	if (n == SG_TAIL) {
		return sg_tail(h, P, b);
	}
	if (n == SG_BEAM) {
		return sg_beam(h, P, b);
	}
	if (n == SG_DISCHARGE || n == SG_STORM_RING) {
		return sg_discharge(h, P, b, n == SG_STORM_RING);
	}
	if (n == SG_TACKLE) {
		return sg_tackle(h, P, b);
	}
	return sk_basic(h);
}
