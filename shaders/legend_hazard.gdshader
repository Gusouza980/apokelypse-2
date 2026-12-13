shader_type canvas_item;
render_mode unshaded, blend_mix;

// Perigos dos ataques dos lendários em pixel art (plano docs/plans/2026-12-10-ataques-dos-lendarios.md, passo visual):
// Articuno (skins 1..6) e o básico (skin 0). Um quad por perigo (scripts/legend_hazard_art.gd); UV.x = slot na textura
// de dados (formato em legend_common.gdshaderinc). Zapdos, Moltres e Mew: legend_elec/legend_fire/legend_psy.
// Cada fragmento vai para o centro da sua célula de mundo de PX = 2 (pixel de arte) antes de qualquer conta: bordas em
// degrau, sem meio-tom. A forma é a mesma de LegendHazards._overlaps (sem o raio do jogador): o desenho é a área que fere.
// Só paleta fixa, alfa em poucos degraus e pontilhado Bayer. GL Compatibility (sem compute, só texelFetch).

// Paleta de Gelo (de shaders/ice_common.gdshaderinc, escurecida no contorno para ler sobre a neve).
const vec3 K_OUT = vec3(0.05, 0.09, 0.24);    // contorno: azul-noite
const vec3 K_DEEP = vec3(0.10, 0.22, 0.52);   // aviso: azul profundo
const vec3 K_BLUE = vec3(0.22, 0.47, 0.90);   // azul-glacial
const vec3 K_CYAN = vec3(0.45, 0.84, 1.00);   // ciano frio
const vec3 K_ICE = vec3(0.78, 0.94, 1.00);    // gelo claro
const vec3 K_WHITE = vec3(0.97, 1.00, 1.00);  // branco
const vec3 K_SAFE = vec3(0.32, 1.00, 0.64);   // aurora: a brecha segura
const vec3 K_SAFE_D = vec3(0.04, 0.36, 0.26);
const vec3 W_HI = K_CYAN;
const vec3 W_LO = K_BLUE;

#include "res://shaders/legend_common.gdshaderinc"

// Floco de neve de pixel: cruz de 5 + pontas diagonais (raio 2 px de arte). 2 = miolo, 1 = braço.
float flake(vec2 o) {
	vec2 a = abs(o);
	if (a.x + a.y < 0.5) {
		return 2.0;
	}
	if ((a.x < 0.5 && a.y < 2.5) || (a.y < 0.5 && a.x < 2.5)) {
		return 1.0;
	}
	return 0.0;
}

// --- Rajada de Neve: cone de nevasca ---

