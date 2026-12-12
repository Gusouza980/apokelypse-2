shader_type canvas_item;
render_mode unshaded, blend_mix;

// Perigos do Mew em pixel art (plano docs/plans/2026-12-10-ataques-dos-lendarios.md, passo visual; skins 22..28 de
// LegendHazards e a skin interna 100 = cristal da Ruptura). Um quad por perigo (scripts/legend_hazard_art.gd); formato
// dos dados em legend_common.gdshaderinc. A forma desenhada é a mesma de LegendHazards._overlaps (sem o raio do
// jogador). Paleta psíquica curta: ameixa no contorno, violeta no aviso, magenta, rosa, lilás, rosa-claro e branco; a
// menta marca o que é seguro (abertura do anel, sombra dos cristais).

const vec3 K_OUT = vec3(0.17, 0.04, 0.21);   // contorno: ameixa
const vec3 K_DEEP = vec3(0.38, 0.10, 0.44);  // aviso: violeta
const vec3 P_MAG = vec3(0.80, 0.22, 0.64);   // magenta
const vec3 P_PINK = vec3(1.00, 0.52, 0.82);  // rosa
const vec3 P_LIL = vec3(0.76, 0.62, 1.00);   // lilás
const vec3 P_PALE = vec3(1.00, 0.86, 0.96);  // rosa-claro
const vec3 K_WHITE = vec3(1.00, 1.00, 1.00);
const vec3 P_SAFE = vec3(0.40, 1.00, 0.78);  // menta: seguro
const vec3 P_SAFE_D = vec3(0.06, 0.36, 0.30);
const vec3 W_HI = P_PINK;
const vec3 W_LO = P_MAG;

#include "res://shaders/legend_common.gdshaderinc"
#include "res://shaders/legend_psy_common.gdshaderinc"

// --- Leque Psíquico: 5 raios finos ---

