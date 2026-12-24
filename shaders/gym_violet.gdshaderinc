// Desenhos dos golpes da equipe do Falkner (Ginásio de Violet, plano 2026-12-24-johto, J2). VF_K_* é a ordem de
// GymMon.E4_SKINS[GymMon.VIOLET]. Atlas: assets/vfx/violet_motifs.png (tools/make_violet_motifs.py; as 75 primeiras células são as
// do Ancião Li). O piso da arena é madeira clara: avisos em magenta e branco, com contorno quase preto.

const int VF_K_HOOT = 0;
const int VF_K_HYPNO = 1;
const int VF_K_POUNCE = 2;
const int VF_K_DRILL = 3;
const int VF_K_PECK = 4;
const int VF_K_BLADE = 5;
const int VF_K_STEEL = 6;
const int VF_K_SPIKES = 7;
const int VF_K_QUILL = 8;
const int VF_K_GALE = 9;
const int VF_K_TWISTER = 10;
const int VF_K_BRAVE = 11;
const int VF_K_DANCE = 12;
const int VF_K_PLUME = 13;
const int VF_K_DIVE = 14;

const int VI_HOOT = 75;
const int VI_DRILL = 76;
const int VI_BEAK = 77;
const int VI_BLADE = 78;
const int VI_STEEL = 79;
const int VI_CALTROP = 80;
const int VI_GALE = 81;
const int VI_FUNNEL = 82;
const int VI_BIRD = 84;
const int VI_BIRD_T = 85;

const int VR_SOUND = 0;
const int VR_FEAROW = 1;
const int VR_WIND = 2;
const int VR_STEEL = 3;
const int VR_BIRD = 4;
const int VR_PLUME = 5;
const int VR_CLAW = 6;
// sombra, meio, luz, acento A, acento B
const vec3 VI_RAMP[35] = vec3[35](
	vec3(0.30, 0.20, 0.52), vec3(0.50, 0.36, 0.78), vec3(0.78, 0.68, 0.98), vec3(0.98, 0.78, 0.36), vec3(1.0, 1.0, 1.0), // som
	vec3(0.42, 0.18, 0.12), vec3(0.72, 0.36, 0.20), vec3(0.94, 0.62, 0.36), vec3(0.96, 0.78, 0.60), vec3(0.72, 0.46, 0.38), // Fearow
	vec3(0.14, 0.42, 0.56), vec3(0.32, 0.68, 0.80), vec3(0.76, 0.94, 0.98), vec3(0.94, 0.80, 0.46), vec3(1.0, 1.0, 1.0), // vento
	vec3(0.30, 0.36, 0.48), vec3(0.54, 0.62, 0.74), vec3(0.80, 0.87, 0.94), vec3(0.82, 0.20, 0.22), vec3(1.0, 1.0, 1.0), // aço
	vec3(0.42, 0.26, 0.18), vec3(0.70, 0.48, 0.30), vec3(0.98, 0.88, 0.66), vec3(0.88, 0.24, 0.26), vec3(1.0, 0.72, 0.32), // Pidgeot
	vec3(0.56, 0.40, 0.34), vec3(0.88, 0.72, 0.58), vec3(1.0, 0.94, 0.82), vec3(0.88, 0.24, 0.26), vec3(0.96, 0.72, 0.44), // pena
	vec3(0.62, 0.38, 0.10), vec3(0.92, 0.64, 0.22), vec3(1.0, 0.84, 0.46), vec3(0.84, 0.86, 0.94), vec3(1.0, 1.0, 1.0)); // garra

EPal vi_pal() {
	EPal P;
	P.o = SO_INK;
	P.d = vec3(0.48, 0.06, 0.34);
	P.m = vec3(0.62, 0.08, 0.44);
	P.c = vec3(0.86, 0.10, 0.46);
	P.w = vec3(1.0, 1.0, 1.0);
	P.a1 = vec3(1.0, 0.86, 0.30);
	P.a2 = vec3(0.76, 0.94, 0.98);
	return P;
}