vec4 sk_blizzard(vec2 lp, vec2 cw, vec2 o, vec2 ax, vec2 ay, float half_a, float reach, float tm, float tele, float act,
		float lock_t, float spin, vec2 cell) {
	vec4 acc = vec4(0.0);
	float sd = sd_cone(lp, half_a, reach);
	if (sd >= PX) {
		return acc;
	}
	float r = length(lp);
	float a = ang(lp);
	float m = abs(a) < half_a - 0.04 ? a * reach : r;
	if (tm < tele) {
		float u = tm / tele;
		bool locked = tm >= tele - lock_t;
		if (sd < 0.0) {
			warn_fill(acc, cell, u, locked);
			// frente que corre do bico até a borda: a nevasca vai chegar até ali
			float front = reach * min(u / max(1.0 - lock_t / tele, 0.01), 1.0);
			if (r < front) {
				if (bayer4(cell) < 0.1) {
					acc = vec4(K_DEEP, 0.85);
				}
			}
			if (abs(r - front) < PX && front < reach - PX) {
				acc = vec4(K_CYAN, 1.0);
			}
			// rajadas finas que já correm para fora
			float lane = floor(lp.y / 8.0);
			float hl = h21(vec2(lane, 3.1));
			float seg = fract((lp.x - tm * (220.0 + 90.0 * hl)) / (60.0 + 40.0 * hl) + hl);
			if (hl > 0.45 && abs(lp.y - (lane + 0.5) * 8.0) < 1.0 && seg < 0.18 && r < front) {
				acc = vec4(K_ICE, 1.0);
			}
		}
		warn_edge(acc, sd, m, u, tm, locked);
		return acc;
	}
	float st = tm - tele;
	if (sd >= 0.0) {
		return rim_dash(sd, cell) ? vec4(K_OUT, 1.0) : acc;
	}
	if (st < 0.07) {
		return grain(lp, vec2(0.0), 0.9, 1.0, true, 0.0) > 0.0 ? vec4(K_WHITE, 1.0) : acc;
	}
	// neve em camadas que voa para fora, com um leve redemoinho no sentido do giro
	vec2 fp = vec2(lp.x - st * 320.0, lp.y + sin(lp.x * 0.025 - st * 4.0) * 10.0 * spin);
	float dens = vnoise(fp * vec2(0.016, 0.03)) * 0.65 + vnoise(fp * 0.06 + 7.0) * 0.35;
	dens += 0.35 * (1.0 - r / reach);
	dens += (bayer4(cell) - 0.5) * 0.18;
	float lv = floor(clamp(dens, 0.0, 0.999) * 4.0);
	vec3 c = lv < 1.0 ? K_BLUE : (lv < 2.0 ? K_CYAN : (lv < 3.0 ? K_ICE : K_WHITE));
	// neve em grãos: a densidade acompanha a rajada (mais perto do bico), nunca uma massa contínua
	float gn = grain(lp, vec2(st * 320.0, 0.0), clamp(dens * 0.85, 0.0, 0.85), 1.0, lv >= 2.0, tm);
	if (gn > 0.0) {
		acc = vec4(gn > 1.5 ? K_WHITE : c, 1.0);
	}
	// rajadas: traços brancos em faixas, rápidos
	float lane = floor(lp.y / 6.0);
	float hl = h21(vec2(lane, 9.7));
	float seg = fract((lp.x - st * (420.0 + 160.0 * hl)) / (70.0 + 50.0 * hl) + hl * 3.0);
	if (hl > 0.3 && abs(lp.y - (lane + 0.5) * 6.0) < 1.0 && seg < 0.25) {
		acc = vec4(seg < 0.08 ? K_ICE : K_WHITE, 1.0);
	}
	// flocos de pixel levados pelo vento
	vec2 g = vec2(lp.x - st * 230.0, lp.y) / 22.0;
	vec2 id = floor(g);
	float hf = h21(id + 0.37);
	if (hf > 0.35) {
		vec2 jit = vec2(h21(id + 4.1), h21(id + 8.3)) * 0.6 + 0.2;
		vec2 cl = (id + jit) * 22.0 + vec2(st * 230.0, 0.0);
		vec2 cwc = o + ax * cl.x + ay * cl.y;
		float f = flake(art_off(cw, cwc));
		if (f > 0.0) {
			acc = vec4(f > 1.5 ? K_CYAN : K_WHITE, 1.0);
		}
	}
	if (sd > -PX && fract((cell.x + cell.y) / 8.0) < 0.5) {
		acc = vec4(K_WHITE, 1.0);
	}
	return acc;
}

// --- Estilhaços de Gelo: cristal alongado que gira, com rastro curto ---

vec4 shard_body(vec2 p, float hx, float hy) {
	float sd = sd_diamond(p, hx, hy);
	if (rim_out(sd)) {
		return vec4(K_OUT, 1.0);
	}
	if (sd >= 0.0) {
		return vec4(0.0);
	}
	vec3 c = p.y < 0.0 ? K_ICE : K_BLUE;
	if (p.y < 0.0 && p.x > 0.0) {
		c = K_WHITE;
	}
	if (p.y >= 0.0 && p.x < 0.0) {
		c = K_CYAN;
	}
	if (abs(p.y) < 1.0 && p.x > -hx * 0.6) {
		c = K_WHITE;
	}
	return vec4(c, 1.0);
}

