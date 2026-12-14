// Skins dos golpes do Brock (plano 2026-12-14-lideres-padrao-elite, fatia B1v), no padrão que o dono aprovou no Bruno
// (plano 2026-12-12 §17). Incluído por shaders/gym_hazard_brock.gdshader depois de elite_common e elite_bruno: as peças
// do Bruno (br_put, br_boulder, br_cage, br_quake, br_warn, poeira, cratera, estrela de impacto) servem aqui sem cópia.
// A ordem GB_* é a de GymMon.E4_SKINS[GymMon.BROCK] (n = skin − SK_E4_0 − 4 × E4_PER_STAGE).
//
// Cada golpe é um DESENHO reconhecível em três tempos (aviso com o que vem, golpe, eco), na grade de arte (PX = 2), a 12
// quadros por segundo, sem área cheia:
//   Geodude  — Rolamento: a pedra-fantasma rola pela pista e o corpo abre um sulco com torrões e poeira;
//              Arremesso de Pedra: o braço de pedra arma, a pedra sai da mão em arco e cai sobre a sombra;
//              Magnitude: os dois punhos descem no chão e levantam a onda de entulho.
//   Onix     — Tumba de Rochas: muralha que cai pedra a pedra e pedregulhos dentro (peças do Bruno);
//              Constrição: o corpo em gomos, com a CABEÇA na frente do giro e a cauda atrás, apertando;
//              Paciência: as pedras juntam em volta do corpo encolhido e estouram num anel de pedregulhos.
//   Kabutops — Foice Cruzada: duas foices erguidas e dois cortes em meia-lua que se cruzam;
//              Jato d'Água: as foices à frente, a proa d'água e a esteira de espuma;
//              Deslize de Pedras: pedregulhos que rolam de lado (peça do Bruno); giro da Dança das Foices: as duas
//              foices dão a volta inteira, com rastro em arco.
// O atlas (assets/vfx/gym_brock_motifs.png, tools/make_gym_brock_motifs.py) repete as células do Bruno e acrescenta as GS_*.

const int GB_THROW = 0;
const int GB_MAGNITUDE = 1;
const int GB_CAGE = 2;
const int GB_TOMB = 3;
const int GB_BIND = 4;
const int GB_BIDE = 5;
const int GB_SCISSOR = 6;
const int GB_SLIDE = 7;
const int GB_SPIN = 8;
const int GB_ROLL = 9;
const int GB_JET = 10;
const int GB_CHARGE = 11;

const int GS_ARM = 35;
const int GS_HEAD = 36;
const int GS_SCYTHE = 37;
const int GS_SLASH = 38;
const int GS_DROP = 39;
const int GS_SPLASH0 = 40;
const int GS_SPLASH1 = 41;
const int GS_BOW = 42;
const int GS_SCYTHE_S = 43; // a foice no tamanho do corpo (Jato d'Água: vai na frente do Kabutops sem tapá-lo)

const vec3 GB_O = vec3(0.090, 0.078, 0.071); // contorno
const vec3 GB_D = vec3(0.345, 0.310, 0.275); // pedra escura
const vec3 GB_M = vec3(0.780, 0.737, 0.655); // poeira
const vec3 GB_C = vec3(0.839, 0.698, 0.361); // #d6b25c areia (a cor do ginásio de Pewter)
const vec3 GB_W = vec3(1.0, 0.957, 0.780); // impacto

// Paleta do aviso por tipo do golpe: 0 pedra e terra, 1 água, 2 inseto (Foice Cruzada).
EPal gb_pal(int ty) {
	EPal P;
	P.o = GB_O;
	P.d = GB_D;
	P.m = GB_M;
	P.c = GB_C;
	P.w = GB_W;
	P.a1 = vec3(0.24, 0.56, 0.90);
	P.a2 = vec3(0.62, 0.84, 1.0);
	if (ty == 1) {
		P.o = vec3(0.04, 0.09, 0.20);
		P.d = vec3(0.10, 0.32, 0.62);
		P.m = vec3(0.62, 0.84, 1.0);
		P.c = vec3(0.24, 0.56, 0.90);
		P.w = vec3(0.90, 0.97, 1.0);
	} else if (ty == 2) {
		P.d = vec3(0.30, 0.40, 0.14);
		P.m = vec3(0.86, 0.92, 0.66);
		P.c = vec3(0.72, 0.86, 0.36);
		P.w = vec3(0.96, 1.0, 0.82);
	}
	return P;
}

// Motivo `id` (célula exata do atlas) em `c`, apontado para `dir`; `flip` espelha de través (o par de foices).
vec4 gb_put(Hz h, vec2 c, vec2 dir, int id, int rp, int mode, bool flip) {
	return br_ink(h, e4_spr_raw(h, c, dir, id, flip), rp, mode);
}

