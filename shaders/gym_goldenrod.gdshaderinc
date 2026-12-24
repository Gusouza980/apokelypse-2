// Desenhos dos golpes da equipe da Whitney (Ginásio de Goldenrod, plano 2026-12-24-johto, J5). GF_K_* é a ordem de
// GymMon.E4_SKINS[GymMon.GOLDENROD]. Atlas: assets/vfx/goldenrod_motifs.png (tools/make_goldenrod_motifs.py; as 75 primeiras
// células são as do Ancião Li). O tatame da arena é rosa-ameixa: avisos em amarelo-manteiga e branco, com contorno quase preto.

const int GF_K_SING = 0;
const int GF_K_MOON = 1;
const int GF_K_FIST = 2;
const int GF_K_JAWS = 3;
const int GF_K_ROUGH = 4;
const int GF_K_BUTT = 5;
const int GF_K_PSY = 6;
const int GF_K_STOMP = 7;
const int GF_K_TAIL = 8;
const int GF_K_SLAM = 9;
const int GF_K_MILK = 10;
const int GF_K_HEART = 11;

const int GR_NOTE = 75;
const int GR_NOTES = 76;
const int GR_MOON = 77;
const int GR_FIST = 78;
const int GR_JAW = 79;
const int GR_CLOUD = 80;
const int GR_PAW = 82;
const int GR_HEAD = 83;
const int GR_RING = 84;
const int GR_HOOF = 85;
const int GR_TAIL = 86;
const int GR_COW = 88;
const int GR_BOTTLE = 89;
const int GR_SHARD = 90;
const int GR_HEART = 91;
const int GR_STAR = 92;
const int GR_DROP = 93;

const int GP_NOTE = 0;
const int GP_MOON = 1;
const int GP_FIST = 2;
const int GP_BULL = 3;
const int GP_CLOUD = 4;
const int GP_PSY = 5;
const int GP_HOOF = 6;
const int GP_TAIL = 7;
const int GP_COW = 8;
const int GP_MILK = 9;
const int GP_HEART = 10;
const int GP_STAR = 11;
// sombra, meio, luz, acento A, acento B
const vec3 GR_RAMP[60] = vec3[60](
	vec3(0.12, 0.42, 0.58), vec3(0.26, 0.74, 0.84), vec3(0.68, 0.96, 0.96), vec3(1.0, 0.86, 0.36), vec3(1.0, 1.0, 1.0), // nota
	vec3(0.78, 0.52, 0.30), vec3(0.98, 0.82, 0.42), vec3(1.0, 0.95, 0.68), vec3(1.0, 0.58, 0.62), vec3(0.72, 0.90, 1.0), // lua
	vec3(0.72, 0.26, 0.48), vec3(0.96, 0.52, 0.68), vec3(1.0, 0.78, 0.84), vec3(1.0, 0.96, 0.92), vec3(1.0, 0.86, 0.32), // punho
	vec3(0.34, 0.24, 0.52), vec3(0.58, 0.44, 0.78), vec3(0.80, 0.68, 0.94), vec3(0.92, 0.44, 0.52), vec3(0.78, 0.74, 0.82), // Granbull
	vec3(0.62, 0.52, 0.62), vec3(0.84, 0.76, 0.80), vec3(1.0, 0.95, 0.92), vec3(0.68, 0.54, 0.88), vec3(1.0, 0.82, 0.28), // nuvem
	vec3(0.44, 0.16, 0.58), vec3(0.96, 0.40, 0.76), vec3(1.0, 0.72, 0.90), vec3(0.40, 0.92, 0.96), vec3(1.0, 1.0, 0.86), // psíquico
	vec3(0.17, 0.08, 0.16), vec3(0.88, 0.62, 0.34), vec3(1.0, 0.86, 0.46), vec3(1.0, 0.86, 0.46), vec3(1.0, 1.0, 1.0), // casco
	vec3(0.20, 0.15, 0.20), vec3(0.40, 0.31, 0.38), vec3(0.64, 0.52, 0.58), vec3(0.96, 0.78, 0.32), vec3(1.0, 0.92, 0.40), // cauda
	vec3(0.64, 0.26, 0.42), vec3(0.96, 0.54, 0.66), vec3(1.0, 0.76, 0.82), vec3(1.0, 0.93, 0.80), vec3(0.28, 0.24, 0.38), // Miltank
	vec3(0.52, 0.66, 0.86), vec3(0.74, 0.86, 0.96), vec3(0.90, 0.96, 1.0), vec3(0.98, 0.46, 0.62), vec3(0.96, 0.32, 0.40), // leite
	vec3(0.70, 0.10, 0.32), vec3(0.98, 0.26, 0.46), vec3(1.0, 0.58, 0.68), vec3(1.0, 0.86, 0.90), vec3(1.0, 1.0, 1.0), // coração
	vec3(0.86, 0.48, 0.16), vec3(1.0, 0.80, 0.26), vec3(1.0, 0.94, 0.60), vec3(1.0, 1.0, 1.0), vec3(1.0, 1.0, 1.0)); // estrela

