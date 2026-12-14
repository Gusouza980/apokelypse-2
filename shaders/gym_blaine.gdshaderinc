// Skins dos golpes do Blaine (plano 2026-12-14-lideres-padrao-elite, fatia Bl1v), no método que o dono aprovou no Brock.
// Incluído por shaders/gym_hazard_blaine.gdshader depois de elite_common, elite_bruno e gym_brock: servem aqui sem cópia
// a poça de fogo do Bruno (`br_pool`), a estrela de impacto, a poeira, as pedras que saltam, as rachaduras, as divisas e
// a saída do anel dele, e o `gb_snap` / `gb_front` do Brock. A ordem BL_* é a de GymMon.E4_SKINS[GymMon.BLAINE]
// (n = skin − SK_E4_0 − 10 × E4_PER_STAGE).
//
// Cada golpe é um DESENHO reconhecível em três tempos (aviso com o que vem, golpe, eco), na grade de arte (PX = 2), a 12
// quadros por segundo, sem área cheia:
//   Growlithe — Brasas: as BRASAS cuspidas (carvão aceso com cauda); Presas de Fogo: a MANDÍBULA em chamas aberta em
//               volta do pouso, que fecha; Roda de Fogo: os raios da roda em línguas de fogo e o cubo que gira; Uivo:
//               arcos de som que sobem da boca e chamas que acendem em volta, uma a uma.
//   Ponyta    — Investida de Chamas: o rastro de FERRADURAS em brasa; Pisotão: os dois CASCOS que sobem e batem, com a
//               onda de choque; Redemoinho de Fogo: a espiral de chamas que escorre para o meio.
//   Rapidash  — Chifrada: o CHIFRE em espiral na frente da corrida; Explosão de Fogo: o 大 no meio da cruz, com as
//               línguas saindo pelos braços; Onda de Calor: fios de calor que ondulam, com chamas na frente; Galope em
//               Chamas: o RAPIDASH cruzando a arena com o rastro de fogo.
//   Arcanine  — Velocidade Extrema: divisas, riscos brancos e PEGADAS; Lança-Chamas: o jato de línguas que sai da boca e
//               varre; Erupção: o CONE do vulcão que brota e a coluna de fogo; Inferno: o campo de labaredas nos três
//               setores e o aro de chamas que fecha; Rei do Vulcão: os mesmos com a coroa.
// Cinnabar tem LAVA na arena (rios de magma que sobem, gêiseres): vermelho-alaranjada, sem contorno. Por isso aqui o
// AVISO é AZUL de maçarico (creme nos golpes de tipo Normal), o fogo do golpe é amarelo-claro com contorno quase preto, e
// a poça que fica no chão ganha um fio azul por dentro da borda. O atlas (assets/vfx/gym_blaine_motifs.png,
// tools/make_gym_blaine_motifs.py) repete as células do Bruno e acrescenta as BS_*.
// Custo: os setores do Inferno e os anéis são do tamanho da tela; saem cedo (antes do ângulo e da distância à forma) e
// leem o atlas no máximo uma vez por pixel.

const int BL_EMBER = 0;
const int BL_FANG = 1;
const int BL_POOL = 2;
const int BL_WHEEL = 3;
const int BL_HOWL = 4;
const int BL_CHARGE = 5;
const int BL_STOMP = 6;
const int BL_SPIN = 7;
const int BL_HORN = 8;
const int BL_BLAST = 9;
const int BL_HEAT = 10;
const int BL_GALLOP = 11;
const int BL_SPEED = 12;
const int BL_THROWER = 13;
const int BL_ERUPT = 14;
const int BL_INFERNO = 15;
const int BL_RING = 16;
const int BL_KDASH = 17;
const int BL_KERUPT = 18;
const int BL_KNOVA = 19;

const int BS_EMBER = 35;
const int BS_JAW = 36;
const int BS_FLAME_L0 = 37;
const int BS_FLAME_L1 = 38;
const int BS_FLARE0 = 39;
const int BS_FLARE1 = 40;
const int BS_SHOE = 41;
const int BS_HOOF = 42;
const int BS_HORN = 43;
const int BS_DAI = 44;
const int BS_HORSE0 = 45;
const int BS_HORSE1 = 46;
const int BS_PAW = 47;
const int BS_MOUND = 48;
const int BS_CROWN = 49;

// Rampas: sombra, meio, luz (índices 2..4 do atlas), acento A (6) e acento B (7).
const int BP_FIRE = 0;
const int BP_BLUE = 1;
const int BP_BONE = 2;
const int BP_ROCK = 3;
const int BP_HORSE = 4;
const int BP_GOLD = 5;
const int BP_HOOF = 6;
const vec3 BL_RAMP[35] = vec3[35](
	vec3(1.0, 0.42, 0.06), vec3(1.0, 0.78, 0.16), vec3(1.0, 0.97, 0.70), vec3(0.84, 0.14, 0.04), vec3(1.0, 0.88, 0.30), // fogo do golpe
	vec3(0.10, 0.30, 0.66), vec3(0.36, 0.74, 1.0), vec3(0.88, 0.98, 1.0), vec3(0.10, 0.30, 0.66), vec3(0.36, 0.74, 1.0), // azul do aviso
	vec3(0.60, 0.54, 0.46), vec3(0.92, 0.88, 0.78), vec3(1.0, 1.0, 1.0), vec3(0.80, 0.18, 0.10), vec3(1.0, 0.80, 0.20), // presa, chifre, pegada
	vec3(0.17, 0.13, 0.13), vec3(0.36, 0.30, 0.29), vec3(0.56, 0.48, 0.44), vec3(1.0, 0.90, 0.40), vec3(1.0, 0.52, 0.10), // rocha do vulcão
	vec3(0.80, 0.64, 0.38), vec3(0.99, 0.93, 0.72), vec3(1.0, 1.0, 0.94), vec3(1.0, 0.46, 0.08), vec3(1.0, 0.86, 0.26), // pelo do Rapidash
	vec3(0.70, 0.44, 0.06), vec3(1.0, 0.80, 0.18), vec3(1.0, 0.96, 0.62), vec3(0.90, 0.16, 0.10), vec3(1.0, 1.0, 1.0), // coroa
	vec3(0.50, 0.44, 0.46), vec3(0.99, 0.93, 0.72), vec3(1.0, 1.0, 0.94), vec3(1.0, 0.46, 0.08), vec3(1.0, 0.86, 0.26)); // perna e casco do Ponyta

const vec3 BL_INK = vec3(0.07, 0.03, 0.025);
const float BL_ECHO = 0.45; // = GymMon.E4_ECHO

// Paleta do aviso: 0 fogo (azul de maçarico), 1 golpes de tipo Normal (creme).
EPal bl_pal(int ty) {
	EPal P;
	P.o = BL_INK;
	P.d = vec3(0.08, 0.22, 0.46);
	P.m = vec3(0.24, 0.56, 0.90);
	P.c = vec3(0.42, 0.82, 1.0);
	P.w = vec3(1.0);
	P.a1 = BL_RAMP[1];
	P.a2 = BL_RAMP[0];
	if (ty == 1) {
		P.d = vec3(0.34, 0.31, 0.28);
		P.m = vec3(0.70, 0.67, 0.60);
		P.c = vec3(0.97, 0.94, 0.84);
	}
	return P;
}

