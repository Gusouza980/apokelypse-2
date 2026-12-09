shader_type canvas_item;

// Chão da arena do ginásio (plano docs/plans/2026-12-09-kanto.md, fatia K3; scripts/gym_arena.gd). Um quad no mundo, por
// cima do terreno e do mato e por baixo de tudo que anda. Pixel art na grade de arte (SC_PX = 2), paletas fixas vindas
// dos dados (data/gyms.json, `floor` da arena):
// - dentro do disco: lajes de pedra em fiadas desencontradas (16 × 16 px de arte), luz em cima e à esquerda, junta escura,
//   lascas e rachaduras; as linhas pintadas do campo de batalha (círculo do meio, linha do meio, borda), gastas;
// - o anel (os últimos 28 px do disco e um pouco além): muro de matacões empilhados;
// - fora: o salão escuro do ginásio, que some para o breu (esconde o mapa de fora).
// GL Compatibility: só aritmética e hash, sem textura.

#include "res://shaders/scenery_common.gdshaderinc"

uniform vec2 center = vec2(0.0);
uniform float radius = 416.0;
uniform vec3 stone[5];
uniform vec3 joint = vec3(0.16, 0.14, 0.12);
uniform vec3 line_col = vec3(0.86, 0.82, 0.72);
uniform vec3 rim[4];
uniform vec3 hall = vec3(0.12, 0.1, 0.09);
// Matinhos que saem das juntas das lajes (decisão do dono, K3): chance por junta horizontal de cada laje e 3 tons (escuro →
// claro). 0 = nenhum.
uniform float tuft = 0.0;
uniform vec3 tuft_col[3];
// Fúria do ás (0..1): o anel e as juntas ganham um brilho quente que pulsa.
uniform float rage = 0.0;

const float RING = 28.0;
const int SLAB = 16;

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

int fdiv(int a, int b) {
	return int(floor(float(a) / float(b)));
}

vec3 slabs(ivec2 ap) {
	int row = fdiv(ap.y, SLAB);
	int shift = (row & 1) * (SLAB / 2);
	int col = fdiv(ap.x + shift, SLAB);
	ivec2 cell = ivec2(col, row);
	ivec2 l = ivec2(ap.x + shift - col * SLAB, ap.y - row * SLAB);
	float b = sc_bayer(ap);
	float tone = 1.0 + sc_hash(cell, 401) * 2.2 + sc_fbm(vec2(ap) / 90.0, 402) * 1.0 + (b - 0.5) * 0.6 + (sc_hash(ap, 403) - 0.5) * 0.4;
	vec3 c = stone[clamp(int(floor(tone)), 0, 4)];
	// Bisel: luz no topo e à esquerda, sombra embaixo e à direita, junta de 1 px.
	if (l.x == 0 || l.y == 0) {
		c = joint;
	} else if (l.y == 1 || l.x == 1) {
		c = stone[min(4, clamp(int(floor(tone)), 0, 4) + 1)];
	} else if (l.y == SLAB - 1 || l.x == SLAB - 1) {
		c = mix(c, joint, 0.55);
	}
	// Lascas e manchas: pontos escuros soltos e um canto quebrado em algumas lajes.
	if (sc_hash(ap, 404) < 0.03) {
		c = mix(c, joint, 0.5);
	}
	if (sc_hash(cell, 405) < 0.18 && l.x + l.y < 4 && l.x > 0 && l.y > 0) {
		c = joint;
	}
	// Rachadura em ~1 de cada 6 lajes: zigue-zague de canto a canto.
	if (sc_hash(cell, 406) < 0.16) {
		bool down = sc_hash(cell, 407) < 0.5;
		int y = down ? l.x / 2 + ((l.x / 3) & 1) : SLAB - 2 - l.x / 2 - ((l.x / 3) & 1);
		if (l.x > 2 && l.x < SLAB - 2 && l.y == y + 1) {
			c = mix(joint, c, 0.25);
		}
	}
	return c;
}

