// Desenhos dos golpes do motor comum na luta final das Ilhas Espuma (S3g), no método da Liga: cada golpe é um desenho que se
// reconhece, em três tempos (aviso, golpe, eco), na grade de arte (PX = 2), a 12 quadros por segundo, com o contorno exato
// da área que fere. A ordem ZF_* é a de GymMon.E4_SKINS[GymMon.FROST].
//   Lança de Gelo      — três lanças facetadas recuam diante do Articuno; voam e cravam em fila, e racham;
//   Investida Glacial  — a silhueta da ave corre a pista; o peito dela levanta uma proa de lascas e as asas deixam dois sulcos;
//   Mergulho           — a sombra da ave cresce; quatro garras de gelo se fecham no chão;
//   Onda Gélida        — a crista de pressão de gelo se abre em anel; a brecha tem divisas verde-menta;
//   Granizo            — a pedra desce sobre a sombra que cresce, esmaga e estilhaça.

const int ZF_SPEAR = 0;
const int ZF_GLIDE = 1;
const int ZF_DIVE = 2;
const int ZF_RING = 3;
const int ZF_HAIL = 4;

vec4 zf_base(Hz h, EPal P, BC b, bool locked) {
	if (b.warn) {
		return e4_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, locked, 0.0);
	}
	return b.live ? e4_rim(P, b.sd, h.cell, 1.0) : vec4(0.0);
}

vec4 zf_spear(Hz h, EPal P, BC b) {
	const float STEP = 120.0; // uma lança por passo: a fila enche a faixa
	vec2 lp = h.lp;
	if (abs(lp.y) > 40.0) {
		return vec4(0.0);
	}
	float n = floor(h.len / STEP);
	float k = clamp(floor((lp.x - 6.0) / STEP), 0.0, n - 1.0);
	float mid = 6.0 + (k + 0.5) * STEP;
	if (b.warn) {
		// a lança de verdade recua como um arco que se arma
		float pull = floor(b.u * 5.0) * 6.0;
		vec4 s = fm_put(h, fm_snap(fm_w(h, vec2(92.0 - pull + (fm_hot(b) ? 2.0 : 0.0), 0.0))), h.ax, FM_SPEAR, FR_ICE, b.u < 0.2 ? 1 : (fm_hot(b) ? 2 : 0));
		if (s.a > 0.0) {
			return s;
		}
		// onde cada uma vai cravar: o fantasma em brasa, revelado do corpo para fora
		if (k > 0.0 && mid - 50.0 < h.len * b.u * 1.5) {
			vec4 g = fm_put(h, fm_snap(fm_w(h, vec2(mid, 0.0))), h.ax, FM_SPEAR, FR_WARN, 1);
			if (g.a > 0.0) {
				return g;
			}
		}
		return zf_base(h, P, b, false);
	}
	if (b.live) {
		float slide = b.f < 1.0 ? -34.0 : (b.f == 1.0 ? 4.0 : 0.0);
		vec4 s = fm_put(h, fm_snap(fm_w(h, vec2(mid + slide, 0.0))), h.ax, FM_SPEAR, FR_ICE, b.f < 1.0 ? 2 : 0);
		if (s.a > 0.0 && lp.x > 0.0) {
			return s;
		}
		if (b.f < 2.0) {
			// riscos do voo, até a borda exata
			float ay = floor(lp.y / PX);
			if (lp.x > 0.0 && lp.x < h.len && b.sd < 0.0 && mod(ay, 4.0) < 1.0 && mod(floor(lp.x / PX) + ay * 9.0 - b.f * 14.0, 34.0) < 17.0) {
				return vec4(FM_RAMP[FR_ICE * 4 + 3], 1.0);
			}
		} else {
			// lascas que espirram de cada ponta
			float side = lp.y > 0.0 ? 1.0 : -1.0;
			vec4 z = fm_put(h, fm_snap(fm_w(h, vec2(mid + 40.0 - b.f * 6.0, side * (8.0 + b.f * 4.0)))), normalize(h.ax * -0.5 + h.ay * side), FM_SPLINT_S, FR_ICE, 0);
			if (z.a > 0.0) {
				return z;
			}
		}
		// sombra de contato: a lança está em pé no chão, um palmo acima dele
		vec4 sh = fm_put(h, fm_snap(fm_w(h, vec2(mid + slide, 0.0)) + vec2(4.0, 8.0)), h.ax, FM_SPEAR, FR_ICE, 3);
		if (sh.a > 0.0 && b.sd < 6.0) {
			return sh;
		}
		return zf_base(h, P, b, false);
	}
	float q = b.aft / 0.45;
	vec4 s = fm_put(h, fm_snap(fm_w(h, vec2(mid, 0.0))), h.ax, FM_SPEAR_X, FR_ICE, 0);
	if (s.a > 0.0 && bayer4(h.cell) > q * 1.5 - 0.25) {
		return s;
	}
	float sd = mod(k, 2.0) < 1.0 ? 1.0 : -1.0;
	return bayer4(h.cell) > q - 0.5 ? fm_put(h, fm_snap(fm_w(h, vec2(mid + 22.0, sd * (6.0 + 22.0 * q))) - vec2(0.0, sin(q * PI) * 16.0)), vec2(1.0, 0.0), FM_CHUNK0 + int(mod(k, 2.0)), FR_ICE, 0) : vec4(0.0);
}

