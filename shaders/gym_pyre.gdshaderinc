// Desenhos dos golpes do motor comum na luta final da Estrada Vitória (S4g), no método da Liga: cada golpe é um desenho que se
// reconhece, em três tempos (aviso, golpe, eco), na grade de arte (PX = 2), a 12 quadros por segundo, com o contorno exato
// da área que fere. A ordem ZM_* é a de GymMon.E4_SKINS[GymMon.PYRE].
//   Voo Rasante        — a pista é uma fila de Moltres que acendem um depois do outro; no voo, a proa de ar no bico e as duas
//                        esteiras brancas das pontas das asas;
//   Golpe de Ar        — meias-luas de vento, brancas, em fila; ficam os talhos na pedra;
//   Mergulho em Brasa  — a sombra dele cresce; ele desce de bico em chamas; ficam as penas cravadas em roda e as asas queimadas;
//   Onda de Calor      — uma vaga que se enrola para fora, com o calor tremendo atrás; a brecha tem divisas verde-menta;
//   Chuva de Brasas    — carvões rachados de luz que caem rodando e estouram.

const int ZM_PASS = 0;
const int ZM_SLASH = 1;
const int ZM_DIVE = 2;
const int ZM_WAVE = 3;
const int ZM_COAL = 4;

EPal pm_pal() {
	EPal P;
	P.o = PM_RAMP[PR_WARN * 6];
	P.d = PM_RAMP[PR_WARN * 6 + 1];
	P.m = vec3(0.80, 0.18, 0.44);
	P.c = PM_RAMP[PR_WARN * 6 + 2];
	P.w = PM_RAMP[PR_WARN * 6 + 4];
	P.a1 = PM_RAMP[PR_FIRE * 6 + 4];
	P.a2 = PM_SAFE;
	return P;
}

vec4 pm_put(Hz h, vec2 c, vec2 dir, int id, int rp, int mode) {
	return pm_ink(h.cell, e4_spr_raw(h, c, dir, id, false), rp, mode);
}

vec2 pm_snap(vec2 p) {
	return floor(p / PX) * PX;
}

vec2 pm_w(Hz h, vec2 l) {
	return h.o + h.ax * l.x + h.ay * l.y;
}

bool pm_hot(BC b) {
	return b.u > 0.72 && mod(b.fr, 2.0) < 1.0;
}

// O motivo mais perto entre `n` iguais num círculo, apontado para fora.
vec4 pm_around(Hz h, vec2 c, float n, float a0, float r, int id, int rp, int mode) {
	float sec = TAU / n;
	float an = a0 + floor((ang(h.cw - c) - a0) / sec + 0.5) * sec;
	vec2 dir = vec2(cos(an), sin(an));
	return pm_put(h, pm_snap(c + dir * r), dir, id, rp, mode);
}

vec4 pm_base(Hz h, EPal P, BC b, bool locked) {
	if (b.warn) {
		return e4_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, locked, 0.0);
	}
	return b.live ? e4_rim(P, b.sd, h.cell, 1.0) : vec4(0.0);
}

