// Desenhos dos golpes da equipe do Ancião Li (Torre Sprout, plano 2026-12-24-johto, J1). SO_K_* é a ordem de
// GymMon.E4_SKINS[GymMon.SPROUT]: até a boca do Victreebel, os índices são os da Erika (gym_erika.gdshaderinc, com as vinhas em
// verde: SPROUT_VINES). Atlas: assets/vfx/sprout_motifs.png (tools/make_sprout_motifs.py). O assoalho é marrom escuro: avisos em
// creme e dourado, com contorno quase preto.

const int SO_K_ROOTS = 7;
const int SO_K_SEEDS = 8;
const int SO_K_TALON = 9;
const int SO_K_HYPNO = 10;
const int SO_K_FEATHER = 11;
const int SO_K_QUILL = 12;

const int SO_ROOT_A = 64;
const int SO_ROOT_B = 65;
const int SO_ROOT_X = 66;
const int SO_SEED = 67;
const int SO_SPROUT = 68;
const int SO_TALON = 69;
const int SO_EYE = 70;
const int SO_LID = 71;
const int SO_EYE_X = 72;
const int SO_FEATHER = 73;
const int SO_QUILL = 74;

const int RO_ROOT = 0;
const int RO_SEED = 1;
const int RO_LEAF = 2;
const int RO_TALON = 3;
const int RO_EYE = 4;
const int RO_PLUME = 5;
// sombra, meio, luz, acento A, acento B
const vec3 SO_RAMP[30] = vec3[30](
	vec3(0.20, 0.24, 0.09), vec3(0.40, 0.44, 0.17), vec3(0.66, 0.68, 0.32), vec3(0.72, 0.44, 0.24), vec3(0.96, 0.72, 0.44), // raiz e lascas
	vec3(0.62, 0.36, 0.08), vec3(0.94, 0.68, 0.20), vec3(1.0, 0.88, 0.48), vec3(0.32, 0.66, 0.20), vec3(1.0, 1.0, 0.80), // semente
	vec3(0.15, 0.40, 0.12), vec3(0.34, 0.70, 0.22), vec3(0.66, 0.92, 0.36), vec3(0.76, 0.50, 0.20), vec3(1.0, 1.0, 0.80), // broto
	vec3(0.62, 0.38, 0.10), vec3(0.92, 0.64, 0.22), vec3(1.0, 0.84, 0.46), vec3(0.84, 0.86, 0.94), vec3(1.0, 1.0, 1.0), // garra
	vec3(0.34, 0.20, 0.14), vec3(0.86, 0.20, 0.24), vec3(1.0, 0.56, 0.36), vec3(1.0, 0.90, 0.62), vec3(1.0, 1.0, 1.0), // olho
	vec3(0.44, 0.27, 0.16), vec3(0.78, 0.55, 0.33), vec3(0.98, 0.86, 0.62), vec3(1.0, 0.96, 0.84), vec3(0.96, 0.72, 0.44)); // pena
const vec3 SO_INK = vec3(0.07, 0.035, 0.045);
const vec2 SO_R = vec2(1.0, 0.0);

EPal so_pal(vec3 c, vec3 m) {
	EPal P;
	P.o = SO_INK;
	P.d = vec3(0.40, 0.14, 0.06);
	P.m = m;
	P.c = c;
	P.w = vec3(1.0, 0.98, 0.88);
	P.a1 = vec3(1.0, 0.86, 0.30);
	P.a2 = vec3(0.62, 0.90, 0.20);
	return P;
}

// Modo 0 cheio; 1 fantasma; 2 clarão; 3 sombra pontilhada no chão.
vec4 so_put(Hz h, vec2 c, vec2 dir, int id, int rp, int mode) {
	int ix = e4_spr_raw(h, c, dir, id, dir.x < -0.01);
	if (ix == 0) {
		return vec4(0.0);
	}
	if (mode == 3) {
		return bayer2(h.cell) < 0.6 ? vec4(SO_INK, 0.72) : vec4(0.0);
	}
	if (ix == 1) {
		return vec4(SO_INK, 1.0);
	}
	if (mode == 1) {
		return bayer2(h.cell) < 0.6 ? vec4(SO_RAMP[rp * 5 + 1], 1.0) : vec4(0.0);
	}
	if (mode == 2) {
		vec3 hot = rp == RO_ROOT ? vec3(0.90, 0.92, 0.52) : vec3(1.0); // raiz branca pareceria chama
		return vec4(ix == 2 ? SO_RAMP[rp * 5 + (rp == RO_ROOT ? 1 : 2)] : (ix == 3 && rp == RO_ROOT ? SO_RAMP[rp * 5 + 2] : hot), 1.0);
	}
	return vec4(ix == 5 ? vec3(1.0) : SO_RAMP[rp * 5 + (ix <= 4 ? ix - 2 : ix - 3)], 1.0);
}

