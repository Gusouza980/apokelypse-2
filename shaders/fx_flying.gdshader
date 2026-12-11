shader_type canvas_item;
render_mode blend_mix, unshaded;
global uniform float attack_alpha; // opacidade dos golpes (Configurações)

// Golpes Voadores (plano 2026-12-04-golpes-voador, T5). Pixel art em células de 2 px nos eixos do mundo, paleta Voador
// de forms_common.gdshaderinc (10 contorno azul-escuro → 14 branco) e o fogo azul do Pássaro Bravo (120..124).
// Usado pelas camadas do FireFx (efeitos curtos) e pelas camadas vivas do AreaSystem (o que segue a lógica a cada tique).
// INSTANCE_CUSTOM: x = progresso 0..1 (camadas vivas: relógio), y = seed, z = parâmetro, w = modo:
//   0 batida de asa (Ataque de Asa: penas que varrem o arco |z|, sinal de z = lado da varredura)
//   1 corte do Ás dos Ares (risco no 1º cruzado; z = 1 crítico: estrela dourada)
//   2 rastro da investida (Ás dos Ares: linhas de velocidade e a frente em seta; quad de `from` a `to`)
//   3 rastro de fogo azul (Pássaro Bravo; quad de `from` a `to`)
//   4 aura de fogo azul no corpo (z = 0 preparo: chamas crescem e o vento é sugado; 1 estouro depois da investida)
//   5 golpe final (execução do Pássaro Bravo: estrela, anel e penas que voam)
//   6 giro no ar (Ás dos Ares evoluído, antes da segunda investida)
//   7 Remoinho (braços de vento em espiral que abrem até o raio)
//   8 sopro pequeno (z = 0 tiro desfeito · 1 tranco do Corte Aéreo · 2 redemoinho que nasce ou sai)
//   9 corte em X (Corte Aéreo evoluído)
//   10 lâmina que se parte (Cortador de Ar evoluído)
//   11 coluna que lança para o alto (fim do Furacão; o chão fica perto da base do quad)
//   12 recarga que cai (Pássaro Bravo evoluído: seta circular sobre a cabeça)
//   13 Cegueira (faixa de vento que gira na altura dos olhos; camada própria, pode haver centenas)
//   20 chão do Remoinho · 21 chão varrido pela investida (z = 1 Pássaro Bravo) · 22 anel de poeira do Furacão
// Camadas vivas (AreaSystem; x = relógio):
//   30 redemoinho da Rajada (em pé; z = quanto já se refez, 0..1)
//   31 muro de vento (Remoinho evoluído; y = aparecer/sumir, z = largura da faixa em px)
//   32 funil do Furacão (ar; y = idade / vida) · 33 chão do Furacão (y = idade / vida)

#include "res://shaders/forms_common.gdshaderinc"

const float TAU_F = 6.2832;
const float PI_F = 3.1416;
// Altura do funil do Furacão acima do chão, em raios (AreaSystem.FUNNEL_UP).
const float FUNNEL_UP = 1.5;
// Fim do Furacão: altura da coluna (AreaSystem.TOSS_COLUMN).
const float TOSS_COLUMN = 110.0;

varying vec4 fx;
varying vec2 size_px;
varying vec2 axis;

void vertex() {
	fx = INSTANCE_CUSTOM;
	size_px = vec2(length(MODEL_MATRIX[0].xy), length(MODEL_MATRIX[1].xy)) * 64.0;
	axis = normalize(MODEL_MATRIX[0].xy);
}

vec3 fl_col(int r) {
	if (r >= 120) {
		if (r == 120) return vec3(0.051, 0.071, 0.251); // #0d1240
		if (r == 121) return vec3(0.122, 0.247, 0.722); // #1f3fb8
		if (r == 122) return vec3(0.247, 0.490, 1.0);   // #3f7dff
		if (r == 123) return vec3(0.561, 0.816, 1.0);   // #8fd0ff
		return vec3(0.910, 0.973, 1.0);                 // #e8f8ff
	}
	return fm_col(r);
}

float ease_out(float x) {
	x = clamp(x, 0.0, 1.0);
	return 1.0 - (1.0 - x) * (1.0 - x);
}

// Fogo azul por calor: contorno escuro só na borda fria.
int blue_fire(float heat) {
	if (heat > 0.92) return 124;
	if (heat > 0.72) return 123;
	if (heat > 0.5) return 122;
	if (heat > 0.3) return 121;
	if (heat > 0.18) return 120;
	return -1;
}

// Pena alongada de `a` até `b` (larga no meio, ponta fina). Devolve a distância à borda (< 0 dentro).
float feather_sd(vec2 p, vec2 a, vec2 b, float wide) {
	float tt;
	float d = fm_seg(p, a, b, tt);
	return d - wide * pow(sin(PI_F * clamp(tt * 0.92 + 0.04, 0.0, 1.0)), 0.7);
}

// ---------------------------------------------------------------- golpes

