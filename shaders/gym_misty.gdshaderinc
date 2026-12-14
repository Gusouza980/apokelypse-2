// Skins dos golpes da Misty (plano 2026-12-14-lideres-padrao-elite, fatia M1v), no método que o dono aprovou no Brock.
// Incluído por shaders/gym_hazard_misty.gdshader depois de elite_common, elite_bruno, elite_lorelei e gym_brock: servem
// aqui sem cópia a leitura do atlas e as peças do Bruno (sombra, rastro em meia-lua, linhas de velocidade, divisas), as
// do Brock (gb_snap, gb_front, as células de gota e respingo) e as da Lorelei (seta da varrida, rumo pontilhado).
// A ordem GM_* é a de GymMon.E4_SKINS[GymMon.MISTY] (n = skin − SK_E4_0 − 5 × E4_PER_STAGE).
//
// Cada golpe é um DESENHO reconhecível em três tempos (aviso com o que vem, golpe, eco), na grade de arte (PX = 2), a 12
// quadros por segundo, sem área cheia:
//   Psyduck  — Jato de Água: o orbe d'água enche no bico e o jato sai com a cabeça arredondada, espuma nas bordas e
//              respingo no fim; Dor de Cabeça: raios de dor apontados para a cabeça, espirais girando e ondas que fecham;
//              no golpe as ondas estouram para fora; Bolhas: bolhas grandes com brilho, à deriva, que estouram em gotas.
//   Starmie  — Giro Rápido: a estrela ninja corre pela pista; na corrida, meias-luas giram em volta do corpo e fica um
//              rastro de estrelas; Estrelas: estrelas amarelas de 5 pontas girando, com brilhos atrás; Recuperação: a
//              joia vermelha do núcleo acende, raios crescem e cruzes verdes sobem.
//   Gyarados — Surfar: a muralha d'água (uma fileira de ondas que enrolam sobre a crista de espuma) com o vão marcado
//              por divisas douradas; Bote da Cachoeira: a cachoeira desce sobre a sombra e o corpo cai com a coroa de
//              respingo, borrifo e gotas;
//              Hidrobomba: o jato grosso que varre, com espuma, faixas em V e a seta do lado da varrida; Maremoto: a
//              muralha maior (duas cristas) e o bote num redemoinho.
// O chão do ginásio de Cerulean é claro e azulado: todo desenho tem contorno azul-marinho, e o aviso usa o azul vivo
// alternado com branco (lê sobre o piso e sobre as raias).
// O atlas (assets/vfx/gym_misty_motifs.png, tools/make_gym_misty_motifs.py) repete as células do Brock e acrescenta as MS_*.

const int GM_GUN = 0;
const int GM_ACHE = 1;
const int GM_BUBBLE = 2;
const int GM_SPIN = 3;
const int GM_SWIFT = 4;
const int GM_CORE = 5;
const int GM_SURF = 6;
const int GM_LEAP = 7;
const int GM_PUMP = 8;
const int GM_TIDE_SURF = 9;
const int GM_TIDE_LEAP = 10;

const int MS_STAR_A = 44;
const int MS_STAR_B = 45;
const int MS_SHURI_A = 46;
const int MS_SHURI_B = 47;
const int MS_SPARK = 48;
const int MS_SPARK_S = 49;
const int MS_ORB = 50;
const int MS_ORB_L = 51;
const int MS_SWIRL = 52;
const int MS_ZIG = 53;
const int MS_GEM = 54;
const int MS_CROSS = 55;
const int MS_CROWN0 = 56;
const int MS_CROWN1 = 57;
const int MS_BUB = 58;
const int MS_BUB_S = 59;
const int MS_JET = 60;
const int MS_JET_L = 61;
const int MS_WAVE0 = 62;
const int MS_WAVE1 = 63;
const int MS_ARROW = 64;

// Rampas (contorno, sombra, meio, luz) dos índices 1..4 do atlas.
const int GR_WATER = 0;
const int GR_FOAM = 1;
const int GR_STAR = 2;
const int GR_PSY = 3;
const int GR_CORE = 4;
const int GR_STARMIE = 5;
const int GR_HEAL = 6;
const vec3 GM_RAMP[28] = vec3[28](
	vec3(0.03, 0.08, 0.24), vec3(0.08, 0.28, 0.66), vec3(0.20, 0.52, 0.92), vec3(0.60, 0.84, 1.0), // água
	vec3(0.05, 0.14, 0.36), vec3(0.48, 0.72, 0.94), vec3(0.80, 0.92, 1.0), vec3(1.0, 1.0, 1.0), // espuma
	vec3(0.30, 0.16, 0.02), vec3(0.86, 0.56, 0.08), vec3(1.0, 0.82, 0.20), vec3(1.0, 0.96, 0.62), // estrela
	vec3(0.24, 0.05, 0.30), vec3(0.70, 0.22, 0.72), vec3(0.96, 0.46, 0.86), vec3(1.0, 0.80, 0.96), // psíquico
	vec3(0.30, 0.02, 0.06), vec3(0.72, 0.06, 0.14), vec3(1.0, 0.20, 0.24), vec3(1.0, 0.62, 0.56), // núcleo
	vec3(0.14, 0.08, 0.26), vec3(0.36, 0.26, 0.60), vec3(0.56, 0.44, 0.82), vec3(0.76, 0.68, 0.96), // corpo do Starmie
	vec3(0.03, 0.24, 0.14), vec3(0.16, 0.66, 0.38), vec3(0.44, 0.92, 0.58), vec3(0.82, 1.0, 0.86)); // cura

const vec3 GM_NAVY = vec3(0.03, 0.08, 0.24);
const vec3 GM_GEM = vec3(1.0, 0.20, 0.24); // acento A: a joia
const vec3 GM_GOLD = vec3(1.0, 0.86, 0.25); // acento B: o aro da joia; também as divisas do vão seguro
// Onde fica a cabeça do Psyduck e a joia do Starmie: nos círculos presos ao corpo (Dor de Cabeça, Recuperação) o GymMon
// manda a altura em px no `reach` (aqui `h.len`), já na escala do sprite; na pista do Giro Rápido, a meia-largura é o
// raio do corpo, e a joia fica a GM_GEM_K raios do chão.
const float GM_GEM_K = 0.9;

