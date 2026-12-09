shader_type canvas_item;

// Chão da arena Elétrica (Ginásio de Vermilion, plano docs/plans/2026-12-09-kanto.md, fatia K5b; scripts/gym_arena.gd e
// scripts/arena_electric.gd). Um quad no mundo, por cima do terreno e do mato e por baixo de tudo que anda. Pixel art na
// grade de arte (SC_PX = 2), paletas dos dados (data/gyms.json, `floor` da arena Elétrica):
// - dentro do disco: a grade de placas (grid_n × grid_n, lado plate_size px, canto em grid_origin). Cada placa tem moldura
//   de cobre, junta escura e uma resistência em quadrados concêntricos com o borne no meio. O estado de cada placa vem de
//   pstate (4 placas por vec4): -1 sem placa, 0 parada, 1..2 carregando (a resistência acende de fora para dentro e a
//   moldura pisca cada vez mais rápido), 2..3 carregada (branca, tremendo, com faíscas), 3..4 descarga (clarão e raios que
//   atravessam a placa), 4..5 brilho que apaga (resistência azulada e marca de queimado);
// - fora das placas (sob os transformadores e na beira): chapa de aço xadrez com junta e rebites;
// - o anel: muro de aço com faixa de perigo e lâmpadas que correm em volta (na fúria, todas piscam em vermelho);
// - fora: o salão escuro, que some para o breu.
// GL Compatibility: só aritmética e hash, sem textura e sem leitura da tela (nada de BackBufferCopy).

#include "res://shaders/scenery_common.gdshaderinc"

uniform vec2 center = vec2(0.0);
uniform float radius = 416.0;
uniform vec3 stone[5];
uniform vec3 joint = vec3(0.1, 0.11, 0.13);
uniform vec3 line_col = vec3(0.95, 0.76, 0.19);
uniform vec3 rim[4];
uniform vec3 hall = vec3(0.07, 0.08, 0.09);
uniform vec3 plate[4];
uniform vec3 copper[3];
uniform vec3 charge = vec3(1.0, 0.82, 0.23);
uniform vec3 hot = vec3(1.0, 0.98, 0.88);
uniform vec3 arc = vec3(0.66, 0.91, 1.0);
uniform vec3 lamp = vec3(1.0, 0.29, 0.21);
// Fúria do ás (0..1): as lâmpadas do anel piscam juntas em vermelho.
uniform float rage = 0.0;
// Grade de placas (arena_electric.gd).
uniform vec2 grid_origin = vec2(0.0);
uniform float plate_size = 96.0;
uniform int grid_n = 0;
uniform vec4 pstate[21];

const float RING = 28.0;

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

int fdiv(int a, int b) {
	return int(floor(float(a) / float(b)));
}

vec3 stripe(ivec2 ap) {
	return (((ap.x + ap.y) / 3) & 1) == 0 ? rim[2] : rim[3];
}

// Chapa de aço xadrez (fora das placas): uma chapa por 16 px de arte, junta, bisel, rebites e traços do tread.
vec3 deck(ivec2 ap) {
	ivec2 cell = ivec2(fdiv(ap.x, 16), fdiv(ap.y, 16));
	ivec2 l = ap - cell * 16;
	float b = sc_bayer(ap);
	float tone = 1.5 + sc_hash(cell, 701) * 1.2 + sc_fbm(vec2(ap) / 110.0, 702) * 1.0 + (b - 0.5) * 0.45;
	int i = clamp(int(floor(tone)), 0, 4);
	vec3 c = stone[i];
	ivec2 c6 = ivec2(fdiv(ap.x, 6), fdiv(ap.y, 6));
	ivec2 q = ap - c6 * 6;
	bool slash = ((c6.x + c6.y) & 1) == 0;
	int u = slash ? q.x + q.y - 4 : q.x - q.y;
	if (q.x >= 1 && q.x <= 4 && q.y >= 1 && q.y <= 4) {
		if (u == 0) {
			c = stone[min(4, i + 1)];
		} else if (u == (slash ? 1 : -1)) {
			c = stone[max(0, i - 1)];
		}
	}
	if (l.x == 0 || l.y == 0) {
		c = joint;
	} else if (l.x == 1 || l.y == 1) {
		c = mix(c, stone[4], 0.4);
	}
	ivec2 r = ivec2(l.x < 8 ? l.x - 3 : l.x - 12, l.y < 8 ? l.y - 3 : l.y - 12);
	if (r == ivec2(0, 0)) {
		c = stone[4];
	} else if (r == ivec2(1, 1)) {
		c = joint;
	}
	return c;
}