// Cor do índice `ix` na rampa `rp`. Modo 0 cheio; 1 fantasma (contorno inteiro e miolo em xadrez); 2 clarão; 3 fantasma
// ralo (contorno em xadrez e miolo com um pixel em quatro: o começo do aviso).
vec4 bl_ink(Hz h, int ix, int rp, int mode) {
	if (ix == 0) {
		return vec4(0.0);
	}
	if (mode == 3) {
		if (ix == 1) {
			return bayer2(h.cell) < 0.5 ? vec4(BL_INK, 1.0) : vec4(0.0);
		}
		return bayer4(h.cell) < 0.25 ? vec4(BL_RAMP[rp * 5 + clamp(ix - 2, 0, 2)], 1.0) : vec4(0.0);
	}
	if (ix == 1) {
		return vec4(BL_INK, 1.0);
	}
	if (mode == 1) {
		return bayer2(h.cell) < 0.5 ? vec4(BL_RAMP[rp * 5 + clamp(ix - 2, 0, 2)], 1.0) : vec4(0.0);
	}
	if (mode == 2) {
		return vec4(ix == 2 ? BL_RAMP[rp * 5 + 2] : vec3(1.0), 1.0);
	}
	if (ix <= 4) {
		return vec4(BL_RAMP[rp * 5 + ix - 2], 1.0);
	}
	return vec4(ix == 5 ? vec3(1.0) : BL_RAMP[rp * 5 + ix - 3], 1.0);
}

// Motivo `id` (célula exata do atlas) em `c`, apontado para `dir` (espelhado quando aponta para a esquerda).
vec4 bl_put(Hz h, vec2 c, vec2 dir, int id, int rp, int mode) {
	return bl_ink(h, e4_spr(h, c, dir, id), rp, mode);
}

// Fim do aviso: pisca.
bool bl_hot(BC b) {
	return b.u > 0.72 && mod(b.fr, 2.0) < 1.0;
}

// Quadro da chama pequena (células do Bruno), da labareda grande e da língua deitada.
int bl_sf(float fr) {
	return mod(fr, 4.0) < 2.0 ? S_FLAME0 : S_FLAME1;
}

int bl_bf(float fr) {
	return mod(fr, 4.0) < 2.0 ? BS_FLAME_L0 : BS_FLAME_L1;
}

int bl_fl(float fr) {
	return mod(fr, 4.0) < 2.0 ? BS_FLARE0 : BS_FLARE1;
}

vec4 bl_warn(Hz h, EPal P, BC b, bool locked) {
	return e4_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, locked, 0.0);
}

// `n` motivos em roda em volta de `c`, no raio `rr` (cada pixel só testa o do seu setor).
vec4 bl_round(Hz h, vec2 c, float n, float a0, float rr, vec2 lift, int id, int rp, int mode) {
	vec2 d = h.cw - c - lift;
	float sec = TAU / n;
	float an = a0 + floor((ang(d) - a0) / sec + 0.5) * sec;
	return bl_put(h, gb_snap(c + vec2(cos(an), sin(an)) * rr + lift), BR_E, id, rp, mode);
}

// --- Growlithe ---

// Brasas (salva de bolas): no aviso a brasa-fantasma azul recua na boca e o rumo pontilhado cresce; no golpe o CARVÃO
// aceso voa com a cauda de chama e faíscas para trás; no eco, uma estrela de brasa.
vec4 bl_ember(Hz h, EPal P, BC b) {
	if (b.aft >= 0.0) {
		return b.aft < 0.25 ? bl_put(h, gb_snap(h.o), BR_E, S_STAR, BP_FIRE, 0) : vec4(0.0);
	}
	if (b.warn) {
		bool hot = bl_hot(b);
		if (hot) {
			vec4 s = bl_put(h, gb_snap(h.o), h.ax, BS_EMBER, BP_FIRE, 2);
			if (s.a > 0.0) {
				return s;
			}
		}
		// o rumo de cada brasa, pontilhado, com a ponta em seta, e a chama-piloto azul na boca (as cinco no mesmo lugar)
		vec2 o = floor(h.lp / PX + 0.5);
		float tip = floor((20.0 + 56.0 * b.u) / PX);
		if (o.x > 8.0 && o.x < tip && o.y == 0.0 && mod(o.x - b.fr, 5.0) < 3.0) {
			return vec4(hot ? P.w : P.c, 1.0);
		}
		if (br_chev(o, tip, 3.0)) {
			return vec4(hot ? P.w : P.c, 1.0);
		}
		return bl_put(h, gb_snap(h.o - h.ax * 22.0 - vec2(0.0, 4.0)), BR_E, bl_sf(b.fr), BP_BLUE, 1);
	}
	if (abs(h.lp.y) > 30.0) {
		return vec4(0.0);
	}
	vec4 s = bl_put(h, gb_snap(h.o), h.ax, BS_EMBER, BP_FIRE, b.f < 1.0 ? 2 : 0);
	if (s.a > 0.0) {
		return s;
	}
	vec2 o = floor(h.lp / PX + 0.5);
	if (o.x < -12.0 && o.x > -28.0) {
		float q = o.x + b.fr * 3.0;
		if (mod(q, 7.0) < 1.0 && o.y == (mod(floor(q / 7.0), 3.0) - 1.0) * 3.0) {
			return vec4(BL_RAMP[BP_FIRE * 5 + (o.x < -20.0 ? 0 : 1)], 1.0);
		}
	}
	return vec4(0.0);
}

// A mandíbula de cima (`low` falso) ou a de baixo, a `gap` px do meio do círculo.
vec4 bl_jaw(Hz h, float gap, bool low, int rp, int mode) {
	vec2 c = gb_snap(h.o + vec2(0.0, low ? gap : -gap));
	return bl_ink(h, e4_spr_raw(h, c, BR_E, BS_JAW, low), rp, mode);
}