void wing(vec2 q, vec2 cell, vec2 sz, float u, float par, inout int rank, inout float alpha) {
	float R = sz.x * 0.5 - 8.0;
	float dir = par < 0.0 ? -1.0 : 1.0;
	float half_a = abs(par) * 0.5;
	float r = length(q);
	float an = atan(q.y, q.x);
	float sw = ease_out(u / 0.45);
	float lead = (-half_a + 2.0 * half_a * sw) * dir;
	float rel = (lead - an) * dir;
	float trail = min(1.3, half_a * 1.1 + 0.3) * (1.0 - 0.6 * u);
	if (rel > 0.0 && rel < trail && r > R * 0.3 && r < R * 0.98) {
		float k = 1.0 - rel / trail;
		if (fm_bayer(cell) < 0.5 * k * (1.0 - u)) {
			rank = 12;
			alpha = 0.5;
		}
	}
	for (int j = 0; j < 3; j++) {
		float rr = R * (j == 0 ? 1.04 : (j == 1 ? 0.84 : 0.62));
		float span = trail * (j == 0 ? 1.6 : 1.2);
		if (abs(r - rr) < 1.2 && rel > 0.0 && rel < span && (1.0 - rel / span) > 0.15 + 0.7 * u) {
			rank = j == 0 ? 14 : 13;
			alpha = 0.85;
		}
	}
	// Penas: a primeira na borda de ataque, as outras atrás, abrindo enquanto varrem.
	float fold = 0.45 + 0.55 * sw;
	for (int i = 4; i >= 0; i--) {
		float fi = float(i);
		float fa = lead - dir * fi * 0.21 * fold;
		vec2 d = vec2(cos(fa), sin(fa));
		vec2 side = vec2(-d.y, d.x) * dir;
		float len = R * (1.0 - fi * 0.07);
		// A pena curva um pouco para trás da varredura.
		vec2 bend = side * (-3.0 - fi * 0.5);
		vec2 qb = q - bend * clamp(dot(q, d) / R, 0.0, 1.0);
		float sd = feather_sd(qb, d * R * 0.3, d * len, 4.6 - fi * 0.35);
		if (sd < 0.0) {
			// Penas alternadas em branco e azul-claro, a de trás mais escura; raque escura no meio.
			float tt;
			float spine = fm_seg(qb, d * R * 0.3, d * len, tt);
			rank = i == 0 ? 14 : (i % 2 == 1 ? 13 : (i == 4 ? 12 : 14));
			if (spine < 0.8 && tt < 0.85 && i > 0) rank = 11;
			alpha = 1.0;
		} else if (sd < 1.2) {
			rank = i == 0 ? 11 : 10;
			alpha = 1.0;
		}
	}
	alpha *= 1.0 - smoothstep(0.62, 1.0, u);
}

void ace_cut(vec2 q, vec2 cell, vec2 sz, float u, float par, inout int rank, inout float alpha) {
	float L = sz.x * 0.5 - 6.0;
	float grow = ease_out(u / 0.1);
	float s = (q.x + L) / (2.0 * L);
	float y = q.y - sin(PI_F * clamp(s, 0.0, 1.0)) * L * 0.14;
	float fadew = 1.0 - smoothstep(0.3, 0.9, u);
	float th = 3.4 * sin(PI_F * clamp(s, 0.0, 1.0)) * fadew;
	bool inside = s > 0.0 && s < grow;
	if (inside && abs(y) < th) {
		rank = abs(y) < th * 0.45 ? 14 : 13;
		alpha = 1.0;
	} else if (inside && abs(y) < th + 1.8 && th > 0.8) {
		rank = 11;
		alpha = 0.9;
	}
	// Ecos do corte, finos, de cada lado.
	for (int j = 0; j < 2; j++) {
		float off = j == 0 ? 6.0 : -6.0;
		float s2 = s * 1.15 - 0.08;
		if (s2 > 0.0 && s2 < grow * 0.9 && abs(y - off * (0.4 + u)) < 0.9 && u > 0.05 && fm_bayer(cell) < 0.8 - u) {
			rank = 12;
			alpha = 0.8;
		}
	}
	if (par > 0.5) {
		// Crítico: estrela de 4 pontas branca e dourada que pisca no meio do corte, e luz em cruz.
		float v = clamp((u - 0.05) / 0.55, 0.0, 1.0);
		vec2 g = vec2(q.x * 0.7071 - q.y * 0.7071, q.x * 0.7071 + q.y * 0.7071);
		float arm = (8.0 + 12.0 * ease_out(v / 0.4)) * (1.0 - v * v);
		float ax = abs(g.x);
		float ay = abs(g.y);
		float ext = max(ax, ay);
		float thin = min(ax, ay);
		if (ext < arm && thin < 0.7 + 2.6 * (1.0 - ext / max(arm, 0.01))) {
			rank = ext < 4.0 ? 45 : (thin < 1.0 ? 14 : 35);
			alpha = 1.0;
		}
		float ring = 6.0 + 20.0 * ease_out(v);
		if (abs(length(q) - ring) < 1.0 && fm_bayer(cell) > v * 0.9 && rank < 0) {
			rank = 45;
			alpha = 0.8;
		}
	}
	alpha *= 1.0 - smoothstep(0.7, 1.0, u);
}