// O mais perto entre `n` iguais num círculo de raio `r`. `aim` 0 em pé, 1 para fora.
vec4 so_around(Hz h, vec2 c, float n, float a0, float r, int id, int rp, int mode, bool aim) {
	vec2 d = h.cw - c;
	float sec = TAU / n;
	float an = a0 + floor((ang(d) - a0) / sec + 0.5) * sec;
	vec2 dir = vec2(cos(an), sin(an));
	return so_put(h, gb_snap(c + dir * r), aim ? dir : SO_R, id, rp, mode);
}

// Tábuas que estouram do centro até `r1`: riscos escuros com o fio claro da madeira nova.
vec4 so_split(Hz h, vec2 c, float n, float r0, float r1, float seed) {
	vec2 d = floor((h.cw - c) / PX);
	float r = length(d) * PX;
	if (r < r0 || r > r1) {
		return vec4(0.0);
	}
	float sec = TAU / n;
	float a = ang(d);
	float id = floor(a / sec);
	float mid = (id + 0.5 + 0.3 * sin(id * 7.3 + seed)) * sec;
	float jag = (mod(floor(r / 14.0) + id, 2.0) - 0.5) * 5.0;
	float off = (a - mid) * r + jag;
	float w = PX * (1.0 + 2.0 * (1.0 - r / r1));
	return abs(off) < w ? vec4(SO_INK, 1.0) : (off >= w && off < w + PX ? vec4(SO_RAMP[4], 1.0) : vec4(0.0));
}

vec4 so_base(Hz h, EPal P, BC b, bool locked) {
	if (b.warn) {
		return e4_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, locked, 0.0);
	}
	return b.live ? e4_rim(P, b.sd, h.cell, 1.0) : vec4(0.0);
}

// Pisão de Raízes: no aviso só a sombra das raízes e as tábuas que incham; no golpe a raiz rompe o assoalho em duas coroas, até a borda da área.
vec4 so_roots(Hz h, EPal P, BC b) {
	float q = max(0.0, b.aft) / 0.45;
	float r1 = h.rad - 26.0;
	float r0 = h.rad * 0.50;
	if (b.warn) {
		vec4 g = so_around(h, h.o, 10.0, 0.3, r1, b.u < 0.5 ? SO_ROOT_A : SO_ROOT_X, RO_ROOT, er_hot(b) ? 1 : 3, false);
		if (g.a > 0.0) {
			return g;
		}
		g = so_split(h, h.o, 10.0, 26.0, h.rad * min(1.0, 0.25 + floor(b.u * 6.0) / 6.0), 1.0);
		return g.a > 0.0 ? g : so_base(h, P, b, false);
	}
	float up = b.live ? (b.f < 1.0 ? 8.0 : 0.0) : -10.0 * floor(q * 4.0);
	vec4 g = so_around(h, h.o - vec2(0.0, up), 10.0, 0.3, r1, SO_ROOT_X, RO_ROOT, b.live && b.f < 1.0 ? 2 : 0, false);
	if (g.a == 0.0) {
		g = so_around(h, h.o - vec2(0.0, up), 6.0, 0.7, r0, SO_ROOT_B, RO_ROOT, b.live && b.f < 1.0 ? 2 : 0, false);
	}
	if (g.a > 0.0 && bayer4(h.cell) > q - 0.1) {
		return g;
	}
	if (bayer4(h.cell) > q - 0.3) {
		g = so_split(h, h.o, 10.0, 26.0, h.rad, 1.0);
		if (g.a > 0.0) {
			return g;
		}
	}
	return so_base(h, P, b, false);
}