// Raio irregular que atravessa a placa na horizontal (dir 0) ou na vertical (dir 1): distância (px de arte) ao raio.
float bolt(vec2 lp, float n, int dir, int seed, float t) {
	float along = dir == 0 ? lp.x : lp.y;
	float across = dir == 0 ? lp.y : lp.x;
	float frame = floor(t * 22.0);
	float k = along / 5.0;
	float j = sc_noise(vec2(k, frame + float(seed) * 7.0), 731 + seed) - 0.5;
	float base = n * (0.3 + 0.4 * sc_hash(ivec2(int(frame), seed), 732));
	return abs(across - base - j * n * 0.42);
}

// Uma placa. `l`: px de arte dentro da placa (0..n-1). `s`: estado (ver o cabeçalho).
vec3 plate_px(ivec2 ap, ivec2 l, int n, float s, int idx, float t) {
	float b = sc_bayer(ap);
	int edge = min(min(l.x, l.y), min(n - 1 - l.x, n - 1 - l.y));
	// Base: aço da placa em 2 tons por placa, com a resistência em quadrados concêntricos a cada 5 px.
	float tone = 1.0 + sc_hash(ivec2(idx, 3), 741) * 1.2 + (b - 0.5) * 0.4;
	vec3 c = plate[clamp(int(floor(tone)), 0, 3)];
	int ring_i = (edge - 4) / 5;
	int rings = (n / 2 - 4) / 5 + 1;
	bool coil = edge >= 4 && (edge - 4) % 5 == 0;
	bool post = edge >= n / 2 - 2;
	if (coil) {
		c = plate[3];
	}
	if (post) {
		c = copper[edge >= n / 2 - 1 ? 2 : 1];
	}
	// Moldura de cobre (2 px, luz em cima e à esquerda) e junta escura por dentro.
	bool frame = edge < 2;
	if (frame) {
		c = (l.x < 2 || l.y < 2) ? copper[2] : copper[0];
		if (edge == 1) {
			c = copper[1];
		}
	} else if (edge == 2) {
		c = joint;
	}
	if (s < 0.5) {
		return c;
	}
	if (s < 2.0) {
		// Carregando: a resistência acende de fora para dentro; a moldura pisca cada vez mais rápido.
		float u = s - 1.0;
		float lit = u * float(rings + 1);
		if (coil && float(ring_i) < lit) {
			c = mix(c, charge, 0.65 + 0.35 * step(0.5, fract(t * 8.0 + float(ring_i) * 0.3)));
		}
		float blink = step(0.5, fract(t * (2.0 + u * 10.0)));
		if (frame) {
			c = mix(c, charge, (0.35 + 0.6 * u) * blink);
		}
		if (!frame && !coil && !post) {
			c = mix(c, charge, 0.12 * u * u);
		}
		return c;
	}
	if (s < 3.0) {
		// Carregada: branca e amarela, tremendo, com faíscas soltas.
		float flick = 0.75 + 0.25 * sc_hash(ivec2(int(t * 30.0), idx), 742);
		c = mix(c, charge, 0.55 * flick);
		if (coil || frame || post) {
			c = mix(hot, charge, 0.25 * (1.0 - flick));
		}
		if (sc_hash(ap + ivec2(int(t * 40.0) * 13, 0), 743) < 0.012) {
			c = hot;
		}
		return c;
	}
	if (s < 4.0) {
		// Descarga: clarão que cai e raios que atravessam a placa.
		float u = s - 3.0;
		c = mix(c, hot, 0.85 * (1.0 - u));
		vec2 lp = vec2(l) + 0.5;
		float fn = float(n);
		float d0 = bolt(lp, fn, 0, idx, t);
		float d1 = bolt(lp, fn, 1, idx + 5, t);
		float d2 = bolt(lp, fn, 0, idx + 11, t);
		float d = min(min(d0, d1), d2);
		if (d < 1.0) {
			c = hot;
		} else if (d < 2.2) {
			c = arc;
		} else if (d < 3.4 && b < 0.5) {
			c = mix(c, arc, 0.6);
		}
		if (frame) {
			c = arc;
		}
		return c;
	}
	// Brilho que apaga: resistência azulada e o meio queimado.
	float u = clamp(s - 4.0, 0.0, 1.0);
	float k = 1.0 - u;
	if (coil || frame) {
		c = mix(c, arc, 0.7 * k);
	} else if (!post) {
		c = mix(c, c * 0.62, k * step(b, 0.6));
	}
	return c;
}

