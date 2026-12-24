// Desenhos dos golpes da equipe do Morty (Ginásio de Ecruteak, plano 2026-12-24-johto, J7). EK_K_* é a ordem de
// GymMon.E4_SKINS[GymMon.ECRUTEAK]. Atlas: assets/vfx/ecruteak_motifs.png (tools/make_ecruteak_motifs.py; as 75 primeiras células são
// as do Ancião Li). O palco é escuro: avisos em creme e lilás claro, com contorno quase preto; o que fere fecha em branco.

const int EK_K_WAIL = 0;
const int EK_K_PEARL = 1;
const int EK_K_WISP = 2;
const int EK_K_CLAP = 3;
const int EK_K_CURTAIN = 4;
const int EK_K_RUSH = 5;
const int EK_K_GEM = 6;
const int EK_K_CLAW = 7;
const int EK_K_AMBUSH = 8;
const int EK_K_BALL = 9;
const int EK_K_GRIN = 10;
const int EK_K_REACH = 11;
const int EK_K_BITE = 12;
const int EK_K_PLAY = 13;

const int EK_FACE = 75;
const int EK_PEARL = 76;
const int EK_WISP = 77;
const int EK_HAND = 79;
const int EK_PRINT = 80;
const int EK_HAUNT = 81;
const int EK_GEM = 82;
const int EK_CLAW = 83;
const int EK_SABLE = 84;
const int EK_BALL = 85;
const int EK_GRIN = 86;
const int EK_REACH = 87;
const int EK_DOG = 88;
const int EK_SPARK = 91;

const int EP_FACE = 0;
const int EP_PEARL = 1;
const int EP_WISP = 2;
const int EP_HAUNT = 3;
const int EP_PRINT = 4;
const int EP_GEM = 5;
const int EP_CLAW = 6;
const int EP_SABLE = 7;
const int EP_BALL = 8;
const int EP_GRIN = 9;
const int EP_DARK = 10;
const int EP_SPARK = 11;
// sombra, meio, luz, acento A, acento B
const vec3 EK_RAMP[60] = vec3[60](
	vec3(0.52, 0.42, 0.56), vec3(0.84, 0.76, 0.80), vec3(0.99, 0.95, 0.87), vec3(0.36, 0.78, 0.98), vec3(0.80, 0.20, 0.30), // máscara
	vec3(0.62, 0.34, 0.60), vec3(0.96, 0.60, 0.80), vec3(1.0, 0.84, 0.92), vec3(0.46, 0.84, 0.92), vec3(1.0, 1.0, 1.0), // pérola
	vec3(0.30, 0.22, 0.72), vec3(0.48, 0.46, 0.96), vec3(0.62, 0.84, 1.0), vec3(1.0, 1.0, 1.0), vec3(1.0, 1.0, 1.0), // fogo-fátuo
	vec3(0.30, 0.16, 0.46), vec3(0.54, 0.34, 0.76), vec3(0.76, 0.58, 0.94), vec3(0.94, 0.36, 0.52), vec3(1.0, 1.0, 1.0), // Haunter
	vec3(0.12, 0.08, 0.20), vec3(0.62, 0.50, 0.84), vec3(0.88, 0.80, 1.0), vec3(1.0, 1.0, 1.0), vec3(1.0, 1.0, 1.0), // marca
	vec3(0.66, 0.16, 0.30), vec3(0.96, 0.36, 0.40), vec3(1.0, 0.68, 0.56), vec3(1.0, 0.90, 0.60), vec3(1.0, 1.0, 1.0), // gema
	vec3(0.40, 0.24, 0.66), vec3(0.72, 0.52, 0.96), vec3(0.94, 0.86, 1.0), vec3(1.0, 1.0, 1.0), vec3(1.0, 1.0, 1.0), // garra
	vec3(0.26, 0.17, 0.42), vec3(0.44, 0.31, 0.62), vec3(0.62, 0.48, 0.80), vec3(0.66, 0.92, 1.0), vec3(0.98, 0.34, 0.42), // Sableye
	vec3(0.20, 0.10, 0.36), vec3(0.44, 0.22, 0.68), vec3(0.78, 0.52, 0.98), vec3(1.0, 1.0, 1.0), vec3(1.0, 1.0, 1.0), // bola
	vec3(0.28, 0.16, 0.46), vec3(0.46, 0.30, 0.68), vec3(0.66, 0.48, 0.88), vec3(0.82, 0.24, 0.44), vec3(0.82, 0.78, 0.92), // sorriso
	vec3(0.075, 0.05, 0.14), vec3(0.24, 0.17, 0.40), vec3(0.72, 0.62, 0.96), vec3(0.96, 0.28, 0.34), vec3(1.0, 1.0, 1.0), // mão de sombra e teatro
	vec3(0.62, 0.46, 0.90), vec3(0.84, 0.72, 1.0), vec3(1.0, 0.92, 0.70), vec3(1.0, 1.0, 1.0), vec3(1.0, 1.0, 1.0)); // faísca

