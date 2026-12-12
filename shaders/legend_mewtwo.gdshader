shader_type canvas_item;
render_mode unshaded, blend_mix;

// Perigos do Mewtwo em pixel art (plano docs/plans/2026-12-10-ataques-dos-lendarios.md, passo visual; skins 29..38 de
// LegendHazards e a skin interna 100 = cristal da Barreira). Um quad por perigo (scripts/legend_hazard_art.gd); formato
// dos dados em legend_common.gdshaderinc. A forma desenhada é a mesma de LegendHazards._overlaps (sem o raio do jogador).
// Mesma linguagem do Mew (legend_psy: grãos de pixel, crista clara na frente, contorno tracejado, aviso com contorno +
// fio tracejado + miolo pontilhado ralo), mas mais pesada e sombria: tinta quase preta, roxo fundo, lilás e o azul de
// cristal como acento. A menta continua marcando o que é seguro (aberturas, a parada da Barreira, o centro do Cerco).
// O chão da Caverna Cerúlea é escuro: as bordas do golpe vão em roxo/lilás, não em tinta.

const vec3 K_OUT = vec3(0.08, 0.03, 0.14);   // contorno: tinta índigo
const vec3 K_DEEP = vec3(0.26, 0.11, 0.42);  // aviso: roxo fundo
const vec3 P_MAG = vec3(0.46, 0.22, 0.74);   // roxo
const vec3 P_PINK = vec3(0.72, 0.55, 1.00);  // lilás (a cor do Mewtwo, c9a0ff)
const vec3 P_LIL = vec3(0.50, 0.80, 1.00);   // azul de cristal
const vec3 P_PALE = vec3(0.88, 0.86, 1.00);  // lilás-claro
const vec3 K_WHITE = vec3(1.00, 1.00, 1.00);
const vec3 K_VOID = vec3(0.03, 0.01, 0.07);  // miolo da Bola Sombra
const vec3 P_SAFE = vec3(0.40, 1.00, 0.78);  // menta: seguro
const vec3 P_SAFE_D = vec3(0.06, 0.36, 0.30);
const vec3 W_HI = P_PINK;
const vec3 W_LO = P_MAG;

#include "res://shaders/legend_common.gdshaderinc"
#include "res://shaders/legend_psy_common.gdshaderinc"

// Clarão de 1 quadro no começo do golpe: grãos brancos grandes, esparsos.
bool flash(Hz h, float st) {
	return st < 0.05 && grain(h.rel, vec2(0.0), 0.8, 1.0, true, 0.0) > 0.0;
}

// --- Bola Sombra: leques intercalados ---

vec4 sk_shadow_ball(Hz h) {
	vec2 lp = h.lp;
	float r = h.rad;
	float d = length(lp);
	float sd = d - r;
	vec4 acc = vec4(0.0);
	if (h.tm < h.tele) {
		float u = h.tm / h.tele;
		if (sd < PX) {
			if (sd < 0.0) {
				warn_fill(acc, h.cell, u, false);
			}
			warn_edge(acc, sd, ang(lp) * r, u, h.tm, false);
		}
		// fiapos escuros que espiralam para dentro e engrossam o miolo
		for (int k = 0; k < 5; k++) {
			float fk = float(k);
			float a = fk * 1.2566 - h.tm * 6.5;
			float rr = (r + 10.0 + 4.0 * fract(fk * 0.37)) * (1.0 - u * 0.8);
			vec2 q = abs(lp - vec2(cos(a), sin(a)) * rr);
			if (q.x < 2.0 && q.y < 2.0) {
				acc = vec4(q.x < 1.0 && q.y < 1.0 ? P_PINK : K_OUT, 1.0);
			}
		}
		float core = 2.0 + r * 0.6 * u;
		if (d < core) {
			acc = vec4(d < core - 2.0 ? K_VOID : P_MAG, 1.0);
		}
		// rumo: pontilhado até onde a bola sai
		if (lp.x > r + 4.0 && lp.x < r + 4.0 + 139.0 * u && abs(lp.y) < 1.5 && fract((lp.x - h.tm * 110.0) / 10.0) < 0.5) {
			acc = vec4(u > 0.7 && fract(h.tm * 9.0) < 0.5 ? K_WHITE : P_PINK, 1.0);
		}
		return acc;
	}
	float st = h.tm - h.tele;
	// rastro: fumaça escura em grãos parados no mundo (extra traz a velocidade desta salva), que rareia para trás
	if (lp.x < 0.0 && sd >= 0.0) {
		float back = -lp.x / (r + 50.0);
		float wide = r * (1.0 - back * 0.55);
		if (back < 1.0 && abs(lp.y) < wide) {
			float g = grain(lp, vec2(-st * h.extra, 0.0), 0.6 * (1.0 - back), 7.0, back < 0.45, h.tm * 2.0);
			if (g > 0.0) {
				acc = vec4(g > 1.5 ? P_PINK : (back < 0.5 ? P_MAG : K_DEEP), 0.95);
			}
		}
	}
	// coroa: arcos lilases que giram em volta, partidos
	if (abs(d - (r + 3.0)) < 1.0 && fract(ang(lp) * 0.4775 + st * 2.5) < 0.3) {
		acc = vec4(P_PINK, 1.0);
	}
	if (sd >= 0.0) {
		return rim_dash(sd, h.cell) ? vec4(P_MAG, 1.0) : acc;
	}
	// esfera: miolo de breu com aro roxo e um brilho; o resto do raio em grãos que giram
	float y = d / r;
	if (y < 0.55) {
		vec2 o = art_off(h.cw, h.o);
		if ((o.x == -1.0 && o.y == -2.0) || (o.x == -2.0 && o.y == -1.0)) {
			return vec4(P_PALE, 1.0);
		}
		return vec4(y > 0.4 ? P_MAG : K_VOID, 1.0);
	}
	float c = cos(-st * 11.0);
	float s = sin(-st * 11.0);
	vec2 q = vec2(c * lp.x + s * lp.y, -s * lp.x + c * lp.y);
	float g = grain(q, vec2(0.0), 0.7, 2.0, false, h.tm * 3.0);
	return g > 0.0 ? vec4(y < 0.78 ? P_PINK : P_MAG, 1.0) : acc;
}