// Paleta do aviso por tipo do golpe: 0 água, 1 normal (estrelas), 2 psíquico.
EPal gm_pal(int ty) {
	EPal P;
	P.o = GM_NAVY;
	P.d = vec3(0.06, 0.22, 0.56);
	P.m = vec3(0.86, 0.96, 1.0);
	P.c = vec3(0.08, 0.34, 0.96);
	P.w = vec3(1.0);
	P.a1 = GM_GOLD;
	P.a2 = vec3(0.60, 0.84, 1.0);
	if (ty == 1) {
		P.o = vec3(0.30, 0.16, 0.02);
		P.d = vec3(0.60, 0.38, 0.04);
		P.m = vec3(1.0, 0.95, 0.70);
		P.c = vec3(1.0, 0.78, 0.10);
		P.w = vec3(1.0, 1.0, 0.9);
	} else if (ty == 2) {
		P.o = vec3(0.24, 0.05, 0.30);
		P.d = vec3(0.52, 0.14, 0.56);
		P.m = vec3(1.0, 0.80, 0.96);
		P.c = vec3(0.96, 0.30, 0.82);
		P.w = vec3(1.0, 0.94, 1.0);
	}
	return P;
}

// Cor do índice `ix` na rampa `rp`. Modo 0 cheio; 1 fantasma (o aviso: contorno inteiro e miolo em xadrez, com o chão
// aparecendo); 2 clarão.
vec4 gm_ink(Hz h, int ix, int rp, int mode) {
	if (ix == 0) {
		return vec4(0.0);
	}
	if (ix == 1) {
		return vec4(GM_RAMP[rp * 4], 1.0);
	}
	if (mode == 1) {
		return bayer2(h.cell) < 0.5 ? vec4(GM_RAMP[rp * 4 + 2], 1.0) : vec4(0.0);
	}
	if (mode == 2) {
		return vec4(ix == 2 ? GM_RAMP[rp * 4 + 3] : vec3(1.0), 1.0);
	}
	if (ix <= 4) {
		return vec4(GM_RAMP[rp * 4 + ix - 1], 1.0);
	}
	return vec4(ix == 5 ? vec3(1.0) : (ix == 6 ? GM_GEM : GM_GOLD), 1.0);
}

// Motivo `id` (célula exata do atlas) em `c`, apontado para `dir`.
vec4 gm_put(Hz h, vec2 c, vec2 dir, int id, int rp, int mode) {
	return gm_ink(h, e4_spr_raw(h, c, dir, id, false), rp, mode);
}

// O motivo mais perto do pixel entre `n` iguais numa elipse (rx, ry) em volta de `c`, a partir do ângulo `a0`; `out_`:
// apontado para fora (gotas que voam) em vez de em pé.
vec4 gm_around(Hz h, vec2 c, float n, float a0, float rx, float ry, int id, int rp, int mode, bool out_) {
	vec2 d = h.cw - c;
	float sec = TAU / n;
	float an = a0 + floor((ang(vec2(d.x, d.y * rx / max(ry, 1.0))) - a0) / sec + 0.5) * sec;
	vec2 dir = vec2(cos(an), sin(an));
	return gm_put(h, gb_snap(c + dir * vec2(rx, ry)), out_ ? dir : BR_E, id, rp, mode);
}

// Borda do aviso em marola: um traço em cada 4 sai 1 pixel de arte.
float gm_jag(float m) {
	return mod(floor(m / (3.0 * PX)), 4.0) < 1.0 ? PX : 0.0;
}

vec4 gm_warn(Hz h, EPal P, BC b, bool locked) {
	return e4_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, locked, b.sd > -PX && b.sd < PX * 2.0 ? gm_jag(b.m) : 0.0);
}

// Contorno da área que fere: no aviso o de marola com a frente do tempo; no golpe o tracejado; no eco, nada.
vec4 gm_base(Hz h, EPal P, BC b, bool locked) {
	if (b.warn) {
		return gm_warn(h, P, b, locked);
	}
	if (!b.live) {
		return vec4(0.0);
	}
	return e4_rim(P, b.sd, h.cell, 1.0);
}

bool gm_locked(Hz h) {
	return h.lock_t > 0.0 && h.tm >= h.tele - h.lock_t;
}

// Estrela de impacto em `c` (células do Bruno; `big` = a variante × 2), `sq` s depois da batida, na rampa `rp`.
vec4 gm_pow(Hz h, vec2 c, bool big, float sq, int rp) {
	float f = floor(sq * E4_FPS + 0.001);
	if (sq < 0.0 || f > 4.0) {
		return vec4(0.0);
	}
	return gm_put(h, c, BR_E, (f < 3.0 ? S_POW_A : S_POW_B) + (big ? 1 : 0), rp, f < 1.0 ? 2 : 0);
}

// Borrifo: `n` nuvens (as de poeira do Bruno, na rampa da espuma) em volta de `c`, que abrem de r0 a r1 e sobem em
// `life` s (idade `age`).
vec4 gm_mist(Hz h, vec2 c, float n, float a0, float r0, float r1, float age, float life) {
	if (age < 0.0 || age >= life) {
		return vec4(0.0);
	}
	float q = age / life;
	float rr = mix(r0, r1, 1.0 - (1.0 - q) * (1.0 - q));
	return gm_around(h, c - vec2(0.0, floor(q * 5.0) * PX), n, a0, rr, rr * 0.8, q < 0.3 ? S_DUST0 : (q < 0.62 ? S_DUST1 : S_DUST2), GR_FOAM, 0, false);
}

// Corpo de um jato d'água ao longo de +x até `hx` px, de meia-largura `hw` px (afina na boca): borda de espuma em gomos
// que correm, faixas em V e o fio claro do eixo. `o` = pixel de arte no referencial da linha; `fade` 1 → 0 some em
// pontilhado. Nada de massa: o miolo é ralo.
vec4 gm_stream(Hz h, vec2 o, float hx, float hw, float fr, float fade) {
	float x = o.x * PX;
	if (x < 0.0 || x > hx) {
		return vec4(0.0);
	}
	float ay = abs(o.y);
	float lobe = abs(mod(o.x - fr * 3.0, 8.0) - 4.0); // 0 no vale … 4 no gomo
	float wy = floor(min(hw, 4.0 + x * 0.45) / PX) - (lobe < 1.5 ? 2.0 : (lobe < 3.0 ? 1.0 : 0.0));
	if (ay > wy || bayer4(h.cell) >= fade) {
		return vec4(0.0);
	}
	if (ay == wy) {
		return vec4(GM_NAVY, 1.0);
	}
	if (ay >= wy - 2.0) {
		return vec4(ay == wy - 1.0 ? vec3(1.0) : GM_RAMP[GR_FOAM * 4 + 1], 1.0);
	}
	if (ay <= 1.0 && mod(o.x - fr * 5.0, 9.0) < 6.0) {
		return vec4(1.0);
	}
	float v = mod(o.x + ay - fr * 4.0, 10.0);
	if (v < 2.0) {
		return vec4(GM_RAMP[GR_WATER * 4 + 3], 1.0);
	}
	if (v < 5.0 && bayer2(h.cell) < 0.5) {
		return vec4(GM_RAMP[GR_WATER * 4 + 2], 1.0);
	}
	return vec4(0.0);
}