EPal ek_pal() {
	return so_pal(vec3(0.86, 0.74, 1.0), vec3(1.0, 0.94, 0.80));
}

// Modo 0 cheio; 1 fantasma; 2 clarão; 3 sombra pontilhada no chão.
vec4 ek_ink(Hz h, int ix, int rp, int mode) {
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
		return bayer2(h.cell) < 0.6 ? vec4(EK_RAMP[rp * 5 + 2], 1.0) : vec4(0.0);
	}
	if (mode == 2) {
		return vec4(ix == 2 ? EK_RAMP[rp * 5 + 2] : vec3(1.0), 1.0);
	}
	return vec4(ix == 5 ? vec3(1.0) : EK_RAMP[rp * 5 + (ix <= 4 ? ix - 2 : ix - 3)], 1.0);
}

vec4 ek_put(Hz h, vec2 c, vec2 dir, int id, int rp, int mode) {
	return ek_ink(h, e4_spr_raw(h, c, dir, id, dir.x < -0.01), rp, mode);
}

vec4 ek_around(Hz h, vec2 c, float n, float a0, float r, int id, int rp, int mode, int aim) {
	vec2 d = h.cw - c;
	float sec = TAU / n;
	float an = a0 + floor((ang(d) - a0) / sec + 0.5) * sec;
	vec2 dir = vec2(cos(an), sin(an));
	return ek_put(h, gb_snap(c + dir * r), aim == 0 ? SO_R : dir, id, rp, mode);
}

int ek_mode(BC b) {
	return b.warn ? (er_hot(b) ? 2 : (b.u < 0.25 ? 1 : 0)) : (b.live && b.f < 1.0 ? 2 : 0);
}

// Canto Lúgubre: máscaras que choram em roda, boca ao vento; a brecha tem as beiras riscadas e a seta de saída.
vec4 ek_wail(Hz h, EPal P, BC b) {
	float R = max(h.len, 30.0);
	float aa = abs(b.a);
	float gap = h.extra;
	float q = max(0.0, b.aft) / 0.45;
	if (b.aft < 0.0 && b.r > 46.0 && b.r < h.reach + 20.0) {
		float side = abs(aa - gap) * b.r;
		if (side < PX * 2.0 && b.r > R - 30.0) {
			return side < PX ? vec4(P.w, 1.0) : vec4(SO_INK, 1.0);
		}
		if (aa < gap && mod(b.r - b.fr * 8.0, 48.0) < 30.0 && abs(aa * b.r - (30.0 - mod(b.r - b.fr * 8.0, 48.0)) * 0.7) < PX * 1.5) {
			return vec4(P.a1, 1.0);
		}
	}
	float rr = b.warn ? 58.0 + 8.0 * mod(floor(b.u * 8.0), 2.0) : R;
	float n = max(5.0, floor(TAU * rr / 84.0));
	float sec = TAU / n;
	float id = floor(b.a / sec);
	float an = (id + 0.5) * sec;
	if (abs(an) > gap + 26.0 / rr) {
		float hop = (mod(id, 2.0) < 1.0 ? 4.0 : -4.0) * (mod(b.fr, 4.0) < 2.0 ? 1.0 : -1.0);
		int mo = ek_mode(b);
		vec4 g = ek_put(h, gb_snap(br_w(h, vec2(cos(an), sin(an)) * rr) + vec2(0.0, hop)), SO_R, EK_FACE, EP_FACE, mo == 0 && b.warn ? 1 : mo);
		if (g.a > 0.0 && bayer4(h.cell) > q - 0.1) {
			return g;
		}
	}
	if (b.warn) { // até onde a onda vai
		float back = b.r - h.reach;
		return aa > gap && back > -PX && back < PX && fract(b.a * h.reach / 28.0) < 0.6 ? vec4(back < 0.0 ? P.c : SO_INK, 1.0) : vec4(0.0);
	}
	if (b.live && b.sd < 0.0) { // lamento: três fios trêmulos na faixa que fere
		float wob = 4.0 * sin(b.a * 13.0 + b.fr * 0.9);
		if (abs(abs(b.r - R) - h.thick * 0.5) < PX * 1.5) {
			return vec4(P.c, 1.0);
		}
		return abs(b.r - R + wob) < PX ? vec4(EK_RAMP[3], 1.0) : (bayer4(h.cell) < 0.35 ? vec4(EK_RAMP[50], 0.85) : vec4(0.0));
	}
	return b.live ? e4_rim(P, b.sd, h.cell, 1.0) : vec4(0.0);
}

