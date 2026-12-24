// Desenhos dos golpes do motor comum na luta final da Usina (S1g), no método da Liga: cada golpe é um desenho que se
// reconhece, em três tempos (aviso, golpe, eco), na grade de arte (PX = 2), a 12 quadros por segundo, com o contorno exato
// da área que fere. A ordem ZP_* é a de GymMon.E4_SKINS[GymMon.PLANT].
//   Mergulho Trovão — a sombra de ave de rapina cresce no chão; três talhos de garra e o raio que desce com ela;
//   Bico Broca      — a broca de aço gira pela pista, arranca aparas e deixa o sulco em espiral;
//   Raio            — uma lança de luz com farpas para trás (a pena elétrica), que enche a faixa;
//   Descarga        — leque de penas elétricas que se abre e parte em roda; a saída é verde-água;
//   Trovão          — o raio-lâmina, maciço, cai do alto e crava na chapa.

const int ZP_DIVE = 0;
const int ZP_DRILL = 1;
const int ZP_BEAM = 2;
const int ZP_NOVA = 3;
const int ZP_THUNDER = 4;

vec2 zp_w(Hz h, vec2 l) {
	return h.o + h.ax * l.x + h.ay * l.y;
}

bool zp_hot(BC b) {
	return b.u > 0.72 && mod(b.fr, 2.0) < 1.0;
}

bool zp_locked(Hz h) {
	return h.lock_t > 0.0 && h.tm >= h.tele - h.lock_t;
}

// Contorno exato: no aviso, traços de cobre com a frente do tempo; no golpe, o tracejado; no eco, nada.
vec4 zp_base(Hz h, EPal P, BC b, bool locked) {
	if (b.warn) {
		return e4_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, locked, 0.0);
	}
	return b.live ? e4_rim(P, b.sd, h.cell, 1.0) : vec4(0.0);
}

// Estrela de impacto (as células do Bruno), `sq` s depois da batida.
vec4 zp_pow(Hz h, vec2 c, float sq) {
	float f = floor(sq * E4_FPS + 0.001);
	if (sq < 0.0 || f > 4.0) {
		return vec4(0.0);
	}
	return pv_put(h, c, vec2(1.0, 0.0), f < 3.0 ? 8 : 11, PR_VOLT, f < 1.0 ? 2 : 0);
}