EPal gr_pal() {
	return so_pal(vec3(1.0, 0.84, 0.34), vec3(1.0, 0.95, 0.70));
}

// Modo 0 cheio; 1 fantasma; 2 clarão; 3 sombra pontilhada no chão.
vec4 gr_ink(Hz h, int ix, int rp, int mode) {
	if (ix == 0) {
		return vec4(0.0);
	}
	if (mode == 3) {
		return bayer2(h.cell) < 0.6 ? vec4(SO_INK, 0.72) : vec4(0.0);
	}
	if (ix == 1) {
		return vec4(SO_INK, 1.0);
	}
	if (mode == 1) {
		return bayer2(h.cell) < 0.6 ? vec4(GR_RAMP[rp * 5 + 2], 1.0) : vec4(0.0);
	}
	if (mode == 2) {
		return vec4(ix == 2 ? GR_RAMP[rp * 5 + 2] : vec3(1.0), 1.0);
	}
	return vec4(ix == 5 ? vec3(1.0) : GR_RAMP[rp * 5 + (ix <= 4 ? ix - 2 : ix - 3)], 1.0);
}

vec4 gr_put(Hz h, vec2 c, vec2 dir, int id, int rp, int mode) {
	return gr_ink(h, e4_spr_raw(h, c, dir, id, dir.x < -0.01), rp, mode);
}

// O mais perto entre `n` iguais num círculo de raio `r`. `aim` 0 em pé, 1 para fora.
vec4 gr_around(Hz h, vec2 c, float n, float a0, float r, int id, int rp, int mode, int aim) {
	vec2 d = h.cw - c;
	float sec = TAU / n;
	float an = a0 + floor((ang(d) - a0) / sec + 0.5) * sec;
	vec2 dir = vec2(cos(an), sin(an));
	return gr_put(h, gb_snap(c + dir * r), aim == 0 ? SO_R : dir, id, rp, mode);
}

vec4 gr_shade(Hz h, vec2 c, vec2 size) {
	return length((h.cw - c) / size) < 1.0 && bayer2(h.cell) < 0.6 ? vec4(SO_INK, 0.75) : vec4(0.0);
}

int gr_mode(BC b) {
	return b.warn ? (er_hot(b) ? 2 : (b.u < 0.25 ? 1 : 0)) : (b.live && b.f < 1.0 ? 2 : 0);
}

// Canto: pauta de duas linhas onduladas e as notas em roda; a brecha tem as beiras riscadas e a seta de saída.
vec4 gr_sing(Hz h, EPal P, BC b) {
	float R = max(h.len, 30.0);
	float aa = abs(b.a);
	float gap = h.extra;
	float q = max(0.0, b.aft) / 0.45;
	if (b.aft < 0.0 && b.r > 46.0 && b.r < h.reach + 20.0) {
		float side = abs(aa - gap) * b.r;
		if (side < PX * 2.0 && b.r > R - 30.0) {
			return side < PX ? vec4(P.w, 1.0) : vec4(SO_INK, 1.0);
		}
		if (aa < gap && mod(b.r - b.fr * 8.0, 48.0) < 30.0 && abs(aa * b.r - (30.0 - mod(b.r - b.fr * 8.0, 48.0)) * 0.7) < PX * 1.5) {
			return vec4(P.c, 1.0);
		}
	}
	float rr = b.warn ? 52.0 + 10.0 * mod(floor(b.u * 8.0), 2.0) : R;
	float n = max(6.0, floor(TAU * rr / 58.0));
	float sec = TAU / n;
	float id = floor(b.a / sec);
	float an = (id + 0.5) * sec;
	if (abs(an) > gap + 18.0 / rr) {
		float hop = (mod(id, 2.0) < 1.0 ? 5.0 : -5.0) * (mod(b.fr, 4.0) < 2.0 ? 1.0 : -1.0);
		vec4 g = gr_put(h, gb_snap(br_w(h, vec2(cos(an), sin(an)) * (rr + hop))), SO_R, mod(id, 2.0) < 1.0 ? GR_NOTE : GR_NOTES, mod(id, 3.0) < 1.0 ? GP_HEART : GP_NOTE, gr_mode(b) == 0 && b.warn ? 1 : gr_mode(b));
		if (g.a > 0.0 && bayer4(h.cell) > q - 0.1) {
			return g;
		}
	}
	if (b.warn) { // a área que a onda vai varrer
		float back = b.r - h.reach;
		return aa > gap && back > -PX && back < PX && fract(b.a * h.reach / 28.0) < 0.6 ? vec4(back < 0.0 ? P.c : SO_INK, 1.0) : vec4(0.0);
	}
	if (b.live && b.sd < 0.0) { // a pauta: beiras da faixa que fere e uma linha no meio
		float wob = 2.0 * sin(b.a * 9.0 + b.fr);
		float line = abs(b.r - R);
		if (abs(line - h.thick * 0.5) < PX * 1.5) {
			return vec4(P.w, 1.0);
		}
		return abs(b.r - R + wob * 2.0) < PX ? vec4(GR_RAMP[1], 1.0) : (bayer4(h.cell) < 0.3 ? vec4(GR_RAMP[0], 0.8) : vec4(0.0));
	}
	return b.live ? e4_rim(P, b.sd, h.cell, 1.0) : vec4(0.0);
}

