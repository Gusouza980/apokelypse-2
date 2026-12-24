// Desenhos dos golpes da equipe do Chuck (Ginásio de Cianwood, plano 2026-12-24-johto, J8). CN_K_* é a ordem de
// GymMon.E4_SKINS[GymMon.CIANWOOD]. Atlas: assets/vfx/cianwood_motifs.png (tools/make_cianwood_motifs.py; as 75 primeiras células são
// as do Ancião Li). O tatame é claro e a água é ciano: avisos em creme com contorno quase preto; o que fere fecha em branco.

const int CN_K_KARATE = 0;
const int CN_K_STONE = 1;
const int CN_K_CROSS = 2;
const int CN_K_TOPS = 3;
const int CN_K_RUSH = 4;
const int CN_K_WHIRL = 5;
const int CN_K_PINS = 6;
const int CN_K_MEGA = 7;
const int CN_K_HORNS = 8;
const int CN_K_FIST = 9;
const int CN_K_BUBBLE = 10;
const int CN_K_DRUM = 11;
const int CN_K_GEYSER = 12;
const int CN_K_SPLASH = 13;

const int CN_CHOP = 75;
const int CN_BOARD = 76;
const int CN_BROKEN = 77;
const int CN_STONE = 78;
const int CN_CROSS = 79;
const int CN_TOP = 80;
const int CN_SPIN = 82;
const int CN_FOOT = 84;
const int CN_PIN = 85;
const int CN_HORN = 86;
const int CN_FIST = 87;
const int CN_BUBBLE = 88;
const int CN_DRUM = 89;
const int CN_JET = 90;
const int CN_CROWN = 92;
const int CN_POP = 93;

const int CP_FUR = 0;
const int CP_WOOD = 1;
const int CP_ROCK = 2;
const int CP_TOP = 3;
const int CP_SPIN = 4;
const int CP_PIN = 5;
const int CP_HORN = 6;
const int CP_WATER = 7;
const int CP_BUB = 8;
const int CP_DRUM = 9;
const int CP_POP = 10;
// sombra, meio, luz, acento A, acento B
const vec3 CN_RAMP[55] = vec3[55](
	vec3(0.62, 0.40, 0.30), vec3(0.88, 0.68, 0.48), vec3(1.0, 0.90, 0.70), vec3(0.56, 0.60, 0.70), vec3(0.30, 0.32, 0.42), // pelo e algema
	vec3(0.50, 0.27, 0.17), vec3(0.78, 0.49, 0.29), vec3(0.96, 0.74, 0.47), vec3(1.0, 1.0, 1.0), vec3(1.0, 1.0, 1.0), // tábua
	vec3(0.28, 0.24, 0.30), vec3(0.50, 0.44, 0.44), vec3(0.76, 0.68, 0.58), vec3(1.0, 1.0, 1.0), vec3(1.0, 1.0, 1.0), // pedra
	vec3(0.44, 0.13, 0.17), vec3(0.78, 0.26, 0.23), vec3(1.0, 0.54, 0.36), vec3(0.98, 0.86, 0.50), vec3(0.42, 0.29, 0.24), // pião
	vec3(0.48, 0.26, 0.18), vec3(0.78, 0.50, 0.32), vec3(0.96, 0.72, 0.48), vec3(0.30, 0.52, 0.80), vec3(0.86, 0.84, 0.76), // Hitmontop
	vec3(0.42, 0.38, 0.16), vec3(0.80, 0.72, 0.28), vec3(1.0, 0.94, 0.54), vec3(0.78, 0.94, 0.90), vec3(0.42, 0.66, 0.70), // agulha
	vec3(0.12, 0.20, 0.42), vec3(0.24, 0.40, 0.70), vec3(0.50, 0.68, 0.94), vec3(1.0, 1.0, 1.0), vec3(1.0, 1.0, 1.0), // chifre
	vec3(0.08, 0.30, 0.48), vec3(0.16, 0.52, 0.72), vec3(0.42, 0.80, 0.90), vec3(0.92, 0.99, 0.98), vec3(0.62, 0.87, 0.90), // água
	vec3(0.16, 0.38, 0.62), vec3(0.62, 0.88, 0.96), vec3(0.88, 0.98, 1.0), vec3(1.0, 1.0, 1.0), vec3(1.0, 1.0, 1.0), // bolha
	vec3(0.15, 0.22, 0.46), vec3(0.28, 0.40, 0.72), vec3(0.50, 0.64, 0.92), vec3(0.98, 0.95, 0.86), vec3(0.74, 0.70, 0.66), // tambor
	vec3(0.80, 0.34, 0.14), vec3(1.0, 0.66, 0.22), vec3(1.0, 0.90, 0.48), vec3(1.0, 1.0, 1.0), vec3(1.0, 1.0, 1.0)); // estalo