// Pista do voo (linha de dano 0; quem fere é o corpo, que tem a largura dela).
vec4 zm_pass(Hz h, EPal P, BC b) {
	vec2 lp = h.lp;
	float hw = h.rad * 0.5;
	if (b.warn) {
		// a pista de pouso: o Moltres visto de cima em cada parada, e a luz corre do corpo para a ponta
		const float STEP = 132.0;
		float n = max(1.0, floor(h.len / STEP));
		float k = clamp(floor(lp.x / STEP), 0.0, n - 1.0);
		bool lit = mod(b.fr - k * 1.0, max(n, 3.0)) < 1.0 || pm_hot(b);
		if (k <= n * b.u * 2.2) {
			vec4 g = pm_put(h, pm_snap(pm_w(h, vec2((k + 0.5) * STEP + 14.0, 0.0))), h.ax, PM_BIRD0 + int(mod(b.fr * 0.5 + k, 2.0)), PR_WARN, lit ? 0 : 1);
			if (g.a > 0.0) {
				return g;
			}
		}
		return pm_base(h, P, b, false);
	}
	float front = h.len * clamp((h.tm - h.tele) / max(h.act, 0.01), 0.0, 1.0);
	float q = max(b.aft, 0.0) / 0.45;
	if (b.live) {
		vec4 g = pm_put(h, pm_snap(pm_w(h, vec2(front + hw * 0.55 + mod(b.fr, 2.0) * 4.0, 0.0))), h.ax, PM_BOW0 + int(mod(b.fr, 2.0)), PR_WIND, 0);
		if (g.a > 0.0) {
			return g;
		}
	}
	// as duas esteiras das pontas das asas: torcem, afinam para trás e se rasgam
	float d = front - lp.x;
	if (d > -10.0 && lp.x > -20.0 && d < 330.0) {
		float o = floor(lp.x / PX);
		float side = lp.y > 0.0 ? 1.0 : -1.0;
		float mid = hw * 0.9 + floor(sin(o * 0.16 - b.fr * 0.9 + side) * (1.0 + d / 110.0)) * PX;
		float w = floor(mix(4.0, 0.6, clamp(d / 330.0 + q * 0.6, 0.0, 1.0)) + 0.5);
		float ay = floor((abs(lp.y) - mid) / PX);
		if (abs(ay) <= w && h21(vec2(floor(o / 9.0), side)) > d / 380.0 + q * 0.8 - 0.1) {
			return vec4(abs(ay) >= w ? PM_RAMP[PR_WIND * 6] : (ay < 0.0 ? PM_RAMP[PR_WIND * 6 + 4] : PM_RAMP[PR_WIND * 6 + 2]), 1.0);
		}
	}
	// penas que se soltam
	float kk = floor(lp.x / 96.0);
	float cx = (kk + 0.5) * 96.0;
	float age = (front - cx) / max(h.len, 1.0) * h.act + max(b.aft, 0.0);
	if (front > cx && cx > 0.0 && cx < h.len && age < 0.9) {
		float sd = mod(kk, 2.0) < 1.0 ? -1.0 : 1.0;
		float sway = sin(age * 9.0 + kk);
		vec4 z = pm_put(h, pm_snap(pm_w(h, vec2(cx, sd * hw * 0.4)) + vec2(sway * 12.0, age * 30.0 - 24.0)), normalize(vec2(1.0, sway * 0.8)), PM_PLUME + (sway > 0.2 ? 1 : 0), PR_FIRE, 0);
		if (z.a > 0.0 && bayer4(h.cell) > q - 0.3) {
			return z;
		}
	}
	return pm_base(h, P, b, false);
}

vec4 zm_slash(Hz h, EPal P, BC b) {
	const float STEP = 72.0;
	vec2 lp = h.lp;
	if (abs(lp.y) > 44.0) {
		return vec4(0.0);
	}
	float n = floor(h.len / STEP);
	if (b.warn) {
		// a lâmina de verdade recua na asa, girando até apontar
		float pull = floor(b.u * 4.0);
		float turn = (3.0 - min(pull, 3.0)) * -0.7;
		vec4 g = pm_put(h, pm_snap(pm_w(h, vec2(104.0 - pull * 6.0 + (pm_hot(b) ? 4.0 : 0.0), 0.0))), h.ax * cos(turn) + h.ay * sin(turn), PM_BLADE, PR_WIND, b.u < 0.15 ? 1 : 0);
		if (g.a > 0.0) {
			return g;
		}
		float k = floor(lp.x / STEP);
		float cx = (k + 0.5) * STEP;
		if (k > 1.0 && k < n && cx < h.len * b.u * 1.7) {
			// o caminho dela: o fio de cada corte que vem
			vec4 z = pm_put(h, pm_snap(pm_w(h, vec2(cx, 0.0))), h.ax, PM_BLADE, PR_WARN, mod(b.fr - k, 4.0) < 1.0 || pm_hot(b) ? 0 : 1);
			if (z.a > 0.0) {
				return z;
			}
		}
		return pm_base(h, P, b, false);
	}
	if (b.live) {
		float run = b.f * 26.0;
		float k = floor((lp.x - run) / STEP + 0.5);
		float cx = k * STEP + run;
		if (cx > 16.0 && cx < h.len + 8.0) {
			vec4 g = pm_put(h, pm_snap(pm_w(h, vec2(cx, 0.0))), h.ax, PM_BLADE, PR_WIND, b.f < 1.0 ? 2 : 0);
			if (g.a > 0.0) {
				return g;
			}
		}
		float ay = floor(lp.y / PX);
		if (b.sd < 0.0 && lp.x > 0.0 && mod(ay + 40.0, 5.0) < 1.0 && mod(floor(lp.x / PX) + ay * 9.0 - b.f * 16.0, 36.0) < 15.0) {
			return vec4(PM_RAMP[PR_WIND * 6 + 2], 1.0);
		}
		return pm_base(h, P, b, false);
	}
	float q = b.aft / 0.45;
	float k = clamp(floor(lp.x / 88.0), 0.0, floor(h.len / 88.0) - 1.0);
	float tilt = (h21(vec2(k, 4.0)) - 0.5) * 0.7;
	vec4 g = pm_put(h, pm_snap(pm_w(h, vec2((k + 0.5) * 88.0, (h21(vec2(k, 7.0)) - 0.5) * 18.0))), h.ax * cos(tilt) + h.ay * sin(tilt), PM_CUT, PR_WIND, 0);
	return g.a > 0.0 && bayer4(h.cell) > q * 1.2 - 0.3 ? g : vec4(0.0);
}

