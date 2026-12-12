shader_type canvas_item;
render_mode unshaded, blend_mix;

// Perigos do Moltres em pixel art (plano docs/plans/2026-12-10-ataques-dos-lendarios.md, passo visual; skins 13..21 de
// LegendHazards). Um quad por perigo (scripts/legend_hazard_art.gd); formato dos dados em legend_common.gdshaderinc.
// A forma desenhada é a mesma de LegendHazards._overlaps (sem o raio do jogador). Paleta de fogo curta: marrom-brasa no
// contorno, fumaça escura, vermelho-sangue no aviso, vermelho, laranja, amarelo e amarelo-claro no fogo. As chamas são
// temperatura posterizada em 5 tons com pontilhado Bayer (sem degradê) e sobem no eixo y do mundo, em qualquer giro.

const vec3 K_OUT = vec3(0.17, 0.04, 0.03);   // contorno: marrom-brasa
const vec3 F_SMOKE = vec3(0.23, 0.15, 0.15); // fumaça escura
const vec3 K_DEEP = vec3(0.46, 0.07, 0.04);  // aviso: vermelho-sangue
const vec3 F_RED = vec3(0.84, 0.17, 0.04);
const vec3 F_ORG = vec3(1.00, 0.47, 0.08);
const vec3 F_YEL = vec3(1.00, 0.80, 0.24);
const vec3 F_PALE = vec3(1.00, 0.96, 0.74);
const vec3 K_WHITE = F_PALE;
const vec3 W_HI = F_ORG;
const vec3 W_LO = F_RED;

#include "res://shaders/legend_common.gdshaderinc"

// Temperatura 0..1 em 5 tons (com pontilhado de 1/16 nas divisas): fumaça, vermelho-sangue, vermelho, laranja, amarelo,
// amarelo-claro.
vec4 heat(float t, vec2 cell) {
	t += (bayer4(cell) - 0.5) * 0.12;
	if (t < 0.12) {
		return vec4(F_SMOKE, 0.75);
	}
	if (t < 0.3) {
		return vec4(K_DEEP, 1.0);
	}
	if (t < 0.5) {
		return vec4(F_RED, 1.0);
	}
	if (t < 0.7) {
		return vec4(F_ORG, 1.0);
	}
	if (t < 0.88) {
		return vec4(F_YEL, 1.0);
	}
	return vec4(F_PALE, 1.0);
}

// Fogo em partículas: a temperatura `t` do ponto vira densidade de grãos (brasas de 1 px de arte; as quentes, de 2×2)
// que andam com `flow`; nada de massa contínua, o chão e os sprites aparecem entre eles.
vec4 flame_px(float t, vec2 p, vec2 flow, float tm, float seed) {
	if (t < 0.06) {
		return vec4(0.0);
	}
	float g = grain(p, flow, clamp(t * 1.15, 0.0, 0.95), seed, t > 0.35, tm);
	if (g == 0.0) {
		return vec4(0.0);
	}
	return heat(t + (g > 1.5 ? 0.14 : -0.04), floor(p / PX));
}

// Chamas que sobem (y do mundo): `core` 0..1 = quanto este ponto está no miolo da área (1 no meio, 0 na borda).
// Línguas: colunas de ~14 px que ondulam e sobem; o miolo de cada língua é mais quente que o vão entre elas.
float flame_t(vec2 cw, float core, float st, float seed) {
	float wob = vnoise(vec2(cw.x * 0.05 + seed, cw.y * 0.03 + st * 2.6));
	float col = abs(fract(cw.x / 15.0 + wob * 0.9 + seed * 0.1) - 0.5) * 2.0; // 0 no meio da língua
	float rise = vnoise(vec2(cw.x * 0.11 + seed * 2.0, cw.y * 0.06 + st * 5.5));
	return core * 0.62 + (1.0 - col) * 0.32 + (rise - 0.5) * 0.55 - 0.05;
}

// Brasas soltas que sobem: 1 pixel de arte em células de 14 px.
bool ember_px(vec2 cw, float st, float seed, float dens) {
	vec2 g = vec2(cw.x, cw.y + st * 70.0) / 14.0;
	vec2 id = floor(g);
	if (h21(id + seed) > dens) {
		return false;
	}
	vec2 c = (id + vec2(h21(id + 3.7), h21(id + 9.1)) * 0.7 + 0.15) * 14.0 - vec2(0.0, st * 70.0);
	vec2 off = art_off(cw, c);
	return off.x == 0.0 && off.y == 0.0;
}

