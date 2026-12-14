shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;

// Efeitos das regras especiais de evolução em lote (FireFx; plano 2026-12-04-ataques-erros-e-evolucao,
// visual das evoluções). INSTANCE_CUSTOM: x = progresso 0..1, y = seed, z = parâmetro, w = modo:
//   0 braço da estrela de fogo (Brasa; UV.x 0 = centro, 1 = ponta)
//   1 língua de fogo (Superaquecimento; UV.x 0 = queimado, 1 = jogador)
//   2 cometa (Soco de Fogo: o inimigo lançado envolto em chamas; corpo em UV (0,62; 0,5), cauda atrás)
//   3 coluna de chamas (Roda de Fogo: laço; queda da tocha; UV.y 1 = chão)
//   4 combustão (estouro no alvo: núcleo branco, coluna, línguas radiais e anel no chão)
//   5 golpe interrompido (Tornado de Folhas: anel que se parte em cacos)
//   8 ar em chamas (Onda de Calor; z > 0 = fração da vida em que o ar acende; z = 0, pulso do tique)
//   9 aviso da rocha gigante (Erupção: sombra que cresce, anéis de runas girando, rachaduras)
//  10 sombra no chão (corpo em arco: encolhe no alto do voo)
// Pixel art dos modos de Fogo (0–4, 8, 9; plano 2026-12-10-fogo-pixel-art): grade de arte do mundo, 5 tons duros, poses,
// bordas em Bayer e grãos no lugar de brilho. Os modos 5 (Tornado de Folhas) e 10 (sombra, também da Semente) ficam como
// eram.

#include "res://shaders/fire_pixel.gdshaderinc"

varying vec4 fx;
varying vec2 size_px;