vec4 zp_dive(Hz h, EPal P, BC b) {
	vec2 c = pv_snap(h.o);
	if (b.warn) {
		bool locked = zp_locked(h);
		// as garras avisam onde vão bater
		if (locked) {
			vec4 g = pv_put(h, c, normalize(vec2(1.0, 0.5)), PV_GASH, PR_COPPER, mod(b.fr, 2.0) < 1.0 ? 2 : 0);
			if (g.a > 0.0) {
				return g;
			}
		}
		// a sombra: pequena e alta no começo, grande no fim; as asas batem (de través) enquanto procura
		if (b.r < 96.0) {
			float flap = locked ? 0.9 : (mod(b.fr, 4.0) < 2.0 ? 1.0 : 0.86);
			float grow = b.u < 0.3 ? 1.0 : mix(0.95, 1.3, floor((b.u - 0.3) / 0.7 * 4.0) / 4.0);
			vec2 d = h.cw - c;
			Hz q = h;
			q.cw = c + vec2(d.x / flap, d.y) / grow;
			int ix = e4_spr_raw(q, c, vec2(0.0, 1.0), b.u < 0.3 ? PV_BIRD : PV_BIRD_L, false);
			if (ix > 0) {
				// silhueta cheia com o fio de cobre: lê no piso claro, no ninho e no breu
				return ix == 1 ? vec4(zp_hot(b) ? P.w : P.c, 1.0) : vec4(0.02, 0.02, 0.03, 0.8);
			}
		}
		// faíscas que chegam de fora
		float e = fract(b.tq * 2.0);
		if (b.r > 30.0 && b.r < h.rad + 12.0) {
			vec4 z = pv_around(h, c, 6.0, b.fr * 0.2, h.rad - 8.0 - 28.0 * e, PV_ZAP, PR_COPPER, zp_hot(b) ? 2 : 0, -1);
			if (z.a > 0.0) {
				return z;
			}
		}
		return zp_base(h, P, b, locked);
	}
	if (b.live) {
		// o raio que desce com o corpo
		vec2 o = vec2(floor(-h.rel.y / PX), floor(h.rel.x / PX + 0.5));
		if (o.x > 6.0 && o.x < 104.0 && abs(o.y) < 16.0 && b.f < 2.0) {
			int lv = pv_bolt(o, 11.0, 7.0, h.seed + b.f, b.f < 1.0 ? 3.0 : 1.4);
			if (lv > 0) {
				return pv_volt(lv, b.f < 1.0);
			}
		}
	}
	vec4 g = pv_put(h, c, normalize(vec2(1.0, 0.5)), PV_GASH, b.live ? PR_VOLT : PR_EMBER, b.live && b.f < 1.0 ? 2 : 0);
	float gone = b.aft < 0.0 ? 0.0 : b.aft / 0.45;
	if (g.a > 0.0 && bayer4(h.cell) > gone - 0.3) {
		return g;
	}
	if (b.live) {
		// onda na borda: arcos curtos que correm em volta do círculo exato
		if (b.sd < 0.0 && b.sd > -16.0) {
			vec2 po = vec2(floor(b.a * h.rad / PX), floor((b.sd + 8.0) / PX));
			if (fract(b.a * 1.2732 + b.f * 0.25) < 0.7) {
				int lv = pv_bolt(po, 6.0, 2.4, h.seed + b.f, 0.7);
				if (lv > 0) {
					return pv_volt(lv, b.f < 1.0);
				}
			}
		}
		vec4 s = pv_around(h, c, 6.0, 0.5, 26.0 + b.f * 16.0, PV_ZAP, PR_VOLT, 0, 1);
		if (s.a > 0.0 && b.sd < 0.0) {
			return s;
		}
	} else {
		vec4 s = pv_smoke(h, pv_snap(c + vec2(-24.0, -10.0 - b.aft * 50.0)), min(2.0, floor(b.aft * 7.0)));
		if (s.a == 0.0) {
			s = pv_smoke(h, pv_snap(c + vec2(28.0, 6.0 - b.aft * 60.0)), min(2.0, floor(b.aft * 6.0)));
		}
		if (s.a > 0.0) {
			return s;
		}
	}
	return zp_base(h, P, b, false);
}

