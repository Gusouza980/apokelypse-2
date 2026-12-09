shader_type canvas_item;

// Chão da arena de Fogo (Ginásio de Cinnabar, plano docs/plans/2026-12-09-kanto.md, fatia K5f; scripts/gym_arena.gd e
// scripts/arena_fire.gd). Um quad no mundo, por cima do terreno e do mato e por baixo de tudo que anda. Pixel art na grade
// de arte (SC_PX = 2), paletas dos dados (data/gyms.json, `floor` da arena de Fogo). A cratera de Cinnabar sobre as ruínas
// da mansão:
// - dentro do disco: topos de colunas de basalto (células hexagonais com a fresta escura e o bisel claro), cinza assentada
//   em manchas, e o piso xadrez queimado da mansão que sobrou perto das ruínas, rachado, com o basalto furando;
// - o rio de magma (tile '~'): magma que corre para leste com placas de crosta à deriva, borda de crosta e o brilho que
//   esquenta as frestas do basalto em volta;
// - a lava que sobe e recua (altura < level, gym_lava_common.gdshaderinc): magma com pele de crosta rachada, bolhas que
//   estouram e a frente acesa; o aviso (onde a lava vai chegar: altura < target) racha e acende as frestas e os topos,
//   pulsando mais forte até subir; ao recuar fica uma crosta preta e vítrea com veios vermelhos que esfriam (recede_k);
// - as crostas esfriadas pelos gêiseres (cools): obsidiana escura com veios que se apagam e brilhos de vapor;
// - ilhas de basalto alto (tile 'b'): colunas claras com a face de pedra no lado de baixo; pontes de obsidiana (tile '='):
//   lajes pretas polidas com o brilho que corre e o fio de magma por baixo;
// - os gêiseres: crosta de enxofre e ferrugem em volta da boca e o anel tracejado do aviso (gys.z);
// - o anel: a parede da cratera (rocha em camadas, fendas acesas e cascatas de lava que escorrem para fora); na fúria as
//   fendas pulsam;
// - fora: o abismo com o mar de lava lá embaixo e fumaça.
// GL Compatibility: só aritmética, hash e texelFetch da textura de alturas (sem leitura da tela).

#include "res://shaders/scenery_common.gdshaderinc"
#include "res://shaders/gym_lava_common.gdshaderinc"

uniform vec3 stone[5];
uniform vec3 joint = vec3(0.04, 0.03, 0.035);
uniform vec3 line_col = vec3(1.0, 0.48, 0.16);
uniform vec3 ash = vec3(0.44, 0.4, 0.38);
uniform vec3 lava[5];
uniform vec3 crust = vec3(0.1, 0.06, 0.05);
uniform vec3 obsidian[3];
uniform vec3 marble[2];
uniform vec3 rim[4];
uniform vec3 hall = vec3(0.09, 0.02, 0.015);
uniform vec3 steam = vec3(0.93, 0.9, 0.88);
uniform vec3 warn = vec3(1.0, 0.7, 0.28);
// Ciclo (arena_fire.gd): alvo da onda (0 = nenhuma), aviso 0..1, o pico da última onda e a crosta do recuo 0..1.
uniform float target = 0.0;
uniform float warn_k = 0.0;
uniform float peak = 0.0;
uniform float recede_k = 0.0;
uniform float gy_r = 50.0;

const float RING = 28.0;

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

// Colunas de basalto vistas de cima: o centro mais perto numa grade de linhas desencontradas (hexágonos de ~14 × 12 px de
// arte). Devolve o id da célula; `seam` = diferença entre o 2º e o 1º centro (fresta onde é pequena) e `dir` = do centro
// até o ponto.
ivec2 hexcell(vec2 q, out float seam, out vec2 dir) {
	const float W = 14.0;
	const float H = 11.0;
	float r0 = floor(q.y / H);
	float best = 1.0e9;
	float second = 1.0e9;
	ivec2 id = ivec2(0);
	vec2 bdir = vec2(0.0);
	for (int k = -1; k <= 1; k++) {
		float r = r0 + float(k);
		float off = mod(r, 2.0) * W * 0.5;
		float cx = floor((q.x - off) / W);
		for (int j = 0; j <= 1; j++) {
			float c = cx + float(j);
			// Tremor do centro por célula: colunas não são perfeitas.
			vec2 cc = vec2(c * W + off + W * 0.5, r * H + H * 0.5);
			cc += (vec2(sc_hash(ivec2(int(c), int(r)), 1901), sc_hash(ivec2(int(c), int(r)), 1902)) - 0.5) * 3.0;
			vec2 dv = q - cc;
			float dd = length(dv * vec2(1.0, 1.12));
			if (dd < best) {
				second = best;
				best = dd;
				id = ivec2(int(c), int(r));
				bdir = dv;
			} else if (dd < second) {
				second = dd;
			}
		}
	}
	seam = second - best;
	dir = bdir;
	return id;
}