// Pista da investida (linha de dano 0; quem fere é o corpo, que tem a largura dela).
vec4 zf_glide(Hz h, EPal P, BC b) {
	vec2 lp = h.lp;
	vec2 o = vec2(floor(lp.x / PX + 0.5), floor(lp.y / PX + 0.5));
	float hw = h.rad * 0.5;
	// `thick`: onde uma muralha segura o corpo (0 = pista livre). Dali em diante não há aviso, sulco nem lasca.
	float stop = h.thick > 0.0 ? h.thick : h.len;
	if (h.thick > 0.0) {
		if (lp.x > stop + 46.0) {
			return vec4(0.0);
		}
		if (b.warn && lp.x > stop) {
			vec4 z = fm_put(h, fm_snap(fm_w(h, vec2(stop + 14.0, (floor(lp.y / 18.0) + 0.5) * 18.0))), h.ax * -1.0, FM_SPLINT_S, FR_WARN, 0);
			return abs(lp.y) < hw ? z : vec4(0.0);
		}
	}
	if (b.warn) {
		// a ave passa voando pela pista: é isso que vem
		float run = floor(fract(b.tq * 1.25) * 12.0) / 12.0;
		vec4 g = fm_put(h, fm_snap(fm_w(h, vec2(min(70.0, stop - 40.0) + max(stop - (h.thick > 0.0 ? 100.0 : 60.0), 0.0) * run, 0.0))), h.ax, (hw > 40.0 ? FM_BIRD_L0 : FM_BIRD0) + int(mod(b.fr, 2.0)), FR_WARN, fm_hot(b) ? 0 : 1);
		if (g.a > 0.0) {
			return g;
		}
		// os dois sulcos que as pontas das asas vão abrir, em traços que correm
		if (lp.x > 20.0 && lp.x < h.len + hw * 0.5 && abs(abs(o.y) - floor(hw * 0.36)) < 1.0 && mod(o.x - b.fr * 6.0, 22.0) < 13.0) {
			return vec4(fm_hot(b) ? P.w : P.m, 1.0);
		}
		return zf_base(h, P, b, false);
	}
	float front = min(stop, h.len * clamp((h.tm - h.tele) / max(h.act, 0.01), 0.0, 1.0));
	float q = max(b.aft, 0.0) / 0.45;
	float keep = 1.0 - q;
	if (b.live) {
		vec4 g = fm_put(h, fm_snap(fm_w(h, vec2(front + hw + 6.0 + mod(b.fr, 2.0) * 4.0, 0.0))), h.ax, FM_WEDGE, FR_ICE, b.f < 1.0 ? 2 : 0);
		if (g.a > 0.0) {
			return g;
		}
		float dx = front + hw * 0.6 - lp.x;
		if (dx > 0.0 && dx < 170.0 && abs(lp.y) < hw && mod(o.y, 7.0) < 1.0 && mod(o.x + o.y * 5.0 + b.fr * 7.0, 26.0) < 12.0) {
			return vec4(FM_RAMP[FR_SNOW * 4 + 3], 1.0); // ar que ele corta
		}
	}
	float d = front - lp.x;
	if (d > -20.0 && lp.x > -10.0 && lp.x < h.len + 10.0) {
		// lascas que saltam dos sulcos e penas que ficam para trás
		float kk = floor(lp.x / 46.0);
		float cx = (kk + 0.5) * 46.0;
		float age = (front - cx) / max(h.len, 1.0) * h.act + max(b.aft, 0.0);
		if (front > cx && age < 0.8) {
			float sd = mod(kk, 2.0) < 1.0 ? -1.0 : 1.0;
			vec4 z;
			if (mod(kk, 3.0) < 1.0) {
				float sway = sin(age * 9.0 + kk);
				z = fm_put(h, fm_snap(fm_w(h, vec2(cx, sd * hw * 0.35)) + vec2(sway * 10.0, age * 34.0 - 26.0)), normalize(vec2(1.0, sway * 0.7)), FM_FEATHER + (sway > 0.3 ? 1 : 0), FR_BLUE, 0);
			} else {
				z = fm_put(h, fm_snap(fm_w(h, vec2(cx, sd * (hw * 0.7 + age * 46.0))) - vec2(0.0, sin(min(age / 0.5, 1.0) * PI) * 18.0)), normalize(h.ax * -0.4 + h.ay * sd), age < 0.4 ? FM_SPLINT : FM_SPLINT_S, FR_ICE, 0);
			}
			if (z.a > 0.0 && bayer4(h.cell) > q - 0.4) {
				return z;
			}
		}
		// o rasgo: dois sulcos de beira levantada e a geada miúda no meio
		if (d > 0.0 && lp.x > 0.0 && lp.x < stop && bayer4(h.cell) < keep * 1.1) {
			float wob = floor((h21(vec2(floor(o.x / 7.0), 3.0)) - 0.5) * 3.0);
			float ay = abs(abs(o.y) - floor(hw * 0.36) - wob);
			if (ay < 1.0) {
				return vec4(FM_INK, 1.0);
			}
			if (ay < 3.0) {
				return vec4(ay < 2.0 && d < 120.0 ? FM_PALE : FM_RAMP[FR_ICE * 4 + 2], 1.0);
			}
			if (ay < 5.0 && h21(vec2(floor(o.x / 3.0), sign(o.y))) < 0.45) {
				return vec4(FM_RAMP[FR_ICE * 4 + 1], 1.0);
			}
			if (abs(o.y) < hw * 0.3 && h21(h.cell) < 0.06) {
				return vec4(FM_RAMP[FR_SNOW * 4 + 2], 1.0);
			}
		}
	}
	return zf_base(h, P, b, false);
}

