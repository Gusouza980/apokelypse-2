shader_type canvas_item;
render_mode unshaded, blend_mix;

// Golpes dos Pokémon dos líderes de ginásio em pixel art (plano docs/plans/2026-12-10-ataques-dos-lideres.md, passo
// visual). Uma família só para os 18 tipos: o estilo (T1.x = índice em LegendHazardArt.GYM_STYLES, ordem TY_* abaixo)
// escolhe a paleta (cor base de data/type_color.json, uniforme `type_col`, + um acento fixo) e o motivo das partículas
// (brasa, bolha, faísca, folha...). Formato dos dados e formas em legend_common.gdshaderinc; a forma desenhada é a mesma de
// LegendHazards._overlaps (sem o raio do jogador).
// Estilo (pedido do dono): nada de área cheia. Aviso = contorno fino (escuro por fora, fio do tipo tracejado por dentro),
// uma frente fina que mostra o tempo, pontilhado ralo que pulsa e poucos motivos do tipo. Golpe = grãos de 1 pixel de arte
// e motivos do tipo bem mais densos e claros, contorno tracejado claro e a "assinatura" do tipo (raios, ondas, rachaduras,
// fiapos, riscos de vento...). O chão e os sprites sempre aparecem entre os grãos. GL Compatibility (só texelFetch).

// Nomes exigidos por legend_common (o aviso e o básico de lá não são usados aqui: a paleta vem do tipo).
const vec3 K_OUT = vec3(0.06, 0.06, 0.08);
const vec3 K_DEEP = vec3(0.2, 0.2, 0.24);
const vec3 K_WHITE = vec3(1.0);
const vec3 W_HI = vec3(0.9);
const vec3 W_LO = vec3(0.5);

#include "res://shaders/legend_common.gdshaderinc"

uniform vec3 type_col[18];

const int TY_NORMAL = 0;
const int TY_FIRE = 1;
const int TY_WATER = 2;
const int TY_GRASS = 3;
const int TY_ELECTRIC = 4;
const int TY_ICE = 5;
const int TY_FIGHTING = 6;
const int TY_POISON = 7;
const int TY_GROUND = 8;
const int TY_FLYING = 9;
const int TY_PSYCHIC = 10;
const int TY_BUG = 11;
const int TY_ROCK = 12;
const int TY_GHOST = 13;
const int TY_DRAGON = 14;
const int TY_DARK = 15;
const int TY_STEEL = 16;
const int TY_FAIRY = 17;

const int K_LINE = 0;
const int K_CIRCLE = 1;
const int K_CONE = 2;
const int K_RING = 3;
const int K_BOLT = 4;

// Acento de cada tipo (ordem TY_*): o brilho das partículas, ou o tom escuro (terra, pedra, fantasma, sombrio).
const vec3 ACC[18] = vec3[18](
	vec3(1.00, 1.00, 1.00), // normal
	vec3(1.00, 0.90, 0.32), // fogo: amarelo da brasa
	vec3(0.86, 0.97, 1.00), // água: espuma
	vec3(0.84, 1.00, 0.45), // planta: verde-limão da nervura
	vec3(1.00, 1.00, 0.78), // elétrico: branco-amarelo
	vec3(1.00, 1.00, 1.00), // gelo
	vec3(1.00, 0.84, 0.42), // lutador: laranja do impacto
	vec3(0.96, 0.74, 1.00), // veneno: lilás
	vec3(0.42, 0.28, 0.14), // terra: marrom (tom escuro)
	vec3(1.00, 1.00, 1.00), // voador
	vec3(0.80, 0.62, 1.00), // psíquico: violeta
	vec3(1.00, 0.95, 0.50), // inseto
	vec3(0.40, 0.36, 0.32), // pedra: cinza (tom escuro)
	vec3(0.16, 0.06, 0.26), // fantasma: roxo-noite (tom escuro)
	vec3(1.00, 0.58, 0.26), // dragão: chama laranja
	vec3(0.96, 0.22, 0.30), // sombrio: brilho vermelho
	vec3(1.00, 1.00, 1.00), // metal
	vec3(1.00, 1.00, 1.00)  // fada
);

// Deriva lenta (px/s, mundo) das partículas de cada tipo no aviso; no golpe, × 3 (círculos).
const vec2 DRIFT[18] = vec2[18](
	vec2(0.0, 0.0), vec2(0.0, -30.0), vec2(0.0, -14.0), vec2(16.0, 9.0), vec2(0.0, 0.0), vec2(0.0, 4.0),
	vec2(0.0, 0.0), vec2(0.0, -10.0), vec2(0.0, -6.0), vec2(44.0, 0.0), vec2(0.0, 0.0), vec2(10.0, -6.0),
	vec2(0.0, 8.0), vec2(0.0, -20.0), vec2(0.0, -12.0), vec2(0.0, -8.0), vec2(0.0, 0.0), vec2(0.0, -10.0)
);