vec4 sk_shard(vec2 lp, vec2 cw, vec2 o, vec2 ax, vec2 ay, float rad, float tm, float tele, float sd_seed, vec2 cell) {
	vec4 acc = vec4(0.0);
	if (tm < tele) {
		float u = tm / tele;
		// cristal nascendo no peito do lendário: as 12 pontas formam uma estrela que cresce
		float L = rad * (1.0 + 2.0 * u);
		vec4 b = shard_body(vec2(lp.x - L * 0.5 - 4.0, lp.y), L * 0.5, rad * 0.45 + 1.0);
		// rumo: pontilhado curto que avança (sem seta: com 3 ondas juntas as setas viram uma rede)
		float reach = L + 8.0 + 38.0 * u;
		if (lp.x > L + 8.0 && lp.x < reach && abs(lp.y) < 1.0 && fract((lp.x - tm * 90.0) / 10.0) < 0.5) {
			bool blink = u > 0.7 && fract(tm * 9.0) < 0.5;
			acc = vec4(blink ? K_WHITE : K_DEEP, 1.0);
		}
		if (b.a > 0.0) {
			acc = b;
		}
		return acc;
	}
	float st = tm - tele;
	// rastro: listras pontilhadas que somem para trás (atrás = -x)
	if (lp.x < -rad * 0.4 && lp.x > -rad - 34.0) {
		float back = (-lp.x - rad * 0.4) / 34.0;
		float wv = (1.0 - back) * 3.2;
		if (abs(lp.y) < wv && bayer4(cell) > back * 1.05) {
			acc = vec4(abs(lp.y) < 1.0 ? K_WHITE : K_CYAN, 1.0);
		}
		// faísca solta no rastro
		float k = floor((-lp.x + st * 40.0) / 9.0);
		if (h21(vec2(k, sd_seed)) > 0.6 && abs(lp.y - (h21(vec2(k, 2.0)) - 0.5) * 8.0) < 1.0 && fract((-lp.x + st * 40.0) / 9.0) < 0.22) {
			acc = vec4(K_WHITE, 1.0);
		}
	}
	// cristal girando no próprio centro (o centro é o da bola que fere)
	float spin_a = st * 11.0 + sd_seed * 3.0;
	float cs = cos(spin_a);
	float sn = sin(spin_a);
	vec2 p = vec2(cs * lp.x + sn * lp.y, -sn * lp.x + cs * lp.y);
	vec4 b = shard_body(p, rad * 1.45, rad * 0.62 + 0.6);
	if (b.a > 0.0) {
		acc = b;
	}
	return acc;
}

// --- Tornados de Gelo: redemoinho visto de cima ---

vec4 sk_twister(vec2 lp, float R, float tm, float tele, float sd_seed, vec2 cell) {
	vec4 acc = vec4(0.0);
	float r = length(lp);
	float sd = r - R;
	if (sd >= PX) {
		return acc;
	}
	float a = ang(lp);
	if (tm < tele) {
		float u = tm / tele;
		if (sd < 0.0) {
			warn_fill(acc, cell, u, false);
			// espiral escura girando para dentro, mais braços conforme o aviso enche
			float s = fract(a / TAU * 3.0 + log(max(r, 2.0)) * 1.3 + tm * 1.6);
			if (s < 0.12 + 0.12 * u && r > 6.0) {
				over(acc, K_DEEP, 0.85);
			}
			if (r < 4.0 + 3.0 * u) {
				acc = vec4(K_OUT, 1.0);
			}
		}
		warn_edge(acc, sd, a * R, u, tm, false);
		return acc;
	}
	float st = tm - tele;
	if (sd >= 0.0) {
		return rim_dash(sd, cell) ? vec4(K_OUT, 1.0) : acc;
	}
	// braços em espiral (log), posterizados em 4 tons, girando rápido para dentro
	float s = fract(a / TAU * 3.0 + log(max(r, 2.0)) * 1.25 + st * 2.6);
	s = fract(s + (bayer4(cell) - 0.5) * 0.06);
	vec3 c;
	if (s < 0.22) {
		c = K_WHITE;
	} else if (s < 0.42) {
		c = K_ICE;
	} else if (s < 0.64) {
		c = K_CYAN;
	} else if (s < 0.84) {
		c = K_BLUE;
	} else {
		c = K_DEEP;
	}
	// a borda gira mais escura (a parede do funil) e o olho é fundo
	if (r > R - PX * 2.0) {
		c = s < 0.5 ? K_CYAN : K_DEEP;
	}
	if (r < 6.0) {
		c = r < 3.0 ? K_OUT : K_DEEP;
	}
	// só as cristas dos braços ficam contínuas; o resto do funil é neve em grãos girando
	vec2 qr = vec2(cos(st * 2.6) * lp.x + sin(st * 2.6) * lp.y, -sin(st * 2.6) * lp.x + cos(st * 2.6) * lp.y);
	if (s < 0.1 || r < 6.0) {
		acc = vec4(c, 1.0);
	} else if (grain(qr, vec2(0.0), 0.75 - s * 0.5, 3.0, s < 0.45, tm) > 0.0) {
		acc = vec4(c, 1.0);
	}
	// pedras de gelo orbitando
	float orb = st * 5.0;
	for (int k = 0; k < 3; k++) {
		float fk = float(k);
		float oa = orb * (1.0 + 0.2 * fk) + fk * 2.1 + sd_seed;
		vec2 c2 = vec2(cos(oa), sin(oa)) * R * (0.62 + 0.12 * fk);
		vec2 q = abs(lp - c2);
		if (q.x < 3.0 && q.y < 3.0) {
			acc = vec4((q.x < 1.0 && q.y < 1.0) ? K_WHITE : K_OUT, 1.0);
		}
	}
	return acc;
}