void dash_trail(vec2 q, vec2 cell, vec2 sz, float u, float par, float seed, inout int rank, inout float alpha) {
	float L = max(sz.x - 24.0, 1.0);
	float W = par;
	float x = q.x + sz.x * 0.5 - 12.0;
	float s = x / L;
	float row = floor(q.y / 2.0);
	float h = fm_hash(row, seed, 3.0);
	if (abs(q.y) < W * 0.5 && h > 0.45) {
		float start = u * 1.3 - 0.3 + h * 0.25;
		float lenk = 0.25 + 0.6 * fm_hash(row, seed, 7.0);
		if (s > start && s < start + lenk && s > 0.0 && s < 1.0) {
			float edge = abs(q.y) / (W * 0.5);
			rank = edge < 0.25 ? 14 : (edge < 0.65 ? 13 : 12);
			alpha = 0.9;
		}
	}
	// A frente em seta: duas linhas que se abrem para trás a partir da chegada.
	float head = L * (0.85 + 0.15 * ease_out(u / 0.2));
	float back = head - x;
	if (back > 0.0 && back < 22.0) {
		float wing_y = back * (W * 0.55 / 22.0);
		if (abs(abs(q.y) - wing_y) < 1.3 && u < 0.6) {
			rank = back < 8.0 ? 14 : 13;
			alpha = 1.0 - back / 26.0;
		}
	}
	alpha *= 1.0 - smoothstep(0.5, 1.0, u);
}

void brave_trail(vec2 q, vec2 cell, vec2 sz, float u, float seed, float t, inout int rank, inout float alpha) {
	float L = max(sz.x - 40.0, 1.0);
	float hw = sz.y * 0.5 - 6.0;
	float x = q.x + sz.x * 0.5 - 20.0;
	float s = x / L;
	float n = fm_noise(vec2(x * 0.05 + t * 3.0, q.y * 0.1 + seed)) * 0.6
		+ fm_noise(vec2(x * 0.16 + t * 7.0, q.y * 0.24 - seed)) * 0.4;
	float body = 1.0 - abs(q.y) / hw;
	float ends = smoothstep(-0.06, 0.1, s) * (1.0 - smoothstep(0.95, 1.12, s));
	float heat = body * 0.7 + (n - 0.5) * 1.5 + s * 0.2 - u * 1.1 - (1.0 - ends) - max(0.0, u * 1.6 - s) * 0.8;
	rank = blue_fire(heat);
	alpha = rank == 120 ? 0.6 : (rank == 121 ? 0.8 : 0.95);
	alpha *= 1.0 - smoothstep(0.7, 1.0, u);
}

void brave_aura(vec2 q, vec2 cell, vec2 sz, float u, float par, float seed, float t, inout int rank, inout float alpha) {
	// q centrado no corpo; os pés ficam 12 px abaixo. Chamas azuis sobem dos lados e por trás, deixando ver o Pokémon.
	bool burst = par > 0.5;
	float grow = burst ? 1.0 : ease_out(u);
	float flare = burst ? ease_out(u / 0.5) : 0.0;
	float hy = 12.0 - q.y;
	float W = 13.0 + 4.0 * grow + 14.0 * flare;
	float H = 26.0 + 20.0 * grow + 10.0 * flare;
	float n = fm_noise(vec2(q.x * 0.26 + seed * 7.0, q.y * 0.2 + t * 9.0));
	float n2 = fm_noise(vec2(q.x * 0.6 - seed * 3.0, q.y * 0.45 + t * 14.0));
	float heat = (1.0 - abs(q.x) / W) * 0.95 + (n - 0.5) * 1.0 + (n2 - 0.5) * 0.35 - max(hy, 0.0) / H * 0.95
		- (hy < 0.0 ? -hy / 5.0 : 0.0);
	if (abs(q.x) < 7.0 && hy > 3.0 && hy < 30.0) heat -= 0.5;
	heat *= burst ? (1.0 - u) * 0.95 : 0.55 + 0.55 * grow;
	int fr = blue_fire(heat);
	if (fr >= 0) {
		rank = fr;
		alpha = fr == 120 ? 0.55 : 0.95;
	}
	if (!burst) {
		// Vento sugado: riscos radiais que correm para dentro, e o anel que fecha no corpo no fim do preparo.
		float r = length(q);
		float an = atan(q.y, q.x);
		float spoke = abs(fract(an * 10.0 / TAU_F + seed) - 0.5);
		for (int k = 0; k < 3; k++) {
			float rr = 50.0 - 32.0 * fract(u * 1.8 + float(k) / 3.0);
			if (abs(r - rr) < 3.5 && spoke < 0.05 && rank < 0) {
				rank = 13;
				alpha = 0.85;
			}
		}
		float v = clamp((u - 0.55) / 0.45, 0.0, 1.0);
		float ring = 44.0 - 26.0 * v;
		if (v > 0.0 && abs(r - ring) < 1.2 && rank < 0) {
			rank = 14;
			alpha = 0.7 + 0.3 * v;
		}
	}
}