vec4 zm_dive(Hz h, EPal P, BC b) {
	vec2 c = pm_snap(h.o);
	vec2 down = vec2(0.0, 1.0);
	if (b.warn) {
		bool locked = h.lock_t > 0.0 && h.tm >= h.tele - h.lock_t;
		if (locked) {
			// ele vem: de bico, em chamas, em quatro degraus que aceleram
			float v = floor(clamp((h.tm - h.tele + h.lock_t) / h.lock_t, 0.0, 0.99) * 5.0) / 5.0;
			vec2 at = pm_snap(c - vec2(0.0, 24.0 + 330.0 * (1.0 - v * sqrt(v)) - 40.0 * v));
			vec4 g = pm_put(h, at, down, PM_DIVER, PR_FIRE, 0);
			if (g.a > 0.0) {
				return g;
			}
			g = pm_put(h, at - vec2(0.0, 76.0), down, PM_COMET0 + int(mod(b.fr, 2.0)), PR_FIRE, 0);
			if (g.a > 0.0) {
				return g;
			}
		}
		if (b.r < 112.0) {
			float grow = floor(b.u * 5.0) / 5.0;
			Hz q = h;
			q.cw = c + (h.cw - c) / mix(0.45, 1.25, grow);
			int ix = e4_spr_raw(q, c, down, PM_BIRD0 + int(mod(floor(b.fr * 0.5), 2.0)), false);
			if (ix == 1) {
				return vec4(pm_hot(b) || locked ? P.w : P.c, 1.0);
			}
			if (ix > 0) {
				return bayer4(h.cell) < 0.5 + 0.5 * b.u ? vec4(0.03, 0.02, 0.05, 0.88) : vec4(0.0);
			}
		}
		return pm_base(h, P, b, locked);
	}
	float q = max(b.aft, 0.0) / 0.45;
	// penas cravadas em roda, da batida até o fim do eco
	float out_r = b.live ? min(44.0 + b.f * 14.0, 70.0) : 70.0;
	vec4 g = pm_around(h, c, 10.0, 0.31, out_r, b.live && b.f < 1.0 ? PM_PLUME + 1 : PM_PLUME, PR_FIRE, b.live && b.f < 1.0 ? 2 : 0);
	if (g.a > 0.0 && bayer4(h.cell) > q * 1.4 - 0.45) {
		return g;
	}
	if (b.live && b.f < 2.0) {
		g = pm_put(h, c, vec2(1.0, 0.0), b.f < 1.0 ? PM_POW + 1 : PM_POW + 4, PR_FIRE, b.f < 1.0 ? 2 : 0);
		if (g.a > 0.0) {
			return g;
		}
	}
	// as asas dele queimadas na pedra
	float side = h.rel.x < 0.0 ? -1.0 : 1.0;
	int ix = side < 0.0 ? e4_spr_raw(h, c + vec2(-40.0, 4.0), vec2(1.0, 0.0), PM_WINGMARK, false) : e4_spr_raw(h, c + vec2(40.0, 4.0), vec2(-1.0, 0.0), PM_WINGMARK, true);
	if (ix > 0 && bayer4(h.cell) > q * 1.4 - 0.45) {
		return pm_ink(h.cell, ix, PR_COAL, 0);
	}
	if (!b.live) {
		g = pm_put(h, pm_snap(c + vec2(side * (52.0 + 26.0 * q), 20.0 - 40.0 * q)), vec2(1.0, 0.0), PM_SMOKE0 + int(min(2.0, floor(q * 3.0))), PR_SMOKE, 0);
		if (g.a > 0.0) {
			return g;
		}
	}
	return pm_base(h, P, b, false);
}

