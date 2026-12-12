shader_type canvas_item;
render_mode unshaded, blend_mix;

// Golpes dos kits da Liga (plano docs/plans/2026-12-12-elite-quatro-ataques.md §6): 7ª família dos perigos
// (scripts/legend_hazard_art.gd, ELITE_FAMILY). A skin chega como n = skin − SK_E4_0; o integrante é n / E4_PER_STAGE
// e cada um tem o seu .gdshaderinc (elite_lorelei, elite_bruno, elite_agatha, elite_lance), com a paleta e os motivos
// dele. Aqui ficam só as peças comuns aos quatro: paleta (EPal), tempo em quadros (10 a 12 por segundo), contorno de
// aviso com falhas e fio tracejado, e a camada de motivos. Formato dos dados e formas em legend_common.gdshaderinc.
// Estilo (pedido do dono): pixel art em grade PX = 2, contorno escuro de 1 pixel de arte, pontilhado Bayer 4×4 no lugar
// de gradiente e NADA de área cheia (o chão e os sprites sempre aparecem). GL Compatibility: só texelFetch.

// Nomes exigidos por legend_common (o aviso e o básico de lá só servem aos stubs dos integrantes ainda sem desenho).
const vec3 K_OUT = vec3(0.05, 0.05, 0.08);
const vec3 K_DEEP = vec3(0.2, 0.2, 0.26);
const vec3 K_WHITE = vec3(1.0);
const vec3 W_HI = vec3(0.9);
const vec3 W_LO = vec3(0.5);

#include "res://shaders/legend_common.gdshaderinc"

const int K_LINE = 0;
const int K_CIRCLE = 1;
const int K_CONE = 2;
const int K_RING = 3;
const int K_BOLT = 4;
const int E4_PER_STAGE = 20; // = LegendHazards.E4_PER_STAGE
const float E4_FPS = 12.0; // animação em quadros: nada de deslize contínuo

// Paleta curta de um integrante: contorno, fundo, médio, cor, brilho e dois acentos.
struct EPal {
	vec3 o;
	vec3 d;
	vec3 m;
	vec3 c;
	vec3 w;
	vec3 a1;
	vec3 a2;
};

// Tempo quantizado em quadros de E4_FPS e o número do quadro.
float e4_q(float t) {
	return floor(t * E4_FPS) / E4_FPS;
}

float e4_frame(float t) {
	return floor(t * E4_FPS);
}

// Aviso: contorno escuro por fora com falhas (traços de 22 px a cada 28 ao longo de `m`), deslocado para fora por `jag`
// px (dentes da borda), e por dentro o fio tracejado que corre; pisca no fim (`u` > 0,72) ou com a mira travada.
vec4 e4_edge(EPal P, float sd, float m, float tq, float u, bool locked, float jag) {
	float s = sd - jag;
	if (s >= 0.0 && s < PX) {
		return fract(m / 28.0) < 0.78 ? vec4(P.o, 0.95) : vec4(0.0);
	}
	if (sd < 0.0 && sd >= -PX) {
		if ((locked || u > 0.72) && mod(e4_frame(tq), 2.0) < 1.0) {
			return vec4(P.w, 1.0);
		}
		return fract((m - tq * 40.0) / 14.0) > 0.45 ? vec4(P.c, 1.0) : vec4(P.m, 0.75);
	}
	return vec4(0.0);
}

// Golpe: contorno tracejado escuro e claro (nunca fecha uma forma cheia).
vec4 e4_rim(EPal P, float sd, vec2 cell, float fade) {
	if (sd >= 0.0 && sd < PX) {
		float k = fract((cell.x + cell.y) / 8.0);
		return k < 0.5 ? vec4(P.o, fade) : (k < 0.75 ? vec4(P.w, fade) : vec4(0.0));
	}
	return vec4(0.0);
}

// Camada de motivos: grade de `cs` px no referencial (fo; fx, fy) que anda com `flow`; uma parte das células (`dens`) tem
// um motivo num ponto sorteado, só se o centro está dentro da área (sd < −1 px). Devolve (centro no mundo, variação 0..1,
// fase da vida 0..1); fase < 0 = célula vazia. O motivo fica reto na grade de arte (art_off) em qualquer giro.
vec4 e4_cell(Hz h, vec2 fo, vec2 fx, vec2 fy, vec2 flow, float cs, float dens, float seed, float tq, float lk) {
	vec2 rel = h.cw - fo;
	vec2 p = vec2(dot(rel, fx), dot(rel, fy)) - flow;
	vec2 id = floor(p / cs);
	float hv = h21(id + seed);
	if (hv > dens) {
		return vec4(0.0, 0.0, 0.0, -1.0);
	}
	float life = fract(tq * lk * (0.7 + 0.6 * h21(id + seed + 2.9)) + hv * 7.0);
	if (life > 0.86) {
		return vec4(0.0, 0.0, 0.0, -1.0);
	}
	vec2 jit = 0.3 + 0.4 * vec2(h21(id + seed + 1.7), h21(id + seed + 5.3));
	vec2 cl = (id + jit) * cs + flow;
	vec2 c = fo + fx * cl.x + fy * cl.y;
	vec2 rc = c - h.o;
	if (hz_sd(h, vec2(dot(rc, h.ax), dot(rc, h.ay))) > -1.0) {
		return vec4(0.0, 0.0, 0.0, -1.0);
	}
	return vec4(c, h21(id + seed + 8.1), life / 0.86);
}

// Deslocamento inteiro (pixels de arte) da célula atual até `c`, no referencial girado (t ao longo de `fx`, n de través):
// para motivos que apontam numa direção (pingentes, setas) sem sair da grade de arte.
vec2 e4_rot_off(vec2 cw, vec2 c, vec2 fx) {
	vec2 d = (cw - c) / PX;
	return floor(vec2(dot(d, fx), dot(d, vec2(-fx.y, fx.x))) + 0.5);
}

#include "res://shaders/elite_lorelei.gdshaderinc"
#include "res://shaders/elite_bruno.gdshaderinc"
#include "res://shaders/elite_agatha.gdshaderinc"
#include "res://shaders/elite_lance.gdshaderinc"

void fragment() {
	Hz h = hz_load(v_world, v_slot);
	if (h.rad < 0.0) {
		discard; // aquecimento do shader (LegendHazardArt._warm_up / prewarm)
	}
	int stage = h.skin / E4_PER_STAGE;
	int n = h.skin - stage * E4_PER_STAGE;
	vec4 col;
	if (stage == 0) {
		col = e4_lorelei(h, n);
	} else if (stage == 1) {
		col = e4_bruno(h, n);
	} else if (stage == 2) {
		col = e4_agatha(h, n);
	} else {
		col = e4_lance(h, n);
	}
	if (col.a <= 0.001) {
		discard;
	}
	COLOR = col;
}