// Quem cai do alto numa marca: sombra que cresce, a figura que desce, o estouro de estrelas e a rachadura.
vec4 gr_fall(Hz h, EPal P, BC b, vec2 dir, int id, int rp, float high, float lift, int burst, int burst_rp, float n_burst) {
	vec2 c = gb_snap(h.o);
	if (b.warn) {
		float n = floor(b.u * 8.0) / 8.0;
		vec4 g = gr_put(h, gb_snap(c - vec2(0.0, high * (1.0 - n * n) + lift)), dir, id, rp, er_hot(b) ? 2 : 0);
		if (g.a > 0.0) {
			return g;
		}
		g = so_base(h, P, b, false);
		if (g.a > 0.0) {
			return g;
		}
		return b.u > 0.45 ? gr_put(h, c, dir, id, rp, 3) : gr_shade(h, c, vec2(14.0 + 40.0 * n, 10.0 + 26.0 * n));
	}
	float q = max(0.0, b.aft) / 0.45;
	if (bayer4(h.cell) > q - 0.1) {
		vec4 g = gr_put(h, c - vec2(0.0, b.f < 1.0 ? 0.0 : lift * 0.5), dir, id, rp, b.live && b.f < 1.0 ? 2 : 0);
		if (g.a > 0.0) {
			return g;
		}
		g = gr_around(h, c, n_burst, h.seed, h.rad - 16.0 + min(b.f, 3.0) * 4.0, burst, burst_rp, b.f < 1.0 ? 2 : 0, 0);
		if (g.a > 0.0) {
			return g;
		}
		g = so_split(h, c, 9.0, 8.0, h.rad - 4.0, h.seed);
		if (g.a > 0.0) {
			return g;
		}
	}
	return so_base(h, P, b, false);
}

// Mordida: as duas arcadas em volta do leque, abertas na mira, e a dentada que fecha; ficam os furos.
vec4 gr_jaws(Hz h, EPal P, BC b) {
	float q = max(0.0, b.aft) / 0.45;
	float mid = h.reach * 0.62;
	float wide = mid * sin(h.rad) * 0.9 + 14.0;
	float gap = b.warn ? wide + 8.0 * mod(floor(b.u * 8.0), 2.0) : (b.f < 1.0 ? 34.0 : 26.0);
	if (bayer4(h.cell) > q - 0.1) {
		for (int k = 0; k < 2; k++) {
			float s = k == 0 ? -1.0 : 1.0;
			vec2 at = gb_snap(br_w(h, vec2(mid, s * gap)));
			vec4 g = gr_ink(h, e4_spr_raw(h, at, h.ax, GR_JAW, k == 1), GP_BULL, gr_mode(b));
			if (g.a > 0.0) {
				return g;
			}
		}
	}
	if (b.sd < 0.0) {
		// Os dentes marcados no chão, em duas fileiras que cobrem o leque.
		float row = floor((h.lp.x - 34.0) / 46.0);
		float x = h.lp.x - 34.0 - row * 46.0;
		float tw = 26.0;
		float col = floor(h.lp.y / tw);
		float y = abs(h.lp.y - (col + 0.5) * tw);
		float tooth = 8.0 * (1.0 - x / 30.0);
		if (row >= 0.0 && x < 30.0 && y < tooth && b.r > 34.0) {
			bool rim = y > tooth - PX || x < PX;
			if (b.warn) {
				return b.u * h.reach > h.lp.x && (rim || bayer2(h.cell) < 0.4) ? vec4(rim ? P.c : SO_INK, rim ? 1.0 : 0.6) : vec4(0.0);
			}
			if (bayer4(h.cell) > q - 0.1) {
				return vec4(rim ? GR_RAMP[17] : SO_INK, 1.0);
			}
		}
	}
	return so_base(h, P, b, er_locked(h));
}