vec4 zf_dive(Hz h, EPal P, BC b) {
	vec2 c = fm_snap(h.o);
	// quatro dedos: três para baixo (a frente da ave que desce para o sul) e o de trás
	float an = ang(h.rel) - PI * 0.5;
	an = an > PI ? an - TAU : (an < -PI ? an + TAU : an);
	bool back_toe = abs(an) > 2.0;
	float toe = back_toe ? PI : clamp(floor(an / 0.72 + 0.5), -1.0, 1.0) * 0.72;
	vec2 td = vec2(-sin(toe), cos(toe));
	if (b.warn) {
		bool locked = h.lock_t > 0.0 && h.tm >= h.tele - h.lock_t;
		if (locked) {
			vec4 g = fm_put(h, fm_snap(c + td * (back_toe ? 40.0 : 46.0)), td, FM_TALON, FR_WARN, mod(b.fr, 2.0) < 1.0 ? 0 : 1);
			if (g.a > 0.0) {
				return g;
			}
		}
		// a sombra cresce: a ave desce para o sul
		if (b.r < 110.0) {
			float grow = floor(b.u * 5.0) / 5.0;
			Hz q = h;
			q.cw = c + (h.cw - c) / mix(0.72, 1.18, grow);
			int ix = e4_spr_raw(q, c, vec2(0.0, 1.0), FM_BIRD_L0 + int(mod(floor(b.fr * 0.5), 2.0)), false);
			if (ix > 0) {
				if (ix == 1) {
					return vec4(fm_hot(b) || locked ? P.w : P.c, 1.0);
				}
				return bayer4(h.cell) < 0.55 + 0.45 * b.u ? vec4(0.02, 0.03, 0.07, 0.88) : vec4(0.0);
			}
		}
		// neve empurrada para fora pelo ar da descida
		if (b.r > 40.0 && b.r < h.rad) {
			vec4 z = fm_around(h, c, 9.0, 0.3, 46.0 + fract(b.tq * 1.8) * (h.rad - 58.0), FM_SPLINT_S, FR_SNOW, 0, 1);
			if (z.a > 0.0) {
				return z;
			}
		}
		return zf_base(h, P, b, locked);
	}
	float q = max(b.aft, 0.0) / 0.45;
	float reach = b.live && b.f < 1.0 ? 38.0 : 46.0;
	vec4 g = fm_put(h, fm_snap(c + td * (back_toe ? reach - 6.0 : reach)), td, FM_TALON, FR_ICE, b.live && b.f < 1.0 ? 2 : 0);
	if (g.a > 0.0 && bayer4(h.cell) > q * 1.3 - 0.3) {
		return g;
	}
	if (b.live) {
		vec4 p = b.f < 1.0 ? fm_put(h, c, vec2(1.0, 0.0), FM_POW + 1, FR_ICE, 0) : vec4(0.0);
		if (p.a > 0.0) {
			return p;
		}
		// rachas que correm das unhas até a borda exata
		float sec = TAU / 11.0;
		float kk = floor(b.a / sec + 0.5);
		float off = (b.a - kk * sec) * b.r + floor((h21(vec2(floor(b.r / 12.0), kk)) - 0.5) * 9.0);
		if (b.sd < 0.0 && b.r > 62.0 && abs(off) < 3.0) {
			return vec4(abs(off) < PX * 0.5 ? FM_INK : FM_RAMP[FR_ICE * 4 + 3], 1.0);
		}
	}
	vec4 s = b.live && b.f < 2.0 ? vec4(0.0) : fm_around(h, c, 8.0, 0.4, (b.live ? 44.0 + b.f * 12.0 : 82.0 + 16.0 * q), b.live ? FM_CHUNK0 : FM_CHUNK0 + 1, FR_ICE, 0, 1);
	if (s.a > 0.0 && bayer4(h.cell) > q - 0.2) {
		return s;
	}
	if (!b.live) {
		float side = h.rel.x > 0.0 ? 1.0 : -1.0;
		vec4 p = fm_puff(h, fm_snap(c + vec2(side * (34.0 + 22.0 * q), 26.0 - 14.0 * q)), min(2.0, floor(q * 3.0)));
		if (p.a > 0.0) {
			return p;
		}
	}
	return zf_base(h, P, b, false);
}