// --- Chamarada: 3 jatos de fogo em leque ---

vec4 sk_flare(Hz h) {
	vec2 lp = h.lp;
	float hw = h.rad * 0.5;
	float sd = sd_capsule(lp, h.len, h.rad);
	vec4 acc = vec4(0.0);
	if (h.tm < h.tele) {
		if (sd >= PX) {
			return acc;
		}
		float u = h.tm / h.tele;
		if (sd < 0.0) {
			warn_fill(acc, h.cell, u, false);
			// calor que já corre pela faixa: brasas e uma frente que avança do bico
			float front = h.len * min(u * 1.25, 1.0);
			if (lp.x < front && ember_px(h.cw, h.tm * 2.0, ang(h.ax), 0.32)) {
				acc = vec4(F_ORG, 1.0);
			}
			if (abs(lp.x - front) < PX && front < h.len) {
				acc = vec4(F_YEL, 1.0);
			}
		}
		warn_edge(acc, sd, lp.x, u, h.tm, false);
		return acc;
	}
	if (sd >= 0.0) {
		return rim_dash(sd, h.cell) ? vec4(K_OUT, 1.0) : acc;
	}
	if (sd >= 0.0) {
		return acc;
	}
	float st = h.tm - h.tele;
	if (st < 0.05) {
		return grain(h.rel, vec2(0.0), 0.9, 1.0, true, 0.0) > 0.0 ? vec4(sd > -PX ? F_ORG : F_PALE, 1.0) : acc;
	}
	// jato: miolo quente no eixo, que esfria para a borda e na ponta; o ruído corre para frente
	float y = abs(lp.y) / hw;
	vec2 q = vec2(lp.x * 0.045 - st * 16.0, lp.y * 0.16) + ang(h.ax) * 5.0;
	float n = vnoise(q) * 0.65 + vnoise(q * 2.1 + 3.0) * 0.35;
	float tip = clamp((lp.x - h.len + 60.0) / 60.0, 0.0, 1.0);
	float t = 1.05 - y * y * 0.85 + (n - 0.5) * 0.75 - tip * 0.45;
	acc = flame_px(t, lp, vec2(st * 380.0, 0.0), h.tm, 1.0);
	if (sd > -PX && fract((h.cell.x + h.cell.y) / 8.0) < 0.5) {
		acc = vec4(K_DEEP, 1.0);
	}
	return acc;
}

// --- Tornado de Fogo: redemoinho de chamas que anda e puxa ---

