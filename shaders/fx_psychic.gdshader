shader_type canvas_item;
render_mode blend_mix, unshaded;
global uniform float attack_alpha; // opacidade dos golpes (Configurações)

// Efeitos Psíquicos em lote (FireFx, camadas psíquicas; plano golpes-psiquico-veneno, T3).
// Desenho novo (pedido do dono: não copiar o web): pixel art em células de 2 px, paleta rosa-violeta
// com brilho ciano (psychic_common.gdshaderinc), contorno escuro onde a forma é sólida.
// INSTANCE_CUSTOM: x = progresso 0..1, y = seed, z = parâmetro, w = modo:
//   0 névoa (Bola de Névoa: brumas que giram devagar dentro do raio, com brilhos)
//   1 sala (Sala Invertida: piso em xadrez que gira ao contrário e se deforma; borda acesa e um pulso
//     que fecha para o centro a cada 0,4 s; z = duração em s)
//   2 eco (Teletransporte: anéis que se fecham no ponto de saída e implodem no fim)
//   3 olho (Visão do Futuro: olho que abre sobre o alvo marcado, olha em volta e pisca)
//   4 queda (Visão do Futuro: coluna de luz que desce até o chão e anel de impacto; o quad tem 120 px
//     a mais em cima)
//   5 psicorraio (duas fitas trançadas rosa e ciano, anéis que correm na direção do raio; eixo x)
//   6 elo (Psicocolisão: fita ondulada de alvo a alvo com um pulso que corre; eixo x)
//   7 estalo (estilhaços em estrela e anel curto: Desvarío, acertos)
//   8 onda (Extrassensorial: anel duplo que abre com ondulação)
//   9 tontura (confusão: três brilhos girando sobre a cabeça)
//   10 fenda (Teletransporte: fenda vertical que abre e fecha no destino)

#include "res://shaders/psychic_common.gdshaderinc"

const float FALL_TOP = 120.0;

varying vec4 fx;
varying vec2 size_px;
varying vec2 axis;

void vertex() {
	fx = INSTANCE_CUSTOM;
	size_px = vec2(length(MODEL_MATRIX[0].xy), length(MODEL_MATRIX[1].xy)) * 64.0;
	axis = normalize(MODEL_MATRIX[0].xy);
}

float fade_io(float u, float a, float b) {
	return smoothstep(0.0, a, u) * (1.0 - smoothstep(1.0 - b, 1.0, u));
}

// Pontilhado 4 × 4 em células de 2 px (transparência em degraus, sem gradiente liso).
float bayer(vec2 c) {
	ivec2 p = ivec2(mod(c, 4.0));
	int idx = p.x + p.y * 4;
	float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[idx] + 0.5) / 16.0;
}

// Abertura do raio na boca (plano colisao-e-origem-dos-golpes, T2): nasce fino (12% da largura) e
// abre em ~30 px numa curva suave, como um jato que sai de um bico e se espalha.
float flare(float x) {
	return 0.12 + 0.88 * smoothstep(0.0, 30.0, x);
}