// --- Psíquico: pressão que esmaga o chão sob o jogador ---

vec4 sk_psychic(Hz h) {
	vec2 lp = h.lp;
	float r = h.rad;
	float d = length(lp);
	float a = ang(lp);
	float sd = d - r;
	vec4 acc = vec4(0.0);
	if (sd >= PX) {
		return acc;
	}
	if (h.tm < h.tele) {
		float u = h.tm / h.tele;
		if (sd < 0.0) {
			warn_fill(acc, h.cell, u, false);
			// anéis de pressão que encolhem para o centro, pontilhados
			for (int k = 0; k < 2; k++) {
				float rr = fract(-h.tm * 1.3 + float(k) * 0.5) * r;
				if (abs(d - rr) < 1.0 && fract(a * rr / 8.0) < 0.5) {
					acc = vec4(rr < r * 0.35 ? P_PALE : P_PINK, 1.0);
				}
			}
			// olho no centro: losango que acende com o aviso
			float dm = abs(lp.x) * 0.5 + abs(lp.y) - (2.0 + 3.0 * u);
			if (dm < 0.0 && dm > -PX) {
				acc = vec4(u > 0.7 && fract(h.tm * 8.0) < 0.5 ? K_WHITE : P_LIL, 1.0);
			}
		}
		warn_edge(acc, sd, a * r, u, h.tm, false);
		return acc;
	}
	float st = h.tm - h.tele;
	if (rim_dash(sd, h.cell)) {
		return vec4(P_MAG, 1.0);
	}
	if (sd >= 0.0) {
		return acc;
	}
	if (flash(h, st)) {
		return vec4(K_WHITE, 1.0);
	}
	// frente de pressão que abre do centro até a borda em 0,12 s; atrás dela, grãos esmagados para dentro (em
	// coordenadas polares: correm para o centro)
	float f = r * min(st / 0.12, 1.0);
	float fade = clamp(1.0 - (st - 0.12) / 0.2, 0.0, 1.0);
	if (abs(d - f) < 1.0 && f < r - 1.0) {
		return vec4(K_WHITE, 1.0);
	}
	if (d < f) {
		vec2 pp = vec2(d + st * 260.0, a * r);
		float g = grain(pp, vec2(0.0), 0.5 * fade + 0.12, 9.0, d > r * 0.55, h.tm * 2.0);
		if (g > 0.0) {
			acc = vec4(g > 1.5 ? P_PINK : (d < r * 0.4 ? P_LIL : P_MAG), 1.0);
		}
		if (abs(d - r * 0.62) < 1.0 && fract(a * 1.9 - st * 3.0) < 0.4 && fade > 0.3) {
			acc = vec4(P_PALE, 1.0);
		}
	}
	return acc;
}

// --- Barreira: feixe largo que pára nos cristais criados pelo Mewtwo ---