vec4 sk_fire_twister(Hz h) {
	vec2 lp = h.lp;
	float R = h.rad;
	float r = length(lp);
	float sd = r - R;
	vec4 acc = vec4(0.0);
	if (sd >= PX) {
		return acc;
	}
	float a = ang(lp);
	if (h.tm < h.tele) {
		float u = h.tm / h.tele;
		if (sd < 0.0) {
			warn_fill(acc, h.cell, u, false);
			// chão chamuscado: espiral escura girando e brasas sendo puxadas para o olho
			float s = fract(a / 6.2832 * 3.0 + log(max(r, 2.0)) * 1.3 - h.tm * 1.4);
			if (s < 0.1 + 0.12 * u && r > 6.0) {
				over(acc, K_OUT, 0.8);
			}
			float k = fract(a / 6.2832 * 3.0 + log(max(r, 2.0)) * 1.3 - h.tm * 1.4 + 0.5);
			if (k < 0.03 && r > 10.0 && fract(r / 9.0 - h.tm * 2.0) < 0.3) {
				acc = vec4(F_ORG, 1.0);
			}
		}
		warn_edge(acc, sd, a * R, u, h.tm, false);
		return acc;
	}
	if (sd >= 0.0) {
		return rim_dash(sd, h.cell) ? vec4(K_OUT, 1.0) : acc;
	}
	float st = h.tm - h.tele;
	// braços de fogo em espiral (log) girando rápido; a parede de fora é fumaça; o olho é escuro
	float s = fract(a / 6.2832 * 3.0 + log(max(r, 2.0)) * 1.2 - st * 2.8);
	float n = vnoise(vec2(a * 2.0 + st * 3.0, r * 0.1 - st * 4.0));
	float t = 1.0 - abs(s - 0.4) * 2.2 + (n - 0.5) * 0.5;
	t *= 1.0 - smoothstep(0.65, 1.0, r / R) * 0.7;
	vec2 q = vec2(cos(st * 2.5) * lp.x + sin(st * 2.5) * lp.y, -sin(st * 2.5) * lp.x + cos(st * 2.5) * lp.y);
	acc = flame_px(t + 0.15, q, vec2(0.0), h.tm, 2.0);
	// crista de cada braço: fio contínuo de 1–2 px (lê como espiral girando)
	if (abs(s - 0.4) < 0.035 && r > 7.0) {
		acc = heat(0.8 - r / R * 0.4, h.cell);
	}
	if (r > R - PX * 3.0) {
		acc = grain(q, vec2(0.0), 0.6, 7.0, false, h.tm) > 0.0 ? vec4(F_SMOKE, 0.9) : vec4(0.0);
	}
	if (r < 7.0) {
		acc = vec4(r < 4.0 ? K_OUT : F_SMOKE, 1.0);
	}
	// brasas orbitando
	for (int k = 0; k < 4; k++) {
		float fk = float(k);
		float oa = st * (4.0 + fk * 0.7) + fk * 1.6 + h.seed;
		vec2 c2 = vec2(cos(oa), sin(oa)) * R * (0.45 + 0.13 * fk);
		vec2 q = abs(lp - c2);
		if (q.x < 3.0 && q.y < 3.0) {
			acc = vec4((q.x < 1.0 && q.y < 1.0) ? F_PALE : F_ORG, 1.0);
		}
	}
	return acc;
}

// --- Fissura: as fendas de lava do centro se abrem e explodem em magma ---

vec4 sk_fissure(Hz h) {
	vec2 lp = h.lp;
	float hw = h.rad * 0.5;
	float sd = sd_capsule(lp, h.len, h.rad);
	vec4 acc = vec4(0.0);
	float seed = ang(h.ax) * 11.0;
	if (h.tm < h.tele) {
		if (sd >= PX) {
			return acc;
		}
		float u = h.tm / h.tele;
		if (sd < 0.0) {
			warn_fill(acc, h.cell, u, false);
			// a racha corre do centro para fora e abre: borda escura, brilho de lava por dentro
			float run = h.len * min(u * 1.3, 1.0);
			if (lp.x < run) {
				float d = zig(lp, 7.0, 14.0, seed, 0.0);
				float wd = 1.0 + 3.0 * u;
				if (d < wd) {
					acc = vec4(d < wd - 1.5 ? (u > 0.75 && fract(h.tm * 8.0) < 0.5 ? F_PALE : F_ORG) : K_OUT, 1.0);
				} else if (d < wd + 1.5) {
					acc = vec4(K_OUT, 1.0);
				}
				// rachas finas que saem da principal
				if (cracks(h.rel, 26.0, seed) < 1.0 && d < hw * u) {
					acc = vec4(u > 0.5 ? F_RED : K_OUT, 1.0);
				}
			}
		}
		warn_edge(acc, sd, lp.x, u, h.tm, false);
		return acc;
	}
	if (sd >= 0.0) {
		return rim_dash(sd, h.cell) ? vec4(K_OUT, 1.0) : acc;
	}
	if (sd >= 0.0) {
		return acc;
	}
	float st = h.tm - h.tele;
	if (st < 0.06) {
		return grain(h.rel, vec2(0.0), 0.9, 1.0, true, 0.0) > 0.0 ? vec4(sd > -PX ? F_ORG : F_PALE, 1.0) : acc;
	}
	// magma: veio quente no meio correndo para fora; placas de crosta escura com costuras acesas; labaredas por cima
	float y = abs(lp.y) / hw;
	vec2 q = vec2(lp.x * 0.05 - st * 4.0, lp.y * 0.09) + seed;
	float n = vnoise(q) * 0.6 + vnoise(q * 2.3 + 1.0) * 0.4;
	float t = 1.0 - y * 0.75 + (n - 0.5) * 0.6;
	float crust = cracks(h.rel + vec2(0.0, st * 10.0), 15.0, seed + 2.0);
	if (y > 0.35 && crust > 2.2) {
		t = min(t, 0.24 + 0.1 * n);
	}
	acc = flame_px(t, lp, vec2(st * 60.0, 0.0), h.tm, 5.0);
	// costuras do magma (fios finos) e labaredas que sobem
	if (y < 0.85 && crust < 1.0) {
		acc = heat(0.62 - y * 0.2, h.cell);
	}
	float ft = flame_t(h.cw, 0.55 - y * 0.4, st, seed);
	vec4 fl = flame_px(ft + 0.1, h.cw, vec2(0.0, -st * 120.0), h.tm, 6.0);
	if (ft > 0.5 && fl.a > 0.0) {
		acc = fl;
	}
	if (sd > -PX && fract((h.cell.x + h.cell.y) / 8.0) < 0.5) {
		acc = vec4(K_DEEP, 1.0);
	}
	return acc;
}