// --- Estacas: rachaduras no aviso; estacas de gelo brotando no golpe ---

vec4 sk_spike(vec2 lp, vec2 q, vec2 ax, vec2 ay, float half_a, float reach, float tm, float tele, float act,
		float sd_seed, vec2 cell) {
	vec4 acc = vec4(0.0);
	float sd = sd_cone(lp, half_a, reach);
	float r = length(lp);
	float m = abs(ang(lp)) < half_a - 0.03 ? ang(lp) * reach : r;
	if (tm < tele) {
		if (sd >= PX) {
			return acc;
		}
		float u = tm / tele;
		if (sd < 0.0) {
			warn_fill(acc, cell, u, false);
			// rachaduras que correm do centro para a borda
			float cr = cracks(q, 44.0, 1.7) + step(vnoise(q * 0.021 + 3.0), 0.38) * 9.0;
			float grow = reach * (0.15 + 1.05 * u) - vnoise(q * 0.05) * 40.0;
			if (r < grow) {
				if (cr < 1.6) {
					acc = vec4(K_OUT, 1.0);
				} else if (cr < 3.6 && u > 0.55) {
					bool hot = u > 0.8 && fract(tm * 8.0) < 0.5;
					acc = vec4(hot ? K_WHITE : K_CYAN, 1.0);
				}
			}
		}
		warn_edge(acc, sd, m, u, tm, false);
		return acc;
	}
	float st = tm - tele;
	// chão congelado do setor inteiro (a área que fere)
	if (sd < 0.0) {
		if (grain(q, vec2(0.0), 0.35, 2.0, false, tm) > 0.0) {
			acc = vec4(K_ICE, 1.0);
		}
		if (cracks(q, 44.0, 1.7) + step(vnoise(q * 0.021 + 3.0), 0.38) * 9.0 < 1.6) {
			acc = vec4(K_BLUE, 1.0);
		}
	} else if (rim_dash(sd, cell)) {
		acc = vec4(K_OUT, 1.0);
	}
	// estacas: uma por célula de 26 × 18 px (78% das células) (eixos do mundo: a ponta aponta para cima), base dentro do setor;
	// sobem em 0,08 s com um tranco e afundam no último 0,1 s. A da frente (base mais baixa) cobre as de trás.
	float rise = clamp(st / 0.08, 0.0, 1.0);
	rise = min(rise * (1.0 + 0.3 * sin(rise * 3.14159)), 1.15);
	float sink = clamp((act - st) / 0.1, 0.0, 1.0);
	float best_y = -1e9;
	vec4 hit = vec4(0.0);
	vec2 cs = vec2(26.0, 18.0);
	vec2 id0 = floor(q / cs);
	// base no setor: distância às duas retas do cone (meio-ângulo < 90°) e ao arco, sem atan no laço
	float ch = cos(half_a);
	float sh = sin(half_a);
	for (int y = 0; y <= 2; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 id = id0 + vec2(float(x), float(y));
			vec2 b = (id + vec2(0.2 + 0.6 * h21(id + sd_seed), 0.25 + 0.5 * h21(id + 3.3))) * cs;
			b = (floor(b / PX) + 0.5) * PX;
			if (b.y < best_y) {
				continue;
			}
			if (h21(id + 11.0) < 0.55) { // ~45% das células: o chão e os sprites aparecem entre as estacas
				continue;
			}
			float wb = 4.0 + 3.0 * h21(id + 1.9);
			vec2 bl = vec2(dot(b, ax), abs(dot(b, ay)));
			if (bl.y * ch - bl.x * sh > -wb || dot(bl, bl) > (reach - wb) * (reach - wb)) {
				continue;
			}
			float hgt = (14.0 + 20.0 * h21(id + 7.7)) * rise * sink;
			float dy = b.y - q.y;
			if (dy < -PX || dy > hgt + PX * 0.5) {
				continue;
			}
			float wy = wb * (1.0 - clamp(dy, 0.0, hgt) / max(hgt, 0.01));
			float dx = q.x - b.x;
			if (abs(dx) > wy + PX) {
				continue;
			}
			best_y = b.y;
			bool edge = abs(dx) > wy || dy < 0.0;
			vec3 c = dx < 0.0 ? (dx < -wy * 0.5 ? K_ICE : K_WHITE) : (dx > wy * 0.45 ? K_BLUE : K_CYAN);
			if (dy > hgt * 0.7 && !edge && dx < 1.0) {
				c = K_WHITE;
			}
			hit = vec4(edge ? K_OUT : c, 1.0);
		}
	}
	return hit.a > 0.5 ? hit : acc;
}