// Motivo-fantasma mais firme que o modo 1 do Bruno (para o que corre pela pista no aviso): contorno inteiro e miolo
// em xadrez, com o chão aparecendo.
vec4 gb_ghost(Hz h, int ix, int rp) {
	if (ix == 0) {
		return vec4(0.0);
	}
	if (ix == 1) {
		return vec4(GB_O, 1.0);
	}
	return bayer2(h.cell) < 0.5 ? vec4(BR_RAMP[rp * 3 + clamp(ix - 2, 0, 2)], 1.0) : vec4(0.0);
}

// Ponto preso à grade de arte.
vec2 gb_snap(vec2 p) {
	return floor(p / PX) * PX;
}

// --- Geodude ---

// Arremesso de Pedra (círculos no jogador; o quad vai do corpo ao alvo: `ax` aponta do Geodude para o círculo e `len` é
// a distância). No aviso, o BRAÇO de pedra arma para trás com a pedra na mão, lança, e a pedra voa em arco até a
// sombra que cresce no alvo; no golpe crava, racha e deixa cratera e entulho (br_boulder).
vec4 gb_throw(Hz h, EPal P, BC b) {
	if (!b.warn) {
		if (b.r > h.rad * 1.3 + 70.0) {
			return vec4(0.0);
		}
		return br_boulder(h, P, b, vec2(0.0), false);
	}
	// Cada pedra tem a sua vez (saem com 0,14 s de diferença = ARM do aviso): o braço de trás arma com a pedra na mão e
	// solta; enquanto o da frente termina o lance, o de trás já arma a pedra seguinte.
	const float HOLD = 0.45;
	const float ARM = 0.187;
	float fwd = h.ax.x < 0.0 ? -1.0 : 1.0;
	vec2 sh = h.o - h.ax * h.len + (b.u < HOLD ? vec2(-fwd * 8.0, -24.0) : vec2(fwd * 12.0, -20.0));
	vec2 rest = h.o - vec2(0.0, 14.0);
	bool mine = b.u >= HOLD - ARM && b.u < HOLD + ARM;
	vec2 ad = b.u < HOLD ? br_rot(vec2(0.0, -1.0), -fwd * (0.3 + 0.7 * floor((b.u - HOLD + ARM) / ARM * 3.0) / 3.0)) : normalize(h.ax + vec2(0.0, -0.35));
	vec2 hand = sh + ad * 38.0;
	if (b.u >= HOLD) {
		// a pedra no ar, girando, crescendo até o tamanho em que cai
		float q = (b.u - HOLD) / (1.0 - HOLD);
		vec2 p = mix(hand + ad * 14.0, rest, q) - vec2(0.0, sin(q * PI) * 64.0);
		float turn = mod(b.fr, 4.0);
		vec2 rd = turn < 1.0 ? vec2(1.0, 0.0) : (turn < 2.0 ? vec2(0.0, 1.0) : (turn < 3.0 ? vec2(-1.0, 0.0) : vec2(0.0, -1.0)));
		vec4 s = br_put(h, gb_snap(p), rd, S_ROCK_L, q < 0.35 ? 1.0 : 2.0, R_STONE, 0);
		if (s.a > 0.0) {
			return s;
		}
	}
	if (mine && b.r > h.len - 120.0) {
		if (b.u < HOLD) {
			vec4 s = br_put(h, gb_snap(hand + ad * 14.0), BR_E, S_ROCK_L, 1.0, R_STONE, 0);
			if (s.a > 0.0) {
				return s;
			}
		}
		vec4 a = gb_put(h, gb_snap(sh + ad * 22.0), ad, GS_ARM, R_STONE, b.u >= HOLD && b.u < HOLD + 0.06 ? 2 : 0, false);
		if (a.a > 0.0) {
			return a;
		}
	}
	if (b.r > h.rad + 12.0) {
		return vec4(0.0);
	}
	if (br_shadow(h, h.o, h.rad * (0.3 + 0.6 * b.u), 0.22 + 0.33 * b.u)) {
		return vec4(GB_O, 0.75);
	}
	return br_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, false);
}

