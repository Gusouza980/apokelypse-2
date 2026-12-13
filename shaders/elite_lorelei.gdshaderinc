// Skins da Liga de Lorelei (plano 2026-12-12-elite-quatro-ataques §6, fatia E1v). Incluído por
// shaders/elite_hazard_lorelei.gdshader (com elite_common.gdshaderinc) depois das peças comuns (EPal, e4_edge, e4_rim, e4_cell, e4_rot_off). A ordem L_* é a de
// GymMon.E4_SKINS[0] (n = skin − SK_E4_0).
// Paleta: contorno #0b1830, fundo #1f4f8a, médio #3fa7d6, cor #91f6ff, brilho #e8fdff; aurora #7af0c0 (também a
// abertura segura) e #b49cff. Motivos (todos na grade de arte, 12 quadros por segundo): floco hexagonal 5×5, pingente
// 3×7 que racha em 3 quadros, placa de gelo serrilhada com 2 reflexos que piscam, faixas de aurora de 2 pixels que
// deslizam 1 pixel por quadro, parede de onda com crista de espuma em degraus e vão marcado por gotas, coração 7×6
// (Jynx), bolha com "z" (Slowbro), relógio de 12 marcas (Previsão). Aviso: contorno com falhas e dentes de geada, fio
// tracejado, frente fina do tempo e motivos ralos. Golpe: grãos e motivos com o chão visível.

const vec3 LO_O = vec3(0.043, 0.094, 0.188);
const vec3 LO_D = vec3(0.122, 0.310, 0.541);
const vec3 LO_M = vec3(0.247, 0.655, 0.839);
const vec3 LO_C = vec3(0.569, 0.965, 1.0);
const vec3 LO_W = vec3(0.910, 0.992, 1.0);
const vec3 LO_AG = vec3(0.478, 0.941, 0.753); // aurora verde (e a abertura segura)
const vec3 LO_AV = vec3(0.706, 0.612, 1.0); // aurora violeta

const int L_AURORA = 0;
const int L_PATCH = 1;
const int L_HAIL = 2;
const int L_WAVE = 3;
const int L_SPIKES = 4;
const int L_SPEAR = 5;
const int L_STAKES = 6;
const int L_FORESIGHT = 7;
const int L_YAWN = 8;
const int L_PUMP = 9;
const int L_KISS = 10;
const int L_PUNCH = 11;
const int L_SPIN = 12;
const int L_SURF = 13;
const int L_SLAM = 14;
const int L_SHEER = 15;
const int L_CONFUSE = 16;

EPal lo_pal() {
	EPal P;
	P.o = LO_O;
	P.d = LO_D;
	P.m = LO_M;
	P.c = LO_C;
	P.w = LO_W;
	P.a1 = LO_AG;
	P.a2 = LO_AV;
	return P;
}

// Código de cor dos motivos: 1 contorno, 2 escuro, 3 corpo, 4 claro. No aviso tudo desce um degrau (motivo ralo).
vec4 lo_map(int c, bool warn) {
	if (c == 1) {
		return vec4(LO_O, 1.0);
	}
	if (c == 2) {
		return vec4(warn ? LO_D : LO_M, 1.0);
	}
	if (c == 3) {
		return vec4(warn ? LO_M : LO_C, 1.0);
	}
	if (c == 4) {
		return vec4(warn ? LO_C : LO_W, 1.0);
	}
	return vec4(0.0);
}

// --- Motivos (deslocamento inteiro `o` em pixels de arte) ---

// Floco hexagonal de 5×5: miolo claro, braços horizontais e quatro diagonais em Y.
int lo_flake(vec2 o) {
	vec2 q = abs(o);
	if (q.x > 2.0 || q.y > 2.0) {
		return 0;
	}
	if (q.x == 0.0 && q.y == 0.0) {
		return 4;
	}
	if ((q.y == 0.0 && q.x == 1.0) || (q.x == 0.0 && q.y == 1.0)) {
		return 3;
	}
	if ((q.y == 0.0 && q.x == 2.0) || (q.x == 1.0 && q.y == 2.0)) {
		return 4;
	}
	return 0;
}

// Pingente de 3×7 deitado em +t (ponta em t = 3), com contorno; `crack` 0 inteiro, 1 trinca, 2 parte ao meio, 3 cacos.
int lo_icicle(vec2 o, float crack) {
	float t = o.x;
	float n = o.y;
	if (crack > 1.5 && t >= 1.0) {
		t -= 1.0; // a ponta se solta
		if (t < 1.0) {
			return 0;
		}
	}
	if (crack > 2.5 && mod(t + n, 2.0) == 0.0) {
		return 0; // cacos
	}
	float an = abs(n);
	if (t >= -3.0 && t <= 0.0 && an <= 1.0) {
		if (crack > 0.5 && crack < 1.5 && ((t == -1.0 && n == 0.0) || (t == 0.0 && n == 1.0))) {
			return 1; // trinca
		}
		return n < 0.0 ? 4 : (n > 0.0 ? 2 : 3);
	}
	if (t >= 1.0 && t <= 2.0 && n == 0.0) {
		return 3;
	}
	if (t == 3.0 && n == 0.0) {
		return 4;
	}
	if ((an == 2.0 && t >= -3.0 && t <= 0.0) || (an == 1.0 && t >= 1.0 && t <= 3.0) || (n == 0.0 && (t == 4.0 || t == -4.0))) {
		return crack > 2.5 ? 0 : 1;
	}
	return 0;
}

// Pedra de granizo 5×5 redonda com luz em cima à esquerda.
int lo_stone(vec2 o) {
	vec2 q = abs(o);
	bool in_s = q.x <= 2.0 && q.y <= 2.0 && q.x + q.y <= 3.0;
	if (!in_s) {
		return (q.x <= 3.0 && q.y <= 3.0 && q.x + q.y <= 4.0) ? 1 : 0;
	}
	if (o.x == -1.0 && o.y == -1.0) {
		return 4;
	}
	return o.x + o.y >= 2.0 ? 2 : 3;
}