vec4 sk_barrier(Hz h) {
	vec2 lp = h.lp;
	float hw = h.rad * 0.5;
	float sd = sd_capsule(lp, h.len, h.rad);
	bool stop = h.extra > 0.5;
	vec4 acc = vec4(0.0);
	// atrás do cristal que segura o feixe, até o alcance: a "sombra" segura em menta (bordas tracejadas, miolo ralo),
	// como as sombras da Ruptura do Mew. O cristal tem raio ~hw; a sombra começa depois dele.
	bool shade = stop && lp.x > h.len + hw * 2.0 && lp.x < h.reach && abs(lp.y) < hw;
	vec4 shade_px = vec4(0.0);
	if (shade) {
		float edge = hw - abs(lp.y);
		if (edge < PX && fract((lp.x - h.tm * 40.0) / 12.0) < 0.55) {
			shade_px = vec4(P_SAFE, 1.0);
		} else if (bayer4(h.cell) < 0.06) {
			shade_px = vec4(P_SAFE, 0.8);
		}
	}
	if (h.tm < h.tele) {
		float u = h.tm / h.tele;
		bool locked = h.tm >= h.tele - h.lock_t;
		if (warn_brackets(lp, hw, h.len, h.tm, h.tele, h.lock_t)) {
			return vec4(P_MAG, 1.0);
		}
		if (shade) {
			return shade_px;
		}
		if (sd >= PX) {
			return acc;
		}
		if (sd < 0.0) {
			warn_fill(acc, h.cell, u, locked);
			if (warn_arrows(lp, hw - 6.0, locked ? 300.0 : 120.0, h.tm)) {
				acc = vec4(locked ? K_WHITE : P_PINK, 1.0);
			}
		}
		warn_edge(acc, sd, lp.x, u, h.tm, locked);
		return acc;
	}
	float st = h.tm - h.tele;
	if (shade) {
		return shade_px;
	}
	if (stop && sd >= 0.0 && lp.x > h.len - PX) {
		// o cristal segurou: estrela de cacos e arcos de onda batendo na face dele
		vec2 e = lp - vec2(h.len - 2.0, 0.0);
		vec2 ae = abs(e);
		float g = min(st / 0.06, 1.0) * 20.0;
		if ((ae.x < 1.0 && ae.y < g) || (ae.y < 1.0 && ae.x < g * 0.6) || (abs(ae.x - ae.y) < 1.0 && ae.x < g * 0.5)) {
			acc = vec4(ae.x + ae.y < g * 0.4 ? K_WHITE : P_LIL, 1.0);
		}
		float de = length(e);
		float ring = fract(st * 3.0) * 30.0 + 8.0;
		if (e.x < 6.0 && abs(de - ring) < 1.0 && grain(lp, vec2(0.0), 0.9, 4.0, true, h.tm) > 0.0) {
			acc = vec4(P_PINK, 1.0);
		}
		return acc;
	}
	if (sd >= 0.0) {
		return rim_dash(sd, h.cell) ? vec4(P_MAG, 1.0) : acc;
	}
	if (flash(h, st)) {
		return vec4(K_WHITE, 1.0);
	}
	// feixe: crista branca no eixo, faixas em grãos que rareiam para as bordas, anéis de onda correndo a 900 px/s
	float y = abs(lp.y) / hw;
	float rip = fract((lp.x - st * 900.0) / 40.0) < 0.12 ? 0.25 : 0.0;
	acc = psy_px(1.0 - 2.0 * y, rip, lp, vec2(st * 900.0, 0.0), h.tm, 6.0);
	if (abs(lp.y) < 1.0 || (abs(abs(lp.y) - hw * 0.45) < 1.0 && fract((lp.x - st * 900.0) / 14.0) < 0.5)) {
		acc = vec4(abs(lp.y) < 1.0 ? K_WHITE : P_LIL, 1.0);
	}
	if (sd > -PX && fract((h.cell.x + h.cell.y) / 8.0) < 0.5) {
		acc = vec4(P_MAG, 1.0);
	}
	return acc;
}

// --- Onda Mental e Pulso Psíquico: anel que abre do Mewtwo com uma abertura segura bem marcada ---