EPal cn_pal() {
	return so_pal(vec3(1.0, 0.95, 0.72), vec3(1.0, 0.98, 0.88));
}

// Modo 0 cheio; 1 fantasma; 2 clarão; 3 sombra pontilhada no chão.
vec4 cn_put(Hz h, vec2 c, vec2 dir, int id, int rp, int mode) {
	int ix = e4_spr_raw(h, c, dir, id, dir.x < -0.01);
	if (ix == 0) {
		return vec4(0.0);
	}
	if (mode == 3) {
		return bayer2(h.cell) < 0.6 ? vec4(SO_INK, 0.75) : vec4(0.0);
	}
	if (ix == 1) {
		return vec4(SO_INK, 1.0);
	}
	if (mode == 1) {
		return bayer2(h.cell) < 0.6 ? vec4(CN_RAMP[rp * 5 + 2], 1.0) : vec4(0.0);
	}
	if (mode == 2) {
		return vec4(ix == 2 ? CN_RAMP[rp * 5 + 2] : vec3(1.0), 1.0);
	}
	return vec4(ix == 5 ? vec3(1.0) : CN_RAMP[rp * 5 + (ix <= 4 ? ix - 2 : ix - 3)], 1.0);
}

vec4 cn_around(Hz h, vec2 c, float n, float a0, float r, int id, int rp, int mode, int aim) {
	vec2 d = h.cw - c;
	float sec = TAU / n;
	float an = a0 + floor((ang(d) - a0) / sec + 0.5) * sec;
	vec2 dir = vec2(cos(an), sin(an));
	return cn_put(h, gb_snap(c + dir * r), aim == 0 ? SO_R : (aim == 1 ? dir : vec2(-dir.y, dir.x)), id, rp, mode);
}

int cn_mode(BC b) {
	return b.warn ? (er_hot(b) ? 2 : (b.u < 0.25 ? 1 : 0)) : (b.live && b.f < 1.0 ? 2 : 0);
}

// Água em movimento: fios que correm por `x` na largura `w` (px); 0 fora.
vec4 cn_stream(Hz h, BC b, float x, float y, float w) {
	if (abs(y) > w) {
		return vec4(0.0);
	}
	if (abs(y) > w - PX) {
		return vec4(SO_INK, 1.0);
	}
	if (abs(y) > w - PX * 3.0) {
		return vec4(CN_RAMP[38], 1.0);
	}
	float v = sin(y * 0.42 + sin(x * 0.045 - b.fr * 0.9) * 1.4);
	return vec4(v > 0.8 ? CN_RAMP[38] : (v > 0.1 ? CN_RAMP[37] : (v > -0.7 ? CN_RAMP[36] : CN_RAMP[35])), 1.0);
}