vec4 zm_wave(Hz h, EPal P, BC b) {
	float half_t = h.thick * 0.5;
	if (b.aft < 0.0 && h.lp.x > 52.0 && h.lp.x < h.reach + half_t) {
		float ox = floor(h.lp.x / PX);
		float oy = abs(floor(h.lp.y / PX + 0.5));
		float w = mod(ox + oy - b.fr * 2.0, 20.0);
		if (oy <= 9.0 && w < 5.0) {
			return vec4(w < 1.0 || w >= 4.0 ? PM_SAFE_INK : (w < 2.0 ? PM_SAFE_L : PM_SAFE), 1.0);
		}
	}
	float at = b.warn ? 50.0 + 8.0 * floor(b.u * 4.0) : (b.live ? h.len : h.reach);
	float n = max(8.0, floor(TAU * at / 31.0));
	float sec = TAU / n;
	float kk = floor(b.a / sec);
	float an = (kk + 0.5) * sec;
	bool in_gap = abs(an) < h.extra + 11.0 / max(at, 1.0);
	vec2 dir = h.ax * cos(an) + h.ay * sin(an);
	int id = PM_SURGE0 + int(mod(kk + floor(b.fr * 0.5), 2.0));
	if (b.warn) {
		// a vaga se arma em volta dele, e o calor treme até onde ela vai chegar
		if (b.r < 118.0 && !in_gap && fract(kk * 0.381) < b.u * 1.6) {
			vec4 g = pm_put(h, pm_snap(h.o + dir * at), dir, id, PR_SURGE, pm_hot(b) ? 2 : (b.u < 0.3 ? 1 : 0));
			if (g.a > 0.0) {
				return g;
			}
		}
		if (abs(b.a) < h.extra) {
			return vec4(0.0);
		}
		float ringn = floor((b.r - 110.0) / 78.0);
		float rr = 110.0 + (ringn + 0.5) * 78.0;
		if (ringn >= 0.0 && rr < 110.0 + (h.reach - 110.0) * b.u * 1.3 && rr < h.reach - 10.0) {
			float m = floor(TAU * rr / 92.0);
			float s2 = TAU / m;
			float a2 = (floor(b.a / s2 - mod(ringn, 2.0) * 0.5) + 0.5 + mod(ringn, 2.0) * 0.5) * s2;
			if (abs(a2) > h.extra + 0.1) {
				vec4 z = pm_put(h, pm_snap(h.o + (h.ax * cos(a2) + h.ay * sin(a2)) * rr - vec2(0.0, mod(b.fr, 3.0) * 2.0)), vec2(0.0, -1.0), PM_SHIMMER0 + int(mod(b.fr * 0.5 + ringn, 2.0)), PR_WARN, 0);
				if (z.a > 0.0) {
					return z;
				}
			}
		}
		float rim = b.r - h.reach - half_t;
		if (rim >= -PX * 2.0 && rim < PX && fract(b.a * h.reach / 26.0) < 0.62) {
			return vec4(rim < 0.0 ? (pm_hot(b) ? P.w : P.c) : P.o, 1.0);
		}
		return vec4(0.0);
	}
	if (b.aft >= 0.0) {
		float q = b.aft / 0.45;
		if (in_gap || abs(b.r - h.reach) > 44.0 || bayer4(h.cell) < q * 1.2 - 0.1) {
			return vec4(0.0);
		}
		return pm_put(h, pm_snap(h.o + dir * (h.reach - 4.0)), dir, id, PR_SURGE, 0);
	}
	if (abs(b.a) < h.extra) {
		return vec4(0.0);
	}
	vec4 g = in_gap ? vec4(0.0) : pm_put(h, pm_snap(h.o + dir * (h.len + (mod(kk + b.fr, 2.0) < 1.0 ? 2.0 : 0.0))), dir, id, PR_SURGE, b.f < 1.0 ? 2 : 0);
	if (g.a > 0.0) {
		return g;
	}
	float dr = b.r - h.len;
	if (dr < half_t && dr > -half_t) {
		// a base da vaga, fechada de beira a beira
		float v = h21(floor(h.cell / vec2(3.0, 2.0)) + b.fr);
		return vec4(PM_RAMP[PR_SURGE * 6 + (v < 0.25 ? 2 : (v < 0.7 ? 1 : 0))], 1.0);
	}
	if (dr <= -half_t && dr > -half_t - 58.0) {
		// o ar que treme atrás dela: riscos ondulados em arco, cada vez mais ralos
		float o = floor((dr + half_t) / PX + sin(b.a * h.len / 9.0 + b.fr) * 1.6);
		if (mod(-o, 7.0) < 1.0 && bayer4(h.cell) > (-dr - half_t) / 58.0) {
			return vec4(PM_RAMP[PR_SURGE * 6 + 5], 1.0);
		}
	}
	return b.sd >= 0.0 && b.sd < PX && fract((h.cell.x + h.cell.y) / 6.0) < 0.6 ? vec4(PM_RAMP[PR_SURGE * 6], 1.0) : vec4(0.0);
}