// --- Pista: o anel da pista do estádio acende ---

vec4 sk_track(Hz h) {
	vec2 lp = h.lp;
	float r = h.len;
	float d = length(lp);
	float a = ang(lp);
	float hb = h.thick * 0.5;
	float sd = abs(d - r) - hb;
	vec4 acc = vec4(0.0);
	if (sd >= PX) {
		return acc;
	}
	float v = d - r;
	if (h.tm < h.tele) {
		float u = h.tm / h.tele;
		if (sd < 0.0) {
			warn_fill(acc, h.cell, u, false);
			// as duas faixas da raia tracejadas e setas (>) que correm em volta, mais rápidas no fim
			if (abs(abs(v) - hb * 0.45) < 1.0 && fract((a * d - h.tm * 80.0) / 18.0) < 0.55) {
				acc = vec4(F_ORG, 1.0);
			}
			float cx = fract((a * r - h.tm * (90.0 + 200.0 * u)) / 44.0) * 44.0;
			if (abs(v) < hb * 0.35 && abs(cx - 22.0 + abs(v) * 0.8) < 2.0) {
				acc = vec4(u > 0.75 && fract(h.tm * 8.0) < 0.5 ? F_PALE : F_YEL, 1.0);
			}
		}
		warn_edge(acc, sd, a * r, u, h.tm, false);
		return acc;
	}
	if (sd >= 0.0) {
		return rim_dash(sd, h.cell) ? vec4(K_OUT, 1.0) : acc;
	}
	float st = h.tm - h.tele;
	if (st < 0.06) {
		return grain(h.rel, vec2(0.0), 0.9, 1.0, true, 0.0) > 0.0 ? vec4(sd > -PX ? F_ORG : F_PALE, 1.0) : acc;
	}
	// muro de fogo na raia: chamas que sobem no y do mundo, mais quentes no meio da faixa
	float core = 1.0 - abs(v) / hb;
	acc = flame_px(flame_t(h.cw, core, st, 3.0), h.cw, vec2(0.0, -st * 110.0), h.tm, 3.0);
	if (ember_px(h.cw, st, 5.0, 0.25) && core > 0.2) {
		acc = vec4(F_PALE, 1.0);
	}
	if (sd > -PX && fract((h.cell.x + h.cell.y) / 8.0) < 0.5) {
		acc = vec4(K_DEEP, 1.0);
	}
	return acc;
}

// --- Pluma Ígnea: pena em chamas que voa em curva ---

vec4 feather_body(vec2 p, float r) {
	// pena: folha alongada (ponta para frente), raque clara no meio, barbas inclinadas em laranja e vermelho
	float L = r * 1.25;
	float W = r * 0.62;
	float x = p.x / L;
	if (abs(x) > 1.0) {
		return vec4(0.0);
	}
	float half_w = W * sqrt(max(1.0 - x * x, 0.0)) * (x > 0.0 ? 1.0 - x * 0.35 : 1.0);
	float dy = abs(p.y) - half_w;
	if (dy >= PX) {
		return vec4(0.0);
	}
	if (dy >= 0.0) {
		return vec4(K_OUT, 1.0);
	}
	if (abs(p.y) < 1.0) {
		return vec4(F_PALE, 1.0);
	}
	float barb = fract((p.x + abs(p.y) * 1.3) / 4.0);
	vec3 c = barb < 0.5 ? F_ORG : F_RED;
	if (abs(p.y) < half_w * 0.4) {
		c = barb < 0.5 ? F_YEL : F_ORG;
	}
	if (dy > -PX) {
		c = K_DEEP;
	}
	return vec4(c, 1.0);
}

