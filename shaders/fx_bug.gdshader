shader_type canvas_item;
render_mode blend_mix, unshaded;
global uniform float attack_alpha; // opacidade dos golpes (Configurações)

// Golpes de Inseto (plano 2026-12-05-golpes-inseto, T4). Desenho do Godot, não o do web: quitina com anéis e brilho,
// veneno verde-amarelado (#c6e86a, a cor do número repartido), prata do Vento Prateado e seda da Teia. Células de 2 px
// nos eixos do mundo, como os outros efeitos de golpe. Cada forma desenhada é a forma que acerta.
// Usado pelas camadas de Inseto do FireFx (efeitos curtos), pela camada viva das teias do AreaSystem e pelo BugFx
// (enxame dos infestados e fio do dano repartido). Quad de ±32 px (FireFx.quad_mesh), girado no rumo do golpe.
// INSTANCE_CUSTOM: x = progresso 0..1 (camada viva: idade), y = seed, z = parâmetro, w = modo:
//   0 mandíbulas da Picada (z = meio arco; + 10 = evoluída: quatro pares em 360° e o corte em X da Tesoura X)
//      quad = 2 × (raio + 10)
//   1 Megachifre (z = quanto afina até a ponta): chifre de quitina que investe dentro de uma bainha de energia do
//      tamanho exato da faixa que acerta; quad = (comprimento + 24) × 2 × (meia largura + 8), centro no meio da faixa
//   2 Zumbido (z = 1 evoluído: enxame em volta): ondas sonoras que vibram até a borda do alcance; quad = 2 × (raio + 10)
//   3 Vento Prateado (z = arco): frentes de vento com escamas prateadas que brilham; quad = 2 × raio + 16
//   4 Agulha Dupla (z = raio da picada): ferrão que entra até o ponto do golpe, veneno e a borda do raio; quad =
//      2 × (raio + 16), centrado no ponto
//   5 Ida e Volta (z = 1 evoluída): rastro na faixa da investida, batidas de asa e a volta na chegada; quad =
//      (comprimento + 2 × largura) × 2,6 × largura
//   6 estouro da Teia (z = 1 se acabou sem ser pisada + 2 evoluída): fios que arrebentam até o raio; quad = 2 × (raio + 10)
//   7 acerto da agulha do Míssil de Espinhos (camada própria: podem ser dezenas)
//   20 chão do Megachifre (sulco do tamanho da faixa) · 21 chão da Ida e Volta (marcas da faixa)
//   30 teia viva no chão (AreaSystem; x = idade, y = seed, z = tempo que falta + 100 se evoluída): armando, armada,
//      perto de acabar; quad = 2 × (raio do estouro + 6)
//   40 enxame do infestado (BugFx; z = raio da órbita) · 41 fio do dano repartido (BugFx; quad = (comprimento + 20) × 40)

const float PX = 2.0;
const float TAU_B = 6.2832;
const float PI_B = 3.14159;

varying vec4 fx;
varying vec2 size_px;
varying vec2 axis;

void vertex() {
	fx = INSTANCE_CUSTOM;
	size_px = vec2(length(MODEL_MATRIX[0].xy), length(MODEL_MATRIX[1].xy)) * 64.0;
	axis = normalize(MODEL_MATRIX[0].xy);
}

// Paleta: 0..4 quitina (contorno → brilho), 10..14 veneno (14 = miolo claro, 13 = #c6e86a), 20..25 prata (24 lilás,
// 25 reflexo verde), 30..33 seda (sombra, fio, fio claro, orvalho), 40/41 terra marcada. 50 = asa translúcida.
vec3 bug_col(int r) {
	if (r < 10) {
		if (r <= 0) return vec3(0.078, 0.059, 0.024);
		if (r == 1) return vec3(0.231, 0.165, 0.063);
		if (r == 2) return vec3(0.431, 0.322, 0.125);
		if (r == 3) return vec3(0.659, 0.529, 0.235);
		return vec3(0.910, 0.831, 0.557);
	}
	if (r < 20) {
		if (r == 10) return vec3(0.173, 0.239, 0.047);
		if (r == 11) return vec3(0.435, 0.561, 0.110);
		if (r == 12) return vec3(0.647, 0.788, 0.247);
		if (r == 13) return vec3(0.776, 0.910, 0.416);
		return vec3(0.937, 0.988, 0.761);
	}
	if (r < 30) {
		if (r == 20) return vec3(0.424, 0.478, 0.525);
		if (r == 21) return vec3(0.706, 0.761, 0.800);
		if (r == 22) return vec3(0.886, 0.918, 0.937);
		if (r == 23) return vec3(1.0);
		if (r == 24) return vec3(0.851, 0.804, 0.961);
		return vec3(0.894, 0.969, 0.690);
	}
	if (r < 40) {
		if (r == 30) return vec3(0.490, 0.522, 0.467);
		if (r == 31) return vec3(0.875, 0.906, 0.839);
		if (r == 32) return vec3(0.984, 1.0, 0.957);
		return vec3(0.788, 0.949, 1.0);
	}
	if (r == 40) return vec3(0.165, 0.122, 0.071);
	if (r == 41) return vec3(0.361, 0.290, 0.173);
	return vec3(0.902, 0.961, 1.0);
}