// --- Psyduck ---

// Jato de Água (linha que mira e trava): no aviso, o ORBE d'água enche no bico com bolhinhas chegando, a cabeça do jato
// corre em fantasma pela faixa e os colchetes fecham; no golpe o jato sai em dois quadros, com a cabeça na frente, e
// respinga no fim; depois a água some em pontilhado e fica o respingo.
vec4 gm_gun(Hz h, EPal P, BC b) {
	vec2 lp = h.lp;
	vec2 o = vec2(floor(lp.x / PX + 0.5), floor(lp.y / PX + 0.5));
	float hw = h.rad * 0.5;
	bool locked = gm_locked(h);
	vec2 mouth = br_w(h, vec2(16.0, 0.0));
	if (b.warn) {
		if (b.r < 60.0) {
			vec4 ob = gm_put(h, gb_snap(mouth), BR_E, MS_ORB, GR_WATER, (locked || b.u > 0.78) && mod(b.fr, 2.0) < 1.0 ? 2 : 0);
			if (ob.a > 0.0) {
				return ob;
			}
			float q = fract(b.tq * 2.2);
			vec4 bb = gm_around(h, mouth, 3.0, b.fr * 0.5, 30.0 - 14.0 * q, 30.0 - 14.0 * q, MS_BUB_S, GR_WATER, 0, false);
			if (bb.a > 0.0) {
				return bb;
			}
		}
		float run = floor(fract(b.tq * 1.4) * 8.0) / 8.0;
		vec4 g = gm_put(h, br_w(h, vec2(60.0 + (h.len - 80.0) * run, 0.0)), h.ax, MS_JET, GR_WATER, 1);
		if (g.a > 0.0) {
			return g;
		}
		if (h.lock_t > 0.0 && warn_brackets(lp, hw, h.len, b.tq, h.tele, h.lock_t)) {
			return vec4(P.d, 1.0);
		}
		return gm_warn(h, P, b, locked);
	}
	float hx = h.len * (b.live ? min(1.0, (b.f + 1.0) / 2.0) : 1.0);
	float fade = b.live ? 1.0 : clamp(1.0 - b.aft / 0.4, 0.0, 1.0);
	if (b.f >= 1.0) {
		vec4 sp = gm_mist(h, br_w(h, vec2(h.len + 6.0, 0.0)), 3.0, h.seed, 4.0, 18.0, b.sq - 1.0 / E4_FPS, 0.6);
		if (sp.a > 0.0) {
			return sp;
		}
	}
	if (b.live) {
		vec4 hd = gm_put(h, br_w(h, vec2(hx - 14.0, 0.0)), h.ax, MS_JET, GR_FOAM, b.f < 1.0 ? 2 : 0);
		if (hd.a > 0.0) {
			return hd;
		}
		// gotas que saltam de lado
		for (int i = 0; i < 3; i++) {
			float fi = float(i);
			float sd = mod(fi + b.fr, 2.0) < 1.0 ? -1.0 : 1.0;
			float x = hx * (0.25 + 0.25 * fi) + mod(b.fr, 3.0) * 8.0;
			vec4 dp = gm_put(h, gb_snap(br_w(h, vec2(x, sd * (hw + 8.0)))), normalize(h.ay * sd + h.ax * 0.7), GS_DROP, GR_WATER, 0);
			if (dp.a > 0.0) {
				return dp;
			}
		}
	}
	vec4 st = gm_stream(h, o, hx - 14.0, hw - PX, b.fr, fade);
	if (st.a > 0.0) {
		return st;
	}
	return gm_base(h, P, b, false);
}

// Dor de Cabeça (círculo em volta do Psyduck): no aviso, três RAIOS de dor apontam para a cabeça e pulsam, duas espirais
// giram em cima dela e as ondas psíquicas fecham de fora para dentro; no golpe a estrela abre na cabeça e as ondas saem
// em anéis serrilhados até a borda, com espirais soltas; depois as espirais ficam rodando (ele fica tonto: Exposto).
vec4 gm_ache(Hz h, EPal P, BC b) {
	float R = h.rad;
	vec2 head = h.o - vec2(0.0, h.len);
	vec2 hd = h.cw - head;
	float hr = length(hd);
	float wa = ang(h.rel);
	if (b.warn) {
		if (hr < 70.0) {
			bool hot = b.u > 0.72 && mod(b.fr, 2.0) < 1.0;
			float beat = mod(b.fr, 4.0) < 2.0 ? 0.0 : 4.0;
			for (int k = 0; k < 3; k++) {
				float an = -PI * 0.5 + (float(k) - 1.0) * 1.15;
				vec2 dir = vec2(cos(an), sin(an));
				vec4 z = gm_put(h, gb_snap(head + dir * (52.0 - beat - 8.0 * floor(b.u * 3.0) / 3.0)), -dir, MS_ZIG, GR_PSY, hot ? 2 : 0);
				if (z.a > 0.0) {
					return z;
				}
			}
			float sa = TAU * b.fr / 12.0;
			sa += floor((ang(vec2(hd.x, hd.y * 3.0)) - sa) / PI + 0.5) * PI;
			vec4 sw = gm_put(h, gb_snap(head + vec2(cos(sa) * 36.0, sin(sa) * 12.0)), BR_E, MS_SWIRL, GR_PSY, 0);
			if (sw.a > 0.0) {
				return sw;
			}
		}
		vec4 acc = gm_warn(h, P, b, false);
		if (acc.a > 0.0 || b.sd >= 0.0) {
			return acc;
		}
		// ondas que fecham sobre a cabeça
		float ph = fract(b.r / 54.0 + b.tq * 1.6);
		if (ph < PX / 54.0 && b.r > 30.0 && fract(wa * b.r / 16.0) < 0.6) {
			return vec4(b.u > 0.72 && mod(b.fr, 2.0) < 1.0 ? P.w : P.c, 1.0);
		}
		return acc;
	}
	if (b.aft >= 0.0) {
		// tonto: as espirais rodam em cima da cabeça
		float sa = TAU * b.fr / 8.0;
		sa += floor((ang(vec2(hd.x, hd.y * 3.0)) - sa) / PI + 0.5) * PI;
		vec4 sw = gm_put(h, gb_snap(head + vec2(cos(sa) * 36.0, sin(sa) * 12.0)), BR_E, MS_SWIRL, GR_PSY, b.aft > 0.3 ? 1 : 0);
		if (sw.a > 0.0) {
			return sw;
		}
		float rr = R - 6.0 + b.aft * 30.0;
		if (abs(b.r - rr) < PX && fract(wa * b.r / 14.0) < 0.35 && bayer4(h.cell) > b.aft / 0.45) {
			return vec4(P.c, 1.0);
		}
		return vec4(0.0);
	}
	if (hr < 60.0) {
		vec4 pw = gm_pow(h, head - vec2(0.0, 6.0), false, b.sq, GR_PSY);
		if (pw.a > 0.0) {
			return pw;
		}
	}
	vec4 rim = e4_rim(P, b.sd, h.cell, 1.0);
	if (rim.a > 0.0 || b.sd >= 0.0) {
		return rim;
	}
	// três anéis serrilhados que saem
	float front = R * min(1.0, (b.sq + 1.0 / E4_FPS) / max(h.act, 0.05));
	float saw = abs(fract(wa * 9.0 / TAU * 2.0) - 0.5) * 8.0;
	for (int k = 0; k < 3; k++) {
		float rk = front - float(k) * 26.0 - saw;
		if (rk > 16.0 && abs(b.r - rk) < PX) {
			return vec4(k == 0 ? P.w : (k == 1 ? P.m : P.c), 1.0);
		}
		if (rk > 16.0 && b.r - rk >= PX && b.r - rk < PX * 2.0 && k == 0) {
			return vec4(P.o, 1.0);
		}
	}
	vec4 c = e4_cell(h, h.o, vec2(1.0, 0.0), vec2(0.0, 1.0), vec2(0.0), 44.0, 0.45, 5.0, b.tq, 1.0);
	if (c.w >= 0.0 && length(c.xy - h.o) < front) {
		vec4 sw = gm_put(h, gb_snap(c.xy), BR_E, MS_SWIRL, GR_PSY, 0);
		if (sw.a > 0.0) {
			return sw;
		}
	}
	return vec4(0.0);
}