// Golpe de Caratê: tábuas de pé no caminho; as mãos de lâmina vêm das duas pontas e partem uma por uma.
vec4 cn_karate(Hz h, EPal P, BC b) {
	float x = h.lp.x;
	float q = max(0.0, b.aft) / 0.45;
	float half_ = h.len * 0.5;
	float run = b.warn ? 0.0 : half_ * clamp(b.sq / max(h.act * 0.7, 0.05), 0.0, 1.0);
	bool left = x < half_;
	if (b.aft < 0.0) {
		float at = b.warn ? 26.0 - 12.0 * floor(b.u * 4.0) / 4.0 : run;
		vec4 g = cn_put(h, gb_snap(br_w(h, vec2(left ? at : h.len - at, 0.0))), h.ax * (left ? 1.0 : -1.0), CN_CHOP, CP_FUR, b.warn ? (er_hot(b) ? 2 : 0) : (b.f < 1.0 ? 2 : 0));
		if (g.a > 0.0) {
			return g;
		}
	}
	float gap = 76.0;
	float k = floor(x / gap);
	float mid = (k + 0.5) * gap;
	if (mid > 60.0 && mid < h.len - 60.0 && bayer4(h.cell) > q - 0.1 && (!b.warn || b.u * half_ * 1.6 > min(mid, h.len - mid))) {
		bool cut = !b.warn && min(mid, h.len - mid) < run + 20.0;
		vec4 g = cn_put(h, gb_snap(br_w(h, vec2(mid, 0.0))), h.ax, cut ? CN_BROKEN : CN_BOARD, CP_WOOD, b.warn && er_hot(b) ? 2 : 0);
		if (g.a > 0.0) {
			return g;
		}
	}
	if (!b.warn && abs(h.lp.y) < PX * 2.0 && min(x, h.len - x) < run && x > 0.0 && x < h.len && bayer4(h.cell) > q) {
		return vec4(abs(h.lp.y) < PX ? vec3(1.0) : SO_INK, 1.0); // o risco do corte
	}
	return so_base(h, P, b, false);
}

// Golpe Cruzado: a sombra cresce, os braços descem cruzados e deixam o X aberto no chão.
vec4 cn_cross(Hz h, EPal P, BC b) {
	vec2 c = gb_snap(h.o);
	float q = max(0.0, b.aft) / 0.45;
	if (b.warn) {
		float n = floor(b.u * 8.0) / 8.0;
		if (b.u > 0.35) {
			vec4 g = cn_put(h, gb_snap(c - vec2(0.0, 150.0 * (1.0 - n) + 12.0)), SO_R, CN_CROSS, CP_FUR, er_hot(b) ? 2 : 0);
			if (g.a > 0.0) {
				return g;
			}
		}
		vec4 g = cn_put(h, c, SO_R, CN_CROSS, CP_FUR, 3);
		return g.a > 0.0 ? g : so_base(h, P, b, er_locked(h));
	}
	if (bayer4(h.cell) > q - 0.1) {
		if (b.f < 4.0) {
			vec4 g = cn_put(h, c - vec2(0.0, 12.0), SO_R, CN_CROSS, CP_FUR, b.f < 1.0 ? 2 : 0);
			if (g.a > 0.0) {
				return g;
			}
		}
		vec2 d = floor((h.cw - c) / PX);
		float off = min(abs(d.x - d.y), abs(d.x + d.y)); // o X rasgado
		float arm = max(abs(d.x), abs(d.y)) * PX;
		if (arm < h.rad * 0.74) {
			float w = 5.0 * (1.0 - arm / (h.rad * 0.78)) + mod(floor(arm / 10.0), 2.0);
			if (off < w) {
				return vec4(off < w - 1.5 ? SO_INK : CN_RAMP[12], 1.0);
			}
		}
		vec4 g = cn_around(h, c, 8.0, 0.39, h.rad - 18.0, CN_POP, CP_POP, 0, 0);
		if (g.a > 0.0) {
			return g;
		}
	}
	return so_base(h, P, b, false);
}