// Magnitude (anel com abertura saindo do corpo): no aviso, os dois PUNHOS de pedra erguidos dos lados do corpo descem
// com a sombra crescendo, e as rachaduras correm até o alcance; no golpe os punhos cravam (estrelas, crateras) e sai a
// onda de entulho (br_quake); os punhos e as crateras ficam no eco.
vec4 gb_magnitude(Hz h, EPal P, BC b) {
	if (b.r < 90.0 && b.aft < 0.3) {
		float side = h.rel.x < 0.0 ? -1.0 : 1.0;
		vec2 gp = h.o + vec2(side * 38.0, 20.0);
		float lift = b.warn ? floor((1.0 - b.u * b.u) * 20.0) * PX + 6.0 : 0.0;
		bool flash = b.warn ? (b.u > 0.78 && mod(b.fr, 2.0) < 1.0) : b.f < 1.0;
		vec4 f = br_put(h, gp - vec2(0.0, 24.0 + lift), vec2(0.0, 1.0), S_FIST, 1.0, R_STONE, flash ? 2 : 0);
		if (f.a > 0.0) {
			return f;
		}
		if (b.warn) {
			if (br_shadow(h, gp, 10.0 + 10.0 * b.u, 0.3 + 0.3 * b.u)) {
				return vec4(GB_O, 0.75);
			}
		} else {
			vec4 pw = br_pow(h, gp, 2.0, b.sq, R_IMPACT);
			if (pw.a > 0.0) {
				return pw;
			}
			vec4 db = br_debris(h, gp, 4.0, h.seed + side, 44.0, b.sq, 0.45, R_EARTH);
			if (db.a > 0.0) {
				return db;
			}
			vec4 cr = br_put(h, gp, BR_E, S_CRATER, 2.0, R_EARTH, 0);
			if (cr.a > 0.0 && (b.aft < 0.0 || bayer4(h.cell) > b.aft / 0.3)) {
				return cr;
			}
		}
	}
	if (br_quake_idle(h, b.r)) {
		return vec4(0.0);
	}
	return br_quake(h, P, b);
}

// --- Onix ---

// Constrição (anel que fecha com a abertura girando): o CORPO do Onix. Gomos de pedra em corrente, a cabeça com o chifre
// na ponta que avança (a borda da abertura que vem atrás dela) e a ponta da cauda na outra; divisas na abertura mostram
// para onde ela gira. No aviso o corpo é fantasma no raio de fora; no golpe aperta, tremendo; no fim desmancha em poeira.
vec4 gb_bind(Hz h, EPal P, BC b) {
	float R = h.len;
	float s = h.spin < 0.0 ? -1.0 : 1.0;
	if (abs(b.r - R) > h.thick * 0.5 + 44.0) {
		return b.warn ? br_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, false) : vec4(0.0);
	}
	if (b.aft >= 0.0) {
		float kd = floor(b.a * R / 44.0 + 0.5);
		float ad = kd * 44.0 / max(R, 1.0);
		return br_put(h, br_w(h, R * vec2(cos(ad), sin(ad))) - vec2(0.0, b.aft * 20.0), BR_E, b.aft < 0.15 ? S_DUST0 : (b.aft < 0.3 ? S_DUST1 : S_DUST2), 1.0, R_DUST, 0);
	}
	int mode = b.warn ? 1 : 0;
	if (abs(b.a) * b.r < 90.0 + h.extra * R) {
		// cabeça (na frente do giro) e cauda (atrás)
		float ha = -s * h.extra;
		vec2 ht = vec2(-sin(ha), cos(ha)) * s;
		vec2 hd = h.ax * ht.x + h.ay * ht.y;
		vec2 hc = br_w(h, R * vec2(cos(ha), sin(ha))) + hd * 12.0;
		vec2 shake = (!b.warn && mod(b.fr, 4.0) < 1.0) ? vec2(0.0, -PX) : vec2(0.0);
		vec4 hs = gb_put(h, hc + shake, hd, GS_HEAD, R_STONE, mode, hd.x < -0.01);
		if (hs.a > 0.0) {
			return hs;
		}
		float ta = s * h.extra;
		vec2 tt = vec2(-sin(ta), cos(ta)) * -s;
		vec2 td = h.ax * tt.x + h.ay * tt.y;
		vec4 ts = br_put(h, br_w(h, R * vec2(cos(ta), sin(ta))) + td * 4.0, td, S_TAIL, 1.0, R_STONE, mode);
		if (ts.a > 0.0) {
			return ts;
		}
		// divisas no meio da abertura: para onde ela gira
		vec2 o = e4_rot_off(h.cw, br_w(h, vec2(R, 0.0)), h.ay * s);
		if (br_chev(o, 3.0 + mod(b.fr, 3.0), 4.0) || br_chev(o, -3.0 + mod(b.fr, 3.0), 4.0)) {
			return vec4(b.warn ? P.c : P.w, 1.0);
		}
	}
	float sp = 30.0;
	float kk = floor(b.a * R / sp + 0.5);
	float ak = kk * sp / max(R, 1.0);
	if (abs(ak) > h.extra + 30.0 / max(R, 1.0)) {
		vec2 shake = (!b.warn && mod(b.fr + kk, 4.0) < 1.0) ? vec2(0.0, -PX) : vec2(0.0);
		vec4 ch = br_put(h, br_w(h, R * vec2(cos(ak), sin(ak))) + shake, BR_E, S_SEG, 1.0, R_STONE, mode);
		if (ch.a > 0.0) {
			return ch;
		}
	}
	if (b.warn) {
		return br_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, false);
	}
	vec4 rim = e4_rim(P, b.sd, h.cell, 1.0);
	if (rim.a > 0.0) {
		return rim;
	}
	// riscos de aperto por dentro do corpo
	vec2 po = vec2(floor(b.a * R / PX), floor((R - b.r) / PX));
	if (b.r < R - h.thick * 0.5 && b.r > R - h.thick * 0.5 - 22.0 && br_speed(vec2(po.y, po.x), b.fr, 6.0, 4.0, 9.0, 1.0, 6.0)) {
		return vec4(P.m, 0.9);
	}
	return vec4(0.0);
}