const vec3 K_SAFE = vec3(0.45, 1.0, 0.66); // a abertura segura do anel

struct Pal {
	vec3 o; // contorno
	vec3 d; // escuro (pontilhado do aviso)
	vec3 b; // base (data/type_color.json)
	vec3 h; // claro
	vec3 w; // quase branco
	vec3 c1; // motivo: tom escuro
	vec3 c2; // motivo: corpo
	vec3 c3; // motivo: brilho
	vec3 s; // traço claro da assinatura
};

Pal pal_of(int ty) {
	vec3 b = type_col[ty];
	vec3 a = ACC[ty];
	Pal p;
	p.b = b;
	p.o = b * 0.2;
	p.d = b * 0.55;
	p.h = mix(b, vec3(1.0), 0.45);
	p.w = mix(b, vec3(1.0), 0.82);
	p.c1 = p.d;
	p.c2 = b;
	p.c3 = a;
	p.s = (ty == TY_FIRE || ty == TY_DRAGON || ty == TY_FIGHTING || ty == TY_BUG || ty == TY_ELECTRIC) ? a : p.w;
	if (ty == TY_GROUND || ty == TY_ROCK || ty == TY_GHOST) {
		p.c1 = a;
		p.c3 = p.h;
	}
	if (ty == TY_DARK) {
		p.c1 = b * 0.3;
		p.c2 = b * 0.75;
		p.d = b * 0.42;
	}
	if (ty == TY_GHOST) {
		p.w = mix(b, vec3(0.9, 0.85, 1.0), 0.6);
	}
	return p;
}

// Distância com sinal da área que fere, no referencial do perigo.
float shape_sd(Hz h, vec2 p) {
	if (h.kind == K_LINE) {
		return sd_capsule(p, h.len, h.rad);
	}
	if (h.kind == K_CONE) {
		return sd_cone(p, h.rad, h.reach);
	}
	if (h.kind == K_RING) {
		return sd_ring(p, h.len, h.thick, h.extra);
	}
	return length(p) - h.rad;
}