bool lo_heart_in(vec2 o) {
	vec2 q = abs(o);
	if (q.x > 3.0 || o.y < -2.0 || o.y > 3.0) {
		return false;
	}
	if (o.y == -2.0) {
		return q.x == 1.0 || q.x == 2.0;
	}
	if (o.y <= 0.0) {
		return true;
	}
	return q.x <= 3.0 - o.y;
}

// Coração 7×6 (Beijo Doce): corpo violeta da aurora, brilho, contorno. 5 = violeta.
int lo_heart(vec2 o) {
	if (lo_heart_in(o)) {
		return (o.x == -2.0 && o.y == -1.0) ? 4 : 5;
	}
	if (lo_heart_in(o + vec2(1.0, 0.0)) || lo_heart_in(o - vec2(1.0, 0.0)) || lo_heart_in(o + vec2(0.0, 1.0))
			|| lo_heart_in(o - vec2(0.0, 1.0))) {
		return 1;
	}
	return 0;
}

// "z" de 3×3 (Bocejo).
bool lo_z(vec2 o) {
	if (abs(o.x) > 1.0 || abs(o.y) > 1.0) {
		return false;
	}
	return o.y != 0.0 || o.x == 0.0;
}

// Losango 3×3 com contorno (nós do Soco de Gelo).
int lo_knuckle(vec2 o) {
	float s = abs(o.x) + abs(o.y);
	return s == 0.0 ? 4 : (s == 1.0 ? 3 : (s == 2.0 ? 1 : 0));
}

// --- Peças do aviso e do golpe ---

// Dentes de geada na borda: a cada 4 traços de 6 px, um sai 1 pixel de arte para fora.
float lo_jag(float m) {
	return mod(floor(m / (3.0 * PX)), 4.0) == 0.0 ? PX : 0.0;
}

// Aviso comum: contorno com dentes e falhas, fio tracejado, miolo pontilhado ralo e a frente fina do tempo.
vec4 lo_warn(Hz h, EPal P, float sd, float m, float r, float tq, float u, bool locked) {
	vec4 e = e4_edge(P, sd, m, tq, u, locked, lo_jag(m));
	if (e.a > 0.0 || sd >= 0.0) {
		return e;
	}
	vec4 acc = vec4(0.0);
	if (bayer4(h.cell) < 0.02 + 0.04 * floor(u * 4.0) / 4.0) {
		acc = vec4(P.d, 0.75);
	}
	float fc = 99.0;
	if (h.kind == K_LINE) {
		fc = abs(h.lp.x - h.len * u);
	} else if (h.kind == K_CONE) {
		fc = abs(r - h.reach * u);
	} else if (h.kind == K_CIRCLE) {
		fc = abs(r - h.rad * u);
	}
	if (fc < 1.0 && u < 0.97) {
		acc = vec4(locked ? P.w : P.c, 1.0);
	}
	return acc;
}

// Fim do golpe: some em pontilhado nos últimos `out` s (sem desbotar liso).
bool lo_gone(Hz h, float sq, float secs) {
	float rem = (h.act - sq) / max(secs, 0.01);
	return rem < 1.0 && bayer4(h.cell) > rem;
}

// Grãos de gelo (1 pixel de arte) no referencial `pg`, andando com `flow`.
vec4 lo_grains(Hz h, vec2 pg, vec2 flow, float dens, float tq) {
	float g = grain(pg, flow, dens, 7.0, false, tq);
	if (g > 0.0) {
		return vec4(h21(floor(pg / 6.0)) > 0.6 ? LO_W : (bayer4(h.cell) < 0.5 ? LO_C : LO_M), 1.0);
	}
	return vec4(0.0);
}

// Rumo pontilhado da bola no aviso (+x).
bool lo_route(vec2 lp, float rb, float u, float tq) {
	return lp.x > rb + 4.0 && lp.x < rb + 4.0 + 46.0 * u && abs(lp.y) < 1.0 && fract((lp.x - tq * 90.0) / 10.0) < 0.5;
}

// Setas (>) no fim da faixa apontando para o lado em que ela gira (`s` = sentido): Raio Aurora e Dança Gélida.
bool lo_sweep_arrow(vec2 lp, float len, float hw, float s, float tq) {
	float cx = lp.x - (len - 18.0);
	float yy = lp.y * s;
	if (abs(cx) > 10.0 || yy < -hw || yy > hw + 8.0) {
		return false;
	}
	return abs(fract((yy - tq * 48.0) / 12.0) * 12.0 - 6.0 - abs(cx) * 0.8) < 1.0;
}

// --- Skins ---

// Raio Aurora: no aviso, colchetes da mira, seta do sentido da varrida e a prévia das faixas; no golpe, faixas de aurora
// de 2 pixels (verde e violeta, com vãos) que deslizam 1 pixel por quadro, cortinas claras e o fio do eixo.
vec4 lo_aurora(Hz h, EPal P, float sd, float m, float r, float tq, float u, float sq, bool warn) {
	vec2 lp = h.lp;
	float hw = h.rad * 0.5;
	float s = h.spin < 0.0 ? -1.0 : 1.0;
	float fr = e4_frame(h.tm);
	if (warn) {
		bool locked = h.lock_t > 0.0 && h.tm >= h.tele - h.lock_t;
		if (lo_sweep_arrow(lp, h.len, hw, s, tq)) {
			return vec4(locked && mod(fr, 2.0) < 1.0 ? LO_W : LO_AG, 1.0);
		}
		if (h.lock_t > 0.0 && warn_brackets(lp, hw, h.len, tq, h.tele, h.lock_t)) {
			return vec4(P.d, 1.0);
		}
		vec4 acc = lo_warn(h, P, sd, m, r, tq, u, locked);
		if (acc.a > 0.0 || sd >= 0.0) {
			return acc;
		}
		float band = floor((lp.y / PX + fr) / 2.0);
		if (mod(band, 4.0) == 0.0 && bayer4(h.cell) < 0.12 + 0.12 * u) {
			return vec4(mod(band, 8.0) == 0.0 ? LO_AG : LO_AV, 0.9);
		}
		return acc;
	}
	float fade = clamp((h.act - sq) / 0.14, 0.0, 1.0);
	vec4 rim = e4_rim(P, sd, h.cell, fade);
	if (rim.a > 0.0 || sd >= 0.0) {
		return rim;
	}
	if (sq < 0.05) {
		return grain(lp, vec2(0.0), 0.9, 1.0, false, 0.0) > 0.0 ? vec4(P.w, 1.0) : vec4(0.0);
	}
	if (lo_gone(h, sq, 0.2)) {
		return vec4(0.0);
	}
	if (abs(lp.y) < 1.0 && fract((lp.x - sq * 700.0) / 18.0) < 0.6) {
		return vec4(P.w, 1.0);
	}
	float wave = floor(sin(lp.x * 0.035 + fr * 0.7) * 1.5 + 0.5);
	float band = floor((lp.y / PX + wave + fr) / 2.0);
	float k = mod(band, 4.0);
	float edge = abs(lp.y) / max(hw, 1.0);
	if (fract((lp.x - fr * PX) / 22.0) < 0.1 && bayer4(h.cell) < 0.7) {
		return vec4(P.c, 1.0); // cortina
	}
	if ((k == 0.0 || k == 2.0) && bayer4(h.cell) < 0.75 - 0.35 * edge) {
		return vec4(k == 0.0 ? LO_AG : LO_AV, 1.0);
	}
	return vec4(0.0);
}

