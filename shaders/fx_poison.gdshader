shader_type canvas_item;
render_mode blend_mix, unshaded;
global uniform float attack_alpha; // opacidade dos golpes (Configurações)

// Efeitos de Veneno em lote (FireFx, camadas de veneno; plano golpes-psiquico-veneno, T4).
// Desenho novo (pedido do dono: não copiar o web): pixel art em células de 2 px, lodo roxo e ácido
// verde (poison_common.gdshaderinc), contorno escuro.
// INSTANCE_CUSTOM: x = progresso 0..1, y = seed, z = parâmetro, w = modo:
//   0 respingo (Lama Tóxica: bolotas que voam em leque para a frente do quad, esticam e pingam)
//   1 poça (Tóxico: lodo que borbulha, borda que treme, bolhas que estouram; z = 1 com brilho ácido)
//   2 espinho (Espinhos Tóxicos: z = 0 girando no voo; 1 cravado no chão, brilha e afunda no fim)
//   3 corte em X (Corte Venenoso: um risco diagonal que atravessa e pinga; z = passo, 0 ou 1)
//   4 onda de lama (Onda de Lama: anel grosso de lodo que abre até a borda do quad no ritmo do
//     pulseGrow, com crista de bolhas)
//   5 estouro de veneno (Venenochoque: bolhas e anel; z = 1 contra envenenado, maior e com ácido)
//   6 chiado (Spray Ácido: bolhinhas verdes que sobem e fumaça)
//   7 bolhas do envenenado (duas bolhas que sobem e estouram; z = 1 verde, Corroído)
// (Os orbes do Poder Guardado saíram daqui: agora são um quad por orbe na camada viva do AreaSystem, com
// shaders/fx_psy_venom_evo.gdshader, para o orbe estourado sumir.)

#include "res://shaders/poison_common.gdshaderinc"

varying vec4 fx;
varying vec2 size_px;
varying vec2 axis;

void vertex() {
	fx = INSTANCE_CUSTOM;
	size_px = vec2(length(MODEL_MATRIX[0].xy), length(MODEL_MATRIX[1].xy)) * 64.0;
	axis = normalize(MODEL_MATRIX[0].xy);
}

float bayer(vec2 c) {
	ivec2 p = ivec2(mod(c, 4.0));
	int idx = p.x + p.y * 4;
	float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[idx] + 0.5) / 16.0;
}