// Mãos no Escuro: as duas mãos descem dos lados e batem palma na marca; no golpe, o estalo de faíscas.
vec4 ek_clap(Hz h, EPal P, BC b) {
	vec2 c = gb_snap(h.o - vec2(0.0, 6.0));
	float q = max(0.0, b.aft) / 0.45;
	float n = floor(b.u * 8.0) / 8.0;
	float gap = b.warn ? 34.0 + 74.0 * (1.0 - n * n) + (b.u < 0.8 ? 0.0 : 10.0) : 32.0 + 40.0 * q;
	float high = b.warn ? 50.0 * (1.0 - n) : 0.0;
	if (bayer4(h.cell) > q - 0.1) {
		for (int k = 0; k < 2; k++) {
			float s = k == 0 ? -1.0 : 1.0;
			vec4 g = ek_put(h, gb_snap(c + vec2(s * gap, -high)), vec2(-s, 0.0), EK_HAND, EP_HAUNT, b.warn && er_hot(b) ? 2 : (b.live && b.f < 1.0 ? 2 : 0));
			if (g.a > 0.0) {
				return g;
			}
			if (b.warn) {
				g = ek_put(h, gb_snap(h.o + vec2(s * gap, 8.0)), vec2(-s, 0.0), EK_HAND, EP_HAUNT, 3);
				if (g.a > 0.0) {
					return g;
				}
			}
		}
		if (!b.warn) {
			vec4 g = ek_around(h, h.o, 7.0, h.seed, h.rad - 18.0 + min(b.f, 3.0) * 4.0, EK_SPARK, EP_SPARK, 0, 0);
			if (g.a > 0.0) {
				return g;
			}
			g = so_split(h, h.o, 9.0, 10.0, h.rad - 4.0, h.seed);
			if (g.a > 0.0) {
				return g;
			}
		}
	}
	return so_base(h, P, b, false);
}

// Cortina Fantasma: o pano carmim atravessa o palco com franja dourada na frente e argolas atrás; máscaras costuradas nele.
vec4 ek_curtain(Hz h, EPal P, BC b) {
	float x = h.lp.x;
	float y = h.lp.y;
	float w = h.rad;
	float q = max(0.0, b.aft) / 0.45;
	if (x < 0.0 || x > h.len || bayer4(h.cell) < q) {
		return vec4(0.0);
	}
	float wave = sin(x * 0.09 + b.fr * 0.35) * 3.0;
	if (b.warn) { // o pano desce de cima; no chão, a faixa e para onde vai
		float drop = floor(b.u * 8.0) / 8.0;
		float lead = mod(y - b.fr * 5.0 + abs(mod(x, 64.0) - 32.0) * 0.8, 60.0);
		if (y > w && y < w + 70.0 && lead < 10.0) {
			return vec4(lead < PX || lead > 8.0 ? SO_INK : P.c, 1.0);
		}
		if (abs(y) < w && abs(y) > w - PX * 2.0) {
			return vec4(P.c, mod(x, 20.0) < 13.0 ? 1.0 : 0.0);
		}
		if (abs(y) > w || bayer4(h.cell) > drop) {
			return vec4(0.0);
		}
	}
	if (abs(y) > w + 2.0) {
		return vec4(0.0);
	}
	float near = min(x, h.len - x); // as pontas da cortina são barras enroladas: onde a passagem começa
	if (near < 10.0) {
		return vec4(near < PX || near > 8.0 ? SO_INK : (near < 5.0 ? P.w : P.a1), 1.0);
	}
	float id = floor(x / 150.0);
	vec4 g = ek_put(h, gb_snap(br_w(h, vec2((id + 0.5) * 150.0, -2.0))), SO_R, EK_FACE, EP_FACE, 0);
	if (g.a > 0.0 && (id + 0.5) * 150.0 < h.len - 30.0 && !b.warn) {
		return g;
	}
	if (y > w - 10.0) { // franja
		return vec4(y > w - 2.0 ? SO_INK : (mod(floor(x / PX), 4.0) < 1.0 ? SO_INK : (y > w - 6.0 ? vec3(0.90, 0.64, 0.24) : vec3(1.0, 0.88, 0.50))), 1.0);
	}
	if (y < -w + 8.0) { // argolas
		float ring = length(vec2(mod(x, 28.0) - 14.0, y + w - 4.0));
		return ring < 6.0 ? vec4(ring < 2.5 ? SO_INK : vec3(1.0, 0.82, 0.42), 1.0) : (y > -w + 4.0 ? vec4(SO_INK, 1.0) : vec4(0.0));
	}
	float fold = sin((x + wave * 2.0) * 0.21 + sin(y * 0.08));
	vec3 cloth = fold > 0.55 ? vec3(0.90, 0.36, 0.38) : (fold > -0.1 ? vec3(0.70, 0.20, 0.28) : (fold > -0.7 ? vec3(0.48, 0.11, 0.23) : vec3(0.27, 0.06, 0.18)));
	return vec4(cloth, 1.0);
}