// Pista da broca (linha de dano 0; quem fere é o corpo, que tem a largura dela).
vec4 zp_drill(Hz h, EPal P, BC b) {
	vec2 lp = h.lp;
	vec2 o = vec2(floor(lp.x / PX + 0.5), floor(lp.y / PX + 0.5));
	float hw = floor(h.rad * 0.5 / PX);
	int spin = PV_DRILL0 + int(mod(b.fr, 3.0));
	if (b.warn) {
		// a broca acelera parada na frente do corpo e o fantasma dela corre a pista
		vec4 g = pv_put(h, zp_w(h, vec2(h.rad * 0.5 + 34.0, 0.0)), h.ax, b.u < 0.35 ? PV_DRILL0 + int(mod(floor(b.fr * 0.5), 3.0)) : spin, PR_STEEL, zp_hot(b) ? 2 : 0);
		if (g.a > 0.0) {
			return g;
		}
		float run = floor(fract(b.tq * 1.3) * 10.0) / 10.0;
		g = pv_put(h, zp_w(h, vec2(130.0 + (h.len - 130.0) * run, 0.0)), h.ax, spin, PR_COPPER, 1);
		if (g.a > 0.0) {
			return g;
		}
		// espiral riscada na pista: o passo do parafuso
		if (lp.x > 60.0 && lp.x < h.len && abs(o.y) < hw - 2.0) {
			float ph = mod(o.x + o.y * 0.55 - b.fr * 3.0, 22.0);
			if (ph < 2.0 && mod(o.y, 3.0) < 2.0) {
				return vec4(ph < 1.0 ? P.d : (zp_hot(b) ? P.w : P.c), 1.0);
			}
		}
		return zp_base(h, P, b, false);
	}
	float front = h.len * clamp((h.tm - h.tele) / max(h.act, 0.01), 0.0, 1.0);
	float fade = b.aft < 0.0 ? 1.0 : clamp(1.0 - b.aft / 0.45, 0.0, 1.0);
	if (b.live) {
		vec4 g = pv_put(h, zp_w(h, vec2(front + h.rad * 0.5 + 30.0, 0.0)), h.ax, spin, PR_STEEL, 0);
		if (g.a > 0.0) {
			return g;
		}
		// riscos de ar que abrem da ponta para trás
		float dx = front + h.rad * 0.5 + 60.0 - lp.x;
		if (dx > 20.0 && dx < 150.0) {
			float edge = min(hw - 1.0, dx * 0.16);
			if (abs(abs(o.y) - floor(edge)) < 1.0 && mod(o.x + b.fr * 5.0, 9.0) < 6.0) {
				return vec4(PV_RAMP[PR_STEEL * 4 + 3], 1.0);
			}
		}
	}
	float d = front - lp.x;
	if (lp.x > 0.0 && d > 0.0 && lp.x < h.len) {
		// aparas que saltam para os lados
		float kk = floor(lp.x / 34.0);
		float cx = (kk + 0.5) * 34.0;
		float age = (front - cx) / max(h.len, 1.0) * h.act + max(b.aft, 0.0);
		if (front > cx && age < 0.55) {
			float sd = mod(kk, 2.0) < 1.0 ? -1.0 : 1.0;
			float a = floor(age * 12.0) * 1.57;
			vec4 z = pv_put(h, pv_snap(zp_w(h, vec2(cx, sd * (10.0 + age * 60.0))) - vec2(0.0, sin(min(age / 0.45, 1.0) * PI) * 16.0)), vec2(cos(a), sin(a)), PV_CURL, PR_STEEL, 0);
			if (z.a > 0.0) {
				return z;
			}
		}
		// o sulco em espiral
		if (abs(o.y) < hw - 3.0 && bayer4(h.cell) < fade * 1.1) {
			float ph = mod(o.x + sin(o.y * 0.16) * 9.0 + o.y * 0.3, 11.0);
			if (ph < 2.0) {
				return vec4(PV_RAMP[PR_SCORCH * 4], 0.95);
			}
			if (ph < 3.0) {
				return vec4(d < 90.0 ? PV_RAMP[PR_VOLT * 4 + 1] : PV_RAMP[PR_STEEL * 4 + 1], 1.0);
			}
		}
	}
	return zp_base(h, P, b, false);
}