void fragment() {
	float u = fx.x;
	float seed = fx.y * 997.0;
	float par = fx.z;
	float mode = fx.w;
	// q: eixos do quad (x = para a frente); w: eixos do mundo, presos à célula de 2 px.
	vec2 q = (UV - 0.5) * size_px;
	vec2 w = vec2(q.x * axis.x - q.y * axis.y, q.x * axis.y + q.y * axis.x);
	vec2 cell = floor(w / PO_PX);
	w = (cell + 0.5) * PO_PX;
	q = vec2(w.x * axis.x + w.y * axis.y, -w.x * axis.y + w.y * axis.x);
	float t = TIME;
	int rank = -1;
	float alpha = 1.0;

	if (mode < 0.5) {
		// Respingo: 5 bolotas saem do centro em leque de ±0,6 rad, perdem força e caem um pouco;
		// esticam na direção do voo e soltam pingos.
		float R = size_px.x * 0.5;
		for (int i = 0; i < 5; i++) {
			float a = (float(i) / 4.0 - 0.5) * 1.2 + (po_hash(float(i), seed, 1.0) - 0.5) * 0.3;
			float sp = 0.6 + 0.4 * po_hash(float(i), seed, 2.0);
			float d = R * sp * (1.0 - (1.0 - u) * (1.0 - u));
			vec2 c = vec2(cos(a), sin(a)) * d + vec2(0.0, u * u * 10.0) * axis.x;
			float br = (3.5 - 1.5 * u) * (0.8 + 0.4 * po_hash(float(i), seed, 3.0));
			vec2 dd = q - c;
			dd.x *= 0.7;
			float l = length(dd);
			if (l < br) rank = l > br - 1.4 ? 0 : (dd.y < -br * 0.3 ? 4 : 2);
			if (length(q - c * 0.6) < 1.2 * (1.0 - u) && u > 0.2) rank = 3;
		}
		alpha = 1.0 - smoothstep(0.75, 1.0, u);
	} else if (mode < 1.5) {
		// Poça: lodo em elipse (y achatado), borda tremendo; o miolo escurece; bolhas nascem em células
		// sorteadas, crescem e estouram num anel.
		float R = size_px.x * 0.5 - 2.0;
		vec2 g = w * vec2(1.0, size_px.x / max(size_px.y, 1.0));
		float r = length(g);
		float ang = atan(g.y, g.x);
		float k = smoothstep(0.0, 0.1, u) * (1.0 - smoothstep(0.82, 1.0, u));
		float edge = R * k * (0.88 + 0.08 * sin(ang * 5.0 + t * 2.0 + seed) + 0.04 * sin(ang * 11.0 - t * 3.0));
		if (r < edge) {
			float n = po_noise(g / 7.0 + vec2(t * 0.3, seed));
			rank = r > edge - 2.0 ? 0 : (n > 0.62 ? 3 : (n > 0.35 ? 2 : 1));
			if (r > edge - 4.0 && r <= edge - 2.0) rank = 3;
			if (par > 0.5 && n > 0.8) rank = 6;
			// Bolhas: grade de 10 px, cada célula com fase própria.
			vec2 bc = floor(g / 10.0);
			float ph = fract(t * (0.6 + po_hash(bc.x, bc.y, seed) * 0.8) + po_hash(bc.y, bc.x, seed));
			vec2 bp = (bc + 0.5) * 10.0 + (vec2(po_hash(bc.x, bc.y, 5.0), po_hash(bc.x, bc.y, 6.0)) - 0.5) * 4.0;
			if (length(bp) < edge - 5.0 && po_hash(bc.x, bc.y, seed + 7.0) > 0.45) {
				vec2 bd = g - bp;
				if (ph < 0.8) {
					int b = po_bubble(bd, 1.0 + ph * 3.5);
					if (b >= 0) rank = b == 3 ? (par > 0.5 ? 6 : 3) : (b == 5 ? (par > 0.5 ? 7 : 4) : 0);
				} else if (abs(length(bd) - 5.0 * ph) < 1.0) {
					rank = 4;
				}
			}
			alpha = r > edge - 4.0 ? 1.0 : 0.85;
		}
	} else if (mode < 2.5) {
		// Espinho: miolo e 4 pontas em cruz (no voo gira; no chão fica em X), contorno, sombra.
		float rot = par < 0.5 ? u * 9.0 : 0.35 + seed * 0.01; // no chão: inclinado, cada um de um jeito
		vec2 p = vec2(cos(rot) * w.x + sin(rot) * w.y, -sin(rot) * w.x + cos(rot) * w.y);
		float sink = par > 0.5 ? smoothstep(0.93, 1.0, u) : 0.0;
		p.y += sink * 6.0;
		// 4 pontas que afinam (largura 0,2 × o que falta até a ponta) e um miolo redondo.
		vec2 a = abs(p);
		float major = max(a.x, a.y);
		float minor = min(a.x, a.y);
		float L = 10.0;
		bool arm = major < L && minor < (L - major) * 0.2 + 0.4;
		bool hub = length(p) < 2.2;
		bool rim = (major < L + 1.5 && minor < (L + 1.5 - major) * 0.2 + 1.6) || length(p) < 3.4;
		if (arm || hub) {
			rank = hub ? 1 : (major > L - 3.5 ? 4 : (p.x + p.y < 0.0 ? 3 : 2));
			if (par > 0.5 && major > L - 3.5 && fract(t * 1.5 + seed) < 0.1) rank = 5;
		} else if (rim) {
			rank = 0;
		}
		if (par > 0.5 && rank < 0 && length(w * vec2(1.0, 2.6) - vec2(0.0, 18.0)) < 8.0) { rank = 0; alpha = 0.3; }
		if (sink > 0.0 && w.y > 6.0 - sink * 6.0 + 2.0) rank = -1;
	} else if (mode < 3.5) {
		// Corte: risco diagonal (passo 0 = de cima, 1 = de baixo) que corre pelo quad em 0–30%,
		// grosso no meio, fio claro; depois escurece e pinga gotas verdes.
		float R = size_px.x * 0.5;
		float dir = par < 0.5 ? 1.0 : -1.0;
		vec2 a = vec2(-R * 0.55, -R * 0.55 * dir);
		vec2 b = vec2(R * 0.75, R * 0.55 * dir);
		vec2 ab = b - a;
		float h = clamp(dot(q - a, ab) / dot(ab, ab), 0.0, 1.0);
		float d = length(q - (a + ab * h));
		float run = smoothstep(0.0, 0.3, u);
		float th = 4.5 * sin(3.1416 * h) * (1.0 - smoothstep(0.5, 1.0, u)) + 0.5;
		if (h <= run && d < th) rank = d < th * 0.35 ? (u < 0.4 ? 5 : 4) : (d < th * 0.7 ? 3 : 2);
		else if (h <= run && d < th + 1.5 && u < 0.5) rank = 0;
		if (u > 0.3) {
			for (int i = 0; i < 4; i++) {
				float hh = 0.2 + 0.2 * float(i);
				// Ponto do risco levado para o mundo; o pingo cai em y do mundo.
				vec2 c = a + ab * hh;
				vec2 cw = vec2(c.x * axis.x - c.y * axis.y, c.x * axis.y + c.y * axis.x);
				cw.y += (u - 0.3) * 40.0 * (0.6 + po_hash(float(i), seed, 4.0));
				if (length((w - cw) * vec2(1.0, 0.7)) < 1.8) rank = 6;
			}
		}
		alpha = 1.0 - smoothstep(0.7, 1.0, u);
	} else if (mode < 4.5) {
		// Onda de lama: anel grosso de lodo do centro até a borda (raio ∝ √u, como o pulso que abre),
		// com crista de bolhas por fora e uma película fina que fica para trás.
		float R = size_px.x * 0.5 - 4.0;
		vec2 g = w * vec2(1.0, size_px.x / max(size_px.y, 1.0));
		float r = length(g);
		float ang = atan(g.y, g.x);
		// A frente segue o pulseGrow do AreaSystem (abre rápido e desacelera), igual à área de dano.
		float e = 1.0 - pow(1.0 - u, 2.35);
		float front = R * e * (0.3 + 0.7 * e);
		float wob = sin(ang * 9.0 + seed) * 2.0 + sin(ang * 17.0 - t * 6.0) * 1.0;
		float band = 9.0 * (1.0 - u * 0.5);
		float dr = front + wob - r;
		if (dr >= 0.0 && dr < band) {
			rank = dr < 2.0 ? 0 : (dr < 4.0 ? 4 : (dr < band * 0.6 ? 3 : 2));
			float bc = floor(ang * 8.0 + seed);
			if (dr < 6.0 && po_hash(bc, floor(t * 6.0), 1.0) > 0.85) rank = 5;
		} else if (dr >= band && dr < band + front * 0.4) {
			if (bayer(cell) < 0.3 * (1.0 - u)) rank = 1;
		}
		alpha = 1.0 - smoothstep(0.8, 1.0, u);
	} else if (mode < 5.5) {
		// Estouro: bolhas que saem em volta e estouram; anel. Contra envenenado: maior, com ácido.
		float R = size_px.x * 0.5;
		float r = length(w);
		bool hot = par > 0.5;
		float rr = R * (0.3 + 0.7 * sqrt(u));
		if (abs(r - rr) < 1.5 && u < 0.7) rank = hot ? 7 : 4;
		for (int i = 0; i < 7; i++) {
			float a = float(i) * 0.898 + seed;
			float d = rr * (0.55 + 0.35 * po_hash(float(i), seed, 8.0));
			vec2 c = vec2(cos(a), sin(a) * 0.8) * d;
			float br = (hot ? 3.5 : 2.5) * (1.0 - u);
			int b = po_bubble(w - c, br);
			if (b >= 0) rank = b == 3 ? (hot && i % 2 == 0 ? 6 : 3) : (b == 5 ? 5 : 0);
		}
		if (r < 4.0 * (1.0 - u) * (hot ? 1.5 : 1.0)) rank = 5;
		alpha = 1.0 - smoothstep(0.6, 1.0, u);
	} else if (mode < 6.5) {
		// Chiado: bolhinhas verdes sobem tremendo; um tufo de fumaça clara sobe e some.
		for (int i = 0; i < 5; i++) {
			float ph = fract(u + float(i) * 0.2);
			vec2 c = vec2((po_hash(float(i), seed, 9.0) - 0.5) * size_px.x * 0.6 + sin(t * 20.0 + float(i)) * 1.0,
				size_px.y * 0.3 - ph * size_px.y * 0.6);
			int b = po_bubble(w - c, 1.5 + 1.0 * (1.0 - ph));
			if (b >= 0) rank = b == 0 ? 8 : (b == 5 ? 7 : 6);
		}
		vec2 sc = vec2(0.0, -size_px.y * 0.1 - u * 10.0);
		float sn = po_noise((w - sc) / 4.0 + seed);
		if (rank < 0 && length((w - sc) * vec2(1.0, 1.3)) < 7.0 * (0.5 + u) * (0.7 + 0.5 * sn) && bayer(cell) < 0.5 * (1.0 - u)) {
			rank = 7;
			alpha = 0.6;
		}
	} else {
		// Bolhas do envenenado: duas bolhas que sobem do corpo, crescem e estouram em anel.
		bool green = par > 0.5;
		for (int i = 0; i < 2; i++) {
			float ph = clamp(u * 1.3 - float(i) * 0.3, 0.0, 1.0);
			if (ph <= 0.0) continue;
			vec2 c = vec2((float(i) - 0.5) * 6.0 + sin(ph * 8.0 + seed) * 1.5, size_px.y * 0.35 - ph * size_px.y * 0.7);
			if (ph < 0.82) {
				int b = po_bubble(w - c, 1.5 + ph * 2.5);
				if (b >= 0) rank = b == 0 ? (green ? 8 : 0) : (b == 5 ? (green ? 7 : 5) : (green ? 6 : 3));
			} else if (abs(length(w - c) - 4.0 * ph) < 1.0) {
				rank = green ? 7 : 4;
			}
		}
	}
	if (rank < 0) discard;
	vec3 c = po_col(rank);
	COLOR = vec4(c, alpha);
	COLOR.a *= attack_alpha;
}