// Presas de Fogo (salto: o círculo segue o jogador e trava): no aviso a MANDÍBULA em chamas fica aberta em volta do
// pouso, em fantasma azul; com a mira travada vira osso e pisca; no golpe fecha no meio com o clarão, a estrela e as
// chamas em roda; no eco, fumaça. A poça de fogo vem depois (BL_POOL).
vec4 bl_fang(Hz h, EPal P, BC b) {
	bool locked = b.warn && h.tm > h.tele - h.lock_t;
	if (b.warn) {
		float gap = 44.0 + floor((1.0 - b.u) * 3.0) * 2.0 * PX;
		bool hot = locked && mod(b.fr, 2.0) < 1.0;
		int rp = locked ? BP_BONE : BP_BLUE;
		vec4 j = bl_jaw(h, gap, false, rp, hot ? 2 : 1);
		if (j.a > 0.0) {
			return j;
		}
		j = bl_jaw(h, gap, true, rp, hot ? 2 : 1);
		if (j.a > 0.0) {
			return j;
		}
		return bl_warn(h, P, b, locked);
	}
	if (b.live || b.aft < 0.12) {
		float gap = b.f < 1.0 ? 30.0 : 20.0;
		int mode = b.f < 1.0 ? 2 : 0;
		vec4 j = bl_jaw(h, gap, false, BP_BONE, mode);
		if (j.a > 0.0) {
			return j;
		}
		j = bl_jaw(h, gap, true, BP_BONE, mode);
		if (j.a > 0.0) {
			return j;
		}
		vec4 pw = br_pow(h, h.o, 2.0, b.sq - 1.0 / E4_FPS, R_IMPACT);
		if (pw.a > 0.0) {
			return pw;
		}
		vec4 f = bl_round(h, h.o, 6.0, h.seed, h.rad * 0.74, vec2(0.0, -8.0), bl_sf(b.fr), BP_FIRE, 0);
		if (f.a > 0.0) {
			return f;
		}
	}
	if (b.live) {
		return e4_rim(P, b.sd, h.cell, 1.0);
	}
	return br_puffs(h, h.o, 5.0, h.seed, h.rad * 0.45, h.rad * 0.95, b.aft, 0.42, R_DUST);
}

// Poça de fogo que fica no chão (a do Bruno, sem mudança) com o fio azul do golpe por dentro da borda: a lava da arena
// não tem contorno nem azul.
vec4 bl_pool(Hz h, BC b) {
	if (b.warn) {
		return vec4(0.0);
	}
	vec4 f = br_pool(h, br_pal(), b);
	if (f.a > 0.0) {
		return f;
	}
	if (b.aft < 0.0 && !br_gone(h, b.sq, 0.5) && abs(b.r - (h.rad - 4.0 * PX)) < PX
			&& fract((b.a * b.r + b.fr * 3.0) / 14.0) < 0.5) {
		return vec4(BL_RAMP[BP_BLUE * 5 + 1], 1.0);
	}
	return vec4(0.0);
}

// Roda de Fogo (três linhas que giram em volta do corpo): cada raio é uma fila de LÍNGUAS de fogo que correm para a
// ponta, e o cubo da roda gira no meio; no aviso, as línguas em fantasma azul; no eco, chaminhas que somem.
vec4 bl_wheel(Hz h, EPal P, BC b) {
	vec2 lp = h.lp;
	if (lp.x < -30.0) {
		return vec4(0.0);
	}
	if (b.aft >= 0.0) {
		float kk = floor(lp.x / 44.0);
		if (kk < 0.0 || (kk + 0.5) * 44.0 > h.len || bayer4(h.cell) < b.aft / BL_ECHO) {
			return vec4(0.0);
		}
		return bl_put(h, gb_snap(br_w(h, vec2((kk + 0.5) * 44.0, 0.0)) - vec2(0.0, 6.0)), BR_E, bl_sf(b.fr + kk), BP_FIRE, 0);
	}
	bool hot = b.warn && bl_hot(b);
	float run = b.warn ? 0.0 : mod(b.fr, 4.0) * 3.0 * PX;
	float kk = floor((lp.x - 16.0 - run) / 52.0);
	float cx = (kk + 0.5) * 52.0 + 16.0 + run;
	if (cx > 24.0 && cx < h.len - 4.0) {
		vec4 f = bl_put(h, gb_snap(br_w(h, vec2(cx, 0.0))), h.ax, bl_fl(b.fr + kk), b.warn && !hot ? BP_BLUE : BP_FIRE,
				b.warn ? (hot ? 2 : 1) : (b.f < 1.0 ? 2 : 0));
		if (f.a > 0.0) {
			return f;
		}
	}
	if (abs(b.r - 26.0) < PX && fract((ang(h.rel) * 26.0 - b.fr * 4.0 * h.spin) / 12.0) < 0.6) {
		return vec4(b.warn ? P.c : BL_RAMP[BP_FIRE * 5 + 1], 1.0);
	}
	if (b.warn) {
		return bl_warn(h, P, b, false);
	}
	return e4_rim(P, b.sd, h.cell, 1.0);
}

// Uivo (canal no corpo; `reach` = altura da cabeça, `thick` = raio do corpo; `lock_t` > 0,5 = canal quebrado): arcos de
// som sobem da boca e abrem, e as chamas acendem em volta do corpo uma a uma; quando o canal completa, o aro de choque
// abre e as chamas saltam. Só desenho: não fere.
vec4 bl_howl(Hz h, BC b) {
	if (h.lock_t > 0.5 || b.r > h.rad + 64.0) {
		return vec4(0.0);
	}
	vec2 head = h.o - vec2(0.0, h.reach);
	vec2 d = h.cw - head;
	float rr = length(d);
	float ring_r = h.thick * 1.5;
	if (b.aft >= 0.0) {
		if (br_shock(h, b.r, 16.0 + b.aft * 150.0)) {
			return vec4(1.0);
		}
		return bl_round(h, h.o + vec2(0.0, 4.0), 8.0, 0.4, ring_r + floor(b.aft * 12.0) * 2.0 * PX, vec2(0.0, -10.0),
				bl_bf(b.fr), BP_FIRE, b.aft < 0.09 ? 2 : 0);
	}
	if (d.y < -2.0 && rr < 96.0) {
		float ph = fract(b.fr / 9.0);
		float k = floor(rr / 26.0 - ph + 0.5);
		float rk = (k + ph) * 26.0;
		if (rk > 10.0 && rk < 92.0 && abs(atan(d.x, -d.y)) < 0.5 + rk * 0.006 && bayer4(h.cell) >= rk / 92.0 - 0.45) {
			float e = rr - rk;
			if (abs(e) < 1.5 * PX) {
				return vec4(e < -0.5 * PX ? vec3(1.0, 0.82, 0.36) : vec3(1.0, 0.98, 0.86), 1.0);
			}
			if (abs(e) < 2.5 * PX) {
				return vec4(BL_INK, 1.0);
			}
		}
	}
	vec2 e = (h.cw - h.o - vec2(0.0, 4.0) + vec2(0.0, 8.0)) * vec2(1.0, 1.7);
	float sec = TAU / 8.0;
	float kk = floor((ang(e) - 0.4) / sec + 0.5);
	float an = 0.4 + kk * sec;
	float idx = mod(kk + 800.0, 8.0);
	float due = idx / 9.0;
	if (b.u < due) {
		return vec4(0.0);
	}
	float age = (b.u - due) * h.tele;
	vec2 base = h.o + vec2(0.0, 4.0) + vec2(cos(an), sin(an) / 1.7) * ring_r;
	return bl_put(h, gb_snap(base - vec2(0.0, 8.0)), BR_E, bl_sf(b.fr + idx), BP_FIRE, age < 0.09 ? 2 : 0);
}

// --- Ponyta ---