// Investida Giratória: o Hitmontop corre a pista de ponta-cabeça; atrás fica o sulco em espiral do ferrão.
vec4 cn_rush(Hz h, EPal P, BC b) {
	float x = h.lp.x;
	float run = b.warn ? h.len * fract(b.u * 2.0) : h.len * clamp(b.sq / max(h.act, 0.05), 0.0, 1.0);
	float q = max(0.0, b.aft) / 0.45;
	int f = int(mod(b.fr, 2.0));
	if (b.aft < 0.0 && b.warn) { // no golpe, quem corre é o corpo
		vec4 g = cn_put(h, gb_snap(br_w(h, vec2(min(run, h.len - 10.0), 0.0))) - vec2(0.0, 20.0), SO_R, CN_SPIN + f, CP_SPIN, er_hot(b) ? 2 : 1);
		if (g.a > 0.0) {
			return g;
		}
	}
	float seen = b.warn ? h.len * min(1.0, b.u * 1.5) : min(run, h.len);
	if (x > 10.0 && x < seen && bayer4(h.cell) > q - 0.1) {
		// Laços do sulco: uma cicloide de 52 px de passo.
		float loop_ = 52.0;
		vec2 l = vec2(mod(x, loop_) - loop_ * 0.5, h.lp.y);
		float ring = abs(length(l * vec2(1.0, 1.05)) - 21.0);
		if (ring < PX * (b.warn ? 1.0 : 2.0)) {
			return b.warn ? vec4(P.c, fract(ang(l) * 1.6 - b.fr * 0.15) < 0.7 ? 1.0 : 0.0) : vec4(ring < PX ? SO_INK : CN_RAMP[7], 1.0);
		}
		if (b.warn && ring < PX * 2.0) {
			return vec4(SO_INK, 1.0);
		}
		if (!b.warn && mod(floor(x / 26.0) + floor(b.fr / 2.0), 3.0) < 1.0) { // poeira que salta dos lados
			vec2 at = vec2(mod(x, 26.0) - 13.0, abs(h.lp.y) - h.rad + 8.0);
			if (length(at) < 6.0) {
				return vec4(length(at) > 4.0 ? SO_INK : vec3(0.95, 0.86, 0.66), 1.0);
			}
		}
	}
	return so_base(h, P, b, false);
}

// Ciclone de Areia: pés que giram em roda e as voltas de areia que puxam para o meio.
vec4 cn_whirl(Hz h, EPal P, BC b) {
	vec2 c = gb_snap(h.o);
	float q = max(0.0, b.aft) / 0.45;
	float grow = b.warn ? 0.4 + 0.6 * floor(b.u * 6.0) / 6.0 : 1.0;
	float turn = b.fr * (b.warn ? 0.14 : 0.42);
	if (bayer4(h.cell) > q - 0.1) {
		vec4 g = cn_around(h, c, 3.0, turn, h.rad * 0.80 * grow, CN_FOOT, CP_SPIN, b.warn ? (er_hot(b) ? 2 : (b.u < 0.3 ? 1 : 0)) : 0, 2);
		if (g.a > 0.0) {
			return g;
		}
		if (b.r < h.rad * grow && b.r > 24.0) {
			float arm = mod(b.a * 3.0 / TAU - turn * 3.0 / TAU + b.r / 96.0, 1.0) * TAU * b.r / 3.0;
			float w = PX * (b.warn ? 1.5 : 3.0 + 3.0 * b.r / h.rad);
			if (arm < w + PX) {
				return vec4(arm > w ? SO_INK : (arm < w * 0.45 ? vec3(1.0, 0.93, 0.74) : vec3(0.84, 0.66, 0.42)), 1.0);
			}
			if (!b.warn && fract(sin(floor(b.r / 6.0) * 7.0 + floor((b.a + b.r * 0.02 - turn) * 9.0) * 12.9898) * 43758.5453) < 0.12) {
				return vec4(vec3(0.72, 0.52, 0.32), 1.0); // grãos
			}
		}
	}
	return so_base(h, P, b, false);
}