void finish(vec2 q, vec2 cell, vec2 sz, float u, float seed, inout int rank, inout float alpha) {
	float R = sz.x * 0.5 - 6.0;
	float r = length(q);
	float an = atan(q.y, q.x) + seed * TAU_F;
	float v = ease_out(u / 0.35);
	// Estrela de 8 pontas.
	float ray = pow(abs(cos(an * 4.0)), 10.0);
	float reach = R * (0.25 + 0.6 * v) * (1.0 - u * 0.8);
	if (r < reach * (0.3 + 0.7 * ray) && u < 0.6) {
		rank = r < reach * 0.25 ? 124 : (ray > 0.5 ? 14 : 123);
		alpha = 1.0;
	}
	if (r < 7.0 * (1.0 - u / 0.4) ) {
		rank = 124;
		alpha = 1.0;
	}
	// Anel de choque.
	float rr = R * (0.2 + 0.8 * ease_out(u / 0.7));
	float th = 2.6 * (1.0 - u) + 0.4;
	if (abs(r - rr) < th && fm_bayer(cell) > u * 0.85) {
		rank = r > rr ? 122 : 123;
		alpha = 0.9;
	}
	// Penas que voam para fora.
	for (int k = 0; k < 6; k++) {
		float a = float(k) * 1.0472 + seed * TAU_F + 0.5;
		vec2 d = vec2(cos(a), sin(a));
		float dist = R * (0.15 + 0.75 * ease_out(u / 0.8));
		vec2 c = d * dist + vec2(0.0, u * u * 14.0);
		vec2 tip = d * 7.0;
		float sd = feather_sd(q, c - tip, c + tip, 2.4);
		if (sd < 0.0 && u < 0.92) {
			rank = 14;
			alpha = 1.0;
		} else if (sd < 1.4 && u < 0.92) {
			rank = 11;
			alpha = 1.0;
		}
	}
	alpha *= 1.0 - smoothstep(0.75, 1.0, u);
}

void spin(vec2 q, vec2 cell, vec2 sz, float u, float seed, inout int rank, inout float alpha) {
	float R = sz.x * 0.5 - 8.0;
	vec2 e = vec2(q.x, q.y * 1.3);
	float r = length(e);
	float an = atan(e.y, e.x);
	float head = u * TAU_F * 2.0 + seed * TAU_F;
	float rel = mod(head - an, TAU_F);
	float tail = 4.4;
	if (rel < tail) {
		float k = 1.0 - rel / tail;
		float th = 0.6 + 2.6 * k;
		if (abs(r - R * 0.8) < th) {
			rank = rel < 0.5 ? 14 : (rel < 2.0 ? 13 : 12);
			alpha = 0.6 + 0.4 * k;
		} else if (abs(r - R * 0.55) < 0.8 && k > 0.5) {
			rank = 13;
			alpha = 0.7;
		}
	}
	alpha *= 1.0 - smoothstep(0.75, 1.0, u);
}

void whirl(vec2 q, vec2 cell, vec2 sz, float u, float seed, inout int rank, inout float alpha) {
	float R = sz.x * 0.5 - 12.0;
	float r = length(q);
	float an = atan(q.y, q.x);
	float front = R * (0.2 + 0.85 * ease_out(u * 1.5));
	if (r < front + 2.0 && r > 5.0) {
		float k = r / front;
		float sp = an * 7.0 / TAU_F - r / R * 1.4 - u * 1.2 + seed;
		float arm = abs(fract(sp) - 0.5);
		float width = 0.045 + 0.06 * k;
		if (arm < width && k > u * 0.8) {
			rank = k > 0.8 ? 14 : (k > 0.5 ? 13 : 12);
			alpha = 0.95;
		} else if (arm < width + 0.05 && k > 0.4 && fm_bayer(cell) < 0.35 * (1.0 - u)) {
			rank = 12;
			alpha = 0.5;
		}
	}
	float fn = fm_noise(vec2(an * 4.0 + seed * 9.0, 1.0));
	if (abs(r - front) < 1.8 * (1.0 - u) + 0.6 && fn > 0.3) {
		rank = 14;
		alpha = 1.0;
	} else if (abs(r - front + 4.0) < 0.9 && fn > 0.5 && u < 0.6) {
		rank = 13;
		alpha = 0.8;
	}
	alpha *= 1.0 - smoothstep(0.6, 1.0, u);
}

void puff(vec2 q, vec2 cell, vec2 sz, float u, float par, float seed, inout int rank, inout float alpha) {
	float R = sz.x * 0.5 - 2.0;
	float r = length(q);
	float an = atan(q.y, q.x);
	float v = ease_out(u);
	if (par > 0.5 && par < 1.5) {
		// Tranco: três riscos que correm para a frente e um arco na frente.
		for (int k = 0; k < 3; k++) {
			float yy = (float(k) - 1.0) * R * 0.45;
			float x0 = -R + v * R * 0.9 - float(k == 1 ? 3 : 0);
			if (abs(q.y - yy) < 0.9 && q.x > x0 && q.x < x0 + R * 0.9) {
				rank = k == 1 ? 14 : 13;
				alpha = 1.0;
			}
		}
		float fr = R * (0.2 + 0.7 * v);
		if (abs(length(q - vec2(-R * 0.3, 0.0)) - fr) < 1.0 && q.x > 0.0 && abs(q.y) < R * 0.7) {
			rank = 14;
			alpha = 1.0;
		}
	} else {
		// Redemoinho pequeno: três arcos que giram abrindo, e pontos que escapam.
		float big = par > 1.5 ? 1.0 : 0.0;
		float rr = R * (0.3 + 0.55 * v);
		for (int k = 0; k < 3; k++) {
			float a0 = float(k) * 2.094 + u * (4.0 + 2.0 * big) + seed * TAU_F;
			float rel = mod(an - a0, TAU_F);
			float rk = rr * (0.75 + 0.25 * rel / 1.6);
			if (rel < 1.6 && abs(r - rk) < 1.1) {
				rank = rel > 1.0 ? 13 : 14;
				alpha = 1.0;
			}
		}
		for (int k = 0; k < 4; k++) {
			float a = float(k) * 1.571 + seed * 4.0 + 0.4;
			vec2 c = vec2(cos(a), sin(a)) * R * (0.3 + 0.7 * v);
			if (length(q - c) < 1.2 && u > 0.2) {
				rank = 12;
				alpha = 1.0;
			}
		}
	}
	alpha *= 1.0 - smoothstep(0.55, 1.0, u);
}

