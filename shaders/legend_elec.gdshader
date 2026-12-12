shader_type canvas_item;
render_mode unshaded, blend_mix;

// Perigos do Zapdos em pixel art (plano docs/plans/2026-12-10-ataques-dos-lendarios.md, passo visual; skins 7..12 de
// LegendHazards). Um quad por perigo (scripts/legend_hazard_art.gd); formato dos dados em legend_common.gdshaderinc.
// A forma desenhada é a mesma de LegendHazards._overlaps (sem o raio do jogador). Paleta elétrica curta: azul-noite no
// contorno, índigo no aviso, âmbar/amarelo/amarelo-claro/branco no raio, azul elétrico no brilho. Os raios tremem a
// 20 quadros por segundo (novo sorteio do ziguezague), como no pixel art do jogo.

const vec3 K_OUT = vec3(0.06, 0.05, 0.16);   // contorno: azul-noite
const vec3 K_DEEP = vec3(0.14, 0.15, 0.44);  // aviso: índigo
const vec3 E_BLUE = vec3(0.30, 0.46, 1.00);  // brilho azul elétrico
const vec3 E_AMB = vec3(0.80, 0.55, 0.02);   // âmbar
const vec3 E_YEL = vec3(1.00, 0.84, 0.12);   // amarelo
const vec3 E_PALE = vec3(1.00, 0.96, 0.50);  // amarelo-claro
const vec3 K_WHITE = vec3(1.00, 1.00, 1.00);
const vec3 W_HI = E_YEL;
const vec3 W_LO = E_AMB;

#include "res://shaders/legend_common.gdshaderinc"

// Núcleo do raio pela distância à poligonal: branco, amarelo-claro, amarelo e um halo âmbar pontilhado.
bool bolt_px(inout vec4 acc, float d, float core, vec2 cell) {
	if (d < core) {
		acc = vec4(K_WHITE, 1.0);
	} else if (d < core + 1.5) {
		acc = vec4(E_PALE, 1.0);
	} else if (d < core + 3.0) {
		acc = vec4(E_YEL, 1.0);
	} else if (d < core + 5.0 && bayer4(cell) < 0.5) {
		acc = vec4(E_AMB, 1.0);
	} else {
		return false;
	}
	return true;
}

// Área carregada: faíscas soltas de 1 pixel de arte que piscam (azul, amarelo-claro e branco), sem fundo: o chão e os
// sprites aparecem entre elas. `glow` ~0,1 = densidade base.
void charged_fill(inout vec4 acc, vec2 p, float tm, float glow) {
	float frame = floor(tm * 20.0);
	float g = grain(p, vec2(0.0), clamp(glow * 4.5, 0.0, 0.9), frame * 0.37, false, tm * 2.0);
	if (g > 0.0) {
		float k = h21(floor(p / 6.0) + frame);
		acc = vec4(k < 0.5 ? E_BLUE : (k < 0.85 ? E_PALE : K_WHITE), 1.0);
	}
}

// Estouro de faíscas em volta de `e` (fora da forma): raios curtos em 8 direções que mudam a cada quadro de raio.
bool spark_burst(inout vec4 acc, vec2 e, float size, float frame) {
	float er = length(e);
	if (er > size || er < 3.0) {
		return false;
	}
	float a = ang(e) / 6.2832 * 8.0;
	float sect = floor(a);
	float hs = h21(vec2(sect, frame));
	float L = size * (0.45 + 0.55 * hs);
	if (er < L && abs(fract(a) - 0.5) * er * 0.785 < 1.0) {
		acc = vec4(er < L * 0.5 ? K_WHITE : E_YEL, 1.0);
		return true;
	}
	return false;
}

// --- Choque do Trovão: 7 linhas finas em leque ---