// Megachifre: o chifre corre a pista e abre o chão em duas leivas.
vec4 cn_mega(Hz h, EPal P, BC b) {
	float x = h.lp.x;
	float run = b.warn ? h.len * fract(b.u * 2.0) : h.len * clamp(b.sq / max(h.act, 0.05), 0.0, 1.0);
	float q = max(0.0, b.aft) / 0.45;
	if (b.aft < 0.0) {
		vec4 g = cn_put(h, gb_snap(br_w(h, vec2(min(run + (b.warn ? 0.0 : 44.0), h.len - 8.0), 0.0))), h.ax, CN_HORN, CP_HORN, b.warn ? (er_hot(b) ? 2 : 1) : (b.f < 1.0 ? 2 : 0));
		if (g.a > 0.0) {
			return g;
		}
	}
	if (!b.warn && x > 10.0 && x < min(run, h.len) && bayer4(h.cell) > q - 0.1) {
		float jag = 5.0 * abs(fract(x / 26.0) - 0.5) + 3.0 * sin(x * 0.31);
		float y = abs(h.lp.y);
		if (y < 9.0 + jag) {
			return vec4(y < 5.0 + jag ? SO_INK : CN_RAMP[10], 1.0);
		}
		if (y < 19.0 + jag * 1.4 && mod(floor(x / 15.0), 3.0) < 2.0) { // torrões
			return vec4(y > 17.0 + jag * 1.4 || mod(x, 15.0) < PX ? SO_INK : CN_RAMP[h.lp.y < 0.0 ? 12 : 11], 1.0);
		}
	}
	if (b.warn && x > 20.0 && x < h.len * b.u * 1.4) { // o V do chifre se repete no rumo
		float v = mod(x - b.fr * 7.0, 58.0) - 26.0 + abs(h.lp.y) * -0.8;
		if (abs(h.lp.y) < 26.0 && abs(h.lp.y) > 5.0 && v > -PX && v < PX * 3.0) {
			return vec4(v < 0.0 || v > PX * 2.0 ? SO_INK : P.c, 1.0);
		}
	}
	return so_base(h, P, b, false);
}

// Chifres do Chão: a terra racha em estrela, a ponta aparece e o chifre rompe em pé.
vec4 cn_horns(Hz h, EPal P, BC b) {
	vec2 c = gb_snap(h.o);
	float q = max(0.0, b.aft) / 0.45;
	float up = b.warn ? -34.0 + 26.0 * floor(b.u * 5.0) / 5.0 : (b.live ? 38.0 : 38.0 - 70.0 * q);
	if ((!b.warn || b.u > 0.4) && h.cw.y < c.y + 10.0) {
		vec4 g = cn_put(h, gb_snap(c - vec2(0.0, up)), vec2(0.0, -1.0), CN_HORN, CP_HORN, b.warn ? (er_hot(b) ? 2 : 0) : (b.f < 1.0 ? 2 : 0));
		if (g.a > 0.0) {
			return g;
		}
	}
	vec4 g = so_split(h, h.o, 7.0, 6.0, h.rad * (b.warn ? 0.3 + 0.6 * b.u : 0.96), h.seed);
	if (g.a > 0.0 && bayer4(h.cell) > q - 0.1) {
		return g;
	}
	if (!b.warn) { // monte de terra em volta do pé
		g = cn_around(h, c + vec2(0.0, 6.0), 6.0, 0.3, 30.0 + 6.0 * min(b.f, 3.0), CN_STONE, CP_ROCK, 0, 0);
		if (g.a > 0.0 && bayer4(h.cell) > q) {
			return g;
		}
	}
	return so_base(h, P, b, false);
}