void xcut(vec2 q, vec2 cell, vec2 sz, float u, inout int rank, inout float alpha) {
	float R = sz.x * 0.5 - 8.0;
	float fadew = 1.0 - smoothstep(0.35, 0.85, u);
	for (int j = 0; j < 2; j++) {
		vec2 d = j == 0 ? vec2(0.7071, 0.7071) : vec2(0.7071, -0.7071);
		vec2 n = vec2(-d.y, d.x);
		float v = ease_out((u - float(j) * 0.08) / 0.12);
		float along = dot(q, d);
		float s = (along + R) / (2.0 * R);
		float off = abs(dot(q, n));
		float th = 3.0 * sin(PI_F * clamp(s, 0.0, 1.0)) * fadew;
		if (s > 0.0 && s < v && off < th) {
			rank = off < th * 0.45 ? 14 : 13;
			alpha = 1.0;
		} else if (s > 0.0 && s < v && off < th + 1.6 && th > 0.8) {
			rank = 11;
			alpha = 1.0;
		}
	}
	float w = clamp((u - 0.18) / 0.6, 0.0, 1.0);
	float r = length(q);
	float rr = R * (0.35 + 0.65 * ease_out(w));
	if (w > 0.0 && abs(r - rr) < 2.2 * (1.0 - w) + 0.5 && fm_bayer(cell) > w * 0.7) {
		rank = r > rr ? 12 : 13;
		alpha = 0.9;
	}
	if (r < 7.0 * (1.0 - u / 0.3)) {
		rank = 14;
		alpha = 1.0;
	}
	alpha *= 1.0 - smoothstep(0.7, 1.0, u);
}

void split(vec2 q, vec2 cell, float u, inout int rank, inout float alpha) {
	float v = ease_out(u / 0.4);
	for (int j = 0; j < 2; j++) {
		vec2 tip = vec2(4.0 + 10.0 * v, (j == 0 ? 1.0 : -1.0) * (2.0 + 4.0 * v));
		float tt;
		float d = fm_seg(q, vec2(-4.0, 0.0), tip, tt);
		if (d < 1.2 * (1.0 - u) + 0.5 && tt > u * 0.6) {
			rank = tt > 0.6 ? 14 : 13;
			alpha = 1.0;
		}
	}
	float ax = abs(q.x + 4.0);
	float ay = abs(q.y);
	float arm = 7.0 * (1.0 - u);
	if (max(ax, ay) < arm && min(ax, ay) < 0.8) {
		rank = 14;
		alpha = 1.0;
	}
	alpha *= 1.0 - smoothstep(0.6, 1.0, u);
}

void toss(vec2 q, vec2 cell, vec2 sz, float u, float seed, inout int rank, inout float alpha) {
	float R = (sz.x - 16.0) * 0.5;
	float ground = sz.y * 0.5 - R * 0.45;
	float hh = ground - q.y;
	float H = TOSS_COLUMN;
	float wid = R * (0.5 + 0.5 * clamp(hh / H, 0.0, 1.0));
	if (hh > -R * 0.4 && abs(q.x) < wid) {
		float col = floor(q.x / 2.0);
		float hsh = fm_hash(col, seed, 4.0);
		float top = (H + 30.0) * ease_out(u / 0.7) - hsh * H * 0.35;
		float len = 14.0 + 24.0 * fm_hash(col, seed, 9.0);
		if (hsh > 0.5 && hh < top && hh > top - len) {
			float k = (hh - (top - len)) / len;
			rank = k > 0.6 ? 14 : 13;
			alpha = 0.9;
		}
		// Anéis de vento que sobem.
		for (int k = 0; k < 3; k++) {
			float ry = H * fract(u * 1.4 + float(k) / 3.0);
			float e = length(vec2(q.x / wid, (hh - ry) / 3.0));
			if (abs(e - 1.0) < 0.22 && hh > 0.0 && fm_bayer(cell) > 0.25) {
				rank = 12;
				alpha = 0.8 * (1.0 - ry / H);
			}
		}
	}
	// Poeira que levanta na base.
	vec2 g = vec2(q.x, (q.y - ground) * 1.8);
	float dn = fm_noise(vec2(q.x * 0.15 + seed * 5.0, q.y * 0.2 - u * 6.0));
	if (length(g) < R * (0.6 + 0.5 * u) && dn > 0.45 + 0.5 * u && hh > -R * 0.3) {
		rank = dn > 0.7 ? 34 : 33;
		alpha = 0.8;
	}
	alpha *= 1.0 - smoothstep(0.65, 1.0, u);
}

