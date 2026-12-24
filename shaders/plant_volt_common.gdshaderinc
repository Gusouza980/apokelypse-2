// Peças comuns dos golpes da luta final da Usina (plano 2026-12-22-kanto-mapas-secretos, S1g). Incluído depois de
// elite_common por shaders/gym_hazard_plant.gdshader (golpes do motor comum) e por shaders/plant_grid.gdshader e
// shaders/plant_blast.gdshader (golpes da rede). Atlas: assets/vfx/plant_volt_motifs.png (tools/make_plant_volt_motifs.py).
// Linguagem da arena: o AVISO é cobre que esquenta (âmbar), o GOLPE é amarelo com miolo branco, o SEGURO é verde-água, o
// ECO é brasa e fumaça. Contorno sempre marrom quase preto. Ginásio de Vermilion avisa em azul-violeta: não se confundem.

const int PV_BIRD = 44;
const int PV_BIRD_L = 45;
const int PV_GASH = 46;
const int PV_DRILL0 = 47;
const int PV_QUILL = 50;
const int PV_QUILL_L = 51;
const int PV_BOLT = 52;
const int PV_BOLT_S = 53;
const int PV_SPEAR = 54;
const int PV_SPARK = 55;
const int PV_SPARK_S = 56;
const int PV_ZAP = 57;
const int PV_CURL = 58;
const int PV_PLUS = 59;
const int PV_MINUS = 60;
const int PV_PLUS_L = 61;
const int PV_CRATER = 33; // a cratera do Bruno (× 2)
const int PV_DUST0 = 14;

const int PR_VOLT = 0;
const int PR_COPPER = 1;
const int PR_STEEL = 2;
const int PR_SAFE = 3;
const int PR_SCORCH = 4;
const int PR_EMBER = 5;
const vec3 PV_RAMP[24] = vec3[24](
	vec3(0.09, 0.05, 0.02), vec3(0.93, 0.52, 0.08), vec3(1.0, 0.80, 0.20), vec3(1.0, 0.95, 0.56), // eletricidade
	vec3(0.09, 0.05, 0.02), vec3(0.45, 0.19, 0.07), vec3(0.93, 0.51, 0.12), vec3(1.0, 0.76, 0.32), // cobre quente
	vec3(0.05, 0.06, 0.09), vec3(0.36, 0.42, 0.48), vec3(0.67, 0.73, 0.77), vec3(0.93, 0.96, 0.97), // aço
	vec3(0.01, 0.08, 0.09), vec3(0.04, 0.27, 0.29), vec3(0.18, 0.74, 0.72), vec3(0.67, 1.0, 0.92), // seguro
	vec3(0.02, 0.02, 0.02), vec3(0.08, 0.06, 0.05), vec3(0.20, 0.13, 0.09), vec3(0.42, 0.22, 0.10), // queimado
	vec3(0.09, 0.03, 0.02), vec3(0.36, 0.08, 0.03), vec3(0.78, 0.24, 0.05), vec3(1.0, 0.52, 0.12)); // brasa

const vec3 PV_INK = vec3(0.09, 0.05, 0.02);
const vec3 PV_WARN = vec3(0.93, 0.51, 0.12);
const vec3 PV_GOLD = vec3(1.0, 0.80, 0.20);
const vec3 PV_PALE = vec3(1.0, 0.95, 0.56);
const vec3 PV_SAFE = vec3(0.18, 0.74, 0.72);
const vec3 PV_SAFE_L = vec3(0.67, 1.0, 0.92);

EPal pv_pal() {
	EPal P;
	P.o = PV_INK;
	P.d = vec3(0.45, 0.19, 0.07);
	P.m = vec3(1.0, 0.76, 0.32);
	P.c = PV_WARN;
	P.w = PV_PALE;
	P.a1 = PV_GOLD;
	P.a2 = PV_SAFE;
	return P;
}