// Placa de gelo: borda serrilhada (escura por fora, ciano por dentro), brilho em diagonais ralas, trincas finas e dois
// reflexos em cruz que piscam alternados. Nasce crescendo e some em pontilhado.
vec4 lo_patch(Hz h, EPal P, float r, float a, float sq) {
	float fr = e4_frame(h.tm);
	float grow = clamp(sq / 0.15, 0.0, 1.0);
	float rr = h.rad * (0.6 + 0.4 * grow);
	if (lo_gone(h, sq, 0.5)) {
		return vec4(0.0);
	}
	float seg = floor(a * rr / (2.0 * PX));
	float jr = rr - (mod(seg, 3.0) == 0.0 ? PX : 0.0) - PX * step(0.6, h21(vec2(seg, h.seed)));
	float sdp = r - jr;
	if (sdp >= PX) {
		return vec4(0.0);
	}
	if (sdp >= 0.0) {
		return vec4(P.o, 0.9);
	}
	if (sdp >= -PX) {
		return fract(a * r / 10.0) < 0.6 ? vec4(P.c, 1.0) : vec4(P.m, 0.9);
	}
	for (int g = 0; g < 2; g++) {
		vec2 gp = h.o + (g == 0 ? vec2(-0.35, -0.3) : vec2(0.3, 0.25)) * rr;
		vec2 o = art_off(h.cw, gp);
		bool on = (mod(fr, 12.0) < 6.0) == (g == 0);
		float arm = on ? 2.0 : 1.0;
		if ((o.x == 0.0 && abs(o.y) <= arm) || (o.y == 0.0 && abs(o.x) <= arm)) {
			return vec4(o.x == 0.0 && o.y == 0.0 ? P.w : (on ? P.w : P.c), 1.0);
		}
	}
	if (cracks(h.rel, 20.0, h.seed) < 1.2 && bayer4(h.cell) < 0.8) {
		return vec4(P.c, 0.85);
	}
	if (mod(h.cell.x - h.cell.y, 7.0) == 0.0 && bayer4(h.cell) < 0.6) {
		return vec4(P.m, 0.75);
	}
	if (bayer4(h.cell) < 0.05) {
		return vec4(P.d, 0.7);
	}
	return vec4(0.0);
}

// Granizo: no aviso, a pedra caindo sobre a sombra que cresce e a mira em cruz; no golpe, estilhaços para fora, flocos e
// a onda de choque.
vec4 lo_hail(Hz h, EPal P, float sd, float m, float r, float a, float tq, float u, float sq, bool warn) {
	vec2 lp = h.lp;
	if (warn) {
		vec2 so = art_off(h.cw, h.o + vec2(0.0, -(1.0 - u) * (h.rad + 30.0)));
		int st = lo_stone(so);
		if (st > 0) {
			return lo_map(st, false);
		}
		vec4 acc = lo_warn(h, P, sd, m, r, tq, u, false);
		if (acc.a > 0.0 || sd >= 0.0) {
			return acc;
		}
		if ((abs(lp.x) < 1.0 && abs(abs(lp.y) - (h.rad - 7.0)) < 4.0) || (abs(lp.y) < 1.0 && abs(abs(lp.x) - (h.rad - 7.0)) < 4.0)) {
			return vec4(P.c, 1.0);
		}
		if (length(lp * vec2(1.0, 1.7)) < h.rad * 0.3 * (0.3 + 0.7 * u) && bayer4(h.cell) < 0.5) {
			return vec4(P.o, 0.7);
		}
		return acc;
	}
	float fade = clamp((h.act - sq) / 0.12, 0.0, 1.0);
	vec4 rim = e4_rim(P, sd, h.cell, fade);
	if (rim.a > 0.0 || sd >= 0.0) {
		return rim;
	}
	if (abs(r - sq * 500.0) < PX && fract((h.cell.x + h.cell.y) / 6.0) < 0.6) {
		return vec4(P.w, 1.0);
	}
	vec4 c = e4_cell(h, h.o, vec2(1.0, 0.0), vec2(0.0, 1.0), vec2(0.0, sq * 40.0), 14.0, 0.55 * fade, 11.0, tq, 1.0);
	if (c.w >= 0.0) {
		int f = lo_flake(art_off(h.cw, c.xy));
		if (f > 0) {
			return lo_map(f, false);
		}
	}
	return lo_grains(h, vec2(r, a * 24.0), vec2(sq * 300.0, 0.0), 0.5 * fade, tq);
}