void reset_mark(vec2 q, vec2 cell, float u, inout int rank, inout float alpha) {
	float r = length(q);
	float rot = u * PI_F * 1.5;
	float an = mod(atan(q.y, q.x) - rot, TAU_F);
	float R = 10.0;
	if (abs(r - R) < 1.6 && an < 4.8) {
		rank = an < 1.2 ? 13 : 14;
		alpha = 1.0;
	} else if (abs(r - R) < 3.0 && an < 4.8) {
		rank = 10;
		alpha = 0.9;
	}
	// Ponta da seta no fim do arco.
	float ae = rot + 4.8;
	vec2 tip = vec2(cos(ae), sin(ae)) * R;
	vec2 tan_ = vec2(-sin(ae), cos(ae));
	vec2 l = q - tip;
	float along = dot(l, tan_);
	float side = abs(dot(l, vec2(cos(ae), sin(ae))));
	if (along > -1.0 && along < 5.0 && side < (5.0 - along) * 0.8) {
		rank = 14;
		alpha = 1.0;
	}
	alpha *= smoothstep(0.0, 0.12, u) * (1.0 - smoothstep(0.6, 1.0, u));
}

void blind_band(vec2 q, vec2 cell, float u, float seed, float t, inout int rank, inout float alpha) {
	vec2 e = q / vec2(10.0, 3.6);
	float d = length(e);
	float an = atan(e.y, e.x);
	float ph = fract((an - t * 5.0 - seed * TAU_F) / TAU_F);
	if (abs(d - 1.0) < 0.3 && ph > 0.16) {
		bool front = q.y > 0.0;
		rank = front ? (ph > 0.75 ? 14 : 13) : 51;
		alpha = front ? 1.0 : 0.8;
	} else if (abs(d - 1.0) < 0.55 && ph > 0.16) {
		rank = 10;
		alpha = 0.8;
	}
	// Dois tufos nas pontas, que pulsam.
	for (int k = 0; k < 2; k++) {
		vec2 c = vec2(k == 0 ? -11.0 : 11.0, -1.0);
		float pr = 1.6 + 0.8 * sin(t * 7.0 + float(k) * 2.0 + seed * 9.0);
		if (length(q - c) < pr) {
			rank = 50;
			alpha = 0.9;
		}
	}
	alpha *= smoothstep(0.0, 0.15, u) * (1.0 - smoothstep(0.75, 1.0, u));
}

// ---------------------------------------------------------------- chão

void whirl_ground(vec2 q, vec2 cell, vec2 sz, float u, float seed, inout int rank, inout float alpha) {
	vec2 g = vec2(q.x, q.y * 1.6);
	float R = sz.x * 0.5 - 12.0;
	float r = length(g);
	float an = atan(g.y, g.x);
	float front = R * (0.3 + 0.75 * ease_out(u * 2.0));
	if (r < front && r > 6.0) {
		float sp = an * 7.0 / TAU_F - r / R * 1.4 + seed;
		float arm = abs(fract(sp) - 0.5);
		if (arm < 0.07 && fm_bayer(cell) < 0.75 - u * 0.6) {
			rank = 33;
			alpha = 0.45;
		}
	}
	if (abs(r - front) < 2.0 && fm_bayer(cell) > 0.3 + u * 0.6) {
		rank = 34;
		alpha = 0.5;
	}
	alpha *= 1.0 - smoothstep(0.5, 1.0, u);
}

void dash_ground(vec2 q, vec2 cell, vec2 sz, float u, float par, float seed, inout int rank, inout float alpha) {
	float L = max(sz.x - 16.0, 1.0);
	float x = q.x + sz.x * 0.5 - 8.0;
	float s = x / L;
	float hw = sz.y * 0.5 - 2.0;
	bool brave = par > 0.5;
	if (s < 0.0 || s > 1.0 || abs(q.y) > hw) return;
	float row = floor(q.y / 2.0);
	float h = fm_hash(row, seed, 2.0);
	float edge = abs(q.y) / hw;
	if (h > 0.6 && fm_hash(floor(x / 6.0), row, seed) > 0.3 + edge * 0.4) {
		rank = brave ? 31 : 33;
		alpha = brave ? 0.5 : 0.35;
	}
	if (brave) {
		float n = fm_noise(vec2(x * 0.3 + seed * 7.0, q.y * 0.4));
		if (n > 0.78 - (1.0 - edge) * 0.1 && fm_bayer(cell) > u) {
			rank = n > 0.86 ? 123 : 122;
			alpha = 0.9;
		}
	}
	alpha *= 1.0 - smoothstep(0.4, 1.0, u);
}

void toss_ground(vec2 q, vec2 cell, vec2 sz, float u, inout int rank, inout float alpha) {
	vec2 g = vec2(q.x, q.y * 1.8);
	float R = sz.x * 0.5 - 6.0;
	float r = length(g);
	float rr = R * (0.3 + 0.7 * ease_out(u / 0.6));
	if (abs(r - rr) < 2.5 * (1.0 - u) + 0.5 && fm_bayer(cell) > u * 0.7) {
		rank = g.y < 0.0 ? 34 : 33;
		alpha = 0.7;
	}
	if (r < rr && fm_bayer(cell) < 0.18 * (1.0 - u)) {
		rank = 32;
		alpha = 0.5;
	}
}

// ---------------------------------------------------------------- camadas vivas

