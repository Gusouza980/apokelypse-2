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

#include "res://shaders/fire_common.gdshaderinc"

varying vec4 fx;
varying vec2 size_px;

void vertex() {
	fx = INSTANCE_CUSTOM;
	size_px = vec2(length(MODEL_MATRIX[0].xy), length(MODEL_MATRIX[1].xy)) * 64.0;
}

vec4 over(vec4 top, vec4 under) {
	return top + under * (1.0 - top.a);
}

// Coluna de chamas em (x, y): x −1..1 de lado, y 0 = base, 1 = topo do quad.
float column(float x, float y, float hgt, float seed, float u, out float n) {
	n = fire_fbm(vec2(x * 2.0 + seed * 7.0, y * 3.0 - TIME * 6.0));
	float fine = fire_noise(vec2(x * 5.0 + seed * 3.0, y * 7.0 - TIME * 11.0));
	float yy = y / max(hgt, 0.001);
	float w = (0.7 - 0.55 * yy) * (1.0 - 0.3 * u);
	float side = 1.0 - smoothstep(w * 0.25, w, abs(x + (n - 0.5) * 1.1 * yy + (fine - 0.5) * 0.25));
	float top = 1.0 - smoothstep(0.45, 1.0, yy + (n - 0.5) * 0.6 + (fine - 0.5) * 0.2);
	return side * top * step(0.0, y);
}