// Investida de Chamas (pista de dano 0; quem fere é o corpo): no aviso as FERRADURAS-fantasma aparecem uma a uma, do
// corpo para a ponta; na corrida cada passada deixa a ferradura em brasa com a chama em cima; no eco as marcas somem.
// As poças de fogo que ficam são do BL_POOL.
vec4 bl_charge(Hz h, EPal P, BC b) {
	vec2 lp = h.lp;
	if (lp.x < -10.0 || lp.x > h.len + 20.0) {
		return vec4(0.0);
	}
	float kk = floor(lp.x / 26.0);
	float cx = (kk + 0.5) * 26.0;
	float side = mod(kk, 2.0) < 1.0 ? -1.0 : 1.0;
	vec2 c = gb_snap(br_w(h, vec2(cx, side * 9.0)));
	if (b.warn) {
		if (cx > 20.0 && cx < h.len && cx / h.len < b.u * 1.25) {
			vec4 s = bl_put(h, c, h.ax, BS_SHOE, BP_BLUE, bl_hot(b) ? 2 : 1);
			if (s.a > 0.0) {
				return s;
			}
		}
		return bl_warn(h, P, b, false);
	}
	float front = gb_front(h);
	float fade = b.aft < 0.0 ? 1.0 : clamp(1.0 - b.aft / BL_ECHO, 0.0, 1.0);
	if (cx < front - 8.0 && cx < h.len && cx > 0.0) {
		float age = (front - cx) / max(h.len, 1.0) * h.act + max(b.aft, 0.0);
		if (age < 0.5) {
			vec4 f = bl_put(h, c - vec2(0.0, 10.0), BR_E, bl_sf(b.fr + kk), BP_FIRE, age < 0.09 ? 2 : 0);
			if (f.a > 0.0 && bayer4(h.cell) >= (age - 0.3) / 0.2) {
				return f;
			}
		}
		if (bayer4(h.cell) < fade) {
			vec4 s = bl_put(h, c, h.ax, BS_SHOE, BP_FIRE, 0);
			if (s.a > 0.0) {
				return s;
			}
		}
	}
	return b.live ? e4_rim(P, b.sd, h.cell, 1.0) : vec4(0.0);
}

// Pisotão (pulso no corpo): no aviso os dois CASCOS da frente sobem dos lados do corpo (o Ponyta empina), com a sombra
// embaixo e as rachaduras crescendo até a borda; no golpe batem com a estrela, dois aros de choque abrem e as pedras
// saltam; no eco, as ferraduras em brasa e poeira na borda.
vec4 bl_stomp(Hz h, EPal P, BC b) {
	vec2 d = h.cw - h.o;
	vec2 base = h.o + vec2(d.x < 0.0 ? -36.0 : 36.0, 0.0);
	if (b.warn) {
		float lift = b.u > 0.86 ? 26.0 : 16.0 + floor(b.u * 4.0) / 4.0 * 44.0;
		vec4 f = bl_put(h, gb_snap(base - vec2(0.0, 24.0 + lift)), BR_E, BS_HOOF, BP_HOOF, bl_hot(b) ? 2 : 0);
		if (f.a > 0.0) {
			return f;
		}
		if (br_shadow(h, base + vec2(0.0, 2.0), 16.0 - lift * 0.12, 0.5)) {
			return vec4(BL_INK, 0.75);
		}
		float ry = br_rays(b.r, b.a, 7.0, h.rad * b.u, h.seed, 0.0);
		if (ry > 0.5) {
			return vec4(ry < 1.5 ? P.o : P.c, 1.0);
		}
		return bl_warn(h, P, b, false);
	}
	if (b.live || b.aft < 0.2) {
		vec4 f = bl_put(h, gb_snap(base - vec2(0.0, 24.0)), BR_E, BS_HOOF, BP_HOOF, b.f < 1.0 ? 2 : 0);
		if (f.a > 0.0) {
			return f;
		}
		vec4 pw = br_pow(h, base + vec2(0.0, 4.0), 2.0, b.sq, R_IMPACT);
		if (pw.a > 0.0) {
			return pw;
		}
	}
	if (b.live) {
		float q = clamp(b.sq / max(h.act, 0.01), 0.0, 1.0);
		if (br_shock(h, b.r, h.rad * q) || br_shock(h, b.r, h.rad * q * 0.6)) {
			return vec4(1.0);
		}
		vec4 db = br_debris(h, h.o, 9.0, h.seed, h.rad * 0.9, b.sq, h.act, R_STONE);
		if (db.a > 0.0) {
			return db;
		}
		return e4_rim(P, b.sd, h.cell, 1.0);
	}
	if (bayer4(h.cell) >= b.aft / BL_ECHO) {
		vec4 s = bl_put(h, gb_snap(base + vec2(0.0, 4.0)), vec2(0.0, -1.0), BS_SHOE, BP_FIRE, 0);
		if (s.a > 0.0) {
			return s;
		}
	}
	return br_puffs(h, h.o, 8.0, h.seed, h.rad * 0.8, h.rad, b.aft, 0.42, R_DUST);
}

// Redemoinho de Fogo (zona com puxão no jogador): três braços em ESPIRAL que giram, com línguas de fogo deitadas ao longo
// deles (um cata-vento) que escorrem para o meio, e a labareda no olho; no aviso, a espiral e as línguas em fantasma
// azul, girando devagar; no eco, fumaça.
vec4 bl_spin(Hz h, EPal P, BC b) {
	if (b.aft >= 0.0) {
		return br_puffs(h, h.o, 6.0, h.seed, h.rad * 0.3, h.rad * 0.8, b.aft, 0.42, R_DUST);
	}
	vec2 d = h.cw - h.o;
	float tw = 0.02; // rad por px: quanto o braço enrola
	float rot = b.warn ? b.fr * 0.08 : 1.0 + b.f * 0.26;
	float sec = TAU / 3.0;
	bool hot = b.warn && bl_hot(b);
	int rp = b.warn && !hot ? BP_BLUE : BP_FIRE;
	int mode = b.warn ? (hot ? 2 : 1) : (b.f < 1.0 ? 2 : 0);
	if (!b.warn) {
		vec4 eye = bl_put(h, gb_snap(h.o - vec2(0.0, 14.0)), BR_E, bl_bf(b.fr), BP_FIRE, mode);
		if (eye.a > 0.0) {
			return eye;
		}
	}
	float flow = b.warn ? 0.0 : fract(b.sq * 1.2);
	float j = floor(b.r / 32.0 + flow);
	float rj = (j + 0.5 - flow) * 32.0;
	if (rj > 26.0 && rj < h.rad - 14.0) {
		float m = floor((ang(d) - rot - rj * tw) / sec + 0.5);
		float aj = rot + rj * tw + m * sec;
		vec2 rd = vec2(cos(aj), sin(aj));
		vec4 f = bl_put(h, gb_snap(h.o + rd * rj), normalize(vec2(-rd.y, rd.x) - rd * 0.45), bl_fl(b.fr + j), rp, mode);
		if (f.a > 0.0) {
			return f;
		}
	}
	float off = (fract((ang(d) - rot - b.r * tw) / sec + 0.5) - 0.5) * sec * b.r;
	if (abs(off) < PX && b.r > 12.0 && b.r < h.rad - 2.0 && fract(b.r / 12.0 + b.fr * 0.25) < 0.6) {
		return vec4(b.warn ? (hot ? P.w : P.c) : BL_RAMP[BP_FIRE * 5], 1.0);
	}
	if (b.warn) {
		return bl_warn(h, P, b, false);
	}
	return e4_rim(P, b.sd, h.cell, 1.0);
}