// Investida Sombria: a cabeça do Haunter corre a pista com as mãos na frente; ficam as marcas de mão.
vec4 ek_rush(Hz h, EPal P, BC b) {
	float x = h.lp.x;
	float run = b.warn ? h.len * fract(b.u * 2.0) : h.len * clamp(b.sq / max(h.act, 0.05), 0.0, 1.0);
	if (b.aft < 0.0) {
		vec4 g = ek_put(h, gb_snap(br_w(h, vec2(min(run + (b.warn ? 0.0 : 34.0), h.len - 10.0), 0.0))), h.ax, EK_HAUNT, EP_HAUNT, b.warn ? (er_hot(b) ? 2 : 1) : (b.f < 1.0 ? 2 : 0));
		if (g.a > 0.0) {
			return g;
		}
	}
	float k = floor(x / 46.0);
	float side = mod(k, 2.0) < 1.0 ? 15.0 : -15.0;
	float seen = b.warn ? h.len * min(1.0, b.u * 1.5) : min(run, h.len);
	if (x > 24.0 && (k + 0.5) * 46.0 < seen && bayer4(h.cell) > max(0.0, b.aft) / 0.45 - 0.2) {
		vec4 g = ek_put(h, gb_snap(br_w(h, vec2((k + 0.5) * 46.0, side))), h.ax, EK_PRINT, EP_PRINT, b.warn && er_hot(b) ? 2 : 0);
		if (g.a > 0.0) {
			return g;
		}
	}
	return so_base(h, P, b, false);
}

// Garra Sombria: três rasgos que cobrem o leque; no aviso, só os fios; no golpe, abrem e soltam lascas.
vec4 ek_claw(Hz h, EPal P, BC b) {
	float q = max(0.0, b.aft) / 0.45;
	float x = h.lp.x / h.reach;
	if (x > 0.12 && x < 1.0 && b.sd < 4.0 && bayer4(h.cell) > q - 0.1) {
		for (int k = -2; k <= 2; k++) {
			float mid = float(k) * 0.42 * h.rad;
			float d = (b.a - mid - 0.05 * sin(x * 7.0 + float(k))) * b.r;
			float shape = sin(clamp((x - 0.12) / 0.86, 0.0, 1.0) * PI);
			float fat = b.warn ? PX * (er_hot(b) ? 2.0 : 1.0) : (b.f < 1.0 ? 14.0 : 10.0) * shape;
			if (b.warn && x > b.u * 1.25) {
				continue;
			}
			if (abs(d) < fat) {
				return b.warn ? vec4(P.c, mod(h.lp.x, 16.0) < 11.0 ? 1.0 : 0.0) : vec4(abs(d) < fat * 0.35 ? vec3(1.0) : (d < 0.0 ? EK_RAMP[32] : EK_RAMP[31]), 1.0);
			}
			if (abs(d) < fat + PX * 1.5) {
				return vec4(SO_INK, 1.0);
			}
		}
	}
	if (b.warn) { // a mão armada na origem do leque
		vec4 g = ek_put(h, gb_snap(br_w(h, vec2(58.0, 0.0))), h.ax, EK_HAND, EP_SABLE, er_hot(b) ? 2 : 1);
		if (g.a > 0.0) {
			return g;
		}
	}
	return so_base(h, P, b, er_locked(h));
}