// Paciência, o canal (círculo de dano 0 em volta do corpo, só desenho: não tem contorno de aviso porque não fere): as
// PEDRAS saem do chão uma a uma, sobem e giram em volta do Onix encolhido. O estouro (gb_bide) continua daqui.
vec4 gb_charge(Hz h, BC b) {
	if (!b.warn || b.r > h.rad + 44.0) {
		return vec4(0.0);
	}
	vec2 d = (h.cw - h.o) * vec2(1.0, 1.6) + vec2(0.0, 16.0);
	float sec = TAU / 8.0;
	float a0 = b.fr * 0.13;
	float kk = floor((ang(d) - a0) / sec + 0.5);
	float an = a0 + kk * sec;
	float idx = mod(kk + 800.0, 8.0);
	float due = idx / 10.0;
	if (b.u < due) {
		return vec4(0.0);
	}
	float age = (b.u - due) * h.tele;
	vec2 base = h.o + vec2(cos(an), sin(an) / 1.6) * h.rad;
	float up = floor(min(1.0, age / 0.5) * 5.0) * PX + (mod(b.fr + idx, 4.0) < 2.0 ? PX : 0.0);
	vec4 s = br_put(h, gb_snap(base - vec2(0.0, up)), BR_E, mod(kk, 2.0) < 1.0 ? S_ROCK_M : S_ROCK_L, 1.0, R_STONE, age < 0.09 ? 2 : 0);
	if (s.a > 0.0) {
		return s;
	}
	if (age < 0.36) {
		vec4 pf = br_put(h, base + vec2(0.0, 8.0), BR_E, age < 0.18 ? S_DUST0 : S_DUST1, 1.0, R_DUST, 0);
		if (pf.a > 0.0) {
			return pf;
		}
	}
	if (br_shadow(h, base + vec2(0.0, 10.0), 9.0, 0.4)) {
		return vec4(GB_O, 0.7);
	}
	return vec4(0.0);
}

// Paciência, o estouro (anel que sai do corpo depois do canal): no aviso, as pedras que subiram no canal giram em volta
// do corpo, cada vez mais perto, e as rachaduras marcam o alcance; no golpe, a estrela grande no centro e o anel de
// PEDREGULHOS que voam para fora rolando, com riscos atrás; depois, poeira e a cratera.
vec4 gb_bide(Hz h, EPal P, BC b) {
	float R = h.len;
	if (br_exit(h, 30.0, h.reach + h.thick * 0.5, b.fr) && b.aft < 0.0) {
		return vec4(b.warn ? P.c : P.w, 1.0);
	}
	if (b.warn) {
		if (b.r < 110.0) {
			vec2 d = (h.cw - h.o) * vec2(1.0, 1.6);
			float sec = TAU / 8.0;
			float a0 = b.fr * 0.26;
			float kk = floor((ang(d) - a0) / sec + 0.5);
			float an = a0 + kk * sec;
			float rr = mix(84.0, 34.0, b.u);
			float hop = mod(b.fr + kk, 3.0) < 1.0 ? PX * 2.0 : 0.0;
			vec4 s = br_put(h, gb_snap(h.o + vec2(cos(an), sin(an) / 1.6) * rr - vec2(0.0, 8.0 + hop)), BR_E, mod(kk, 2.0) < 1.0 ? S_ROCK_M : S_ROCK_L, 1.0, R_STONE,
					b.u > 0.78 && mod(b.fr, 2.0) < 1.0 ? 2 : 0);
			if (s.a > 0.0) {
				return s;
			}
		}
		vec4 acc = br_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, false);
		if (acc.a > 0.0) {
			return acc;
		}
		if (abs(b.a) > h.extra) {
			if (abs(b.r - h.reach) < 1.0 && fract((h.cell.x + h.cell.y) / 6.0) < 0.5) {
				return vec4(P.d, 0.9);
			}
			float c = b.r > h.reach * b.u - BR_QUAKE_RUN ? br_rays(b.r, b.a, 11.0, h.reach * b.u, 2.1, h.extra + 0.1) : 0.0;
			if (c > 0.5) {
				return c < 1.5 ? vec4(P.o, 0.95) : vec4(P.c, 0.95);
			}
		}
		return acc;
	}
	if (b.aft >= 0.0) {
		if (b.r < 70.0) {
			return br_crater(h, h.o, 3.0, b.aft, 0.45);
		}
		if (abs(b.r - h.reach) > 50.0 || abs(b.a) < h.extra + 0.05) {
			return vec4(0.0);
		}
		float kd = floor(b.a * h.reach / 52.0 + 0.5);
		float ad = kd * 52.0 / h.reach;
		return br_put(h, br_w(h, h.reach * vec2(cos(ad), sin(ad))) - vec2(0.0, b.aft * 20.0), BR_E, b.aft < 0.15 ? S_DUST0 : (b.aft < 0.3 ? S_DUST1 : S_DUST2), 1.0, R_DUST, 0);
	}
	if (b.r < 90.0) {
		vec4 pw = br_pow(h, h.o, 3.0, b.sq, R_IMPACT);
		if (pw.a > 0.0) {
			return pw;
		}
		vec4 cr = br_put(h, h.o, BR_E, S_CRATER, 3.0, R_EARTH, 0);
		if (cr.a > 0.0) {
			return cr;
		}
	}
	float behind = R - b.r;
	if (behind > 70.0 || behind < -h.thick * 0.5 - 30.0) {
		return vec4(0.0);
	}
	if (abs(b.a) > h.extra + 0.04) {
		float sp = 46.0;
		float kk = floor(b.a * R / sp + 0.5);
		float ak = kk * sp / max(R, 1.0);
		float turn = mod(b.fr + kk, 4.0);
		vec2 rd = turn < 1.0 ? vec2(1.0, 0.0) : (turn < 2.0 ? vec2(0.0, 1.0) : (turn < 3.0 ? vec2(-1.0, 0.0) : vec2(0.0, -1.0)));
		vec4 s = br_put(h, br_w(h, R * vec2(cos(ak), sin(ak))), rd, S_ROCK_L, 1.0, R_STONE, b.f < 1.0 ? 2 : 0);
		if (s.a > 0.0) {
			return s;
		}
		// riscos atrás de cada pedregulho
		vec2 po = vec2(floor(behind / PX), floor((b.a - ak) * R / PX + 0.5));
		if (behind > 22.0 && behind < 64.0 && abs(po.y) < 8.0 && br_speed(vec2(-po.x, po.y), b.fr, 4.0, 6.0, 11.0, 4.0, kk)) {
			return vec4(abs(po.y) < 3.0 ? GB_W : GB_M, 1.0);
		}
	}
	return e4_rim(P, b.sd, h.cell, 1.0);
}