float bh(float a, float b, float c) {
	return fract(sin(a * 12.9898 + b * 78.233 + c * 37.719) * 43758.5453);
}

float bayer4(vec2 c) {
	ivec2 p = ivec2(mod(c, 4.0));
	int idx = p.x + p.y * 4;
	float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[idx] + 0.5) / 16.0;
}

float seg_d(vec2 p, vec2 a, vec2 b, out float t) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	t = clamp(dot(pa, ba) / max(dot(ba, ba), 0.0001), 0.0, 1.0);
	return length(pa - ba * t);
}

float ease_o(float x) {
	x = clamp(x, 0.0, 1.0);
	return 1.0 - (1.0 - x) * (1.0 - x);
}

vec2 rot2(vec2 p, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(c * p.x - s * p.y, s * p.x + c * p.y);
}

vec2 bez(vec2 a, vec2 b, vec2 c, float t) {
	float m = 1.0 - t;
	return m * m * a + 2.0 * m * t * b + t * t * c;
}

// Mandíbula: curva da articulação `a` até a ponta `c`, puxada por `b`; grossa na base, fina na ponta, com dentes na
// borda de dentro. Devolve a distância à borda (< 0 dentro); tt = ponto ao longo (0 base, 1 ponta); out_side > 0 = lado
// de fora da curva.
float jaw_sd(vec2 p, vec2 a, vec2 b, vec2 c, float w0, out float tt, out float out_side) {
	float best = 100000.0;
	tt = 0.0;
	out_side = 0.0;
	vec2 prev = a;
	for (int i = 1; i <= 10; i++) {
		vec2 nxt = bez(a, b, c, float(i) / 10.0);
		float s;
		float d = seg_d(p, prev, nxt, s);
		if (d < best) {
			best = d;
			tt = (float(i - 1) + s) / 10.0;
			vec2 dir = nxt - prev;
			out_side = dir.x * (p.y - prev.y) - dir.y * (p.x - prev.x);
		}
		prev = nxt;
	}
	float wdt = w0 * pow(1.0 - tt, 1.1) * (0.6 + 0.4 * sin(PI_B * min(tt * 1.6 + 0.2, 1.0))) + 0.6;
	if (out_side < 0.0 && tt > 0.25 && tt < 0.78 && fract(tt * 9.0) < 0.4) wdt += 1.6;
	return best - wdt;
}

// Inseto pequeno visto de cima, virado para +x: corpo escuro, cabeça e duas asas que batem (`flap` 1 em cima, < 0
// embaixo). Devolve o índice da paleta ou −1.
int fly_rank(vec2 p, float flap) {
	vec2 b = p / vec2(4.4, 3.0);
	float bb = dot(b, b);
	if (bb < 1.0) {
		if (bb > 0.55) return 10;
		if (p.x > 1.8) return 1; // cabeça escura
		return p.y < 0.0 ? 14 : 13; // abdômen verde que brilha
	}
	vec2 w1 = vec2(p.x + 1.0, p.y + 3.6 * flap);
	vec2 w2 = vec2(p.x + 1.0, p.y - 3.6 * flap);
	if (length(w1 / vec2(3.4, 2.2)) < 1.0 || length(w2 / vec2(3.4, 2.2)) < 1.0) return 50;
	return -1;
}

