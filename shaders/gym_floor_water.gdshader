shader_type canvas_item;

// Chão da arena de Água (Ginásio de Cerulean, plano docs/plans/2026-12-09-kanto.md, fatia K5; scripts/gym_arena.gd e
// scripts/arena_water.gd). Um quad no mundo, por cima do terreno e do mato e por baixo de tudo que anda. Pixel art na grade
// de arte (SC_PX = 2), paletas dos dados (data/gyms.json, `floor` da arena de Água):
// - dentro do disco: lajes de cerâmica azulada (8 × 8 px de arte) com rejunte, bisel e o reflexo suave e trêmulo das
//   claraboias do teto no piso molhado; a faixa pintada da borda;
// - a piscina do meio (pool_rect) com borda de azulejo, fundo com as raias, cáusticas que andam e brilhos;
// - as poças da maré (puds: centro, raio agora, raio máximo): água rasa sobre a cerâmica, borda de espuma que ondula,
//   anéis que andam, o piso molhado em volta e a marca da cheia (até onde a água chega) pontilhada;
// - as faixas de correnteza (lanes + lane_state): no aviso, a borda tracejada e setas apagadas que piscam; correndo, uma
//   lâmina d'água com riscos de espuma e setas que andam no sentido da faixa;
// - o anel: muro de azulejo (barra azul embaixo, branco em cima); fora: o salão escuro, que some para o breu.
// GL Compatibility: só aritmética e hash, sem textura e sem leitura da tela (nada de BackBufferCopy).

#include "res://shaders/scenery_common.gdshaderinc"

uniform vec2 center = vec2(0.0);
uniform float radius = 416.0;
uniform vec3 stone[5];
uniform vec3 joint = vec3(0.23, 0.33, 0.4);
uniform vec3 line_col = vec3(0.95, 0.97, 0.98);
uniform vec3 rim[4];
uniform vec3 hall = vec3(0.07, 0.16, 0.23);
uniform vec3 water[4];
uniform vec3 foam = vec3(0.91, 0.97, 1.0);
uniform vec3 coping[3];
uniform vec3 lane = vec3(0.87, 0.96, 1.0);
// Fúria do ás (0..1): o anel ganha um brilho quente que pulsa.
uniform float rage = 0.0;
// Maré (arena_water.gd): piscina (x0, y0, x1, y1 no mundo), poças (x, y, raio agora, raio máximo), nível 0..1.
uniform vec4 pool_rect = vec4(0.0);
uniform vec4 puds[12];
uniform int pud_n = 0;
uniform float edge = 10.0;
uniform float tide = 0.0;
// Correnteza: (sentido x, sentido y, deslocamento pela normal, meia-largura) e o estado (0 parada; 0..1 aviso; 1..2
// correndo); lane_k = força de agora sobre a normal (as setas andam mais rápido na fúria).
uniform vec4 lanes[4];
uniform float lane_state[4];
uniform int lane_n = 0;
uniform float lane_k = 1.0;

const float RING = 28.0;
const int TILE_ART = 8;

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

int fdiv(int a, int b) {
	return int(floor(float(a) / float(b)));
}

// Cerâmica: lajotas quadradas de 8 px de arte, rejunte de 1 px, luz em cima e à esquerda; algumas lajotas mais escuras
// (manchas de cal) e lascas raras.
vec3 tiles(ivec2 ap) {
	ivec2 cell = ivec2(fdiv(ap.x, TILE_ART), fdiv(ap.y, TILE_ART));
	ivec2 l = ap - cell * TILE_ART;
	float b = sc_bayer(ap);
	float tone = 1.7 + sc_hash(cell, 601) * 0.9 + sc_fbm(vec2(ap) / 120.0, 602) * 1.1 + (b - 0.5) * 0.45;
	int i = clamp(int(floor(tone)), 0, 4);
	vec3 c = stone[i];
	if (l.x == 0 || l.y == 0) {
		c = joint;
	} else if (l.y == 1 || l.x == 1) {
		c = stone[min(4, i + 1)];
	} else if (l.y == TILE_ART - 1 || l.x == TILE_ART - 1) {
		c = mix(c, joint, 0.35);
	}
	if (sc_hash(cell, 603) < 0.05 && l.x > 1 && l.y > 1) {
		c = mix(c, joint, 0.3);
	}
	if (sc_hash(ap, 604) < 0.012) {
		c = mix(c, joint, 0.5);
	}
	return c;
}