// Bolhas (zonas que andam devagar): no aviso, a bolha cresce do chão em contorno tracejado, com bolhinhas subindo; no
// golpe é a BOLHA grande: aro azul-marinho no raio exato, aro claro por dentro, o brilho em meia-lua e o reflexo, com
// bolhinhas atrás (de onde ela vem); pisca antes de acabar e estoura em gotas.
vec4 gm_bubble(Hz h, EPal P, BC b) {
	float R = h.rad;
	vec2 rel = h.rel;
	float r = b.r;
	float wa = ang(rel);
	vec2 back = -vec2(cos(h.seed), sin(h.seed));
	if (b.warn) {
		for (int k = 0; k < 3; k++) {
			float fk = float(k);
			float q = fract(b.tq * 1.5 + fk * 0.37);
			vec4 s = gm_put(h, gb_snap(h.o + vec2((fk - 1.0) * R * 0.4, R * 0.5 - q * R)), BR_E, k == 1 ? MS_BUB : MS_BUB_S, GR_WATER, 0);
			if (s.a > 0.0) {
				return s;
			}
		}
		float rb = R * (0.35 + 0.65 * floor(b.u * 6.0) / 6.0);
		if (abs(r - rb) < PX * 0.5 && rb < R - PX * 2.0 && fract(wa * r / 10.0 + b.fr * 0.1) < 0.6) {
			return vec4(P.c, 1.0);
		}
		return gm_warn(h, P, b, false);
	}
	if (b.aft >= 0.0) {
		// estoura: aro que abre e oito gotas para fora
		if (b.aft < 0.09 && abs(r - R) < PX) {
			return vec4(1.0);
		}
		vec4 dp = gm_around(h, h.o, 8.0, 0.4, R + 4.0 + b.aft * 60.0, R + 4.0 + b.aft * 60.0, b.aft < 0.25 ? GS_DROP : MS_BUB_S, GR_WATER, 0, true);
		if (dp.a > 0.0) {
			return dp;
		}
		return vec4(0.0);
	}
	if (r > R + PX) {
		// bolhinhas que ficam para trás
		for (int k = 0; k < 2; k++) {
			float fk = float(k);
			float bob = mod(b.fr + fk * 3.0, 6.0) < 3.0 ? 0.0 : PX;
			vec4 s = gm_put(h, gb_snap(h.o + back * (R + 10.0 + 12.0 * fk) + vec2(-back.y, back.x) * (fk == 0.0 ? 8.0 : -10.0) - vec2(0.0, bob)), BR_E, k == 0 ? MS_BUB : MS_BUB_S, GR_WATER, 0);
			if (s.a > 0.0) {
				return s;
			}
		}
		return vec4(0.0);
	}
	bool ending = h.act - b.sq < 0.5 && mod(b.fr, 2.0) < 1.0;
	if (b.sd >= 0.0) {
		return vec4(ending ? vec3(1.0) : GM_NAVY, 1.0);
	}
	bool lit = rel.x + rel.y < 0.0;
	if (b.sd >= -PX) {
		return vec4(lit ? vec3(1.0) : GM_RAMP[GR_WATER * 4 + 2], 1.0);
	}
	if (b.sd >= -PX * 2.0) {
		return !lit && fract(wa * r / 12.0) < 0.7 ? vec4(GM_RAMP[GR_WATER * 4 + 3], 1.0) : vec4(0.0);
	}
	// brilho em meia-lua em cima à esquerda (balança 1 pixel) e o reflexo embaixo à direita
	float wob = mod(floor(b.fr / 4.0), 2.0) * PX;
	float la = abs(atan(sin(wa + PI * 0.75), cos(wa + PI * 0.75)));
	if (r > R * 0.6 - wob && r < R * 0.6 - wob + PX * 2.0 && la < 0.55) {
		return vec4(1.0);
	}
	vec2 g1 = art_off(h.cw, h.o + vec2(-0.2, -0.52) * R);
	if (abs(g1.x) <= 1.0 && abs(g1.y) <= 0.0) {
		return vec4(1.0);
	}
	vec2 g2 = art_off(h.cw, h.o + vec2(0.42, 0.4) * R);
	if (g2.x >= 0.0 && g2.x <= 1.0 && g2.y >= 0.0 && g2.y <= 1.0) {
		return vec4(GM_RAMP[GR_WATER * 4 + 3], 1.0);
	}
	return bayer4(h.cell) < 0.07 ? vec4(GM_RAMP[GR_WATER * 4 + 3], 0.9) : vec4(0.0);
}