vec4 zf_ring(Hz h, EPal P, BC b) {
	float half_t = h.thick * 0.5;
	// a brecha: divisas verde-menta que levam para fora, no aviso e no golpe
	if (b.aft < 0.0 && h.lp.x > 52.0 && h.lp.x < h.reach + half_t) {
		float ox = floor(h.lp.x / PX);
		float oy = abs(floor(h.lp.y / PX + 0.5));
		float w = mod(ox + oy - b.fr * 2.0, 20.0);
		if (oy <= 9.0 && w < 5.0) {
			return vec4(w < 1.0 || w >= 4.0 ? vec3(0.01, 0.11, 0.11) : (w < 2.0 ? FM_SAFE_L : FM_SAFE), 1.0);
		}
	}
	float at = b.warn ? 46.0 + 10.0 * floor(b.u * 4.0) : (b.live ? h.len : h.reach);
	// uma peça a cada ~26 px de arco; o número cresce em degraus com o raio
	float n = max(10.0, floor(TAU * at / 30.0));
	float sec = TAU / n;
	float kk = floor(b.a / sec);
	float an = (kk + 0.5) * sec;
	bool in_gap = abs(an) < h.extra + 10.0 / max(at, 1.0);
	vec2 dir = h.ax * cos(an) + h.ay * sin(an);
	int id = FM_RIDGE0 + int(mod(kk, 2.0));
	if (b.warn) {
		if (b.r < 112.0 && !in_gap && fract(kk * 0.381) < b.u * 1.5) {
			vec4 g = fm_put(h, fm_snap(h.o + dir * at), dir, id, FR_ICE, fm_hot(b) ? 2 : (b.u < 0.3 ? 1 : 0));
			if (g.a > 0.0) {
				return g;
			}
		}
		if (abs(b.a) < h.extra) {
			return vec4(0.0);
		}
		// rachas em brasa por onde a crista vai romper, e o alcance final
		float sg = TAU / 22.0;
		float k2 = floor(b.a / sg + 0.5);
		float off = (b.a - k2 * sg) * b.r + floor((h21(vec2(floor(b.r / 14.0), k2)) - 0.5) * 9.0);
		if (abs(off) < PX && b.r > 100.0 && b.r < 100.0 + (h.reach - 100.0) * b.u && h21(vec2(floor(b.r / 14.0), k2 + 9.0)) < 0.7) {
			return vec4(fm_hot(b) ? P.w : P.c, 1.0);
		}
		float rim = b.r - h.reach - half_t;
		if (rim >= -PX * 2.0 && rim < PX && fract(b.a * h.reach / 26.0) < 0.62) {
			return vec4(rim < 0.0 ? (fm_hot(b) ? P.w : P.c) : P.o, 1.0);
		}
		return vec4(0.0);
	}
	if (b.aft >= 0.0) {
		float q = b.aft / 0.45;
		if (in_gap || abs(b.r - h.reach) > 44.0 || bayer4(h.cell) < q * 1.2 - 0.1) {
			return vec4(0.0);
		}
		return fm_put(h, fm_snap(h.o + dir * (h.reach - 4.0)), dir, id, FR_ICE, 0);
	}
	float dr = b.r - h.len;
	if (abs(b.a) < h.extra) {
		return vec4(0.0);
	}
	// a crista: blocos de gelo que rompem o chão, de beira a beira da faixa que fere
	vec4 g = in_gap ? vec4(0.0) : fm_put(h, fm_snap(h.o + dir * (h.len + (mod(kk + b.fr, 2.0) < 1.0 ? 2.0 : 0.0))), dir, id, FR_ICE, b.f < 1.0 ? 2 : 0);
	if (g.a > 0.0) {
		return g;
	}
	if (dr < half_t && dr > -half_t) {
		// neve moída que fecha os vãos entre os blocos
		float v = h21(floor(h.cell / 2.0) + b.fr);
		return v < 0.55 ? vec4(FM_RAMP[FR_SNOW * 4 + (v < 0.2 ? 3 : 2)], 1.0) : vec4(FM_RAMP[FR_ICE * 4 + 1], 1.0);
	}
	if (dr <= -half_t && dr > -half_t - 60.0) {
		// chão rachado e lascas para trás
		float off = (b.a - an) * b.r + floor((h21(vec2(floor(b.r / 8.0), kk)) - 0.5) * 8.0);
		float fade = (-dr - half_t) / 60.0;
		if (abs(off) < PX && bayer4(h.cell) > fade) {
			return vec4(FM_RAMP[FR_ICE * 4 + 3], 1.0);
		}
	}
	return b.sd >= 0.0 && b.sd < PX && fract((h.cell.x + h.cell.y) / 6.0) < 0.6 ? vec4(FM_INK, 1.0) : vec4(0.0);
}