// Modo 0 cheio; 1 fantasma; 2 clarão; 3 sombra pontilhada no chão.
vec4 vi_put(Hz h, vec2 c, vec2 dir, int id, int rp, int mode) {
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
		return bayer2(h.cell) < 0.6 ? vec4(VI_RAMP[rp * 5 + 2], 1.0) : vec4(0.0);
	}
	if (mode == 2) {
		return vec4(ix == 2 ? VI_RAMP[rp * 5 + 2] : vec3(1.0), 1.0);
	}
	return vec4(ix == 5 ? vec3(1.0) : VI_RAMP[rp * 5 + (ix <= 4 ? ix - 2 : ix - 3)], 1.0);
}

// O mais perto entre `n` iguais num círculo de raio `r`. `aim` 0 em pé, 1 para fora, 2 no rumo do giro.
vec4 vi_around(Hz h, vec2 c, float n, float a0, float r, int id, int rp, int mode, int aim) {
	vec2 d = h.cw - c;
	float sec = TAU / n;
	float an = a0 + floor((ang(d) - a0) / sec + 0.5) * sec;
	vec2 dir = vec2(cos(an), sin(an));
	return vi_put(h, gb_snap(c + dir * r), aim == 0 ? SO_R : (aim == 1 ? dir : vec2(-dir.y, dir.x)), id, rp, mode);
}

// Sombra no chão de quem vem do alto.
vec4 vi_shade(Hz h, vec2 c, vec2 size) {
	return length((h.cw - c) / size) < 1.0 && bayer2(h.cell) < 0.6 ? vec4(SO_INK, 0.75) : vec4(0.0);
}

// Voz Ecoada: pios em volta do anel, cada um aberto para fora; a brecha tem as duas beiras riscadas e uma seta de saída.
vec4 vi_hoot(Hz h, EPal P, BC b) {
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
			return vec4(P.a2 * 0.75, 1.0);
		}
	}
	float rr = b.warn ? 52.0 + 10.0 * mod(floor(b.u * 8.0), 2.0) : R;
	float n = max(6.0, floor(TAU * rr / 62.0));
	float sec = TAU / n;
	float an = (floor(b.a / sec) + 0.5) * sec;
	if (abs(an) > gap + 20.0 / rr) {
		vec4 g = vi_put(h, gb_snap(br_w(h, vec2(cos(an), sin(an)) * rr)), h.ax * cos(an) + h.ay * sin(an), VI_HOOT, VR_SOUND, b.warn ? (er_hot(b) ? 2 : 1) : (b.live && b.f < 1.0 ? 2 : 0));
		if (g.a > 0.0 && bayer4(h.cell) > q - 0.1) {
			return g;
		}
	}
	if (b.warn) { // a área que o anel vai varrer
		float back = b.r - h.reach;
		return aa > gap && back > -PX && back < PX && fract(b.a * h.reach / 28.0) < 0.6 ? vec4(back < 0.0 ? P.c : SO_INK, 1.0) : vec4(0.0);
	}
	if (b.live && b.sd < 0.0) {
		return abs(abs(b.r - R) - h.thick * 0.5) < PX * 1.5 ? vec4(P.c, 1.0) : (bayer4(h.cell) < 0.3 ? vec4(VI_RAMP[0], 0.8) : vec4(0.0));
	}
	return b.live ? e4_rim(P, b.sd, h.cell, 1.0) : vec4(0.0);
}