// --- Rapidash ---

// Chifrada (pista de dano 0): no aviso o CHIFRE-fantasma corre pela pista, de novo e de novo, com as divisas; na corrida
// o chifre vai na frente do corpo, piscando, com os riscos de velocidade atrás; no eco, a estrela onde ele parou.
vec4 bl_horn(Hz h, EPal P, BC b) {
	vec2 lp = h.lp;
	vec2 o = floor(lp / PX + 0.5);
	float hw = h.rad * 0.5;
	if (b.warn) {
		float run = floor(fract(b.tq * 1.4) * 8.0) / 8.0;
		vec4 g = bl_put(h, gb_snap(br_w(h, vec2(40.0 + (h.len - 40.0) * run, 0.0))), h.ax, BS_HORN, BP_BONE, bl_hot(b) ? 2 : 1);
		if (g.a > 0.0) {
			return g;
		}
		if (lp.x > 20.0 && lp.x < h.len && abs(o.y) <= 3.0 && br_chev(vec2(mod(o.x - b.fr * 2.0, 16.0), o.y), 9.0, 3.0)) {
			return vec4(bl_hot(b) ? P.w : P.c, 1.0);
		}
		return bl_warn(h, P, b, false);
	}
	float front = gb_front(h);
	if (b.live) {
		vec4 g = bl_put(h, gb_snap(br_w(h, vec2(front + hw + 16.0, 0.0)) - vec2(0.0, 14.0)), h.ax, BS_HORN, BP_BONE,
				mod(b.fr, 2.0) < 1.0 ? 2 : 0);
		if (g.a > 0.0) {
			return g;
		}
		if (lp.x > 0.0 && lp.x < front - hw && abs(o.y) < floor(hw / PX) && br_speed(o, b.fr, 3.0, 8.0, 14.0, 5.0, 3.0)) {
			return vec4(abs(o.y) < 4.0 ? vec3(1.0) : P.c, 1.0);
		}
		return e4_rim(P, b.sd, h.cell, 1.0);
	}
	vec2 tip = gb_snap(br_w(h, vec2(h.len + hw, 0.0)) - vec2(0.0, 10.0));
	vec4 pw = br_pow(h, tip, 2.0, b.aft, R_IMPACT);
	if (pw.a > 0.0) {
		return pw;
	}
	return br_puffs(h, tip + vec2(0.0, 10.0), 4.0, h.seed, 10.0, 30.0, b.aft, 0.42, R_DUST);
}

// Explosão de Fogo (duas linhas em cruz no jogador): o 大 no cruzamento. No aviso ele pulsa em fantasma azul e as
// chaminhas-piloto acendem pelos braços, do meio para as pontas; no golpe o 大 acende em clarão e as línguas de fogo
// saem pelos quatro braços; no eco, chaminhas que somem.
vec4 bl_blast(Hz h, EPal P, BC b) {
	float half_l = h.len * 0.5;
	float dx = h.lp.x - half_l;
	float sg = dx < 0.0 ? -1.0 : 1.0;
	vec2 mid = gb_snap(br_w(h, vec2(half_l, 0.0)));
	float kk = floor(abs(dx) / 40.0);
	float cx = (kk + 0.5) * 40.0;
	vec2 pilot = gb_snap(br_w(h, vec2(half_l + sg * cx, 0.0)) - vec2(0.0, 4.0));
	if (b.warn) {
		bool hot = bl_hot(b);
		vec4 g = bl_put(h, mid, BR_E, BS_DAI, hot ? BP_FIRE : BP_BLUE, 1); // sempre vazado: o jogador está embaixo
		if (g.a > 0.0) {
			return g;
		}
		if (kk >= 1.0 && cx < half_l - 8.0 && cx < half_l * b.u * 1.3) {
			vec4 f = bl_put(h, pilot, BR_E, bl_sf(b.fr + kk), BP_BLUE, 1);
			if (f.a > 0.0) {
				return f;
			}
		}
		return bl_warn(h, P, b, false);
	}
	if (b.aft >= 0.0) {
		if (kk >= 1.0 && cx < half_l - 8.0 && bayer4(h.cell) >= b.aft / BL_ECHO) {
			return bl_put(h, pilot, BR_E, bl_sf(b.fr + kk), BP_FIRE, 0);
		}
		return vec4(0.0);
	}
	vec4 g = bl_put(h, mid, BR_E, BS_DAI, BP_FIRE, b.f < 1.0 ? 2 : 0);
	if (g.a > 0.0) {
		return g;
	}
	float run = mod(b.fr, 4.0) * 3.0 * PX;
	float k2 = floor((abs(dx) - 30.0 - run) / 52.0);
	float c2 = (k2 + 0.5) * 52.0 + 30.0 + run;
	if (k2 >= 0.0 && c2 < half_l - 6.0) {
		vec4 f = bl_put(h, gb_snap(br_w(h, vec2(half_l + sg * c2, 0.0))), h.ax * sg, bl_fl(b.fr + k2), BP_FIRE, b.f < 1.0 ? 2 : 0);
		if (f.a > 0.0) {
			return f;
		}
	}
	return e4_rim(P, b.sd, h.cell, 1.0);
}

// Onda de Calor (anel que cresce, com abertura; Rei do Vulcão: `king`, com labaredas grandes): o pixel fica vazio? Teste
// só com o raio e o referencial, antes do ângulo e da distância à forma (o anel cobre a tela). Desenha só na saída, na
// faixa atual e, no aviso, nos arcos-fantasma de onde a onda vai passar.
bool bl_heat_idle(Hz h, float r) {
	if (h.tm >= h.tele + h.act) {
		return true;
	}
	if (h.lp.x > 0.0 && abs(h.lp.y) < 12.0) {
		return false;
	}
	if (h.tm < h.tele) {
		float gp = h.reach / 4.0;
		return r > h.len + h.thick * 0.5 + 6.0 && abs(r - floor(r / gp + 0.5) * gp) > PX;
	}
	return abs(r - h.len) > h.thick * 0.5 + 44.0;
}