// Redemoinho em pé: a base no chão (perto da borda de baixo do quad), o funil abre para cima com faixas em espiral.
void tornado(vec2 q, vec2 cell, vec2 sz, float clock, float phase, float grown, inout int rank, inout float alpha) {
	float H = (sz.y - 6.0) * grown;
	float base = sz.y * 0.5 - 4.0;
	float h = (base - q.y) / max(H, 1.0);
	float t = clock * 1.0 + phase * 10.0;
	if (h >= 0.0 && h <= 1.0) {
		float cx = sin(h * 4.5 - t * 7.0) * 2.4 * h;
		float hw = mix(2.0, sz.x * 0.42, pow(h, 1.25));
		float x = q.x - cx;
		if (abs(x) < hw) {
			float rel = x / hw;
			float band = fract(h * 3.5 - t * 4.0 + asin(clamp(rel, -1.0, 1.0)) * 0.45);
			bool lit = band < 0.45;
			rank = abs(rel) > 0.78 ? (rel < 0.0 ? 13 : 11) : (lit ? (rel < 0.0 ? 14 : 13) : 12);
			alpha = lit || abs(rel) > 0.78 ? 0.95 : 0.6;
			// Topo esfiapado.
			if (h > 0.82 && fm_hash(floor(q.x / 2.0), floor(t * 6.0), phase) > 0.7) {
				rank = -1;
			}
		} else if (abs(x) < hw + 1.8) {
			rank = 10;
			alpha = 0.85;
		}
	}
	// Sombra no chão.
	if (rank < 0 && length((q - vec2(0.0, base)) / vec2(sz.x * 0.3, 2.6)) < 1.0) {
		rank = 10;
		alpha = 0.3;
	}
	// Grãos de poeira e folhas girando em volta da base.
	for (int k = 0; k < 3; k++) {
		float a = t * 5.0 + float(k) * 2.094;
		vec2 c = vec2(cos(a) * sz.x * 0.36, base - 3.0 - sin(a) * 2.5 - float(k) * 3.0);
		if (length(q - c) < 1.2) {
			rank = sin(a) > 0.0 ? 33 : 34;
			alpha = 1.0;
		}
	}
	alpha *= clamp(grown * 1.4, 0.0, 1.0);
}

// Muro de vento em volta do jogador: três correntes de ar na faixa, girando em velocidades diferentes, com traços e
// fiapos soltos; aparece e some em `shown`.
void wall(vec2 q, vec2 cell, vec2 sz, float clock, float shown, float band, inout int rank, inout float alpha) {
	float Ro = sz.x * 0.5 - 12.0;
	float Ri = Ro - band;
	vec2 g = q;
	float r = length(g);
	float an = atan(g.y, g.x);
	if (r > Ri - 4.0 && r < Ro + 4.0) {
		for (int k = 0; k < 3; k++) {
			float fk = float(k);
			float rr = mix(Ri, Ro, (fk + 0.5) / 3.0) + sin(an * 3.0 + clock * 2.0 + fk) * 1.5;
			float sp = an / TAU_F * (5.0 + fk) + clock * (0.9 + 0.35 * fk) * (k == 1 ? -1.0 : 1.0);
			float dash = fract(sp);
			if (abs(r - rr) < 1.1 && dash < 0.62) {
				rank = dash < 0.12 ? 14 : (k == 1 ? 12 : 13);
				alpha = 0.9;
			}
		}
		if (r > Ri && r < Ro && fm_bayer(cell) < 0.12 && rank < 0) {
			rank = 12;
			alpha = 0.45;
		}
		// Folhinhas e penugem levadas pela corrente.
		for (int k = 0; k < 4; k++) {
			float a = clock * 2.6 + float(k) * 1.571;
			vec2 c = vec2(cos(a), sin(a)) * mix(Ri, Ro, 0.25 + 0.17 * float(k));
			if (length(g - c) < 1.4) {
				rank = k % 2 == 0 ? 14 : 22;
				alpha = 1.0;
			}
		}
	}
	alpha *= shown;
}

// Funil do Furacão: sobe do chão (base perto da borda de baixo) e abre para cima; só faixas (o meio deixa ver os
// presos), poeira e folhas girando. Cresce no começo e afina no fim da vida.
void funnel(vec2 q, vec2 cell, vec2 sz, float clock, float lf, float seed, inout int rank, inout float alpha) {
	float R = sz.x / 2.0;
	float base = sz.y * 0.5 - R * 0.35;
	float H = R * FUNNEL_UP * smoothstep(0.0, 0.12, lf) * (1.0 - 0.25 * smoothstep(0.85, 1.0, lf));
	float h = (base - q.y) / max(H, 1.0);
	float t = clock + seed * 10.0;
	if (h >= 0.0 && h <= 1.05) {
		float cx = sin(h * 3.2 - t * 2.5) * R * 0.12 * h;
		float hw = mix(R * 0.22, R * 0.8, pow(clamp(h, 0.0, 1.0), 1.4));
		float x = q.x - cx;
		float rel = x / hw;
		if (abs(rel) < 1.0) {
			float band = fract(h * 5.0 - t * 2.2 + asin(clamp(rel, -1.0, 1.0)) * 0.55);
			float front = sqrt(max(0.0, 1.0 - rel * rel));
			if (band < 0.2) {
				rank = rel < -0.2 ? 14 : (rel > 0.5 ? 12 : 13);
				alpha = 0.45 + 0.4 * front;
			} else if (abs(rel) > 0.86) {
				rank = rel < 0.0 ? 13 : 11;
				alpha = 0.85;
			} else if (fm_bayer(cell) < 0.12 + 0.12 * h) {
				rank = 12;
				alpha = 0.4;
			}
			if (h > 0.9 && fm_hash(floor(q.x / 2.0), floor(t * 5.0), seed) > 0.6) rank = -1;
		}
	}
	// Destroços: folhas e pedrinhas girando em volta do funil, em alturas diferentes.
	for (int k = 0; k < 6; k++) {
		float fk = float(k);
		float hk = fract(fk * 0.37 + seed);
		float a = t * (3.0 + fk * 0.4) + fk * 1.7;
		float hw = mix(R * 0.22, R * 0.8, pow(hk, 1.4)) * 1.1;
		vec2 c = vec2(cos(a) * hw, base - hk * H + sin(a) * 3.0);
		if (length(q - c) < (k % 3 == 0 ? 1.8 : 1.2)) {
			rank = k % 3 == 0 ? 22 : (k % 3 == 1 ? 33 : 14);
			alpha = 1.0;
		}
	}
	alpha *= smoothstep(0.0, 0.06, lf) * (1.0 - smoothstep(0.93, 1.0, lf));
}