// Bote: a sombra da coruja abre no chão, as garras vêm por cima e fecham dos dois lados.
vec4 vi_pounce(Hz h, EPal P, BC b) {
	vec2 c = gb_snap(h.o);
	if (b.warn) {
		float n = floor(b.u * 8.0) / 8.0;
		float up = 150.0 * (1.0 - n * n);
		for (int k = 0; k < 2; k++) {
			float s = k == 0 ? -1.0 : 1.0;
			vec4 g = vi_put(h, gb_snap(c + vec2(s * 40.0, -up - 26.0)), normalize(vec2(-s * 0.3, 1.0)), SO_TALON, VR_CLAW, er_hot(b) ? 2 : (b.u > 0.35 ? 0 : 1));
			if (g.a > 0.0) {
				return g;
			}
		}
		vec4 g = so_base(h, P, b, false);
		if (g.a > 0.0) {
			return g;
		}
		return vi_put(h, c, vec2(0.0, -1.0), VI_BIRD, VR_SOUND, 3);
	}
	float q = max(0.0, b.aft) / 0.45;
	float shut = b.f < 1.0 ? 62.0 : 46.0;
	if (bayer4(h.cell) > q - 0.1) {
		for (int k = 0; k < 2; k++) {
			float s = k == 0 ? -1.0 : 1.0;
			vec4 g = vi_put(h, gb_snap(c + vec2(s * shut, -10.0)), normalize(vec2(-s, 0.35)), SO_TALON, VR_CLAW, b.f < 1.0 ? 2 : 0);
			if (g.a > 0.0) {
				return g;
			}
		}
		vec4 g = vi_around(h, c, 8.0, h.seed, h.rad - 12.0 + b.f * 2.0, SO_FEATHER, VR_PLUME, 0, 2);
		if (g.a > 0.0) {
			return g;
		}
		g = so_split(h, c, 9.0, 8.0, h.rad - 6.0, h.seed);
		if (g.a > 0.0) {
			return g;
		}
	}
	return so_base(h, P, b, false);
}

// Trilha de investida: divisas no aviso e, depois do golpe, dois riscos com a madeira nova à mostra.
vec4 vi_track(Hz h, EPal P, BC b, float run, float gap) {
	float x = h.lp.x;
	if (b.warn) {
		float w = mod(x + abs(h.lp.y) * 0.8 - b.fr * 10.0, 72.0);
		if (x > 30.0 && x < h.len - 6.0 && abs(h.lp.y) < h.rad * 0.55 && w < 12.0) {
			return w < PX || w >= 10.0 ? vec4(SO_INK, 1.0) : vec4(er_hot(b) ? P.w : P.c, 1.0);
		}
		return vec4(0.0);
	}
	if (x > 0.0 && x < min(run, h.len) && bayer4(h.cell) > max(0.0, b.aft) / 0.45 - 0.2) {
		float g = abs(abs(h.lp.y) - gap + 4.0 * sin(x / 13.0));
		if (g < PX * 2.0 && mod(x + h.seed * 40.0, 90.0) < 76.0) {
			return g < PX ? vec4(VI_RAMP[27], 1.0) : vec4(SO_INK, 1.0);
		}
	}
	return vec4(0.0);
}

float vi_run(Hz h, BC b) {
	return b.warn ? h.len * fract(b.u * 2.0) : h.len * clamp(b.sq / max(h.act, 0.05), 0.0, 1.0);
}

// Bico Broca: o bico girando corre na frente do corpo e deixa a rosca aberta no piso.
vec4 vi_drill(Hz h, EPal P, BC b) {
	float run = vi_run(h, b);
	if (b.aft < 0.0) {
		vec2 at = br_w(h, vec2(min(run + (b.warn ? 0.0 : 56.0), h.len - 10.0), 0.0));
		vec4 g = vi_put(h, gb_snap(at), h.ax, VI_DRILL, VR_FEAROW, b.warn ? (er_hot(b) ? 2 : 1) : (mod(b.f, 3.0) < 1.0 ? 2 : 0));
		if (g.a > 0.0) {
			return g;
		}
	}
	if (!b.warn && h.lp.x > 0.0 && h.lp.x < min(run, h.len) && bayer4(h.cell) > max(0.0, b.aft) / 0.45 - 0.2) {
		float s = abs(h.lp.y - sin(h.lp.x / 12.0) * h.rad * 0.55); // rosca
		if (s < PX * 3.0) {
			return s < PX * 1.5 ? vec4(SO_INK, 1.0) : vec4(VI_RAMP[27], 1.0);
		}
	}
	vec4 g = b.warn ? vi_track(h, P, b, run, h.rad * 0.6) : vec4(0.0);
	return g.a > 0.0 ? g : so_base(h, P, b, false);
}