// No aviso, arcos tracejados azuis marcam por onde a onda passa e as divisas mostram a saída; no golpe, três FIOS de
// calor ondulam dentro da faixa (do laranja ao claro) e as chamas vão na frente; nada no eco.
vec4 bl_heat(Hz h, EPal P, BC b, bool king) {
	float half_t = h.thick * 0.5;
	bool lane = h.lp.x > 0.0 && abs(h.lp.y) < 12.0;
	if (b.warn) {
		bool hot = bl_hot(b);
		if (lane && br_exit(h, 44.0, h.reach, b.fr)) {
			return vec4(P.w, 1.0);
		}
		float gp = h.reach / 4.0;
		float kq = floor(b.r / gp + 0.5);
		if (kq >= 1.0 && kq <= 4.0 && abs(b.r - kq * gp) < PX && abs(b.a) > h.extra && kq / 4.0 <= b.u * 1.4 + 0.1
				&& fract((b.a * b.r + b.fr * 4.0) / 16.0) < 0.5) {
			return vec4(hot ? P.w : P.c, 1.0);
		}
		if (b.r > h.len + half_t + 6.0) {
			return vec4(0.0);
		}
		return bl_warn(h, P, b, false);
	}
	if (lane && br_exit(h, max(h.len - half_t, 20.0), min(h.len + 70.0, h.reach), b.fr)) {
		return vec4(1.0);
	}
	float n = h.len < 90.0 ? 8.0 : (h.len < 200.0 ? 12.0 : 16.0);
	float sec = TAU / n;
	float an = floor(b.a / sec + 0.5) * sec;
	if (abs(an) > h.extra + 0.14 && h.len < h.reach - 6.0) {
		vec2 c = h.o + (h.ax * cos(an) + h.ay * sin(an)) * (h.len + half_t - 6.0);
		vec4 f = bl_put(h, gb_snap(c - vec2(0.0, king ? 20.0 : 8.0)), BR_E, king ? bl_bf(b.fr + an * 5.0) : bl_sf(b.fr + an * 5.0),
				BP_FIRE, b.f < 1.0 ? 2 : 0);
		if (f.a > 0.0) {
			return f;
		}
	}
	if (b.sd < 0.0) {
		float wv = floor(sin(b.a * 14.0 + b.fr * 0.9) * 2.5 + 0.5) * PX;
		float q = b.r - h.len + half_t + wv;
		float band = mod(q, 10.0);
		if (q > 6.0 && q < h.thick - 1.0) {
			if (band < 2.0 * PX) {
				return vec4(BL_RAMP[BP_FIRE * 5 + (q > h.thick * 0.62 ? 2 : (q > h.thick * 0.3 ? 1 : 0))], 1.0);
			}
			if (band < 3.0 * PX) {
				return vec4(BL_INK, 0.9);
			}
		}
	}
	return e4_rim(P, b.sd, h.cell, 1.0);
}

// Galope em Chamas (corda de borda a borda; o corpo está sumido): no aviso o RAPIDASH-fantasma galopa na entrada e as
// divisas correm no rumo da travessia; no golpe ele cruza a faixa em 3 quadros com o rastro de línguas de fogo atrás;
// no eco, ferraduras em brasa e chaminhas ao longo da linha.
vec4 bl_gallop(Hz h, EPal P, BC b) {
	float hw = h.rad * 0.5;
	float x = h.lp.x;
	float y = h.lp.y;
	if (x < -50.0 || x > h.len + 50.0) {
		return vec4(0.0);
	}
	vec2 up = vec2(0.0, 10.0);
	vec2 side = vec2(h.ax.x < 0.0 ? -1.0 : 1.0, 0.0); // o Rapidash aparece de lado, sem girar com a faixa
	if (b.warn) {
		bool hot = bl_hot(b);
		vec4 g = bl_put(h, gb_snap(br_w(h, vec2(40.0, 0.0)) - up), side, mod(b.fr, 4.0) < 2.0 ? BS_HORSE0 : BS_HORSE1,
				hot ? BP_HORSE : BP_BLUE, hot ? 2 : 1);
		if (g.a > 0.0) {
			return g;
		}
		if (abs(y) < hw - 6.0 && x > 90.0 && x < h.len && fract((x + abs(y) - b.fr * 18.0) / 54.0) < 0.06) {
			return vec4(hot ? P.w : P.c, 1.0);
		}
		return bl_warn(h, P, b, false);
	}
	if (b.live) {
		float nf = max(floor(h.act * E4_FPS + 0.5), 1.0);
		float xs = mix(50.0, h.len - 50.0, clamp((b.f + 0.5) / nf, 0.0, 1.0));
		vec4 g = bl_put(h, gb_snap(br_w(h, vec2(xs, 0.0)) - up), side, mod(b.f, 2.0) < 1.0 ? BS_HORSE0 : BS_HORSE1, BP_HORSE,
				b.f < 1.0 ? 2 : 0);
		if (g.a > 0.0) {
			return g;
		}
		float kk = floor((xs - 44.0 - x) / 52.0);
		float cx = xs - 44.0 - (kk + 0.5) * 52.0;
		if (kk >= 0.0 && kk < 7.0 && cx > 10.0) {
			vec4 f = bl_put(h, gb_snap(br_w(h, vec2(cx, 0.0))), -h.ax, bl_fl(b.fr + kk), BP_FIRE, 0);
			if (f.a > 0.0 && bayer4(h.cell) >= kk / 7.0 - 0.15) {
				return f;
			}
		}
		return e4_rim(P, b.sd, h.cell, 1.0);
	}
	float kk = floor(x / 48.0);
	float cx = (kk + 0.5) * 48.0;
	if (x > 0.0 && cx < h.len && bayer4(h.cell) >= b.aft / BL_ECHO) {
		vec2 c = gb_snap(br_w(h, vec2(cx, (mod(kk, 2.0) < 1.0 ? -10.0 : 10.0))));
		vec4 f = bl_put(h, c - vec2(0.0, 10.0), BR_E, bl_sf(b.fr + kk), BP_FIRE, 0);
		if (f.a > 0.0) {
			return f;
		}
		return bl_put(h, c, h.ax, BS_SHOE, BP_FIRE, 0);
	}
	return vec4(0.0);
}

// --- Arcanine ---

// Velocidade Extrema (pista de dano 0; no Rei do Vulcão, `king`, em fogo): no aviso três divisas grandes piscam em
// sequência (>>>) e as PEGADAS-fantasma aparecem até a ponta; na corrida, riscos brancos cheios atrás do corpo e
// divisas residuais; no eco ficam as pegadas (em brasa, com chama, no Rei do Vulcão).
vec4 bl_speed(Hz h, EPal P, BC b, bool king) {
	vec2 lp = h.lp;
	vec2 o = floor(lp / PX + 0.5);
	float hw = h.rad * 0.5;
	float hh = max(floor(hw / PX) - 2.0, 3.0);
	if (lp.x < -10.0 || lp.x > h.len + 20.0) {
		return vec4(0.0);
	}
	float kk = floor(lp.x / 30.0);
	float cx = (kk + 0.5) * 30.0;
	vec2 c = gb_snap(br_w(h, vec2(cx, mod(kk, 2.0) < 1.0 ? -8.0 : 8.0)));
	if (b.warn) {
		bool hot = bl_hot(b);
		float lit = mod(b.fr, 4.0);
		for (int i = 0; i < 3; i++) {
			float t0 = floor((36.0 + 16.0 * float(i)) / PX) + hh;
			if (br_chev(o, t0, hh) || br_chev(o - vec2(1.0, 0.0), t0, hh)) {
				return vec4(float(i) == lit || hot ? P.w : P.c, 1.0);
			}
		}
		if (cx > 100.0 && cx < h.len && cx / h.len < b.u * 1.25) {
			vec4 s = bl_put(h, c, h.ax, BS_PAW, king ? BP_BLUE : BP_BONE, hot ? 2 : 1);
			if (s.a > 0.0) {
				return s;
			}
		}
		return bl_warn(h, P, b, false);
	}
	float front = gb_front(h);
	if (b.live) {
		if (lp.x > 0.0 && lp.x < front - hw * 0.5 && abs(o.y) < hh + 2.0 && br_speed(o, b.fr, 2.0, 9.0, 14.0, 6.0, 5.0)) {
			return vec4(abs(o.y) < 4.0 ? vec3(1.0) : (king ? BL_RAMP[BP_FIRE * 5 + 1] : P.c), 1.0);
		}
		for (int i = 1; i <= 3; i++) {
			float t0 = floor((front - 34.0 * float(i)) / PX);
			if (t0 > 6.0 && br_chev(o, t0, hh)) {
				return vec4(1.0);
			}
		}
		return e4_rim(P, b.sd, h.cell, 1.0);
	}
	if (cx > 0.0 && cx < h.len && bayer4(h.cell) >= b.aft / BL_ECHO) {
		if (king) {
			vec4 f = bl_put(h, c - vec2(0.0, 10.0), BR_E, bl_sf(b.fr + kk), BP_FIRE, 0);
			if (f.a > 0.0) {
				return f;
			}
		}
		return bl_put(h, c, h.ax, BS_PAW, king ? BP_FIRE : BP_BONE, 0);
	}
	return vec4(0.0);
}