// Chão do Furacão: espiral de poeira e capim deitado que gira para dentro, sombra no olho e a borda da atração.
void funnel_floor(vec2 q, vec2 cell, vec2 sz, float clock, float lf, float seed, inout int rank, inout float alpha) {
	float R = sz.x / 2.8;
	vec2 g = vec2(q.x, q.y * 1.7);
	float r = length(g);
	float an = atan(g.y, g.x);
	float t = clock + seed * 10.0;
	float k = r / R;
	if (k < 1.4) {
		float sp = an * 5.0 / TAU_F + k * 1.6 + t * 1.6;
		float arm = abs(fract(sp) - 0.5);
		if (arm < 0.08 * (1.4 - k) + 0.02 && fm_bayer(cell) < 0.9 - k * 0.45) {
			rank = k < 0.7 ? 34 : 33;
			alpha = 0.55;
		} else if (k < 0.32 && fm_bayer(cell) < 0.45) {
			rank = 31;
			alpha = 0.45;
		}
		if (abs(k - 1.4 + 0.05) < 0.03 && fract(an * 12.0 / TAU_F + t * 0.5) < 0.5) {
			rank = 33;
			alpha = 0.4;
		}
	}
	alpha *= smoothstep(0.0, 0.08, lf) * (1.0 - smoothstep(0.9, 1.0, lf));
}

void fragment() {
	float u = fx.x;
	float seed = fx.y;
	float par = fx.z;
	float mode = fx.w;
	// q: eixos do quad (x = para a frente); w: eixos do mundo, presos à célula de 2 px.
	vec2 q = (UV - 0.5) * size_px;
	vec2 w = vec2(q.x * axis.x - q.y * axis.y, q.x * axis.y + q.y * axis.x);
	vec2 cell = floor(w / FM_PX);
	w = (cell + 0.5) * FM_PX;
	q = vec2(w.x * axis.x + w.y * axis.y, -w.x * axis.y + w.y * axis.x);
	float t = TIME;
	int rank = -1;
	float alpha = 1.0;

	if (mode < 0.5) {
		wing(q, cell, size_px, u, par, rank, alpha);
	} else if (mode < 1.5) {
		ace_cut(q, cell, size_px, u, par, rank, alpha);
	} else if (mode < 2.5) {
		dash_trail(q, cell, size_px, u, par, seed * 97.0, rank, alpha);
	} else if (mode < 3.5) {
		brave_trail(q, cell, size_px, u, seed * 97.0, t, rank, alpha);
	} else if (mode < 4.5) {
		brave_aura(q, cell, size_px, u, par, seed, t, rank, alpha);
	} else if (mode < 5.5) {
		finish(q, cell, size_px, u, seed, rank, alpha);
	} else if (mode < 6.5) {
		spin(q, cell, size_px, u, seed, rank, alpha);
	} else if (mode < 7.5) {
		whirl(q, cell, size_px, u, seed, rank, alpha);
	} else if (mode < 8.5) {
		puff(q, cell, size_px, u, par, seed, rank, alpha);
	} else if (mode < 9.5) {
		xcut(q, cell, size_px, u, rank, alpha);
	} else if (mode < 10.5) {
		split(q, cell, u, rank, alpha);
	} else if (mode < 11.5) {
		toss(q, cell, size_px, u, seed * 97.0, rank, alpha);
	} else if (mode < 12.5) {
		reset_mark(q, cell, u, rank, alpha);
	} else if (mode < 13.5) {
		blind_band(q, cell, u, seed, t, rank, alpha);
	} else if (mode < 20.5) {
		whirl_ground(q, cell, size_px, u, seed, rank, alpha);
	} else if (mode < 21.5) {
		dash_ground(q, cell, size_px, u, par, seed * 97.0, rank, alpha);
	} else if (mode < 22.5) {
		toss_ground(q, cell, size_px, u, rank, alpha);
	} else if (mode < 30.5) {
		tornado(q, cell, size_px, u, seed, par, rank, alpha);
	} else if (mode < 31.5) {
		wall(q, cell, size_px, u, seed, par, rank, alpha);
	} else if (mode < 32.5) {
		funnel(q, cell, size_px, u, seed, par, rank, alpha);
	} else {
		funnel_floor(q, cell, size_px, u, seed, par, rank, alpha);
	}
	if (rank < 0 || alpha <= 0.0) discard;
	COLOR = vec4(fl_col(rank), alpha);
	COLOR.a *= attack_alpha;
}