// Onda Gélida (anel com abertura): a abertura segura em verde da aurora; no aviso, raio final pontilhado e o fio que corre
// até lá; no golpe, faixa de flocos e grãos com crista clara e geada atrás.
vec4 lo_wave(Hz h, EPal P, float sd, float m, float r, float a, float tq, float u, float sq, bool warn) {
	float gap_e = abs(abs(a) - h.extra) * r;
	if (gap_e < PX * 0.75 && r > 8.0 && r < h.reach + h.thick * 0.5 && fract((r + tq * 30.0) / 12.0) < 0.55) {
		return vec4(LO_AG, 1.0);
	}
	if (warn) {
		if (abs(a) > h.extra) {
			if (abs(r - h.reach) < 1.0 && fract((h.cell.x + h.cell.y) / 6.0) < 0.5) {
				return vec4(P.d, 0.9);
			}
			float sweep = mix(h.lock_t, h.reach, fract(tq * 1.3));
			if (abs(r - sweep) < 1.0 && fract((h.cell.x - h.cell.y) / 8.0) < 0.5) {
				return vec4(P.m, 0.85);
			}
		}
		return lo_warn(h, P, sd, m, r, tq, u, false);
	}
	float fade = clamp((h.act - sq) / 0.14, 0.0, 1.0);
	float behind = h.len - h.thick * 0.5 - r;
	if (sd >= PX && behind > 0.0 && behind < 30.0 && abs(a) > h.extra) {
		return grain(h.lp, vec2(0.0), 0.3 * (1.0 - behind / 30.0) * fade, 4.0, false, tq) > 0.0 ? vec4(P.m, 0.85) : vec4(0.0);
	}
	vec4 rim = e4_rim(P, sd, h.cell, fade);
	if (rim.a > 0.0 || sd >= 0.0) {
		return rim;
	}
	if (r > h.len + h.thick * 0.5 - PX * 2.0 && fract((h.cell.x + h.cell.y) / 6.0) < 0.6) {
		return vec4(P.w, fade);
	}
	vec4 c = e4_cell(h, h.o, vec2(1.0, 0.0), vec2(0.0, 1.0), vec2(0.0), 12.0, 0.7 * fade, 5.0, tq, 1.2);
	if (c.w >= 0.0) {
		int f = lo_flake(art_off(h.cw, c.xy));
		if (f > 0) {
			return lo_map(f, false);
		}
	}
	return lo_grains(h, h.lp, vec2(0.0), 0.35 * fade, tq);
}

// Canhão de Espinhos (bola): pingente que aponta para onde vai, com rastro de grãos; no aviso, o pingente pequeno no
// corpo e o rumo pontilhado.
vec4 lo_spikes(Hz h, EPal P, float r, float tq, float u, float sq, bool warn) {
	vec2 lp = h.lp;
	vec2 o = e4_rot_off(h.cw, h.o, h.ax);
	if (warn) {
		if (lo_route(lp, h.rad, u, tq)) {
			return vec4(u > 0.72 && mod(e4_frame(tq), 2.0) < 1.0 ? P.w : P.c, 1.0);
		}
		int ic = lo_icicle(o, 0.0);
		return ic > 0 ? lo_map(ic, true) : vec4(0.0);
	}
	int ic = lo_icicle(o, 0.0);
	if (ic > 0) {
		return lo_map(ic, false);
	}
	if (lp.x < -8.0 && lp.x > -40.0 && abs(lp.y) < 4.0) {
		float back = (-lp.x - 8.0) / 32.0;
		return grain(lp, vec2(-sq * 140.0, 0.0), 0.8 * (1.0 - back), 6.0, false, tq) > 0.0 ? vec4(back < 0.4 ? P.w : P.c, 1.0) : vec4(0.0);
	}
	return vec4(0.0);
}

// Lança de Gelo (leque escalonado): no aviso, o pingente na ponta; no golpe, três pingentes em fila correndo pela faixa,
// que racham nos últimos quadros.
vec4 lo_spear(Hz h, EPal P, float sd, float m, float r, float tq, float u, float sq, bool warn) {
	vec2 lp = h.lp;
	if (warn) {
		int ic = lo_icicle(e4_rot_off(h.cw, h.o + h.ax * (h.len - 6.0), h.ax), 0.0);
		if (ic > 0) {
			return lo_map(ic, u < 0.72 || mod(e4_frame(tq), 2.0) < 1.0);
		}
		return lo_warn(h, P, sd, m, r, tq, u, false);
	}
	float fade = clamp((h.act - sq) / 0.12, 0.0, 1.0);
	float crack = clamp(floor((sq - (h.act - 0.25)) * E4_FPS), 0.0, 3.0);
	for (int k = 0; k < 3; k++) {
		float x = min(sq * 1100.0 - float(k) * 26.0, h.len - 8.0 - float(k) * 26.0);
		if (x > 6.0) {
			int ic = lo_icicle(e4_rot_off(h.cw, h.o + h.ax * x, h.ax), crack);
			if (ic > 0) {
				return lo_map(ic, false);
			}
		}
	}
	vec4 rim = e4_rim(P, sd, h.cell, fade);
	if (rim.a > 0.0 || sd >= 0.0) {
		return rim;
	}
	if (abs(lp.y) < 1.0 && fract((lp.x - sq * 700.0) / 18.0) < 0.5 * fade) {
		return vec4(P.c, 1.0);
	}
	return lo_grains(h, lp, vec2(sq * 560.0, 0.0), 0.3 * fade, tq);
}

// Espinhos Fixos (zona que fica): no aviso, três estacas caindo; no golpe, estacas em pé com sombra, borda serrilhada clara
// tracejada e o pulso da zona.
vec4 lo_stakes(Hz h, EPal P, float sd, float m, float r, float a, float tq, float u, float sq, bool warn) {
	float lift = warn ? (1.0 - u) * 60.0 : 0.0;
	if (!warn && lo_gone(h, sq, 0.6)) {
		return vec4(0.0);
	}
	for (int k = 0; k < 4; k++) {
		vec2 at = h.o + (k == 3 ? vec2(0.0) : vec2(cos(float(k) * 2.1 + h.seed), sin(float(k) * 2.1 + h.seed)) * h.rad * 0.5);
		vec2 o = e4_rot_off(h.cw, at + vec2(0.0, -lift - 6.0), warn ? vec2(0.0, 1.0) : vec2(0.0, -1.0));
		int ic = lo_icicle(o, 0.0);
		if (ic > 0) {
			return lo_map(ic, warn && u < 0.72);
		}
		vec2 so = art_off(h.cw, at);
		if (!warn && so.y == 0.0 && abs(so.x) <= 2.0 && bayer4(h.cell) < 0.6) {
			return vec4(P.o, 0.7); // sombra da estaca
		}
	}
	if (warn) {
		return lo_warn(h, P, sd, m, r, tq, u, false);
	}
	float jr = h.rad - lo_jag(a * r);
	if (abs(r - jr) < PX * 0.5 + 0.5 && fract(a * r / 12.0) < 0.6) {
		return vec4(P.m, 0.9);
	}
	if (r > jr + PX) {
		return vec4(0.0);
	}
	float ring_r = h.rad * fract(sq / 0.5);
	if (abs(r - ring_r) < 1.0 && fract((h.cell.x + h.cell.y) / 6.0) < 0.5) {
		return vec4(P.c, 0.9);
	}
	return bayer4(h.cell) < 0.05 ? vec4(P.m, 0.7) : vec4(0.0);
}