vec4 sk_fan(Hz h) {
	vec2 lp = h.lp;
	float hw = h.rad * 0.5;
	float sd = sd_capsule(lp, h.len, h.rad);
	vec4 acc = vec4(0.0);
	if (h.tm < h.tele) {
		float u = h.tm / h.tele;
		// círculo rosa na boca do leque (o Mew concentra), tracejado girando
		float d = length(lp);
		if (abs(d - 15.0) < 1.0 && fract(ang(lp) / 6.2832 * 8.0 - h.tm * 1.5) < 0.6) {
			acc = vec4(u > 0.75 && fract(h.tm * 8.0) < 0.5 ? K_WHITE : P_PINK, 1.0);
		}
		if (sd >= PX) {
			return acc;
		}
		if (sd < 0.0) {
			warn_fill(acc, h.cell, u, false);
			// motas de luz correndo pelo eixo
			if (abs(lp.y) < 1.0 && fract((lp.x - h.tm * 220.0) / 34.0) < 0.12) {
				acc = vec4(P_LIL, 1.0);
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
		return grain(h.rel, vec2(0.0), 0.9, 1.0, true, 0.0) > 0.0 ? vec4(K_WHITE, 1.0) : acc;
	}
	// feixe: miolo branco, ondas de lilás correndo para fora
	float y = abs(lp.y) / hw;
	float rip = fract((lp.x - st * 700.0) / 24.0) < 0.2 ? 0.2 : 0.0;
	acc = psy_px(1.0 - 2.0 * y, rip, lp, vec2(st * 700.0, 0.0), h.tm, 1.0);
	if (abs(lp.y) < 1.0) {
		acc = vec4(K_WHITE, 1.0);
	}
	if (sd > -PX && fract((h.cell.x + h.cell.y) / 8.0) < 0.5) {
		acc = vec4(P_MAG, 1.0);
	}
	return acc;
}

// --- Esferas Gêmeas: esfera psíquica rápida ---

vec4 sk_twin(Hz h) {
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
		// três motas que orbitam e se juntam no centro
		for (int k = 0; k < 3; k++) {
			float a = float(k) * 2.0944 + h.tm * 7.0;
			vec2 c = vec2(cos(a), sin(a)) * (r + 7.0) * (1.0 - u * 0.85);
			vec2 q = abs(lp - c);
			if (q.x < 2.0 && q.y < 2.0) {
				acc = vec4(q.x < 1.0 && q.y < 1.0 ? K_WHITE : P_PINK, 1.0);
			}
		}
		float core = 2.0 + r * 0.5 * u;
		if (d < core) {
			acc = vec4(d < core - 2.0 ? K_WHITE : P_PINK, 1.0);
		}
		// rumo: pontilhado até o jogador
		if (lp.x > r + 4.0 && lp.x < r + 4.0 + 48.0 * u && abs(lp.y) < 1.0 && fract((lp.x - h.tm * 110.0) / 10.0) < 0.5) {
			acc = vec4(u > 0.7 && fract(h.tm * 9.0) < 0.5 ? K_WHITE : P_PINK, 1.0);
		}
		return acc;
	}
	float st = h.tm - h.tele;
	// rastro: fita ondulada lilás que some em pontilhado
	if (lp.x < 0.0 && sd >= 0.0) {
		float back = -lp.x / (r + 34.0);
		float wave = sin(lp.x * 0.3 + st * 22.0) * 3.0;
		if (back < 1.0 && abs(lp.y - wave) < (1.0 - back) * 4.0 && bayer4(h.cell) > back) {
			acc = vec4(back < 0.4 ? P_PINK : P_LIL, 1.0);
		}
	}
	// anel de onda em volta, pulsando
	float ring = r + 3.0 + 2.0 * floor(fract(st * 6.0) * 2.0);
	if (abs(d - ring) < 1.0) {
		acc = vec4(P_LIL, 1.0);
	}
	if (sd >= 0.0) {
		return rim_dash(sd, h.cell) ? vec4(K_OUT, 1.0) : acc;
	}
	if (sd >= 0.0) {
		return acc;
	}
	// esfera: núcleo pequeno sólido, o resto do raio que fere em grãos girando
	float y = d / r;
	if (y < 0.5) {
		return vec4(y < 0.3 ? K_WHITE : P_PALE, 1.0);
	}
	vec2 q = vec2(cos(st * 9.0) * lp.x + sin(st * 9.0) * lp.y, -sin(st * 9.0) * lp.x + cos(st * 9.0) * lp.y);
	return grain(q, vec2(0.0), 0.7, 2.0, false, h.tm * 3.0) > 0.0 ? vec4(y < 0.75 ? P_PINK : P_MAG, 1.0) : acc;
}

// --- Estilhaços Telecinéticos: três cristais miram e disparam; um pilar corta o tiro ---

vec4 sk_crystal_shot(Hz h) {
	vec2 lp = h.lp;
	float hw = h.rad * 0.5;
	float sd = sd_capsule(lp, h.len, h.rad);
	vec4 acc = vec4(0.0);
	if (h.tm < h.tele) {
		float u = h.tm / h.tele;
		bool locked = h.tm >= h.tele - h.lock_t;
		if (sd < PX) {
			if (sd < 0.0) {
				warn_fill(acc, h.cell, u, locked);
				// losangos fantasmas que já correm pela linha
				float xx = fract((lp.x - h.tm * 160.0) / 52.0) * 52.0 - 26.0;
				if (lp.x > 24.0 && sd_diamond(vec2(xx, lp.y), 7.0, 3.5) < 0.0) {
					acc = vec4(locked ? P_PINK : P_MAG, 1.0);
				}
			}
			warn_edge(acc, sd, lp.x, u, h.tm, locked);
		}
		// o cristal que mira: cresce, brilha e treme na trava
		float sz = 0.6 + 0.4 * min(u * 2.0, 1.0);
		float jit = locked ? floor(fract(h.tm * 20.0) * 2.0) - 0.5 : 0.0;
		vec4 c = crystal_px(lp - vec2(4.0 + jit, 0.0), 13.0 * sz, 6.0 * sz);
		if (c.a > 0.0) {
			acc = (locked && fract(h.tm * 8.0) < 0.5 && c.rgb != K_OUT) ? vec4(K_WHITE, 1.0) : c;
		}
		return acc;
	}
	float st = h.tm - h.tele;
	if (h.extra > 0.5 && sd >= PX) {
		// o pilar segurou: estrela de cacos no ponto de choque
		vec2 e = lp - vec2(h.len, 0.0);
		float g = min(st / 0.06, 1.0) * 16.0;
		vec2 ae = abs(e);
		if ((ae.x < 1.0 && ae.y < g) || (ae.y < 1.0 && ae.x < g * 0.7) || (abs(ae.x - ae.y) < 1.0 && ae.x < g * 0.45)) {
			acc = vec4(ae.x + ae.y < g * 0.4 ? K_WHITE : P_PINK, 1.0);
		}
		return acc;
	}
	if (sd >= 0.0) {
		return rim_dash(sd, h.cell) ? vec4(K_OUT, 1.0) : acc;
	}
	if (sd >= 0.0) {
		return acc;
	}
	if (st < 0.05) {
		return grain(h.rel, vec2(0.0), 0.9, 1.0, true, 0.0) > 0.0 ? vec4(K_WHITE, 1.0) : acc;
	}
	// rajada de cristais: faixa magenta com fio claro e losangos correndo a 900 px/s
	acc = abs(lp.y) < 1.0 ? vec4(P_PALE, 1.0)
			: (grain(lp, vec2(st * 900.0, 0.0), 0.45, 3.0, false, h.tm) > 0.0 ? vec4(P_MAG, 1.0) : vec4(0.0));
	float xx = fract((lp.x - st * 900.0) / 46.0) * 46.0 - 23.0;
	vec4 c = crystal_px(vec2(xx, lp.y), 11.0, hw - 1.0);
	if (c.a > 0.0) {
		acc = c;
	}
	if (sd > -PX && c.a == 0.0) {
		acc = vec4(K_DEEP, 1.0);
	}
	return acc;
}

// --- Fintas: três cópias; a verdadeira tem sombra nítida e o círculo da investida ---

// Silhueta do Mew em pixels de arte (o = deslocamento inteiro desde o centro dela): 2 = miolo, 1 = borda, 0 = fora.
float mew_shape(vec2 o) {
	vec2 hd = (o - vec2(0.0, -4.0)) / vec2(6.0, 5.5);
	vec2 bd = (o - vec2(0.0, 4.0)) / vec2(4.0, 4.0);
	float in_h = dot(hd, hd);
	float in_b = dot(bd, bd);
	// orelhas: triângulos para cima e para fora
	vec2 el = o - vec2(-5.0, -9.0);
	vec2 er = o - vec2(5.0, -9.0);
	bool ear = (el.y <= 0.0 && el.y >= -4.0 && abs(el.x + el.y * 0.4) < 2.0 + el.y * 0.45)
			|| (er.y <= 0.0 && er.y >= -4.0 && abs(er.x - er.y * 0.4) < 2.0 + er.y * 0.45);
	// pés
	bool foot = length(o - vec2(-2.5, 8.0)) < 1.6 || length(o - vec2(2.5, 8.0)) < 1.6;
	// cauda: arco que sai do corpo, sobe à direita e termina num bulbo
	vec2 tc = o - vec2(10.0, 1.0);
	float ta = atan(tc.y, tc.x);
	bool tail = abs(length(tc) - 6.0) < 1.1 && ta > -2.2 && ta < 2.3;
	bool bulb = length(o - vec2(10.0 + cos(-2.2) * 6.0, 1.0 + sin(-2.2) * 6.0)) < 2.2;
	if (in_h < 0.72 || in_b < 0.6) {
		return 2.0;
	}
	if (in_h < 1.0 || in_b < 1.0 || ear || foot || tail || bulb) {
		return 1.0;
	}
	return 0.0;
}

vec4 sk_decoy(Hz h) {
	vec2 lp = h.lp;
	float R = h.rad;
	float d = length(lp);
	bool real = h.seed > 0.5;
	vec4 acc = vec4(0.0);
	float u = clamp(h.tm / h.tele, 0.0, 1.0);
	float st = max(h.tm - h.tele, 0.0);
	if (real) {
		float sd = d - R;
		if (sd < PX) {
			if (h.tm < h.tele) {
				if (sd < 0.0) {
					warn_fill(acc, h.cell, u, false);
				}
				warn_edge(acc, sd, ang(lp) * R, u, h.tm, false);
			} else if (rim_dash(sd, h.cell)) {
				acc = vec4(K_OUT, 1.0);
			} else if (abs(d - st / 0.35 * R) < 1.5) {
				acc = vec4(P_PINK, 1.0);
			}
		}
		// sombra nítida: elipse sólida no chão
		vec2 e = lp / vec2(15.0, 6.0);
		if (dot(e, e) < 1.0 && bayer4(h.cell) < 0.5) {
			acc = vec4(K_OUT, 0.85);
		}
		return acc;
	}
	// cópia falsa: sombra borrada (pontilhado que rareia para fora) e um fantasma rosa que tremula
	vec2 e = lp / vec2(17.0, 7.0);
	float ee = dot(e, e);
	if (ee < 1.0 && bayer4(h.cell) < 0.45 * (1.0 - ee)) {
		acc = vec4(K_OUT, 0.5);
	}
	float frame = floor(h.tm * 12.0);
	float bob = floor(sin(h.tm * 4.0 + h.o.x * 0.01) * 1.5 + 0.5);
	vec2 q = floor((h.cw - h.o) / PX) - vec2(0.0, -11.0 + bob);
	// linhas que escorregam de lado (falha de imagem)
	float slip = h21(vec2(q.y, frame)) > 0.82 ? (h21(vec2(q.y, frame + 7.0)) < 0.5 ? -1.0 : 1.0) : 0.0;
	q.x -= slip;
	// a silhueta em ~75% do tamanho do desenho (o Mew do jogo é pequeno)
	float m = mew_shape(floor(q * 1.34 + 0.5));
	if (m > 0.0) {
		float vis = 1.0 - st / 0.35; // some em pontilhado no golpe
		if (bayer4(h.cell) < vis) {
			// fantasma translúcido: borda magenta, miolo rosa em linhas alternadas com lilás, olhos
			vec3 c = m > 1.5 ? (mod(q.y, 2.0) < 1.0 ? P_PINK : P_LIL) : P_MAG;
			float al = m > 1.5 ? 0.62 : 0.9;
			if ((q.x == -2.0 || q.x == 2.0) && q.y == -3.0) {
				c = K_OUT;
				al = 0.9;
			}
			acc = vec4(c, al);
		}
	}
	// faíscas quando se desfaz
	if (st > 0.0 && h21(floor(h.cw / 4.0) + frame) > 0.97 && length(lp - vec2(0.0, -28.0)) < 26.0) {
		acc = vec4(K_WHITE, 1.0);
	}
	return acc;
}

// --- Investida (Fintas): a cópia verdadeira avança pela linha ---

vec4 sk_psy_dash(Hz h) {
	vec2 lp = h.lp;
	float hw = h.rad * 0.5;
	float sd = sd_capsule(lp, h.len, h.rad);
	vec4 acc = vec4(0.0);
	if (h.tm < h.tele) {
		float u = h.tm / h.tele;
		bool locked = h.tm >= h.tele - h.lock_t;
		if (warn_brackets(lp, hw, h.len, h.tm, h.tele, h.lock_t)) {
			return vec4(K_DEEP, 1.0);
		}
		if (sd >= PX) {
			return acc;
		}
		if (sd < 0.0) {
			warn_fill(acc, h.cell, u, locked);
			if (warn_arrows(lp, hw - 5.0, locked ? 300.0 : 120.0, h.tm)) {
				acc = vec4(locked ? K_WHITE : P_PINK, 1.0);
			}
		}
		warn_edge(acc, sd, lp.x, u, h.tm, locked);
		return acc;
	}
	if (sd >= 0.0) {
		return rim_dash(sd, h.cell) ? vec4(K_OUT, 1.0) : acc;
	}
	if (sd >= 0.0) {
		return acc;
	}
	float st = h.tm - h.tele;
	float fx = min(st * 1500.0, h.len); // legend_brain._cast_decoys: 1500 px/s
	float y = abs(lp.y) / hw;
	if (lp.x < fx) {
		// rastro: faixas que ondulam e anéis de imagem residual a cada 56 px
		float yy = y + sin(lp.x * 0.08 - st * 30.0) * 0.1;
		acc = psy_px(1.0 - 2.0 * yy, 0.0, lp, vec2(st * 1500.0, 0.0), h.tm, 3.0);
		float ring = fract((fx - lp.x) / 56.0);
		if (ring < 0.06 && y < 0.85) {
			acc = vec4(P_LIL, 1.0);
		}
		if (fx - lp.x < 28.0 && y < 0.6) {
			acc = vec4(0.0); // vazado perto do Mew: o corpo dele aparece
		}
	} else {
		if (grain(lp, vec2(st * 400.0, 0.0), 0.3, 6.0, false, h.tm) > 0.0) {
			acc = vec4(P_MAG, 1.0);
		}
		if (abs(lp.y) < 1.0 && fract((lp.x - st * 400.0) / 12.0) < 0.5) {
			acc = vec4(P_PINK, 1.0);
		}
	}
	if (sd > -PX && fract((h.cell.x + h.cell.y) / 8.0) < 0.5) {
		acc = vec4(P_MAG, 1.0);
	}
	return acc;
}

// --- Onda de Anéis: anel que abre do centro com uma abertura segura ---

vec4 sk_psy_ring(Hz h) {
	vec2 lp = h.lp;
	float r = h.len;
	float d = length(lp);
	float a = ang(lp);
	float gap_h = h.extra;
	float sd = sd_ring(lp, r, h.thick, gap_h);
	vec4 acc = vec4(0.0);
	float outer = h.reach + h.thick * 0.5;
	// corredor seguro: as duas bordas da abertura marcadas em menta, da onda até o raio final (o caminho que ela ainda faz)
	if (abs(a) < gap_h + 0.05 && d > max(10.0, r - h.thick * 0.5) && d < outer) {
		float edge = (gap_h - abs(a)) * d;
		if (edge >= 0.0 && edge < PX && fract((d - h.tm * 40.0) / 12.0) < 0.55) {
			acc = vec4(P_SAFE, 1.0);
		} else if (edge >= PX && edge < PX * 2.0) {
			acc = vec4(P_SAFE_D, 0.55);
		}
	}
	float frame = floor(h.tm * 12.0);
	if (h.tm < h.tele) {
		float u = h.tm / h.tele;
		// até onde a onda vai: pontilhado no raio final, fora da abertura
		if (abs(d - h.reach) < 1.0 && abs(a) > gap_h && fract(a * d / 10.0) < 0.3) {
			acc = vec4(u > 0.75 && fract(h.tm * 8.0) < 0.5 ? P_PINK : P_MAG, 1.0);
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
	if (sd >= PX) {
		return acc;
	}
	if (rim_dash(sd, h.cell)) {
		return vec4(abs(a) < gap_h + 0.2 ? P_SAFE_D : K_OUT, 1.0);
	}
	// a onda: crista clara na frente (para fora), ondulação que corre em volta, brilhos
	float v = (d - r) / (h.thick * 0.5);
	float rip = (vnoise(vec2(a * r * 0.06 - h.tm * 6.0, 2.0)) - 0.5) * 0.3;
	acc = psy_px(v, rip, h.rel, vec2(0.0), h.tm, 4.0);
	if (h21(floor(h.cw / 4.0) + frame) > 0.96) {
		acc = vec4(K_WHITE, 1.0);
	}
	if (sd > -PX && fract((h.cell.x + h.cell.y) / 8.0) < 0.5 && v < 0.0) {
		acc = vec4(K_DEEP, 1.0);
	}
	return acc;
}

// --- Ruptura do Início: onda grossa que cruza a arena; só a sombra de um cristal ou pilar protege ---

// > 0 se o ponto `rel` (desde o centro da onda) está na sombra de algum bloqueador: mesma conta de
// LegendHazards._first_block (o bloqueador entre o centro e o ponto). Devolve também a menor folga angular (px) até a
// borda de alguma sombra, para desenhar a borda.
float rupture_shadow(vec2 o, vec2 rel, int nb, out float edge) {
	float d = length(rel);
	float a = ang(rel);
	edge = 1e9;
	float inside = 0.0;
	for (int b = 0; b < 15; b++) {
		if (b >= nb) {
			break;
		}
		vec4 bk = hz_blocker(b);
		if (bk.z <= 0.0) {
			continue;
		}
		vec2 c = bk.xy - o;
		float cl = length(c);
		if (cl <= bk.z) {
			continue;
		}
		float hb = asin(bk.z / cl);
		float da = adiff(a, ang(c));
		if (cl * cos(da) - bk.z > d) {
			continue; // o ponto está antes do bloqueador
		}
		edge = min(edge, abs(hb - da) * d);
		if (da <= hb) {
			inside = 1.0;
		}
	}
	return inside;
}

vec4 sk_rupture(Hz h) {
	vec2 lp = h.lp;
	float r = h.len;
	float d = length(lp);
	float hb2 = h.thick * 0.5;
	float outer = h.reach + hb2;
	vec4 acc = vec4(0.0);
	if (d > outer + PX) {
		return acc;
	}
	int nb = int(h.extra + 0.5);
	float edge;
	float shade = rupture_shadow(h.o, h.rel, nb, edge);
	float frame = floor(h.tm * 12.0);
	bool on_edge = edge < PX && d > 12.0;
	if (h.tm < h.tele) {
		float u = h.tm / h.tele;
		float lv = floor(clamp(u, 0.0, 0.999) * 4.0);
		// o chão inteiro vai ser varrido: tremor em pontilhado que adensa; as sombras ficam limpas, bordas em menta
		if (shade < 0.5) {
			if (bayer4(h.cell) < 0.1 + 0.06 * lv) {
				acc = vec4(K_DEEP, 0.75);
			}
			float cr = cracks(h.rel, 34.0, 4.0);
			if (cr < 1.0 && d < outer * (0.2 + 0.9 * u)) {
				acc = vec4(u > 0.6 ? P_MAG : K_OUT, 1.0);
			}
		} else if (bayer4(h.cell) < 0.06) {
			acc = vec4(P_SAFE, 0.8);
		}
		if (on_edge && fract((d - h.tm * 40.0) / 12.0) < 0.6) {
			acc = vec4(P_SAFE, 1.0);
		}
		// borda do alcance
		float so = d - outer;
		warn_edge(acc, so, ang(lp) * outer, u, h.tm, false);
		// o miolo da onda pulsando no centro
		float sd = abs(d - r) - hb2;
		if (sd < PX) {
			if (sd < 0.0) {
				if (bayer4(h.cell) < 0.2 + 0.1 * lv) {
					acc = vec4(P_MAG, 0.9);
				}
			}
			warn_edge(acc, sd, ang(lp) * r, u, h.tm, false);
		}
		return acc;
	}
	float st = h.tm - h.tele;
	float sd = abs(d - r) - hb2;
	if (sd >= PX) {
		// fora da onda: as bordas das sombras continuam marcadas à frente dela
		if (on_edge && d > r && fract((d - h.tm * 40.0) / 12.0) < 0.6) {
			acc = vec4(P_SAFE, 1.0);
		}
		return acc;
	}
	if (shade > 0.5) {
		// a sombra corta a onda: só um rastro de menta
		if (on_edge) {
			return vec4(K_OUT, 1.0);
		}
		return bayer4(h.cell) < 0.12 ? vec4(P_SAFE, 0.8) : vec4(0.0);
	}
	if (rim_dash(sd, h.cell) || (on_edge && sd < 0.0)) {
		return vec4(K_OUT, 1.0);
	}
	if (st < 0.05) {
		return grain(h.rel, vec2(0.0), 0.9, 1.0, true, 0.0) > 0.0 ? vec4(K_WHITE, 1.0) : acc;
	}
	// parede psíquica: crista branca na frente, faixas que ondulam, pedras do chão levantadas
	float v = (d - r) / hb2;
	float rip = (vnoise(vec2(ang(lp) * r * 0.05 - h.tm * 5.0, d * 0.05)) - 0.5) * 0.35;
	acc = psy_px(v, rip, h.rel, vec2(0.0), h.tm, 5.0);
	vec2 g = floor(h.rel / 8.0);
	if (h21(g + 3.3) > 0.86 && v < 0.4) {
		vec2 c = (g + 0.5) * 8.0;
		vec2 off = abs(h.rel - c);
		if (off.x < 2.0 && off.y < 2.0) {
			acc = vec4(off.x < 1.0 && off.y < 1.0 ? P_LIL : K_OUT, 1.0);
		}
	}
	if (sd > -PX && fract((h.cell.x + h.cell.y) / 8.0) < 0.5 && v < 0.0) {
		acc = vec4(K_DEEP, 1.0);
	}
	return acc;
}

void fragment() {
	Hz h = hz_load(v_world, v_slot);
	vec4 col;
	if (h.skin == 22) {
		col = sk_fan(h);
	} else if (h.skin == 23) {
		col = sk_twin(h);
	} else if (h.skin == 24) {
		col = sk_crystal_shot(h);
	} else if (h.skin == 25) {
		col = sk_decoy(h);
	} else if (h.skin == 26) {
		col = sk_psy_ring(h);
	} else if (h.skin == 27) {
		col = sk_rupture(h);
	} else if (h.skin == 28) {
		col = sk_psy_dash(h);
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