// Fúria de Bicadas: a cabeça do Fearow desce a pique em cada marca e racha a tábua.
vec4 vi_peck(Hz h, EPal P, BC b) {
	vec2 c = gb_snap(h.o);
	float n = b.warn ? floor(b.u * 8.0) / 8.0 : 1.0;
	float up = b.warn ? 130.0 * (1.0 - n * n) : (b.live ? 0.0 : 90.0 * b.aft / 0.45);
	float q = max(0.0, b.aft) / 0.45;
	vec4 g = vi_put(h, gb_snap(c - vec2(0.0, up + 40.0)), vec2(0.0, 1.0), VI_BEAK, VR_FEAROW, b.warn ? (er_hot(b) ? 2 : (b.u < 0.25 ? 1 : 0)) : (b.live && b.f < 1.0 ? 2 : 0));
	if (g.a > 0.0 && bayer4(h.cell) > q - 0.1) {
		return g;
	}
	if (b.warn) {
		g = so_base(h, P, b, false);
		return g.a > 0.0 ? g : vi_shade(h, c, vec2(8.0 + 16.0 * n, 6.0 + 9.0 * n));
	}
	if (bayer4(h.cell) > q - 0.3) {
		g = so_split(h, c, 8.0, 4.0, h.rad - 4.0, h.seed);
		if (g.a > 0.0) {
			return g;
		}
		g = vi_around(h, c, 5.0, h.seed, min(h.rad - 8.0, 20.0 + b.f * 8.0), SO_FEATHER, VR_FEAROW, 0, 1);
		if (g.a > 0.0) {
			return g;
		}
	}
	return so_base(h, P, b, false);
}

// O que voa em linha: a figura de ponta, a mira no aviso e o risco atrás.
vec4 vi_flyer(Hz h, EPal P, BC b, int id, int rp, bool roll) {
	vec2 dir = h.ax;
	if (roll && !b.warn) { // a pena da dança rola enquanto voa
		float a = b.fr * 0.7;
		dir = h.ax * cos(a) + h.ay * sin(a);
	}
	vec4 g = vi_put(h, gb_snap(h.o), dir, id, rp, b.warn ? (er_hot(b) ? 2 : 1) : 0);
	if (g.a > 0.0) {
		return g;
	}
	float oy = floor(h.lp.y / PX + 0.5);
	float ox = floor(h.lp.x / PX);
	if (b.warn) {
		return h.lp.x > 24.0 && h.lp.x < 84.0 && abs(oy) < 1.5 && mod(ox - b.fr * 3.0, 9.0) < 5.0 ? vec4(oy == 0.0 ? P.c : SO_INK, 1.0) : vec4(0.0);
	}
	if (h.lp.x < -16.0 && h.lp.x > -54.0 && abs(oy) == 4.0 && mod(ox + b.fr * 3.0 + oy * 3.0, 11.0) < 7.0) {
		return vec4(rp == VR_STEEL ? VI_RAMP[15] : VI_RAMP[11], 1.0);
	}
	return e4_rim(P, b.sd, h.cell, 1.0);
}

// Asa de Aço: a asa corre o corte de ponta a ponta; o corte fica aberto, com o fio de metal.
vec4 vi_steel(Hz h, EPal P, BC b) {
	float x = h.lp.x;
	float run = b.warn ? 34.0 : h.len * clamp(b.sq / max(h.act * 0.7, 0.05), 0.0, 1.0);
	float q = max(0.0, b.aft) / 0.45;
	if (b.aft < 0.0) {
		for (int k = 0; k < 2; k++) { // uma asa de cada ponta
			float s = k == 0 ? 1.0 : -1.0;
			vec2 at = br_w(h, vec2(k == 0 ? run : h.len - run, 0.0));
			vec4 g = vi_put(h, gb_snap(at), h.ax * s, VI_STEEL, VR_STEEL, b.warn ? (er_hot(b) ? 2 : 0) : (b.f < 1.0 ? 2 : 0));
			if (g.a > 0.0) {
				return g;
			}
		}
	}
	if (!b.warn && (x < run || x > h.len - run) && x > 0.0 && x < h.len && bayer4(h.cell) > q - 0.1) {
		float open = h.rad * 0.62 * sin(3.14159 * x / h.len) * (1.0 - 0.6 * q);
		float y = abs(h.lp.y);
		if (y < open) {
			return y > open - PX * 2.0 ? vec4(SO_INK, 1.0) : (h.lp.y < 0.0 ? vec4(1.0) : vec4(VI_RAMP[17], 1.0));
		}
	}
	vec4 g = b.warn && abs(h.lp.y) < PX && mod(x - b.fr * 8.0, 28.0) < 14.0 ? vec4(P.c, 1.0) : vec4(0.0);
	return g.a > 0.0 ? g : so_base(h, P, b, false);
}