// Estado da placa `idx` (4 por vec4).
float state_of(int idx) {
	vec4 v = pstate[idx / 4];
	int k = idx - (idx / 4) * 4;
	return k == 0 ? v.x : (k == 1 ? v.y : (k == 2 ? v.z : v.w));
}

// Muro do anel: chapas de aço, faixa de perigo e as lâmpadas que correm em volta.
vec3 rim_px(ivec2 ap, vec2 rel, float u, float t) {
	ivec2 cell = ivec2(fdiv(ap.x, 8), fdiv(ap.y, 8));
	ivec2 l = ap - cell * 8;
	vec3 c = sc_hash(cell, 761) < 0.5 ? rim[0] : rim[1];
	if (l.x == 0 || l.y == 0) {
		c = rim[0] * 0.7;
	}
	if (u > 0.22 && u < 0.36) {
		c = stripe(ap);
	}
	// Lâmpadas: 48 em volta, numa caixa preta; uma luz amarela corre em volta (na fúria, todas piscam juntas em vermelho).
	float ang = atan(rel.y, rel.x);
	float slot = (ang + PI) / TAU * 48.0;
	int si = int(floor(slot));
	float fs = fract(slot);
	if (u > 0.48 && u < 0.7 && fs > 0.3 && fs < 0.7) {
		bool core = u > 0.53 && u < 0.65 && fs > 0.38 && fs < 0.62;
		int run = int(floor(t * 10.0));
		bool lit = rage > 0.5 ? fract(t * 5.0) < 0.5 : ((si + run) % 8 == 0 || (si + run) % 8 == 1);
		vec3 on_c = rage > 0.5 ? mix(lamp, hot, 0.25) : mix(charge, hot, 0.3);
		c = core ? (lit ? on_c : mix(rim[1], on_c, 0.18)) : rim[3];
	}
	return c;
}

void fragment() {
	ivec2 ap = ivec2(floor(wpos / SC_PX));
	vec2 snapped = (vec2(ap) + 0.5) * SC_PX;
	vec2 rel = snapped - center;
	float d = length(rel);
	float open = radius - RING;
	float b = sc_bayer(ap);
	float t = TIME;
	vec3 col;
	if (d < open) {
		col = deck(ap);
		bool on_plate = false;
		if (grid_n > 0) {
			int n = int(plate_size / SC_PX + 0.5);
			ivec2 o = ivec2(floor(grid_origin / SC_PX + 0.5));
			ivec2 q = ap - o;
			ivec2 pc = ivec2(fdiv(q.x, n), fdiv(q.y, n));
			if (pc.x >= 0 && pc.y >= 0 && pc.x < grid_n && pc.y < grid_n) {
				int idx = pc.y * grid_n + pc.x;
				float s = state_of(idx);
				if (s > -0.5) {
					on_plate = true;
					col = plate_px(ap, q - pc * n, n, s, idx, t);
				}
			}
		}
		if (!on_plate) {
			// Faixa pintada da beira (só fora das placas).
			if (abs(d - (open - 16.0)) < 3.0) {
				col = stripe(ap);
			}
		}
		// Sombra do anel sobre o chão (mais forte em cima) e oclusão perto da borda.
		float near = open - d;
		float k = rel.y < 0.0 ? 30.0 : 14.0;
		if (near < k * (0.6 + b * 0.4)) {
			col *= 0.72;
		} else if (near < k * 1.6 * (0.6 + b * 0.4)) {
			col *= 0.86;
		}
	} else if (d < radius + 40.0) {
		float u = (d - open) / (radius + 40.0 - open);
		col = rim_px(ap, rel, u, t);
		col *= mix(0.78, 1.06, smoothstep(0.0, 0.7, u));
	} else {
		// Salão: chapas grandes e apagadas que somem no escuro.
		ivec2 big = ivec2(floor(vec2(ap) / 16.0));
		col = hall * (0.85 + sc_hash(big, 781) * 0.3);
		ivec2 l = ap - big * 16;
		if (l.x == 0 || l.y == 0) {
			col *= 0.7;
		}
		float fade = smoothstep(radius + 40.0, radius + 520.0, d + (b - 0.5) * 40.0);
		col *= mix(0.9, 0.25, fade);
	}
	COLOR = vec4(col, 1.0);
}