vec4 m2_ring(Hz h, bool dbl) {
	vec2 lp = h.lp;
	float r = h.len;
	float d = length(lp);
	float a = ang(lp);
	float gap_h = h.extra;
	float sd = sd_ring(lp, r, h.thick, gap_h);
	vec4 acc = vec4(0.0);
	float outer = h.reach + h.thick * 0.5;
	if (d > outer + PX * 2.0) {
		return acc;
	}
	// a abertura: corredor de menta (bordas tracejadas) e setas que correm para fora no meio dele, da onda ao raio final
	if (abs(a) < gap_h + 0.05 && d > max(14.0, r - h.thick * 0.5) && d < outer) {
		float edge = (gap_h - abs(a)) * d;
		float t = a * d;
		float cx = fract((d - h.tm * 70.0) / 26.0) * 26.0;
		if (edge >= 0.0 && edge < PX && fract((d - h.tm * 40.0) / 12.0) < 0.55) {
			acc = vec4(P_SAFE, 1.0);
		} else if (edge >= PX && edge < PX * 2.0) {
			acc = vec4(P_SAFE_D, 0.55);
		} else if (edge > PX * 3.0 && abs(t) < min(10.0, edge) && abs(cx - 13.0 - abs(t) * 0.8) < 1.0) {
			acc = vec4(P_SAFE, 1.0);
		}
	}
	if (h.tm < h.tele) {
		float u = h.tm / h.tele;
		// até onde a onda vai: pontilhado no raio final, fora da abertura
		if (abs(d - h.reach) < 1.0 && abs(a) > gap_h && fract(a * d / 10.0) < 0.3) {
			acc = vec4(u > 0.75 && fract(h.tm * 8.0) < 0.5 ? P_PINK : P_MAG, 1.0);
		}
		// no raio final, a abertura: colchetes de menta
		if (abs(abs(a) - gap_h) * d < PX && abs(d - h.reach) < 8.0) {
			acc = vec4(P_SAFE, 1.0);
		}
		if (sd >= PX) {
			return acc;
		}
		if (sd < 0.0) {
			warn_fill(acc, h.cell, u, false);
		}
		warn_edge(acc, sd, a * r, u, h.tm, false);
		return acc;
	}
	// ecos atrás da onda: dois fios pontilhados que ficam para trás e rareiam
	for (int k = 1; k < 3; k++) {
		float er = r - h.thick * 0.5 - 12.0 * float(k);
		if (er > 20.0 && abs(d - er) < 1.0 && abs(a) > gap_h && bayer4(h.cell) < 0.5 / float(k)) {
			acc = vec4(dbl ? P_LIL : P_MAG, 1.0);
		}
	}
	if (sd >= PX) {
		return acc;
	}
	if (rim_dash(sd, h.cell)) {
		return vec4(abs(a) < gap_h + 0.2 ? P_SAFE_D : P_MAG, 1.0);
	}
	if (sd >= 0.0) {
		return acc;
	}
	// a onda: crista clara na frente (para fora), grãos que adensam para a frente; o Pulso tem duas cristas e brilhos azuis
	float v = (d - r) / (h.thick * 0.5);
	if (dbl) {
		v = v < 0.0 ? v * 2.0 + 1.0 : v * 2.0 - 1.0;
	}
	float rip = (vnoise(vec2(a * r * 0.06 - h.tm * 6.0, 2.0)) - 0.5) * 0.3;
	acc = psy_px(v, rip, h.rel, vec2(0.0), h.tm, dbl ? 8.0 : 4.0);
	float frame = floor(h.tm * 12.0);
	if (h21(floor(h.cw / 4.0) + frame) > 0.965) {
		acc = vec4(dbl ? P_LIL : K_WHITE, 1.0);
	}
	if (sd > -PX && fract((h.cell.x + h.cell.y) / 8.0) < 0.5 && v < 0.0) {
		acc = vec4(K_DEEP, 1.0);
	}
	return acc;
}

// --- Raio Confuso: feixe fino que varre girando ---

vec4 sk_confuse(Hz h) {
	vec2 lp = h.lp;
	float hw = h.rad * 0.5;
	float sd = sd_capsule(lp, h.len, h.rad);
	float sgn = h.spin < 0.0 ? -1.0 : 1.0;
	vec4 acc = vec4(0.0);
	if (h.tm < h.tele) {
		float u = h.tm / h.tele;
		// setas de lado, para onde o feixe vai varrer (fora da faixa, dos dois lados do miolo)
		float cx = fract(lp.x / 44.0) * 44.0 - 22.0;
		float side = lp.y * sgn;
		float tip = hw + 12.0 + fract(h.tm * 1.6) * 6.0;
		float sl = side - tip + abs(cx) * 0.9;
		if (lp.x > 20.0 && lp.x < h.len && abs(cx) < 9.0 && side > hw + 1.0 && (abs(sl) < 1.0 || abs(sl + 5.0) < 1.0)) {
			return vec4(u > 0.75 && fract(h.tm * 8.0) < 0.5 ? K_WHITE : P_PINK, 1.0);
		}
		if (sd >= PX) {
			return acc;
		}
		if (sd < 0.0) {
			warn_fill(acc, h.cell, u, false);
			// espiral que já gira no eixo
			float yy = sin(lp.x * 0.06 - h.tm * 8.0) * hw * 0.6;
			if (abs(lp.y - yy) < 1.0 && fract(lp.x / 6.0) < 0.5) {
				acc = vec4(P_LIL, 1.0);
			}
		}
		warn_edge(acc, sd, lp.x, u, h.tm, false);
		return acc;
	}
	float st = h.tm - h.tele;
	if (sd >= 0.0) {
		return rim_dash(sd, h.cell) ? vec4(P_MAG, 1.0) : acc;
	}
	if (flash(h, st)) {
		return vec4(K_WHITE, 1.0);
	}
	// hélice: dois fios (lilás-claro e azul) que se trançam e correm para fora; miolo pontilhado; grãos roxos entre eles
	float ph = lp.x * 0.07 - st * 24.0;
	float y1 = sin(ph) * hw * 0.75;
	float y2 = -y1;
	bool front = cos(ph) > 0.0;
	if (abs(lp.y - y1) < 1.0) {
		return vec4(front ? P_PALE : P_PINK, 1.0);
	}
	if (abs(lp.y - y2) < 1.0) {
		return vec4(front ? P_MAG : P_LIL, 1.0);
	}
	if (abs(lp.y) < 1.0 && fract((lp.x - st * 600.0) / 10.0) < 0.5) {
		return vec4(K_WHITE, 1.0);
	}
	if (grain(lp, vec2(st * 500.0, 0.0), 0.35, 10.0, false, h.tm) > 0.0) {
		acc = vec4(abs(lp.y) < hw * 0.5 ? P_PINK : P_MAG, 1.0);
	}
	return acc;
}