// Chuva de Sementes: a semente cai rodando sobre a sombra que cresce; no chão, parte-se e o broto salta.
vec4 so_seeds(Hz h, EPal P, BC b) {
	vec2 c = gb_snap(h.o);
	if (b.warn) {
		float n = floor(b.u * 8.0) / 8.0;
		float hgt = 176.0 * (1.0 - n * n);
		float tip = mod(b.fr, 4.0) < 2.0 ? 0.22 : -0.22;
		vec4 g = so_put(h, gb_snap(c - vec2(0.0, hgt + 20.0)), normalize(vec2(1.0, tip)), SO_SEED, RO_SEED, er_hot(b) ? 2 : 0);
		if (g.a > 0.0) {
			return g;
		}
		if (abs(h.rel.x) < PX * 2.0 && h.rel.y < -hgt - 46.0 && h.rel.y > -hgt - 96.0 && mod(h.cell.y + b.fr, 5.0) < 3.0) {
			return vec4(P.c, 1.0);
		}
		g = so_base(h, P, b, false);
		if (g.a > 0.0) {
			return g;
		}
		return length(h.rel / vec2(1.0, 0.55)) < 8.0 + 26.0 * n && bayer2(h.cell) < 0.6 ? vec4(SO_INK, 0.75) : vec4(0.0);
	}
	float q = max(0.0, b.aft) / 0.45;
	float pop = b.live && b.f < 1.0 ? 14.0 : (b.live && b.f < 2.0 ? 6.0 : 0.0);
	vec4 g = so_put(h, c - vec2(0.0, 12.0 + pop), SO_R, SO_SPROUT, RO_LEAF, b.live && b.f < 1.0 ? 2 : 0);
	if (g.a > 0.0 && bayer4(h.cell) > q - 0.1) {
		return g;
	}
	if (b.live) {
		g = so_around(h, c, 7.0, h.seed, min(h.rad - 6.0, 18.0 + b.f * 9.0), ES_LEAF_S, RO_LEAF, 0, true);
		if (g.a > 0.0) {
			return g;
		}
	}
	if (bayer4(h.cell) > q - 0.3) {
		g = so_split(h, c, 7.0, 12.0, h.rad - 4.0, h.seed);
		if (g.a > 0.0) {
			return g;
		}
	}
	return so_base(h, P, b, false);
}

// Rasante: as garras abertas correm a pista na frente do corpo e deixam três sulcos no assoalho.
vec4 so_talon(Hz h, EPal P, BC b) {
	float x = h.lp.x;
	float y = floor(h.lp.y / PX + 0.5);
	float run = b.warn ? h.len * fract(b.u * 2.0) : h.len * clamp(b.sq / max(h.act, 0.05), 0.0, 1.0);
	float side = h.rad * 0.24;
	if (b.aft < 0.0) {
		vec2 at = br_w(h, vec2(min(run + (b.warn ? 0.0 : 30.0), h.len - 10.0), 0.0));
		for (int k = 0; k < 2; k++) {
			vec4 g = so_put(h, gb_snap(at + h.ay * side * (k == 0 ? 1.0 : -1.0)), h.ax, SO_TALON, RO_TALON, b.warn ? (er_hot(b) ? 2 : 1) : (b.f < 1.0 ? 2 : 0));
			if (g.a > 0.0) {
				return g;
			}
		}
	}
	if (!b.warn && x > 0.0 && x < min(run, h.len) && bayer4(h.cell) > max(0.0, b.aft) / 0.45 - 0.2) {
		float yy = abs(h.lp.y) - side;
		float t = floor((yy + 18.0) / 12.0);
		float g = mod(yy + 18.0, 12.0);
		if (t >= 0.0 && t < 3.0 && mod(x + t * 31.0 + h.seed * 20.0, 74.0) < 60.0) {
			if (g < PX * 2.0) {
				return vec4(SO_INK, 1.0);
			}
			if (g < PX * 3.0) {
				return vec4(SO_RAMP[4], 1.0);
			}
		}
	}
	if (b.warn && x > 20.0 && x < h.len && y == 0.0 && mod(floor(x / PX) - b.fr * 3.0, 14.0) < 6.0) {
		return vec4(P.c, 1.0);
	}
	return so_base(h, P, b, false);
}

// Hipnose: o olhão acende sobre a cabeça e os olhos menores marcham pelo leque em arcos ondulados; quem é visto cambaleia.
vec4 so_hypno(Hz h, EPal P, BC b) {
	bool locked = er_locked(h);
	vec2 c = gb_snap(h.o - vec2(0.0, 92.0));
	float q = max(0.0, b.aft) / 0.45;
	bool blink = b.warn ? mod(b.fr, 12.0) < 2.0 : false;
	vec4 g = so_put(h, c, SO_R, blink ? SO_LID : SO_EYE_X, RO_EYE, b.warn ? (er_hot(b) ? 2 : (b.u < 0.2 ? 1 : 0)) : (b.live && b.f < 1.0 ? 2 : 0));
	if (g.a > 0.0 && bayer4(h.cell) > q - 0.1) {
		return g;
	}
	if (b.sd < 0.0 && b.r > 40.0) {
		float step = 88.0;
		float go = b.fr * (b.warn ? 4.0 : 12.0);
		float ringn = floor((b.r - go) / step);
		float mid = (ringn + 0.5) * step + go;
		float sec = min(0.42, 74.0 / max(mid, 60.0));
		float an = (floor(b.a / sec) + 0.5) * sec;
		if (abs(an) < h.rad - 0.10 && mid < h.reach - 24.0 && mid > 54.0) {
			vec2 at = br_w(h, vec2(cos(an), sin(an)) * mid);
			g = so_put(h, gb_snap(at), SO_R, b.warn ? SO_LID : SO_EYE, RO_EYE, b.warn ? 1 : (b.live && b.f < 1.0 ? 2 : 0));
			if (g.a > 0.0 && bayer4(h.cell) > q - 0.1) {
				return g;
			}
		}
		float wave = b.r + 7.0 * sin(b.a * 16.0) - go;
		float w = mod(wave, step);
		if (w < PX * (b.warn ? 1.0 : 3.0) && bayer4(h.cell) > q - 0.1) {
			return vec4(w < PX || b.warn ? P.c : SO_INK, 1.0);
		}
	}
	return so_base(h, P, b, locked);
}