// Topo de basalto: tom por coluna, bisel claro em cima à esquerda, fresta escura; algumas colunas rachadas ou mais baixas.
vec3 basalt(vec2 q, float b, float lift, out float seam, out ivec2 cell) {
	vec2 dir;
	cell = hexcell(q, seam, dir);
	float hsh = sc_hash(cell, 1903);
	float tone = 1.0 + hsh * 2.2 + lift + (b - 0.5) * 0.35;
	vec3 col = stone[clamp(int(floor(tone)), 0, 4)];
	if (seam < 1.3) {
		return joint;
	}
	if (seam < 2.4) {
		// Bisel: a borda de cima/esquerda pega luz, a de baixo/direita afunda.
		float lit = dot(normalize(dir + vec2(0.001)), vec2(-0.55, -0.83));
		col = lit > 0.2 ? mix(col, stone[min(4, int(floor(tone)) + 1)], 0.6) : col * 0.72;
	}
	// Racha numa coluna de cada tantas.
	if (hsh > 0.86) {
		float cr = abs(dot(dir, vec2(0.6, -0.8)) + (sc_noise(q * 0.5, 1904) - 0.5) * 2.0);
		if (cr < 0.6) {
			col = joint * 1.4;
		}
	}
	// Bolhas de gás no basalto (vesículas).
	if (sc_hash(ivec2(q), 1905) < 0.025) {
		col *= 0.75;
	}
	return col;
}

// Magma: corre no sentido `flow` em veios esticados, com placas de crosta à deriva (a borda da placa acesa) e os veios
// brancos quentes; `skin` (0..1) engrossa a crosta (a lava que subiu esfria mais que o rio).
vec3 magma(vec2 q, vec2 flow, float t, float skin, float hot) {
	vec2 dirv = normalize(flow + vec2(0.0001));
	vec2 side = vec2(-dirv.y, dirv.x);
	vec2 s = q - flow * t;
	// Coordenadas esticadas ao longo da corrente: os tons viram faixas que escorrem.
	vec2 st = vec2(dot(s, dirv) / 16.0, dot(s, side) / 5.0);
	float n = sc_fbm(st, 1911) * 0.75 + sc_fbm(q / 7.0 + vec2(t * 0.25, -t * 0.18), 1912) * 0.25;
	float tone = 1.0 + n * 2.9 + hot;
	vec3 col = lava[clamp(int(floor(tone)), 1, 4)];
	// Placas de crosta: manchas grandes que deslizam; a borda racha e acende.
	float pl = sc_fbm(s / 13.0 + vec2(3.0, 9.0), 1913) + (sc_noise(s / 4.0, 1914) - 0.5) * 0.08;
	float lim = 0.66 - skin * 0.12;
	if (pl > lim + 0.035) {
		col = sc_noise(s / 3.0, 1916) > 0.62 ? lava[0] : crust;
	} else if (pl > lim) {
		col = mix(lava[3], lava[4], step(lim + 0.018, pl));
	}
	// Veios brancos quentes que correm.
	float v = abs(sc_fbm(st * vec2(1.0, 0.6) + vec2(0.0, t * 0.05), 1915) - 0.5);
	if (v < 0.012 && pl <= lim) {
		col = lava[4];
	}
	return col;
}

// Bolha que estoura na lava (uma por célula de 9 px de arte, em fase própria).
vec3 bubbles(vec3 col, vec2 q, float t) {
	ivec2 bc = ivec2(floor(q / 9.0));
	if (sc_hash(bc, 1921) > 0.4) {
		return col;
	}
	float ph = fract(t * (0.35 + sc_hash(bc, 1922) * 0.5) + sc_hash(bc, 1923));
	vec2 bp = vec2(bc) * 9.0 + vec2(2.0 + sc_hash(bc, 1924) * 5.0, 2.0 + sc_hash(bc, 1925) * 5.0);
	float bd = length(q - bp);
	float br = ph * 3.2;
	if (ph < 0.8 && bd < br) {
		return bd > br - 0.9 ? lava[4] : lava[2];
	}
	if (ph >= 0.8 && abs(bd - br * 1.3) < 0.6) {
		return lava[3];
	}
	return col;
}