// Motivo de pixel do tipo `ty` no deslocamento inteiro `o` (pixels de arte, eixos do mundo, y para baixo) do centro.
// var 0..1: variação sorteada; ph 0..1: fase da vida (anima e pisca); fd: direção do fluxo (riscos de vento).
// 0 = nada, 1 = tom escuro, 2 = corpo, 3 = brilho.
float motif(int ty, vec2 o, float var, float ph, vec2 fd) {
	vec2 q = abs(o);
	float mx = max(q.x, q.y);
	if (mx > 3.5) {
		return 0.0;
	}
	if (ty == TY_FIRE) { // brasa: ponto quente em cima, cauda que tremula
		if (o.x == 0.0 && o.y == -1.0) {
			return 3.0;
		}
		if (o.x == 0.0 && o.y == 0.0) {
			return 2.0;
		}
		float tail = ph < 0.35 ? 0.0 : (var > 0.5 ? 1.0 : -1.0);
		return (o.y == 1.0 && o.x == tail) ? 1.0 : 0.0;
	}
	if (ty == TY_WATER) {
		if (var < 0.35) { // gota
			if (o.x == 0.0 && o.y == -1.0) {
				return 3.0;
			}
			if (o.x == 0.0 && o.y == 0.0) {
				return 2.0;
			}
			return (q.x <= 1.0 && o.y == 1.0) ? (o.x == 0.0 ? 2.0 : 1.0) : 0.0;
		}
		float l = length(o);
		if (var > 0.75) { // bolha grande: anel de raio 2 com brilho
			if (o.x == -1.0 && o.y == -1.0) {
				return 3.0;
			}
			return (l > 1.6 && l < 2.4) ? 2.0 : 0.0;
		}
		if (o.x == 0.0 && o.y == 0.0) {
			return 0.0;
		}
		return (q.x + q.y == 1.0) ? (o.y < 0.0 ? 3.0 : 2.0) : 0.0;
	}
	if (ty == TY_ELECTRIC) { // faísca em zigue-zague
		if (q.y > 2.0) {
			return 0.0;
		}
		float side = var > 0.5 ? 1.0 : -1.0;
		float tx = mod(o.y + 2.0, 2.0) < 0.5 ? 0.0 : side;
		if (o.x != tx) {
			return 0.0;
		}
		return o.y == 0.0 ? 3.0 : 2.0;
	}
	if (ty == TY_GRASS) { // folha na diagonal: nervura clara, lâmina, cabo escuro
		float s = var > 0.5 ? 1.0 : -1.0;
		float d = o.x - s * o.y;
		float al = o.x + s * o.y;
		if (d == 0.0 && abs(al) <= 2.0) {
			return 3.0;
		}
		if (abs(d) == 1.0 && abs(al) <= 1.0) {
			return 2.0;
		}
		return (d == 0.0 && al == 4.0) ? 1.0 : 0.0;
	}
	if (ty == TY_ICE) { // cristal: cruz com miolo claro
		if (mx < 0.5) {
			return 3.0;
		}
		float arm = var > 0.5 ? 2.0 : 1.0;
		if ((q.x < 0.5 && q.y <= arm) || (q.y < 0.5 && q.x <= arm)) {
			return mx > 1.5 ? 1.0 : 2.0;
		}
		return 0.0;
	}
	if (ty == TY_FIGHTING) { // estrela de impacto
		if (mx < 0.5) {
			return 3.0;
		}
		if (q.x == 1.0 && q.y == 1.0) {
			return 2.0;
		}
		return ((q.x < 0.5 && q.y == 2.0) || (q.y < 0.5 && q.x == 2.0)) ? 3.0 : 0.0;
	}
	if (ty == TY_POISON) { // bolha roxa
		if (var < 0.3) {
			return (mx < 0.5) ? 3.0 : ((o.x == 1.0 && o.y == 0.0) ? 2.0 : 0.0);
		}
		if (o.x == 0.0 && o.y == -1.0) {
			return 3.0;
		}
		if (q.x + q.y <= 1.0) {
			return 2.0;
		}
		return (var > 0.6 && q.x == 1.0 && q.y == 1.0) ? 1.0 : 0.0;
	}
	if (ty == TY_GROUND) { // torrão de poeira
		if (o.x == 0.0 && o.y == 0.0) {
			return 3.0;
		}
		if ((o.x == 1.0 || o.x == 0.0) && (o.y == 1.0 || o.y == 0.0)) {
			return 2.0;
		}
		return (var > 0.5 && o.x == -2.0 && o.y == 1.0) ? 1.0 : 0.0;
	}
	if (ty == TY_ROCK) { // fragmento de pedra com luz de cima à esquerda
		float big = var > 0.75 ? 2.0 : 1.0;
		if (mx > big || (var < 0.4 && o.x == big && o.y == big)) {
			return 0.0;
		}
		float s = o.x + o.y;
		return s <= -big ? 3.0 : (s >= big ? 1.0 : 2.0);
	}
	if (ty == TY_FLYING) { // risco de vento na direção do fluxo
		float t = dot(o, fd);
		float n = dot(o, vec2(-fd.y, fd.x));
		if (abs(n) < 0.71 && abs(t) <= 2.5 + var) {
			return t > 1.5 ? 3.0 : 2.0;
		}
		return 0.0;
	}
	if (ty == TY_PSYCHIC) { // losango vazado que pulsa
		if (q.x + q.y == 2.0) {
			return 2.0;
		}
		return (mx < 0.5 && ph < 0.5) ? 3.0 : 0.0;
	}
	if (ty == TY_BUG) { // inseto: corpo e asas que batem
		if (mx < 0.5) {
			return 3.0;
		}
		if (o.x == 0.0 && o.y == 1.0) {
			return 1.0;
		}
		float wy = fract(ph * 6.0) < 0.5 ? 0.0 : -1.0;
		return (q.x == 1.0 && o.y == wy) ? 2.0 : 0.0;
	}
	if (ty == TY_GHOST) { // fiapo ondulado com a cabeça embaixo
		if (o.y < -3.0 || o.y > 1.0) {
			return 0.0;
		}
		float tx = mod(o.y + floor(ph * 4.0) + 8.0, 4.0) < 2.0 ? 0.0 : 1.0;
		if (o.x != tx) {
			return 0.0;
		}
		return o.y == 1.0 ? 3.0 : (o.y == -3.0 ? 1.0 : 2.0);
	}
	if (ty == TY_DRAGON) { // escama em V com ponta acesa
		if (o.x == 0.0 && o.y == -1.0) {
			return 3.0;
		}
		if (o.y == q.x - 1.0 && q.x <= 2.0) {
			return 2.0;
		}
		return (o.x == 0.0 && o.y == 0.0) ? 1.0 : 0.0;
	}
	if (ty == TY_DARK) { // fumaça escura; às vezes um brilho vermelho
		if (var > 0.85) {
			return mx < 0.5 ? 3.0 : 0.0;
		}
		if (mx < 0.5) {
			return 2.0;
		}
		return q.x + q.y <= 1.0 + step(0.5, var) ? 1.0 : 0.0;
	}
	if (ty == TY_STEEL) { // brilho de metal: cruz alta que cintila
		if (mx < 0.5) {
			return 3.0;
		}
		bool small = ph > 0.5;
		if (q.x < 0.5 && q.y <= (small ? 1.0 : 2.0)) {
			return q.y > 1.5 ? 1.0 : 2.0;
		}
		return (q.y < 0.5 && q.x == 1.0) ? 2.0 : 0.0;
	}
	if (ty == TY_FAIRY) { // brilho que alterna + e ×
		if (mx < 0.5) {
			return 3.0;
		}
		float arm = var > 0.6 ? 2.0 : 1.0;
		if (ph < 0.5) {
			return ((q.x < 0.5 && q.y <= arm) || (q.y < 0.5 && q.x <= arm)) ? (mx > 1.5 ? 3.0 : 2.0) : 0.0;
		}
		return (q.x == q.y && q.x <= arm) ? 2.0 : 0.0;
	}
	// normal: bolinha 2×2
	if (o.x == 0.0 && o.y == 0.0) {
		return 3.0;
	}
	if ((o.x == 1.0 || o.x == 0.0) && (o.y == 1.0 || o.y == 0.0)) {
		return o.x + o.y > 1.5 ? 1.0 : 2.0;
	}
	return 0.0;
}

