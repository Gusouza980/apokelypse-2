// Peças comuns dos golpes do Articuno, final das Ilhas Espuma (plano 2026-12-22-kanto-mapas-secretos, S3g). Incluído depois
// de elite_common por gym_hazard_frost (golpes do motor comum) e frost_gale (Rajada). Atlas:
// assets/vfx/frost_motifs.png (tools/make_frost_motifs.py).
// Linguagem da arena: o AVISO é brasa (vermelho-alaranjado, a única cor quente que não está no lugar), o GOLPE é gelo facetado
// de contorno azul quase preto, o SEGURO é verde-menta, o ECO é geada que some em pontilhado. Azul-claro com beira branca é
// o gelo que escorrega e verde-mar é a água: nenhum aviso usa essas duas.

const int FM_CREST0 = 44;
const int FM_SPLINT = 46;
const int FM_SPLINT_S = 47;
const int FM_SPEAR = 48;
const int FM_SPEAR_X = 49;
const int FM_BIRD0 = 50;
const int FM_BIRD_L0 = 52;
const int FM_FEATHER = 54;
const int FM_TALON = 56;
const int FM_RIDGE0 = 57;
const int FM_HAIL0 = 59;
const int FM_CHUNK0 = 61;
const int FM_FLAKE = 63;
const int FM_DENT = 65;
const int FM_WEDGE = 66;
const int FM_POW = 8; // estrela de impacto do Bruno (11: a oca)
const int FM_DUST0 = 14;

const int FR_ICE = 0;
const int FR_WARN = 1;
const int FR_BLUE = 2;
const int FR_SNOW = 3;
const int FR_DENT = 4;
const vec3 FM_RAMP[20] = vec3[20](
	vec3(0.045, 0.09, 0.16), vec3(0.23, 0.43, 0.60), vec3(0.47, 0.72, 0.84), vec3(0.75, 0.91, 0.96), // gelo
	vec3(0.13, 0.03, 0.03), vec3(0.50, 0.12, 0.07), vec3(0.98, 0.37, 0.14), vec3(1.0, 0.72, 0.36), // brasa (aviso)
	vec3(0.04, 0.07, 0.17), vec3(0.10, 0.27, 0.58), vec3(0.20, 0.48, 0.83), vec3(0.50, 0.77, 0.97), // pena
	vec3(0.17, 0.25, 0.34), vec3(0.45, 0.57, 0.66), vec3(0.70, 0.80, 0.86), vec3(0.90, 0.95, 0.97), // neve
	vec3(0.05, 0.05, 0.09), vec3(0.16, 0.20, 0.29), vec3(0.34, 0.48, 0.60), vec3(0.68, 0.84, 0.90)); // cova

const vec3 FM_INK = vec3(0.045, 0.09, 0.16);
const vec3 FM_HOT = vec3(0.98, 0.37, 0.14);
const vec3 FM_HOT_L = vec3(1.0, 0.80, 0.46);
const vec3 FM_PALE = vec3(0.88, 0.97, 1.0);
const vec3 FM_SAFE = vec3(0.21, 0.84, 0.59);
const vec3 FM_SAFE_L = vec3(0.75, 1.0, 0.84);

EPal fm_pal() {
	EPal P;
	P.o = vec3(0.13, 0.03, 0.03);
	P.d = vec3(0.50, 0.12, 0.07);
	P.m = vec3(0.86, 0.25, 0.10);
	P.c = FM_HOT;
	P.w = FM_HOT_L;
	P.a1 = FM_PALE;
	P.a2 = FM_SAFE;
	return P;
}

// Modo 0 cheio; 1 fantasma (contorno na cor do meio, miolo em xadrez); 2 realce de um quadro (claro, nunca branco cheio);
// 3 sombra no chão.
vec4 fm_ink(vec2 cell, int ix, int rp, int mode) {
	if (ix == 0) {
		return vec4(0.0);
	}
	if (mode == 3) {
		return ix == 1 || bayer2(cell) < 0.5 ? vec4(0.02, 0.03, 0.06, 0.85) : vec4(0.0);
	}
	if (mode == 1) {
		return ix == 1 ? vec4(FM_RAMP[rp * 4 + 2], 1.0) : (bayer2(cell) < 0.5 ? vec4(FM_RAMP[rp * 4 + 1], 1.0) : vec4(0.0));
	}
	if (ix == 1) {
		return vec4(FM_RAMP[rp * 4], 1.0);
	}
	int up = mode == 2 ? 1 : 0;
	return vec4(ix + up >= 5 ? (rp == FR_WARN ? FM_HOT_L : FM_PALE) : FM_RAMP[rp * 4 + min(ix, 4) - 1 + up], 1.0);
}

vec4 fm_put(Hz h, vec2 c, vec2 dir, int id, int rp, int mode) {
	return fm_ink(h.cell, e4_spr_raw(h, c, dir, id, false), rp, mode);
}

vec2 fm_snap(vec2 p) {
	return floor(p / PX) * PX;
}

vec2 fm_w(Hz h, vec2 l) {
	return h.o + h.ax * l.x + h.ay * l.y;
}

bool fm_hot(BC b) {
	return b.u > 0.72 && mod(b.fr, 2.0) < 1.0;
}

// O motivo mais perto entre `n` iguais num círculo. `aim`: 0 em pé, 1 para fora, −1 para dentro.
vec4 fm_around(Hz h, vec2 c, float n, float a0, float r, int id, int rp, int mode, int aim) {
	float sec = TAU / n;
	float an = a0 + floor((ang(h.cw - c) - a0) / sec + 0.5) * sec;
	vec2 dir = vec2(cos(an), sin(an));
	return fm_put(h, fm_snap(c + dir * r), aim == 0 ? vec2(1.0, 0.0) : dir * float(aim), id, rp, mode);
}

vec4 fm_puff(Hz h, vec2 c, float f) {
	int ix = e4_spr_raw(h, c, vec2(1.0, 0.0), FM_DUST0 + int(f), false);
	return ix == 0 ? vec4(0.0) : vec4(FM_RAMP[FR_SNOW * 4 + clamp(ix - 1, 0, 3)], 1.0);
}