void vertex() {
	fx = INSTANCE_CUSTOM;
	size_px = vec2(length(MODEL_MATRIX[0].xy), length(MODEL_MATRIX[1].xy)) * 64.0;
	fp_world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

// Coluna de chamas em (x, y): x −1..1 de lado, y 0 = base, 1 = topo do quad.
float column(float x, float y, float hgt, float seed, float u, out float n) {
	float now = fp_time(TIME);
	n = fire_fbm(vec2(x * 2.0 + seed * 7.0, y * 3.0 - now * 6.0));
	float fine = fire_noise(vec2(x * 5.0 + seed * 3.0, y * 7.0 - now * 11.0));
	float yy = y / max(hgt, 0.001);
	float w = (0.7 - 0.55 * yy) * (1.0 - 0.3 * u);
	float side = 1.0 - smoothstep(w * 0.25, w, abs(x + (n - 0.5) * 1.1 * yy + (fine - 0.5) * 0.25));
	float top = 1.0 - smoothstep(0.45, 1.0, yy + (n - 0.5) * 0.6 + (fine - 0.5) * 0.2);
	return side * top * step(0.0, y);
}

global uniform float attack_alpha; // opacidade dos golpes

void fragment() {
	vec2 uv_px = fp_snap(UV);
	vec2 fcell = fp_cell();
	float rp = length(dFdx(UV)) / max(length(dFdx(fp_world)), 0.0001) * 2.0 * FP_PX; // 1 pixel de arte em r
	float u = fx.x;
	float seed = fx.y;
	float par = fx.z;
	float mode = fx.w;
	bool fire_mode = mode < 4.5 || (mode > 7.5 && mode < 9.5);
	vec2 UVq = fire_mode ? uv_px : UV;
	float TIMEq = fire_mode ? fp_time(TIME) : TIME;
	vec2 q = UVq - 0.5;
	vec4 c = vec4(0.0);
	if (mode < 0.5) {
		// Braço da estrela: lança que se estende do centro à ponta, queima da base para fora.
		float x = UVq.x;
		float y = (UVq.y - 0.5) * 2.0;
		float aspect = size_px.x / max(size_px.y, 1.0);
		float front = 1.0 - pow(1.0 - min(u / 0.2, 1.0), 2.0);
		float cut = smoothstep(0.3, 1.0, u) * 0.95;
		float n = fire_fbm(vec2(x * aspect * 1.6 - TIMEq * 9.0, y * 1.5) + seed * 9.0);
		float w = (0.9 - 0.55 * x) * (1.0 - 0.45 * u);
		float body = 1.0 - smoothstep(w * 0.3, w, abs(y + (n - 0.5) * 0.4 * x));
		body *= 1.0 - smoothstep(front - 0.06, front, x);
		body *= smoothstep(cut, cut + 0.12, x + (n - 0.5) * 0.1);
		float head = exp(-length(vec2((x - front + 0.05) * aspect, y)) * 2.2) * (1.0 - smoothstep(0.25, 0.6, u));
		float temp = body * (1.0 - 0.45 * x - 0.55 * u + (n - 0.5) * 0.45) + head * 0.45;
		float a = clamp(body * 1.6 + head, 0.0, 1.0) * (1.0 - smoothstep(0.7, 1.0, u));
		c = fp_fire(temp, a, fcell, false);
	} else if (mode < 1.5) {
		// Língua de fogo: a ponta corre do queimado até o jogador, serpenteando; a cauda vem atrás.
		float x = UVq.x;
		float y = (UVq.y - 0.5) * 2.0;
		float aspect = size_px.x / max(size_px.y, 1.0);
		float head = 1.0 - pow(1.0 - min(u / 0.5, 1.0), 2.0);
		float tail = smoothstep(0.3, 1.0, u);
		float span = max(head - tail, 0.001);
		float t = clamp((x - tail) / span, 0.0, 1.0);
		float wig = sin(x * aspect * 1.1 - TIMEq * 22.0 + seed * 20.0) * 0.32 * sin(3.1416 * t);
		float n = fire_fbm(vec2(x * aspect * 1.8 - TIMEq * 10.0, y * 1.6) + seed * 5.0);
		float w = (0.18 + 0.5 * sin(3.1416 * t)) * (0.85 + 0.3 * n);
		float body = 1.0 - smoothstep(w * 0.35, w, abs(y - wig));
		body *= step(tail, x) * step(x, head);
		float tip = exp(-length(vec2((x - head) * aspect, (y - wig) * 1.0)) * 2.5) * step(u, 0.6);
		float temp = body * (1.2 - 0.4 * (1.0 - t) - 0.3 * u + (n - 0.5) * 0.4) + tip * 0.7;
		float a = clamp(body * 1.5 + tip, 0.0, 1.0) * (1.0 - smoothstep(0.75, 1.0, u));
		c = fp_fire(temp, a, fcell, false);
	} else if (mode < 2.5) {
		// Cometa: chamas em volta do corpo (o meio fica quase limpo para o inimigo aparecer) e cauda.
		vec2 p = (UVq - vec2(0.62, 0.5)) * vec2(size_px.x / max(size_px.y, 1.0), 1.0) * 2.0;
		float d = length(p);
		float ang = atan(p.y, p.x);
		float n = fire_fbm(vec2(ang * 1.5 + seed * 7.0, d * 3.0 - TIMEq * 8.0));
		float rr = 0.62;
		float ring = 1.0 - smoothstep(0.12, 0.34, abs(d - rr * (0.95 + 0.25 * n)));
		float along = clamp(-p.x / 2.2, 0.0, 1.0);
		float nt = fire_fbm(vec2(p.x * 2.0 + TIMEq * 10.0, p.y * 2.5) + seed * 3.0);
		float w = rr * 1.15 * (1.0 - along * 0.85);
		float tail = p.x < 0.0 ? 1.0 - smoothstep(w * 0.4, w, abs(p.y + (nt - 0.5) * 0.4 * along)) : 0.0;
		tail *= 1.0 - smoothstep(0.6, 1.0, along + (nt - 0.5) * 0.3);
		float body = max(ring, tail);
		float core = (1.0 - smoothstep(rr * 0.6, rr, d)) * 0.25;
		float temp = body * (1.15 - along * 0.8 + (n - 0.5) * 0.4) + core * 0.6;
		float a = clamp(body * 1.4 + core, 0.0, 1.0) * smoothstep(0.0, 0.08, u) * (1.0 - smoothstep(0.92, 1.0, u));
		c = fp_fire(temp, a, fcell, false);
	} else if (mode < 3.5) {
		// Coluna de chamas que sobe do chão, fica e se desfaz em fumaça quente.
		float x = (UVq.x - 0.5) * 2.0;
		float y = 1.0 - UVq.y;
		float hgt = 0.78 * (u < 0.22 ? 1.0 - pow(1.0 - u / 0.22, 2.0) : 1.0) * (1.0 - smoothstep(0.5, 1.0, u) * 0.75);
		float n;
		float body = column(x, y, hgt, seed, u, n);
		float base = exp(-length(vec2(x, y * 5.0)) * 2.5) * (1.0 - u) * 0.5;
		float temp = body * (1.05 - 0.85 * y / max(hgt, 0.01) - 0.5 * u + (n - 0.5) * 0.5) + base * 0.3;
		float a = clamp(body * 1.3 + base, 0.0, 1.0) * (1.0 - smoothstep(0.78, 1.0, u));
		c = fp_fire(temp, a, fcell, false);
	} else if (mode < 4.5) {
		// Combustão: tudo o que queimava estoura de uma vez.
		vec2 p = UV - vec2(0.5, 0.62);
		float grow = 1.0 - pow(1.0 - u, 3.0);
		// anel no chão (achatado)
		float rg = length(p * vec2(1.0, 2.2)) * 2.0;
		float ring = (1.0 - smoothstep(0.0, 0.05 + 0.05 * (1.0 - u), abs(rg - grow * 0.95))) * (1.0 - u);
		// línguas radiais
		float d = length(p) * 2.0;
		float ang = atan(p.y, p.x);
		float lob = pow(abs(cos(ang * 3.0 + seed * 6.28)), 4.0);
		float n = fire_fbm(vec2(ang * 2.0 + seed * 9.0, d * 4.0 - TIMEq * 7.0));
		float reach = (0.25 + 0.6 * lob) * (0.35 + 0.65 * grow) * (1.0 - 0.35 * u);
		float tongues = 1.0 - smoothstep(reach * 0.55, reach, d + (n - 0.5) * 0.2);
		// coluna para cima
		float x = p.x * 3.2;
		float y = -p.y * 1.9;
		float hgt = (0.4 + 0.6 * grow) * (1.0 - smoothstep(0.45, 1.0, u) * 0.8);
		float nc;
		float col = column(x, y, hgt, seed + 0.3, u, nc);
		float body = max(tongues, col);
		float core = exp(-d * 9.0 / (0.35 + u)) * (1.0 - u) * (1.0 - u) * 2.0;
		float temp = body * (1.35 - 0.7 * u - d * 0.5 + (n - 0.5) * 0.4) + core;
		float a = clamp(body * 1.6 + core, 0.0, 1.0) * (1.0 - smoothstep(0.7, 1.0, u));
		c = fp_fire(temp, a, fcell, false);
		if (c.a == 0.0 && ring > 0.5) {
			c = vec4(u < 0.4 ? FP_YEL : FP_ORG, 1.0);
		}
	} else if (mode < 5.5) {
		// Golpe interrompido: anel claro que se parte em quatro cacos que voam para fora (pixel art).
		vec2 cell = floor((UVq - 0.5) * size_px / 2.0);
		vec2 p = (cell + 0.5) * 2.0 / (size_px * 0.5);
		float ang = atan(p.y, p.x);
		float shard = floor((ang + 3.1416) / 1.5708);
		float mid = (shard + 0.5) * 1.5708 - 3.1416 + 0.7854;
		vec2 push = vec2(cos(mid - 0.7854), sin(mid - 0.7854)) * u * 0.28;
		vec2 pp = p - push;
		float r = length(pp);
		float aa = mod(atan(pp.y, pp.x) + 3.1416, 1.5708);
		float gap = 0.32 + 0.25 * u;
		float in_arc = step(gap, aa) * step(aa, 1.5708 - gap * 0.4);
		float rr = 0.55 + 0.1 * u;
		float band = 1.0 - step(0.09, abs(r - rr));
		float rim = (1.0 - step(0.15, abs(r - rr))) * (1.0 - band);
		float k = u < 0.12 ? 1.0 : (u < 0.6 ? 0.85 : (u < 0.8 ? 0.55 : 0.3));
		float flash = (1.0 - step(0.2 + 0.4 * u, length(p))) * step(u, 0.15);
		vec3 col = mix(vec3(0.42, 0.3, 0.1), vec3(1.0, 0.98, 0.82), band);
		float a = max(band, rim) * in_arc * k;
		col = mix(col, vec3(1.0), flash);
		a = max(a, flash);
		c = vec4(col * a, a);
	} else if (mode < 8.5) {
		// Ar em chamas: chão com brasa em pontilhado esparso, linguinhas de pixel que nascem e somem, grãos de calor
		// subindo e a borda tracejada tremendo. O tique (z = 0) começa com uma onda do centro à borda.
		float R = length(q) * 2.0 * 1.1;
		float fin = par > 0.0 ? par : 0.1;
		float env = smoothstep(0.0, fin, u) * (1.0 - smoothstep(0.9, 1.0, u));
		float reveal = par > 0.0 ? 1.0 - smoothstep(u / par * 1.15 - 0.15, u / par * 1.15, R) : 1.0;
		float pulse = par > 0.0 ? 0.0 : exp(-floor(u * 12.0) / 12.0 * 9.0);
		float inside = step(R, 0.95);
		float k = env * reveal;
		float b = fp_bayer(fcell);
		// linguinhas: uma por célula sorteada, subindo e piscando com fase própria
		vec2 g = q * vec2(9.0, 13.0);
		vec2 cid = floor(g);
		float h = fire_hash(cid + seed * 17.0);
		float h2 = fire_hash(cid.yx + seed * 5.0 + 3.1);
		vec2 f = fract(g) - vec2(0.5 + (h2 - 0.5) * 0.5, 0.75 + 0.2 * h2);
		float ph = fract(TIMEq * (0.7 + 0.6 * h) + h * 7.0);
		float life_k = sin(3.1416 * ph);
		float tall = (0.4 + 0.5 * h2) * (0.8 + 0.4 * life_k);
		float yy = -f.y / tall;
		float ww = (0.12 + 0.12 * h2) * (1.0 - yy) * life_k;
		float fl = fire_noise(vec2(cid.x * 3.0 + h * 9.0, yy * 3.0 - TIMEq * 7.0));
		float tongue = (1.0 - smoothstep(ww * 0.3, ww, abs(f.x + (fl - 0.5) * 0.25 * yy)));
		tongue *= step(0.0, yy) * (1.0 - smoothstep(0.6 * life_k, 1.0 * life_k, yy)) * step(0.74, h) * inside;
		c = fp_fire(0.85 - 0.45 * yy + pulse * 0.3, clamp(tongue * 1.4, 0.0, 1.0) * k, fcell, false);
		// onda do tique: anel de 1 pixel de arte que corre para fora
		if (c.a == 0.0 && pulse > 0.05 && abs(R - u * 5.0) < rp && R < 1.0 && k > b * 0.5) {
			c = vec4(FP_YEL, 1.0);
		}
		// borda: fio tracejado de 1 pixel que treme (pose a pose)
		float rim_n = fire_fbm(vec2(atan(q.y, q.x) * 3.0 + seed * 4.0, TIMEq * 3.0));
		if (c.a == 0.0 && abs(R - 0.96 + (rim_n - 0.5) * 0.05) < rp * 0.6 && k > 0.3
				&& fract((fcell.x + fcell.y) / 8.0 + TIMEq) < 0.6) {
			c = vec4(rim_n > 0.55 || pulse > 0.3 ? FP_ORG : FP_RED, 1.0);
		}
		// chão em brasa: pontilhado escasso de vermelho-escuro, mais denso perto da borda
		if (c.a == 0.0) {
			float glow = inside * (0.03 + 0.05 * fire_fbm(q * 4.0 + seed * 7.0) + 0.1 * smoothstep(0.6, 0.97, R)) * k;
			if (glow > b + 0.02 && fire_hash(fcell + seed) > 0.4) {
				c = vec4(FP_DEEP, 0.85);
			} else {
				c = fp_glints(inside * 0.12 * k, seed * 29.0, TIMEq, false);
			}
		}
	} else if (mode < 9.5) {
		// Aviso da rocha gigante: sombra que adensa em pontilhado, anéis de runas tracejados de 1 pixel de arte girando,
		// raios, rachaduras de 1 pixel que acendem e o miolo em brasa no fim.
		float R = length(q) * 2.0;
		float ang = atan(q.y, q.x);
		float b = fp_bayer(fcell);
		float shade = (1.0 - smoothstep(0.1 + 0.7 * u * u, 0.3 + 0.7 * u * u, R)) * (0.08 + 0.32 * u * u);
		bool beat = fract(TIMEq * (1.2 + 3.5 * u) + seed) < 0.55;
		float d1 = step(0.45, fract(ang / 6.2832 * 28.0 + TIMEq * 0.35));
		float d2 = step(0.6, fract(ang / 6.2832 * 18.0 - TIMEq * 0.6));
		bool r1 = abs(R - 0.94) < rp * 0.6 && d1 > 0.5;
		bool r1o = abs(R - 0.94 - rp) < rp * 0.6;
		bool r2 = abs(R - 0.74) < rp * 0.6 && d2 > 0.5;
		bool spokes = abs(fract(ang / 6.2832 * 6.0 + TIMEq * 0.12) - 0.5) * R * 6.2832 / 6.0 < rp * 0.6 && R > 0.76 && R < 0.92;
		float crack_v = abs(fire_noise(q * 9.0 + seed * 5.0) - 0.5);
		bool crack = crack_v < rp * (1.2 + 0.8 * u) && R < 0.2 + 0.75 * u && u > 0.15;
		bool hot = R < 0.7 * smoothstep(0.82, 1.0, u) && b < 0.6;
		float on = 0.35 + 0.65 * u;
		if (r1 || r2 || spokes) {
			c = on > b ? vec4(beat ? FP_ORG : FP_RED, 1.0) : vec4(0.0);
		} else if (r1o && u > 0.2) {
			c = vec4(0.17, 0.04, 0.03, 1.0);
		} else if (crack) {
			c = vec4(u > 0.6 ? FP_YEL : FP_ORG, 1.0);
		} else if (hot) {
			c = vec4(fp_tone(0.75 + (b - 0.5) * 0.3, false), 1.0);
		} else if (shade * 1.4 > b) {
			c = vec4(vec3(0.05, 0.02, 0.01) * 0.75, 0.75);
		}
	} else {
		// Sombra: elipse escura que encolhe e clareia no alto do arco.
		float up = sin(3.1416 * u);
		float s = 1.0 - 0.45 * up;
		float d = length(q * 2.0) / s;
		float a = (1.0 - smoothstep(0.45, 1.0, d)) * 0.45 * (1.0 - 0.45 * up);
		a *= smoothstep(0.0, 0.1, u) * (1.0 - smoothstep(0.9, 1.0, u));
		c = vec4(0.0, 0.0, 0.0, a);
	}
	COLOR = c;
	COLOR *= attack_alpha;
}