// Previsão: relógio de 12 marcas violeta que se apagam no sentido horário (o tempo que falta) e um olho no meio que pisca;
// no golpe, jorro de água em anéis e gotas.
vec4 lo_foresight(Hz h, EPal P, float sd, float m, float r, float a, float tq, float u, float sq, bool warn) {
	float fr = e4_frame(h.tm);
	if (warn) {
		vec2 o = art_off(h.cw, h.o);
		bool shut = mod(fr, 14.0) < 2.0;
		if (abs(o.x) <= 2.0 && abs(o.y) <= 1.0) {
			if (abs(o.x) == 2.0) {
				return o.y == 0.0 ? vec4(P.o, 1.0) : vec4(0.0);
			}
			if (shut) {
				return o.y == 0.0 ? vec4(LO_AV, 1.0) : vec4(0.0);
			}
			return (o.x == 0.0 && o.y == 0.0) ? vec4(P.w, 1.0) : (o.y != 0.0 ? vec4(LO_AV, 1.0) : vec4(P.o, 1.0));
		}
		float rt = r / max(h.rad, 1.0);
		if (rt > 0.66 && rt < 0.82) {
			float at = fract((a + PI * 0.5) / TAU);
			float tick = abs(fract(at * 12.0) - 0.5) / 12.0 * TAU * r;
			if (tick < 1.5) {
				return at >= u ? vec4(LO_AV, 1.0) : vec4(P.d, 0.8);
			}
		}
		if (abs(r - h.rad * 0.45) < 1.0 && fract((a * r - tq * 30.0) / 10.0) < 0.5) {
			return vec4(LO_AV, 0.85);
		}
		return lo_warn(h, P, sd, m, r, tq, u, false);
	}
	float fade = clamp((h.act - sq) / 0.1, 0.0, 1.0);
	vec4 rim = e4_rim(P, sd, h.cell, fade);
	if (rim.a > 0.0 || sd >= 0.0) {
		return rim;
	}
	for (int k = 0; k < 2; k++) {
		if (abs(r - (sq * 420.0 - float(k) * 14.0)) < 1.0 && fract((h.cell.x - h.cell.y) / 6.0) < 0.6) {
			return vec4(k == 0 ? P.w : P.c, 1.0);
		}
	}
	if (r < 6.0 && sq < 0.12) {
		return vec4(P.w, 1.0);
	}
	return lo_grains(h, vec2(r, a * 24.0), vec2(sq * 260.0, 0.0), 0.5 * fade, tq);
}

// Bocejo: bolha que balança em degraus, com brilho e dois "z" subindo; no aviso, a bolha se formando e o rumo.
vec4 lo_yawn(Hz h, EPal P, float r, float tq, float u, float sq, bool warn) {
	float fr = e4_frame(h.tm);
	if (warn) {
		if (lo_route(h.lp, h.rad, u, tq)) {
			return vec4(P.m, 1.0);
		}
		float rb = h.rad * (0.4 + 0.6 * u);
		float sdb = r - rb;
		if (sdb >= -PX && sdb < 0.0 && fract(ang(h.lp) * r / 8.0) < 0.6) {
			return vec4(u > 0.72 && mod(fr, 2.0) < 1.0 ? P.w : P.c, 1.0);
		}
		return sdb >= 0.0 && sdb < PX ? vec4(P.o, 0.8) : vec4(0.0);
	}
	for (int k = 0; k < 2; k++) {
		float ph = mod(fr + float(k) * 6.0, 12.0);
		vec2 zc = h.o + vec2(h.rad * (k == 0 ? 0.7 : 0.2) + ph * 0.6, -h.rad - 4.0 - ph * 1.6);
		if (ph < 10.0 && lo_z(art_off(h.cw, zc))) {
			return vec4(P.w, 1.0);
		}
	}
	float rw = h.rad + PX * mod(floor(fr / 3.0), 2.0);
	float sdb = r - rw;
	if (sdb >= PX) {
		return vec4(0.0);
	}
	if (sdb >= 0.0) {
		return vec4(P.o, 1.0);
	}
	vec2 rel = h.cw - h.o;
	if (sdb >= -PX) {
		return (rel.x + rel.y < 0.0) ? vec4(P.w, 1.0) : vec4(P.c, 1.0);
	}
	vec2 hl = art_off(h.cw, h.o + vec2(-0.45, -0.45) * rw);
	if (hl.x >= 0.0 && hl.x <= 1.0 && hl.y >= 0.0 && hl.y <= 1.0) {
		return vec4(P.w, 1.0);
	}
	if (art_off(h.cw, h.o + vec2(0.3, 0.35) * rw) == vec2(0.0)) {
		return vec4(P.m, 1.0);
	}
	return bayer4(h.cell) < 0.08 ? vec4(P.m, 0.6) : vec4(0.0);
}