// Matinho na junta horizontal logo abaixo do pixel: raiz num ponto sorteado da junta de cada laje (só em `tuft` delas), três
// folhinhas de 2 a 4 px que se abrem para cima; a raiz escurece a junta (terra na fresta). Devolve a cor ou -1 em x.
vec3 joint_tuft(ivec2 ap, vec3 col) {
	if (tuft <= 0.0) {
		return col;
	}
	int below = fdiv(ap.y, SLAB) + 1;
	int shift = (below & 1) * (SLAB / 2);
	int jy = below * SLAB;
	int dy = jy - ap.y; // 1 = logo acima da junta
	if (dy > 5) {
		return col;
	}
	int c = fdiv(ap.x + shift, SLAB);
	if (sc_hash(ivec2(c, below), 441) >= tuft) {
		return col;
	}
	int root = c * SLAB - shift + 4 + int(sc_hash(ivec2(c, below), 442) * 8.0);
	int dx = ap.x - root;
	int tall = 3 + int(sc_hash(ivec2(c, below), 443) * 2.0);
	bool blade = (dx == 0 && dy <= tall) || (dx == -1 && dy <= tall - 1 && dy >= 1) || (dx == 1 && dy <= tall - 2 && dy >= 1)
		|| (dx == -2 && dy == tall - 1) || (dx == 2 && dy == tall - 2);
	if (blade) {
		float k = float(dy) / float(tall);
		return k > 0.7 ? tuft_col[2] : (k > 0.3 ? tuft_col[1] : tuft_col[0]);
	}
	return col;
}

// Linha pintada (largura de 2 px de arte), gasta em pontos.
bool painted(ivec2 ap, vec2 rel, float open) {
	float d = length(rel);
	float w = 2.0 * SC_PX;
	bool on = false;
	float mid = 3.0 * 32.0;
	if (abs(d - mid) < w * 0.5 + 0.5) {
		on = true;
	}
	float edge = open - 44.0;
	if (abs(d - edge) < w * 0.5 + 0.5) {
		on = true;
	}
	if (abs(rel.y) < w * 0.5 + 0.5 && d < edge && d > mid + 1.0) {
		on = true;
	}
	if (!on) {
		return false;
	}
	return sc_hash(ap, 410) > 0.22 && sc_fbm(vec2(ap) / 14.0, 411) > 0.3;
}

vec3 rim_rock(ivec2 ap, vec2 rel) {
	// Matacões empilhados: células de 12 px de arte com o centro sorteado; luz de cima-esquerda na pedra.
	vec2 p = vec2(ap);
	vec2 g = floor(p / 12.0);
	float d1 = 99.0;
	float d2 = 99.0;
	vec2 bc = vec2(0.0);
	vec2 bp = vec2(0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = g + vec2(float(x), float(y));
			vec2 pt = c * 12.0 + vec2(sc_hash(ivec2(c), 421), sc_hash(ivec2(c), 422)) * 12.0;
			float d = distance(p, pt);
			if (d < d1) {
				d2 = d1;
				d1 = d;
				bc = c;
				bp = pt;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	vec2 to = (p - bp) / 7.0;
	float lit = -to.x * 0.45 - to.y * 0.8 + (sc_bayer(ap) - 0.5) * 0.35 + sc_hash(ivec2(bc), 423) * 0.5;
	int i = lit > 0.75 ? 3 : (lit > 0.15 ? 2 : (lit > -0.45 ? 1 : 0));
	vec3 c = rim[i];
	if (d2 - d1 < 1.2) {
		c = joint * 0.7;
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
	vec3 col;
	if (d < open) {
		col = slabs(ap);
		if (painted(ap, rel, open)) {
			col = mix(col, line_col, 0.85);
		}
		col = joint_tuft(ap, col);
		// Sombra do anel sobre o chão (mais forte no lado de cima, de onde vem a luz) e oclusão perto da borda.
		float near = open - d;
		float k = rel.y < 0.0 ? 30.0 : 14.0;
		if (near < k * (0.6 + b * 0.4)) {
			col *= 0.72;
		} else if (near < k * 1.6 * (0.6 + b * 0.4)) {
			col *= 0.86;
		}
	} else if (d < radius + 40.0) {
		col = rim_rock(ap, rel);
		// O alto do anel clareia, o pé escurece (volume).
		float u = (d - open) / (radius + 40.0 - open);
		col *= mix(0.78, 1.05, smoothstep(0.0, 0.7, u));
		if (rage > 0.0) {
			float pulse = 0.5 + 0.5 * sin(TIME * 6.0 + d * 0.05);
			col = mix(col, vec3(1.0, 0.42, 0.2), rage * pulse * 0.18 * step(0.5, b));
		}
	} else {
		// Salão: lajes grandes e apagadas que somem no escuro.
		ivec2 big = ivec2(floor(vec2(ap) / 24.0));
		col = hall * (0.85 + sc_hash(big, 431) * 0.3);
		ivec2 l = ap - big * 24;
		if (l.x == 0 || l.y == 0) {
			col *= 0.7;
		}
		float fade = smoothstep(radius + 40.0, radius + 520.0, d + (b - 0.5) * 40.0);
		col *= mix(0.9, 0.25, fade);
	}
	COLOR = vec4(col, 1.0);
}