void fragment() {
	float u = fx.x;
	float seed = fx.y;
	float par = fx.z;
	float mode = fx.w;
	// q: eixos do quad (x = para a frente); w: eixos do mundo, presos à célula de 2 px.
	vec2 q = (UV - 0.5) * size_px;
	vec2 w = vec2(q.x * axis.x - q.y * axis.y, q.x * axis.y + q.y * axis.x);
	vec2 cell = floor(w / PX);
	w = (cell + 0.5) * PX;
	q = vec2(w.x * axis.x + w.y * axis.y, -w.x * axis.y + w.y * axis.x);
	float t = TIME;
	int rank = -1;
	float alpha = 1.0;

	if (mode < 0.5) {
		// Picada: as mandíbulas abrem (0..0,3), fecham num estalo (0,3..0,4) e somem. No estalo, a cunha do golpe acende.
		bool evo = par > 9.0;
		float half_a = evo ? par - 10.0 : par;
		float R = size_px.x * 0.5 - 10.0;
		bool full = half_a > 3.0;
		int pairs = full ? (evo ? 4 : 3) : 1;
		float h = full ? PI_B / float(pairs) * 0.92 : half_a;
		float open_t = ease_o(u / 0.3);
		float snap = smoothstep(0.3, 0.4, u);
		float ang = 0.6 * open_t * (1.0 - snap);
		float grow = mix(0.8, 1.0, open_t);
		float fade = 1.0 - smoothstep(0.72, 1.0, u);
		float rr = length(q);
		float an = atan(q.y, q.x);
		float flash = snap * (1.0 - smoothstep(0.45, 0.85, u));
		bool inside = rr < R && (full || abs(an) < half_a);
		if (inside && flash > 0.0) {
			if (bayer4(cell) < 0.2 * flash) {
				rank = 12;
				alpha = 0.5;
			}
			if (rr > R - 2.2) {
				rank = 13;
				alpha = 0.9 * flash;
			} else if (!full && abs(an) > half_a - 2.2 / max(rr, 1.0) && rr > R * 0.25 && bayer4(cell) < 0.6) {
				rank = 12;
				alpha = 0.7 * flash;
			}
		}
		for (int k = 0; k < 4; k++) {
			if (k >= pairs) break;
			float base_a = float(k) * TAU_B / float(pairs);
			vec2 lp = rot2(q, -base_a);
			lp.y = abs(lp.y);
			vec2 A = vec2(cos(h * 1.05), sin(h * 1.05)) * R * 0.4 * grow;
			vec2 B = vec2(cos(h * 0.62), sin(h * 0.62)) * R * 1.04 * grow;
			vec2 C = vec2(cos(0.05), sin(0.05)) * R * 0.97 * grow;
			vec2 jp = rot2(lp - A, -ang) + A;
			float tt;
			float side;
			float d = jaw_sd(jp, A, B, C, R * (evo ? 0.1 : 0.085), tt, side);
			if (d < 0.0) {
				alpha = 1.0;
				if (d > -1.5) rank = 0;
				else if (tt > 0.78) rank = evo ? 14 : 13;
				else if (tt > 0.66) rank = 12;
				else if (side > 0.0) rank = 4;
				else rank = d < -3.2 ? 1 : 2;
			}
			// Estalo onde as pontas se encontram.
			float v = clamp((u - 0.34) / 0.3, 0.0, 1.0);
			if (v > 0.0 && v < 1.0) {
				vec2 c = rot2(q, -base_a) - vec2(R * 0.97, 0.0);
				c = rot2(c, 0.785);
				float arm = 9.0 * (1.0 - v) + 3.0;
				if ((abs(c.x) < 1.2 && abs(c.y) < arm) || (abs(c.y) < 1.2 && abs(c.x) < arm)) {
					rank = length(c) < 3.0 ? 14 : 13;
					alpha = 1.0;
				}
			}
		}
		if (evo) {
			// Tesoura X: dois cortes cruzados que atravessam o círculo inteiro.
			float v = clamp((u - 0.36) / 0.5, 0.0, 1.0);
			if (v > 0.0 && v < 1.0) {
				for (int s = 0; s < 2; s++) {
					float a = (s == 0 ? 0.785 : -0.785);
					vec2 dir = vec2(cos(a), sin(a));
					float along = dot(q, dir);
					float off = abs(q.x * dir.y - q.y * dir.x);
					float th = 3.0 * (1.0 - v) * (1.0 - pow(abs(along) / R, 2.0)) + 0.4;
					if (abs(along) < R * ease_o(v * 3.0) && off < th) {
						rank = off < th * 0.45 ? 14 : 13;
						alpha = 1.0;
					} else if (abs(along) < R * ease_o(v * 3.0) && off < th + 1.6) {
						rank = 11;
						alpha = 1.0 - v;
					}
				}
			}
		}
		alpha *= fade;
	} else if (mode < 1.5) {
		// Megachifre: chifre e bainha avançam juntos (0..0,14), seguram e o chifre recolhe um pouco no fim.
		float L = size_px.x - 24.0;
		float B = size_px.y * 0.5 - 8.0;
		float x = q.x + L * 0.5;
		float y = q.y;
		float ext = ease_o(u / 0.14);
		float tip = L * ext * (1.0 - 0.3 * smoothstep(0.55, 0.95, u));
		float s = clamp(x / max(L, 1.0), 0.0, 1.0);
		float hw = B * (1.0 - s * par);
		float fade = 1.0 - smoothstep(0.6, 1.0, u);
		// Bainha: a faixa exata que acerta, com riscos de velocidade e a borda acesa.
		if (x >= 0.0 && x <= L * ext && abs(y) <= hw) {
			float e = hw - abs(y);
			float row = floor(y / 4.0);
			float streak = fract(x / 24.0 - u * 7.0 + bh(row, 3.0, seed));
			alpha = fade;
			if (e < 2.0) rank = 13;
			else if (x > L - 2.0) rank = 13;
			else if (streak < 0.28 && bh(row, 7.0, seed) > 0.45) {
				rank = 14;
				alpha = 0.6 * fade;
			} else if (bayer4(cell) < 0.3) {
				rank = 12;
				alpha = 0.4 * fade;
			}
		}
		// O chifre: quitina com anéis e um brilho que corre; curva de leve e termina em ponta.
		float sh = x / max(tip, 1.0);
		if (x >= -6.0 && sh <= 1.0) {
			// Cone que afina até a ponta, curvado para cima como o chifre de um besouro; anéis inclinados.
			float cs = clamp(sh, 0.0, 1.0);
			float yy = y + B * 0.3 * cs * cs;
			float hh = B * 0.62 * pow(1.0 - cs, 1.35) + 0.5;
			float d = abs(yy) - hh;
			if (d < 0.0) {
				alpha = max(fade, 0.0);
				float ring = fract((x + yy * 0.6) / 9.0);
				if (d > -1.6) rank = 0;
				else if (cs > 0.86) rank = 4;
				else if (yy < -hh * 0.4 && yy > -hh * 0.62) rank = 4;
				else if (ring < 0.2 && cs < 0.8) rank = 1;
				else rank = yy > -hh * 0.1 ? 2 : 3;
				float g = fract(u * 2.2) * tip;
				if (abs(x - g) < 3.0 && yy < 0.0 && d < -1.6) rank = 14;
			}
		}
		// Onda de choque na ponta, quando o chifre chega ao fim.
		float v = clamp((u - 0.12) / 0.4, 0.0, 1.0);
		if (v > 0.0 && v < 1.0) {
			vec2 c = vec2(x - L, y);
			float ring = 4.0 + v * B * 1.0;
			if (abs(length(c) - ring) < 1.6 * (1.0 - v) + 0.6 && abs(atan(c.y, c.x)) < 1.25) {
				rank = 14;
				alpha = 1.0 - v;
			}
		}
	} else if (mode < 2.5) {
		// Zumbido: três ondas vibram do corpo até a borda; a borda do alcance fica tracejada e treme.
		bool evo = par > 0.5;
		float R = size_px.x * 0.5 - 10.0;
		float rr = length(q);
		float an = atan(q.y, q.x);
		float fade = 1.0 - smoothstep(0.7, 1.0, u);
		if (rr < R && bh(cell.x, cell.y, floor(t * 30.0)) > (evo ? 0.94 : 0.97)) {
			rank = 13;
			alpha = 0.55 * fade;
		}
		for (int k = 0; k < 3; k++) {
			float fk = float(k);
			float g = ease_o(clamp(u * 1.5 - fk * 0.2, 0.0, 1.0));
			if (g <= 0.0) continue;
			float rk = R * (0.2 + 0.8 * g) + sin(an * (evo ? 22.0 : 16.0) + t * 80.0 + fk * 2.0) * 1.4 * (1.0 - g * 0.5);
			float th = (evo ? 2.3 : 1.6) * (1.0 - 0.25 * fk);
			if (abs(rr - rk) < th && bayer4(cell) >= 0.3 * fk * g) {
				rank = k == 0 ? 14 : (k == 1 ? 13 : 12);
				alpha = (0.95 - 0.25 * fk) * fade;
			}
		}
		if (abs(rr - R) < 1.2 && u > 0.12 && fract(an * R / 9.0 + t * 3.0) < 0.55) {
			rank = evo ? 14 : 13;
			alpha = 0.85 * fade;
		}
		if (evo) {
			// Enxame: dez insetos dão voltas dentro do alcance.
			for (int i = 0; i < 10; i++) {
				float fi = float(i);
				float orb = R * (0.5 + 0.42 * bh(fi, 1.0, seed));
				float sp = 4.0 + 1.5 * bh(fi, 2.0, seed);
				float ph = t * sp * (i % 2 == 0 ? 1.0 : -1.0) + fi * 0.628 + seed * TAU_B;
				vec2 c = vec2(cos(ph), sin(ph)) * orb;
				vec2 vd = vec2(-sin(ph), cos(ph)) * (i % 2 == 0 ? 1.0 : -1.0);
				vec2 lp = q - c;
				lp = vec2(dot(lp, vd), dot(lp, vec2(-vd.y, vd.x)));
				int r = fly_rank(lp, fract(t * 24.0 + fi * 0.37) < 0.5 ? 1.0 : -0.4);
				if (r >= 0) {
					rank = r;
					alpha = fade;
				}
			}
		}
	} else if (mode < 3.5) {
		// Vento Prateado: frentes de vento abrem no arco e levam escamas que brilham; a borda do alcance acende.
		float R = size_px.x * 0.5 - 8.0;
		float rr = length(q);
		float an = atan(q.y, q.x);
		float half_a = par * 0.5;
		float front = R * (0.25 + 0.75 * ease_o(u / 0.55));
		float side_t = 1.0 - smoothstep(half_a * 0.7, half_a + 0.02, abs(an));
		float fade = 1.0 - smoothstep(0.7, 1.0, u);
		if (abs(an) <= half_a + 0.04 && rr <= R + 2.0) {
			for (int i = 2; i >= 0; i--) {
				float fi = float(i);
				float br = front - fi * R * 0.15 + sin(an * 6.0 + fi * 2.0 + seed * 9.0 + u * 6.0) * 2.5;
				float th = (3.2 - fi * 0.8) * side_t * (1.0 - u * 0.5);
				if (th > 0.5 && abs(rr - br) < th && br <= R) {
					rank = i == 0 ? 23 : (i == 1 ? 22 : 21);
					alpha = fade;
				} else if (i == 0 && th > 0.5 && rr > br + th && rr < br + th + 2.0 && br <= R) {
					rank = 20;
					alpha = 0.8 * fade;
				}
			}
			// Riscos de vento finos.
			float row = floor(rr / 5.0);
			float sa = fract(an * 3.0 + u * 2.0 + bh(row, 4.0, seed));
			if (rr < front && rr > R * 0.2 && abs(fract(rr / 5.0) - 0.5) < 0.2 && sa < 0.18 && bh(row, 5.0, seed) > 0.55 && rank < 0) {
				rank = 21;
				alpha = 0.55 * fade * side_t;
			}
			// Escamas: losangos numa grade polar que correm para fora e piscam (prata, branco, lilás, verde).
			float drift = u * 26.0;
			float ci = floor((rr - drift) / 8.0);
			float cj = floor(an / 0.13);
			float hs = bh(ci, cj, seed * 31.0);
			float pc = (ci + 0.5) * 8.0 + drift;
			float pa = (cj + 0.5) * 0.13 + (bh(cj, ci, 2.0) - 0.5) * 0.06;
			vec2 off = vec2(rr - pc, (an - pa) * rr);
			if (hs > 0.55 && pc < front + 4.0 && pc > R * 0.15 && pc < R && abs(off.x) + abs(off.y) < 2.6) {
				float tw = sin(t * 14.0 + hs * 40.0);
				rank = tw > 0.5 ? 23 : (hs > 0.85 ? 24 : (hs > 0.72 ? 25 : 21));
				alpha = fade;
			}
			// Borda do alcance.
			if (abs(rr - R) < 1.2 && u > 0.3 && u < 0.85 && bayer4(cell) < 0.6 * side_t) {
				rank = 22;
				alpha = 0.7 * fade;
			}
		}
	} else if (mode < 4.5) {
		// Agulha Dupla: o ferrão entra até passar do ponto do golpe, o veneno espirra e a borda do raio acende.
		float Rs = par;
		float e = u < 0.28 ? ease_o(u / 0.28) : 1.0 - smoothstep(0.45, 1.0, u) * 0.75;
		float tipx = mix(-Rs - 18.0, Rs * 0.25, e);
		float fade = 1.0 - smoothstep(0.7, 1.0, u);
		float x = q.x;
		float y = q.y;
		if (x < tipx) {
			float ft = tipx - x;
			float th = (ft < 12.0 ? 2.8 * ft / 12.0 : 2.8 + (ft - 12.0) * 0.05) + 0.3;
			if (abs(y) < th) {
				alpha = fade;
				if (abs(y) > th - 1.4 && ft > 3.0) rank = 0;
				else if (ft < 7.0) rank = ft < 3.0 ? 14 : 13;
				else if (fract((ft - 7.0) / 9.0) < 0.28) rank = 1;
				else rank = y < 0.0 ? 4 : 3;
			}
		}
		float v = clamp((u - 0.24) / 0.55, 0.0, 1.0);
		if (v > 0.0 && v < 1.0) {
			float rr = length(q);
			float rv = mix(Rs * 0.35, Rs, ease_o(v * 1.4));
			if (abs(rr - rv) < 1.3 && bayer4(cell) > v * 0.5) {
				rank = 13;
				alpha = 1.0 - v;
			}
			for (int i = 0; i < 6; i++) {
				float a = float(i) * 1.047 + seed * 6.0;
				vec2 p = vec2(cos(a), sin(a)) * (4.0 + ease_o(v) * Rs * 0.8);
				if (length(q - p) < 2.0 * (1.0 - v) + 0.9) {
					rank = i % 2 == 0 ? 13 : 12;
					alpha = 1.0;
				}
			}
			vec2 c = rot2(q - vec2(Rs * 0.25, 0.0), 0.785);
			float arm = 8.0 * (1.0 - v) + 2.0;
			if ((abs(c.x) < 1.1 && abs(c.y) < arm) || (abs(c.y) < 1.1 && abs(c.x) < arm)) {
				rank = length(c) < 3.0 ? 14 : 13;
				alpha = 1.0;
			}
		}
	} else if (mode < 5.5) {
		// Ida e Volta: o rastro corre de trás para a frente na faixa da investida, as batidas de asa ficam no caminho e a chegada
		// faz a curva da volta.
		bool evo = par > 0.5;
		float W = size_px.y / 2.6;
		float L = size_px.x - 2.0 * W;
		float x = q.x + L * 0.5;
		float y = q.y;
		float hw = W * 0.5;
		float head = L * ease_o(u / 0.22);
		float tail = L * smoothstep(0.12, 0.75, u);
		float fade = 1.0 - smoothstep(0.75, 1.0, u);
		// Rastro: largo na cabeça, fino na cauda; a borda da faixa que acerta fica marcada por fora.
		if (x >= tail && x <= head + 1.0) {
			float k = (x - tail) / max(head - tail, 1.0);
			float hk = hw * (0.3 + 0.7 * k);
			float ay = abs(y);
			if (ay < hk) {
				alpha = (0.45 + 0.55 * k) * fade;
				if (ay < hk * (evo ? 0.4 : 0.28)) rank = 14;
				else if (ay > hk - 1.6) rank = 11;
				else rank = 13;
				float row = floor(y / 3.0);
				if (fract(x / 26.0 + u * 5.0 + bh(row, 1.0, seed)) < 0.3 && bh(row, 2.0, seed) > 0.45 && ay < hk - 2.0) rank = 23;
			} else if (ay < hw && ay > hw - 1.2 && fract(x / 8.0) < 0.5) {
				rank = 12;
				alpha = 0.7 * fade;
			}
		}
		if (evo && x >= tail && x <= head) {
			for (int s = 0; s < 2; s++) {
				float sg = s == 0 ? 1.0 : -1.0;
				float ph = x * 0.09 - u * 30.0;
				float yy = sg * sin(ph) * hw * 0.8;
				if (abs(y - yy) < 1.3) {
					rank = sg * cos(ph) > 0.0 ? 14 : 11;
					alpha = fade;
				}
			}
		}
		// Batidas de asa que ficam no caminho: chevrons que apontam para a frente.
		for (int i = 0; i < 3; i++) {
			float fi = float(i);
			float cx = head - (fi + 0.6) * W * 1.2;
			if (cx < tail || cx < 0.0) continue;
			float cv = (x - cx) + abs(y) * 0.9;
			if (abs(cv) < 1.6 && abs(y) < hw * 0.95) {
				rank = i == 0 ? 23 : 22;
				alpha = (0.95 - 0.25 * fi) * fade;
			} else if (abs(cv + 2.2) < 0.8 && abs(y) < hw * 0.9) {
				rank = 11;
				alpha = (0.8 - 0.25 * fi) * fade;
			}
		}
		// A volta: um arco que se curva na chegada.
		float v = clamp((u - 0.16) / 0.5, 0.0, 1.0);
		if (v > 0.0) {
			float rr0 = hw * (evo ? 1.25 : 0.9);
			vec2 c = vec2(x - L, y + rr0);
			float aa = atan(c.y, c.x);
			float prog = ease_o(v) * PI_B * 1.05;
			float from_a = PI_B * 0.5 - aa;
			if (from_a < 0.0) from_a += TAU_B;
			if (abs(length(c) - rr0) < (evo ? 2.0 : 1.5) && from_a <= prog) {
				rank = from_a > prog - 0.5 ? 14 : 13;
				alpha = fade;
			}
		}
	} else if (mode < 6.5) {
		// Estouro da Teia: os fios arrebentam até o raio do estouro e soltam gotas grudentas.
		int fl = int(par + 0.5);
		bool expire = (fl & 1) != 0;
		bool evo = (fl & 2) != 0;
		float R = size_px.x * 0.5 - 10.0;
		float e = ease_o(u / 0.3);
		float fade = (1.0 - smoothstep(0.5, 1.0, u)) * (expire ? 0.65 : 1.0);
		float rr = length(q);
		float an = atan(q.y, q.x) + seed * TAU_B;
		float n = evo ? 12.0 : 8.0;
		float sector = TAU_B / n;
		float la = mod(an, sector);
		float ds = min(la, sector - la) * rr;
		float gap0 = R * (0.35 + 0.3 * u);
		if (ds < 1.0 && rr < R * e && abs(rr - gap0) > R * 0.25 * u) {
			rank = 32;
			alpha = fade;
		}
		for (int k = 0; k < 3; k++) {
			float rk = R * (0.3 + 0.3 * float(k)) * mix(0.6, 1.08, e);
			float sec = floor(an / sector);
			if (bh(sec, float(k), seed) > 0.45 && abs(rr - rk) < 0.9) {
				rank = 31;
				alpha = fade;
			}
		}
		for (int j = 0; j < 12; j++) {
			if (float(j) >= n) break;
			float fj = float(j);
			float aj = (fj + 0.5) * sector - seed * TAU_B;
			float dj = R * (0.3 + 0.72 * e * (0.6 + 0.4 * bh(fj, 9.0, seed)));
			vec2 c = vec2(cos(aj), sin(aj)) * dj;
			if (length(q - c) < (evo ? 2.3 : 1.7)) {
				rank = evo && !expire ? 13 : 33;
				alpha = fade;
			}
		}
		if (!expire) {
			if (abs(rr - R) < 1.6 && u < 0.6) {
				rank = 13;
				alpha = 1.0 - u / 0.6;
			} else if (rr < R && u < 0.5 && bayer4(cell) < 0.16 * (1.0 - u * 2.0) && rank < 0) {
				rank = 12;
				alpha = 0.45;
			}
		} else if (abs(rr - R) < 1.0 && u < 0.6 && bayer4(cell) < 0.5) {
			rank = 31;
			alpha = 0.6 * (1.0 - u / 0.6);
		}
	} else if (mode < 7.5) {
		// Agulha do Míssil de Espinhos que crava: estrela verde, anel e três lascas que voltam.
		float rr = length(q);
		vec2 c = rot2(q, 0.785);
		float arm = 8.0 * (1.0 - u) + 2.0;
		if ((abs(c.x) < 1.1 && abs(c.y) < arm) || (abs(c.y) < 1.1 && abs(c.x) < arm)) {
			rank = rr < 3.0 ? 14 : 13;
			alpha = 1.0 - u;
		}
		if (abs(rr - (2.0 + u * 9.0)) < 0.9 && bayer4(cell) > u) {
			rank = 12;
			alpha = 1.0 - u;
		}
		for (int i = 0; i < 3; i++) {
			float a = PI_B + (float(i) - 1.0) * 0.7;
			vec2 p = vec2(cos(a), sin(a)) * (3.0 + u * 13.0);
			if (length(q - p) < 1.4) {
				rank = 3;
				alpha = 1.0 - u;
			}
		}
	} else if (mode < 20.5) {
		// Chão do Megachifre: sulco do tamanho da faixa, com riscos no sentido da chifrada.
		float L = size_px.x - 24.0;
		float B = size_px.y * 0.5 - 8.0;
		float x = q.x + L * 0.5;
		float y = q.y;
		float hw = B * (1.0 - clamp(x / max(L, 1.0), 0.0, 1.0) * par);
		float lf = 1.0 - smoothstep(0.3, 1.0, u);
		if (x >= 0.0 && x <= L && abs(y) <= hw) {
			float e = hw - abs(y);
			float row = floor(y / 3.0);
			if (e < 2.0) {
				rank = 41;
				alpha = 0.6 * lf;
			} else if (bh(row, 11.0, seed) > 0.7 && fract(x / 34.0 + bh(row, 12.0, seed)) < 0.7) {
				rank = 40;
				alpha = 0.5 * lf;
			} else if (bayer4(cell) < 0.14) {
				rank = 41;
				alpha = 0.3 * lf;
			}
		}
	} else if (mode < 21.5) {
		// Chão da Ida e Volta: duas marcas de arrasto nas bordas da faixa e terra levantada no meio.
		float W = size_px.y / 2.6;
		float L = size_px.x - 2.0 * W;
		float x = q.x + L * 0.5;
		float y = q.y;
		float hw = W * 0.5;
		float lf = 1.0 - smoothstep(0.3, 1.0, u);
		if (x >= 0.0 && x <= L && abs(y) < hw) {
			float e = hw - abs(y);
			if (e < 2.0 && bh(floor(x / 4.0), y > 0.0 ? 1.0 : 2.0, seed) > 0.25) {
				rank = 40;
				alpha = 0.55 * lf;
			} else if (bayer4(cell) < 0.12) {
				rank = 41;
				alpha = 0.35 * lf;
			}
		}
	} else if (mode < 30.5) {
		// Teia viva: os fios se tecem do centro para fora enquanto arma (0,35 s); armada, o orvalho brilha e uma onda
		// corre uma vez pelos fios; perto do fim, os fios se desfazem. O último anel é o raio do estouro.
		float R = size_px.x * 0.5 - 6.0;
		bool evo = par >= 100.0;
		float rem = evo ? par - 100.0 : par;
		float arm = clamp(u / 0.35, 0.0, 1.0);
		float endf = clamp(rem / 1.2, 0.0, 1.0);
		float rr = length(q);
		float an = atan(q.y, q.x) + PI_B + seed * TAU_B;
		float n = evo ? 12.0 : 9.0;
		float sector = TAU_B / n;
		float la = mod(an, sector);
		float reach_ = R * ease_o(arm * 1.2);
		float thick = evo ? 1.15 : 0.85;
		float base_a = 0.4 + 0.6 * endf;
		if (min(la, sector - la) * rr < thick && rr < reach_) {
			rank = 31;
			alpha = (0.9 - 0.4 * rr / R) * base_a;
		}
		int rings = evo ? 7 : 5;
		for (int k = 0; k < 7; k++) {
			if (k >= rings) break;
			float fk = float(k);
			float shown = clamp(arm * float(rings) * 1.15 - fk, 0.0, 1.0);
			if (shown <= 0.0) continue;
			float rk = R * (0.22 + 0.78 * (fk + 1.0) / float(rings));
			float rp = rk * cos(sector * 0.5) / cos(la - sector * 0.5) - sin(la / sector * PI_B) * rk * 0.05;
			if (abs(rr - rp) < thick && la / sector <= shown) {
				rank = k == rings - 1 ? 30 : 31;
				alpha = (k == rings - 1 ? 0.75 : 0.85 - 0.3 * rr / R) * base_a;
				if (bh(cell.x, cell.y, 7.0) > 0.9) {
					rank = evo && bh(cell.y, cell.x, 3.0) > 0.5 ? 13 : (sin(t * 5.0 + bh(cell.x, cell.y, 1.0) * 30.0) > 0.4 ? 32 : 33);
					alpha = base_a;
				}
			}
		}
		if (rr < 4.5 * arm) {
			rank = 32;
			alpha = base_a;
		}
		float wave = (u - 0.35) / 0.4;
		if (wave > 0.0 && wave < 1.0 && rank >= 30 && abs(rr - wave * R) < 5.0) {
			rank = 32;
			alpha = 1.0;
		}
		// Perto do fim, os fios se rompem em pedaços (não em pontos soltos).
		if (endf < 1.0 && bh(floor(rr / 7.0), floor(an / sector * 3.0), seed) > 0.25 + 0.75 * endf) rank = -1;
	} else if (mode < 40.5) {
		// Enxame do infestado: três insetos dão voltas em elipse no corpo, cada um com um halo verde; os de trás ficam
		// mais apagados. Animado pelo relógio do shader: o lado da CPU só escreve onde e de que tamanho.
		float orb = par;
		for (int i = 0; i < 3; i++) {
			float fi = float(i);
			float sp = (2.6 + 0.5 * fi) * (i == 1 ? -1.0 : 1.0);
			float ph = t * sp + seed * TAU_B + fi * 2.094;
			vec2 c = vec2(cos(ph) * orb, sin(ph) * orb * 0.45 + sin(t * 6.0 + fi * 2.3 + seed * 9.0) * 2.5);
			vec2 vd = normalize(vec2(-sin(ph), cos(ph) * 0.45) * sign(sp));
			vec2 lp = q - c;
			lp = vec2(dot(lp, vd), dot(lp, vec2(-vd.y, vd.x)));
			int r = fly_rank(lp, fract(t * 22.0 + fi * 0.37 + seed) < 0.5 ? 1.0 : -0.4);
			bool front_ = sin(ph) > -0.25;
			if (r >= 0) {
				rank = r;
				alpha = front_ ? 1.0 : 0.65;
			} else if (rank < 0) {
				// Rastro: três pontos verdes que ficam para trás na órbita.
				for (int j = 1; j <= 3; j++) {
					float pj = ph - sign(sp) * float(j) * 0.32;
					vec2 cj = vec2(cos(pj) * orb, sin(pj) * orb * 0.45 + sin((t - float(j) * 0.04) * 6.0 + fi * 2.3 + seed * 9.0) * 2.5);
					if (length(q - cj) < 1.6 - float(j) * 0.25) {
						rank = 13;
						alpha = 0.7 - float(j) * 0.18;
					}
				}
			}
		}
	} else {
		// Fio do dano repartido: um fio de seda verde sai do atingido e uma conta de luz corre até o outro; estala ao
		// chegar.
		float L = size_px.x - 20.0;
		float x = q.x + L * 0.5;
		float tt = clamp(x / max(L, 1.0), 0.0, 1.0);
		float sag_px = min(9.0, L * 0.08);
		float sag = sag_px * sin(PI_B * tt);
		float travel = ease_o(u / 0.55);
		float fade = 1.0 - smoothstep(0.55, 1.0, u);
		float dy = abs(q.y - sag);
		if (x >= 0.0 && x <= L && tt <= travel && dy < 2.6) {
			// Fio com contorno escuro, para ler por cima da multidão.
			rank = dy < 1.2 ? 13 : 10;
			alpha = (dy < 1.2 ? 0.9 : 0.6) * fade;
		}
		if (u < 0.6) {
			vec2 bead = vec2(travel * L, sag_px * sin(PI_B * travel));
			float db = length(vec2(x, q.y) - bead);
			if (db < 2.8) {
				rank = 14;
				alpha = 1.0;
			} else if (db < 5.5) {
				rank = 13;
				alpha = 0.55;
			}
		}
		// Estalo na saída (o atingido).
		float v0 = clamp(u / 0.3, 0.0, 1.0);
		if (v0 < 1.0 && abs(length(vec2(x, q.y)) - (2.0 + v0 * 6.0)) < 1.0) {
			rank = 13;
			alpha = 1.0 - v0;
		}
		float v = clamp((u - 0.5) / 0.4, 0.0, 1.0);
		if (v > 0.0 && v < 1.0 && abs(length(vec2(x - L, q.y)) - (2.0 + v * 7.0)) < 1.0) {
			rank = 14;
			alpha = 1.0 - v;
		}
	}

	if (rank < 0 || alpha <= 0.0) discard;
	COLOR = vec4(bug_col(rank), rank == 50 ? alpha * 0.55 : alpha);
	COLOR.a *= attack_alpha;
}