// --- Kabutops ---

// Foice Cruzada (duas linhas em X no jogador): em cada linha, a FOICE erguida no começo, recuando e piscando; no golpe
// ela corta a faixa em três quadros, com a meia-lua do corte na frente e o talho claro atrás; a estrela abre no
// cruzamento; o talho some em pontilhado.
vec4 gb_scissor(Hz h, EPal P, BC b) {
	vec2 lp = h.lp;
	vec2 o = vec2(floor(lp.x / PX + 0.5), floor(lp.y / PX + 0.5));
	vec2 mid = br_w(h, vec2(h.len * 0.5, 0.0));
	bool flip = h.ax.x < -0.01;
	if (b.warn) {
		float back = 8.0 * floor(b.u * 3.0) / 3.0 + (mod(b.fr, 6.0) < 3.0 ? 0.0 : 2.0);
		vec4 f = gb_put(h, br_w(h, vec2(4.0 - back, 0.0)) - vec2(0.0, 10.0), h.ax, GS_SCYTHE, R_STEEL, b.u > 0.78 && mod(b.fr, 2.0) < 1.0 ? 2 : 0, flip);
		if (f.a > 0.0) {
			return f;
		}
		vec2 mo = art_off(h.cw, mid);
		if ((abs(mo.x) == abs(mo.y) || abs(abs(mo.x) - abs(mo.y)) == 1.0) && abs(mo.x) <= 6.0 && abs(mo.y) <= 6.0) {
			return vec4(b.u > 0.72 && mod(b.fr, 2.0) < 1.0 ? P.w : P.c, 1.0);
		}
		// meias-luas pequenas correndo pelo eixo: por onde a lâmina passa
		float ph = mod(o.x - b.fr * 2.0, 14.0);
		if (lp.x > 40.0 && lp.x < h.len && ph < 4.0 && abs(abs(o.y) - (3.0 - ph)) < 0.5 && abs(o.y) <= 3.0) {
			return vec4(P.c, 1.0);
		}
		return br_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, false);
	}
	float hx = h.len * (b.live ? min(1.0, (b.f + 1.0) / 3.0) : 1.0);
	if (b.live || b.aft < 0.09) {
		vec4 sl = gb_put(h, br_w(h, vec2(hx - 6.0, 0.0)), h.ax, GS_SLASH, R_STEEL, 0, false);
		if (sl.a > 0.0) {
			return sl;
		}
		vec4 f = gb_put(h, br_w(h, vec2(hx - 40.0, 0.0)) - vec2(0.0, 6.0), h.ax, GS_SCYTHE, R_STEEL, b.f < 1.0 ? 2 : 0, flip);
		if (f.a > 0.0) {
			return f;
		}
	}
	vec4 pw = br_pow(h, mid, 2.0, b.sq - 1.0 / E4_FPS, R_IMPACT);
	if (pw.a > 0.0) {
		return pw;
	}
	// talho: afina para o começo, miolo branco, borda na cor do golpe
	float fade = b.live ? 1.0 : clamp(1.0 - b.aft / 0.4, 0.0, 1.0);
	float q = lp.x / max(hx, 1.0);
	if (q > 0.0 && q < 1.0 && abs(o.y) < 6.0 * q + 1.0) {
		if (abs(o.y) < 2.0 * q + 0.5) {
			return fade > 0.5 || bayer4(h.cell) < fade * 2.0 ? vec4(1.0) : vec4(0.0);
		}
		if (bayer4(h.cell) < q * fade) {
			return vec4(P.c, 1.0);
		}
	}
	return br_base(h, P, b, false);
}