// Uma camada de motivos: grade de `cs` px no referencial (fo; fx, fy) que anda com `flow`; uma parte das células (`dens`)
// tem um motivo, centrado num ponto sorteado da célula e só se o centro está dentro da área (sd < −1 px). O motivo fica
// reto na grade de arte do mundo em qualquer giro. Devolve 0..3 (motif).
float motif_layer(Hz h, int ty, vec2 fo, vec2 fx, vec2 fy, vec2 flow, float cs, float dens, float seed, float lk, vec2 fd) {
	vec2 rel = h.cw - fo;
	vec2 p = vec2(dot(rel, fx), dot(rel, fy)) - flow;
	vec2 id = floor(p / cs);
	float hv = h21(id + seed);
	if (hv > dens) {
		return 0.0;
	}
	float life = fract(h.tm * lk * (0.7 + 0.6 * h21(id + seed + 2.9)) + hv * 7.0);
	if (life > 0.86) {
		return 0.0;
	}
	vec2 jit = 0.3 + 0.4 * vec2(h21(id + seed + 1.7), h21(id + seed + 5.3));
	vec2 cl = (id + jit) * cs + flow;
	vec2 c = fo + fx * cl.x + fy * cl.y;
	vec2 rc = c - h.o;
	if (shape_sd(h, vec2(dot(rc, h.ax), dot(rc, h.ay))) > -1.0) {
		return 0.0;
	}
	return motif(ty, art_off(h.cw, c), h21(id + seed + 8.1), life / 0.86, fd);
}

vec3 motif_col(Pal P, float v, bool warn) {
	if (warn) {
		return v > 2.5 ? P.h : (v > 1.5 ? P.b : P.d);
	}
	return v > 2.5 ? P.c3 : (v > 1.5 ? P.c2 : P.c1);
}

float life_k(int ty) {
	if (ty == TY_ELECTRIC) {
		return 4.0;
	}
	if (ty == TY_STEEL || ty == TY_FAIRY) {
		return 2.2;
	}
	if (ty == TY_BUG) {
		return 1.6;
	}
	return 0.9;
}

// --- Assinaturas do golpe (traços finos de 1 pixel de arte) ---

// Riscos em faixas de `lw` px correndo em +x (p já no referencial do fluxo).
bool lanes(vec2 p, float run, float lw, float thr, float seglen, float on, float seed) {
	float lane = floor(p.y / lw);
	float hl = h21(vec2(lane, seed));
	float seg = fract((p.x - run) / (seglen * (1.0 + hl)) + hl * 3.0);
	return hl > thr && abs(p.y - (lane + 0.5) * lw) < 1.0 && seg < on;
}

// Fiapos que sobem (q.y diminui): colunas a cada 10 px, onduladas por `amp`.
bool wisps(vec2 q, float st, float speed, float amp, float on) {
	float col = floor(q.x / 10.0);
	float hc = h21(vec2(col, 5.0));
	float x = (col + 0.5) * 10.0 + sin(q.y * 0.12 + st * 5.0 + hc * 6.0) * amp;
	float seg = fract((q.y + st * speed) / (26.0 + 20.0 * hc) + hc * 4.0);
	return hc > 0.35 && abs(q.x - x) < 1.0 && seg < on;
}