void fragment() {
	float u = fx.x;
	float seed = fx.y;
	float par = fx.z;
	float mode = fx.w;
	vec2 q = UV - 0.5;
	vec4 c = vec4(0.0);
	if (mode < 0.5) {
		// Braço da estrela: lança que se estende do centro à ponta, queima da base para fora.
		float x = UV.x;
		float y = (UV.y - 0.5) * 2.0;
		float aspect = size_px.x / max(size_px.y, 1.0);
		float front = 1.0 - pow(1.0 - min(u / 0.2, 1.0), 2.0);
		float cut = smoothstep(0.3, 1.0, u) * 0.95;
		float n = fire_fbm(vec2(x * aspect * 1.6 - TIME * 9.0, y * 1.5) + seed * 9.0);
		float w = (0.9 - 0.55 * x) * (1.0 - 0.45 * u);
		float body = 1.0 - smoothstep(w * 0.3, w, abs(y + (n - 0.5) * 0.4 * x));
		body *= 1.0 - smoothstep(front - 0.06, front, x);
		body *= smoothstep(cut, cut + 0.12, x + (n - 0.5) * 0.1);
		float head = exp(-length(vec2((x - front + 0.05) * aspect, y)) * 2.2) * (1.0 - smoothstep(0.25, 0.6, u));
		float temp = body * (1.0 - 0.45 * x - 0.55 * u + (n - 0.5) * 0.45) + head * 0.45;
		float a = clamp(body * 1.6 + head, 0.0, 1.0) * (1.0 - smoothstep(0.7, 1.0, u));
		c = fire_out(temp, a, 0.55);
	} else if (mode < 1.5) {
		// Língua de fogo: a ponta corre do queimado até o jogador, serpenteando; a cauda vem atrás.
		float x = UV.x;
		float y = (UV.y - 0.5) * 2.0;
		float aspect = size_px.x / max(size_px.y, 1.0);
		float head = 1.0 - pow(1.0 - min(u / 0.5, 1.0), 2.0);
		float tail = smoothstep(0.3, 1.0, u);
		float span = max(head - tail, 0.001);
		float t = clamp((x - tail) / span, 0.0, 1.0);
		float wig = sin(x * aspect * 1.1 - TIME * 22.0 + seed * 20.0) * 0.32 * sin(3.1416 * t);
		float n = fire_fbm(vec2(x * aspect * 1.8 - TIME * 10.0, y * 1.6) + seed * 5.0);
		float w = (0.18 + 0.5 * sin(3.1416 * t)) * (0.85 + 0.3 * n);
		float body = 1.0 - smoothstep(w * 0.35, w, abs(y - wig));
		body *= step(tail, x) * step(x, head);
		float tip = exp(-length(vec2((x - head) * aspect, (y - wig) * 1.0)) * 2.5) * step(u, 0.6);
		float temp = body * (1.2 - 0.4 * (1.0 - t) - 0.3 * u + (n - 0.5) * 0.4) + tip * 0.7;
		float a = clamp(body * 1.5 + tip, 0.0, 1.0) * (1.0 - smoothstep(0.75, 1.0, u));
		c = fire_out(temp, a, 0.6);
	} else if (mode < 2.5) {
		// Cometa: chamas em volta do corpo (o meio fica quase limpo para o inimigo aparecer) e cauda.
		vec2 p = (UV - vec2(0.62, 0.5)) * vec2(size_px.x / max(size_px.y, 1.0), 1.0) * 2.0;
		float d = length(p);
		float ang = atan(p.y, p.x);
		float n = fire_fbm(vec2(ang * 1.5 + seed * 7.0, d * 3.0 - TIME * 8.0));
		float rr = 0.62;
		float ring = 1.0 - smoothstep(0.12, 0.34, abs(d - rr * (0.95 + 0.25 * n)));
		float along = clamp(-p.x / 2.2, 0.0, 1.0);
		float nt = fire_fbm(vec2(p.x * 2.0 + TIME * 10.0, p.y * 2.5) + seed * 3.0);
		float w = rr * 1.15 * (1.0 - along * 0.85);
		float tail = p.x < 0.0 ? 1.0 - smoothstep(w * 0.4, w, abs(p.y + (nt - 0.5) * 0.4 * along)) : 0.0;
		tail *= 1.0 - smoothstep(0.6, 1.0, along + (nt - 0.5) * 0.3);
		float body = max(ring, tail);
		float core = (1.0 - smoothstep(rr * 0.6, rr, d)) * 0.25;
		float temp = body * (1.15 - along * 0.8 + (n - 0.5) * 0.4) + core * 0.6;
		float a = clamp(body * 1.4 + core, 0.0, 1.0) * smoothstep(0.0, 0.08, u) * (1.0 - smoothstep(0.92, 1.0, u));
		c = fire_out(temp, a, 0.6);
	} else if (mode < 3.5) {
		// Coluna de chamas que sobe do chão, fica e se desfaz em fumaça quente.
		float x = (UV.x - 0.5) * 2.0;
		float y = 1.0 - UV.y;
		float hgt = 0.78 * (u < 0.22 ? 1.0 - pow(1.0 - u / 0.22, 2.0) : 1.0) * (1.0 - smoothstep(0.5, 1.0, u) * 0.75);
		float n;
		float body = column(x, y, hgt, seed, u, n);
		float base = exp(-length(vec2(x, y * 5.0)) * 2.5) * (1.0 - u) * 0.5;
		float temp = body * (1.05 - 0.85 * y / max(hgt, 0.01) - 0.5 * u + (n - 0.5) * 0.5) + base * 0.3;
		float a = clamp(body * 1.3 + base, 0.0, 1.0) * (1.0 - smoothstep(0.78, 1.0, u));
		c = fire_out(temp, a, 0.3);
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
		float n = fire_fbm(vec2(ang * 2.0 + seed * 9.0, d * 4.0 - TIME * 7.0));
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
		c = fire_out(temp, a, 0.55);
		c.rgb += vec3(1.0, 0.55, 0.15) * ring * 0.9;
		c.a += ring * 0.2;
	} else if (mode < 5.5) {
		// Golpe interrompido: anel claro que se parte em quatro cacos que voam para fora (pixel art).
		vec2 cell = floor((UV - 0.5) * size_px / 2.0);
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
		// Ar em chamas: chão em brasa fraca, linguinhas de fogo esparsas que nascem e somem, linhas de
		// calor subindo e a borda tremendo. O tique (z = 0) começa com uma onda do centro à borda.
		float R = length(q) * 2.0 * 1.1;
		float fin = par > 0.0 ? par : 0.1;
		float env = smoothstep(0.0, fin, u) * (1.0 - smoothstep(0.9, 1.0, u));
		float reveal = par > 0.0 ? 1.0 - smoothstep(u / par * 1.15 - 0.15, u / par * 1.15, R) : 1.0;
		float pulse = par > 0.0 ? 0.0 : exp(-u * 9.0);
		float inside = 1.0 - smoothstep(0.9, 1.0, R);
		float n = fire_fbm(q * 4.0 + seed * 7.0 + vec2(0.0, TIME * 0.3));
		float glow = inside * (0.03 + 0.08 * n + 0.14 * smoothstep(0.6, 0.97, R));
		vec4 floor_c = vec4(vec3(0.85, 0.22, 0.04) * glow, glow * 0.25);
		// linguinhas: uma por célula sorteada, subindo e piscando com fase própria
		vec2 g = q * vec2(9.0, 13.0);
		vec2 cid = floor(g);
		float h = fire_hash(cid + seed * 17.0);
		float h2 = fire_hash(cid.yx + seed * 5.0 + 3.1);
		vec2 f = fract(g) - vec2(0.5 + (h2 - 0.5) * 0.5, 0.75 + 0.2 * h2);
		float ph = fract(TIME * (0.7 + 0.6 * h) + h * 7.0);
		float life_k = sin(3.1416 * ph);
		float tall = (0.4 + 0.5 * h2) * (0.8 + 0.4 * life_k);
		float yy = -f.y / tall;
		float ww = (0.12 + 0.12 * h2) * (1.0 - yy) * life_k;
		float fl = fire_noise(vec2(cid.x * 3.0 + h * 9.0, yy * 3.0 - TIME * 7.0));
		float tongue = (1.0 - smoothstep(ww * 0.3, ww, abs(f.x + (fl - 0.5) * 0.25 * yy + sin(yy * 5.0 + TIME * 8.0 + h * 9.0) * 0.05 * yy)));
		tongue *= step(0.0, yy) * (1.0 - smoothstep(0.6 * life_k, 1.0 * life_k, yy)) * step(0.74, h) * inside;
		vec4 fire = fire_out(0.85 - 0.45 * yy + pulse * 0.3, clamp(tongue * 1.4, 0.0, 1.0) * (0.75 + 0.25 * pulse), 0.55);
		float wav = fire_noise(vec2(q.x * 6.0, q.y * 3.0 - TIME * 1.2) + seed * 5.0);
		float lines = smoothstep(0.9, 0.98, sin(q.x * 52.0 + wav * 9.0)) * smoothstep(0.45, 0.85, fire_noise(vec2(q.x * 3.0, q.y * 8.0 + TIME * 3.0)));
		vec4 shimmer = vec4(vec3(1.0, 0.7, 0.35) * lines * inside * 0.16, 0.0);
		float rim_n = fire_fbm(vec2(atan(q.y, q.x) * 3.0 + seed * 4.0, TIME * 3.0));
		float rim = (1.0 - smoothstep(0.0, 0.035, abs(R - 0.96 + (rim_n - 0.5) * 0.05))) * (0.3 + 0.5 * rim_n);
		vec4 rim_c = fire_out(0.5 + 0.3 * rim_n + pulse * 0.3, rim * (0.7 + 0.5 * pulse), 0.65);
		float wave = (1.0 - smoothstep(0.0, 0.06, abs(R - u * 5.0))) * pulse * step(R, 1.0);
		vec4 wave_c = fire_out(0.75, wave * 0.8, 0.7);
		c = over(wave_c, over(rim_c, over(fire, floor_c))) + shimmer;
		c *= env * reveal;
	} else if (mode < 9.5) {
		// Aviso da rocha gigante.
		float R = length(q) * 2.0;
		float ang = atan(q.y, q.x);
		float shade = (1.0 - smoothstep(0.1 + 0.7 * u * u, 0.3 + 0.7 * u * u, R)) * (0.08 + 0.32 * u * u);
		vec4 dark = vec4(vec3(0.05, 0.02, 0.01) * shade, shade);
		float beat = 0.55 + 0.45 * sin(TIME * (7.0 + 22.0 * u) + seed * 6.0);
		float d1 = step(0.45, fract(ang / 6.2832 * 28.0 + TIME * 0.35));
		float d2 = step(0.6, fract(ang / 6.2832 * 18.0 - TIME * 0.6));
		float r1 = (1.0 - smoothstep(0.0, 0.035, abs(R - 0.94))) * mix(0.5, 1.0, d1);
		float r2 = (1.0 - smoothstep(0.0, 0.03, abs(R - 0.74))) * d2;
		float spokes = (1.0 - smoothstep(0.0, 0.03, abs(fract(ang / 6.2832 * 6.0 + TIME * 0.12) - 0.5) * R * 3.0)) * step(0.76, R) * step(R, 0.92);
		float runes = (r1 + r2 * 0.8 + spokes * 0.7) * (0.35 + 0.65 * u) * beat;
		float crack = 1.0 - smoothstep(0.0, 0.04 + 0.05 * u, abs(fire_noise(q * 9.0 + seed * 5.0) - 0.5));
		crack *= (1.0 - smoothstep(0.15 + 0.75 * u, 0.25 + 0.75 * u, R)) * u;
		float hot = (1.0 - smoothstep(0.0, 0.7, R)) * smoothstep(0.82, 1.0, u) * 0.9;
		c = dark;
		c.rgb += vec3(1.0, 0.32, 0.05) * runes + fire_ramp(0.5 + 0.35 * u) * crack + fire_ramp(0.8) * hot;
		c.a += (runes + crack) * 0.15;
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
}