// Estrepes: caem do alto e ficam no piso; ferem enquanto estão lá.
vec4 vi_spikes(Hz h, EPal P, BC b) {
	vec2 c = gb_snap(h.o);
	float n = b.warn ? floor(b.u * 8.0) / 8.0 : 1.0;
	float up = 90.0 * (1.0 - n * n);
	float q = max(0.0, b.aft) / 0.45;
	bool glint = b.live && mod(b.fr + floor(h.seed * 9.0), 14.0) < 2.0;
	for (int k = 0; k < 3; k++) {
		vec2 o = k == 0 ? vec2(-15.0, -10.0) : (k == 1 ? vec2(15.0, -6.0) : vec2(0.0, 14.0));
		vec4 g = vi_put(h, gb_snap(c + o - vec2(0.0, up)), SO_R, VI_CALTROP, VR_STEEL, (b.live && b.f < 1.0) || (glint && k == 1) ? 2 : 0);
		if (g.a > 0.0 && bayer4(h.cell) > q - 0.1) {
			return g;
		}
	}
	vec4 g = b.warn ? so_base(h, P, b, false) : vec4(0.0);
	if (g.a > 0.0) {
		return g;
	}
	if (b.live && abs(b.sd + PX) < PX && fract((b.m + b.fr * 2.0) / 18.0) < 0.6) {
		return vec4(b.sd > -PX ? SO_INK : P.c, 1.0);
	}
	return b.aft < 0.0 ? vi_shade(h, c + vec2(0.0, 8.0), vec2(26.0, 16.0)) : vec4(0.0);
}

// Rajada: volutas de vento marcham pelo leque, com penas soltas no meio.
vec4 vi_gale(Hz h, EPal P, BC b) {
	float q = max(0.0, b.aft) / 0.45;
	if (b.sd < 0.0 && b.r > 34.0 && bayer4(h.cell) > q - 0.1) {
		float step = 84.0;
		float go = b.fr * (b.warn ? 4.0 : 16.0);
		float mid = (floor((b.r - go) / step) + 0.5) * step + go;
		float sec = min(0.5, 78.0 / max(mid, 60.0));
		float ring = floor((b.r - go) / step);
		float an = (floor(b.a / sec) + 0.5) * sec;
		if (abs(an) < h.rad - 0.12 && mid < h.reach - 26.0 && mid > 50.0) {
			vec2 dir = h.ax * cos(an) + h.ay * sin(an);
			bool plume = !b.warn && mod(ring + floor(b.a / sec), 3.0) < 1.0;
			vec4 g = vi_put(h, gb_snap(h.o + dir * mid), dir, plume ? SO_FEATHER : VI_GALE, plume ? VR_PLUME : VR_WIND, b.warn ? (er_hot(b) ? 2 : 1) : (b.live && b.f < 1.0 ? 2 : 0));
			if (g.a > 0.0) {
				return g;
			}
		}
		if (!b.warn && mod(b.a * 23.0 + floor(b.r / 40.0) * 0.37, 1.0) < 0.10 && mod(b.r - go, 60.0) < 34.0) {
			return vec4(1.0);
		}
	}
	return so_base(h, P, b, er_locked(h));
}