// --- Cerco Telecinético: oito esferas em volta do jogador; o centro é seguro na primeira batida ---
// Aqui o eixo +x aponta para o centro do cerco e len guarda a distância até ele (legend_hazard_art.gd).

vec4 sk_siege(Hz h) {
	vec2 lp = h.lp;
	float r = h.rad;
	float dist = h.len;
	float d = length(lp);
	float a = ang(lp);
	float sd = d - r;
	vec4 acc = vec4(0.0);
	// o buraco seguro no meio: arco de menta tracejado (este pedaço é 1/6 do círculo, voltado para esta esfera)
	vec2 dv = lp - vec2(dist, 0.0);
	float dd = length(dv);
	float safe_r = dist - r - 6.0;
	if (dist > 0.0 && abs(dd - safe_r) < 1.0 && adiff(ang(dv), 3.14159265) < 0.3927 && fract(ang(dv) * safe_r / 8.0 + h.tm) < 0.5) {
		return vec4(P_SAFE, 1.0);
	}
	if (h.tm < h.tele) {
		float u = h.tm / h.tele;
		// eco que fecha: um contorno pontilhado vem de fora até a esfera (o cerco se fechando)
		float slide = (1.0 - u) * 40.0;
		float dg = length(lp + vec2(slide, 0.0));
		if (slide > 2.0 && abs(dg - r) < 1.0 && fract(ang(lp + vec2(slide, 0.0)) * 2.55) < 0.5) {
			acc = vec4(P_MAG, 1.0);
		}
		if (sd >= PX) {
			return acc;
		}
		if (sd < 0.0) {
			warn_fill(acc, h.cell, u, false);
			// setas (>) pequenas correndo para o centro do cerco
			float cx = fract((lp.x - h.tm * 50.0) / 18.0) * 18.0 - 9.0;
			if (abs(cx + abs(lp.y) * 0.7) < 1.0 && abs(lp.y) < 7.0 && abs(lp.x) < r * 0.6) {
				acc = vec4(u > 0.75 && fract(h.tm * 8.0) < 0.5 ? K_WHITE : P_PINK, 1.0);
			}
			// miolo: a esfera se formando
			float core = 3.0 + r * 0.25 * u;
			if (abs(d - core) < 1.0) {
				acc = vec4(P_LIL, 1.0);
			}
		}
		warn_edge(acc, sd, a * r, u, h.tm, false);
		return acc;
	}
	float st = h.tm - h.tele;
	if (sd >= 0.0) {
		return rim_dash(sd, h.cell) ? vec4(P_MAG, 1.0) : acc;
	}
	if (flash(h, st)) {
		return vec4(K_WHITE, 1.0);
	}
	// esfera telecinética: fio claro partido que gira na borda, casca de grãos roxos, miolo ralo com estrela azul
	if (sd > -PX) {
		return vec4(fract(a * 0.9549 - st * 3.0) < 0.6 ? P_PALE : P_MAG, 1.0);
	}
	float c = cos(st * 8.0);
	float s = sin(st * 8.0);
	vec2 q = vec2(c * lp.x + s * lp.y, -s * lp.x + c * lp.y);
	float v = (d - r * 0.62) / (r * 0.38);
	if (v > -1.0) {
		acc = psy_px(min(v, 0.72), 0.0, q, vec2(0.0), h.tm, 11.0);
	} else if (bayer4(h.cell) < 0.08) {
		acc = vec4(P_MAG, 0.8);
	}
	vec2 ao = abs(art_off(h.cw, h.o));
	if ((ao.x < 1.0 && ao.y < 4.0) || (ao.y < 1.0 && ao.x < 4.0)) {
		acc = vec4(ao.x + ao.y < 2.0 ? K_WHITE : P_LIL, 1.0);
	}
	return acc;
}

// --- Clones: três raios finos que cruzam no jogador; os de clone saem de um fantasma do Mewtwo ---