vec4 zm_coal(Hz h, EPal P, BC b) {
	vec2 c = pm_snap(h.o);
	vec2 up = vec2(1.0, 0.0);
	int lump = PM_COAL0 + int(mod(floor(h.seed * 7.0), 2.0));
	if (b.warn) {
		float fall = floor(b.u * b.u * 9.0) / 9.0;
		float hgt = mix(240.0, 34.0, fall);
		float turn = floor(b.fr * 0.5) * 0.785;
		vec4 g = pm_put(h, pm_snap(c - vec2(0.0, hgt)), vec2(cos(turn), sin(turn)), lump, PR_COAL, pm_hot(b) ? 2 : 0);
		if (g.a > 0.0) {
			return g;
		}
		// a fumaça que ele larga no caminho e as fagulhas
		float k = floor((-h.rel.y - hgt - 20.0) / 32.0);
		if (k >= 0.0 && k < 3.0) {
			g = pm_put(h, pm_snap(c - vec2((mod(k + b.fr, 2.0) - 0.5) * 10.0, hgt + 38.0 + k * 32.0)), up, PM_SMOKE0 + int(k), PR_SMOKE, 0);
			if (g.a > 0.0) {
				return g;
			}
		}
		float s = (0.35 + 0.65 * fall) * 32.0;
		float e = length(h.rel / vec2(1.0, 0.62));
		if (e < s) {
			return bayer4(h.cell) < 0.4 + 0.6 * b.u ? vec4(0.03, 0.02, 0.05, 0.88) : vec4(0.0);
		}
		if (e < s + 3.0) {
			return vec4(pm_hot(b) ? P.w : P.c, 1.0);
		}
		return pm_base(h, P, b, false);
	}
	float q = max(b.aft, 0.0) / 0.45;
	float age = b.live ? b.sq : h.act + b.aft;
	if (b.live && b.f < 1.0) {
		vec4 g = pm_put(h, c - vec2(0.0, 10.0), up, lump, PR_COAL, 2);
		if (g.a > 0.0) {
			return g;
		}
	}
	// estoura em cacos que saltam em arco e esfriam
	int rp = b.live ? PR_FIRE : PR_COAL;
	vec4 k = pm_around(h, c - vec2(0.0, sin(min(age / 0.5, 1.0) * PI) * 28.0), 6.0, h.seed, min(14.0 + age * 110.0, h.rad - 8.0), PM_CINDER, PR_COAL, 0);
	if (k.a == 0.0) {
		k = pm_around(h, c - vec2(0.0, sin(min(age / 0.35, 1.0) * PI) * 12.0), 7.0, h.seed + 0.5, min(12.0 + age * 170.0, h.rad - 2.0), b.live ? PM_SPARK : PM_CINDER_S, rp, 0);
	}
	if (k.a > 0.0 && bayer4(h.cell) > q * 1.2 - 0.3) {
		return k;
	}
	if (b.live) {
		vec4 p = pm_put(h, c, up, b.f < 2.0 ? PM_POW + 1 : PM_POW + 4, PR_FIRE, 0);
		if (p.a > 0.0) {
			return p;
		}
	}
	// a pedra tisnada
	float e = length(h.rel / vec2(1.0, 0.66)) + (h21(floor(h.cell / 3.0)) - 0.5) * 10.0;
	if (e < 26.0 && bayer4(h.cell) > q * 1.1 - 0.2 && bayer2(h.cell) < 0.8) {
		return vec4(e < 14.0 && h21(h.cell) < 0.2 * (1.0 - q) ? PM_RAMP[PR_COAL * 6 + 5] : PM_RAMP[PR_COAL * 6], 1.0);
	}
	return pm_base(h, P, b, false);
}

vec4 gym_pyre(Hz h, int n) {
	float r = length(h.lp);
	if (n == ZM_WAVE) {
		// o quad do anel cobre quase a tela: teste só com o raio antes de ângulo e distância
		float half_t = h.thick * 0.5;
		bool way = h.lp.x > 0.0 && abs(h.lp.y) < 22.0;
		if (!way && h.tm >= h.tele && h.tm < h.tele + h.act && abs(r - h.len + 24.0) > half_t + 40.0) {
			return vec4(0.0);
		}
		if (r > h.reach + half_t + 34.0) {
			return vec4(0.0);
		}
	}
	EPal P = pm_pal();
	BC b = e4_bc(h, r);
	if (n == ZM_PASS) {
		return zm_pass(h, P, b);
	}
	if (n == ZM_SLASH) {
		return zm_slash(h, P, b);
	}
	if (n == ZM_DIVE) {
		return zm_dive(h, P, b);
	}
	if (n == ZM_WAVE) {
		return zm_wave(h, P, b);
	}
	return zm_coal(h, P, b);
}