// Furacão: o funil no miolo e os braços de vento que giram até a beira da área.
vec4 vi_twister(Hz h, EPal P, BC b) {
	vec2 c = gb_snap(h.o);
	float q = max(0.0, b.aft) / 0.45;
	float grow = b.warn ? floor(b.u * 6.0) / 6.0 : 1.0;
	vec4 g = vi_put(h, c - vec2(0.0, 44.0), SO_R, VI_FUNNEL + int(mod(floor(b.fr / 2.0), 2.0)), VR_WIND, b.warn ? (er_hot(b) ? 2 : 1) : (b.live && b.f < 1.0 ? 2 : 0));
	if (g.a > 0.0 && bayer4(h.cell) > q - 0.1) {
		return g;
	}
	if (b.r < h.rad * max(0.35, grow) && b.r > 22.0 && bayer4(h.cell) > q - 0.1) {
		float arm = mod(b.a * 4.0 / TAU + b.r / 74.0 - b.fr * (b.warn ? 0.06 : 0.16), 1.0) * TAU * b.r / 4.0;
		float w = PX * (b.warn ? 1.0 : 2.0 + 2.0 * b.r / h.rad);
		if (arm < w + PX && mod(b.a * 7.0 + b.r / 21.0, 3.0) < 2.3) {
			return arm < w ? vec4(VI_RAMP[12], 1.0) : vec4(VI_RAMP[10] * 0.7, 1.0);
		}
		if (!b.warn) {
			g = vi_around(h, c, 5.0, b.fr * 0.42, h.rad * 0.72, SO_FEATHER, VR_PLUME, 0, 2);
			if (g.a > 0.0) {
				return g;
			}
		}
	}
	if (b.live && b.sd < 0.0 && b.sd > -PX * 2.0) {
		return fract((b.m + b.fr * 9.0) / 36.0) < 0.62 ? vec4(b.sd > -PX ? SO_INK : P.c, 1.0) : vec4(0.0);
	}
	return so_base(h, P, b, false);
}

// Ave Brava: a ave de vento em volta do corpo, de asas fechadas na mira e abertas no golpe.
vec4 vi_brave(Hz h, EPal P, BC b) {
	float run = vi_run(h, b);
	if (b.aft < 0.0) {
		vec2 at = br_w(h, vec2(min(run + (b.warn ? 0.0 : 26.0), h.len - 10.0), 0.0));
		vec4 g = vi_put(h, gb_snap(at), h.ax, b.warn ? VI_BIRD_T : VI_BIRD, b.warn ? VR_BIRD : VR_WIND, b.warn ? (er_hot(b) ? 2 : 1) : (mod(b.f, 4.0) < 1.0 ? 2 : 0));
		if (g.a > 0.0) {
			return g;
		}
	}
	float back = run - h.lp.x;
	if (!b.warn && back > 0.0 && back < 240.0 && h.lp.x > 0.0 && b.aft < 0.0) { // cauda de ar atrás dela
		float wide = h.rad * 0.9 * (1.0 - back / 260.0);
		float row = floor(h.lp.y / (PX * 3.0));
		if (abs(h.lp.y) < wide && h21(vec2(row, floor(h.seed * 50.0))) < 0.6 && mod(back + row * 37.0, 70.0) < 46.0) {
			return mod(floor(h.lp.y / PX), 3.0) < 1.0 ? vec4(VI_RAMP[10], 1.0) : vec4(1.0);
		}
	}
	vec4 g = vi_track(h, P, b, run, h.rad * 0.7);
	return g.a > 0.0 ? g : so_base(h, P, b, false);
}