vec4 zp_beam(Hz h, EPal P, BC b) {
	vec2 lp = h.lp;
	vec2 o = vec2(floor(lp.x / PX + 0.5), floor(lp.y / PX + 0.5));
	float hw = floor(h.rad * 0.5 / PX);
	bool locked = zp_locked(h);
	if (b.warn) {
		// a lança se forma na boca: farpas chegam, a ponta aparece e, travada, pisca
		vec4 s = pv_put(h, zp_w(h, vec2(40.0 + (locked ? 10.0 : 0.0), 0.0)), h.ax, PV_SPEAR, PR_VOLT, b.u < 0.3 ? 1 : (locked && mod(b.fr, 2.0) < 1.0 ? 2 : 0));
		if (s.a > 0.0) {
			return s;
		}
		if (b.r < 70.0) {
			float q = fract(b.tq * 2.4);
			vec4 z = pv_around(h, h.o, 5.0, b.fr * 0.4, 56.0 - 34.0 * q, PV_ZAP, PR_COPPER, 0, -1);
			if (z.a > 0.0) {
				return z;
			}
		}
		// o rastro que a pena vai ter: haste e farpas finas, em trechos que correm
		if (lp.x > 74.0 && lp.x < h.len && mod(o.x - b.fr * 8.0, 60.0) < 38.0) {
			float barb = mod(o.x + abs(o.y) * 1.1, 14.0);
			if (o.y == 0.0 || (abs(o.y) < hw - 1.0 && barb < 1.1)) {
				return vec4(locked ? P.w : P.c, 1.0);
			}
		}
		return zp_base(h, P, b, locked);
	}
	float hx = h.len * (b.live ? min(1.0, (b.f + 1.0) / 2.0) : 1.0);
	if (b.live) {
		vec4 s = pv_put(h, zp_w(h, vec2(min(hx, h.len - 10.0) - 6.0, 0.0)), h.ax, PV_SPEAR, PR_VOLT, b.f < 1.0 ? 2 : 0);
		if (s.a > 0.0) {
			return s;
		}
		if (lp.x > 6.0 && lp.x < hx - 20.0 && abs(o.y) <= hw) {
			// a haste: tronco que treme; as farpas: ramos retos para trás, até a borda exata da faixa
			float wob = floor((h21(vec2(floor(o.x / 9.0), b.f)) - 0.5) * 5.0);
			float ay = abs(o.y - wob);
			float w = b.f < 1.0 ? 4.0 : 2.0;
			if (ay <= w) {
				return vec4(1.0);
			}
			if (ay <= w + 1.0) {
				return vec4(b.f < 1.0 ? PV_PALE : PV_GOLD, 1.0);
			}
			float barb = mod(o.x + ay * 1.15 + (o.y > 0.0 ? 7.0 : 0.0) - b.f * 5.0, 14.0);
			float thin = 3.6 * (1.0 - ay / (hw + 2.0)) + 0.8;
			if (barb < thin) {
				return vec4(barb < thin * 0.5 ? vec3(1.0) : PV_GOLD, 1.0);
			}
			if (barb < thin + 1.0 || barb > 13.0 || ay <= w + 2.0) {
				return vec4(PV_INK, 1.0);
			}
			return bayer4(h.cell) < 0.3 ? vec4(P.c, 1.0) : vec4(0.0);
		}
	} else if (lp.x > 6.0 && lp.x < h.len && abs(o.y) < hw) {
		// eco: a haste vira brasa pontilhada; penas miúdas caem
		float q = b.aft / 0.45;
		if (abs(o.y) < 2.0 && bayer4(h.cell) > q) {
			return vec4(o.y == 0.0 ? PV_RAMP[PR_EMBER * 4 + 3] : PV_RAMP[PR_EMBER * 4 + 2], 1.0);
		}
		float kk = floor(lp.x / 70.0);
		float sd = mod(kk, 2.0) < 1.0 ? -1.0 : 1.0;
		vec4 f = pv_put(h, pv_snap(zp_w(h, vec2((kk + 0.5) * 70.0, sd * 8.0)) + vec2(sin(q * 5.0 + kk) * 6.0, b.aft * 26.0 - 6.0)), normalize(vec2(1.0, sin(q * 5.0 + kk) * 0.6)), PV_QUILL, PR_VOLT, 0);
		if (f.a > 0.0 && bayer4(h.cell) > q - 0.4) {
			return f;
		}
	}
	return zp_base(h, P, b, false);
}

// Saída da roda: divisas verde-água para fora.
bool zp_exit(Hz h, float r1, float fr) {
	float ox = floor(h.lp.x / PX);
	float oy = abs(floor(h.lp.y / PX + 0.5));
	return h.lp.x > 56.0 && h.lp.x < r1 && oy <= 6.0 && mod(ox + oy - fr * 2.0, 18.0) < 3.0;
}