// Silhueta do Mewtwo em pixels de arte (o = deslocamento inteiro desde o centro dela, y para baixo): 2 = miolo,
// 1 = borda, 0 = fora. Cabeça pequena com chifres curtos, peito, quadril largo, pernas grossas e a cauda que dá a volta.
float mewtwo_shape(vec2 o) {
	vec2 hd = (o - vec2(0.0, -8.0)) / vec2(3.3, 2.8);
	vec2 tr = (o - vec2(0.0, -2.5)) / vec2(3.2, 3.6);
	vec2 hp = (o - vec2(0.0, 3.0)) / vec2(4.8, 2.6);
	float in_h = dot(hd, hd);
	float in_t = dot(tr, tr);
	float in_p = dot(hp, hp);
	bool horn = (abs(o.x + 2.5 + (o.y + 10.0) * 0.3) < 0.8 || abs(o.x - 2.5 - (o.y + 10.0) * 0.3) < 0.8)
			&& o.y >= -12.0 && o.y <= -10.0;
	bool leg = abs(abs(o.x) - 2.8) < 1.3 && o.y > 4.0 && o.y <= 9.0;
	bool foot = o.y > 8.5 && o.y < 10.5 && abs(abs(o.x) - 3.2) < 1.6;
	bool arm = abs(abs(o.x) - (3.8 + (o.y + 4.0) * 0.4)) < 0.8 && o.y >= -5.0 && o.y <= 2.0;
	vec2 tc = o - vec2(7.0, 2.0);
	float ta = atan(tc.y, tc.x);
	bool tail = abs(length(tc) - 4.0) < 1.0 && ta > -0.7 && ta < 2.7;
	bool tip = length(o - vec2(10.1, -0.6)) < 1.7;
	if (in_h < 0.6 || in_t < 0.6 || in_p < 0.6) {
		return 2.0;
	}
	if (in_h < 1.0 || in_t < 1.0 || in_p < 1.0 || horn || leg || foot || arm || tail || tip) {
		return 1.0;
	}
	return 0.0;
}

// Fantasma tremeluzente do Mewtwo de pé sobre `o` (mundo): linhas que escorregam, quadros que somem, sombra borrada.
vec4 mewtwo_ghost(Hz h, float vis) {
	vec4 acc = vec4(0.0);
	vec2 w = h.cw - h.o;
	vec2 e = w / vec2(18.0, 6.0);
	float ee = dot(e, e);
	if (ee < 1.0 && bayer4(h.cell) < 0.5 * (1.0 - ee) * vis) {
		acc = vec4(K_OUT, 0.6);
	}
	float frame = floor(h.tm * 14.0);
	if (h21(vec2(frame, h.o.x)) > 0.86) {
		return acc; // quadro em que o fantasma some
	}
	float bob = floor(sin(h.tm * 4.0 + h.o.y * 0.01) * 1.5 + 0.5);
	vec2 q = floor(w / PX) - vec2(0.0, -11.0 + bob);
	float slip = h21(vec2(q.y, frame)) > 0.8 ? (h21(vec2(q.y, frame + 7.0)) < 0.5 ? -1.0 : 1.0) : 0.0;
	q.x -= slip;
	float m = mewtwo_shape(q);
	if (m > 0.0 && bayer4(h.cell) < vis) {
		vec3 c = m > 1.5 ? (mod(q.y, 2.0) < 1.0 ? P_PINK : P_LIL) : P_MAG;
		float al = m > 1.5 ? 0.6 : 0.92;
		if (abs(q.x) == 1.0 && q.y == -8.0) {
			c = K_WHITE; // olhos acesos
			al = 1.0;
		}
		acc = vec4(c, al);
	}
	return acc;
}

vec4 sk_clone(Hz h) {
	vec2 lp = h.lp;
	float hw = h.rad * 0.5;
	float sd = sd_capsule(lp, h.len, h.rad);
	bool clone = h.seed > 0.5;
	vec4 acc = vec4(0.0);
	float st = max(h.tm - h.tele, 0.0);
	if (h.tm < h.tele) {
		float u = h.tm / h.tele;
		if (sd < PX) {
			if (sd < 0.0) {
				warn_fill(acc, h.cell, u, false);
				// motas que correm da origem para o jogador
				if (abs(lp.y) < 1.0 && fract((lp.x - h.tm * 260.0) / 30.0) < 0.15) {
					acc = vec4(P_LIL, 1.0);
				}
			}
			warn_edge(acc, sd, lp.x, u, h.tm, false);
		}
		// carga na boca do raio
		float dc = length(lp);
		if (dc < 2.0 + 4.0 * u) {
			acc = vec4(dc < 2.0 + 4.0 * u - 2.0 ? K_WHITE : P_PINK, 1.0);
		}
	} else if (sd < 0.0) {
		if (flash(h, st)) {
			acc = vec4(K_WHITE, 1.0);
		} else {
			// raio fino: fio branco no eixo, grãos lilás/roxo correndo
			float y = abs(lp.y) / hw;
			acc = psy_px(1.0 - 2.0 * y, 0.0, lp, vec2(st * 1100.0, 0.0), h.tm, 12.0);
			if (abs(lp.y) < 1.0) {
				acc = vec4(K_WHITE, 1.0);
			}
			if (sd > -PX && fract((h.cell.x + h.cell.y) / 8.0) < 0.5) {
				acc = vec4(P_MAG, 1.0);
			}
		}
	} else if (rim_dash(sd, h.cell)) {
		acc = vec4(P_MAG, 1.0);
	}
	if (clone) {
		// o fantasma: aparece no começo do aviso, some em pontilhado logo depois do disparo
		float vis = min(h.tm / 0.15, 1.0) * (1.0 - st / 0.3);
		if (vis > 0.0) {
			vec4 g = mewtwo_ghost(h, vis);
			if (g.a > 0.0) {
				acc = g;
			}
		}
	}
	return acc;
}