vec4 sk_feather(Hz h) {
	vec2 lp = h.lp;
	float r = h.rad;
	vec4 acc = vec4(0.0);
	if (h.tm < h.tele) {
		float u = h.tm / h.tele;
		// a pena se acende no Moltres: aparece, pulsa, e o rumo pontilhado avança
		float sd = length(lp) - r;
		if (sd < PX) {
			if (sd < 0.0) {
				warn_fill(acc, h.cell, u, false);
			}
			warn_edge(acc, sd, ang(lp) * r, u, h.tm, false);
		}
		vec4 b = feather_body(lp, r * (0.6 + 0.4 * u));
		if (b.a > 0.0) {
			acc = b;
		}
		if (lp.x > r + 6.0 && lp.x < r + 6.0 + 46.0 * u && abs(lp.y) < 1.0 && fract((lp.x - h.tm * 90.0) / 10.0) < 0.5) {
			acc = vec4(u > 0.7 && fract(h.tm * 9.0) < 0.5 ? F_PALE : F_ORG, 1.0);
		}
		return acc;
	}
	float st = h.tm - h.tele;
	// rastro de chamas atrás da pena (o caminho vira poças: SK_EMBER_TRAIL)
	if (lp.x < -r * 0.6) {
		float back = (-lp.x - r * 0.6) / 34.0;
		float wv = r * 0.7 * (1.0 - back);
		if (back < 1.0 && abs(lp.y) < wv) {
			float n = vnoise(vec2(lp.x * 0.12 + st * 12.0, lp.y * 0.25 + h.seed));
			float t = (1.0 - back) * 0.9 - abs(lp.y) / max(wv, 1.0) * 0.5 + (n - 0.5) * 0.6;
			if (t > 0.12) {
				acc = flame_px(t, lp, vec2(-st * 200.0, 0.0), h.tm, 4.0);
			}
		}
	}
	// a pena balança de leve
	float sw = sin(st * 14.0) * 0.18;
	vec2 p = vec2(lp.x, lp.y - lp.x * sw);
	vec4 b = feather_body(p, r);
	if (b.a > 0.0) {
		acc = b;
	}
	// chamas lambendo a borda
	float e = length(lp) - r;
	if (b.a == 0.0 && e > -2.0 && e < 6.0 && vnoise(vec2(ang(lp) * 3.0, st * 9.0)) > 0.55 + e * 0.05) {
		acc = vec4(e < 2.0 ? F_YEL : F_ORG, 1.0);
	}
	return acc;
}

// --- Rastro da pluma: poça pequena em chamas ---

vec4 sk_ember_trail(Hz h) {
	vec2 lp = h.lp;
	float R = h.rad;
	float d = length(lp);
	float sd = d - R;
	if (sd >= PX) {
		return vec4(0.0);
	}
	float st = max(h.tm - h.tele, 0.0);
	float left = h.act - st;
	// some em pontilhado no último 0,4 s (fere até o fim: a borda fica)
	float fade = clamp(left / 0.4, 0.0, 1.0);
	// borda em brasa tracejada (não um contorno fechado: as poças do rastro se emendam num caminho de fogo)
	float m = ang(lp) * R + h.seed * 7.0;
	if (rim_out(sd)) {
		return fract(m / 10.0) < 0.55 ? vec4(K_DEEP, 1.0) : vec4(0.0);
	}
	vec4 acc = vec4(0.0);
	// chão chamuscado (pontilhado ralo) e foguinhos baixos
	if (bayer4(h.cell) < 0.3) {
		acc = vec4(F_SMOKE, 0.7);
	}
	float core = 1.0 - d / R;
	float t = flame_t(h.cw, core * 0.7, st, h.seed) * min(st / 0.12, 1.0);
	if (bayer4(h.cell) < fade) {
		vec4 f = flame_px(t, h.cw, vec2(0.0, -st * 80.0), h.tm, h.seed);
		if (f.a > 0.0) {
			acc = f;
		}
	}
	if (sd > -PX && fract(m / 10.0) < 0.55) {
		acc = vec4(left < 0.4 && fract(h.tm * 8.0) < 0.5 ? F_ORG : F_RED, 1.0);
	}
	return acc;
}