// Punho Dinâmico: o punho-d'água arma atrás, sai pelo leque e estoura na beira; a manga é a própria corrente.
vec4 cn_fist(Hz h, EPal P, BC b) {
	float q = max(0.0, b.aft) / 0.45;
	float go = clamp(b.sq / max(h.act * 0.6, 0.05), 0.0, 1.0);
	float at = b.warn ? 66.0 - 26.0 * floor(b.u * 5.0) / 5.0 : mix(60.0, h.reach - 52.0, go);
	if (bayer4(h.cell) > q - 0.1) {
		vec4 g = cn_put(h, gb_snap(br_w(h, vec2(at, 0.0))), h.ax, CN_FIST, CP_WATER, cn_mode(b));
		if (g.a > 0.0) {
			return g;
		}
		if (!b.warn) {
			// Dois punhos menores em sombra dos lados enchem o leque.
			for (int k = 0; k < 2; k++) {
				float s = k == 0 ? -1.0 : 1.0;
				float a = s * h.rad * 0.60;
				vec2 dir = h.ax * cos(a) + h.ay * sin(a);
				g = cn_put(h, gb_snap(h.o + dir * (at * 0.92)), dir, CN_FIST, CP_WATER, 0);
				if (g.a > 0.0) {
					return g;
				}
				vec2 l = h.cw - h.o;
				vec2 r = vec2(dot(l, dir), dot(l, vec2(-dir.y, dir.x)));
				if (r.x > 34.0 && r.x < at * 0.92 - 40.0) {
					g = cn_stream(h, b, r.x, r.y, 9.0 + r.x * 0.07);
					if (g.a > 0.0) {
						return g;
					}
				}
			}
			if (h.lp.x > 34.0 && h.lp.x < at - 44.0) {
				g = cn_stream(h, b, h.lp.x, h.lp.y, 13.0 + h.lp.x * 0.10);
				if (g.a > 0.0) {
					return g;
				}
			}
		}
	}
	if (b.warn && b.sd < 0.0) { // até onde os nós dos dedos chegam
		float k = floor(h.lp.x / 56.0);
		float mid = (k + 0.5) * 56.0;
		vec2 l = vec2(h.lp.x - mid, abs(h.lp.y));
		float bump = abs(length(vec2(l.x + 10.0, mod(l.y, 22.0) - 11.0)) - 11.0);
		if (k > 1.0 && l.x > -6.0 && l.y < 33.0 && mid < h.reach * b.u * 1.4 && bump < PX) {
			return vec4(P.c, 1.0);
		}
	}
	return so_base(h, P, b, er_locked(h));
}

// Tambor de Barriga: couros com a espiral saem em roda; a brecha tem as beiras riscadas e a seta de saída.
vec4 cn_drum(Hz h, EPal P, BC b) {
	float R = max(h.len, 30.0);
	float aa = abs(b.a);
	float gap = h.extra;
	float q = max(0.0, b.aft) / 0.45;
	if (b.aft < 0.0 && b.r > 46.0 && b.r < h.reach + 20.0) {
		float side = abs(aa - gap) * b.r;
		if (side < PX * 2.0 && b.r > R - 30.0) {
			return side < PX ? vec4(P.w, 1.0) : vec4(SO_INK, 1.0);
		}
		if (aa < gap) {
			float v = mod(b.r - b.fr * 8.0, 48.0);
			float d = abs(aa * b.r - (30.0 - v) * 0.7);
			if (v < 30.0 && d < PX * 2.5) {
				return vec4(d < PX * 1.5 ? P.a1 : SO_INK, 1.0);
			}
		}
	}
	float rr = b.warn ? 60.0 + 8.0 * mod(floor(b.u * 8.0), 2.0) : R;
	float n = max(5.0, floor(TAU * rr / 92.0));
	float sec = TAU / n;
	float an = (floor(b.a / sec) + 0.5) * sec;
	if (abs(an) > gap + 30.0 / rr) {
		int mo = cn_mode(b);
		vec4 g = cn_put(h, gb_snap(br_w(h, vec2(cos(an), sin(an)) * rr)), SO_R, CN_DRUM, CP_DRUM, mo == 0 && b.warn ? 1 : mo);
		if (g.a > 0.0 && bayer4(h.cell) > q - 0.1) {
			return g;
		}
	}
	if (b.warn) { // até onde a onda vai
		float back = b.r - h.reach;
		return aa > gap && back > -PX && back < PX && fract(b.a * h.reach / 28.0) < 0.6 ? vec4(back < 0.0 ? P.c : SO_INK, 1.0) : vec4(0.0);
	}
	if (b.live && b.sd < 0.0) { // a pancada: dois aros trêmulos na faixa que fere
		float wob = 3.0 * sin(b.a * 22.0 + b.fr * 1.7);
		float d = abs(abs(b.r - R + wob) - h.thick * 0.32);
		return d < PX ? vec4(CN_RAMP[48], 1.0) : (d < PX * 2.0 ? vec4(SO_INK, 1.0) : vec4(0.0));
	}
	return b.live ? e4_rim(P, b.sd, h.cell, 1.0) : vec4(0.0);
}