// --- Quebra-Chão: oito fatias de 45°; o chão racha no aviso e estilhaça no golpe ---

vec4 sk_shatter(Hz h) {
	vec2 lp = h.lp;
	float d = length(lp);
	float sd = sd_cone(lp, h.rad, h.reach);
	vec4 acc = vec4(0.0);
	if (h.tm < h.tele) {
		float u = h.tm / h.tele;
		if (sd >= PX) {
			return acc;
		}
		if (sd < 0.0) {
			// fatia grande: pontilhado mais ralo que o comum (o chão e os sprites aparecem), as rachaduras dão a forma
			if (bayer4(h.cell) < 0.05 + 0.04 * floor(clamp(u, 0.0, 0.999) * 4.0)) {
				acc = vec4(K_DEEP, 0.85);
			}
			// as rachaduras correm do Mewtwo para fora; a mesma semente em todas as fatias: o chão é um só
			float cr = cracks(h.rel, 30.0, 7.0);
			if (cr < 1.0 && d < h.reach * (0.15 + 0.95 * u)) {
				bool hot = u > 0.7 && fract(h.tm * 8.0) < 0.5;
				acc = vec4(hot ? P_LIL : (u > 0.45 ? P_MAG : K_OUT), 1.0);
			}
		}
		warn_edge(acc, sd, d, u, h.tm, false);
		return acc;
	}
	float st = h.tm - h.tele;
	if (sd >= 0.0) {
		return rim_dash(sd, h.cell) ? vec4(P_MAG, 1.0) : acc;
	}
	if (flash(h, st)) {
		return vec4(K_WHITE, 1.0);
	}
	// o chão abre do Mewtwo para fora em 0,15 s: rachaduras escuras; só parte delas acende (azul que pisca), o resto
	// solta poeira roxa que sobe
	float cr = cracks(h.rel, 30.0, 7.0);
	float fade = clamp(1.0 - st / 0.4, 0.0, 1.0);
	bool open_ = d < h.reach * min(st / 0.15, 1.0) + 20.0;
	if (cr < 1.0 && open_) {
		bool lit = vnoise(h.rel / 46.0 + 3.0) > 0.42;
		acc = lit ? vec4(fract(h.tm * 10.0 + d * 0.01) < 0.5 ? P_LIL : P_PALE, 1.0) : vec4(K_OUT, 1.0);
		if (!lit && fract((h.cell.x + h.cell.y) / 6.0) < 0.34) {
			acc = vec4(P_MAG, 1.0);
		}
	} else if (cr < 3.0 && open_ && bayer4(h.cell) < 0.2 * fade) {
		acc = vec4(P_MAG, 1.0);
	} else if (grain(h.rel, vec2(0.0, -st * 120.0), 0.12 * fade + 0.03, 13.0, false, h.tm) > 0.0) {
		acc = vec4(P_MAG, 0.9);
	}
	// lascas do chão: pedras de 5×4 pixels de arte lançadas para cima (parábola) e caindo; a sombra fica no chão
	float lift_k = sin(3.14159 * clamp(st / 0.4, 0.0, 1.0));
	for (int k = 0; k < 4; k++) {
		vec2 id = floor(h.rel / 20.0) + vec2(0.0, float(k));
		float hv = h21(id + 31.0);
		if (hv < 0.8) {
			continue;
		}
		vec2 c = (id + 0.5) * 20.0 + (vec2(h21(id + 3.1), h21(id + 8.7)) - 0.5) * 8.0;
		vec2 cl = vec2(dot(c, h.ax), dot(c, h.ay));
		if (sd_cone(cl, h.rad, h.reach) > -8.0) {
			continue;
		}
		float lift = (0.4 + 0.6 * h21(id + 5.5)) * 56.0 * lift_k;
		vec2 off = h.rel - (c - vec2(0.0, lift));
		// bloco de 5×4 pixels de arte com os cantos cortados: contorno de tinta, face de cima clara, lado roxo
		vec2 ao = floor(off / PX + 0.5);
		bool in_box = abs(ao.x) <= 2.0 && ao.y >= -2.0 && ao.y <= 1.0;
		bool corner = abs(ao.x) == 2.0 && (ao.y == -2.0 || ao.y == 1.0);
		if (in_box && !corner) {
			bool rim = abs(ao.x) == 2.0 || ao.y == -2.0 || ao.y == 1.0;
			vec3 rc = rim ? K_OUT : (ao.y < 0.0 ? (ao.x < 0.0 ? P_PALE : P_LIL) : P_MAG);
			return vec4(rc, 1.0);
		}
		vec2 so = abs(h.rel - c) / vec2(6.0, 3.0);
		if (lift > 6.0 && dot(so, so) < 1.0 && bayer4(h.cell) < 0.5) {
			acc = vec4(K_OUT, 0.8);
		}
	}
	return acc;
}