// Jogo Duro: patas pisam a marca no aviso; no golpe, a nuvem de briga rola no lugar, com estrelas em volta.
vec4 gr_rough(Hz h, EPal P, BC b) {
	vec2 c = gb_snap(h.o);
	float q = max(0.0, b.aft) / 0.45;
	if (b.warn) {
		float n = floor(b.u * 5.0);
		vec2 d = h.cw - c;
		float id = floor((ang(d) + h.seed) / (TAU / 5.0));
		vec4 g = id + 3.0 <= n + 1.0 ? gr_around(h, c, 5.0, 0.3, h.rad - 20.0, GR_PAW, GP_BULL, er_hot(b) ? 2 : 0, 1) : vec4(0.0);
		if (g.a > 0.0) {
			return g;
		}
		g = b.u > 0.6 ? gr_put(h, c, SO_R, GR_CLOUD + int(mod(b.fr, 2.0)), GP_CLOUD, er_hot(b) ? 2 : 1) : vec4(0.0);
		return g.a > 0.0 ? g : so_base(h, P, b, false);
	}
	if (bayer4(h.cell) > q - 0.1) {
		vec4 g = gr_put(h, c - vec2(0.0, mod(b.f, 2.0) * 4.0), SO_R, GR_CLOUD + int(mod(b.fr, 2.0)), GP_CLOUD, b.live && b.f < 1.0 ? 2 : 0);
		if (g.a > 0.0) {
			return g;
		}
		g = gr_around(h, c, 5.0, h.seed + b.f * 0.3, h.rad - 6.0, GR_STAR, GP_STAR, 0, 0);
		if (g.a > 0.0) {
			return g;
		}
	}
	return so_base(h, P, b, false);
}

// Cabeçada: a cabeça corre a pista na frente do corpo, com divisas no aviso; atrás ficam as marcas das patas.
vec4 gr_butt(Hz h, EPal P, BC b) {
	float x = h.lp.x;
	float run = b.warn ? h.len * fract(b.u * 2.0) : h.len * clamp(b.sq / max(h.act, 0.05), 0.0, 1.0);
	if (b.aft < 0.0) {
		vec2 at = br_w(h, vec2(min(run + (b.warn ? 0.0 : 34.0), h.len - 10.0), 0.0));
		vec4 g = gr_put(h, gb_snap(at), h.ax, GR_HEAD, GP_BULL, b.warn ? (er_hot(b) ? 2 : 1) : (b.f < 1.0 ? 2 : 0));
		if (g.a > 0.0) {
			return g;
		}
	}
	if (b.warn) {
		float w = mod(x + abs(h.lp.y) * 0.8 - b.fr * 10.0, 72.0);
		if (x > 30.0 && x < h.len - 6.0 && abs(h.lp.y) < h.rad * 0.55 && w < 12.0) {
			return w < PX || w >= 10.0 ? vec4(SO_INK, 1.0) : vec4(er_hot(b) ? P.w : P.c, 1.0);
		}
	} else if (x > 0.0 && x < min(run, h.len) && bayer4(h.cell) > max(0.0, b.aft) / 0.45 - 0.2) {
		float k = floor(x / 44.0);
		vec2 at = br_w(h, vec2((k + 0.5) * 44.0, mod(k, 2.0) < 1.0 ? 14.0 : -14.0));
		vec4 g = gr_put(h, gb_snap(at), h.ax, GR_PAW, GP_HOOF, 0);
		if (g.a > 0.0) {
			return g;
		}
	}
	return so_base(h, P, b, false);
}

