// Pixel art dos golpes de Fogo do jogador (plano docs/plans/2026-12-10-fogo-pixel-art.md). Mesmo estilo dos perigos dos
// lendários (legend_common.gdshaderinc, legend_fire.gdshader): grade de arte de PX = 2 px de mundo, paleta curta e dura
// (5 tons de fogo, 5 de fogo-fátuo), bordas em Bayer 4×4 sem degradê, poucas poses por segundo e grãos de 1 pixel de arte
// no lugar do brilho. Só os golpes do jogador usam este arquivo; fire_common.gdshaderinc (ruído) segue igual para o Moltres
// e os cenários.
// Uso: o shader declara nada; no vertex() faz `fp_world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;` e no fragment()
// chama `fp_snap(UV)` LOGO NO COMEÇO (usa dFdx/dFdy: fluxo uniforme). Daí em diante usa a UV devolvida (centro da célula
// de arte, na grade do mundo, em qualquer escala e giro do quad) e `fp_cell()`.
// GL Compatibility: GLSL ES 3.0 (inverse de mat2, dFdx), sem textura.

#include "res://shaders/fire_common.gdshaderinc"

const float FP_PX = 2.0;   // 1 pixel de arte = 2 px de mundo (PX do web)
const float FP_FPS = 12.0; // poses por segundo da animação (sprite de poucos quadros)

const vec3 FP_SMOKE = vec3(0.23, 0.15, 0.15);
const vec3 FP_DEEP = vec3(0.46, 0.07, 0.04);
const vec3 FP_RED = vec3(0.84, 0.17, 0.04);
const vec3 FP_ORG = vec3(1.00, 0.47, 0.08);
const vec3 FP_YEL = vec3(1.00, 0.80, 0.24);
const vec3 FP_PALE = vec3(1.00, 0.96, 0.74);

const vec3 FW_DEEP = vec3(0.20, 0.06, 0.40);
const vec3 FW_VIO = vec3(0.42, 0.18, 0.85);
const vec3 FW_BLUE = vec3(0.30, 0.45, 1.00);
const vec3 FW_CYAN = vec3(0.45, 0.88, 1.00);
const vec3 FW_PALE = vec3(0.88, 1.00, 1.00);

varying vec2 fp_world;

vec2 fp_cell() {
	return floor(fp_world / FP_PX);
}

// UV do centro da célula de arte deste fragmento (a grade é a do mundo: todos os golpes casam com o chão e os sprites).
vec2 fp_snap(vec2 uv) {
	vec2 cw = (floor(fp_world / FP_PX) + 0.5) * FP_PX;
	mat2 w = mat2(dFdx(fp_world), dFdy(fp_world));
	mat2 u = mat2(dFdx(uv), dFdy(uv));
	float det = w[0][0] * w[1][1] - w[1][0] * w[0][1];
	if (abs(det) < 1e-8) {
		return uv;
	}
	return uv + u * inverse(w) * (cw - fp_world);
}

// Tempo em poses (FP_FPS por segundo).
float fp_time(float t) {
	return floor(t * FP_FPS) / FP_FPS;
}

float fp_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float fp_bayer2(vec2 a) {
	a = floor(a);
	return fract(a.x * 0.5 + a.y * a.y * 0.75);
}

// Limiar 0..15/16 do Bayer 4×4 na célula de arte.
float fp_bayer(vec2 cell) {
	return fp_bayer2(0.5 * cell) * 0.25 + fp_bayer2(cell);
}

vec3 fp_tone(float t, bool wisp) {
	if (wisp) {
		return t < 0.3 ? FW_DEEP : (t < 0.5 ? FW_VIO : (t < 0.7 ? FW_BLUE : (t < 0.88 ? FW_CYAN : FW_PALE)));
	}
	return t < 0.3 ? FP_DEEP : (t < 0.5 ? FP_RED : (t < 0.7 ? FP_ORG : (t < 0.88 ? FP_YEL : FP_PALE)));
}

// Substitui fire_out/wisp_out: temperatura em 5 tons duros (pontilhado de 1/16 só nas divisas), cobertura `a` em Bayer
// (borda serrilhada, nada de alfa liso), e a parte fria vira pixel solto: o vermelho-escuro cobre 1/4 das células, o
// vermelho 3/4; só o miolo quente é cheio. Saída pré-multiplicada e opaca (o chão aparece entre os pixels, não através).
vec4 fp_fire(float temp, float a, vec2 cell, bool wisp) {
	float b = fp_bayer(cell);
	if (a <= b || a < 0.04) {
		return vec4(0.0);
	}
	float t = clamp(temp, 0.0, 1.0) + (b - 0.5) * 0.12;
	if (t < 0.1) {
		return vec4(0.0);
	}
	if (t < 0.3 && b > 0.26) {
		return vec4(0.0);
	}
	if (t < 0.5 && fp_bayer(cell + vec2(2.0, 1.0)) > 0.76) {
		return vec4(0.0);
	}
	return vec4(fp_tone(t, wisp), 1.0);
}

// Grão: 1 pixel de arte numa parte (`dens` 0..1) das células de 3×3 pixels de arte, que anda com `flow` (px) e pisca com
// vida própria (`tm`). Devolve 0 (nada), 1 (grão) ou 2 (grão quente, 1/4 deles). Toma o lugar do brilho em volta.
float fp_grain(vec2 world, vec2 flow, float dens, float seed, float tm) {
	vec2 q = floor((world - flow) / FP_PX);
	vec2 id = floor(q / 3.0);
	vec2 f = q - id * 3.0;
	float hv = fp_hash(id + seed);
	float life = fract(tm * (0.8 + 1.6 * fp_hash(id + seed + 2.9)) + hv * 7.0);
	if (hv > dens || life > 0.8) {
		return 0.0;
	}
	vec2 at = floor(vec2(fp_hash(id + seed + 1.7), fp_hash(id + seed + 5.3)) * 3.0);
	if (f.x != at.x || f.y != at.y) {
		return 0.0;
	}
	return fp_hash(id + seed + 8.1) < 0.25 ? 2.0 : 1.0;
}

// Pixel solto do brilho: no lugar de um halo aditivo de força `k` (0..1), grãos amarelos/laranja com essa densidade.
vec4 fp_glints(float k, float seed, float tm, bool wisp) {
	if (k < 0.03) {
		return vec4(0.0);
	}
	float g = fp_grain(fp_world, vec2(0.0, -tm * 24.0), clamp(k, 0.0, 0.9), seed, tm);
	if (g == 0.0) {
		return vec4(0.0);
	}
	return vec4(wisp ? (g > 1.5 ? FW_PALE : FW_CYAN) : (g > 1.5 ? FP_YEL : FP_ORG), 1.0);
}

// "Por cima" de duas cores pré-multiplicadas.
vec4 fp_over(vec4 top, vec4 under) {
	return top + under * (1.0 - top.a);
}