// Reflexo das claraboias no piso molhado: retângulos claros, compridos, que tremem devagar (sem ler a tela). Devolve 0..1.
float skylight(ivec2 ap, float t) {
	vec2 p = vec2(ap);
	float wob = sin(p.y * 0.21 + t * 1.3) * 1.5 + sin(p.y * 0.07 - t * 0.6) * 1.0;
	vec2 q = vec2(p.x + wob, p.y);
	vec2 cell = floor(q / vec2(72.0, 96.0));
	vec2 l = q - cell * vec2(72.0, 96.0);
	if (sc_hash(ivec2(cell), 611) < 0.45) {
		return 0.0;
	}
	vec2 c = vec2(36.0, 48.0);
	vec2 d = abs(l - c) / vec2(9.0, 22.0);
	float m = max(d.x, d.y);
	// Caixilho: uma cruz mais escura no meio do reflexo.
	if (abs(l.x - c.x) < 0.8 || abs(l.y - c.y) < 0.8) {
		m = max(m, 0.92);
	}
	float k = 1.0 - smoothstep(0.55, 1.0, m);
	return k * (0.75 + 0.25 * sin(t * 0.9 + cell.x * 1.7 + cell.y));
}

// Água: tom pela profundidade (0 fundo, 3 raso), cáusticas em rede que andam, brilhos que piscam.
vec3 water_px(ivec2 ap, float depth, float t) {
	vec2 p = vec2(ap);
	float b = sc_bayer(ap);
	float n = sc_fbm(p / 26.0 + vec2(t * 0.05, t * 0.03), 621) + (b - 0.5) * 0.25;
	float tone = (1.0 - depth) * 2.4 + n * 1.2;
	vec3 c = water[clamp(int(floor(tone)), 0, 3)];
	float c1 = sc_fbm(p / 15.0 + vec2(t * 0.22, t * 0.15), 622);
	float c2 = sc_fbm(p / 15.0 - vec2(t * 0.17, -t * 0.11), 623);
	float v = abs(c1 - c2);
	if (v < 0.018) {
		c = mix(c, foam, 0.42);
	} else if (v < 0.04 && b < 0.5) {
		c = mix(c, water[3], 0.45);
	}
	if (((ap.x & 3) == 1) && ((ap.y & 3) == 2) && sin(t * 2.3 + sc_hash(ap >> 2, 624) * 60.0) > 0.985) {
		c = foam;
	}
	return c;
}

// Piscina: borda de azulejo (coping) de 6 px de arte em volta do retângulo; dentro, água funda com as raias do fundo.
// Devolve true se o pixel é da piscina ou da borda.
bool pool(vec2 w, ivec2 ap, float t, inout vec3 col) {
	if (pool_rect.z <= pool_rect.x) {
		return false;
	}
	float lip = 6.0 * SC_PX;
	vec2 lo = pool_rect.xy;
	vec2 hi = pool_rect.zw;
	if (w.x < lo.x - lip || w.y < lo.y - lip || w.x > hi.x + lip || w.y > hi.y + lip) {
		return false;
	}
	bool inside = w.x >= lo.x && w.y >= lo.y && w.x <= hi.x && w.y <= hi.y;
	if (!inside) {
		// Borda: azulejos de 6 px de arte; a fiada de dentro é a faixa azul.
		float dd = max(max(lo.x - w.x, w.x - hi.x), max(lo.y - w.y, w.y - hi.y));
		ivec2 cell = ivec2(fdiv(ap.x, 6), fdiv(ap.y, 6));
		ivec2 l = ap - cell * 6;
		vec3 c = (sc_hash(cell, 631) < 0.5) ? coping[0] : coping[1];
		if (l.x == 0 || l.y == 0) {
			c = mix(coping[0], joint, 0.45);
		}
		if (dd < 2.5) {
			c = coping[2];
		} else if (dd > lip - 2.5) {
			c = mix(c, joint, 0.5);
		}
		col = c;
		return true;
	}
	// Profundidade: mais funda no meio; parede interna escura nos 3 px de cima (sombra da borda).
	vec2 rel = (w - (lo + hi) * 0.5) / ((hi - lo) * 0.5);
	float depth = clamp(1.0 - max(abs(rel.x), abs(rel.y)), 0.0, 1.0);
	vec3 c = water_px(ap, 0.35 + depth * 0.65, t);
	// Raias pintadas no fundo, tremidas pela superfície.
	float wob = sin(w.y * 0.06 + t * 1.6) * 2.0;
	float lane_x = mod(w.x - lo.x + wob, 64.0);
	if (lane_x > 30.0 && lane_x < 34.0 && abs(rel.y) < 0.8) {
		c = mix(c, water[0] * 0.75, 0.7);
	}
	if (w.y - lo.y < 6.0) {
		c = mix(c, water[0] * 0.6, 0.6);
	}
	col = c;
	return true;
}