// Cor do índice `ix` na rampa `rp`. Modo 0 cheio; 1 fantasma (contorno na cor do meio, miolo em xadrez); 2 clarão;
// 3 sombra no chão (pontilhado escuro).
vec4 pv_ink(vec2 cell, int ix, int rp, int mode) {
	if (ix == 0) {
		return vec4(0.0);
	}
	if (mode == 3) {
		return ix == 1 || bayer2(cell) < 0.5 ? vec4(0.02, 0.02, 0.03, 0.85) : vec4(0.0);
	}
	if (mode == 1) {
		return ix == 1 ? vec4(PV_RAMP[rp * 4 + 2], 1.0) : (bayer2(cell) < 0.5 ? vec4(PV_RAMP[rp * 4 + 1], 1.0) : vec4(0.0));
	}
	if (ix == 1) {
		return vec4(PV_RAMP[rp * 4], 1.0);
	}
	if (mode == 2) {
		return vec4(ix == 2 ? PV_PALE : vec3(1.0), 1.0);
	}
	if (ix <= 4) {
		return vec4(PV_RAMP[rp * 4 + ix - 1], 1.0);
	}
	return vec4(ix == 6 ? PV_GOLD : vec3(1.0), 1.0);
}

vec4 pv_put(Hz h, vec2 c, vec2 dir, int id, int rp, int mode) {
	return pv_ink(h.cell, e4_spr_raw(h, c, dir, id, false), rp, mode);
}

vec2 pv_snap(vec2 p) {
	return floor(p / PX) * PX;
}

// Raio ao longo de +x no referencial `o` (pixels de arte): nós a cada `seg`, alternando de lado até `amp`; miolo de
// meia-espessura `w`. Devolve 3 miolo, 2 brilho, 1 contorno, 0 nada.
int pv_bolt(vec2 o, float seg, float amp, float seed, float w) {
	float k = floor(o.x / seg);
	float s = mod(k, 2.0) < 1.0 ? 1.0 : -1.0;
	float a = s * amp * (0.35 + 0.65 * h21(vec2(k, seed)));
	float b = -s * amp * (0.35 + 0.65 * h21(vec2(k + 1.0, seed)));
	float sl = (b - a) / seg;
	float d = abs(o.y - mix(a, b, (o.x - k * seg) / seg)) / sqrt(1.0 + sl * sl);
	return d < w ? 3 : (d < w + 1.0 ? 2 : (d < w + 2.0 ? 1 : 0));
}

vec4 pv_volt(int lv, bool flash) {
	return lv == 0 ? vec4(0.0) : vec4(lv == 3 ? vec3(1.0) : (lv == 2 ? (flash ? PV_PALE : PV_GOLD) : PV_INK), 1.0);
}

// O motivo mais perto entre `n` iguais num círculo de raio `r` em volta de `c`. `aim`: 0 em pé, 1 para fora, −1 para dentro.
vec4 pv_around(Hz h, vec2 c, float n, float a0, float r, int id, int rp, int mode, int aim) {
	float sec = TAU / n;
	float an = a0 + floor((ang(h.cw - c) - a0) / sec + 0.5) * sec;
	vec2 dir = vec2(cos(an), sin(an));
	return pv_put(h, pv_snap(c + dir * r), aim == 0 ? vec2(1.0, 0.0) : dir * float(aim), id, rp, mode);
}

// Fumaça: a nuvem `f` (0, 1, 2) do atlas do Bruno.
vec4 pv_smoke(Hz h, vec2 c, float f) {
	int ix = e4_spr_raw(h, c, vec2(1.0, 0.0), PV_DUST0 + int(f), false);
	return ix == 0 ? vec4(0.0) : vec4(ix == 1 ? vec3(0.07, 0.07, 0.09) : (ix == 2 ? vec3(0.20, 0.20, 0.24) : (ix == 3 ? vec3(0.30, 0.30, 0.35) : vec3(0.44, 0.44, 0.50))), 1.0);
}