// Raio Psíquico: os anéis saem em fila pela linha e duas ondas se cruzam por dentro deles.
vec4 gr_psy(Hz h, EPal P, BC b) {
	float x = h.lp.x;
	float q = max(0.0, b.aft) / 0.45;
	float step = 58.0;
	float go = mod(b.fr * (b.warn ? 5.0 : 16.0), step);
	float mid = (floor((x - go) / step) + 0.5) * step + go;
	float reach = b.warn ? h.len * min(1.0, b.u * 1.6) : h.len;
	if (mid > 26.0 && mid < min(reach, h.len - 14.0) && bayer4(h.cell) > q - 0.1) {
		vec4 g = gr_put(h, gb_snap(br_w(h, vec2(mid, 0.0))), h.ax, GR_RING, GP_PSY, b.warn ? (er_hot(b) ? 2 : 1) : (b.live && b.f < 1.0 ? 2 : 0));
		if (g.a > 0.0) {
			return g;
		}
	}
	if (x > 0.0 && x < h.len && bayer4(h.cell) > q - 0.1) {
		float w = sin(x / 19.0 - b.fr * 1.1) * h.rad * 0.72;
		float d = min(abs(h.lp.y - w), abs(h.lp.y + w));
		float fat = b.warn ? PX * 0.6 : PX * 2.0;
		if (d < fat) {
			return b.warn ? vec4(P.c, mod(x, 20.0) < 12.0 ? 1.0 : 0.0) : vec4(d < PX ? vec3(1.0) : (abs(h.lp.y - w) < fat ? GR_RAMP[26] : GR_RAMP[28]), 1.0);
		}
		if (d < fat + PX && !b.warn) {
			return vec4(SO_INK, 1.0);
		}
	}
	return so_base(h, P, b, er_locked(h));
}

// Pisão: as marcas de casco acendem de dentro para fora; no golpe afundam todas e o tatame racha.
vec4 gr_stomp(Hz h, EPal P, BC b) {
	float q = max(0.0, b.aft) / 0.45;
	for (int k = 0; k < 2; k++) {
		float r = h.rad * (k == 0 ? 0.42 : 0.80);
		float n = k == 0 ? 5.0 : 10.0;
		if (b.warn && b.u < 0.15 + float(k) * 0.3) {
			continue;
		}
		vec4 g = gr_around(h, h.o, n, 0.3 + float(k) * 0.3, r, GR_HOOF, GP_HOOF, b.warn ? (er_hot(b) ? 2 : 0) : (b.live && b.f < 1.0 ? 2 : 0), 1);
		if (g.a > 0.0 && bayer4(h.cell) > q - 0.1) {
			return g;
		}
	}
	if (!b.warn && bayer4(h.cell) > q - 0.3) {
		vec4 g = so_split(h, h.o, 11.0, 20.0, h.rad, 2.0);
		if (g.a > 0.0) {
			return g;
		}
		float wave = abs(b.r - h.rad * min(1.0, 0.4 + b.f * 0.3) + 4.0 * sin(b.a * 14.0));
		if (b.live && wave < PX * 2.0) {
			return vec4(wave < PX ? GR_RAMP[22] : SO_INK, 1.0);
		}
	}
	return so_base(h, P, b, false);
}

// O que voa em linha: a figura de ponta, a mira no aviso e o risco atrás.
vec4 gr_flyer(Hz h, EPal P, BC b, int id, int rp, vec2 dir) {
	// Na mira a salva abre em leque à frente do corpo, para as cabeças não virarem um borrão.
	vec4 g = gr_put(h, gb_snap(h.o + (b.warn && id != GR_HEART ? h.ax * 88.0 : vec2(0.0))), dir, id, rp, b.warn ? (er_hot(b) ? 2 : 1) : 0);
	if (g.a > 0.0) {
		return g;
	}
	float oy = floor(h.lp.y / PX + 0.5);
	float ox = floor(h.lp.x / PX);
	if (b.warn) {
		return h.lp.x > 24.0 && h.lp.x < 84.0 && abs(oy) < 1.5 && mod(ox - b.fr * 3.0, 9.0) < 5.0 ? vec4(oy == 0.0 ? P.c : SO_INK, 1.0) : vec4(0.0);
	}
	if (h.lp.x < -16.0 && h.lp.x > -54.0 && abs(oy) == 4.0 && mod(ox + b.fr * 3.0 + oy * 3.0, 11.0) < 7.0) {
		return vec4(GR_RAMP[rp * 5 + 2], 1.0);
	}
	return e4_rim(P, b.sd, h.cell, 1.0);
}