// Hidrobomba (empurra): no aviso, setas para fora nos 8 rumos; no golpe, ondas que abrem, gotas para fora e espuma na borda.
vec4 lo_pump(Hz h, EPal P, float sd, float m, float r, float a, float tq, float u, float sq, bool warn) {
	if (warn) {
		float sec = TAU / 8.0;
		float k = floor(a / sec + 0.5);
		float cy = (a - k * sec) * r; // de través
		float cx = r - h.rad * 0.5;
		if (abs(cy) < 9.0 && cx > -10.0 && cx < h.rad * 0.4) {
			if (abs(fract((cx - tq * 40.0) / 14.0) * 14.0 - 7.0 + abs(cy) * 0.7) < 1.0) {
				return vec4(P.c, 1.0);
			}
		}
		return lo_warn(h, P, sd, m, r, tq, u, false);
	}
	float fade = clamp((h.act - sq) / 0.12, 0.0, 1.0);
	vec4 rim = e4_rim(P, sd, h.cell, fade);
	if (rim.a > 0.0 || sd >= 0.0) {
		return rim;
	}
	if (sd > -PX * 3.0 && fract((h.cell.x + h.cell.y) / 5.0) < 0.5) {
		return vec4(P.w, fade); // espuma
	}
	float f = fract((r - sq * 300.0) / 18.0) * 18.0;
	if (f < PX && fract(a * r / 12.0) < 0.7) {
		return vec4(P.c, fade);
	}
	return lo_grains(h, vec2(r, a * 24.0), vec2(sq * 300.0, 0.0), 0.45 * fade, tq);
}

// Beijo Doce: coração violeta com rastro de brilhos em cruz; no aviso, o contorno do coração que pulsa e o rumo.
vec4 lo_kiss(Hz h, EPal P, float tq, float u, float sq, bool warn) {
	float fr = e4_frame(h.tm);
	vec2 o = art_off(h.cw, h.o);
	int hc = lo_heart(o);
	if (warn) {
		if (lo_route(h.lp, h.rad, u, tq)) {
			return vec4(LO_AV, 1.0);
		}
		if (hc == 1) {
			return vec4(mod(fr, 4.0) < 2.0 ? LO_AV : P.o, 1.0);
		}
		return hc > 0 && bayer4(h.cell) < 0.25 + 0.3 * u ? vec4(LO_AV, 0.9) : vec4(0.0);
	}
	if (hc == 5) {
		return vec4(LO_AV, 1.0);
	}
	if (hc > 0) {
		return lo_map(hc, false);
	}
	for (int k = 0; k < 2; k++) {
		vec2 at = h.o - h.ax * (16.0 + 11.0 * float(k)) + h.ay * (mod(fr + float(k) * 3.0, 6.0) < 3.0 ? 3.0 : -3.0);
		vec2 so = art_off(h.cw, at);
		if ((so.x == 0.0 && abs(so.y) <= 1.0) || (so.y == 0.0 && abs(so.x) <= 1.0)) {
			return vec4(so == vec2(0.0) ? P.w : (k == 0 ? LO_AV : P.c), 1.0);
		}
	}
	return vec4(0.0);
}

// Soco de Gelo: no aviso, quatro nós de gelo fecham das diagonais até o centro e a mira acende no fim; no golpe, onda de
// choque e oito pingentes que saltam para fora.
vec4 lo_punch(Hz h, EPal P, float sd, float m, float r, float a, float tq, float u, float sq, bool warn) {
	if (warn) {
		for (int k = 0; k < 4; k++) {
			float an = PI * 0.25 + float(k) * PI * 0.5;
			vec2 at = h.o + vec2(cos(an), sin(an)) * h.rad * (0.8 - 0.65 * u);
			int kn = lo_knuckle(art_off(h.cw, at));
			if (kn > 0) {
				return lo_map(kn, false);
			}
		}
		vec2 o = art_off(h.cw, h.o);
		if (u > 0.7 && ((o.y == 0.0 && abs(o.x) <= 2.0) || (o.x == 0.0 && abs(o.y) <= 2.0)) && o != vec2(0.0)) {
			return vec4(mod(e4_frame(tq), 2.0) < 1.0 ? P.w : P.c, 1.0);
		}
		return lo_warn(h, P, sd, m, r, tq, u, false);
	}
	float fade = clamp((h.act - sq) / 0.12, 0.0, 1.0);
	float sec = TAU / 8.0;
	float k = floor((a - h.seed) / sec + 0.5);
	float an = h.seed + k * sec;
	vec2 dir = vec2(cos(an), sin(an));
	float rr = min(10.0 + sq * 260.0, h.rad - 8.0);
	int ic = lo_icicle(e4_rot_off(h.cw, h.o + dir * rr, dir), sq > h.act - 0.2 ? 1.0 : 0.0);
	if (ic > 0) {
		return lo_map(ic, false);
	}
	vec4 rim = e4_rim(P, sd, h.cell, fade);
	if (rim.a > 0.0 || sd >= 0.0) {
		return rim;
	}
	if (abs(r - sq * 520.0) < PX && fract((h.cell.x + h.cell.y) / 6.0) < 0.6) {
		return vec4(P.w, 1.0);
	}
	return lo_grains(h, vec2(r, a * 24.0), vec2(sq * 320.0, 0.0), 0.35 * fade, tq);
}

// Dança Gélida (braços que giram): no aviso, os braços e a seta do sentido na ponta; no golpe, uma fileira de flocos por
// braço, grãos no lado de trás do giro e a frente clara. Giro que vai inverter (fase 3): a seta pisca em violeta.
vec4 lo_spin(Hz h, EPal P, float sd, float m, float r, float tq, float u, float sq, bool warn) {
	vec2 lp = h.lp;
	float hw = h.rad * 0.5;
	float s = h.spin < 0.0 ? -1.0 : 1.0;
	float fr = e4_frame(h.tm);
	bool flip = h.extra > 1.5;
	if (lo_sweep_arrow(lp, h.len, hw, s, tq)) {
		if (flip && !warn) {
			return vec4(mod(fr, 2.0) < 1.0 ? LO_AV : P.w, 1.0);
		}
		return vec4(warn ? P.c : P.w, 1.0);
	}
	if (warn) {
		return lo_warn(h, P, sd, m, r, tq, u, false);
	}
	float fade = clamp((h.act - sq) / 0.2, 0.0, 1.0);
	float xk = floor(lp.x / 14.0 + 0.5) * 14.0;
	if (xk >= 8.0 && xk <= h.len - 6.0) {
		int f = lo_flake(art_off(h.cw, h.o + h.ax * xk));
		if (f > 0) {
			return lo_map(f, false);
		}
	}
	vec4 rim = e4_rim(P, sd, h.cell, fade);
	if (rim.a > 0.0 || sd >= 0.0) {
		return rim;
	}
	float side = lp.y * s;
	if (side > hw - PX * 1.5 && fract((lp.x - sq * 200.0) / 10.0) < 0.6) {
		return vec4(P.w, 1.0); // frente do giro
	}
	if (side < 0.0) {
		return lo_grains(h, lp, vec2(sq * 120.0, 0.0), 0.5 * fade * (1.0 + side / max(hw, 1.0)), tq);
	}
	return vec4(0.0);
}

