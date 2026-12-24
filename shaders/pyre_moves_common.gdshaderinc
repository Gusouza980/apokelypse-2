// Peças comuns dos golpes do Moltres, final da Estrada Vitória (plano 2026-12-22-kanto-mapas-secretos, S4g): as cores e o
// jeito de pintar um motivo do atlas assets/vfx/pyre_motifs.png (tools/make_pyre_motifs.py). Incluído por
// gym_hazard_pyre (golpes do motor comum) e pyre_stamp (o que o scripts/pyre_moves_art.gd põe na arena).
// Linguagem: laranja e amarelo cheios são o fogo do chão, cinza-claro é o abrigo do Incêndio e o escuro reto é a sombra do
// Sol; nenhum golpe usa essas três. O AVISO é o rosa das penas dele; o GOLPE de fogo tem miolo creme e contorno vinho; o
// de vento é branco com contorno azul-escuro; o SEGURO é verde-menta.

const int PM_POW = 8; // estrela de impacto do Bruno (11: a oca)
const int PM_BIRD0 = 44;
const int PM_CHICK0 = 46;
const int PM_BLADE = 48;
const int PM_BLADE_T = 49;
const int PM_CUT = 51;
const int PM_DIVER = 52;
const int PM_COMET0 = 53;
const int PM_PLUME = 55;
const int PM_WINGMARK = 57;
const int PM_SURGE0 = 58;
const int PM_SHIMMER0 = 60;
const int PM_COAL0 = 62;
const int PM_CINDER = 64;
const int PM_CINDER_S = 65;
const int PM_BOW0 = 70;
const int PM_SMOKE0 = 75;
const int PM_SPARK = 78;
const int PM_PLUME_S = 79;

const int PR_FIRE = 0;
const int PR_WARN = 1;
const int PR_WIND = 2;
const int PR_COAL = 3;
const int PR_SURGE = 4;
const int PR_SMOKE = 5;
const int PR_VIOLET = 6; // o fogo do Moltres renascido
// contorno, sombra, meio, luz, brilho, acento
const vec3 PM_RAMP[42] = vec3[42](
	vec3(0.16, 0.03, 0.07), vec3(0.80, 0.20, 0.10), vec3(1.0, 0.58, 0.14), vec3(1.0, 0.86, 0.38), vec3(1.0, 1.0, 0.86), vec3(1.0, 0.53, 0.72),
	vec3(0.17, 0.02, 0.11), vec3(0.52, 0.08, 0.30), vec3(0.98, 0.28, 0.58), vec3(1.0, 0.58, 0.77), vec3(1.0, 0.90, 0.95), vec3(1.0, 0.58, 0.77),
	vec3(0.06, 0.09, 0.17), vec3(0.38, 0.54, 0.70), vec3(0.70, 0.84, 0.92), vec3(0.90, 0.97, 1.0), vec3(1.0, 1.0, 1.0), vec3(0.36, 0.84, 0.92),
	vec3(0.05, 0.03, 0.05), vec3(0.14, 0.10, 0.13), vec3(0.25, 0.19, 0.22), vec3(0.42, 0.33, 0.36), vec3(1.0, 0.95, 0.70), vec3(1.0, 0.55, 0.15),
	vec3(0.15, 0.02, 0.10), vec3(0.55, 0.06, 0.28), vec3(0.90, 0.24, 0.36), vec3(1.0, 0.74, 0.44), vec3(1.0, 0.98, 0.86), vec3(1.0, 0.50, 0.70),
	vec3(0.23, 0.20, 0.25), vec3(0.38, 0.34, 0.40), vec3(0.52, 0.48, 0.53), vec3(0.66, 0.62, 0.66), vec3(0.78, 0.75, 0.78), vec3(0.78, 0.75, 0.78),
	vec3(0.09, 0.02, 0.16), vec3(0.34, 0.08, 0.60), vec3(0.55, 0.18, 0.92), vec3(0.88, 0.62, 1.0), vec3(1.0, 0.97, 0.88), vec3(0.95, 0.60, 0.86));

const vec3 PM_SAFE = vec3(0.21, 0.84, 0.59);
const vec3 PM_SAFE_L = vec3(0.75, 1.0, 0.84);
const vec3 PM_SAFE_INK = vec3(0.01, 0.11, 0.11);

float pm_bayer2(vec2 a) {
	a = floor(a);
	return fract(a.x * 0.5 + a.y * a.y * 0.75);
}

// Modo 0 cheio; 1 fantasma (contorno na cor do meio, miolo em xadrez); 2 realce de um quadro (um tom acima); 3 sombra no chão.
vec4 pm_ink(vec2 cell, int ix, int rp, int mode) {
	if (ix == 0) {
		return vec4(0.0);
	}
	if (mode == 3) {
		return vec4(0.03, 0.02, 0.05, 0.55);
	}
	if (mode == 1) {
		return ix == 1 ? vec4(PM_RAMP[rp * 6 + 2], 1.0) : (pm_bayer2(cell) < 0.5 ? vec4(PM_RAMP[rp * 6 + 1], 1.0) : vec4(0.0));
	}
	if (mode == 2 && ix > 1) {
		ix = min(ix + 1, 5);
	}
	return vec4(PM_RAMP[rp * 6 + min(ix, 6) - 1], 1.0);
}