// --- Sopro Polar: feixe largo que pára no poste ---

vec4 sk_polar(vec2 lp, vec2 cw, vec2 o, vec2 ax, vec2 ay, float w, float len, float tm, float tele, float lock_t,
		float blocked, vec2 cell) {
	vec4 acc = vec4(0.0);
	float sd = sd_capsule(lp, len, w);
	float hw = w * 0.5;
	if (tm < tele) {
		float u = tm / tele;
		bool locked = tm >= tele - lock_t;
		float k = clamp(tm / max(tele - lock_t, 0.01), 0.0, 1.0);
		// colchetes que se fecham da largura dobrada até a largura real e travam
		float br = hw + (1.0 - k) * 46.0;
		if (lp.x > 0.0 && lp.x < len && abs(abs(lp.y) - br - 1.0) < 1.0 && !locked) {
			if (fract((lp.x + tm * 60.0) / 12.0) < 0.6) {
				return vec4(K_DEEP, 1.0);
			}
		}
		if (sd >= PX) {
			return acc;
		}
		if (sd < 0.0) {
			warn_fill(acc, cell, u, locked);
			// setas (>) no eixo correndo para frente
			float cx = fract((lp.x - tm * (locked ? 260.0 : 120.0)) / 40.0) * 40.0;
			float ay_ = abs(lp.y);
			if (ay_ < 14.0 && abs(cx - 20.0 + ay_ * 0.8) < 2.0) {
				acc = vec4(locked ? K_WHITE : K_CYAN, 1.0);
			}
		}
		warn_edge(acc, sd, lp.x, u, tm, locked);
		// marca no poste que vai segurar o sopro
		if (blocked > 0.5) {
			vec2 e = lp - vec2(len + 10.0, 0.0);
			if (abs(abs(e.x) - abs(e.y)) < 1.5 && abs(e.x) < 8.0 && locked && fract(tm * 8.0) < 0.5) {
				acc = vec4(K_WHITE, 1.0);
			}
		}
		return acc;
	}
	float st = tm - tele;
	// respingo de gelo no poste: cristais em leque para os lados e para trás a partir do ponto de choque, e um anel de
	// geada que abre (só fora da cápsula: dentro é o feixe)
	if (blocked > 0.5 && sd >= PX) {
		vec2 e = lp - vec2(len + hw * 0.55, 0.0);
		float er = length(e);
		float ea = abs(ang(e));
		float grow = min(st / 0.07, 1.0);
		if (ea > 0.55 && ea < 2.7) {
			float sect = floor(ea / 0.26);
			float hs = h21(vec2(sect, sign(e.y) + 4.0));
			float L = (hw * 0.6 + 10.0 + 22.0 * hs) * grow;
			float mid = (sect + 0.5) * 0.26;
			float off = abs(ea - mid) * er;
			float wv = 5.0 * (1.0 - er / max(L, 0.01));
			if (er < L && off < wv + PX * 0.75) {
				return vec4(off > wv - 0.5 ? K_OUT : (off < 1.0 ? K_WHITE : (e.y < 0.0 ? K_ICE : K_CYAN)), 1.0);
			}
		}
		float rr = hw * 0.6 + 6.0 + st * 70.0;
		if (abs(er - rr) < 1.0 && fract(ang(e) * 3.0) < 0.6 && st < 0.4) {
			return vec4(K_WHITE, 1.0);
		}
		return acc;
	}
	if (sd >= 0.0) {
		return rim_dash(sd, cell) ? vec4(K_OUT, 1.0) : acc;
	}
	if (sd >= 0.0) {
		return acc;
	}
	if (st < 0.06) {
		return grain(lp, vec2(0.0), 0.9, 1.0, true, 0.0) > 0.0 ? vec4(K_WHITE, 1.0) : acc;
	}
	// camadas: miolo branco, gelo, ciano, azul na beira; as divisões ondulam (sempre dentro da cápsula)
	float y = abs(lp.y) / hw;
	float wob = (vnoise(vec2(lp.x * 0.04 - st * 18.0, sign(lp.y) * 3.0)) - 0.5) * 0.22;
	float yy = y + wob;
	vec3 c = yy < 0.28 ? K_WHITE : (yy < 0.55 ? K_ICE : (yy < 0.8 ? K_CYAN : K_BLUE));
	// o feixe é uma torrente de grãos de gelo correndo a 900 px/s, mais densa no miolo; fio branco no eixo
	float gp = grain(lp, vec2(st * 900.0, 0.0), clamp(0.95 - yy * 0.7, 0.15, 0.9), 5.0, yy < 0.55, tm);
	acc = gp > 0.0 ? vec4(gp > 1.5 ? K_WHITE : c, 1.0) : vec4(0.0);
	if (abs(lp.y) < 1.0) {
		acc = vec4(K_WHITE, 1.0);
	}
	if (sd > -PX && fract((cell.x + cell.y) / 8.0) < 0.5) {
		acc = vec4(K_DEEP, 1.0);
	}
	// estrias velozes e flocos arrastados
	float lane = floor(lp.y / 5.0);
	float hl = h21(vec2(lane, 6.1));
	float seg = fract((lp.x - st * 900.0) / (60.0 + 60.0 * hl) + hl * 5.0);
	if (hl > 0.4 && abs(lp.y - (lane + 0.5) * 5.0) < 1.0 && seg < 0.3 && sd < -PX) {
		acc = vec4(yy < 0.5 ? K_CYAN : K_WHITE, 1.0);
	}
	vec2 g = vec2(lp.x - st * 520.0, lp.y) / 18.0;
	vec2 id = floor(g);
	if (h21(id + 2.2) > 0.55) {
		vec2 cl = (id + vec2(h21(id + 4.4), h21(id + 6.6)) * 0.6 + 0.2) * 18.0 + vec2(st * 520.0, 0.0);
		vec2 off = art_off(cw, o + ax * cl.x + ay * cl.y);
		if (abs(off.x) + abs(off.y) < 1.5 && sd < -PX * 2.0) {
			acc = vec4(off.x == 0.0 && off.y == 0.0 ? K_WHITE : K_ICE, 1.0);
		}
	}
	return acc;
}