// --- Starmie ---

// Giro Rápido (pista da investida: linha de dano 0, quem fere é o corpo): no aviso, a ESTRELA NINJA corre em fantasma
// pela pista, girando, e as divisas correm; na corrida, duas meias-luas giram em volta do corpo (que roda, GymMon) e
// fica o rastro de estrelas e de vento; depois as estrelas viram brilhos e somem.
vec4 gm_spin(Hz h, EPal P, BC b) {
	vec2 lp = h.lp;
	vec2 o = vec2(floor(lp.x / PX + 0.5), floor(lp.y / PX + 0.5));
	float hw = h.rad * 0.5;
	if (b.warn) {
		float run = floor(fract(b.tq * 1.3) * 8.0) / 8.0;
		vec4 g = gm_put(h, br_w(h, vec2(40.0 + (h.len - 40.0) * run, 0.0)) - vec2(0.0, hw * GM_GEM_K), BR_E, mod(b.fr, 2.0) < 1.0 ? MS_SHURI_A : MS_SHURI_B, GR_STARMIE, 1);
		if (g.a > 0.0) {
			return g;
		}
		if (lp.x > 20.0 && lp.x < h.len && abs(o.y) <= 3.0 && br_chev(vec2(mod(o.x - b.fr * 2.0, 16.0), o.y), 9.0, 3.0)) {
			return vec4(b.u > 0.72 && mod(b.fr, 2.0) < 1.0 ? P.w : P.c, 1.0);
		}
		return gm_warn(h, P, b, false);
	}
	float front = gb_front(h);
	float d = front - lp.x;
	if (b.live) {
		// meias-luas que giram em volta do corpo
		vec2 c = br_w(h, vec2(front, 0.0)) - vec2(0.0, hw * GM_GEM_K);
		vec2 cd = h.cw - c;
		float cr = length(cd);
		float R1 = hw + 16.0;
		if (cr < R1 + 2.0 && cr > hw * 0.4) {
			float ca = ang(cd);
			for (int k = 0; k < 2; k++) {
				float rel = mod(b.fr * 1.3 + float(k) * PI - ca, TAU);
				vec4 sw = br_swoosh(h, -rel, cr, -2.4, 0.0, R1, 12.0, P.c, 1.0);
				if (sw.a > 0.0) {
					return sw;
				}
			}
		}
	}
	if (lp.x > 0.0 && d > 0.0) {
		// rastro: uma estrela a cada 26 px, de um lado e do outro; as mais velhas viram brilho
		float kk = floor(lp.x / 26.0);
		float cx = (kk + 0.5) * 26.0;
		float age = (front - cx) / max(h.len, 1.0) * h.act + max(b.aft, 0.0);
		if (front > cx && age < 0.6) {
			float sd = mod(kk, 2.0) < 1.0 ? -1.0 : 1.0;
			vec2 at = gb_snap(br_w(h, vec2(cx, sd * hw * 0.55)) - vec2(0.0, hw * GM_GEM_K + age * 16.0));
			vec4 s = age < 0.28 ? gm_put(h, at, BR_E, mod(b.fr + kk, 2.0) < 1.0 ? MS_STAR_A : MS_STAR_B, GR_STAR, 0)
					: gm_put(h, at, BR_E, age < 0.45 ? MS_SPARK : MS_SPARK_S, GR_STAR, 0);
			if (s.a > 0.0) {
				return s;
			}
		}
		// vento: riscos nas duas bordas
		float fade = b.aft < 0.0 ? 1.0 : clamp(1.0 - b.aft / 0.3, 0.0, 1.0);
		float ay = abs(o.y);
		float wy = floor(hw / PX);
		if ((ay == wy - 1.0 || ay == wy - 4.0) && bayer4(h.cell) < fade && mod(o.x - b.fr * 4.0 + ay * 3.0, 13.0) < 7.0 && d < 110.0) {
			return vec4(ay == wy - 1.0 ? P.c : P.m, 1.0);
		}
	}
	return gm_base(h, P, b, false);
}

// Estrelas (bolas em duas ondas): a ESTRELA amarela de 5 pontas, que gira (dois quadros) e deixa brilhos atrás. No
// aviso, a estrela-fantasma nasce em volta do corpo com o rumo pontilhado; no fim vira um brilho.
vec4 gm_swift(Hz h, EPal P, BC b) {
	if (b.warn) {
		// a estrela-fantasma vem de fora para o corpo (é dali que ela sai)
		float rs = 44.0 - 34.0 * floor(b.u * b.u * 6.0) / 6.0;
		if (lo_route(h.lp, rs + 6.0, b.u, b.tq)) {
			return vec4(b.u > 0.72 && mod(b.fr, 2.0) < 1.0 ? P.w : P.c, 1.0);
		}
		return gm_put(h, gb_snap(br_w(h, vec2(rs, 0.0))), BR_E, mod(b.fr, 4.0) < 2.0 ? MS_STAR_A : MS_STAR_B, GR_STAR, b.u > 0.72 && mod(b.fr, 2.0) < 1.0 ? 2 : 1);
	}
	if (b.aft >= 0.0) {
		return gm_put(h, gb_snap(h.o), BR_E, b.aft < 0.2 ? MS_SPARK : MS_SPARK_S, GR_STAR, 0);
	}
	vec4 s = gm_put(h, gb_snap(h.o), BR_E, mod(b.fr, 4.0) < 2.0 ? MS_STAR_A : MS_STAR_B, GR_STAR, 0);
	if (s.a > 0.0) {
		return s;
	}
	for (int k = 0; k < 3; k++) {
		float fk = float(k);
		if (mod(b.fr + fk, 3.0) < 2.0) {
			vec4 t = gm_put(h, gb_snap(h.o - h.ax * (13.0 + 9.0 * fk) + h.ay * (k == 1 ? 3.0 : -2.0)), BR_E, k == 0 ? MS_SPARK : MS_SPARK_S, GR_STAR, 0);
			if (t.a > 0.0) {
				return t;
			}
		}
	}
	return vec4(0.0);
}