// 1 = traço da assinatura (claro), 2 = traço escuro. `rr`: raio desde a origem; `pol`: (arco, raio) para giros.
float signature(Hz h, int ty, float st, float r, float a, vec2 pol, bool round_shape) {
	vec2 lp = h.lp;
	vec2 cell = h.cell;
	vec2 run = round_shape ? pol : lp; // referencial em que os riscos correm
	float hw = h.kind == K_LINE ? h.rad * 0.5 : 20.0;
	if (ty == TY_NORMAL) {
		return lanes(run, st * 420.0, 7.0, 0.6, 40.0, 0.3, 1.0) ? 1.0 : 0.0;
	}
	if (ty == TY_ICE) {
		return lanes(run, st * 380.0, 6.0, 0.55, 50.0, 0.25, 2.0) ? 1.0 : 0.0;
	}
	if (ty == TY_FLYING) {
		return lanes(run, st * 640.0, 5.0, 0.25, 46.0, 0.35, 3.0) ? 1.0 : 0.0;
	}
	if (ty == TY_GRASS) {
		return lanes(run, st * 300.0, 9.0, 0.7, 30.0, 0.22, 4.0) ? 2.0 : 0.0;
	}
	if (ty == TY_STEEL) {
		return lanes(run, st * 520.0, 7.0, 0.5, 26.0, 0.12, 5.0) ? 1.0 : 0.0;
	}
	if (ty == TY_DRAGON) {
		if (lanes(run, st * 460.0, 8.0, 0.6, 40.0, 0.3, 6.0)) {
			return 1.0;
		}
		return wisps(h.rel, st, 90.0, 1.0, 0.3) ? 2.0 : 0.0;
	}
	if (ty == TY_FIRE) {
		vec2 q = h.kind == K_LINE || h.kind == K_CONE ? vec2(lp.y, -lp.x) : h.rel;
		return wisps(q, st, 120.0, 1.0, 0.32) ? 1.0 : 0.0;
	}
	if (ty == TY_GHOST || ty == TY_POISON || ty == TY_DARK) {
		vec2 q = h.kind == K_LINE || h.kind == K_CONE ? vec2(lp.y, -lp.x) : h.rel;
		bool wv = wisps(q, st, ty == TY_GHOST ? 50.0 : 34.0, ty == TY_GHOST ? 4.0 : 2.0, ty == TY_DARK ? 0.45 : 0.3);
		return wv ? (ty == TY_POISON ? 1.0 : 2.0) : 0.0;
	}
	if (ty == TY_ELECTRIC) {
		float s0 = floor(st * 22.0);
		if (h.kind == K_LINE || h.kind == K_BOLT) {
			float am = h.kind == K_LINE ? hw * 0.75 : 8.0;
			return (zig(lp, am, 12.0, s0, 0.0) < 1.0 || zig(lp, am, 9.0, s0 + 17.0, 0.0) < 0.8) ? 1.0 : 0.0;
		}
		if (h.kind == K_RING) {
			return zig(vec2(a * length(lp), length(lp) - h.len), h.thick * 0.35, 12.0, s0, 0.0) < 1.0 ? 1.0 : 0.0;
		}
		float sec = h.kind == K_CONE ? 0.3 : TAU / 6.0;
		float sa = a / sec;
		float kk = floor(sa + 0.5);
		return zig(vec2(r, (sa - kk) * sec * r), 6.0, 10.0, kk * 7.0 + s0, 0.0) < 1.0 && r > 4.0 ? 1.0 : 0.0;
	}
	if (ty == TY_WATER && !round_shape) { // jato: correntes onduladas ao longo do eixo
		vec2 wp = lp + vec2(0.0, sin(lp.x * 0.09 - st * 14.0) * 2.5);
		return lanes(wp, st * 520.0, 6.0, 0.35, 44.0, 0.5, 7.0) ? 1.0 : 0.0;
	}
	if (ty == TY_PSYCHIC || ty == TY_FAIRY || ty == TY_WATER) {
		float rr = r;
		if (ty == TY_WATER) {
			rr += sin(a * 7.0 + st * 9.0) * 2.0;
		}
		float sp = ty == TY_FAIRY ? 26.0 : (ty == TY_WATER ? 20.0 : 18.0);
		float f = fract((rr - st * (ty == TY_WATER ? 160.0 : 220.0)) / sp) * sp;
		bool dash = ty == TY_WATER || fract((cell.x + cell.y) / 6.0) < 0.66;
		return f < PX && dash && rr > 4.0 ? 1.0 : 0.0;
	}
	if (ty == TY_FIGHTING) {
		if (abs(r - st * 650.0) < PX) {
			return 1.0; // onda de choque
		}
		if (h.kind == K_LINE || h.kind == K_CONE) {
			return warn_arrows(lp, h.kind == K_LINE ? hw : 18.0, 520.0, st) ? 1.0 : 0.0;
		}
		float ray = abs(fract(a / (TAU / 10.0) + 0.5) - 0.5) * (TAU / 10.0) * r;
		return st < 0.18 && ray < 1.0 && r > 6.0 ? 1.0 : 0.0;
	}
	if (ty == TY_GROUND || ty == TY_ROCK) {
		float sc = ty == TY_ROCK ? 34.0 : 24.0;
		vec2 q = h.rel;
		float grow = st * 900.0;
		return (r < grow && cracks(q, sc, 1.7) < 1.4) ? 2.0 : 0.0;
	}
	return 0.0; // inseto: só o enxame
}