// Emboscada: dois olhos de cristal se abrem na poça de sombra; no golpe o Sableye salta dela.
vec4 ek_ambush(Hz h, EPal P, BC b) {
	vec2 c = gb_snap(h.o);
	float q = max(0.0, b.aft) / 0.45;
	if (b.warn) {
		float n = floor(b.u * 8.0) / 8.0;
		vec2 e = (h.cw - c) / vec2(1.0, 0.72);
		for (int k = 0; k < 2; k++) {
			vec2 d = e - vec2(k == 0 ? -17.0 : 17.0, 0.0);
			float lid = 11.0 * min(1.0, n * 1.6);
			float v = abs(d.x) / 14.0 + abs(d.y) / max(lid, 1.0);
			if (v < 1.0 && b.u > 0.15) {
				return vec4(v < 0.4 ? vec3(1.0) : (er_hot(b) ? P.a1 : EK_RAMP[38]), 1.0);
			}
		}
		float pool = h.rad * (0.35 + 0.55 * n) + 4.0 * sin(b.a * 7.0 + b.fr * 0.6);
		if (length(e) < pool && bayer4(h.cell) < 0.86) {
			return vec4(length(e) > pool - 5.0 ? EK_RAMP[52] : EK_RAMP[50], 1.0);
		}
		return so_base(h, P, b, false);
	}
	if (bayer4(h.cell) > q - 0.1) {
		vec4 g = ek_put(h, c - vec2(0.0, b.f < 1.0 ? 26.0 : 14.0), SO_R, EK_SABLE, EP_SABLE, b.live && b.f < 1.0 ? 2 : 0);
		if (g.a > 0.0) {
			return g;
		}
		g = ek_around(h, c, 6.0, 0.5, h.rad - 24.0, EK_CLAW, EP_CLAW, 0, 1);
		if (g.a > 0.0) {
			return g;
		}
	}
	return so_base(h, P, b, false);
}

// As duas arcadas do sorriso do Gengar. `ax` é o rumo da boca; `mid` o meio dela.
vec4 ek_teeth(Hz h, vec2 mid, vec2 ax, float gap, int mode) {
	vec2 up = vec2(-ax.y, ax.x);
	for (int k = 0; k < 2; k++) {
		float s = k == 0 ? -1.0 : 1.0;
		vec4 g = ek_ink(h, e4_spr_raw(h, gb_snap(mid + up * s * gap), ax, EK_GRIN, k == 1), EP_GRIN, mode);
		if (g.a > 0.0) {
			return g;
		}
	}
	return vec4(0.0);
}

// Sorriso: a boca do Gengar abre em volta do leque e fecha; os dentes ficam marcados no palco.
vec4 ek_grin(Hz h, EPal P, BC b) {
	float q = max(0.0, b.aft) / 0.45;
	float mid = h.reach * 0.62;
	float wide = mid * sin(h.rad) * 0.9 + 16.0;
	float gap = b.warn ? wide + 8.0 * mod(floor(b.u * 8.0), 2.0) : (b.f < 1.0 ? 34.0 : 26.0);
	if (bayer4(h.cell) > q - 0.1) {
		vec4 g = ek_teeth(h, br_w(h, vec2(mid, 0.0)), h.ax, gap, ek_mode(b));
		if (g.a > 0.0) {
			return g;
		}
	}
	if (b.sd < 0.0 && b.r > 36.0) { // a língua, em ondas, dentro da boca
		float tongue = abs(h.lp.y + 7.0 * sin(h.lp.x * 0.05 - b.fr * 0.5)) - (10.0 + h.lp.x * 0.07);
		if (!b.warn && tongue < 0.0 && bayer4(h.cell) > q) {
			return vec4(tongue > -PX * 2.0 ? SO_INK : (abs(h.lp.y + 7.0 * sin(h.lp.x * 0.05 - b.fr * 0.5)) < PX ? vec3(0.60, 0.14, 0.34) : vec3(0.94, 0.42, 0.58)), 1.0);
		}
		float tw = 24.0;
		float row = floor((h.lp.x - 36.0) / 60.0);
		float fx = h.lp.x - 36.0 - row * 60.0;
		float fy = mod(h.lp.y, tw);
		if (b.warn && b.u * h.reach > h.lp.x && fx < 22.0 && (fx < PX || fx > 20.0 || fy < PX)) {
			return vec4(P.c, 1.0);
		}
		if (!b.warn && fx < 22.0 && bayer4(h.cell) > q - 0.1) {
			return vec4(fx < PX || fy < PX ? EK_RAMP[46] : SO_INK, 1.0);
		}
	}
	return so_base(h, P, b, er_locked(h));
}