// --- Incêndio: o setor do jogador e depois o centro viram mar de chamas ---

vec4 sk_blaze(Hz h) {
	vec2 lp = h.lp;
	float sd;
	float m;
	float r = length(lp);
	if (h.kind == 2) {
		sd = sd_cone(lp, h.rad, h.reach);
		m = abs(ang(lp)) < h.rad - 0.03 ? ang(lp) * h.reach : r;
	} else {
		sd = r - h.rad;
		m = ang(lp) * h.rad;
	}
	vec4 acc = vec4(0.0);
	if (sd >= PX) {
		return acc;
	}
	if (h.tm < h.tele) {
		float u = h.tm / h.tele;
		if (sd < 0.0) {
			warn_fill(acc, h.cell, u, false);
			// chão esquentando: brasas que adensam e uma frente de calor que corre do centro para a borda
			float reach = h.kind == 2 ? h.reach : h.rad;
			float front = reach * min(u * 1.2, 1.0);
			if (r < front && ember_px(h.cw, h.tm * 1.5, 1.0, 0.2 + 0.3 * u)) {
				acc = vec4(F_ORG, 1.0);
			}
			if (abs(r - front) < PX && front < reach - PX) {
				acc = vec4(F_YEL, 1.0);
			}
		}
		warn_edge(acc, sd, m, u, h.tm, false);
		return acc;
	}
	if (sd >= 0.0) {
		return rim_dash(sd, h.cell) ? vec4(K_OUT, 1.0) : acc;
	}
	float st = h.tm - h.tele;
	if (st < 0.06) {
		return grain(h.rel, vec2(0.0), 0.9, 1.0, true, 0.0) > 0.0 ? vec4(sd > -PX ? F_ORG : F_PALE, 1.0) : acc;
	}
	float core = clamp(-sd / 36.0, 0.0, 1.0);
	acc = flame_px(flame_t(h.cw, 0.35 + 0.6 * core, st, 7.0), h.cw, vec2(0.0, -st * 110.0), h.tm, 7.0);
	if (ember_px(h.cw, st, 2.0, 0.18)) {
		acc = vec4(F_PALE, 1.0);
	}
	if (sd > -PX && fract((h.cell.x + h.cell.y) / 8.0) < 0.5) {
		acc = vec4(K_DEEP, 1.0);
	}
	return acc;
}

// --- Chuva de Brasas: a brasa cai do céu no círculo ---

vec4 sk_ember(Hz h) {
	vec2 lp = h.lp;
	float R = h.rad;
	float d = length(lp);
	float sd = d - R;
	vec4 acc = vec4(0.0);
	if (h.tm < h.tele) {
		float u = h.tm / h.tele;
		if (sd < PX) {
			if (sd < 0.0) {
				// sombra que cresce e escurece conforme a brasa desce
				warn_fill(acc, h.cell, u, false);
				if (d < R * (0.3 + 0.6 * u) && bayer4(h.cell) < 0.35 + 0.4 * u) {
					over(acc, K_OUT, 0.7);
				}
			}
			warn_edge(acc, sd, ang(lp) * R, u, h.tm, false);
		}
		// a brasa: bola de fogo caindo em curva rápida, com a cauda para cima
		float fall = (1.0 - u) * (1.0 - u);
		vec2 c = vec2(0.0, -fall * 200.0 - 4.0);
		vec2 e = lp - c;
		float br = 5.0;
		if (e.y < 0.0 && abs(e.x) < br * (1.0 + e.y / 40.0) && e.y > -40.0) {
			float t = 0.85 + e.y / 40.0 - abs(e.x) / br * 0.5 + (vnoise(vec2(e.x * 0.3, e.y * 0.2 + h.tm * 10.0)) - 0.5) * 0.4;
			if (t > 0.15) {
				acc = heat(t, h.cell);
			}
		}
		float eb = length(e);
		if (eb < br) {
			acc = vec4(eb < br - 2.5 ? F_PALE : F_YEL, 1.0);
		} else if (eb < br + PX && e.y > 0.0) {
			acc = vec4(K_OUT, 1.0);
		}
		return acc;
	}
	if (sd >= 0.0) {
		return rim_dash(sd, h.cell) ? vec4(K_OUT, 1.0) : acc;
	}
	if (sd >= 0.0) {
		return acc;
	}
	float st = h.tm - h.tele;
	if (st < 0.05) {
		return grain(h.rel, vec2(0.0), 0.9, 1.0, true, 0.0) > 0.0 ? vec4(F_PALE, 1.0) : acc;
	}
	// impacto: estouro de chamas com um anel de choque que abre até a borda
	float core = 1.0 - d / R;
	acc = flame_px(flame_t(h.cw, 0.3 + core, st, h.seed) + 0.1, h.cw, vec2(0.0, -st * 150.0), h.tm, h.seed);
	float sw = 6.0 + st * 160.0;
	if (abs(d - sw) < 1.5 && sw < R - 2.0) {
		acc = vec4(F_PALE, 1.0);
	}
	if (sd > -PX && fract((h.cell.x + h.cell.y) / 8.0) < 0.5) {
		acc = vec4(K_DEEP, 1.0);
	}
	return acc;
}