// Bebida de Leite (canal, sem dano): a garrafa vira sobre a cabeça e esvazia; os corações sobem. Quebrada (`lock_t` = 1), os
// dois pedaços caem e o leite espirra.
vec4 gr_milk(Hz h, EPal P, BC b) {
	vec2 c = gb_snap(h.o - vec2(0.0, 118.0));
	bool broken = h.lock_t > 0.5;
	float q = max(0.0, b.aft) / 0.45;
	if (broken) {
		float k = floor(clamp(q, 0.0, 1.0) * 6.0);
		vec4 g = bayer4(h.cell) > q - 0.2 ? gr_put(h, c + vec2(0.0, k * 10.0), SO_R, GR_SHARD, GP_MILK, k < 1.0 ? 2 : 0) : vec4(0.0);
		return g.a > 0.0 ? g : gr_around(h, c + vec2(0.0, k * 6.0), 8.0, 0.2, 24.0 + k * 12.0, GR_DROP, GP_MILK, 0, 0);
	}
	float tip = b.warn ? min(floor(b.u * 6.0) * 0.32, 1.9) : 1.9;
	vec4 g = gr_put(h, c + vec2(0.0, mod(b.fr, 4.0) < 2.0 ? 0.0 : 2.0), vec2(cos(tip), sin(tip)), GR_BOTTLE, GP_MILK, 0);
	if (g.a > 0.0 && b.aft < 0.0) {
		return g;
	}
	if (b.warn) { // gotas que pingam e corações que sobem dos lados
		float t = mod(b.fr * 6.0, 48.0);
		g = b.u > 0.25 ? gr_put(h, gb_snap(c + vec2(26.0, 16.0 + t)), SO_R, GR_DROP, GP_MILK, 0) : vec4(0.0);
		if (g.a > 0.0) {
			return g;
		}
		for (int k = 0; k < 2; k++) {
			float y = mod(b.fr * 5.0 + float(k) * 45.0, 90.0);
			g = gr_put(h, gb_snap(h.o + vec2(k == 0 ? -58.0 : 58.0, 20.0 - y)), SO_R, GR_HEART, GP_HEART, y > 66.0 ? 1 : 0);
			if (g.a > 0.0) {
				return g;
			}
		}
		// Quanto falta: um aro de gotas que se fecha em volta dela.
		float turn = fract(b.a / TAU + 0.25);
		return abs(b.r - h.rad) < PX * 2.0 && fract(turn * 24.0) < 0.6 ? vec4(turn < b.u ? GR_RAMP[47] : SO_INK, 1.0) : vec4(0.0);
	}
	return bayer4(h.cell) > q ? gr_around(h, h.o, 7.0, 0.0, 40.0 + 70.0 * q, GR_HEART, GP_HEART, 0, 0) : vec4(0.0);
}

vec4 gym_goldenrod(Hz h, int n) {
	BC b = e4_bc(h, length(h.lp));
	EPal P = gr_pal();
	if (n == GF_K_SING) {
		return gr_sing(h, P, b);
	}
	if (n == GF_K_MOON) {
		return gr_fall(h, P, b, SO_R, GR_MOON, GP_MOON, 210.0, 24.0, GR_STAR, GP_MOON, 6.0);
	}
	if (n == GF_K_FIST) {
		return gr_fall(h, P, b, SO_R, GR_FIST, GP_FIST, 190.0, 30.0, GR_STAR, GP_STAR, 7.0);
	}
	if (n == GF_K_JAWS) {
		return gr_jaws(h, P, b);
	}
	if (n == GF_K_ROUGH) {
		return gr_rough(h, P, b);
	}
	if (n == GF_K_BUTT) {
		return gr_butt(h, P, b);
	}
	if (n == GF_K_PSY) {
		return gr_psy(h, P, b);
	}
	if (n == GF_K_STOMP) {
		return gr_stomp(h, P, b);
	}
	if (n == GF_K_SLAM) {
		return gr_fall(h, P, b, SO_R, GR_COW, GP_COW, 250.0, 14.0, GR_DROP, GP_MILK, 10.0);
	}
	if (n == GF_K_MILK) {
		return gr_milk(h, P, b);
	}
	if (n == GF_K_TAIL) {
		return gr_flyer(h, P, b, GR_TAIL + int(mod(floor(b.fr / 2.0), 2.0)), GP_TAIL, h.ax);
	}
	return n == GF_K_HEART ? gr_flyer(h, P, b, GR_HEART, GP_HEART, SO_R) : sk_basic(h);
}