// Mão da sombra (Mergulho na Sombra): a poça sobe, a mão rompe e fecha o punho no golpe.
vec4 ek_reach(Hz h, EPal P, BC b) {
	vec2 c = gb_snap(h.o);
	float q = max(0.0, b.aft) / 0.45;
	float n = b.warn ? floor(b.u * 8.0) / 8.0 : 1.0;
	float lift = b.warn ? 34.0 - 40.0 * n : (b.live ? 34.0 : 34.0 - 60.0 * q);
	vec2 at = c - vec2(0.0, lift);
	if ((!b.warn || b.u > 0.3) && h.cw.y < c.y + 12.0 && bayer4(h.cell) > q - 0.1) {
		vec4 g = ek_put(h, gb_snap(at), SO_R, EK_REACH, EP_DARK, b.warn ? (er_hot(b) ? 2 : 0) : (b.f < 1.0 ? 2 : 0));
		if (g.a > 0.0) {
			return g;
		}
	}
	vec2 e = (h.cw - c) / vec2(1.0, 0.75);
	float pool = h.rad * (b.warn ? 0.3 + 0.5 * n : 0.8) + 3.0 * sin(b.a * 6.0 + b.fr * 0.7);
	if (length(e) < pool && bayer4(h.cell) > q * 1.2 - 0.1) {
		return vec4(length(e) > pool - 4.0 ? EK_RAMP[52] : EK_RAMP[50], 1.0);
	}
	if (!b.warn) {
		vec4 g = so_split(h, h.o, 8.0, pool, h.rad, h.seed);
		if (g.a > 0.0 && bayer4(h.cell) > q) {
			return g;
		}
	}
	return so_base(h, P, b, false);
}

// Bote do fim do Mergulho: o sorriso sobe inteiro do chão, abre e fecha.
vec4 ek_bite(Hz h, EPal P, BC b) {
	float q = max(0.0, b.aft) / 0.45;
	float gap = b.warn ? 28.0 + 26.0 * floor(b.u * 6.0) / 6.0 : (b.f < 1.0 ? 32.0 : 25.0);
	if (bayer4(h.cell) > q - 0.1 && (b.u > 0.12 || !b.warn)) {
		vec4 g = ek_teeth(h, h.o, SO_R, gap, ek_mode(b));
		if (g.a > 0.0) {
			return g;
		}
		if (!b.warn) {
			g = ek_around(h, h.o, 8.0, 0.2, h.rad - 10.0, EK_SPARK, EP_SPARK, 0, 0);
			if (g.a > 0.0) {
				return g;
			}
		}
	}
	float pool = h.rad * 0.86 + 3.0 * sin(b.a * 6.0 + b.fr * 0.7);
	if (b.r < pool && bayer4(h.cell) > max(q, 0.16)) {
		return vec4(b.r > pool - 5.0 ? EK_RAMP[52] : EK_RAMP[50], 1.0);
	}
	return so_base(h, P, b, false);
}