// --- Poça de brasa: magma que fica 2 s onde a brasa caiu ---

vec4 sk_puddle(Hz h) {
	vec2 lp = h.lp;
	float R = h.rad;
	float d = length(lp);
	float wob = (vnoise(vec2(ang(lp) * 2.0 + h.seed, 1.0)) - 0.5) * 4.0;
	float sd = d - R;
	if (sd >= PX) {
		return vec4(0.0);
	}
	float st = max(h.tm - h.tele, 0.0);
	float left = h.act - st;
	if (sd >= 0.0) {
		return rim_dash(sd, h.cell) ? vec4(K_OUT, 1.0) : vec4(0.0);
	}
	// magma com crosta: costuras acesas, placas escuras que esfriam aos poucos; bolhas que estouram
	float cool = clamp(st / h.act, 0.0, 1.0);
	float crust = cracks(h.rel, 11.0, h.seed);
	float t = crust < 1.1 ? 0.66 - cool * 0.2 : 0.16 + (vnoise(h.rel * 0.2 + st) - 0.5) * 0.14;
	if (d > R + wob - 4.0) {
		t = max(t, 0.42); // a beira ainda derretida
	}
	// costuras acesas (fios finos); nas placas só bolhas e brasas soltas
	vec4 acc = crust < 1.1 ? heat(t, h.cell) : flame_px(t + 0.1, h.rel, vec2(0.0), h.tm, h.seed);
	vec2 g = floor(h.rel / 9.0);
	float hb = h21(g + h.seed);
	float ph = fract(st * 1.3 + hb);
	vec2 bc = (g + 0.5) * 9.0;
	if (hb > 0.75 && length(h.rel - bc) < 1.0 + ph * 3.0 && ph < 0.7) {
		acc = vec4(ph < 0.5 ? F_YEL : F_PALE, 1.0);
	}
	if (sd > -PX && fract((h.cell.x + h.cell.y) / 8.0) < 0.5) {
		acc = vec4(left < 0.4 && fract(h.tm * 8.0) < 0.5 ? F_ORG : K_DEEP, 1.0);
	}
	return acc;
}

void fragment() {
	Hz h = hz_load(v_world, v_slot);
	vec4 col;
	if (h.skin == 13) {
		col = sk_flare(h);
	} else if (h.skin == 14) {
		col = sk_fire_twister(h);
	} else if (h.skin == 15) {
		col = sk_fissure(h);
	} else if (h.skin == 16) {
		col = sk_track(h);
	} else if (h.skin == 17) {
		col = sk_feather(h);
	} else if (h.skin == 18) {
		col = sk_ember_trail(h);
	} else if (h.skin == 19) {
		col = sk_blaze(h);
	} else if (h.skin == 20) {
		col = sk_ember(h);
	} else if (h.skin == 21) {
		col = sk_puddle(h);
	} else {
		col = sk_basic(h);
	}
	if (col.a <= 0.001) {
		discard;
	}
	COLOR = hz_league(h, col);
}