// Lança-Chamas (cone que mira, trava e varre): no aviso a chama-piloto azul cresce na boca e os traços do lado para
// onde vai varrer correm pela borda; no golpe o JATO: filas de línguas de fogo que saem da boca e correm para a ponta,
// com o miolo branco perto dela; no eco, fagulhas subindo.
vec4 bl_thrower(Hz h, EPal P, BC b) {
	vec2 lp = h.lp;
	bool locked = b.warn && h.tm > h.tele - h.lock_t;
	if (b.warn) {
		bool hot = locked && mod(b.fr, 2.0) < 1.0;
		vec4 f = bl_put(h, gb_snap(br_w(h, vec2(22.0 + 6.0 * floor(b.u * 3.0), 0.0))), h.ax, bl_fl(b.fr), hot ? BP_FIRE : BP_BLUE,
				hot ? 2 : 1);
		if (f.a > 0.0) {
			return f;
		}
		float rel = b.a * h.spin - h.rad;
		if (rel > 0.02 && rel < 0.07 && b.r > 60.0 && b.r < h.reach && fract((b.r - b.fr * 6.0) / 40.0) < 0.3) {
			return vec4(P.w, 1.0);
		}
		return bl_warn(h, P, b, locked);
	}
	if (b.aft >= 0.0) {
		if (b.sd < -2.0 && grain(h.rel, vec2(0.0, -b.aft * 60.0), 0.22 * (1.0 - b.aft / BL_ECHO), 5.0, false, b.tq) > 0.0) {
			return vec4(BL_RAMP[BP_FIRE * 5 + (bayer4(h.cell) < 0.5 ? 0 : 1)], 1.0);
		}
		return vec4(0.0);
	}
	if (b.sd > 34.0) {
		return vec4(0.0);
	}
	float run = b.f * 7.0 * PX;
	float row = floor(lp.y / 30.0 + 0.5);
	float sh = mod(row, 2.0) * 32.0;
	float kk = floor((lp.x - run - sh) / 64.0);
	float hv = h21(vec2(kk, row) + 3.1);
	vec2 c = vec2((kk + 0.5) * 64.0 + run + sh, row * 30.0 + floor((fract(hv * 7.3) - 0.5) * 4.0) * PX);
	if (c.x > 34.0 && hv < 0.82 && sd_cone(c, h.rad, h.reach) < -10.0 && !br_gone(h, b.sq, 0.3)) {
		vec2 dw = normalize(h.ax * c.x + h.ay * c.y);
		vec4 f = bl_put(h, gb_snap(br_w(h, c)), dw, hv < 0.41 ? BS_FLARE0 : BS_FLARE1, BP_FIRE, b.f < 1.0 ? 2 : 0);
		if (f.a > 0.0) {
			return f;
		}
	}
	// o miolo do jato: uma faixa estreita e clara que ondula e afina até dois terços do alcance (em xadrez: o chão aparece)
	float core = 10.0 * (1.0 - lp.x / (h.reach * 0.66));
	float cy = abs(lp.y + floor(sin(lp.x * 0.07 - b.fr * 1.3) * 2.0 + 0.5) * PX);
	if (lp.x > 6.0 && core > 0.0 && cy < core && bayer2(h.cell) < 0.5 && !br_gone(h, b.sq, 0.3)) {
		return vec4(cy < core * 0.45 ? vec3(1.0) : BL_RAMP[BP_FIRE * 5 + 1], 1.0);
	}
	return e4_rim(P, b.sd, h.cell, 1.0);
}

// Erupção (círculos no jogador, em sequência; Rei do Vulcão: `king`, com a coroa): no aviso o CONE do vulcão brota do
// chão em fantasma azul; no golpe a coluna de fogo sobe em três labaredas empilhadas e as bombas de lava saltam; no
// eco, o cone some em pontilhado, com fumaça.
vec4 bl_erupt(Hz h, EPal P, BC b, bool king) {
	vec2 base = gb_snap(h.o);
	vec2 mc = base - vec2(0.0, 12.0);
	if (b.warn) {
		bool hot = bl_hot(b);
		float sink = floor((1.0 - b.u) * 3.0) * 3.0 * PX;
		if (h.cw.y < base.y + 20.0) {
			vec4 m = bl_put(h, mc + vec2(0.0, sink), BR_E, BS_MOUND, hot ? BP_FIRE : BP_BLUE, 1); // sempre vazado: o jogador está embaixo
			if (m.a > 0.0) {
				return m;
			}
		}
		if (king) {
			vec4 k = bl_put(h, mc - vec2(0.0, 40.0 + (mod(b.fr, 4.0) < 2.0 ? PX : 0.0)), BR_E, BS_CROWN, BP_GOLD, 0);
			if (k.a > 0.0) {
				return k;
			}
		}
		return bl_warn(h, P, b, false);
	}
	if (b.live || b.aft < 0.15) {
		float top = b.f < 1.0 ? 1.0 : (b.f < 2.0 ? 2.0 : 3.0);
		float k = floor((base.y - 8.0 - h.cw.y) / 40.0);
		if (k >= 0.0 && k < top) {
			vec4 f = bl_put(h, base - vec2(mod(k + b.fr, 2.0) < 1.0 ? -4.0 : 4.0, 28.0 + k * 40.0), BR_E, bl_bf(b.fr + k), BP_FIRE,
					b.f < 1.0 ? 2 : 0);
			if (f.a > 0.0) {
				return f;
			}
		}
		if (king) {
			vec4 kc = bl_put(h, base - vec2(0.0, 20.0 + top * 40.0), BR_E, BS_CROWN, BP_GOLD, 0);
			if (kc.a > 0.0) {
				return kc;
			}
		}
	}
	if (b.aft < 0.0 || bayer4(h.cell) >= b.aft / BL_ECHO) {
		vec4 m = bl_put(h, mc, BR_E, BS_MOUND, BP_ROCK, 0);
		if (m.a > 0.0) {
			return m;
		}
	}
	vec4 db = br_debris(h, h.o, 6.0, h.seed, h.rad * 1.05, b.sq, 0.5, R_FIRE);
	if (db.a > 0.0) {
		return db;
	}
	if (b.live) {
		return e4_rim(P, b.sd, h.cell, 1.0);
	}
	return br_puffs(h, h.o - vec2(0.0, 16.0), 4.0, h.seed, 8.0, 30.0, b.aft, 0.42, R_DUST);
}