// Gêiser (Mergulho na Cachoeira): a poça ferve e a coluna sobe na marca.
vec4 cn_geyser(Hz h, EPal P, BC b) {
	vec2 c = gb_snap(h.o);
	float q = max(0.0, b.aft) / 0.45;
	float n = floor(b.u * 8.0) / 8.0;
	int f = int(mod(floor(b.fr / 2.0), 2.0));
	float up = b.warn ? -46.0 + 26.0 * n : (b.live ? 46.0 : 46.0 - 90.0 * q);
	if ((!b.warn || b.u > 0.55) && h.cw.y < c.y + 12.0 && bayer4(h.cell) > q - 0.1) {
		vec4 g = cn_put(h, gb_snap(c - vec2(0.0, up)), SO_R, CN_JET + f, CP_WATER, b.warn ? (er_hot(b) ? 2 : 0) : (b.f < 1.0 ? 2 : 0));
		if (g.a > 0.0) {
			return g;
		}
	}
	vec2 e = (h.cw - c) / vec2(1.0, 0.8);
	float pool = h.rad * (b.warn ? 0.35 + 0.5 * n : 0.86) + 3.0 * sin(b.a * 6.0 + b.fr * 0.8);
	float r = length(e);
	if (r < pool && bayer4(h.cell) > q * 1.2 - 0.1) {
		if (r > pool - PX) {
			return vec4(SO_INK, 1.0);
		}
		float ring = mod(r - b.fr * 2.0, 18.0);
		return vec4(r > pool - PX * 3.0 || ring < PX ? CN_RAMP[38] : (ring < PX * 4.0 ? CN_RAMP[37] : CN_RAMP[36]), 1.0);
	}
	return so_base(h, P, b, false);
}

// Pancada na Água: ele salta da correnteza; a coroa abre em volta de onde cai.
vec4 cn_splash(Hz h, EPal P, BC b) {
	vec2 c = gb_snap(h.o);
	float q = max(0.0, b.aft) / 0.45;
	if (b.warn) {
		float n = floor(b.u * 8.0) / 8.0;
		vec4 g = cn_put(h, gb_snap(c - vec2(0.0, 170.0 * (1.0 - n) + 10.0)), vec2(0.0, 1.0), CN_FIST, CP_WATER, er_hot(b) ? 2 : 0);
		if (g.a > 0.0 && b.u > 0.2) {
			return g;
		}
		g = cn_put(h, c, vec2(0.0, 1.0), CN_FIST, CP_WATER, 3); // a sombra dele
		return g.a > 0.0 && b.r < h.rad ? g : so_base(h, P, b, false);
	}
	if (bayer4(h.cell) > q - 0.1) {
		vec4 g = cn_put(h, c - vec2(0.0, 20.0), SO_R, CN_CROWN, CP_WATER, b.f < 1.0 ? 2 : 0);
		if (g.a > 0.0) {
			return g;
		}
		g = cn_around(h, c, 9.0, 0.2, h.rad - 30.0 + min(b.f, 4.0) * 3.0, CN_JET + int(mod(b.fr, 2.0)), CP_WATER, 0, 0);
		if (g.a > 0.0 && b.r < h.rad + 20.0) {
			return g;
		}
		if (b.r < h.rad * 0.9) {
			float ring = mod(b.r - b.fr * 5.0, 26.0);
			return vec4(ring < PX * 2.0 ? CN_RAMP[38] : (ring < PX * 5.0 ? CN_RAMP[37] : CN_RAMP[36]), 1.0);
		}
	}
	return so_base(h, P, b, false);
}