vec4 zp_nova(Hz h, EPal P, BC b) {
	float half_t = h.thick * 0.5;
	if (b.aft < 0.0 && zp_exit(h, h.reach + half_t, b.fr)) {
		return vec4(mod(floor(h.lp.x / PX) + abs(floor(h.lp.y / PX + 0.5)) - b.fr * 2.0, 18.0) < 1.0 ? PV_SAFE_L : PV_SAFE, 1.0);
	}
	const float N = 20.0;
	float sec = TAU / N;
	float kk = floor(b.a / sec);
	float an = (kk + 0.5) * sec;
	bool in_gap = abs(an) < h.extra + 0.06;
	vec2 dir = h.ax * cos(an) + h.ay * sin(an);
	if (b.warn) {
		// o leque: as penas saem do corpo uma a uma e ficam apontadas para fora
		if (b.r < 112.0 && !in_gap) {
			float mine = fract(kk * 0.381);
			float open = clamp((b.u - mine * 0.5) / 0.3, 0.0, 1.0);
			if (open > 0.0) {
				vec4 q = pv_put(h, pv_snap(h.o + dir * (40.0 + floor(open * 4.0) * 9.0 + (zp_hot(b) ? 4.0 : 0.0))), dir, PV_QUILL_L, PR_VOLT, zp_hot(b) ? 2 : (open < 1.0 ? 1 : 0));
				if (q.a > 0.0) {
					return q;
				}
			}
		}
		if (abs(b.a) < h.extra) {
			return vec4(0.0);
		}
		// por onde cada pena vai: riscos curtos que correm para fora, e o alcance final
		float off = (b.a - an) * b.r;
		if (abs(off) < PX && b.r > 112.0 && b.r < h.reach && mod(floor(b.r / PX) - b.fr * 4.0, 24.0) < 7.0) {
			return vec4(zp_hot(b) ? P.w : P.c, 1.0);
		}
		float rim = b.r - h.reach - half_t;
		if (rim >= -PX && rim < PX && fract(b.a * h.reach / 26.0) < 0.6) {
			return vec4(rim < 0.0 ? P.c : P.o, 1.0);
		}
		return vec4(0.0);
	}
	if (b.aft >= 0.0) {
		if (in_gap || abs(b.r - h.reach) > 40.0) {
			return vec4(0.0);
		}
		float q = b.aft / 0.45;
		vec4 f = pv_put(h, pv_snap(h.o + dir * (h.reach - 4.0) + vec2(0.0, b.aft * 20.0)), dir, PV_QUILL_L, PR_EMBER, 0);
		return bayer4(h.cell) > q - 0.1 ? f : vec4(0.0);
	}
	float dr = b.r - h.len;
	if (dr > half_t + PX || dr < -half_t - 40.0) {
		return vec4(0.0);
	}
	if (abs(b.a) < h.extra) {
		return vec4(0.0);
	}
	if (dr < -half_t) {
		// rastro atrás de cada pena
		float off = floor((b.a - an) * b.r / PX + 0.5);
		return !in_gap && off == 0.0 && bayer2(h.cell) < 0.5 ? vec4(P.c, 1.0) : vec4(0.0);
	}
	// a roda gira meio passo a cada quadro: duas fileiras de penas ligadas por um fio de raio
	vec4 q = pv_put(h, pv_snap(h.o + dir * h.len), dir, h.len > 130.0 ? PV_QUILL_L : PV_QUILL, PR_VOLT, b.f < 1.0 ? 2 : 0);
	if (q.a > 0.0 && b.sd < PX) {
		return q;
	}
	int lv = pv_bolt(vec2(b.a / TAU * floor(TAU * h.len / 20.0) * 10.0, floor(dr / PX + 0.5)), 10.0, max(2.0, half_t / PX - 3.0), b.f, 0.8);
	if (lv > 0) {
		return pv_volt(lv, false);
	}
	return b.sd >= 0.0 && b.sd < PX && fract((h.cell.x + h.cell.y) / 6.0) < 0.6 ? vec4(P.o, 1.0) : vec4(0.0);
}