// Giro da Dança das Foices (círculo no corpo): as duas FOICES abertas dos lados do corpo. No aviso recuam devagar; no
// golpe dão a volta inteira, cada uma com o rastro em arco, e as estrelas abrem onde param; depois, poeira na borda.
vec4 gb_spin(Hz h, EPal P, BC b) {
	float R = h.rad;
	if (b.r > R + 40.0) {
		return vec4(0.0);
	}
	if (b.aft >= 0.09) {
		return br_puffs(h, h.o, 8.0, h.seed, R * 0.75, R * 1.05, b.aft - 0.09, 0.36, R_DUST);
	}
	float head = b.warn ? -1.2 * floor(b.u * 6.0) / 6.0 : -1.2 + TAU * min(1.0, (b.f + 1.0) / max(1.0, floor(h.act * E4_FPS + 0.5)));
	for (int k = 0; k < 2; k++) {
		float hk = head + float(k) * PI;
		vec2 rd = vec2(cos(hk), sin(hk));
		vec2 td = vec2(-rd.y, rd.x);
		vec4 f = gb_put(h, h.o + rd * (R - 30.0), td, GS_SCYTHE, R_STEEL, (b.warn ? b.u > 0.78 && mod(b.fr, 2.0) < 1.0 : b.f < 1.0) ? 2 : 0, true);
		if (f.a > 0.0) {
			return f;
		}
		if (!b.warn && b.r > 20.0) {
			float rel = mod(hk - b.a, TAU);
			vec4 sw = br_swoosh(h, -rel, b.r, -min(2.6, 1.0 + b.f), 0.0, R, R * 0.4, P.c, b.live ? 1.0 : 0.5);
			if (sw.a > 0.0) {
				return sw;
			}
		}
		vec4 pw = br_pow(h, h.o + rd * (R - 8.0), 1.0, b.sq - h.act + 2.0 / E4_FPS, R_IMPACT);
		if (pw.a > 0.0) {
			return pw;
		}
	}
	if (b.warn) {
		// arco tracejado por onde as foices passam
		if (abs(b.r - (R - 14.0)) < 1.0 && fract(b.a * b.r / 12.0 - b.fr * 0.25) < 0.5) {
			return vec4(P.m, 0.9);
		}
	}
	return br_base(h, P, b, false);
}

// --- Pistas das investidas (linha de dano 0: só desenho; quem fere é o corpo, na mesma faixa) ---

// Quanto da pista o corpo já correu (px), pelo relógio contínuo (o desenho anda junto com o corpo).
float gb_front(Hz h) {
	return h.len * clamp((h.tm - h.tele) / max(h.act, 0.01), 0.0, 1.0);
}