// Distância (px de arte) até a beira do tile do lado em que o vizinho é (`want` true) ou não é (false) rio, dentro do tile
// (0..16). Pontes contam como margem reta: não entram no tremor da beira.
float edge_to(ivec2 tl, vec2 lq, bool want) {
	const float A = 16.0;
	float d = 99.0;
	int kn = lv_kind(tl + ivec2(0, -1));
	int ks = lv_kind(tl + ivec2(0, 1));
	int kw = lv_kind(tl + ivec2(-1, 0));
	int ke = lv_kind(tl + ivec2(1, 0));
	if ((kn == LK_RIVER) == want && kn != LK_BRIDGE) { d = min(d, lq.y); }
	if ((ks == LK_RIVER) == want && ks != LK_BRIDGE) { d = min(d, A - lq.y); }
	if ((kw == LK_RIVER) == want && kw != LK_BRIDGE) { d = min(d, lq.x); }
	if ((ke == LK_RIVER) == want && ke != LK_BRIDGE) { d = min(d, A - lq.x); }
	return d;
}

// Campo da ilha (0..1): mistura bilinear de "o tile é ilha" nos 4 tiles em volta; a borda da ilha é a curva 0,5 (cantos
// redondos, como um platô de basalto).
float isle_field(vec2 p) {
	vec2 u = (p - grid_origin) / LV_TILE - 0.5;
	vec2 i = floor(u);
	vec2 f = u - i;
	ivec2 q = ivec2(i);
	float a = lv_kind(q) == LK_ISLE ? 1.0 : 0.0;
	float b = lv_kind(q + ivec2(1, 0)) == LK_ISLE ? 1.0 : 0.0;
	float c = lv_kind(q + ivec2(0, 1)) == LK_ISLE ? 1.0 : 0.0;
	float d = lv_kind(q + ivec2(1, 1)) == LK_ISLE ? 1.0 : 0.0;
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

// Parede da cratera no anel: camadas de rocha, fendas acesas e cascatas de lava que escorrem para fora.
vec3 crater(ivec2 ap, vec2 rel, float u, float t) {
	float ang = atan(rel.y, rel.x);
	float circ = (ang + 3.14159) * radius / SC_PX;
	float rr = (length(rel) - (radius - RING)) / SC_PX;
	float b = sc_bayer(ap);
	// Lábio de basalto quebrado por dentro.
	float lip = 2.0 + 1.6 * sc_noise(vec2(circ / 3.0, 0.0), 1931);
	if (rr < lip) {
		return rr < 1.0 ? stone[4] : stone[3];
	}
	float strata = sin(rr * 0.9 + sc_noise(vec2(circ / 9.0, rr / 4.0), 1932) * 3.0);
	float tone = 1.0 + strata * 0.8 + (b - 0.5) * 0.5 - rr * 0.025;
	vec3 c = rim[clamp(int(floor(tone)), 0, 2)];
	// Cascata de lava: faixas finas que escorrem para fora em pontos fixos do anel.
	float slot = circ / 36.0;
	float si = floor(slot);
	float fs = (slot - si) * 36.0;
	if (sc_hash(ivec2(int(si), 0), 1933) < 0.45) {
		float w = 2.2 + sc_hash(ivec2(int(si), 1), 1934) * 2.0;
		float x0 = 10.0 + sc_hash(ivec2(int(si), 2), 1935) * 16.0;
		float wob = sin(rr * 0.5 + si) * 1.2;
		if (abs(fs - x0 - wob) < w) {
			float fl = fract(rr / 7.0 - t * (0.9 + rage * 0.8) + si * 0.37);
			c = mix(lava[2], lava[4], step(0.75, fl));
			if (abs(fs - x0 - wob) > w - 0.9) {
				c = lava[1];
			}
		}
	}
	// Fendas acesas na rocha.
	float fis = abs(sc_fbm(vec2(circ / 14.0, rr / 6.0), 1936) - 0.5);
	if (fis < 0.02 + rage * 0.01) {
		float pul = 0.7 + 0.3 * sin(t * (1.5 + rage * 4.0) + circ * 0.05);
		c = mix(c, rim[3], pul);
	}
	if (rr > 18.0) {
		c *= mix(1.0, 0.5, smoothstep(18.0, 26.0, rr));
	}
	return c * mix(1.08, 0.9, u);
}

void fragment() {
	ivec2 ap = ivec2(floor(wpos / SC_PX));
	vec2 p = (vec2(ap) + 0.5) * SC_PX;
	vec2 rel = p - center;
	float d = length(rel);
	float open = radius - RING;
	float b = sc_bayer(ap);
	float t = TIME;
	vec2 q = vec2(ap);
	vec3 col;
	if (d < open) {
		ivec2 tl = lv_tile(p);
		int kind = lv_kind(tl);
		float h = lv_height(p);
		vec2 lq = (p - grid_origin - vec2(tl) * LV_TILE) / SC_PX; // px de arte dentro do tile (0..16)
		float cedge;
		float ck = lv_cool(p, cedge);
		bool cooled = ck > 0.0;
		float seam = 9.0;
		ivec2 cell = ivec2(0);
		// Beira do rio que treme: o rio entra um pouco no chão vizinho e o chão entra um pouco no rio.
		float wob = (sc_noise(q / 5.0, 1940) - 0.5) * 5.0 + (sc_noise(q / 2.0, 1939) - 0.5) * 1.5;
		bool river = false;
		float bk = 99.0;
		if (kind == LK_RIVER) {
			bk = edge_to(tl, lq, false);
			river = bk >= -wob;
			bk += wob;
		} else if (kind == LK_FLOOR) {
			float rk = edge_to(tl, lq, true);
			river = rk < wob;
			bk = wob - rk;
		}
		float isle = kind == LK_RIVER ? 0.0 : isle_field(p);
		bool on_isle = isle > 0.5 + (wob * 0.03);
		// Face da ilha: logo abaixo da borda de baixo (o platô é alto e projeta a face de pedra no chão).
		float isle_up = kind == LK_RIVER ? 0.0 : isle_field(p - vec2(0.0, 14.0));
		bool isle_face = !on_isle && isle_up > 0.5;
		bool molten = level > 0.0 && h < level && !river && !on_isle && kind != LK_BRIDGE && !isle_face;
		if (river) {
			// Rio de magma: corre para leste, crosta escura na margem (só sem lava em volta), mais quente no meio.
			col = magma(q, vec2(5.5, 0.8 * sin(q.x * 0.05)), t, 0.0, 0.45 + rage * 0.25);
			col = bubbles(col, q, t);
			if (level <= 0.0 || h >= level - 0.3) {
				if (bk < 1.0) {
					col = crust;
				} else if (bk < 2.2) {
					col = lava[1];
				}
			}
		} else if (kind == LK_BRIDGE) {
			// Ponte de obsidiana: lajes atravessadas (6 px) de pedra vítrea escura, com o brilho que corre e, entre elas,
			// a fresta com a luz do magma lá embaixo; meio-fio claro dos lados.
			bool riv_w = lv_kind(tl + ivec2(-1, 0)) != LK_BRIDGE;
			bool riv_e = lv_kind(tl + ivec2(1, 0)) != LK_BRIDGE;
			float row = floor(q.y / 9.0);
			float ly = q.y - row * 9.0;
			float tn = sc_hash(ivec2(int(row), tl.x), 1941);
			col = mix(obsidian[0], obsidian[1], 0.35 + tn * 0.5);
			float sheen = sin((q.x * 0.7 + q.y) * 0.16 - t * 0.9 + tn * 5.0);
			if (sheen > 0.96 && ly > 1.0) {
				col = mix(col, obsidian[2], 0.7);
			} else if (sheen > 0.85 && ly > 1.0) {
				col = mix(col, obsidian[2], 0.25);
			}
			if (ly < 1.0) {
				col = mix(lava[0], lava[1], 0.5 + 0.5 * sin(t * 2.0 + q.x * 0.3)); // a fresta com o magma por baixo
			} else if (ly < 2.0) {
				col = mix(col, obsidian[2], 0.2);
			}
			if ((riv_w && lq.x < 2.0) || (riv_e && lq.x > 14.0)) {
				col = mix(stone[3], obsidian[1], 0.4); // meio-fio
			} else if ((riv_w && lq.x < 3.0) || (riv_e && lq.x > 13.0)) {
				col = joint;
			}
		} else if (isle_face) {
			// Face de pedra da ilha: colunas verticais, escurece para baixo, pé escuro.
			float down = clamp(isle_field(p - vec2(0.0, 7.0)) * 1.6 - 0.3, 0.0, 1.0);
			col = mix(stone[0], stone[2], down);
			if (fract(q.x / 3.0) < 0.34) {
				col *= 0.75;
			}
			if (down < 0.15) {
				col = joint;
			}
		} else {
			float lift = on_isle ? 2.1 : 0.0;
			col = basalt(q, b, lift, seam, cell);
			if (on_isle) {
				// Borda clara em cima do platô.
				if (isle < 0.6 + wob * 0.03) {
					col = stone[4] * 1.18;
				} else if (seam > 1.3) {
					col = mix(col, ash, 0.12);
				}
			} else {
				// Piso xadrez da mansão perto das ruínas (norte e sul): quadrados de 8 px inteiros, queimados ou que caíram.
				float man = sc_fbm(p / 120.0, 1951) + smoothstep(230.0, 340.0, abs(rel.y)) * 0.7 - 0.62;
				if (man > 0.3) {
					ivec2 ch = ivec2(floor(q / 8.0));
					vec2 lp = q - vec2(ch) * 8.0;
					float st = sc_hash(ch, 1952);
					if (st < 0.45 + (man - 0.3) * 0.8) {
						vec3 mc = ((ch.x + ch.y) & 1) == 0 ? marble[1] : marble[0];
						if (st < 0.22) {
							mc = mix(mc, crust, 0.65); // queimado
						}
						if (lp.x < 1.0 || lp.y < 1.0) {
							mc = mix(mc, joint, 0.6);
						}
						col = mix(mc, col, 0.15);
					}
				}
				// Cinza assentada.
				float ah = sc_fbm(p / 70.0 + vec2(17.0, 3.0), 1954) + (b - 0.5) * 0.12;
				if (ah > 0.66) {
					col = mix(col, ash, ah > 0.72 ? 0.6 : 0.35);
				}
			}
			// Calor parado: as frestas bem coladas no rio soltam brilho.
			if (seam < 1.3 && h < 0.6 && !molten && !on_isle) {
				col = mix(col, line_col, (1.0 - clamp(h / 0.6, 0.0, 1.0)) * (0.45 + 0.25 * sin(t * 2.2 + float(cell.x + cell.y))));
			}
			// Gêiser: crosta de enxofre e ferrugem em volta da boca; o anel tracejado do aviso.
			for (int i = 0; i < 4; i++) {
				if (i >= gy_n) {
					break;
				}
				vec4 g = gys[i];
				vec2 gq = p - g.xy;
				gq.y /= 0.7;
				float gd = length(gq);
				if (gd < 34.0 && !molten) {
					float m = sc_fbm(q / 3.0, 1961 + i);
					if (m > 0.5 + gd / 70.0) {
						col = m > 0.66 ? vec3(0.9, 0.78, 0.3) : vec3(0.55, 0.3, 0.16);
					}
				}
			}
		}
		if (!river && kind != LK_BRIDGE && !on_isle && !isle_face) {
			// Aviso: onde a lava vai chegar, as frestas acendem pulsando cada vez mais rápido e a linha tracejada marca até
			// onde ela vai (a curva da altura = alvo).
			if (target > 0.0 && h < target && !molten) {
				float k = max(warn_k, level > 0.0 ? 1.0 : 0.0);
				float pul = 0.5 + 0.5 * sin(t * (5.0 + 9.0 * k));
				if (seam < 1.3) {
					col = mix(col, lava[2], (0.3 + 0.6 * k) * (0.55 + 0.45 * pul));
				}
				col = mix(col, col * vec3(1.3, 0.82, 0.68) + lava[1] * 0.12, 0.6 * k);
				// Fendas grandes e poucas que se abrem com o aviso.
				float crack = abs(sc_fbm(q / 16.0, 1971) - 0.5);
				if (crack < 0.012 * k) {
					col = mix(lava[2], lava[4], pul);
				}
			}
			if (target > 0.0 && abs(h - target) < 0.05 && level < target) {
				float dash = fract((q.x + q.y) / 10.0 - t * 1.5);
				if (dash < 0.55) {
					col = mix(warn, vec3(1.0), 0.35 * step(0.5, fract(t * 3.0)));
				}
			}
			// Crosta que a lava deixa ao recuar: preta e vítrea, com veios vermelhos que esfriam.
			if (!molten && recede_k > 0.0 && peak > 0.0 && h < peak && (target <= 0.0 || h >= level)) {
				float vein = abs(sc_fbm(q / 7.0, 1972) - 0.5);
				vec3 cc = mix(crust, obsidian[1], step(0.7, sc_hash(ap >> 1, 1973)) * 0.5);
				if (vein < 0.035 * recede_k) {
					cc = mix(lava[1], lava[3], recede_k);
				}
				col = mix(col, cc, 0.5 + 0.45 * recede_k);
			}
			if (molten) {
				if (cooled) {
					// Crosta esfriada pelo gêiser: obsidiana com veios que se apagam e brilhos de vapor.
					float vein = abs(sc_fbm(q / 6.0, 1974) - 0.5);
					col = mix(crust, obsidian[1], 0.35 + 0.3 * step(0.6, sc_hash(ap >> 1, 1975)));
					if (vein < 0.045 * (1.0 - ck * 0.6)) {
						col = mix(lava[1], lava[2], 1.0 - ck);
					}
					if (sc_hash(ap, 1976 + int(t * 6.0)) < 0.015 * ck) {
						col = steam;
					}
					if (cedge < 5.0) {
						col = mix(col, lava[3], 0.55);
					}
				} else {
					// Lava que subiu: corre devagar, mais crosta que o rio, bolhas e a frente acesa.
					float depth = level - h;
					col = magma(q, vec2(1.4, -0.9), t, clamp(1.0 - depth / 1.4, 0.0, 1.0) * 0.9, rage * 0.2 + clamp(depth - 0.8, 0.0, 1.0) * 0.4);
					col = bubbles(col, q, t);
					float front = level - h;
					if (front < 0.07) {
						col = lava[4];
					} else if (front < 0.16) {
						col = lava[3];
					}
				}
			} else if (level > 0.0 && h - level < 0.3) {
				// Logo além da frente: o chão chamusca e brilha.
				col = mix(col, lava[1], 0.5 * (1.0 - (h - level) / 0.3));
			}
		}
		// Gêiser: o anel tracejado do aviso por cima de tudo (até da lava).
		for (int i = 0; i < 4; i++) {
			if (i >= gy_n) {
				break;
			}
			vec4 g = gys[i];
			if (g.z <= 0.0) {
				continue;
			}
			vec2 gq = p - g.xy;
			gq.y /= 0.7;
			float gd = length(gq);
			float ga = atan(gq.y, gq.x);
			float rr = gy_r * (1.15 - 0.15 * g.z);
			float blink = step(0.5, fract(t * (3.0 + g.z * 9.0)));
			if (abs(gd - rr) < 1.8 && fract(ga * 10.0 / 6.28318 + t * 0.6) < 0.6) {
				col = mix(warn, vec3(1.0), 0.45 * blink);
			} else if (gd < rr) {
				col = mix(col, warn, 0.14 * g.z * (0.6 + 0.4 * blink));
			}
		}
		// Luz: a lava e o rio aquecem o que está perto; a borda escurece (a parede da cratera faz sombra).
		float glow = 1.0 - smoothstep(-0.2, 1.3, (level > 0.0 ? min(h, h - level + 0.4) : h));
		if (!river && !molten && kind != LK_BRIDGE) {
			col += lava[2] * 0.18 * glow;
		}
		float rimd = open - d;
		if (rimd < 18.0 * (0.6 + b * 0.4)) {
			col *= 0.72;
		} else if (rimd < 34.0 * (0.6 + b * 0.4)) {
			col *= 0.86;
		}
		col = mix(col, col * vec3(1.18, 0.88, 0.8), rage * 0.25);
	} else if (d < radius + 40.0) {
		float u = (d - open) / (radius + 40.0 - open);
		col = crater(ap, rel, u, t);
	} else {
		// Abismo: o mar de lava lá embaixo, com fumaça que passa.
		float f = sc_fbm(q / 13.0 + vec2(t * 0.03, -t * 0.012), 1981) + (b - 0.5) * 0.3;
		float sea = sc_fbm(q / 30.0 - vec2(t * 0.02, 0.0), 1982);
		col = hall * (0.8 + 0.5 * step(0.55, f));
		if (sea > 0.62) {
			col = mix(col, lava[1] * 0.55, 0.6);
			if (sea > 0.7) {
				col = mix(col, lava[2] * 0.6, 0.5 + 0.2 * sin(t + q.x * 0.02));
			}
		}
		float fade = smoothstep(radius + 40.0, radius + 560.0, d + (b - 0.5) * 40.0);
		col *= mix(1.0, 0.45, fade);
	}
	COLOR = vec4(col, 1.0);
}