// O que voa: a figura, a mira pontilhada no aviso e o rastro.
vec4 cn_flyer(Hz h, EPal P, BC b, int id, int rp, vec2 dir, bool fan) {
	vec4 g = cn_put(h, gb_snap(h.o + (b.warn && fan ? h.ax * 72.0 : vec2(0.0))), dir, id, rp, b.warn ? (er_hot(b) ? 2 : 1) : 0);
	if (g.a > 0.0) {
		return g;
	}
	float oy = floor(h.lp.y / PX + 0.5);
	float ox = floor(h.lp.x / PX);
	if (b.warn) {
		return h.lp.x > 24.0 && h.lp.x < 100.0 && abs(oy) < 1.5 && mod(ox - b.fr * 3.0, 9.0) < 5.0 ? vec4(oy == 0.0 ? P.c : SO_INK, 1.0) : vec4(0.0);
	}
	if (h.lp.x < -12.0 && h.lp.x > -52.0) {
		if (id == CN_BUBBLE) { // bolhas miúdas atrás
			float r = length(vec2(mod(-h.lp.x, 18.0) - 9.0, h.lp.y - 6.0 * sin(floor(h.lp.x / 18.0) * 2.0 + b.fr * 0.5)));
			return r < 6.0 && r > 2.0 ? vec4(r > 4.0 ? SO_INK : CN_RAMP[42], 1.0) : vec4(0.0);
		}
		if (abs(oy) == 4.0 && mod(ox + b.fr * 3.0 + oy * 3.0, 11.0) < 7.0) {
			return vec4(CN_RAMP[rp * 5 + 2], 1.0);
		}
	}
	return e4_rim(P, b.sd, h.cell, 1.0);
}

vec4 gym_cianwood(Hz h, int n) {
	BC b = e4_bc(h, length(h.lp));
	EPal P = cn_pal();
	if (n == CN_K_KARATE) return cn_karate(h, P, b);
	if (n == CN_K_CROSS) return cn_cross(h, P, b);
	if (n == CN_K_RUSH) return cn_rush(h, P, b);
	if (n == CN_K_WHIRL) return cn_whirl(h, P, b);
	if (n == CN_K_MEGA) return cn_mega(h, P, b);
	if (n == CN_K_HORNS) return cn_horns(h, P, b);
	if (n == CN_K_FIST) return cn_fist(h, P, b);
	if (n == CN_K_DRUM) return cn_drum(h, P, b);
	if (n == CN_K_GEYSER) return cn_geyser(h, P, b);
	if (n == CN_K_SPLASH) return cn_splash(h, P, b);
	if (n == CN_K_STONE) return cn_flyer(h, P, b, CN_STONE, CP_ROCK, vec2(cos(floor(b.fr) * 0.6), sin(floor(b.fr) * 0.6)), true);
	if (n == CN_K_TOPS) return cn_flyer(h, P, b, CN_TOP + int(mod(b.fr, 2.0)), CP_TOP, SO_R, false);
	if (n == CN_K_PINS) return cn_flyer(h, P, b, CN_PIN, CP_PIN, h.ax, true);
	return n == CN_K_BUBBLE ? cn_flyer(h, P, b, CN_BUBBLE, CP_BUB, SO_R, true) : sk_basic(h);
}