// Poças da maré sobre a cerâmica. `col` entra como o piso e sai molhado/alagado.
void puddles(vec2 w, ivec2 ap, float t, inout vec3 col) {
	float b = sc_bayer(ap);
	float wob = 0.0;
	bool wob_done = false;
	bool flood = false;
	bool rim_foam = false;
	float wet = 0.0;
	float mark = 0.0;
	float ring = 0.0;
	for (int i = 0; i < 12; i++) {
		if (i >= pud_n) {
			break;
		}
		vec4 p = puds[i];
		float d = distance(w, p.xy);
		float r = p.z;
		// Marca da cheia: pontilhado onde a água vai chegar (só quando ainda não chegou).
		if (r < p.w - 6.0 && abs(d - p.w) < 1.5 && sc_hash(ap, 642) < 0.6) {
			mark = 1.0;
		}
		if (r <= 0.5 || d > r + edge + 16.0) {
			continue;
		}
		if (!wob_done) {
			// A borda ondula (só calculado perto de uma poça).
			wob = (sc_fbm(vec2(ap) / 9.0 + vec2(t * 0.25, 0.0), 641) - 0.5) * 2.0 * edge;
			wob_done = true;
		}
		float de = d + wob;
		if (de < r) {
			flood = true;
			if (de > r - 3.0) {
				rim_foam = true;
			}
			// Anéis que saem do meio da poça.
			float k = fract((d - t * 18.0) / 26.0);
			if (k < 0.07 && d < r - 6.0) {
				ring = 1.0;
			}
		} else if (de < r + 16.0) {
			wet = max(wet, 1.0 - (de - r) / 16.0);
		}
	}
	if (flood) {
		// Água rasa: a cerâmica aparece por baixo, puxada para o azul.
		vec3 sh = water_px(ap, 0.2, t);
		col = mix(col * vec3(0.62, 0.78, 0.92), sh, 0.62);
		if (ring > 0.5) {
			col = mix(col, foam, 0.45);
		}
		if (rim_foam) {
			col = b < 0.75 ? foam : water[3];
		}
		return;
	}
	if (wet > 0.0 && wet > b * 0.9) {
		col *= vec3(0.78, 0.86, 0.94); // piso molhado em volta
	}
	if (mark > 0.5) {
		col = mix(col, joint, 0.55);
	}
}