vec4 zp_thunder(Hz h, EPal P, BC b) {
	vec2 c = pv_snap(h.o);
	vec2 down = vec2(0.0, 1.0);
	if (b.warn) {
		// a sombra do raio-lâmina cresce; a lâmina, lá no alto, treme e aponta
		float hgt = 190.0 - 16.0 * floor(b.u * 3.0);
		vec4 g = pv_put(h, pv_snap(c - vec2(mod(b.fr, 2.0) * 2.0, hgt)), down, PV_BOLT, PR_COPPER, zp_hot(b) ? 2 : (b.u < 0.4 ? 1 : 0));
		if (g.a > 0.0) {
			return g;
		}
		if (abs(h.rel.x) < 3.0 && h.rel.y < -14.0 && h.rel.y > -hgt + 60.0 && mod(floor(h.rel.y / PX) - b.fr * 4.0, 12.0) < 4.0) {
			return vec4(P.c, 1.0); // o prumo
		}
		vec4 s = pv_put(h, c, down, PV_BOLT_S, PR_VOLT, zp_hot(b) ? 2 : 0);
		if (s.a > 0.0) {
			return s;
		}
		vec2 e = h.rel / vec2(1.0, 0.45);
		if (length(e) < 12.0 + 22.0 * b.u && bayer2(h.cell) < 0.5) {
			return vec4(0.02, 0.02, 0.03, 0.85);
		}
		return zp_base(h, P, b, false);
	}
	if (b.live) {
		// crava: cheio no 1º quadro, treme nos seguintes
		vec4 g = pv_put(h, pv_snap(c - vec2(b.f == 1.0 ? 2.0 : 0.0, 50.0)), down, PV_BOLT, PR_VOLT, b.f < 1.0 ? 2 : 0);
		if (g.a > 0.0) {
			return g;
		}
		if (b.f < 1.0 && h.rel.y < -100.0 && abs(h.rel.x) < 12.0 && mod(floor(h.rel.x / PX), 3.0) < 1.0) {
			return vec4(PV_PALE, 1.0); // riscos da queda
		}
	} else {
		// parte em cacos de luz e deixa a chapa furada
		float q = b.aft / 0.45;
		vec4 g = pv_put(h, pv_snap(c - vec2(0.0, 50.0)), down, PV_BOLT, PR_EMBER, 0);
		if (g.a > 0.0 && bayer4(h.cell) > q * 1.6) {
			return g;
		}
		vec4 s = pv_around(h, c - vec2(0.0, 20.0 * sin(q * PI)), 6.0, h.seed, 20.0 + 34.0 * q, q < 0.5 ? PV_SPARK : PV_SPARK_S, PR_VOLT, 0, 0);
		if (s.a > 0.0) {
			return s;
		}
	}
	vec4 pw = zp_pow(h, c, b.sq);
	if (pw.a > 0.0 && b.live) {
		return pw;
	}
	if (b.live && b.sd < 0.0 && b.r > 12.0) {
		// rachaduras acesas do furo até a borda
		float sec = TAU / 7.0;
		float kk = floor((b.a - h.seed) / sec + 0.5);
		float da = b.a - h.seed - kk * sec;
		int lv = pv_bolt(vec2(floor(b.r / PX), floor(da * b.r / PX + 0.5)), 5.0, 2.4, h.seed + kk, 0.7);
		if (lv > 0 && abs(da * b.r) < 14.0) {
			return pv_volt(lv, b.f < 1.0);
		}
	}
	vec4 cr = pv_put(h, c, vec2(1.0, 0.0), PV_CRATER, PR_SCORCH, 0);
	if (cr.a > 0.0 && bayer4(h.cell) > (b.live ? -1.0 : b.aft / 0.45 - 0.3)) {
		return cr;
	}
	return zp_base(h, P, b, false);
}

vec4 gym_plant(Hz h, int n) {
	float r = length(h.lp);
	if (n == ZP_NOVA) {
		// o quad da roda cobre quase a tela: teste só com o raio antes de ângulo e distância
		float half_t = h.thick * 0.5;
		bool way = h.lp.x > 0.0 && abs(h.lp.y) < 14.0;
		if (!way && h.tm >= h.tele && h.tm < h.tele + h.act && abs(r - h.len + 20.0) > half_t + 24.0) {
			return vec4(0.0);
		}
		if (r > h.reach + half_t + 24.0) {
			return vec4(0.0);
		}
	}
	EPal P = pv_pal();
	BC b = e4_bc(h, r);
	if (n == ZP_DIVE) {
		return zp_dive(h, P, b);
	}
	if (n == ZP_DRILL) {
		return zp_drill(h, P, b);
	}
	if (n == ZP_BEAM) {
		return zp_beam(h, P, b);
	}
	if (n == ZP_NOVA) {
		return zp_nova(h, P, b);
	}
	if (n == ZP_THUNDER) {
		return zp_thunder(h, P, b);
	}
	return sk_basic(h);
}
