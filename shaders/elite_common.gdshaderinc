// Peças comuns das famílias dos golpes da Liga (plano docs/plans/2026-12-12-elite-quatro-ataques.md §6): incluído por
// shaders/elite_hazard_<integrante>.gdshader (uma por integrante, escolhida pelo LegendHazardArt.set_elite_stage: cada
// duelo só usa a do integrante dele, e um shader só com os motivos dele custa menos que um com os quatro; fatia E2v). A
// skin chega como n = skin − SK_E4_0 − E4_PER_STAGE × estágio. Aqui: paleta (EPal), tempo em quadros (12 por segundo),
// contorno de aviso com falhas e fio tracejado, contorno tracejado do golpe, camada de motivos e as peças de tipo
// reaproveitadas. Formato dos dados e formas em legend_common.gdshaderinc.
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
const int E4_PER_STAGE = 32; // = LegendHazards.E4_PER_STAGE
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

// Atlas de motivos do integrante (assets/vfx/elite_<integrante>_motifs.png, LegendHazardArt.ELITE_ATLAS): células de
// 64×64 pixels de arte, 8 por linha, índice de cor × 16 no vermelho. Quem não tem atlas (Lorelei) não lê.
uniform sampler2D motifs : filter_nearest;

// Índice de cor (0 vazio … 7) da célula `v` do atlas no pixel atual: centro `c` (mundo), apontado para `dir`, na grade
// de arte (só texelFetch); `flip` espelha de través. Sai cedo fora da caixa.
int e4_spr_raw(Hz h, vec2 c, vec2 dir, int v, bool flip) {
	vec2 d = (h.cw - c) / PX;
	if (abs(d.x) > 46.0 || abs(d.y) > 46.0) {
		return 0;
	}
	float n = dot(d, vec2(-dir.y, dir.x));
	vec2 o = floor(vec2(dot(d, dir), flip ? -n : n) + 32.0);
	if (o.x < 0.0 || o.x > 63.0 || o.y < 0.0 || o.y > 63.0) {
		return 0;
	}
	vec4 t = texelFetch(motifs, ivec2(int(o.x) + (v % 8) * 64, int(o.y) + (v / 8) * 64), 0);
	return t.a < 0.5 ? 0 : int(t.r * 15.94 + 0.5);
}

// O mesmo, espelhado quando `dir` aponta para a esquerda (a luz do desenho fica em cima).
int e4_spr(Hz h, vec2 c, vec2 dir, int v) {
	return e4_spr_raw(h, c, dir, v, dir.x < -0.01);
}

// Membro (perna, braço, língua): faixa de meia-largura `hw` pixels de arte, de t0 a t1 px ao longo de `dir` a partir de
// `o`. Luz em cima (`cl`), sombra embaixo (`cs`), contorno `ink`; `band` > 0: uma faixa `cb` a cada `band` pixels. Modo 1:
// fantasma (contorno tracejado no meio-tom e miolo ralo); modo 2: clarão.
vec4 e4_limb(Hz h, vec2 o, vec2 dir, float t0, float t1, float hw, vec3 ink, vec3 cs, vec3 cm, vec3 cl, int mode, float band, vec3 cb) {
	vec2 d = (h.cw - o) / PX;
	float t = floor(dot(d, dir) + 0.5);
	float n = floor(dot(d, vec2(-dir.y, dir.x)) + 0.5);
	if (t < t0 / PX || t > t1 / PX || abs(n) > hw) {
		return vec4(0.0);
	}
	bool edge = abs(n) == hw;
	if (mode == 1) {
		if (edge) {
			return fract(t / 6.0) < 0.67 ? vec4(cm, 1.0) : vec4(0.0);
		}
		return bayer4(h.cell) < 0.2 ? vec4(cs, 0.9) : vec4(0.0);
	}
	if (edge) {
		return vec4(ink, 1.0);
	}
	if (mode == 2) {
		return vec4(1.0);
	}
	if (band > 0.0 && mod(t, band) < 1.0) {
		return vec4(cb, 1.0);
	}
	float up = dir.x < -0.01 ? n : -n;
	return vec4(up > hw * 0.35 ? cl : (up < -hw * 0.35 ? cs : cm), 1.0);
}

// Aviso comum dos integrantes desenhados: contorno com falhas (dentes de `jag` px), fio tracejado, miolo ralo que adensa
// e a frente do tempo tracejada (linha: ao longo; cone e círculo: o raio que cresce).
vec4 e4_warn(Hz h, EPal P, float sd, float m, float r, float tq, float u, bool locked, float jag) {
	vec4 e = e4_edge(P, sd, m, tq, u, locked, jag);
	if (e.a > 0.0 || sd >= 0.0) {
		return e;
	}
	vec4 acc = vec4(0.0);
	if (bayer4(h.cell) < 0.015 + 0.03 * floor(u * 4.0) / 4.0) {
		acc = vec4(P.d, 0.8);
	}
	float fc = 99.0;
	if (h.kind == K_LINE) {
		fc = abs(h.lp.x - h.len * u);
	} else if (h.kind == K_CONE) {
		fc = abs(r - h.reach * u);
	} else if (h.kind == K_CIRCLE) {
		fc = abs(r - h.rad * u);
	}
	if (fc < 1.0 && u < 0.97 && fract((h.cell.x + h.cell.y) / 4.0) < 0.5) {
		acc = vec4(locked ? P.w : P.c, 1.0);
	}
	return acc;
}

// Números do quadro, comuns a todas as skins: distância à forma, medida ao longo da borda, raio, ângulo, tempo em quadros,
// fração do aviso, s do golpe, quadro, quadro do golpe (`f`), s depois do fim (`aft` ≥ 0 = eco, não fere).
struct BC {
	float sd;
	float m;
	float r;
	float a;
	float tq;
	float u;
	float sq;
	float fr;
	float f;
	float aft;
	bool warn;
	bool live;
};

BC e4_bc(Hz h, float r) {
	BC b;
	b.r = r;
	b.tq = e4_q(h.tm);
	b.warn = h.tm < h.tele;
	b.sq = max(b.tq - h.tele, 0.0);
	b.u = clamp(b.tq / max(h.tele, 0.01), 0.0, 1.0);
	b.a = ang(h.lp);
	b.sd = hz_sd(h, h.lp);
	b.fr = e4_frame(h.tm);
	b.f = b.warn ? -1.0 : floor(b.sq * E4_FPS + 0.001);
	b.aft = h.tm - h.tele - h.act;
	b.live = !b.warn && b.aft < 0.0;
	if (h.kind == K_LINE) {
		b.m = h.lp.x;
	} else if (h.kind == K_CONE) {
		b.m = abs(b.a) < h.rad - 0.04 ? b.a * h.reach : r;
	} else {
		b.m = b.a * r;
	}
	return b;
}

// Peças dos golpes de tipo reaproveitadas pelos integrantes (Bruno: rachaduras radiais e brasa de earth_common, que pede
// forms_common). Prefixos próprios (fm_, ea_): não colidem com legend_common.
#include "res://shaders/forms_common.gdshaderinc"
#include "res://shaders/earth_common.gdshaderinc"