// Teatro de Sombras: a lanterna projeta uma tira de luz no palco e a sombra (cão, pássaro ou coelho) corre por ela.
vec4 ek_play(Hz h, EPal P, BC b) {
	float x = h.lp.x;
	float q = max(0.0, b.aft) / 0.45;
	if (x < 0.0 || x > h.len) {
		return so_base(h, P, b, false);
	}
	int who = EK_DOG + int(mod(floor(abs(h.o.x + h.o.y) * 0.13), 3.0));
	float step = 128.0;
	float go = b.warn ? floor(b.u * 10.0) * 4.0 : 40.0 + b.sq * 420.0;
	float mid = (floor((x - go) / step) + 0.5) * step + go;
	float seen = b.warn ? h.len * min(1.0, b.u * 1.8) : h.len;
	if (mid > 24.0 && mid < min(seen, h.len - 20.0) && bayer4(h.cell) > q - 0.1) {
		vec4 g = ek_put(h, gb_snap(br_w(h, vec2(mid, 0.0))), h.ax, who, EP_DARK, b.live && b.f < 1.0 ? 2 : 0);
		if (g.a > 0.0) {
			return b.live && b.f < 1.0 && g.r > 0.9 ? vec4(EK_RAMP[53], 1.0) : g;
		}
	}
	float edge = h.rad - abs(h.lp.y);
	if (edge > 0.0 && x < seen && bayer4(h.cell) > q) {
		if (edge < PX * 2.0) {
			return vec4(edge < PX ? SO_INK : P.w, 1.0);
		}
		return bayer4(h.cell) < (b.warn ? (er_hot(b) ? 0.85 : 0.42) : 0.95) ? vec4(vec3(0.98, 0.88, 0.66) * (b.warn ? 0.86 : 1.0), 1.0) : vec4(0.0);
	}
	return so_base(h, P, b, false);
}

// O que voa: a figura, a mira pontilhada no aviso e o fio atrás.
vec4 ek_flyer(Hz h, EPal P, BC b, int id, int rp, vec2 dir, bool fan) {
	vec4 g = ek_put(h, gb_snap(h.o + (b.warn && fan ? h.ax * 72.0 : vec2(0.0))), dir, id, rp, b.warn ? (er_hot(b) ? 2 : 1) : 0);
	if (g.a > 0.0) {
		return g;
	}
	float oy = floor(h.lp.y / PX + 0.5);
	float ox = floor(h.lp.x / PX);
	if (b.warn) {
		return h.lp.x > 24.0 && h.lp.x < 100.0 && abs(oy) < 1.5 && mod(ox - b.fr * 3.0, 9.0) < 5.0 ? vec4(oy == 0.0 ? P.c : SO_INK, 1.0) : vec4(0.0);
	}
	if (h.lp.x < -12.0 && h.lp.x > -60.0) {
		if (id == EK_PEARL) { // o fio do colar, com contas que vêm atrás
			float bead = mod(-h.lp.x - 12.0, 16.0) - 8.0;
			float r = length(vec2(bead, h.lp.y - 3.0 * sin(h.lp.x * 0.12 + b.fr)));
			return r < 6.0 ? vec4(r > 4.0 ? SO_INK : EK_RAMP[r < 2.0 ? 7 : 6], 1.0) : (abs(h.lp.y - 3.0 * sin(h.lp.x * 0.12 + b.fr)) < PX * 0.6 ? vec4(P.w, 1.0) : vec4(0.0));
		}
		if (abs(oy) == 4.0 && mod(ox + b.fr * 3.0 + oy * 3.0, 11.0) < 7.0) {
			return vec4(EK_RAMP[rp * 5 + 2], 1.0);
		}
	}
	return e4_rim(P, b.sd, h.cell, 1.0);
}

vec4 gym_ecruteak(Hz h, int n) {
	BC b = e4_bc(h, length(h.lp));
	EPal P = ek_pal();
	if (n == EK_K_WAIL) return ek_wail(h, P, b);
	if (n == EK_K_CLAP) return ek_clap(h, P, b);
	if (n == EK_K_CURTAIN) return ek_curtain(h, P, b);
	if (n == EK_K_RUSH) return ek_rush(h, P, b);
	if (n == EK_K_CLAW) return ek_claw(h, P, b);
	if (n == EK_K_AMBUSH) return ek_ambush(h, P, b);
	if (n == EK_K_GRIN) return ek_grin(h, P, b);
	if (n == EK_K_REACH) return ek_reach(h, P, b);
	if (n == EK_K_BITE) return ek_bite(h, P, b);
	if (n == EK_K_PLAY) return ek_play(h, P, b);
	if (n == EK_K_PEARL) return ek_flyer(h, P, b, EK_PEARL, EP_PEARL, SO_R, true);
	if (n == EK_K_WISP) return ek_flyer(h, P, b, EK_WISP + int(mod(floor(b.fr / 2.0), 2.0)), EP_WISP, SO_R, false);
	if (n == EK_K_GEM) return ek_flyer(h, P, b, EK_GEM, EP_GEM, h.ax, true);
	return n == EK_K_BALL ? ek_flyer(h, P, b, EK_BALL, EP_BALL, vec2(cos(floor(b.fr) * 0.5), sin(floor(b.fr) * 0.5)), true) : sk_basic(h);
}