// --- Tempestade Mental: esferas mentais caem do alto em sequência ---

vec4 sk_storm(Hz h) {
	vec2 lp = h.lp; // o círculo não gira: lp está no referencial do mundo (y < 0 = para cima)
	float r = h.rad;
	float d = length(lp);
	float a = ang(lp);
	float sd = d - r;
	vec4 acc = vec4(0.0);
	if (h.tm < h.tele) {
		float u = h.tm / h.tele;
		// a esfera caindo (acelera) com um rastro de grãos acima dela
		float fall = 196.0 * (1.0 - u * u); // começa dentro do quad (SKY = 210 px)
		vec2 bo = lp + vec2(0.0, fall);
		float br = 5.0 + 4.0 * u;
		float bd = length(bo);
		if (bd < br + PX) {
			vec2 ob = floor(bo / PX + 0.5);
			if (ob.x == -1.0 && ob.y == -1.0) {
				return vec4(P_PALE, 1.0); // brilho
			}
			return vec4(bd < br - 2.0 ? K_VOID : (bd < br ? P_MAG : P_PINK), 1.0);
		}
		// risco da queda: fio lilás no eixo e grãos que ficam para trás
		if (bo.y < -br && bo.y > -60.0) {
			if (abs(bo.x) < 1.0 && fract((bo.y + h.tm * 300.0) / 8.0) < 0.6) {
				return vec4(bo.y > -30.0 ? P_PINK : P_MAG, 1.0);
			}
			if (abs(bo.x) < br * (1.0 + bo.y / 60.0) + 1.0 && grain(lp, vec2(0.0, -h.tm * 400.0), 0.5, 14.0, false, h.tm) > 0.0) {
				return vec4(P_MAG, 1.0);
			}
		}
		if (sd >= PX) {
			return acc;
		}
		if (sd < 0.0) {
			warn_fill(acc, h.cell, u, false);
			// sombra que cresce no chão
			vec2 e = lp / vec2(r * 0.2 + r * 0.4 * u, (r * 0.2 + r * 0.4 * u) * 0.5);
			if (dot(e, e) < 1.0 && bayer4(h.cell) < 0.5) {
				acc = vec4(K_OUT, 0.8);
			}
		}
		warn_edge(acc, sd, a * r, u, h.tm, false);
		return acc;
	}
	float st = h.tm - h.tele;
	if (sd >= 0.0) {
		return rim_dash(sd, h.cell) ? vec4(P_MAG, 1.0) : acc;
	}
	if (flash(h, st)) {
		return vec4(K_WHITE, 1.0);
	}
	// impacto: anel de crista que abre, cacos voando para fora em grãos, cratera rachada no meio
	float f = r * min(st / 0.1, 1.0);
	float fade = clamp(1.0 - st / 0.3, 0.0, 1.0);
	float v = (d - f) / 10.0 + 1.0;
	if (d < f + 1.0 && d > f - 10.0) {
		acc = psy_px(clamp(v * 2.0 - 1.0, -1.0, 1.0), 0.0, lp, vec2(0.0), h.tm, 15.0);
	}
	if (d < f) {
		vec2 pp = vec2(d - st * 300.0, a * r * 0.6);
		if (grain(pp, vec2(0.0), 0.3 * fade, 16.0, false, h.tm) > 0.0) {
			acc = vec4(P_PINK, 1.0);
		}
	}
	if (d < r * 0.55 && cracks(lp, 12.0, floor(h.seed * 10.0)) < 1.0) {
		acc = vec4(fade > 0.5 ? P_LIL : P_MAG, 1.0);
	}
	return acc;
}

void fragment() {
	Hz h = hz_load(v_world, v_slot);
	vec4 col;
	if (h.skin == 29) {
		col = sk_shadow_ball(h);
	} else if (h.skin == 30) {
		col = sk_psychic(h);
	} else if (h.skin == 31) {
		col = sk_barrier(h);
	} else if (h.skin == 32) {
		col = m2_ring(h, false);
	} else if (h.skin == 33) {
		col = sk_confuse(h);
	} else if (h.skin == 34) {
		col = sk_siege(h);
	} else if (h.skin == 35) {
		col = sk_clone(h);
	} else if (h.skin == 36) {
		col = m2_ring(h, true);
	} else if (h.skin == 37) {
		col = sk_shatter(h);
	} else if (h.skin == 38) {
		col = sk_storm(h);
	} else if (h.skin == 100) {
		col = sk_crystal_block(h);
	} else {
		col = sk_basic(h);
	}
	if (col.a <= 0.001) {
		discard;
	}
	COLOR = hz_league(h, col);
}