// Inferno, os setores (três quartos da arena): um campo de LABAREDAS numa grade larga, com o chão aparecendo entre
// elas. No aviso, as labaredas em fantasma azul, ralo e depois firme; no golpe, as labaredas grandes em clarão e fogo; no eco, chaminhas
// que somem. Uma leitura do atlas por pixel.
vec4 bl_inferno(Hz h, EPal P, BC b) {
	if (b.sd > 36.0) {
		return vec4(0.0);
	}
	// Grade de 84 px presa ao centro da arena (a mesma nos três setores): um sorteio por célula; a labareda só existe se o
	// pé dela está dentro do setor.
	vec2 id = floor(h.rel / 84.0);
	float hv = h21(id + 3.0);
	vec2 cr = (id + 0.3 + 0.4 * vec2(fract(hv * 17.0), fract(hv * 31.0))) * 84.0;
	if (hv < 0.74 && sd_cone(vec2(dot(cr, h.ax), dot(cr, h.ay)), h.rad, h.reach) < -1.0) {
		vec2 at = gb_snap(h.o + cr);
		float fr = b.fr + floor(hv * 5.0);
		vec4 f = vec4(0.0);
		if (b.warn) {
			bool hot = bl_hot(b);
			f = bl_put(h, at - vec2(0.0, 18.0), BR_E, bl_bf(fr), hot ? BP_FIRE : BP_BLUE, hot ? 2 : (b.u < 0.5 ? 3 : 1));
		} else if (b.live) {
			f = bl_put(h, at - vec2(0.0, 18.0), BR_E, bl_bf(fr), BP_FIRE, b.f < 1.0 ? 2 : 0);
		} else if (bayer4(h.cell) >= b.aft / BL_ECHO) {
			f = bl_put(h, at - vec2(0.0, 6.0), BR_E, bl_sf(fr), BP_FIRE, 0);
		}
		if (f.a > 0.0) {
			return f;
		}
	}
	if (b.warn) {
		return bl_warn(h, P, b, false);
	}
	return b.live ? e4_rim(P, b.sd, h.cell, 1.0) : vec4(0.0);
}

// Inferno, o aro que fecha (anel do tamanho da arena, com a saída no setor que ficou livre): o pixel fica vazio? Só com o
// raio e o referencial, antes do ângulo e da distância à forma.
bool bl_ring_idle(Hz h, float r) {
	if (h.tm >= h.tele + h.act) {
		return true;
	}
	if (h.lp.x > 0.0 && abs(h.lp.y) < 12.0 && r > h.len - 80.0) {
		return false;
	}
	return abs(r - h.len) > h.thick * 0.5 + 34.0;
}

// CHAMAS em roda na faixa do anel (azuis no aviso, na borda da arena) e as divisas claras na saída.
vec4 bl_ring(Hz h, EPal P, BC b) {
	bool hot = b.warn && bl_hot(b);
	if (h.lp.x > 0.0 && abs(h.lp.y) < 12.0 && br_exit(h, max(h.len - 76.0, 20.0), h.len + 30.0, b.fr)) {
		return vec4(1.0);
	}
	float n = h.len > 250.0 ? 56.0 : (h.len > 130.0 ? 32.0 : 16.0);
	float sec = TAU / n;
	float an = floor(b.a / sec + 0.5) * sec;
	if (abs(an) > h.extra + sec * 0.5) {
		vec2 c = h.o + (h.ax * cos(an) + h.ay * sin(an)) * h.len;
		vec4 f = bl_put(h, gb_snap(c - vec2(0.0, 8.0)), BR_E, bl_sf(b.fr + floor(an * 9.0)), b.warn && !hot ? BP_BLUE : BP_FIRE,
				b.warn ? (hot ? 2 : 1) : 0);
		if (f.a > 0.0) {
			return f;
		}
	}
	if (b.warn) {
		return bl_warn(h, P, b, false);
	}
	return e4_rim(P, b.sd, h.cell, 1.0);
}

vec4 gym_blaine(Hz h, int n) {
	float r = length(h.lp);
	if (h.kind == K_RING) {
		if (r > max(h.len, h.reach) + h.thick * 0.5 + 44.0) {
			return vec4(0.0); // anéis: o quad é quadrado e nenhum desenho passa do raio maior
		}
		if (n == BL_RING ? bl_ring_idle(h, r) : bl_heat_idle(h, r)) {
			return vec4(0.0);
		}
	} else if (n == BL_INFERNO && (r > h.reach + 36.0 || h.tm >= h.tele + h.act + BL_ECHO
			|| abs(h.lp.y) * 0.7 - h.lp.x * 0.74 > 40.0)) {
		return vec4(0.0); // setores do Inferno (3/4 da tela): fora do raio ou longe da cunha (meio-ângulo de ~46°), antes do resto
	}
	EPal P = bl_pal(n == BL_STOMP || n == BL_HORN || n == BL_SPEED ? 1 : 0);
	BC b = e4_bc(h, r);
	if (n == BL_EMBER) {
		return bl_ember(h, P, b);
	}
	if (n == BL_FANG) {
		return bl_fang(h, P, b);
	}
	if (n == BL_POOL) {
		return bl_pool(h, b);
	}
	if (n == BL_WHEEL) {
		return bl_wheel(h, P, b);
	}
	if (n == BL_HOWL) {
		return bl_howl(h, b);
	}
	if (n == BL_CHARGE) {
		return bl_charge(h, P, b);
	}
	if (n == BL_STOMP) {
		return bl_stomp(h, P, b);
	}
	if (n == BL_SPIN) {
		return bl_spin(h, P, b);
	}
	if (n == BL_HORN) {
		return bl_horn(h, P, b);
	}
	if (n == BL_BLAST) {
		return bl_blast(h, P, b);
	}
	if (n == BL_HEAT || n == BL_KNOVA) {
		return bl_heat(h, P, b, n == BL_KNOVA);
	}
	if (n == BL_GALLOP) {
		return bl_gallop(h, P, b);
	}
	if (n == BL_SPEED || n == BL_KDASH) {
		return bl_speed(h, P, b, n == BL_KDASH);
	}
	if (n == BL_THROWER) {
		return bl_thrower(h, P, b);
	}
	if (n == BL_ERUPT || n == BL_KERUPT) {
		return bl_erupt(h, P, b, n == BL_KERUPT);
	}
	if (n == BL_INFERNO) {
		return bl_inferno(h, P, b);
	}
	if (n == BL_RING) {
		return bl_ring(h, P, b);
	}
	return sk_basic(h);
}