// Rolamento (Geodude): no aviso, a PEDRA-fantasma rola pela pista, de novo e de novo, e as divisas correm; no golpe o
// corpo (que gira, GymMon) abre o SULCO: terra escura entre duas bordas, torrões que saltam para os lados e poeira
// atrás; depois o sulco some em pontilhado.
vec4 gb_roll(Hz h, EPal P, BC b) {
	vec2 lp = h.lp;
	vec2 o = vec2(floor(lp.x / PX + 0.5), floor(lp.y / PX + 0.5));
	float hw = h.rad * 0.5;
	if (b.warn) {
		float run = floor(fract(b.tq * 1.15) * 8.0) / 8.0;
		float turn = mod(b.fr, 4.0);
		vec2 rd = turn < 1.0 ? vec2(1.0, 0.0) : (turn < 2.0 ? vec2(0.0, 1.0) : (turn < 3.0 ? vec2(-1.0, 0.0) : vec2(0.0, -1.0)));
		vec4 g = gb_ghost(h, br_spr(h, br_w(h, vec2(30.0 + (h.len - 30.0) * run, 0.0)) - vec2(0.0, 8.0), rd, S_ROCK_L, 1.0), R_STONE);
		if (g.a > 0.0) {
			return g;
		}
		if (lp.x > 20.0 && lp.x < h.len && abs(o.y) <= 3.0 && br_chev(vec2(mod(o.x - b.fr * 2.0, 16.0), o.y), 9.0, 3.0)) {
			return vec4(b.u > 0.72 && mod(b.fr, 2.0) < 1.0 ? P.w : P.c, 1.0);
		}
		return br_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, false);
	}
	float front = gb_front(h);
	float fade = b.aft < 0.0 ? 1.0 : clamp(1.0 - b.aft / 0.45, 0.0, 1.0);
	float d = front - lp.x;
	float rg = floor(hw * 0.7 / PX);
	if (b.live) {
		// poeira atrás do corpo e torrões que saltam
		for (int i = 0; i < 3; i++) {
			float fi = float(i);
			vec2 c = br_w(h, vec2(front - 30.0 - 30.0 * fi, (mod(fi + b.fr, 2.0) < 1.0 ? -1.0 : 1.0) * (hw * 0.4 + 6.0 * fi))) - vec2(0.0, 6.0 + 6.0 * fi);
			if (front - 30.0 - 30.0 * fi > 0.0) {
				vec4 pf = br_put(h, gb_snap(c), BR_E, i == 0 ? S_DUST0 : (i == 1 ? S_DUST1 : S_DUST2), 1.0, R_DUST, 0);
				if (pf.a > 0.0) {
					return pf;
				}
			}
		}
	}
	if (lp.x > 0.0 && d > 0.0) {
		float kk = floor(lp.x / 30.0);
		float cx = (kk + 0.5) * 30.0;
		float age = (front - cx) / max(h.len, 1.0) * h.act;
		if (age > 0.0 && (b.live || fade > 0.4)) {
			float sd = mod(kk, 2.0) < 1.0 ? -1.0 : 1.0;
			float hop = age < 0.3 ? floor(sin(age / 0.3 * PI) * 9.0) * PX : 0.0;
			float off = hw + 6.0 + min(age, 0.3) * 40.0;
			vec4 cl = br_put(h, gb_snap(br_w(h, vec2(cx, sd * off)) - vec2(0.0, hop)), BR_E, mod(kk, 3.0) < 1.0 ? S_ROCK_M : S_ROCK_S, 1.0, R_EARTH, 0);
			if (cl.a > 0.0) {
				return cl;
			}
		}
		if (d > 8.0 && bayer4(h.cell) < fade) {
			float jag = floor(h21(vec2(floor(o.x / 3.0), 7.0)) * 2.0);
			float ay = abs(o.y);
			if (ay == rg + jag + 1.0 || ay == rg + jag + 2.0) {
				return vec4(ay == rg + jag + 2.0 ? GB_M : BR_RAMP[R_EARTH * 3 + 2], 1.0); // a borda de terra revolvida
			}
			if (ay == rg + jag) {
				return vec4(GB_O, 1.0);
			}
			if (ay < rg + jag) {
				if (mod(o.y, 3.0) == 0.0 && mod(o.x + floor(h21(vec2(o.y, 2.0)) * 9.0), 9.0) < 5.0) {
					return vec4(BR_RAMP[R_EARTH * 3 + 1], 1.0);
				}
				return bayer4(h.cell + 1.0) < 0.7 ? vec4(GB_O, 0.92) : vec4(0.0);
			}
		}
	}
	return br_base(h, P, b, false);
}