// Surfar (parede de onda que anda em +y): crista de espuma em degraus na frente, linhas de onda tracejadas por baixo,
// borrifo atrás e o vão (fim de cada segmento) marcado por gotas que caem e um fio verde da aurora. No aviso, setas para
// a frente e as mesmas marcas do vão.
vec4 lo_surf(Hz h, EPal P, float sd, float m, float r, float tq, float u, float sq, bool warn) {
	vec2 lp = h.lp;
	float hw = h.rad * 0.5;
	float fr = e4_frame(h.tm);
	float dx = lp.x < 0.0 ? -lp.x : lp.x - h.len;
	if (dx > 0.0 && abs(lp.y) < hw) {
		if (abs(dx - (hw + 4.0)) < 1.0 && fract((lp.y + tq * 24.0) / 8.0) < 0.5) {
			return vec4(LO_AG, 1.0);
		}
		for (int k = 0; k < 2; k++) {
			float col = hw * 0.35 + float(k) * hw * 0.45;
			float dy = mod(lp.y + hw + fr * PX * 2.0 + float(k) * 13.0, 22.0);
			if (abs(dx - col) < 1.0 && dy < 4.0) {
				return vec4(dy < 2.0 ? P.w : P.c, 1.0);
			}
		}
	}
	if (warn) {
		float cx = mod(lp.x, 40.0) - 20.0;
		if (sd < -PX && abs(cx) < 14.0 && abs(fract((lp.y - tq * 60.0) / 16.0) * 16.0 - 8.0 - abs(cx) * 0.5) < 1.0) {
			return vec4(P.c, 1.0);
		}
		return lo_warn(h, P, sd, m, r, tq, u, false);
	}
	vec4 rim = e4_rim(P, sd, h.cell, 1.0);
	if (rim.a > 0.0 || sd >= 0.0) {
		return rim;
	}
	float stp = floor(mod(lp.x + fr * PX, 24.0) / 8.0);
	float crest = hw - PX * (1.0 + stp);
	float d = crest - lp.y; // > 0 abaixo da crista
	if (d >= 0.0 && d < PX) {
		return vec4(P.w, 1.0);
	}
	if (d >= PX && d < PX * 2.0) {
		return bayer4(h.cell) < 0.85 ? vec4(P.c, 1.0) : vec4(0.0);
	}
	if (d < 0.0) {
		return vec4(0.0);
	}
	if (lp.y > -hw * 0.2) {
		float row = floor(d / PX);
		if (mod(row, 3.0) == 0.0 && fract((lp.x + fr * PX * (mod(row, 2.0) == 0.0 ? 2.0 : -2.0)) / 20.0) < 0.7) {
			return vec4(mod(row, 6.0) == 0.0 ? P.c : P.m, 1.0);
		}
		return vec4(0.0);
	}
	return grain(lp, vec2(0.0, -sq * 60.0), 0.35 * (1.0 + lp.y / hw), 9.0, false, tq) > 0.0 ? vec4(P.m, 0.9) : vec4(0.0);
}

// Pancada (salto): no aviso, a sombra pontilhada que cresce e marcas de impacto na borda; no golpe, trincas que abrem,
// anel de neve e flocos.
vec4 lo_slam(Hz h, EPal P, float sd, float m, float r, float a, float tq, float u, float sq, bool warn) {
	vec2 lp = h.lp;
	if (warn) {
		float rs = h.rad * (0.3 + 0.6 * u);
		float e = length(lp * vec2(1.0, 1.6));
		if (abs(e - rs) < 1.2 && fract(a * r / 8.0) < 0.6) {
			return vec4(P.o, 0.9);
		}
		if (e < rs && bayer4(h.cell) < 0.3 + 0.25 * u) {
			return vec4(P.o, 0.75);
		}
		float sec = TAU / 8.0;
		float tk = abs(a - floor(a / sec + 0.5) * sec) * r;
		if (tk < 1.0 && r > h.rad - 12.0 && r < h.rad - 4.0) {
			return vec4(P.c, 1.0);
		}
		return lo_warn(h, P, sd, m, r, tq, u, false);
	}
	float fade = clamp((h.act - sq) / 0.12, 0.0, 1.0);
	vec4 rim = e4_rim(P, sd, h.cell, fade);
	if (rim.a > 0.0 || sd >= 0.0) {
		return rim;
	}
	if (r < h.rad * min(1.0, sq * 8.0) && cracks(h.rel, 26.0, h.seed) < 1.3) {
		return vec4(P.o, 0.9);
	}
	if (abs(r - sq * 400.0) < 4.0) {
		return grain(h.lp, vec2(0.0), 0.8, 3.0, false, tq) > 0.0 ? vec4(P.w, 1.0) : vec4(0.0);
	}
	vec4 c = e4_cell(h, h.o, vec2(1.0, 0.0), vec2(0.0, 1.0), vec2(0.0, -sq * 60.0), 16.0, 0.5 * fade, 13.0, tq, 1.0);
	if (c.w >= 0.0) {
		int f = lo_flake(art_off(h.cw, c.xy));
		if (f > 0) {
			return lo_map(f, false);
		}
	}
	return vec4(0.0);
}