// Recuperação, o canal (círculo de dano 0 em volta do corpo, só desenho: não tem contorno de aviso porque não fere): a
// JOIA vermelha do núcleo acende e pisca cada vez mais rápido, oito raios crescem dela, brilhos chegam de fora e cruzes
// verdes sobem. No fim, se o canal completou, o clarão e o anel de cruzes; se foi quebrado (`lock_t` = 1, GymMon), a joia
// apaga em fagulhas escuras.
vec4 gm_core(Hz h, BC b) {
	vec2 c = gb_snap(h.o - vec2(0.0, h.len)) + vec2(1.0);
	vec2 o = art_off(h.cw, c);
	float r = length(h.cw - c);
	if (!b.warn) {
		if (b.aft < 0.0) {
			return vec4(0.0);
		}
		if (h.lock_t > 0.5) {
			return gm_around(h, c, 6.0, 0.3, 14.0 + b.aft * 50.0, 14.0 + b.aft * 50.0, MS_SPARK_S, GR_STARMIE, 0, false);
		}
		if (b.aft < 0.17) {
			vec4 g = gm_put(h, c, BR_E, MS_GEM, GR_CORE, 2);
			if (g.a > 0.0) {
				return g;
			}
		}
		if (abs(r - (16.0 + b.aft * 130.0)) < PX && fract((h.cell.x + h.cell.y) / 6.0) < 0.6) {
			return vec4(GM_RAMP[GR_HEAL * 4 + 3], 1.0);
		}
		return gm_around(h, c, 6.0, 0.5, 22.0 + b.aft * 70.0, 22.0 + b.aft * 70.0, b.aft < 0.3 ? MS_CROSS : MS_SPARK, GR_HEAL, 0, false);
	}
	if (r > h.rad + 10.0) {
		return vec4(0.0);
	}
	float beat = b.u < 0.5 ? 6.0 : (b.u < 0.8 ? 4.0 : 2.0);
	bool lit = mod(b.fr, beat) < beat * 0.5;
	vec4 g = gm_put(h, c, BR_E, MS_GEM, GR_CORE, lit ? 2 : 0);
	if (g.a > 0.0) {
		return g;
	}
	// raios: quatro retos e quatro em diagonal (mais curtos), tracejados que correm para fora
	float len = 5.0 + floor(b.u * 6.0) * 2.5 + (lit ? 2.0 : 0.0);
	vec2 q = abs(o);
	if (q.x == 0.0 || q.y == 0.0) {
		float t = q.x + q.y;
		if (t > 5.0 && t <= 5.0 + len && mod(t - b.fr, 5.0) < 4.0) {
			return vec4(t < 9.0 ? vec3(1.0) : (t < 5.0 + len * 0.6 ? GM_RAMP[GR_CORE * 4 + 3] : GM_RAMP[GR_CORE * 4 + 2]), 1.0);
		}
	} else if (q.x == q.y && q.x > 4.0 && q.x <= 4.0 + len * 0.55 && mod(q.x - b.fr, 4.0) < 3.0) {
		return vec4(q.x < 7.0 ? vec3(1.0) : GM_RAMP[GR_CORE * 4 + 3], 1.0);
	}
	// brilhos que chegam de fora
	float qq = fract(b.tq * 1.1);
	vec4 sp = gm_around(h, c, 5.0, b.fr * 0.12, 70.0 - 46.0 * qq, 70.0 - 46.0 * qq, qq < 0.5 ? MS_SPARK_S : MS_SPARK, GR_CORE, 0, false);
	if (sp.a > 0.0) {
		return sp;
	}
	// cruzes da cura que sobem
	for (int k = 0; k < 3; k++) {
		float fk = float(k);
		float life = fract(b.tq * 0.9 + fk * 0.37);
		float x = (fk - 1.0) * 34.0 + (mod(floor(b.tq * 0.9 + fk * 0.37), 2.0) < 1.0 ? 10.0 : -12.0);
		vec4 cr = gm_put(h, gb_snap(c + vec2(x, 26.0 - life * 60.0)), BR_E, MS_CROSS, GR_HEAL, life > 0.75 ? 1 : 0);
		if (cr.a > 0.0) {
			return cr;
		}
	}
	return vec4(0.0);
}

// --- Gyarados ---