vec4 sk_shock(Hz h) {
	vec2 lp = h.lp;
	float sd = sd_capsule(lp, h.len, h.rad);
	float hw = h.rad * 0.5;
	vec4 acc = vec4(0.0);
	float frame = floor(h.tm * 20.0);
	if (h.tm < h.tele) {
		if (sd >= PX) {
			return acc;
		}
		float u = h.tm / h.tele;
		if (sd < 0.0) {
			warn_fill(acc, h.cell, u, false);
			// fio de estática no eixo: pontilhado âmbar e uma faísca que corre para fora
			if (abs(lp.y) < 1.0 && u > 0.3 && fract(lp.x / 6.0) < 0.34) {
				acc = vec4(E_AMB, 1.0);
			}
			float run = fract((lp.x - h.tm * 380.0) / 70.0);
			if (abs(lp.y) < 2.0 && run < 0.06) {
				acc = vec4(E_PALE, 1.0);
			}
		}
		warn_edge(acc, sd, lp.x, u, h.tm, false);
		return acc;
	}
	float st = h.tm - h.tele;
	if (h.extra > 0.5 && sd >= PX) {
		// faíscas na haste que segurou o choque
		spark_burst(acc, lp - vec2(h.len, 0.0), 20.0 * min(st / 0.05, 1.0), frame);
		return acc;
	}
	if (sd >= 0.0) {
		return rim_dash(sd, h.cell) ? vec4(K_OUT, 1.0) : acc;
	}
	if (sd >= 0.0) {
		return acc;
	}
	if (st < 0.05) {
		return grain(h.rel, vec2(0.0), 0.9, 1.0, true, 0.0) > 0.0 ? vec4(sd > -PX ? E_YEL : K_WHITE, 1.0) : acc;
	}
	charged_fill(acc, h.rel, h.tm, 0.12);
	float seed = ang(h.ax) * 7.0 + frame;
	float d = zig(lp, hw - 3.0, 16.0, seed, 0.0);
	if (!bolt_px(acc, d, 1.0, h.cell)) {
		// galho fino que nasce de alguns nós
		float k = floor(lp.x / 16.0);
		if (h21(vec2(k, seed + 3.0)) > 0.55 && zig(lp, hw - 2.0, 8.0, seed + 9.0, 0.0) < 0.8) {
			acc = vec4(E_YEL, 1.0);
		}
	}
	if (sd > -PX && fract((h.cell.x + h.cell.y) / 8.0) < 0.5) {
		acc = vec4(E_AMB, 1.0);
	}
	return acc;
}

// --- Bico Broca: faixa larga; o Zapdos investe por ela girando como uma broca ---