// --- Cierre Helado: parede de cristais que fecha do lado de fora; brecha destacada ---

vec4 sk_freeze(vec2 lp, float r, float thick, float gap_h, float r0, float tm, float tele, vec2 cell) {
	vec4 acc = vec4(0.0);
	float d = length(lp);
	float a = ang(lp);
	float sd = sd_ring(lp, r, thick, gap_h);
	bool in_gap = abs(a) < gap_h;
	// corredor seguro: as duas bordas da brecha marcadas no chão, do anel até o centro
	if (in_gap && d < r + thick * 0.5 && d > 8.0) {
		float edge = (gap_h - abs(a)) * d;
		if (edge < PX && fract((d + tm * 30.0) / 12.0) < 0.55) {
			acc = vec4(K_SAFE, 1.0);
		} else if (edge >= PX && edge < PX * 2.0) {
			acc = vec4(K_SAFE_D, 0.55);
		} else if (abs(d - r) < thick * 0.5 && bayer4(cell) < 0.07 && fract(tm * 3.0 + h21(cell)) < 0.5) {
			acc = vec4(K_SAFE, 1.0);
		}
	}
	if (tm < tele) {
		if (sd >= PX) {
			return acc;
		}
		float u = tm / tele;
		if (sd < 0.0) {
			warn_fill(acc, cell, u, false);
			// divisas (V) apontando para o centro: o anel vai fechar
			float s = a * r;
			float cx = fract(s / 22.0) - 0.5;
			float v = (d - r) + tm * 20.0;
			float fv = fract(v / 10.0) * 10.0 - 5.0;
			if (abs(fv - abs(cx) * 14.0) < 1.2 && abs(d - r) < thick * 0.5 - PX) {
				acc = vec4(K_CYAN, 1.0);
			}
		}
		warn_edge(acc, sd, a * r, u, tm, false);
		return acc;
	}
	float st = tm - tele;
	if (sd >= PX) {
		return acc;
	}
	if (sd >= 0.0) {
		return rim_dash(sd, cell) ? vec4(K_OUT, 1.0) : acc;
	}
	// parede: cristais em losango atravessando a faixa (pontas nas bordas), um a cada ~11 px do anel; o mais alto de três
	// vizinhos fica na frente. Entre eles, gelo baixo (a faixa toda fere).
	float sa = a * d;
	float v = d - r; // px, negativo para dentro
	float hb = thick * 0.5;
	float idx0 = floor(sa / 12.0);
	float best = -1.0;
	vec4 hit = vec4(0.0);
	for (int k = -1; k <= 1; k++) {
		float idx = idx0 + float(k);
		float hk = h21(vec2(idx, 1.3));
		if (hk < 0.45) {
			continue; // só ~metade das posições tem cristal: a parede é rala
		}
		float c_s = (idx + 0.3 + 0.4 * h21(vec2(idx, 7.1))) * 12.0;
		float hw_k = 3.5 + 2.5 * hk;
		float lean = (h21(vec2(idx, 3.9)) - 0.5) * 0.5;
		float ds = sa - c_s - v * lean;
		float f = abs(ds) / hw_k + abs(v) / hb;
		if (f > 1.0 + PX / hw_k || hk < best) {
			continue;
		}
		best = hk;
		if (f > 1.0) {
			hit = vec4(K_OUT, 1.0);
			continue;
		}
		// faces: a de fora clara, a de dentro em ciano/azul, aresta do meio branca
		vec3 c = v > 0.0 ? (ds < 0.0 ? K_WHITE : K_ICE) : (ds < 0.0 ? K_CYAN : K_BLUE);
		if (abs(ds) < 1.0 && abs(v) < hb * 0.7) {
			c = K_WHITE;
		}
		hit = vec4(c, 1.0);
	}
	if (hit.a > 0.0) {
		return hit;
	}
	// entre os cristais, geada em grãos (a faixa toda fere)
	return grain(lp, vec2(0.0), 0.5, 9.0, false, tm) > 0.0 ? vec4(abs(v) < hb * 0.45 ? K_CYAN : K_BLUE, 1.0) : acc;
}