// Pena do Voo Alto: desce a pique sobre a sombra e crava.
vec4 vi_plume(Hz h, EPal P, BC b) {
	vec2 c = gb_snap(h.o);
	if (b.warn) {
		float n = floor(b.u * 8.0) / 8.0;
		vec4 g = vi_put(h, gb_snap(c - vec2(0.0, 190.0 * (1.0 - n * n) + 34.0)), vec2(0.0, 1.0), SO_FEATHER, VR_PLUME, er_hot(b) ? 2 : 0);
		if (g.a > 0.0) {
			return g;
		}
		g = so_base(h, P, b, false);
		return g.a > 0.0 ? g : vi_shade(h, c, vec2(6.0 + 10.0 * n, 5.0 + 16.0 * n));
	}
	float q = max(0.0, b.aft) / 0.45;
	vec4 g = vi_put(h, c - vec2(0.0, 26.0), SO_R, SO_QUILL, VR_PLUME, b.live && b.f < 1.0 ? 2 : 0);
	if (g.a > 0.0 && bayer4(h.cell) > q - 0.1) {
		return g;
	}
	g = bayer4(h.cell) > q - 0.3 ? so_split(h, c, 8.0, 8.0, h.rad - 4.0, h.seed) : vec4(0.0);
	return g.a > 0.0 ? g : so_base(h, P, b, false);
}

// Mergulho: a sombra da ave cresce no chão, ela cai de bico e as volutas saem em roda.
vec4 vi_dive(Hz h, EPal P, BC b) {
	vec2 c = gb_snap(h.o);
	if (b.warn) {
		float n = floor(b.u * 8.0) / 8.0;
		vec4 g = vi_put(h, gb_snap(c - vec2(0.0, 230.0 * (1.0 - n * n) + 40.0)), vec2(0.0, 1.0), VI_BIRD_T, VR_BIRD, er_hot(b) ? 2 : 0);
		if (g.a > 0.0) {
			return g;
		}
		g = so_base(h, P, b, false);
		return g.a > 0.0 ? g : (b.u < 0.4 ? vi_shade(h, c, vec2(30.0 + 40.0 * n)) : vi_put(h, c, vec2(0.0, 1.0), VI_BIRD, VR_BIRD, 3));
	}
	float q = max(0.0, b.aft) / 0.45;
	if (bayer4(h.cell) > q - 0.1) {
		vec4 g = vi_put(h, c, vec2(0.0, 1.0), VI_BIRD, VR_BIRD, b.f < 1.0 ? 2 : 0);
		if (g.a > 0.0) {
			return g;
		}
		g = vi_around(h, c, 6.0, h.seed, h.rad - 24.0 + min(b.f, 3.0) * 4.0, VI_GALE, VR_WIND, b.f < 1.0 ? 2 : 0, 2);
		if (g.a > 0.0) {
			return g;
		}
		g = so_split(h, c, 11.0, 10.0, h.rad - 6.0, h.seed);
		if (g.a > 0.0) {
			return g;
		}
	}
	return so_base(h, P, b, false);
}

vec4 gym_violet(Hz h, int n) {
	BC b = e4_bc(h, length(h.lp));
	EPal P = vi_pal();
	if (n == VF_K_HOOT) {
		return vi_hoot(h, P, b);
	}
	if (n == VF_K_HYPNO) {
		return so_hypno(h, P, b);
	}
	if (n == VF_K_POUNCE) {
		return vi_pounce(h, P, b);
	}
	if (n == VF_K_DRILL) {
		return vi_drill(h, P, b);
	}
	if (n == VF_K_PECK) {
		return vi_peck(h, P, b);
	}
	if (n == VF_K_STEEL) {
		return vi_steel(h, P, b);
	}
	if (n == VF_K_SPIKES) {
		return vi_spikes(h, P, b);
	}
	if (n == VF_K_GALE) {
		return vi_gale(h, P, b);
	}
	if (n == VF_K_TWISTER) {
		return vi_twister(h, P, b);
	}
	if (n == VF_K_BRAVE) {
		return vi_brave(h, P, b);
	}
	if (n == VF_K_PLUME) {
		return vi_plume(h, P, b);
	}
	if (n == VF_K_DIVE) {
		return vi_dive(h, P, b);
	}
	if (n == VF_K_BLADE) {
		return vi_flyer(h, P, b, VI_BLADE, VR_WIND, false);
	}
	return n == VF_K_QUILL ? vi_flyer(h, P, b, SO_FEATHER, VR_STEEL, false) : (n == VF_K_DANCE ? vi_flyer(h, P, b, SO_FEATHER, VR_PLUME, true) : sk_basic(h));
}