// Faixas de correnteza.
void currents(vec2 rel, ivec2 ap, float t, inout vec3 col) {
	float b = sc_bayer(ap);
	for (int k = 0; k < 4; k++) {
		if (k >= lane_n) {
			break;
		}
		float st = lane_state[k];
		if (st <= 0.0) {
			continue;
		}
		vec2 dir = lanes[k].xy;
		vec2 nrm = vec2(-dir.y, dir.x);
		float u = dot(rel, nrm) - lanes[k].z;
		float hw = lanes[k].w;
		float au = abs(u);
		if (au > hw + 2.0) {
			continue;
		}
		float s = dot(rel, dir);
		if (st <= 1.0) {
			// Aviso: borda tracejada e setas paradas que piscam, mais fortes perto da hora.
			float blink = 0.55 + 0.45 * step(0.5, fract(t * (2.0 + st * 3.0)));
			if (au > hw - 3.0 && fract(s / 24.0) < 0.55) {
				col = mix(col, lane, 0.75 * blink * (0.4 + 0.6 * st));
			}
			float ch = fract((s + au * 0.8) / 72.0);
			if (ch < 0.09 && au < hw * 0.62) {
				col = mix(col, lane, 0.55 * blink * (0.3 + 0.7 * st));
			}
			continue;
		}
		// Correndo: lâmina d'água, riscos de espuma e setas que andam no sentido da faixa.
		float fade = 1.0 - smoothstep(1.85, 2.0, st);
		float speed = 120.0 * lane_k;
		vec3 sheet = water_px(ap, 0.45, t);
		if (au < hw) {
			col = mix(col, sheet, 0.6 * fade);
		}
		float row = floor(u / 6.0);
		float streak = fract((s - t * speed * (1.0 + sc_hash(ivec2(int(row), k), 651) * 0.6)) / 46.0 + sc_hash(ivec2(int(row), k), 652));
		if (au < hw - 2.0 && streak < 0.14 && b < 0.8) {
			col = mix(col, foam, 0.7 * fade);
		}
		float ch = fract((s + au * 0.8 - t * speed) / 72.0);
		if (ch < 0.1 && au < hw * 0.62) {
			col = mix(col, lane, 0.9 * fade);
		}
		if (au > hw - 2.0) {
			col = mix(col, foam, 0.8 * fade);
		}
	}
}

// Muro do anel: azulejos de 6 px de arte; barra azul no pé, branco em cima, rejunte claro.
vec3 rim_tile(ivec2 ap, float u) {
	ivec2 cell = ivec2(fdiv(ap.x, 6), fdiv(ap.y, 6));
	ivec2 l = ap - cell * 6;
	vec3 c;
	if (u < 0.32) {
		c = ((cell.x + cell.y) & 1) == 0 ? rim[0] : rim[1];
	} else if (u < 0.4) {
		c = rim[1];
	} else {
		c = sc_hash(cell, 661) < 0.8 ? rim[2] : rim[3];
	}
	if (l.x == 0 || l.y == 0) {
		c = mix(c, rim[3], 0.5) * 0.85;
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
		col = tiles(ap);
		float sky = skylight(ap, t);
		if (sky > b * 0.9 + 0.08) {
			col = mix(col, foam, 0.28 + 0.18 * sky);
		}
		// Faixa pintada na borda do campo.
		float lw = 2.0 * SC_PX;
		if (abs(d - (open - 44.0)) < lw * 0.5 + 0.5 && sc_hash(ap, 671) > 0.15) {
			col = mix(col, line_col, 0.8);
		}
		if (!pool(snapped, ap, t, col)) {
			puddles(snapped, ap, t, col);
		}
		currents(rel, ap, t, col);
		// Sombra do anel sobre o chão (mais forte em cima) e oclusão perto da borda.
		float near = open - d;
		float k = rel.y < 0.0 ? 30.0 : 14.0;
		if (near < k * (0.6 + b * 0.4)) {
			col *= 0.74;
		} else if (near < k * 1.6 * (0.6 + b * 0.4)) {
			col *= 0.87;
		}
	} else if (d < radius + 40.0) {
		float u = (d - open) / (radius + 40.0 - open);
		col = rim_tile(ap, u);
		col *= mix(0.74, 1.04, smoothstep(0.0, 0.7, u));
		if (rage > 0.0) {
			float pulse = 0.5 + 0.5 * sin(TIME * 6.0 + d * 0.05);
			col = mix(col, vec3(1.0, 0.42, 0.2), rage * pulse * 0.18 * step(0.5, b));
		}
	} else {
		// Salão: lajotas grandes e apagadas que somem no escuro.
		ivec2 big = ivec2(floor(vec2(ap) / 16.0));
		col = hall * (0.85 + sc_hash(big, 681) * 0.3);
		ivec2 l = ap - big * 16;
		if (l.x == 0 || l.y == 0) {
			col *= 0.7;
		}
		float fade = smoothstep(radius + 40.0, radius + 520.0, d + (b - 0.5) * 40.0);
		col *= mix(0.9, 0.25, fade);
	}
	COLOR = vec4(col, 1.0);
}