void fragment() {
	Hz h = hz_load(v_world, v_slot);
	vec2 o = h.o;
	vec2 ax = h.ax;
	vec2 ay = h.ay;
	vec2 cell = h.cell;
	vec2 cw = h.cw;
	vec2 lp = h.lp;
	float tm = h.tm;
	float tele = h.tele;
	vec4 col;
	if (h.skin == 1) {
		col = sk_blizzard(lp, cw, o, ax, ay, h.rad, h.reach, tm, tele, h.act, h.lock_t, h.spin, cell);
	} else if (h.skin == 2) {
		col = sk_shard(lp, cw, o, ax, ay, h.rad, tm, tele, h.seed, cell);
	} else if (h.skin == 3) {
		col = sk_twister(lp, h.rad, tm, tele, h.seed, cell);
	} else if (h.skin == 4) {
		col = sk_spike(lp, h.rel, ax, ay, h.rad, h.reach, tm, tele, h.act, h.seed, cell);
	} else if (h.skin == 5) {
		col = sk_polar(lp, cw, o, ax, ay, h.rad, h.len, tm, tele, h.lock_t, h.extra, cell);
	} else if (h.skin == 6) {
		col = sk_freeze(lp, h.len, h.thick, h.extra, h.lock_t, tm, tele, cell);
	} else {
		col = sk_basic(h);
	}
	if (col.a <= 0.001) {
		discard;
	}
	COLOR = hz_league(h, col);
}