vec4 zf_hail(Hz h, EPal P, BC b) {
	vec2 c = fm_snap(h.o);
	vec2 up = vec2(1.0, 0.0);
	int stone = FM_HAIL0 + int(mod(floor(h.seed * 7.0), 2.0));
	if (b.warn) {
		// a pedra desce em degraus que aceleram; a sombra cresce com ela
		float fall = floor(b.u * b.u * 9.0) / 9.0;
		float hgt = mix(230.0, 34.0, fall);
		float turn = floor(b.fr * 0.5) * 0.785;
		vec4 g = fm_put(h, fm_snap(c - vec2(0.0, hgt)), vec2(cos(turn), sin(turn)), stone, FR_ICE, fm_hot(b) ? 2 : 0);
		if (g.a > 0.0) {
			return g;
		}
		if (h.rel.y < -hgt - 34.0 && h.rel.y > -hgt - 80.0 && abs(abs(h.rel.x) - 14.0) < PX && mod(floor(h.rel.y / PX) + sign(h.rel.x) * 3.0, 12.0) < 8.0) {
			return vec4(FM_RAMP[FR_SNOW * 4 + 3], 1.0);
		}
		float s = (0.35 + 0.65 * fall) * 30.0;
		float e = length(h.rel / vec2(1.0, 0.62));
		if (e < s) {
			return bayer4(h.cell) < 0.4 + 0.6 * b.u ? vec4(0.02, 0.03, 0.06, 0.88) : vec4(0.0);
		}
		if (e < s + 3.0) {
			return vec4(fm_hot(b) ? P.w : P.c, 1.0);
		}
		return zf_base(h, P, b, false);
	}
	float q = max(b.aft, 0.0) / 0.45;
	if (b.live && b.f < 1.0) {
		// esmaga: a pedra encosta no chão, achatada
		Hz z = h;
		z.cw = c + (h.cw - c) / vec2(1.16, 0.84);
		vec4 g = fm_ink(h.cell, e4_spr_raw(z, c - vec2(0.0, 12.0), up, stone, false), FR_ICE, 2);
		if (g.a > 0.0) {
			return g;
		}
	}
	float age = b.live ? b.sq : h.act + b.aft;
	// estilhaço: dois anéis de cacos em arco, até a borda
	vec4 k = fm_around(h, c - vec2(0.0, sin(min(age / 0.5, 1.0) * PI) * 26.0), 6.0, h.seed, min(12.0 + age * 110.0, h.rad - 6.0), FM_CHUNK0, FR_ICE, 0, 1);
	if (k.a == 0.0) {
		k = fm_around(h, c - vec2(0.0, sin(min(age / 0.35, 1.0) * PI) * 12.0), 7.0, h.seed + 0.5, min(10.0 + age * 170.0, h.rad), age < 0.3 ? FM_SPLINT : FM_CHUNK0 + 1, FR_ICE, 0, 1);
	}
	if (k.a > 0.0 && bayer4(h.cell) > q * 1.2 - 0.3) {
		return k;
	}
	if (b.live) {
		vec4 p = fm_put(h, c, up, b.f < 2.0 ? FM_POW + 1 : FM_POW + 4, FR_ICE, 0);
		if (p.a > 0.0) {
			return p;
		}
	}
	vec4 d = fm_put(h, c, up, FM_DENT, FR_DENT, 0);
	if (d.a > 0.0 && bayer4(h.cell) > q * 1.2 - 0.3) {
		return d;
	}
	return zf_base(h, P, b, false);
}

vec4 gym_frost(Hz h, int n) {
	float r = length(h.lp);
	if (n == ZF_RING) {
		// o quad do anel cobre quase a tela: teste só com o raio antes de ângulo e distância
		float half_t = h.thick * 0.5;
		bool way = h.lp.x > 0.0 && abs(h.lp.y) < 22.0;
		if (!way && h.tm >= h.tele && h.tm < h.tele + h.act && abs(r - h.len + 22.0) > half_t + 44.0) {
			return vec4(0.0);
		}
		if (r > h.reach + half_t + 34.0) {
			return vec4(0.0);
		}
	}
	EPal P = fm_pal();
	BC b = e4_bc(h, r);
	if (n == ZF_SPEAR) {
		return zf_spear(h, P, b);
	}
	if (n == ZF_GLIDE) {
		return zf_glide(h, P, b);
	}
	if (n == ZF_DIVE) {
		return zf_dive(h, P, b);
	}
	if (n == ZF_RING) {
		return zf_ring(h, P, b);
	}
	return zf_hail(h, P, b);
}