// Surfar (parede de onda que anda em +y; são dois trechos, um de cada lado do vão): a MURALHA d'água. Uma fileira de
// ONDAS que enrolam, em pé, ao longo da frente; por baixo, a crista de espuma grossa em gomos com contorno azul-marinho e,
// atrás, bolhas de espuma e água rala que somem para o fundo. O VÃO (fim de cada trecho) leva duas colunas de divisas
// douradas que andam contra a onda: é por ali que se passa. No aviso, a muralha parada na borda, com as ondas em
// fantasma e as setas para a frente. `big` (Maremoto): ondas mais juntas e a segunda crista.
vec4 gm_surf(Hz h, EPal P, BC b, bool big) {
	vec2 lp = h.lp;
	float hw = h.rad * 0.5;
	vec2 o = vec2(floor(lp.x / PX), floor(lp.y / PX));
	float dx = lp.x < 0.0 ? -lp.x : lp.x - h.len;
	if (dx > 0.0) {
		if (b.aft >= 0.0 || abs(lp.y) > hw + 8.0) {
			return vec4(0.0);
		}
		// duas colunas de divisas douradas, que andam contra a onda
		float col = dx < 25.0 ? 14.0 : 36.0;
		float run = b.fr * 3.0 + (dx < 25.0 ? 0.0 : 17.0);
		float ky = (floor((lp.y + run) / 34.0) + 0.5) * 34.0 - run;
		if (dx > 50.0 || abs(ky) > hw) {
			return vec4(0.0);
		}
		return gm_put(h, br_w(h, vec2(lp.x < 0.0 ? -col : h.len + col, ky)), -h.ay, MS_ARROW, GR_STAR, 0);
	}
	// ondas em pé ao longo da frente (viradas para o lado em que a muralha anda)
	float per = big ? 52.0 : 64.0;
	float kx = (floor(lp.x / per) + 0.5) * per;
	if (b.aft < 0.25 && kx > 20.0 && kx < h.len - 20.0 && lp.y > hw - 64.0) {
		bool left = h.ay.x < 0.0;
		int wv = e4_spr_raw(h, gb_snap(br_w(h, vec2(kx, hw - 24.0)) - vec2(0.0, 8.0)), left ? vec2(-1.0, 0.0) : BR_E, mod(b.fr + floor(lp.x / per), 6.0) < 3.0 ? MS_WAVE0 : MS_WAVE1, left);
		vec4 wc = gm_ink(h, wv, GR_WATER, b.warn || b.aft >= 0.0 ? 1 : 0);
		if (wc.a > 0.0) {
			return wc;
		}
	}
	float wy = floor(hw / PX);
	float xi = abs(mod(o.x + floor(b.fr / 2.0), 16.0) - 8.0); // 0 no meio do gomo … 8 na junta
	float yf = wy - 2.0 - (xi <= 3.0 ? 0.0 : (xi <= 5.0 ? 1.0 : (xi <= 7.0 ? 2.0 : 4.0)));
	float d = yf - o.y; // > 0 atrás da frente da crista
	if (b.warn) {
		float cx = abs(mod(o.x, 28.0) - 14.0);
		float ph = mod(o.y + cx - b.fr * 2.0, 14.0);
		if (b.sd < -PX && cx <= 6.0 && ph < 3.0) {
			return vec4(ph < 2.0 ? (b.u > 0.72 && mod(b.fr, 2.0) < 1.0 ? P.w : P.c) : P.o, 1.0);
		}
		if (d >= 0.0 && d <= 1.0) {
			return d == 0.0 || bayer2(h.cell) < 0.5 ? vec4(d == 0.0 ? P.o : P.c, 1.0) : vec4(0.0); // a crista em fantasma
		}
		return gm_warn(h, P, b, false);
	}
	float fade = b.live ? 1.0 : clamp(1.0 - b.aft / 0.4, 0.0, 1.0);
	if (b.live) {
		vec4 rim = e4_rim(P, b.sd, h.cell, 1.0);
		if (rim.a > 0.0) {
			return rim;
		}
	}
	if (b.sd >= 0.0 || d < 0.0 || bayer4(h.cell) >= fade) {
		return vec4(0.0);
	}
	if (d < 1.0) {
		return vec4(GM_NAVY, 1.0);
	}
	if (d < 5.0) {
		return vec4(1.0);
	}
	if (d < 6.0) {
		return vec4(GM_RAMP[GR_FOAM * 4 + 1], 1.0);
	}
	// atrás da crista: a segunda crista do Maremoto, bolhas de espuma soltas e água rala (some para o fundo)
	float dd = d - 6.0;
	float thin = dd / max(wy * 2.0 - 10.0, 1.0);
	if (big && dd >= 8.0 && dd < 11.0) {
		float x2 = abs(mod(o.x + 8.0 - floor(b.fr / 2.0), 16.0) - 8.0);
		float in_ = dd - 8.0 - (x2 <= 4.0 ? 0.0 : 1.0);
		if (in_ >= 0.0 && in_ < 2.0) {
			return vec4(in_ < 1.0 ? GM_NAVY : vec3(1.0), 1.0);
		}
	}
	vec4 c = e4_cell(h, h.o, h.ax, h.ay, vec2(0.0), 16.0, 0.6 * (1.0 - thin), 3.0, b.tq, 1.2);
	if (c.w >= 0.0) {
		vec4 bb = gm_put(h, gb_snap(c.xy), BR_E, c.z < 0.4 ? MS_BUB : MS_BUB_S, GR_FOAM, 0);
		if (bb.a > 0.0) {
			return bb;
		}
	}
	if (bayer4(h.cell + 1.0) < 0.3 * (1.0 - thin)) {
		return vec4(GM_RAMP[GR_WATER * 4 + (dd < 6.0 ? 3 : 2)], 1.0);
	}
	return vec4(0.0);
}

// Bote da Cachoeira (salto: círculo onde o Gyarados cai): no aviso, a sombra cresce e a CACHOEIRA desce do alto sobre
// ela em filetes; no golpe o corpo cai e levanta a COROA de respingo: quatro coroas grandes por dentro, oito respingos na
// borda, o anel de espuma que abre e gotas para fora; depois ficam as ondas no chão. `swirl` (Maremoto): o redemoinho de
// três braços gira dentro do círculo.
vec4 gm_leap(Hz h, EPal P, BC b, bool swirl) {
	float R = h.rad;
	vec2 rel = h.rel;
	float r = length(rel);
	float wa = ang(rel);
	bool locked = gm_locked(h);
	if (swirl && r < R - 4.0 && r > 10.0 && b.aft < 0.3) {
		float arm = fract(wa * 3.0 / TAU + r * 0.014 - b.fr * 0.07);
		if (arm < 0.1 && bayer2(h.cell) < 0.5) {
			return vec4(b.warn ? P.c : P.w, 1.0);
		}
	}
	if (b.warn) {
		if (rel.y < 0.0 && abs(rel.x) < R * 0.55 && b.u > 0.15) {
			// a cachoeira: filetes de 2 pixels que caem do alto e chegam ao chão no fim do aviso, mais cheios no meio
			float ox = floor(rel.x / PX);
			float col = floor(ox / 4.0);
			float top = -230.0 + 230.0 * min(1.0, (b.u - 0.15) / 0.5);
			float ex = rel.x / (R * 0.55);
			float edge = sqrt(max(0.0, 1.0 - ex * ex)) * R * 0.28;
			if (rel.y < top + edge - 14.0 && mod(ox, 4.0) < 2.0 && h21(vec2(col, 3.0)) < 1.0 - 0.5 * abs(ex)) {
				float ph = mod(floor(rel.y / PX) - b.fr * 4.0 + floor(h21(vec2(col, 7.0)) * 12.0), 12.0);
				if (ph < 8.0) {
					return vec4(ph >= 6.0 ? vec3(1.0) : (mod(ox, 4.0) < 1.0 ? GM_RAMP[GR_WATER * 4 + 3] : GM_RAMP[GR_WATER * 4 + 2]), 1.0);
				}
				if (ph < 9.0) {
					return vec4(GM_NAVY, 1.0);
				}
			}
			// espuma onde a água bate
			if (b.u > 0.65 && rel.y > -34.0) {
				vec4 fm = gm_around(h, h.o - vec2(0.0, 8.0), 3.0, 0.0, R * 0.34, 4.0, mod(b.fr, 4.0) < 2.0 ? S_DUST0 : S_DUST1, GR_FOAM, 0, false);
				if (fm.a > 0.0) {
					return fm;
				}
			}
		}
		if (r > R + 12.0) {
			return vec4(0.0);
		}
		if (br_shadow(h, h.o, R * (0.3 + 0.6 * b.u), 0.22 + 0.33 * b.u)) {
			return vec4(GM_NAVY, 0.8);
		}
		return gm_warn(h, P, b, locked);
	}
	if (r > R + 30.0) {
		return vec4(0.0);
	}
	bool late = b.sq > 0.17;
	if (b.sq < 0.5) {
		vec4 cr = gm_put(h, gb_snap(h.o - vec2(0.0, 4.0)), BR_E, late ? MS_CROWN1 : MS_CROWN0, GR_WATER, b.f < 1.0 ? 2 : (b.aft > 0.15 ? 1 : 0));
		if (cr.a > 0.0) {
			return cr;
		}
	}
	vec4 sp = gm_mist(h, h.o - vec2(0.0, 4.0), 7.0, 0.2, R * 0.55, R * 0.98, b.sq - 1.0 / E4_FPS, 0.6);
	if (sp.a > 0.0) {
		return sp;
	}
	float out_ = R * 0.5 + b.sq * 150.0;
	if (b.sq < 0.45 && out_ < R + 26.0) {
		vec4 dp = gm_around(h, h.o, 10.0, 0.5, out_, out_ * 0.8, GS_DROP, GR_WATER, 0, true);
		if (dp.a > 0.0) {
			return dp;
		}
	}
	// anel de espuma que abre e, depois, as ondas que ficam
	float ring = R * min(1.0, b.sq / 0.2);
	if (b.live && abs(r - ring) < PX && fract(wa * r / 12.0) < 0.7) {
		return vec4(1.0);
	}
	if (b.aft >= 0.0) {
		for (int k = 0; k < 2; k++) {
			float rk = R * (0.45 + 0.4 * float(k)) + b.aft * 30.0;
			if (abs(length(rel * vec2(1.0, 1.25)) - rk) < PX && fract(wa * r / 14.0 + float(k) * 0.5) < 0.5 && bayer4(h.cell) > b.aft / 0.45) {
				return vec4(k == 0 ? vec3(1.0) : GM_RAMP[GR_WATER * 4 + 2], 1.0);
			}
		}
		return vec4(0.0);
	}
	return e4_rim(P, b.sd, h.cell, 1.0);
}