void fragment() {
	float u = fx.x;
	float seed = fx.y * 997.0;
	float par = fx.z;
	float mode = fx.w;
	vec2 q = (UV - 0.5) * size_px;
	vec2 w = vec2(q.x * axis.x - q.y * axis.y, q.x * axis.y + q.y * axis.x);
	vec2 cell = floor(w / PS_PX);
	w = (cell + 0.5) * PS_PX;
	q = vec2(w.x * axis.x + w.y * axis.y, -w.x * axis.y + w.y * axis.x);
	float t = TIME;
	int rank = -1;
	float alpha = 1.0;

	if (mode < 0.5) {
		// Névoa: densidade = ruído que escorre girando + bolhas em órbita lenta, cortada por uma borda
		// que respira. Três tons claros e brilhos que piscam.
		float R = min(size_px.x, size_px.y) * 0.5;
		float r = length(w * vec2(1.0, 1.25));
		float ang = atan(w.y, w.x);
		float edge = R * (0.82 + 0.12 * sin(ang * 3.0 + t * 1.6 + seed) + 0.06 * sin(ang * 7.0 - t * 2.3));
		float k = fade_io(u, 0.12, 0.3);
		vec2 sw = vec2(cos(t * 0.6) * w.x - sin(t * 0.6) * w.y, sin(t * 0.6) * w.x + cos(t * 0.6) * w.y);
		float n = ps_noise(sw / 9.0 + seed) * 0.6 + ps_noise(w / 5.0 - vec2(t * 0.8, 0.0)) * 0.4;
		float body = (1.0 - smoothstep(edge * 0.55, edge, r)) * k;
		float dens = n * body * 1.4;
		if (dens > 0.62) rank = 4;
		else if (dens > 0.42) rank = 3;
		else if (dens > 0.26) rank = 2;
		float tw = ps_hash(cell.x, cell.y, floor(t * 6.0) + seed);
		if (r < edge * 0.9 && tw > 0.993 && k > 0.3) rank = 5;
		alpha = rank >= 4 ? 0.75 : (rank == 3 ? 0.55 : 0.4);
		if (rank >= 0 && bayer(cell) > alpha + 0.25) rank = -1;
	} else if (mode < 1.5) {
		// Sala Invertida: disco de piso em xadrez que gira ao contrário do relógio do mundo e ondula;
		// borda de 2 células acesa com marcas que correm; um anel de pulso fecha a cada 0,4 s.
		float R = min(size_px.x, size_px.y) * 0.5;
		vec2 g = w * vec2(1.0, 1.6);
		float r = length(g);
		float k = fade_io(u, 0.08, 0.15);
		float grow = R * smoothstep(0.0, 0.1, u);
		if (r < grow) {
			float time_ = u * max(par, 0.1);
			float rot = -time_ * 0.7;
			vec2 pr = vec2(cos(rot) * g.x - sin(rot) * g.y, sin(rot) * g.x + cos(rot) * g.y);
			pr += vec2(sin(pr.y * 0.08 + t * 2.0), cos(pr.x * 0.08 - t * 2.0)) * 3.0;
			vec2 tile = floor(pr / 12.0);
			bool dark = mod(tile.x + tile.y, 2.0) < 1.0;
			float rim = grow - r;
			if (rim < 4.0) {
				float dash = step(0.5, fract(atan(g.y, g.x) * 3.0 + time_ * 2.0));
				rank = dash > 0.5 ? 4 : 2;
				alpha = 0.95 * k;
			} else {
				rank = dark ? 1 : 2;
				alpha = (dark ? 0.32 : 0.22) * k;
				float ph = fract(time_ / 0.4);
				float pr_r = grow * (1.0 - ph);
				if (abs(r - pr_r) < 3.0) { rank = 3; alpha = 0.6 * k * (1.0 - ph * 0.5); }
				if (dark && ps_hash(tile.x, tile.y, floor(time_ * 2.5)) > 0.92) { rank = 6; alpha = 0.45 * k; }
			}
			if (bayer(cell) > alpha + 0.12) rank = -1;
		}
	} else if (mode < 2.5) {
		// Eco: três anéis que se fecham no centro sem parar (o puxão) e pontos que espiralam para
		// dentro; no fim (u > 0,82) tudo colapsa num clarão e estilhaça.
		float R = min(size_px.x, size_px.y) * 0.5;
		vec2 g = w * vec2(1.0, 1.4);
		float r = length(g);
		float ang = atan(g.y, g.x);
		if (u < 0.82) {
			float k = smoothstep(0.0, 0.1, u);
			for (int i = 0; i < 3; i++) {
				float ph = fract(u * 3.0 + float(i) / 3.0);
				float rr = R * (1.0 - ph);
				if (abs(r - rr) < 1.5 + ph) rank = ph > 0.7 ? 4 : 3;
			}
			for (int i = 0; i < 6; i++) {
				float ph = fract(u * 1.6 + float(i) / 6.0);
				float a = float(i) * 1.047 + ph * 3.0;
				vec2 c = vec2(cos(a), sin(a)) * R * (1.0 - ph);
				if (length(g - c) < 2.5) rank = 5;
			}
			if (r < 5.0 + 2.0 * sin(t * 20.0)) rank = 4;
			alpha = k;
		} else {
			float v = (u - 0.82) / 0.18;
			if (r < R * 0.5 * (1.0 - v) + 2.0) rank = v < 0.4 ? 5 : 4;
			float sh = mod(ang + seed, 0.785) - 0.39;
			float rr = R * (0.2 + 0.9 * v);
			if (abs(r - rr) < 3.0 && abs(sh) < 0.12) rank = 3;
			alpha = 1.0 - v * 0.6;
		}
	} else if (mode < 3.5) {
		// Olho: abre (0–15%), a pupila olha em volta e pisca; no fim acende e fecha.
		vec2 e = w - vec2(0.0, sin(t * 4.0 + seed) * 1.5);
		float hw = size_px.x * 0.5 - 2.0;
		float open_ = smoothstep(0.0, 0.15, u) * (1.0 - smoothstep(0.88, 1.0, u));
		float blink = step(0.06, abs(fract(t * 0.7 + seed) - 0.5));
		float hh = (size_px.y * 0.5 - 2.0) * open_ * blink;
		float lid = hh * (1.0 - (e.x * e.x) / (hw * hw));
		if (abs(e.x) <= hw && abs(e.y) <= lid + 1.0) {
			if (abs(e.y) > lid - 1.5) {
				rank = 0;
			} else {
				vec2 look = vec2(cos(t * 1.3 + seed), sin(t * 2.1 + seed) * 0.5) * hw * 0.3;
				float d = length(e - look);
				rank = 5;
				if (d < hh * 0.85) rank = u > 0.8 ? 5 : 3;
				if (d < hh * 0.45) rank = u > 0.8 ? 6 : 0;
				if (length(e - look - vec2(-1.5, -1.5)) < 1.2) rank = 5;
			}
		} else if (abs(e.x) <= hw + 4.0 && abs(e.y) <= 1.0 && open_ > 0.01) {
			rank = 0;
		}
	} else if (mode < 4.5) {
		// Queda: a coluna desce do alto até o chão (0–14%), fica branca e grossa, depois afina e
		// some; anel de impacto no chão e estilhaços que voam.
		float R = size_px.x * 0.5;
		float gy = size_px.y * 0.5 - R * 0.5;
		vec2 g = vec2(w.x, (w.y - gy) * 2.0);
		float gr = length(g);
		float front = -size_px.y * 0.5 + (size_px.y * 0.5 + gy) * smoothstep(0.0, 0.14, u);
		float wid = u < 0.14 ? 5.0 : mix(R * 0.55, 1.0, smoothstep(0.14, 0.7, u));
		wid *= 1.0 + 0.15 * sin(w.y * 0.3 - t * 30.0);
		if (w.y < min(front, gy) && abs(w.x) < wid) {
			float c = abs(w.x) / wid;
			rank = c < 0.35 ? 5 : (c < 0.7 ? 4 : 3);
			if (u > 0.14 && c > 0.85) rank = 6;
		}
		if (u > 0.14) {
			float v = (u - 0.14) / 0.86;
			float rr = R * (0.25 + 0.85 * sqrt(v));
			if (abs(gr - rr) < 3.0 * (1.0 - v) + 1.0) rank = v < 0.5 ? 4 : 2;
			if (gr < R * 0.6 * (1.0 - v)) rank = 5;
			float sa = atan(g.y, g.x);
			float sh = mod(sa + seed, 0.628) - 0.314;
			if (abs(gr - rr * 1.2) < 2.5 && abs(sh) < 0.08 && w.y < gy + 2.0) rank = 3;
			alpha = 1.0 - smoothstep(0.6, 1.0, v);
		}
	} else if (mode < 5.5) {
		// Psicorraio: duas fitas em senoide trançada (rosa e ciano) com miolo branco; anéis que correm
		// para a frente; a boca pulsa; afina no fim.
		float len = size_px.x;
		float x = q.x + len * 0.5;
		float hw = size_px.y * 0.5;
		float thin = (1.0 - smoothstep(0.55, 1.0, u)) * flare(x);
		float grow = len * smoothstep(0.0, 0.12, u);
		if (x <= grow) {
			float ph = x * 0.12 - t * 22.0;
			float a1 = sin(ph) * hw * 0.55 * thin;
			float a2 = sin(ph + 3.1416) * hw * 0.55 * thin;
			bool front1 = cos(ph) > 0.0;
			float d1 = abs(q.y - a1);
			float d2 = abs(q.y - a2);
			if (abs(q.y) < 2.0 * thin + 0.5) rank = 5;
			if (d1 < 2.5 * thin + 0.5 && (front1 || d2 > 2.5)) rank = 3;
			if (d2 < 2.5 * thin + 0.5 && (!front1 || d1 > 2.5)) rank = 6;
			float rp = fract(x / 22.0 - t * 3.0);
			if (rp < 0.08 && abs(q.y) < hw * 0.8 * thin && abs(q.y) > hw * 0.5 * thin) rank = 4;
			if (x < 6.0 && length(vec2(x - 2.0, q.y)) < 2.5 + sin(t * 40.0) * 0.5) rank = 5;
		}
	} else if (mode < 6.5) {
		// Elo: fita que ondula de a até b (os 35% iniciais desenham a fita) com um pulso claro que
		// corre e um botão aceso no fim.
		float len = max(size_px.x - 16.0, 1.0);
		float x = q.x + len * 0.5;
		float draw_ = len * smoothstep(0.0, 0.35, u);
		float k = 1.0 - smoothstep(0.6, 1.0, u);
		float wav = sin(x * 0.25 + seed - t * 18.0) * 3.0 * sin(3.1416 * clamp(x / len, 0.0, 1.0));
		if (x >= 0.0 && x <= draw_ && abs(q.y - wav) < 1.5 * k + 0.5) {
			rank = abs(x - draw_) < 8.0 ? 5 : 3;
		}
		if (length(vec2(x - len, q.y)) < 5.0 * k && u > 0.3) rank = 4;
	} else if (mode < 7.5) {
		// Estalo: estrela de 6 estilhaços que voam para fora e anel curto.
		float R = min(size_px.x, size_px.y) * 0.5;
		float r = length(w);
		float a = atan(w.y, w.x) + seed;
		float sh = mod(a, 1.047) - 0.5236;
		float rr = R * (0.2 + 0.8 * sqrt(u));
		if (abs(sh) * r < 1.5 && r > rr * 0.6 && r < rr) rank = u < 0.5 ? 5 : 3;
		if (abs(r - rr * 0.7) < 1.5 && u < 0.6) rank = 4;
		if (r < 4.0 * (1.0 - u)) rank = 5;
		alpha = 1.0 - smoothstep(0.6, 1.0, u);
	} else if (mode < 8.5) {
		// Onda: dois anéis que abrem (o de trás mais claro), ondulando; pontos sobem na passagem.
		float R = min(size_px.x, size_px.y) * 0.5;
		vec2 g = w * vec2(1.0, 1.6);
		float r = length(g);
		float a = atan(g.y, g.x);
		float rr = R * (0.25 + 0.75 * sqrt(u));
		float wob = sin(a * 8.0 + t * 12.0) * 2.0;
		if (abs(r - rr - wob) < 2.0) rank = 4;
		if (abs(r - rr * 0.8 + wob) < 1.5) rank = 3;
		if (abs(r - rr * 0.6) < 1.0 && mod(a * 6.0 + seed, 2.0) < 1.0) rank = 6;
		alpha = 1.0 - smoothstep(0.5, 1.0, u);
	} else if (mode < 9.5) {
		// Tontura: três brilhos de 4 pontas girando numa elipse sobre a cabeça.
		float k = fade_io(u, 0.2, 0.3);
		for (int i = 0; i < 3; i++) {
			float a = t * 5.0 + float(i) * 2.094 + seed;
			vec2 c = vec2(cos(a) * (size_px.x * 0.5 - 4.0), sin(a) * (size_px.y * 0.5 - 3.0));
			int st = ps_star(w - c, sin(a) > 0.0 ? 3.5 : 2.5);
			if (st == 2) rank = 5;
			else if (st == 1 && rank < 0) rank = i == 1 ? 6 : 3;
		}
		alpha = k;
	} else {
		// Fenda: risco vertical branco que abre num rasgo oval (0–30%), linhas de varredura saem para
		// os lados, e fecha num ponto.
		float H = size_px.y * 0.5 - 2.0;
		float open_ = sin(3.1416 * clamp(u, 0.0, 1.0));
		float hw = (size_px.x * 0.5 - 2.0) * open_ * open_;
		float edge = hw * sqrt(max(1.0 - (w.y * w.y) / (H * H), 0.0));
		float d = abs(w.x);
		if (d < edge) rank = d < edge * 0.4 ? 5 : (d < edge * 0.8 ? 3 : 0);
		else if (d < 1.5 && abs(w.y) < H * (0.3 + 0.7 * open_)) rank = 5;
		float sl = fract(w.y / 6.0 + seed);
		if (rank < 0 && sl < 0.2 && d < size_px.x * 0.5 * u && d > edge) rank = 6;
	}
	if (rank < 0) discard;
	COLOR = vec4(ps_col(rank), alpha);
	COLOR.a *= attack_alpha;
}