// --- Aviso ---

vec4 warn_gym(Hz h, Pal P, int ty, float sd, float m, float r, float a) {
	vec4 acc = vec4(0.0);
	vec2 lp = h.lp;
	vec2 cell = h.cell;
	float tm = h.tm;
	float u = clamp(tm / max(h.tele, 0.01), 0.0, 1.0);
	bool locked = h.lock_t > 0.0 && tm >= h.tele - h.lock_t && (h.kind == K_LINE || h.kind == K_CONE);
	bool blink = (u > 0.72 || locked) && fract(tm * 8.0) < 0.5;
	// enfeites fora da área: anel (raio final e abertura segura), feixe que mira (colchetes), bola (rumo)
	if (h.kind == K_RING) {
		float gap_e = abs(abs(a) - h.extra) * r;
		if (gap_e < PX * 0.75 && r > 8.0 && r < h.reach + h.thick * 0.5 && fract((r + tm * 30.0) / 12.0) < 0.55) {
			return vec4(K_SAFE, 1.0);
		}
		if (abs(a) > h.extra) {
			if (abs(r - h.reach) < 1.0 && fract((cell.x + cell.y) / 6.0) < 0.5) {
				return vec4(P.d, 0.9);
			}
			// prévia: um fio que corre do raio inicial ao final (a onda vai abrir até ali)
			float sweep = mix(h.lock_t, h.reach, fract(tm * 1.3));
			if (abs(r - sweep) < 1.0 && fract((cell.x - cell.y) / 8.0) < 0.5) {
				return vec4(P.b, 0.85);
			}
		}
	}
	if (h.kind == K_LINE && h.lock_t > 0.0 && warn_brackets(lp, h.rad * 0.5, h.len, tm, h.tele, h.lock_t)) {
		return vec4(P.d, 1.0);
	}
	if (h.kind == K_BOLT) {
		float rb = h.rad * (0.55 + 0.45 * u);
		float sdb = r - rb;
		float ray = rb + 4.0 + 46.0 * u;
		if (lp.x > rb + 4.0 && lp.x < ray && abs(lp.y) < 1.0 && fract((lp.x - tm * 90.0) / 10.0) < 0.5) {
			return vec4(blink ? P.w : P.h, 1.0);
		}
		if (sdb >= PX) {
			return acc;
		}
		if (sdb >= 0.0) {
			return vec4(P.o, 1.0);
		}
		if (sdb >= -PX) {
			return vec4(blink ? P.w : P.b, 1.0);
		}
		float mv = motif(ty, art_off(h.cw, h.o), 0.8, fract(tm * 1.5), vec2(1.0, 0.0));
		if (mv > 0.0) {
			return vec4(motif_col(P, mv, false), 1.0);
		}
		return bayer4(cell) < 0.12 + 0.1 * u ? vec4(P.d, 0.8) : acc;
	}
	if (sd >= PX) {
		return acc;
	}
	if (sd >= 0.0) { // contorno escuro por fora, com falhas (não fecha um traço pesado)
		return fract((cell.x + cell.y) / 8.0) < 0.75 ? vec4(P.o, 0.9) : acc;
	}
	if (sd >= -PX) { // fio do tipo, tracejado e correndo; pisca no fim
		float dash = step(0.45, fract((m - tm * 40.0) / 14.0));
		return vec4(blink ? P.w : (dash > 0.5 ? P.h : P.b), dash > 0.5 || blink ? 1.0 : 0.7);
	}
	// miolo: pontilhado ralo que pulsa
	float pulse = 0.5 + 0.5 * sin(tm * 10.0);
	if (bayer4(cell) < 0.015 + 0.035 * u * pulse) {
		acc = vec4(P.d, 0.7);
	}
	// frente fina: o tempo até o golpe (cresce do centro, do bico ou da origem)
	float fc = 99.0;
	if (h.kind == K_LINE) {
		fc = abs(lp.x - h.len * u);
	} else if (h.kind == K_CONE) {
		fc = abs(r - h.reach * u);
	} else if (h.kind == K_CIRCLE) {
		fc = abs(r - h.rad * u);
	}
	if (fc < 1.0 && u < 0.97) {
		acc = vec4(locked ? P.w : P.h, 1.0);
	}
	// vórtice: braços de espiral finos girando para dentro
	if (h.kind == K_CIRCLE && (int(h.extra + 0.5) & 4) != 0) {
		float s = fract(a / TAU * 3.0 + log(max(r, 2.0)) * 1.25 + tm * 1.8);
		if (s < 0.05 && r > 6.0 && bayer4(cell) < 0.75) {
			acc = vec4(P.b, 0.9);
		}
	}
	// poucos motivos do tipo, à deriva
	float mv = motif_layer(h, ty, h.o, vec2(1.0, 0.0), vec2(0.0, 1.0), DRIFT[ty] * tm, 18.0, 0.16 + 0.12 * pulse, 3.0,
			life_k(ty), normalize(DRIFT[ty] + vec2(0.001, 0.0)));
	if (mv > 0.0) {
		acc = vec4(motif_col(P, mv, true), 0.9);
	}
	return acc;
}