// Hidrobomba (jato que trava a mira e varre): no aviso, o orbe grande enche na boca, a cabeça do jato corre em fantasma
// e a SETA no fim da faixa mostra para que lado ela varre; no golpe, o jato grosso (espuma em gomos, faixas em V, fio
// claro) com o respingo na ponta e o borrifo do lado de trás da varrida; depois some em pontilhado.
vec4 gm_pump(Hz h, EPal P, BC b) {
	vec2 lp = h.lp;
	vec2 o = vec2(floor(lp.x / PX + 0.5), floor(lp.y / PX + 0.5));
	float hw = h.rad * 0.5;
	float s = h.spin < 0.0 ? -1.0 : 1.0;
	bool locked = gm_locked(h);
	if (b.aft < 0.0 && lo_sweep_arrow(lp, h.len, hw, s, b.tq)) {
		return vec4(b.warn ? ((locked || b.u > 0.72) && mod(b.fr, 2.0) < 1.0 ? vec3(1.0) : GM_GOLD) : vec3(1.0), 1.0);
	}
	vec2 mouth = br_w(h, vec2(18.0, 0.0));
	if (b.warn) {
		if (b.r < 70.0) {
			vec4 ob = gm_put(h, gb_snap(mouth), BR_E, b.u < 0.35 ? MS_ORB : MS_ORB_L, GR_WATER, (locked || b.u > 0.78) && mod(b.fr, 2.0) < 1.0 ? 2 : 0);
			if (ob.a > 0.0) {
				return ob;
			}
			float q = fract(b.tq * 2.2);
			vec4 bb = gm_around(h, mouth, 4.0, b.fr * 0.5, 40.0 - 24.0 * q, 40.0 - 24.0 * q, MS_BUB, GR_WATER, 0, false);
			if (bb.a > 0.0) {
				return bb;
			}
		}
		float run = floor(fract(b.tq * 1.4) * 8.0) / 8.0;
		vec4 g = gm_put(h, br_w(h, vec2(70.0 + (h.len - 100.0) * run, 0.0)), h.ax, MS_JET_L, GR_WATER, 1);
		if (g.a > 0.0) {
			return g;
		}
		if (h.lock_t > 0.0 && warn_brackets(lp, hw, h.len, b.tq, h.tele, h.lock_t)) {
			return vec4(P.d, 1.0);
		}
		return gm_warn(h, P, b, locked);
	}
	float hx = h.len * (b.live ? min(1.0, (b.f + 1.0) / 2.0) : 1.0);
	float fade = b.live ? 1.0 : clamp(1.0 - b.aft / 0.4, 0.0, 1.0);
	if (b.f >= 1.0 && b.aft < 0.3) {
		vec4 sp = gm_mist(h, br_w(h, vec2(h.len + 4.0, 0.0)), 4.0, b.fr * 0.4, 6.0, 24.0, fract(b.sq * 2.5) * 0.4, 0.4);
		if (sp.a > 0.0) {
			return sp;
		}
	}
	if (b.live) {
		if (b.f < 2.0) {
			vec4 hd = gm_put(h, br_w(h, vec2(hx - 18.0, 0.0)), h.ax, MS_JET_L, GR_FOAM, b.f < 1.0 ? 2 : 0);
			if (hd.a > 0.0) {
				return hd;
			}
		}
		// borrifo do lado de trás da varrida
		float side = -lp.y * s - hw;
		if (side > 2.0 && side < 22.0 && lp.x > 30.0 && lp.x < hx && grain(lp, vec2(b.sq * 160.0, 0.0), 0.5 * (1.0 - side / 22.0), 5.0, false, b.tq) > 0.0) {
			return vec4(side < 8.0 ? vec3(1.0) : GM_RAMP[GR_WATER * 4 + 3], 1.0);
		}
	}
	vec4 st = gm_stream(h, o, hx, hw - PX, b.fr, fade);
	if (st.a > 0.0) {
		return st;
	}
	return gm_base(h, P, b, false);
}

vec4 gym_misty(Hz h, int n) {
	EPal P = gm_pal(n == GM_SPIN || n == GM_SWIFT ? 1 : (n == GM_ACHE ? 2 : 0));
	BC b = e4_bc(h, length(h.lp));
	if (n == GM_GUN) {
		return gm_gun(h, P, b);
	}
	if (n == GM_ACHE) {
		return gm_ache(h, P, b);
	}
	if (n == GM_BUBBLE) {
		return gm_bubble(h, P, b);
	}
	if (n == GM_SPIN) {
		return gm_spin(h, P, b);
	}
	if (n == GM_SWIFT) {
		return gm_swift(h, P, b);
	}
	if (n == GM_CORE) {
		return gm_core(h, b);
	}
	if (n == GM_SURF || n == GM_TIDE_SURF) {
		return gm_surf(h, P, b, n == GM_TIDE_SURF);
	}
	if (n == GM_LEAP || n == GM_TIDE_LEAP) {
		return gm_leap(h, P, b, n == GM_TIDE_LEAP);
	}
	if (n == GM_PUMP) {
		return gm_pump(h, P, b);
	}
	return sk_basic(h);
}