// Jato d'Água (Kabutops): no aviso, as duas FOICES armadas no começo da pista, apontadas para a frente, a proa-fantasma
// correndo e gotas na faixa; no golpe, as foices e a PROA d'água vão na frente do corpo e a esteira de espuma abre em V
// atrás, com gotas saltando; depois a água fica em riscos e some, com o respingo no fim da pista.
vec4 gb_jet(Hz h, EPal P, BC b) {
	vec2 lp = h.lp;
	vec2 o = vec2(floor(lp.x / PX + 0.5), floor(lp.y / PX + 0.5));
	float hw = h.rad * 0.5;
	if (b.warn) {
		float back = 8.0 * floor(b.u * 3.0) / 3.0;
		for (int k = 0; k < 2; k++) {
			float sd = k == 0 ? -1.0 : 1.0;
			vec4 f = gb_put(h, br_w(h, vec2(44.0 - back, sd * (hw * 0.5 + 4.0))), br_rot(h.ax, -sd * 0.35), GS_SCYTHE_S, R_STEEL, b.u > 0.78 && mod(b.fr, 2.0) < 1.0 ? 2 : 0, sd < 0.0);
			if (f.a > 0.0) {
				return f;
			}
		}
		float run = floor(fract(b.tq * 1.3) * 8.0) / 8.0;
		vec4 g = gb_ghost(h, e4_spr_raw(h, br_w(h, vec2(70.0 + (h.len - 70.0) * run, 0.0)), h.ax, GS_BOW, false), R_WATER);
		if (g.a > 0.0) {
			return g;
		}
		if (b.sd < -PX && mod(o.y, 4.0) == 0.0 && mod(o.x - b.fr * 3.0 + floor(h21(vec2(o.y, 1.0)) * 17.0), 17.0) < 3.0) {
			return vec4(P.c, 1.0);
		}
		return br_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, false);
	}
	float front = gb_front(h);
	float fade = b.aft < 0.0 ? 1.0 : clamp(1.0 - b.aft / 0.45, 0.0, 1.0);
	float d = front - lp.x;
	if (b.live) {
		for (int k = 0; k < 2; k++) {
			float sd = k == 0 ? -1.0 : 1.0;
			vec4 f = gb_put(h, br_w(h, vec2(front + 40.0, sd * (hw * 0.5 + 2.0))), br_rot(h.ax, -sd * 0.35), GS_SCYTHE_S, R_STEEL, b.f < 1.0 ? 2 : 0, sd < 0.0);
			if (f.a > 0.0) {
				return f;
			}
		}
		vec4 g = gb_put(h, br_w(h, vec2(front + 14.0, 0.0)), h.ax, GS_BOW, R_WATER, 0, false);
		if (g.a > 0.0) {
			return g;
		}
		// gotas que saltam para os lados atrás da proa
		for (int i = 0; i < 3; i++) {
			float fi = float(i);
			float sd = mod(fi + b.fr, 2.0) < 1.0 ? -1.0 : 1.0;
			if (front - 20.0 - 26.0 * fi > 0.0) {
				vec2 c = br_w(h, vec2(front - 20.0 - 26.0 * fi, sd * (hw + 6.0 + 8.0 * fi)));
				vec4 dp = gb_put(h, gb_snap(c), normalize(h.ay * sd - h.ax * 0.6), GS_DROP, R_WATER, 0, false);
				if (dp.a > 0.0) {
					return dp;
				}
			}
		}
	} else if (b.aft < 0.34) {
		vec4 sp = br_put(h, br_w(h, vec2(h.len + 8.0, 0.0)) - vec2(0.0, 8.0), BR_E, b.aft < 0.17 ? GS_SPLASH0 : GS_SPLASH1, 1.0, R_WATER, 0);
		if (sp.a > 0.0) {
			return sp;
		}
	}
	if (lp.x > 0.0 && d > 0.0) {
		// esteira em V: espuma nas bordas, água rala no miolo, riscos claros correndo
		float wy = floor(min(hw + 4.0, 4.0 + d * 0.3) / PX);
		float ay = abs(o.y);
		if (bayer4(h.cell) < fade) {
			if (ay == wy || ay == wy - 1.0) {
				return mod(o.x + ay, 5.0) < 3.0 ? vec4(ay == wy ? vec3(1.0) : P.w, 1.0) : vec4(0.0);
			}
			if (ay < wy - 1.0) {
				if (mod(o.y, 3.0) == 0.0 && mod(o.x + b.fr * 3.0 + floor(h21(vec2(o.y, 4.0)) * 11.0), 11.0) < 5.0) {
					return vec4(P.m, 1.0);
				}
				return bayer4(h.cell + 2.0) < 0.3 ? vec4(P.c, 0.9) : vec4(0.0);
			}
		}
	}
	return br_base(h, P, b, false);
}

vec4 gym_brock(Hz h, int n) {
	float r = length(h.lp);
	if (h.kind == K_RING && r > max(h.len, h.reach) + h.thick * 0.5 + 44.0) {
		return vec4(0.0); // anéis: o quad é quadrado e nenhum desenho passa do raio maior
	}
	EPal P = gb_pal(n == GB_JET ? 1 : (n == GB_SCISSOR ? 2 : 0));
	BC b = e4_bc(h, r);
	if (n == GB_THROW) {
		return gb_throw(h, P, b);
	}
	if (n == GB_MAGNITUDE) {
		return gb_magnitude(h, P, b);
	}
	if (n == GB_CAGE) {
		return br_cage(h, P, b);
	}
	if (n == GB_TOMB) {
		return br_boulder(h, P, b, vec2(0.0, -190.0), false);
	}
	if (n == GB_BIND) {
		return gb_bind(h, P, b);
	}
	if (n == GB_BIDE) {
		return gb_bide(h, P, b);
	}
	if (n == GB_SCISSOR) {
		return gb_scissor(h, P, b);
	}
	if (n == GB_SLIDE) {
		return br_boulder(h, P, b, vec2(-90.0, -170.0), true);
	}
	if (n == GB_SPIN) {
		return gb_spin(h, P, b);
	}
	if (n == GB_ROLL) {
		return gb_roll(h, P, b);
	}
	if (n == GB_JET) {
		return gb_jet(h, P, b);
	}
	if (n == GB_CHARGE) {
		return gb_charge(h, b);
	}
	return sk_basic(h);
}