// --- Golpe ---

vec4 strike_gym(Hz h, Pal P, int ty, float sd, float r, float a) {
	vec4 acc = vec4(0.0);
	vec2 lp = h.lp;
	vec2 cell = h.cell;
	float st = h.tm - h.tele;
	int fl = int(h.extra + 0.5);
	bool round_shape = h.kind == K_CIRCLE || h.kind == K_RING;
	bool zone = h.kind == K_CIRCLE && (fl & 2) != 0;
	bool pull = h.kind == K_CIRCLE && (fl & 4) != 0;
	float fade = clamp((h.act - st) / max(min(0.14, h.act * 0.5), 0.01), 0.0, 1.0);
	// anel: abertura segura marcada e um rastro ralo atrás da onda
	if (h.kind == K_RING) {
		float gap_e = abs(abs(a) - h.extra) * r;
		if (gap_e < PX * 0.75 && r > 8.0 && r < h.reach + h.thick * 0.5 && fract((r + h.tm * 30.0) / 12.0) < 0.55) {
			return vec4(K_SAFE, fade);
		}
		float behind = h.len - h.thick * 0.5 - r;
		if (sd >= PX && behind > 0.0 && behind < 40.0 && abs(a) > h.extra) {
			return grain(lp, vec2(0.0), 0.35 * (1.0 - behind / 40.0) * fade, 4.0, false, h.tm) > 0.0 ? vec4(P.b, 0.85) : acc;
		}
	}
	// bola: rastro de grãos e motivos atrás (−x)
	if (h.kind == K_BOLT && lp.x < -h.rad * 0.3) {
		float back = (-lp.x - h.rad * 0.3) / 34.0;
		if (back < 1.0 && abs(lp.y) < h.rad * (1.0 - back * 0.7)) {
			float gt = grain(lp, vec2(-st * 140.0, 0.0), 0.7 * (1.0 - back), 6.0, back < 0.4, h.tm);
			if (gt > 0.0) {
				return vec4(gt > 1.5 ? P.c3 : (back < 0.3 ? P.h : P.c2), 1.0);
			}
		}
		return acc;
	}
	if (sd >= PX) {
		return acc;
	}
	if (sd >= 0.0) { // contorno tracejado: escuro e claro alternados
		float k = fract((cell.x + cell.y) / 8.0);
		if (h.kind == K_BOLT) {
			return vec4(P.o, 1.0);
		}
		return k < 0.5 ? vec4(P.o, fade) : (k < 0.75 ? vec4(P.h, fade) : acc);
	}
	if (h.kind != K_BOLT && st < 0.05) { // clarão de entrada: grãos finos claros
		return grain(lp, vec2(0.0), 0.9, 1.0, false, 0.0) > 0.0 ? vec4(P.w, 1.0) : acc;
	}
	if (zone) {
		// zona: pulso a cada ZONE_TICK (0,5 s) e um fim que apaga
		fade = clamp((h.act - st) / 0.3, 0.0, 1.0);
		float ring_r = h.rad * fract(st / 0.5);
		if (abs(r - ring_r) < 1.0 && fract((cell.x + cell.y) / 6.0) < 0.5 && fade > 0.5) {
			return vec4(P.h, 1.0);
		}
	}
	// referencial e fluxo das partículas: linha e cone correm para fora; círculos sobem/derivam no mundo; o vórtice gira
	vec2 fo = h.o;
	vec2 fx = h.ax;
	vec2 fy = h.ay;
	vec2 flow = vec2(st * (h.kind == K_LINE ? 560.0 : 360.0), 0.0);
	vec2 fd = h.ax;
	if (h.kind == K_CIRCLE) {
		fx = vec2(1.0, 0.0);
		fy = vec2(0.0, 1.0);
		flow = DRIFT[ty] * st * 3.0;
		fd = normalize(DRIFT[ty] + vec2(0.001, 0.0));
		if (pull) {
			float th = st * 2.4;
			fx = vec2(cos(th), sin(th));
			fy = vec2(-fx.y, fx.x);
			flow = vec2(0.0);
			fd = normalize(vec2(-h.rel.y, h.rel.x) + vec2(0.001, 0.0));
		}
	} else if (h.kind == K_RING) {
		flow = vec2(0.0);
		fd = normalize(h.rel + vec2(0.001, 0.0));
	} else if (h.kind == K_BOLT) {
		flow = vec2(-st * 60.0, 0.0);
	}
	vec2 pg = vec2(dot(h.rel, fx), dot(h.rel, fy));
	float edge_k = h.kind == K_LINE ? abs(lp.y) / max(h.rad * 0.5, 1.0) : (h.kind == K_CIRCLE || h.kind == K_BOLT ? r / max(h.rad, 1.0) : 0.5);
	float gdens = (zone ? 0.22 : (pull ? 0.42 : 0.5)) * fade * (1.1 - 0.4 * edge_k);
	float g = grain(pg, flow, gdens, 7.0, edge_k < 0.5 && !zone, h.tm);
	if (g > 0.0) {
		float lv = vnoise(pg * 0.05 + vec2(st * 3.0, 0.0)) + (bayer4(cell) - 0.5) * 0.2;
		acc = vec4(g > 1.5 ? P.c3 : (lv < 0.45 ? P.b : P.h), 1.0);
	}
	// vórtice: braços de espiral (cristas) girando
	if (pull) {
		float s = fract(a / TAU * 3.0 + log(max(r, 2.0)) * 1.25 + st * 2.6);
		if (s < 0.06 && r > 5.0 && bayer4(cell) < 0.8 * fade) {
			acc = vec4(s < 0.03 ? P.w : P.h, 1.0);
		}
	}
	// motivos do tipo em duas escalas
	float lk = life_k(ty);
	float dm = (zone ? 0.4 : 0.6) * fade;
	if (ty == TY_BUG) {
		dm = min(dm * 1.4, 0.9);
		flow += vec2(sin(h.tm * 23.0), cos(h.tm * 19.0)) * 3.0; // enxame que zune
	}
	float mv = motif_layer(h, ty, fo, fx, fy, flow, 14.0, dm, 11.0, lk, fd);
	if (mv == 0.0) {
		mv = motif_layer(h, ty, fo, fx, fy, flow * 0.7, 22.0, dm * 0.8, 23.0, lk, fd);
	}
	if (mv > 0.0) {
		acc = vec4(motif_col(P, mv, false), 1.0);
	}
	// assinatura do tipo
	vec2 pol = vec2(a * r, r);
	float sg = fade > 0.3 ? signature(h, ty, st, r, a, pol, round_shape) : 0.0;
	if (sg > 1.5) {
		acc = vec4(P.c1, 1.0);
	} else if (sg > 0.5) {
		acc = vec4(P.s, 1.0);
	}
	// bola: miolo aceso e fio interno
	if (h.kind == K_BOLT) {
		if (sd >= -PX) {
			return vec4(P.h, 1.0);
		}
		if (r < PX * 1.5) {
			return vec4(P.w, 1.0);
		}
	}
	// feixe: fio do eixo tracejado correndo (a linha que fere)
	if (h.kind == K_LINE && abs(lp.y) < 1.0 && fract((lp.x - st * 700.0) / 18.0) < 0.6 * fade) {
		acc = vec4(P.w, 1.0);
	}
	return acc;
}

void fragment() {
	Hz h = hz_load(v_world, v_slot);
	if (h.rad < 0.0) {
		discard; // aquecimento do shader (LegendHazardArt._warm_up)
	}
	int ty = clamp(h.skin, 0, 17);
	Pal P = pal_of(ty);
	float r = length(h.lp);
	float a = ang(h.lp);
	float sd = shape_sd(h, h.lp);
	float m;
	if (h.kind == K_LINE) {
		m = h.lp.x;
	} else if (h.kind == K_CONE) {
		m = abs(a) < h.rad - 0.04 ? a * h.reach : r;
	} else {
		m = a * r;
	}
	vec4 col = h.tm < h.tele ? warn_gym(h, P, ty, sd, m, r, a) : strike_gym(h, P, ty, sd, r, a);
	if (col.a <= 0.001) {
		discard;
	}
	COLOR = col;
}