// Salva de Penas: a pena voa de ponta, com o risco do vento.
vec4 so_feather(Hz h, EPal P, BC b) {
	vec4 g = so_put(h, gb_snap(h.o), h.ax, SO_FEATHER, RO_PLUME, b.warn ? (er_hot(b) ? 2 : 1) : 0);
	if (g.a > 0.0) {
		return g;
	}
	float oy = floor(h.lp.y / PX + 0.5);
	float ox = floor(h.lp.x / PX);
	if (b.warn) {
		return h.lp.x > 20.0 && h.lp.x < 74.0 && oy == 0.0 && mod(ox - b.fr * 3.0, 9.0) < 5.0 ? vec4(P.c, 1.0) : vec4(0.0);
	}
	if (h.lp.x < -14.0 && h.lp.x > -50.0 && abs(oy) == 4.0 && mod(ox + b.fr * 3.0 + oy * 3.0, 11.0) < 7.0) {
		return vec4(P.m, 1.0);
	}
	return e4_rim(P, b.sd, h.cell, 1.0);
}

// Penas Cravadas: cada pena desce a pique sobre a sombra e fica fincada no assoalho.
vec4 so_quill(Hz h, EPal P, BC b) {
	vec2 c = gb_snap(h.o);
	if (b.warn) {
		float n = floor(b.u * 8.0) / 8.0;
		float hgt = 190.0 * (1.0 - n * n);
		vec4 g = so_put(h, gb_snap(c - vec2(0.0, hgt + 34.0)), vec2(0.0, 1.0), SO_FEATHER, RO_PLUME, er_hot(b) ? 2 : 0);
		if (g.a > 0.0) {
			return g;
		}
		g = so_base(h, P, b, false);
		if (g.a > 0.0) {
			return g;
		}
		return length(h.rel / vec2(0.5, 1.0)) < 8.0 + 20.0 * n && bayer2(h.cell) < 0.6 ? vec4(SO_INK, 0.75) : vec4(0.0);
	}
	float q = max(0.0, b.aft) / 0.45;
	float shake = b.live && mod(b.fr, 2.0) < 1.0 ? PX : 0.0;
	vec4 g = so_put(h, c + vec2(shake, -26.0), SO_R, SO_QUILL, RO_PLUME, b.live && b.f < 1.0 ? 2 : 0);
	if (g.a > 0.0 && bayer4(h.cell) > q - 0.1) {
		return g;
	}
	if (bayer4(h.cell) > q - 0.3) {
		g = so_split(h, c, 8.0, 8.0, h.rad - 4.0, h.seed);
		if (g.a > 0.0) {
			return g;
		}
	}
	return so_base(h, P, b, false);
}

vec4 gym_sprout(Hz h, int n) {
	if (n < SO_K_ROOTS) {
		return gym_erika(h, n);
	}
	BC b = e4_bc(h, length(h.lp));
	if (n == SO_K_ROOTS) {
		return so_roots(h, so_pal(vec3(1.0, 0.76, 0.34), vec3(1.0, 0.90, 0.62)), b);
	}
	if (n == SO_K_SEEDS) {
		return so_seeds(h, so_pal(vec3(0.72, 0.96, 0.34), vec3(0.88, 1.0, 0.62)), b);
	}
	EPal P = so_pal(vec3(1.0, 0.72, 0.36), vec3(1.0, 0.92, 0.72));
	if (n == SO_K_TALON) {
		return so_talon(h, P, b);
	}
	if (n == SO_K_HYPNO) {
		return so_hypno(h, so_pal(vec3(1.0, 0.40, 0.38), vec3(1.0, 0.74, 0.60)), b);
	}
	return n == SO_K_FEATHER ? so_feather(h, P, b) : (n == SO_K_QUILL ? so_quill(h, P, b) : sk_basic(h));
}