vec4 sk_drill(Hz h) {
	vec2 lp = h.lp;
	float w = h.rad;
	float hw = w * 0.5;
	float sd = sd_capsule(lp, h.len, w);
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
			if (warn_arrows(lp, hw - 6.0, locked ? 300.0 : 130.0, h.tm)) {
				acc = vec4(locked ? K_WHITE : E_YEL, 1.0);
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
	float frame = floor(h.tm * 20.0);
	// a ponta da broca: onde o Zapdos está (1700 px/s, legend_brain._cast_drill)
	float fx = min(st * 1700.0, h.len);
	float y = abs(lp.y) / hw;
	if (lp.x < fx) {
		// rastro da broca: faixas em espiral (curvas, como um cone girando visto de cima) correndo para trás, mais
		// claras no meio, índigo na borda; perto do Zapdos fica vazado no meio para o corpo dele aparecer
		float curl = hw * 0.8 * y * y * sign(lp.y);
		float s = fract((lp.x + curl) / 18.0 + st * 10.0);
		s = fract(s + (bayer4(h.cell) - 0.5) * 0.08);
		// só as cristas das faixas acendem (fios de 1–2 px); entre elas, faíscas que correm para trás
		if (s < 0.12) {
			acc = vec4(y > 0.74 ? E_BLUE : (s < 0.05 ? K_WHITE : E_YEL), 1.0);
		} else if (grain(lp, vec2(-st * 600.0, 0.0), 0.35, 4.0, false, h.tm) > 0.0) {
			acc = vec4(y > 0.6 ? E_BLUE : E_PALE, 1.0);
		}
		float near = fx - lp.x;
		if (near < 30.0 && y < 0.62) {
			acc = vec4(0.0); // vazado perto do Zapdos: o corpo dele aparece
		}
		// faíscas soltas pela borda do redemoinho
		if (y > 0.5 && h21(floor(lp / 4.0) + frame) > 0.93) {
			acc = vec4(K_WHITE, 1.0);
		}
	} else {
		// à frente da broca: a faixa toda já fere — carregada, com o raio-guia tremendo
		charged_fill(acc, h.rel, h.tm, 0.1);
		bolt_px(acc, zig(lp, 6.0, 20.0, frame, 0.0), 0.5, h.cell);
	}
	if (sd > -PX && fract((h.cell.x + h.cell.y) / 8.0) < 0.5) {
		acc = vec4(E_AMB, 1.0);
	}
	return acc;
}

// --- Trovoada: sombra de nuvem no chão; o raio cai do céu no centro ---

vec4 sk_thunder(Hz h) {
	vec2 lp = h.lp;
	float r = h.rad;
	float d = length(lp);
	float sd = d - r;
	vec4 acc = vec4(0.0);
	float frame = floor(h.tm * 20.0);
	if (h.tm < h.tele) {
		if (sd >= PX) {
			return acc;
		}
		float u = h.tm / h.tele;
		if (sd < 0.0) {
			// a sombra da nuvem escurece em degraus; mira que fecha até o centro
			float lv = floor(clamp(u, 0.0, 0.999) * 4.0);
			if (bayer4(h.cell) < 0.12 + 0.08 * lv) {
				acc = vec4(K_OUT, 0.8);
			}
			float rr = r * (1.0 - u) + 6.0;
			if (abs(d - rr) < 1.0 && fract(ang(lp) * 4.0 / 3.14159 + h.tm) < 0.6) {
				acc = vec4(E_YEL, 1.0);
			}
			if ((abs(lp.x) < 1.0 || abs(lp.y) < 1.0) && d < 8.0 + 6.0 * u) {
				acc = vec4(u > 0.75 && fract(h.tm * 8.0) < 0.5 ? K_WHITE : E_YEL, 1.0);
			}
		}
		warn_edge(acc, sd, ang(lp) * r, u, h.tm, false);
		return acc;
	}
	float st = h.tm - h.tele;
	// o raio: ziguezague vertical do céu até o centro, grosso nos primeiros 0,15 s e depois tremendo fino
	if (lp.y < 0.0) {
		float fade = st < 0.15 ? 1.0 : (fract(h.tm * 15.0) < 0.5 ? 0.5 : 0.0);
		if (fade > 0.0) {
			vec2 q = vec2(-lp.y, lp.x);
			float amp = 4.0 + min(-lp.y, 120.0) * 0.12;
			float db = zig(q, amp, 26.0, h.seed * 3.0 + frame, 0.0);
			if (bolt_px(acc, db, fade > 0.9 ? 1.5 : 0.5, h.cell)) {
				if (-lp.y > 200.0 && bayer4(h.cell) > 0.5) {
					acc = vec4(0.0);
				}
				return acc;
			}
		}
	}
	if (sd >= 0.0) {
		return rim_dash(sd, h.cell) ? vec4(K_OUT, 1.0) : acc;
	}
	if (sd >= 0.0) {
		return acc;
	}
	if (st < 0.06) {
		return grain(h.rel, vec2(0.0), 0.9, 1.0, true, 0.0) > 0.0 ? vec4(d < r * 0.6 ? K_WHITE : E_PALE, 1.0) : acc;
	}
	// chão eletrizado: teia de faíscas que se refaz a cada quadro de raio, clarão no centro
	charged_fill(acc, h.rel, h.tm, 0.08);
	float cr = cracks(h.rel, 18.0, h.seed + frame * 1.7);
	if (vnoise(h.rel * 0.07 + frame * 2.3) < 0.35 - 0.3 * (1.0 - d / r)) {
		cr += 6.0;
	}
	if (cr < 1.0) {
		acc = vec4(d < r * 0.5 ? K_WHITE : E_YEL, 1.0);
	} else if (cr < 2.2 && bayer4(h.cell) < 0.5) {
		acc = vec4(E_AMB, 1.0);
	}
	if (d < 7.0 + 4.0 * fract(h.tm * 10.0)) {
		acc = vec4(K_WHITE, 1.0);
	}
	float sw = 8.0 + st * 260.0;
	if (abs(d - sw) < 1.5 && sw < r - 2.0) {
		acc = vec4(E_PALE, 1.0);
	}
	if (sd > -PX && fract((h.cell.x + h.cell.y) / 8.0) < 0.5) {
		acc = vec4(E_AMB, 1.0);
	}
	return acc;
}

// --- Canhão Zap: bola de plasma que persegue ---

vec4 sk_orb(Hz h) {
	vec2 lp = h.lp;
	float r = h.rad;
	float d = length(lp);
	float sd = d - r;
	vec4 acc = vec4(0.0);
	float frame = floor(h.tm * 20.0);
	if (h.tm < h.tele) {
		float u = h.tm / h.tele;
		if (sd < PX) {
			if (sd < 0.0) {
				warn_fill(acc, h.cell, u, false);
			}
			warn_edge(acc, sd, ang(lp) * r, u, h.tm, false);
		}
		// a carga se junta: faíscas que convergem e um núcleo que cresce
		for (int k = 0; k < 6; k++) {
			float a = float(k) * 1.0472 + h.tm * 3.0;
			vec2 c = vec2(cos(a), sin(a)) * (r + 8.0) * (1.0 - u);
			vec2 q = abs(lp - c);
			if (q.x < 2.0 && q.y < 2.0) {
				acc = vec4(E_PALE, 1.0);
			}
		}
		float core = 3.0 + r * 0.55 * u;
		if (d < core) {
			acc = vec4(d < core - 3.0 ? K_WHITE : E_YEL, 1.0);
		} else if (d < core + PX) {
			acc = vec4(K_OUT, 1.0);
		}
		// rumo: pontilhado até onde a bola vai sair
		if (lp.x > r + 4.0 && lp.x < r + 4.0 + 40.0 * u && abs(lp.y) < 1.0 && fract((lp.x - h.tm * 90.0) / 10.0) < 0.5) {
			acc = vec4(E_YEL, 1.0);
		}
		return acc;
	}
	float st = h.tm - h.tele;
	// rastro: ziguezague curto que some para trás
	if (lp.x < 0.0 && sd >= 0.0) {
		float back = -lp.x / (r + 34.0);
		if (back < 1.0 && bayer4(h.cell) > back) {
			float dz = zig(vec2(-lp.x, lp.y), r * 0.5 * (1.0 - back), 10.0, frame, 0.0);
			if (dz < 1.2) {
				acc = vec4(back < 0.5 ? E_PALE : E_YEL, 1.0);
			}
		}
	}
	// coroa: faíscas soltas logo fora da bola
	if (sd >= PX && sd < 7.0) {
		float a = ang(lp);
		float sect = floor(a / 6.2832 * 12.0 + frame * 0.37);
		if (h21(vec2(sect, frame)) > 0.6 && abs(fract(a / 6.2832 * 12.0 + frame * 0.37) - 0.5) < 0.16) {
			acc = vec4(sd < 4.0 ? E_YEL : E_AMB, 1.0);
		}
	}
	if (sd >= 0.0) {
		return rim_dash(sd, h.cell) ? vec4(K_OUT, 1.0) : acc;
	}
	if (sd >= 0.0) {
		return acc;
	}
	// bola de plasma: núcleo sólido pequeno (35% do raio), filamentos girando e faíscas até a borda que fere
	float y = d / r;
	float rot = st * 5.0;
	vec2 q = vec2(cos(rot) * lp.x + sin(rot) * lp.y, -sin(rot) * lp.x + cos(rot) * lp.y);
	if (y < 0.35) {
		acc = vec4(y < 0.2 ? K_WHITE : E_PALE, 1.0);
	} else if (y < 0.45) {
		acc = vec4(E_YEL, 1.0);
	} else if (cracks(q, 11.0, frame) < 0.9 && y < 0.92) {
		acc = vec4(y < 0.7 ? K_WHITE : E_YEL, 1.0);
	} else if (grain(q, vec2(0.0), 0.6, frame, false, h.tm * 3.0) > 0.0) {
		acc = vec4(E_BLUE, 1.0);
	}
	if (h.act - st < 0.25 && fract(h.tm * 12.0) < 0.5 && acc.a > 0.0) {
		acc = vec4(K_WHITE, 1.0);
	}
	return acc;
}

// --- Para-raios: arco elétrico entre duas hastes ---

vec4 sk_arc(Hz h) {
	vec2 lp = h.lp;
	float len = h.len;
	float hw = h.rad * 0.5;
	float sd = sd_capsule(lp, len, h.rad);
	vec4 acc = vec4(0.0);
	float frame = floor(h.tm * 20.0);
	if (h.tm < h.tele) {
		if (sd >= PX) {
			return acc;
		}
		float u = h.tm / h.tele;
		if (sd < 0.0) {
			warn_fill(acc, h.cell, u, false);
			// fio de estática que cresce das duas hastes até se encontrar no meio
			float g = len * 0.5 * min(u * 1.15, 1.0);
			if ((lp.x < g || lp.x > len - g) && zig(lp, 3.0, 10.0, frame, len) < 0.8) {
				acc = vec4(u > 0.8 && fract(h.tm * 8.0) < 0.5 ? K_WHITE : E_YEL, 1.0);
			}
		}
		warn_edge(acc, sd, lp.x, u, h.tm, false);
		// faíscas pulando nas pontas (as hastes acesas)
		vec2 e0 = lp;
		vec2 e1 = lp - vec2(len, 0.0);
		if (min(length(e0), length(e1)) < 9.0 && h21(floor(lp / 4.0) + frame) > 0.7) {
			acc = vec4(E_PALE, 1.0);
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
		return grain(h.rel, vec2(0.0), 0.9, 1.0, true, 0.0) > 0.0 ? vec4(sd > -PX ? E_YEL : K_WHITE, 1.0) : acc;
	}
	// três fios trançados presos nas hastes, refeitos a cada quadro de raio
	charged_fill(acc, h.rel, h.tm, 0.14);
	float d0 = zig(lp, hw - 4.0, 22.0, frame, len);
	float d1 = zig(lp, hw - 3.0, 14.0, frame + 31.0, len);
	float d2 = zig(lp, hw - 3.0, 18.0, frame + 57.0, len);
	if (min(d1, d2) < 0.9) {
		acc = vec4(E_YEL, 1.0);
	}
	bolt_px(acc, d0, 1.5, h.cell);
	if (sd > -PX && fract((h.cell.x + h.cell.y) / 8.0) < 0.5) {
		acc = vec4(E_AMB, 1.0);
	}
	return acc;
}

// --- Alta Voltagem: as faixas do circuito se carregam em anel ---

vec4 sk_volt(Hz h) {
	vec2 lp = h.lp;
	float r = h.len;
	float d = length(lp);
	float a = ang(lp);
	float sd = abs(d - r) - h.thick * 0.5;
	vec4 acc = vec4(0.0);
	if (sd >= PX) {
		return acc;
	}
	float frame = floor(h.tm * 20.0);
	if (h.tm < h.tele) {
		float u = h.tm / h.tele;
		if (sd < 0.0) {
			warn_fill(acc, h.cell, u, false);
			// sulcos do circuito: 4 trilhas concêntricas; a carga corre por elas em arcos longos, mais rápida perto do fim
			float v = d - r + h.thick * 0.5;
			float lane = floor(v / (h.thick * 0.25));
			float lv = v - (lane + 0.5) * h.thick * 0.25;
			if (abs(lv) < 1.0) {
				float dirn = mod(lane, 2.0) < 1.0 ? 1.0 : -1.0;
				float run = fract((a * d * dirn - h.tm * (110.0 + 160.0 * u)) / 90.0 + h21(vec2(lane, 2.0)));
				acc = run < 0.18 + 0.3 * u ? vec4(run < 0.05 ? K_WHITE : E_YEL, 1.0) : vec4(K_OUT, 0.8);
			}
		}
		warn_edge(acc, sd, a * r, u, h.tm, false);
		return acc;
	}
	if (sd >= 0.0) {
		return rim_dash(sd, h.cell) ? vec4(K_OUT, 1.0) : acc;
	}
	float st = h.tm - h.tele;
	if (st < 0.05) {
		return grain(h.rel, vec2(0.0), 0.9, 1.0, true, 0.0) > 0.0 ? vec4(sd > -PX ? E_YEL : K_WHITE, 1.0) : acc;
	}
	// plasma: teia de raios que se refaz a cada quadro, mais densa perto do meio da faixa
	charged_fill(acc, h.rel, h.tm, 0.12);
	float cr = cracks(h.rel, 30.0, frame * 1.3 + 0.5);
	float mid = abs(d - r) / (h.thick * 0.5);
	// só parte das arestas acende em cada quadro: raios que se ramificam, não uma colmeia
	if (vnoise(h.rel * 0.035 + frame * 3.1) < 0.56) {
		cr += 6.0;
	}
	if (cr < 1.0) {
		acc = vec4(mid < 0.5 ? K_WHITE : E_PALE, 1.0);
	} else if (cr < 2.4) {
		acc = vec4(E_YEL, 1.0);
	}
	if (sd > -PX && fract((h.cell.x + h.cell.y) / 8.0) < 0.5) {
		acc = vec4(E_AMB, 1.0);
	}
	return acc;
}

void fragment() {
	Hz h = hz_load(v_world, v_slot);
	vec4 col;
	if (h.skin == 7) {
		col = sk_shock(h);
	} else if (h.skin == 8) {
		col = sk_drill(h);
	} else if (h.skin == 9) {
		col = sk_thunder(h);
	} else if (h.skin == 10) {
		col = sk_orb(h);
	} else if (h.skin == 11) {
		col = sk_arc(h);
	} else if (h.skin == 12) {
		col = sk_volt(h);
	} else {
		col = sk_basic(h);
	}
	if (col.a <= 0.001) {
		discard;
	}
	COLOR = hz_league(h, col);
}