// Zero Absoluto (setor): no aviso, a geada se ramifica do centro até a frente do tempo, com flocos ralos; no golpe,
// raios de gelo saindo do centro, flocos e grãos.
vec4 lo_sheer(Hz h, EPal P, float sd, float m, float r, float a, float tq, float u, float sq, bool warn) {
	if (warn) {
		vec4 acc = lo_warn(h, P, sd, m, r, tq, u, false);
		if (acc.a > 0.0 || sd >= 0.0) {
			return acc;
		}
		if (r < h.reach * u) {
			if (cracks(h.rel, 46.0, 3.0) < 1.0 && fract((h.cell.x + h.cell.y) / 6.0) < 0.67) {
				return vec4(P.m, 0.85);
			}
			vec4 c = e4_cell(h, h.o, vec2(1.0, 0.0), vec2(0.0, 1.0), vec2(0.0, tq * 8.0), 22.0, 0.22, 17.0, tq, 0.8);
			if (c.w >= 0.0) {
				int f = lo_flake(art_off(h.cw, c.xy));
				if (f > 0) {
					return lo_map(f, true);
				}
			}
		}
		return acc;
	}
	float fade = clamp((h.act - sq) / 0.14, 0.0, 1.0);
	vec4 rim = e4_rim(P, sd, h.cell, fade);
	if (rim.a > 0.0 || sd >= 0.0) {
		return rim;
	}
	float step_a = 0.11;
	float k = floor(a / step_a + 0.5);
	float perp = abs(a - k * step_a) * r;
	if (perp < 1.0 && r > 10.0 && r < h.reach * min(1.0, sq * 5.0) && fract((r - sq * 200.0) / 16.0) < 0.6) {
		return vec4(h21(vec2(k, 2.0)) > 0.5 ? P.w : P.c, 1.0);
	}
	vec4 c = e4_cell(h, h.o, vec2(1.0, 0.0), vec2(0.0, 1.0), vec2(0.0, sq * 30.0), 16.0, 0.5 * fade, 19.0, tq, 1.0);
	if (c.w >= 0.0) {
		int f = lo_flake(art_off(h.cw, c.xy));
		if (f > 0) {
			return lo_map(f, false);
		}
	}
	return lo_grains(h, h.lp, vec2(sq * 200.0, 0.0), 0.25 * fade, tq);
}

// Raio Confuso: orbe com espiral de duas cores da aurora que gira, miolo claro e rastro alternado.
vec4 lo_confuse(Hz h, EPal P, float r, float a, float tq, float u, float sq, bool warn) {
	float fr = e4_frame(h.tm);
	if (warn) {
		if (lo_route(h.lp, h.rad, u, tq)) {
			return vec4(LO_AG, 1.0);
		}
		float rb = h.rad * (0.4 + 0.6 * u);
		if (abs(r - rb) < 1.0) {
			return vec4(fract(a / TAU * 6.0 + fr * 0.1) < 0.5 ? LO_AG : LO_AV, 1.0);
		}
		return vec4(0.0);
	}
	float sdb = r - h.rad;
	if (sdb >= 0.0 && sdb < PX) {
		return vec4(P.o, 1.0);
	}
	if (sdb < 0.0) {
		if (r < PX * 1.5) {
			return vec4(P.w, 1.0);
		}
		float s = fract(a / TAU * 2.0 + r * 0.06 - fr * 0.12);
		if (s < 0.25) {
			return vec4(LO_AG, 1.0);
		}
		if (s > 0.5 && s < 0.75) {
			return vec4(LO_AV, 1.0);
		}
		return vec4(0.0);
	}
	vec2 lp = h.lp;
	if (lp.x < -h.rad && lp.x > -h.rad - 30.0 && abs(lp.y) < 3.0) {
		float cx = floor((-lp.x - h.rad) / 6.0);
		vec2 dc = vec2(fract((-lp.x - h.rad) / 6.0) * 6.0 - 3.0, lp.y);
		if (abs(dc.x) < 1.0 && abs(dc.y) < 1.0 + PX * 0.5 * step(cx, 1.0)) {
			return vec4(mod(cx + fr, 2.0) < 1.0 ? LO_AG : LO_AV, 1.0);
		}
	}
	return vec4(0.0);
}

vec4 e4_lorelei(Hz h, int n) {
	EPal P = lo_pal();
	float tq = e4_q(h.tm);
	bool warn = h.tm < h.tele;
	float sq = max(tq - h.tele, 0.0);
	float u = clamp(tq / max(h.tele, 0.01), 0.0, 1.0);
	float r = length(h.lp);
	float a = ang(h.lp);
	float sd = hz_sd(h, h.lp);
	float m;
	if (h.kind == K_LINE) {
		m = h.lp.x;
	} else if (h.kind == K_CONE) {
		m = abs(a) < h.rad - 0.04 ? a * h.reach : r;
	} else {
		m = a * r;
	}
	if (n == L_AURORA) {
		return lo_aurora(h, P, sd, m, r, tq, u, sq, warn);
	}
	if (n == L_PATCH) {
		return warn ? vec4(0.0) : lo_patch(h, P, r, a, sq);
	}
	if (n == L_HAIL) {
		return lo_hail(h, P, sd, m, r, a, tq, u, sq, warn);
	}
	if (n == L_WAVE) {
		return lo_wave(h, P, sd, m, r, a, tq, u, sq, warn);
	}
	if (n == L_SPIKES) {
		return lo_spikes(h, P, r, tq, u, sq, warn);
	}
	if (n == L_SPEAR) {
		return lo_spear(h, P, sd, m, r, tq, u, sq, warn);
	}
	if (n == L_STAKES) {
		return lo_stakes(h, P, sd, m, r, a, tq, u, sq, warn);
	}
	if (n == L_FORESIGHT) {
		return lo_foresight(h, P, sd, m, r, a, tq, u, sq, warn);
	}
	if (n == L_YAWN) {
		return lo_yawn(h, P, r, tq, u, sq, warn);
	}
	if (n == L_PUMP) {
		return lo_pump(h, P, sd, m, r, a, tq, u, sq, warn);
	}
	if (n == L_KISS) {
		return lo_kiss(h, P, tq, u, sq, warn);
	}
	if (n == L_PUNCH) {
		return lo_punch(h, P, sd, m, r, a, tq, u, sq, warn);
	}
	if (n == L_SPIN) {
		return lo_spin(h, P, sd, m, r, tq, u, sq, warn);
	}
	if (n == L_SURF) {
		return lo_surf(h, P, sd, m, r, tq, u, sq, warn);
	}
	if (n == L_SLAM) {
		return lo_slam(h, P, sd, m, r, a, tq, u, sq, warn);
	}
	if (n == L_SHEER) {
		return lo_sheer(h, P, sd, m, r, a, tq, u, sq, warn);
	}
	if (n == L_CONFUSE) {
		return lo_confuse(h, P, r, a, tq, u, sq, warn);
	}
	return sk_basic(h);
}
