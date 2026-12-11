shader_type canvas_item;
render_mode blend_mix, unshaded;
global uniform float attack_alpha; // opacidade dos golpes (Configurações)

// Golpes de Lutador (plano 2026-12-06-golpes-lutador, T5). Desenho do Godot, não o do web: corpo a corpo pesado e seco —
// punho de energia na cor do tipo, riscos de velocidade, onda de choque no chão com poeira em torrões e estrela de impacto;
// sem fogo. Aura em azul-claro e ki em dourado. Células de 2 px nos eixos do mundo, como os outros efeitos de golpe.
// Paleta e peças em fight_common.gdshaderinc. INSTANCE_CUSTOM: x = progresso 0..1 (idade / vida), y = seed, z = parâmetro,
// w = modo. Quads girados na mira têm +x para a frente.
// FireFx, ar:
//   0 Golpe de Caratê: lâmina da mão em arco (girado; z = meio arco × sentido); quad = 2 × (raio + 14)
//   1 soco (girado; z = 0 Soco Crescente, 1 Soco Poderoso); quad = 2 × (raio + 14), centro no corpo
//   2 Quebra-Telha: mão em cutelo caindo no chão; quad 64 × 120, chão 16 px acima da base
//   3 Chute Giratório: perna e rastro girando (z = ângulo de saída); quad = 2 × (raio + 12), achatado
//   4 chute descendente no centro; quad 64 × 110, chão 14 px acima da base
//   5 Onda de Vácuo: soco no ar e onda de pressão; quad = 2 × (raio + 10), achatado
//   6 puxão do vácuo: linhas de vento que convergem e o centro que comprime; quad = 2 × (alcance + 10), achatado
//   7 estouro do vácuo: anel de choque forte; quad = 2 × (raio + 16), achatado
//   8 Soco Mach: rastro e punho (girado; z = 1 último soco da rajada); quad = (comprimento + 48) × (largura + 24)
//   9 saraivada do Combate Corpo a Corpo (girado); quad = (comprimento + 24) × (largura + 24)
//   10 Último Soco (girado); quad = (comprimento + 60) × (largura × 1,3 + 60)
//   11 carga da Explosão Focal (segue o jogador); quad 104
//   12 explosão da Explosão Focal; quad = 2 × (raio + 16), achatado
//   14 pulso do Soco Crescente que alimenta o potenciador (segue o jogador); quad 64 × 72
//   15 X do Corte Cruzado na saída (girado); quad 64
//   16 esfera de aura sugada pela bola (girado no rumo); quad 28 × 14
// FireFx, estalos (camada própria: podem ser dezenas):
//   20 estrela de impacto (z: 0 acerto, 1 crítico da aura, 2 quebra do Vulnerável, 3 crítico em atordoado, 4 estouro da
//      esfera, 5 lasca de pedra); quad 40
// FireFx, chão:
//   30 onda de choque com poeira (z = força 0..1 + 10 × variante: 0 poeira, 1 ki vermelho); quad = 2 × (raio + 12), achatado
//   31 cratera rachada (z: 0 Quebra-Telha, 1 chute descendente, 2 cratera do Megasoco); quad = 2 × (raio + 8), achatado
//   32 fenda da Onda Quebradora (girado; z = fração da vida em que ela cresce); quad = (comprimento + 16) × 34
//   33 aviso do segundo impacto do Megasoco; quad = 2 × (raio + 8), achatado
// FireFx, estados (camada própria: pode haver centenas):
//   40 Vulnerável sobre o inimigo (z = acúmulos 1..8); quad 34 × 18
//   41 Agrupados: anel que se fecha no pé; quad 44 × 24
// Nó do jogador (fight_fx.gd RushAura; x = relógio):
//   50 defesa baixa do Combate Corpo a Corpo (z = s que faltam); quad 64 × 76, centro no meio do corpo

#include "res://shaders/forms_common.gdshaderinc"
#include "res://shaders/earth_common.gdshaderinc"
#include "res://shaders/fight_common.gdshaderinc"

varying vec4 fx;
varying vec2 size_px;
varying vec2 axis;

void vertex() {
	fx = INSTANCE_CUSTOM;
	size_px = vec2(length(MODEL_MATRIX[0].xy), length(MODEL_MATRIX[1].xy)) * 64.0;
	axis = normalize(MODEL_MATRIX[0].xy);
}

// Diferença de ângulo em −π..π.
float ang_d(float a, float b) {
	return mod(a - b + 3.14159, FT_TAU) - 3.14159;
}

// Arco de corte: crescente fino que afina para trás (`th` px na frente, 1 px no fim), `behind` 0..T atrás da frente, com dois
// fios de ar por dentro. Devolve o índice ou −1 (crista branca na borda de fora, depois claro → tipo → escuro, pontilhado no
// fim do rastro).
int trail_band(float l, float th, float r1, float behind, float T, vec2 cell) {
	if (behind < 0.0 || behind > T) return -1;
	float k = behind / T;
	float t = mix(th, 1.5, k);
	if (k > 0.45 && fm_bayer(cell) < (k - 0.45) * 1.8) return -1;
	if (l <= r1 + 1.0 && l >= r1 - t) {
		if (l > r1 - 2.0) return k < 0.5 ? 6 : 5;
		if (l > r1 - t * 0.5) return k < 0.35 ? 5 : 4;
		return k < 0.3 ? 4 : (k < 0.6 ? 3 : 2);
	}
	for (int j = 1; j < 3; j++) {
		float rj = r1 - t - 3.0 - 5.0 * float(j);
		if (k < 0.7 - 0.2 * float(j) && abs(l - rj) < 1.0 && fm_bayer(cell) < 0.75) return j == 1 ? 4 : 3;
	}
	return -1;
}

void fragment() {
	float u = fx.x;
	float seed = fx.y;
	float par = fx.z;
	float mode = fx.w;
	vec2 q0 = (UV - 0.5) * size_px;
	vec2 w = vec2(q0.x * axis.x - q0.y * axis.y, q0.x * axis.y + q0.y * axis.x);
	vec2 cell = floor(w / FT_PX);
	w = (cell + 0.5) * FT_PX;
	vec2 q = vec2(w.x * axis.x + w.y * axis.y, -w.x * axis.y + w.y * axis.x);
	float flat_k = size_px.x / max(size_px.y, 1.0);
	vec2 g = vec2(q.x, q.y * flat_k);
	float l = length(g);
	float ang = atan(g.y, g.x);
	int rank = -1;
	float alpha = 1.0;

	if (mode < 0.5) {
		// Golpe de Caratê: a mão em cutelo varre o arco; atrás fica o rastro cortante com crista branca.
		float R = size_px.x * 0.5 - 14.0;
		float half_ = max(abs(par), 0.2);
		float sg = par < 0.0 ? -1.0 : 1.0;
		float sweep = ft_ease(u / 0.38);
		float front = sg * (-half_ + 2.0 * half_ * sweep);
		float a = atan(q.y, q.x);
		float behind = sg * ang_d(front, a);
		if (half_ > 3.0) behind = mod(behind + FT_TAU, FT_TAU);
		bool inside = abs(a) <= half_ + 0.08 || half_ > 3.0;
		float lq = length(q);
		float T = min(2.0 * half_ * sweep + 0.05, 1.15);
		if (inside) rank = trail_band(lq, 9.0, R, behind, T, cell);
		// fio de ar cortado fora do arco
		if (rank < 0 && inside && behind >= 0.0 && behind < T * 0.7 && abs(lq - R - 5.0) < 1.0 && fm_bayer(cell) < 0.6) {
			rank = 5;
			alpha = 0.6;
		}
		// a mão: lâmina reta da palma na frente do arco
		if (u < 0.42) {
			// brilho da mão em cutelo na frente do corte
			vec2 dir = vec2(cos(front), sin(front));
			int st = ft_star4(q - dir * (R - 4.0), 9.0, front, 3.0);
			if (st > 0) rank = st == 2 ? 6 : 5;
		}
		// estalo na ponta onde o arco termina
		float v = (u - 0.3) / 0.3;
		if (v > 0.0 && v < 1.0) {
			vec2 tip = vec2(cos(sg * half_), sin(sg * half_)) * R * 0.86;
			int st = ft_star4(q - tip, 13.0 * sin(v * 3.14159), 0.4, 3.5);
			if (st > 0) rank = st == 2 ? 6 : 4;
		}
		if (u > 0.5 && fm_bayer(cell) < (u - 0.5) * 2.2) rank = -1;
	} else if (mode < 1.5) {
		// Soco: o punho sai do corpo e estala na frente; o Soco Poderoso é maior e solta três arcos de choque em cone.
		bool power = par > 0.5;
		float R = size_px.x * 0.5 - 14.0;
		float s = clamp(R * (power ? 0.24 : 0.26), 6.0, power ? 14.0 : 10.0);
		float go = ft_ease(u / (power ? 0.2 : 0.22));
		float fx_ = mix(R * 0.1, R * 0.62, go);
		if (u < 0.55) {
			int f = ft_fist(q - vec2(fx_, 0.0), s, power ? 3.0 : 0.0, cell);
			if (f >= 0) rank = f;
			if (rank < 0 && u < 0.4) {
				float st = ft_streak(q, fx_ - s * 1.1, R * 0.7, 5.0, seed * 7.0);
				if (st > 0.0 && abs(q.y) < s * 1.1 && abs(fract(q.y / 5.0) - 0.5) < 0.2) {
					rank = st > 0.6 ? 5 : (st > 0.3 ? 4 : 3);
					alpha = 0.85;
				}
			}
		}
		float v = (u - (power ? 0.14 : 0.16)) / 0.34;
		if (v > 0.0 && v < 1.0 && rank < 0) {
			vec2 tip = vec2(fx_ + s * 1.2, 0.0);
			int st = ft_star4(q - tip, (power ? 22.0 : 12.0) * sin(min(v * 1.6, 1.0) * 3.14159 * 0.5) * (1.0 - v), 0.0, 4.0);
			if (st > 0) rank = st == 2 ? 6 : 4;
		}
		if (power) {
			float a = atan(q.y, q.x);
			float lq = length(q);
			for (int k = 0; k < 3; k++) {
				float vk = (u - 0.12 - float(k) * 0.07) / 0.4;
				if (vk < 0.0 || vk > 1.0) continue;
				float rr = R * (0.5 + 0.55 * ft_ease(vk));
				float th = 3.0 * (1.0 - vk) + 1.2;
				if (abs(a) < 0.95 - 0.1 * float(k) && abs(lq - rr) < th && rank < 0) {
					rank = lq > rr ? 6 : 4;
					if (vk > 0.5 && fm_bayer(cell) < (vk - 0.5) * 2.0) rank = -1;
				}
			}
		}
	} else if (mode < 2.5) {
		// Quebra-Telha: a mão em cutelo desce de cima e para no chão; clarão achatado e riscos no impacto.
		float floor_y = size_px.y * 0.5 - 16.0;
		float fall = clamp(u / 0.2, 0.0, 1.0);
		float bottom = floor_y - 70.0 * (1.0 - fall * fall);
		// mão em cutelo de lado: borda da palma embaixo, dedos juntos, polegar dobrado; o alto se desfaz em riscos
		vec2 h = vec2(q.x, q.y - (bottom - 13.0));
		float palm = ft_box(h - vec2(0.0, 2.0), vec2(4.0, 11.0), 3.0);
		float thumb = ft_box(h - vec2(-4.5, -1.0), vec2(2.5, 4.0), 2.0);
		float d = min(palm, thumb);
		if (u < 0.4) {
			bool top_fade = h.y < -6.0 && fm_bayer(cell) < (-6.0 - h.y) / 8.0;
			if (d < 2.0 && !top_fade) {
				rank = d > 0.0 ? 0 : (thumb < 0.0 && palm > -0.5 ? 4 : (h.x > 1.5 ? 2 : (h.x < -1.5 ? 5 : 3)));
				if (palm < 0.0 && h.y > 3.0 && abs(fract((h.y - 3.0) / 3.0) - 0.5) < 0.17 && h.x > -2.0) rank = 1;
				if (palm < 0.0 && h.y > 11.0) rank = 6;
			} else if (fall < 1.0 && abs(q.x) < 6.0 && q.y < bottom - 24.0 && q.y > bottom - 24.0 - 40.0 * fall) {
				float ln = floor(q.x / 3.0);
				if (fm_hash(ln, seed, 1.0) > 0.4 && abs(fract(q.x / 3.0) - 0.5) < 0.3) {
					rank = 5;
					alpha = 0.7;
				}
			}
		}
		float v = (u - 0.18) / 0.35;
		if (v > 0.0 && v < 1.0 && rank < 0) {
			vec2 e = vec2(q.x, (q.y - floor_y) * 3.2);
			float rr = 30.0 * ft_ease(v * 1.4);
			float le = length(e);
			if (le < rr * (1.0 - v)) rank = le < rr * 0.4 ? 6 : 5;
			else if (abs(le - rr) < 2.4 && fm_bayer(cell) > v) rank = 4;
			// riscos que saltam do impacto
			float a = atan(q.y - floor_y, q.x);
			if (q.y < floor_y && abs(fract(a * 7.0 / FT_TAU + seed) - 0.5) < 0.07 && length(q - vec2(0.0, floor_y)) < 34.0 * ft_ease(v * 2.0) && length(q - vec2(0.0, floor_y)) > 14.0 + 18.0 * v) rank = 5;
		}
	} else if (mode < 3.5) {
		// Chute Giratório: a perna gira em volta do corpo, o pé na ponta e o rastro atrás.
		float R = size_px.x * 0.5 - 12.0;
		float front = par + ft_ease(u / 0.7) * FT_TAU * 0.8;
		float behind = mod(front - ang + FT_TAU * 4.0, FT_TAU);
		rank = trail_band(l, 8.0, R, behind, 2.0, cell);
		if (u < 0.6) {
			// o pé na ponta do giro: peito do pé de lado, sola clara, canela curta saindo para dentro
			vec2 dir = vec2(cos(front), sin(front));
			vec2 tan_ = vec2(-dir.y, dir.x);
			vec2 fp = g - dir * (R - 6.0);
			vec2 fl = vec2(dot(fp, tan_), dot(fp, dir));
			float shin = ft_box(fl - vec2(-3.0, -7.0), vec2(3.6, 5.0), 2.0);
			float foot = ft_box(fl - vec2(1.0, 0.0), vec2(7.0, 4.0), 3.0);
			float df = min(shin, foot);
			if (df < 1.8) rank = df > 0.0 ? 0 : (foot < 0.0 && fl.x > 4.0 ? 6 : (fl.y > 1.5 ? 3 : (shin < 0.0 && foot > 0.0 ? 4 : 5)));
		}
		if (u > 0.55 && fm_bayer(cell) < (u - 0.55) * 2.4) rank = -1;
	} else if (mode < 4.5) {
		// Chute descendente: a perna desce em diagonal com o calcanhar na frente e crava no chão; o resto vira risco.
		float floor_y = size_px.y * 0.5 - 14.0;
		float fall = clamp(u / 0.2, 0.0, 1.0);
		float drop = 70.0 * (1.0 - fall * fall);
		vec2 heel = vec2(4.0, floor_y - 6.0 - drop);
		vec2 knee = heel + vec2(-16.0, -34.0);
		if (u < 0.38) {
			float t;
			float d = fm_seg(q, heel, knee, t);
			float th = mix(5.5, 3.5, t);
			bool fade_top = fm_bayer(cell) < (t - 0.45) * 1.8;
			if (d < th + 1.6 && !fade_top) rank = d > th ? 0 : (dot(q - heel, vec2(0.9, -0.42)) > 0.0 ? 3 : 4);
			float foot = ft_box(q - heel - vec2(3.0, 0.0), vec2(9.0, 4.0), 3.5);
			if (foot < 1.8) rank = foot > 0.0 ? 0 : (q.y > heel.y + 1.0 ? 2 : 5);
			if (foot < 0.0 && q.x > heel.x + 7.0) rank = 6;
			// riscos da descida atrás da perna
			vec2 rel = q - knee;
			float along = dot(rel, normalize(knee - heel));
			float across = abs(dot(rel, vec2(0.9, -0.42)));
			if (rank < 0 && fall < 1.0 && along > 0.0 && along < 40.0 * fall && across < 7.0 && abs(fract(across / 3.0) - 0.5) < 0.2 && fm_hash(floor(across / 3.0), seed, 2.0) > 0.3) {
				rank = 5;
				alpha = 0.7;
			}
		}
		float v = (u - 0.18) / 0.4;
		if (v > 0.0 && v < 1.0 && rank < 0) {
			vec2 e = vec2(q.x, (q.y - floor_y) * 3.0);
			float rr = 30.0 * ft_ease(v * 1.3);
			float le = length(e);
			if (le < rr * (1.0 - v) * 0.8) rank = le < rr * 0.3 ? 6 : 5;
			float a = atan(q.y - floor_y, q.x);
			float lr = length(q - vec2(0.0, floor_y));
			if (q.y < floor_y - 2.0 && abs(fract(a * 9.0 / FT_TAU + seed) - 0.5) < 0.08 && lr < 40.0 * ft_ease(v * 2.0) && lr > 10.0 + 24.0 * v) rank = 4;
		}
	} else if (mode < 5.5) {
		// Onda de Vácuo: o soco no ar solta uma onda de pressão transparente com crista clara e ondulações atrás.
		float R = size_px.x * 0.5 - 10.0;
		float v = u / 0.55;
		float rr = R * ft_ease(v);
		float th = 3.2 * (1.0 - clamp(v, 0.0, 1.0)) + 1.6;
		float jag = (fm_noise(vec2(ang * 4.0 + seed * 20.0, u * 3.0)) - 0.5) * 2.0;
		float d = l + jag - rr;
		if (v < 1.25 && abs(d) < th) {
			rank = d > 0.0 ? 15 : 14;
			alpha = 0.9;
		} else {
			for (int k = 1; k < 3; k++) {
				float rk = rr * (1.0 - 0.22 * float(k));
				if (abs(l + jag - rk) < 1.0 && fm_bayer(cell) < 0.55 - 0.15 * float(k)) {
					rank = 14;
					alpha = 0.6;
				}
			}
		}
		// rajada no centro: raios curtos do soco no ar
		if (u < 0.28 && rank < 0) {
			float ray = abs(fract(ang * 10.0 / FT_TAU + seed) - 0.5);
			if (ray < 0.09 && l > R * 0.12 + R * 0.4 * u && l < R * 0.2 + R * 1.2 * u) rank = 15;
		}
		// poeira em torrões levantada pela onda, embaixo
		if (rank < 0 && v > 0.2) {
			for (int k = 0; k < 6; k++) {
				float fk = float(k);
				float a = (fk + 0.3 * fm_hash(fk, seed, 1.0)) * FT_TAU / 6.0 + seed * 6.0;
				vec2 c = vec2(cos(a), sin(a)) * rr * 0.92;
				if (c.y < -R * 0.2) continue;
				int r = ft_dust(g, c, 6.0 + 4.0 * fm_hash(fk, seed, 2.0), seed + fk, clamp((u - 0.45) / 0.55, 0.0, 1.0), cell);
				if (r >= 0) rank = r;
			}
		}
		if (u > 0.6 && rank >= 14 && fm_bayer(cell) < (u - 0.6) * 2.5) rank = -1;
	} else if (mode < 6.5) {
		// Puxão do vácuo: linhas de vento em espiral correm para o centro; a borda se fecha; o centro escurece e comprime
		// até clarear no fim.
		float C = size_px.x * 0.5 - 10.0;
		for (int k = 0; k < 16; k++) {
			float fk = float(k);
			float run = fract(u * 2.4 + fm_hash(fk, seed, 1.0));
			float head = C * (1.0 - run) + 6.0;
			float twist = 0.9 * (1.0 - l / C);
			float a = fk * FT_TAU / 16.0 + seed * 6.0 + twist + 0.6 * fm_hash(fk, seed, 2.0);
			float da = abs(ang_d(ang, a)) * l;
			float back = l - head;
			if (da < 1.2 && back > 0.0 && back < 16.0 + 8.0 * fm_hash(fk, seed, 3.0)) {
				rank = back < 4.0 ? 15 : (back < 10.0 ? 14 : 13);
				alpha = 0.85;
			}
		}
		float edge = C * (1.0 - 0.25 * u);
		if (rank < 0 && abs(l - edge) < 1.1 && fract(ang / FT_TAU * 14.0 - u * 3.0) < 0.5) {
			rank = 13;
			alpha = 0.55;
		}
		float core = 5.0 + 9.0 * u;
		if (l < core) {
			float sp = fract(ang / FT_TAU * 3.0 + l * 0.12 - u * 6.0);
			rank = u > 0.85 ? (l < core * 0.6 ? 15 : 14) : (sp < 0.35 ? 12 : 11);
			alpha = u > 0.85 ? 1.0 : 0.75;
		} else if (l < core + 2.0) {
			rank = 13;
		}
	} else if (mode < 7.5) {
		// Estouro do vácuo: clarão no centro e um anel de choque grosso, branco na crista e vermelho por dentro, com pontas.
		float R = size_px.x * 0.5 - 16.0;
		float v = u / 0.32;
		float rr = R * ft_ease(v);
		float th = 6.0 * (1.0 - clamp(v * 0.6, 0.0, 1.0)) + 2.0;
		float jag = (fm_noise(vec2(ang * 5.0 + seed * 20.0, 2.0)) - 0.5) * 3.0;
		float d = l + jag - rr;
		if (abs(d) < th && v < 1.4) {
			rank = d > th - 2.0 ? 6 : (d > 0.0 ? 5 : (d > -th * 0.5 ? 3 : 2));
		}
		if (u < 0.14 && l < R * 0.55 * (u / 0.14)) rank = l < R * 0.3 * (u / 0.14) ? 6 : 5;
		// pontas que saltam do anel
		float sp = abs(fract(ang * 12.0 / FT_TAU + seed) - 0.5);
		if (rank < 0 && u < 0.45 && d > 0.0 && d < 12.0 * (1.0 - u * 2.0) && sp < 0.1 * (1.0 - d / 12.0)) rank = 5;
		if (rank >= 0 && u > 0.35 && fm_bayer(cell) < (u - 0.35) * 1.8) rank = -1;
	} else if (mode < 8.5) {
		// Soco Mach: um risco relâmpago do começo ao fim e o punho na ponta, com o cone de ar rompido à frente.
		bool last = par > 0.5;
		float L = size_px.x - 48.0;
		float W = size_px.y - 24.0;
		float xf = L * 0.5 + 16.0;
		float s = 9.0;
		float gone = -L * 0.5 + L * clamp((u - 0.1) / 0.6, 0.0, 1.0);
		if (q.x > gone && abs(q.y) < W * 0.4) {
			float st = ft_streak(q, xf - s - 4.0, L + 8.0, 6.0, seed * 9.0);
			if (st > 0.0 && abs(fract(q.y / 6.0) - 0.5) < 0.17) {
				rank = st > 0.75 ? 6 : (st > 0.45 ? 5 : (st > 0.2 ? 4 : 3));
				alpha = 0.55 + 0.4 * st;
			}
			// miolo branco do arranque, que afina para trás
			float core = 2.5 * clamp((q.x + L * 0.5) / L, 0.2, 1.0);
			if (abs(q.y) < core && q.x < xf - s) {
				rank = abs(q.y) < core * 0.5 ? 6 : 4;
				alpha = 1.0;
			}
		}
		if (u < 0.45) {
			int f = ft_fist(q - vec2(xf, 0.0), s, 2.5, cell);
			if (f >= 0) rank = f;
			float a = atan(q.y, q.x - xf + 6.0);
			float lr = length(q - vec2(xf - 6.0, 0.0));
			for (int k = 0; k < 2; k++) {
				float rk = 16.0 + 7.0 * float(k) + 10.0 * u;
				if (abs(a) < 0.95 && abs(lr - rk) < 1.0 && rank < 0) {
					rank = 15 - k;
					alpha = 0.85;
				}
			}
		}
		if (last) {
			float v = (u - 0.05) / 0.6;
			float lr = length(q - vec2(xf + 6.0, 0.0));
			float rr = 6.0 + 26.0 * ft_ease(v);
			if (v > 0.0 && v < 1.0 && abs(lr - rr) < 2.0 && fm_bayer(cell) > v * 0.8) rank = lr > rr ? 15 : 13;
		}
	} else if (mode < 9.5) {
		// Saraivada: punhos que saem em tempos diferentes no cone à frente, cada um com riscos e estalo na ponta.
		float L = size_px.x - 24.0;
		float W = size_px.y - 24.0;
		for (int k = 0; k < 5; k++) {
			float fk = float(k);
			float t0 = fm_hash(fk, seed, 3.0) * 0.4;
			float v = (u - t0) / 0.55;
			if (v < 0.0 || v > 1.0) continue;
			vec2 c = vec2(-L * 0.5 + L * (0.35 + 0.6 * fm_hash(fk, seed, 1.0)), (fm_hash(fk, seed, 2.0) - 0.5) * W * 0.8);
			c.x += -12.0 + 14.0 * ft_ease(v * 2.2);
			vec2 p = q - c;
			int f = v < 0.75 ? ft_fist(p, 9.0, 2.0, cell) : -1;
			if (f >= 0) {
				rank = f;
			} else if (v < 0.6) {
				float st = ft_streak(p, -8.0, 20.0, 3.0, seed * 5.0 + fk);
				if (st > 0.0 && abs(p.y) < 7.0 && rank < 0) {
					rank = st > 0.5 ? 5 : 4;
					alpha = 0.8;
				}
			}
			float vs = (v - 0.3) / 0.5;
			if (vs > 0.0 && vs < 1.0 && rank < 0) {
				int st = ft_star4(p - vec2(13.0, 0.0), 14.0 * sin(vs * 3.14159), fk, 3.5);
				if (st > 0) rank = st == 2 ? 6 : 4;
			}
		}
	} else if (mode < 10.5) {
		// Último Soco: um punho enorme atravessa o cone e estoura na frente, com arcos de choque e clarão.
		float L = size_px.x - 60.0;
		float W = (size_px.y - 60.0) / 1.3;
		float s = clamp(W * 0.3, 14.0, 22.0);
		float go = ft_ease(u / 0.22);
		float xf = -L * 0.5 + (L - s) * go;
		if (u < 0.6) {
			int f = ft_fist(q - vec2(xf, 0.0), s, 4.0, cell);
			if (f >= 0) rank = f;
			if (rank < 0 && u < 0.45 && abs(q.y) < s * 1.1) {
				float st = ft_streak(q, xf - s * 1.1, L, 6.0, seed * 3.0);
				if (st > 0.0 && abs(fract(q.y / 6.0) - 0.5) < 0.17) {
					rank = st > 0.6 ? 6 : (st > 0.3 ? 5 : 3);
					alpha = 0.55 + 0.4 * st;
				}
			}
		}
		float v = (u - 0.18) / 0.5;
		if (v > 0.0 && v < 1.0 && rank < 0) {
			vec2 tip = vec2(L * 0.5 - 4.0, 0.0);
			vec2 p = q - tip;
			float a = atan(p.y, p.x + 20.0);
			float lr = length(p + vec2(20.0, 0.0));
			for (int k = 0; k < 3; k++) {
				float vk = clamp(v * 1.3 - float(k) * 0.15, 0.0, 1.0);
				float rr = 20.0 + (W * 0.7 + 10.0) * ft_ease(vk);
				if (vk > 0.0 && abs(a) < 1.1 && abs(lr - rr) < 3.0 * (1.0 - vk) + 1.0 && fm_bayer(cell) > vk * 0.7) rank = k == 0 ? 6 : 5;
			}
			int st = ft_star4(p, 34.0 * sin(min(v * 2.0, 1.0) * 1.5708) * (1.0 - v), 0.0, 4.5);
			if (st > 0) rank = st == 2 ? 6 : 4;
		}
	} else if (mode < 11.5) {
		// Carga da Explosão Focal: um anel de ki se fecha sobre o corpo, faíscas douradas correm para dentro e o miolo cresce.
		float lq = length(q);
		float a = atan(q.y, q.x);
		float rr = 46.0 - 34.0 * ft_ease(u);
		if (abs(lq - rr) < 1.6 && fract(a / FT_TAU * 8.0 + u * 2.0) < 0.7) rank = lq > rr ? 34 : 32;
		for (int k = 0; k < 10; k++) {
			float fk = float(k);
			float run = fract(u * 1.8 + fm_hash(fk, seed, 1.0));
			float rm = rr + 4.0 + 16.0 * (1.0 - run);
			float am = fk * FT_TAU / 10.0 + seed * 5.0 + u * 2.5;
			vec2 c = vec2(cos(am), sin(am)) * rm;
			vec2 tail = vec2(cos(am), sin(am)) * (rm + 6.0);
			float t;
			if (fm_seg(q, c, tail, t) < 1.1) rank = t < 0.4 ? 34 : 32;
		}
		float core = 4.0 + 9.0 * u;
		if (lq < core) rank = lq < core * 0.55 ? 34 : 33;
		else if (lq < core + 2.0 && fm_bayer(cell) < 0.6) rank = 31;
		if (u > 0.88 && lq < 30.0 * (u - 0.88) / 0.12 && fm_bayer(cell) < 0.5) rank = 34;
	} else if (mode < 12.5) {
		// Explosão Focal: clarão, casca de ki dourada que se abre com borda vermelha e raios; some pontilhando.
		float R = size_px.x * 0.5 - 16.0;
		float v = u / 0.36;
		float rr = R * ft_ease(v);
		float jag = (fm_noise(vec2(ang * 6.0 + seed * 9.0, u * 4.0)) - 0.5) * 4.0;
		float d = l + jag - rr;
		if (d < 0.0 && d > -7.0) rank = d > -2.0 ? 34 : (d > -4.5 ? 33 : 32);
		else if (d >= 0.0 && d < 3.0) rank = 3;
		else if (d >= 3.0 && d < 4.5) rank = 0;
		else if (d < -7.0 && d > -12.0 && u < 0.3 && fm_bayer(cell) < 0.4) rank = 32;
		if (u < 0.16 && l < R * 0.6 * (u / 0.16) + 4.0) rank = l < R * 0.3 ? 6 : 34;
		float ray = abs(fract(ang * 10.0 / FT_TAU + seed) - 0.5);
		if (u < 0.3 && ray < 0.03 * (1.0 + 2.0 * (1.0 - l / max(rr, 1.0))) && l > rr * 0.5 && l < rr * 1.05 + 6.0) rank = 34;
		if (rank >= 0 && u > 0.4 && fm_bayer(cell) < (u - 0.4) * 1.7) rank = -1;
	} else if (mode < 14.5) {
		// Pulso que alimenta o potenciador: três setas douradas sobem em volta do corpo e um anel abre no pé.
		float floor_y = size_px.y * 0.5 - 10.0;
		for (int k = 0; k < 3; k++) {
			float fk = float(k);
			float v = (u - fk * 0.12) / 0.7;
			if (v < 0.0 || v > 1.0) continue;
			vec2 c = vec2((fk - 1.0) * 16.0, floor_y - 14.0 - 40.0 * ft_ease(v) - (k == 1 ? 8.0 : 0.0));
			vec2 p = q - c;
			float chev = abs(p.y - abs(p.x) * 0.9 + 3.0);
			if (abs(p.x) < 7.0 && chev < 3.0) {
				rank = chev > 1.6 ? 30 : (p.y < -1.0 ? 34 : 33);
				if (fm_bayer(cell) < v * v) rank = -1;
			}
		}
		vec2 e = vec2(q.x, (q.y - floor_y) * 2.6);
		float rr = 10.0 + 18.0 * ft_ease(u / 0.5);
		if (rank < 0 && abs(length(e) - rr) < 2.2 && fm_bayer(cell) > u) rank = 32;
	} else if (mode < 15.5) {
		// X do Corte Cruzado: dois cortes riscam o ar e se cruzam no meio.
		float v = clamp(u / 0.16, 0.0, 1.0);
		for (int k = 0; k < 2; k++) {
			float sg = k == 0 ? 1.0 : -1.0;
			vec2 a0 = vec2(-20.0, -20.0 * sg);
			vec2 a1 = vec2(20.0, 20.0 * sg);
			float t;
			float d = fm_seg(q, a0, mix(a0, a1, v), t);
			float th = 3.2 * (1.0 - abs(t - 0.5) * 1.4);
			if (d < th) rank = d < th * 0.4 ? 6 : (d < th * 0.75 ? 5 : 3);
		}
		if (rank >= 0 && u > 0.35 && fm_bayer(cell) < (u - 0.35) * 2.0) rank = -1;
	} else if (mode < 16.5) {
		// Esfera sugada pela bola: cometa azul curto.
		float k = (q.x + size_px.x * 0.5) / size_px.x;
		float hw = 5.0 * k;
		if (abs(q.y) < hw) rank = k > 0.75 ? 15 : (k > 0.45 ? 13 : 12);
		if (rank >= 0 && fm_bayer(cell) > k + 0.2) rank = -1;
	} else if (mode < 20.5) {
		// Estrelas de impacto.
		float v = par;
		float lq = length(q);
		if (v < 0.5) {
			int st = ft_star4(q, 15.0 * sin(min(u * 2.5, 1.0) * 1.5708) * (1.0 - u), seed * 3.0, 3.5);
			if (st > 0) rank = st == 2 ? 6 : 4;
			else if (abs(lq - (4.0 + 12.0 * u)) < 1.0 && fm_bayer(cell) > u) rank = 3;
		} else if (v < 1.5) {
			// crítico da aura: estrela de 8 pontas azul e anel
			float S = 18.0 * sin(min(u * 3.0, 1.0) * 1.5708) * (1.0 - u * 0.8);
			int a = ft_star4(q, S, 0.0, 4.0);
			int b = ft_star4(q, S * 0.65, 0.785, 4.0);
			if (a == 2 || b == 2) rank = 15;
			else if (a == 1 || b == 1) rank = 13;
			float rr = 6.0 + 14.0 * ft_ease(u * 1.4);
			if (rank < 0 && abs(lq - rr) < 1.6 && fm_bayer(cell) > u * 0.8) rank = 14;
		} else if (v < 2.5) {
			// quebra do Vulnerável: a telha racha em quatro e os pedaços voam
			float burst = ft_ease(clamp((u - 0.12) / 0.6, 0.0, 1.0));
			for (int k = 0; k < 4; k++) {
				float fk = float(k);
				vec2 dir = vec2(fk < 1.5 ? -1.0 : 1.0, mod(fk, 2.0) < 0.5 ? -1.0 : 1.0);
				vec2 c = dir * (3.0 + 11.0 * burst) + vec2(0.0, 18.0 * burst * burst * 0.5);
				vec2 p = q - c;
				float rot = dir.x * burst * 1.2;
				vec2 pr = vec2(cos(rot) * p.x + sin(rot) * p.y, -sin(rot) * p.x + cos(rot) * p.y);
				float d = ft_box(pr, vec2(4.5, 3.5), 0.5);
				if (d < 1.6) rank = d > 0.0 ? 0 : (pr.y < -1.0 ? 4 : 3);
			}
			if (u < 0.3) {
				int st = ft_star4(q, 16.0 * (1.0 - u / 0.3), 0.3, 5.0);
				if (st == 2) rank = 6;
			}
			if (rank >= 0 && u > 0.6 && fm_bayer(cell) < (u - 0.6) * 2.5) rank = -1;
		} else if (v < 3.5) {
			// crítico em atordoado: estrela dourada larga
			float S = 20.0 * sin(min(u * 3.0, 1.0) * 1.5708) * (1.0 - u * 0.7);
			int a = ft_star4(q, S, 0.0, 4.0);
			int b = ft_star4(q, S * 0.6, 0.785, 4.0);
			if (a == 2 || b == 2) rank = 34;
			else if (a == 1 || b == 1) rank = 33;
			if (rank < 0 && abs(lq - (6.0 + 14.0 * u)) < 1.4 && fm_bayer(cell) > u) rank = 32;
		} else if (v < 4.5) {
			// estouro pequeno da esfera de aura
			float rr = 3.0 + 10.0 * ft_ease(u * 1.5);
			if (abs(lq - rr) < 2.0 * (1.0 - u) + 0.6) rank = 14;
			else if (lq < 6.0 * (1.0 - u * 2.0)) rank = 15;
			float sp = abs(fract(atan(q.y, q.x) * 6.0 / FT_TAU + seed) - 0.5);
			if (rank < 0 && sp < 0.08 && lq > rr && lq < rr + 6.0 * (1.0 - u)) rank = 13;
			if (rank >= 0 && fm_bayer(cell) < u * 1.3) rank = -1;
		} else {
			// lasca de pedra que estala: três cacos e poeira
			for (int k = 0; k < 3; k++) {
				float fk = float(k);
				float a = fk * 2.1 + seed * 6.0;
				vec2 c = vec2(cos(a), sin(a) - 0.6) * 12.0 * ft_ease(u * 1.5) + vec2(0.0, 20.0 * u * u);
				if (ft_box(q - c, vec2(2.0, 1.6), 0.4) < 0.0) rank = 123 - k;
			}
			int r = ft_dust(q, vec2(0.0, 2.0), 7.0 + 4.0 * u, seed, u, cell);
			if (rank < 0 && r >= 0) rank = r;
		}
	} else if (mode < 30.5) {
		// Onda de choque no chão: anel que corre até o raio e levanta poeira em torrões.
		float variant = floor(par / 10.0 + 0.001);
		float s = clamp(par - variant * 10.0, 0.0, 1.0);
		float R = size_px.x * 0.5 - 12.0;
		float v = u / 0.34;
		float rr = R * ft_ease(v);
		float jag = (fm_noise(vec2(ang * 6.0 + seed * 20.0, 1.0)) - 0.5) * 2.5;
		float d = l + jag - rr;
		float th = (1.6 + 2.4 * s) * (1.0 - 0.55 * clamp(v - 1.0, 0.0, 1.0)) + 0.6;
		bool red = variant > 0.5;
		if (u < 0.5 && abs(d) < th && fm_bayer(cell) > (v - 0.9) * 1.4) {
			rank = d > th - 1.6 ? (red ? 5 : 24) : (red ? (g.y < 0.0 ? 4 : 3) : (g.y < 0.0 ? 23 : 22));
			alpha = 0.95;
		}
		int n = 7 + int(s * 5.0);
		for (int k = 0; k < 12; k++) {
			if (k >= n) break;
			float fk = float(k);
			float a = (fk + 0.4 * fm_hash(fk, seed, 1.0)) * FT_TAU / float(n);
			vec2 c = vec2(cos(a), sin(a)) * min(rr, R) * (0.9 + 0.12 * fm_hash(fk, seed, 2.0));
			c.y -= 3.0 * ft_ease(u * 2.0);
			float cr = (6.0 + 7.0 * s) * (0.7 + 0.5 * fm_hash(fk, seed, 3.0)) * (0.6 + 0.6 * ft_ease(u * 1.5));
			int r = ft_dust(g, c, cr, seed + fk * 1.7, clamp((u - 0.3) / 0.7, 0.0, 1.0), cell);
			if (r >= 0) rank = r;
		}
	} else if (mode < 31.5) {
		// Cratera rachada: o chão afunda no centro e racha para fora; a do Megasoco brilha vermelha por dentro.
		float R = size_px.x * 0.5 - 8.0;
		float variant = par;
		bool hot = variant > 1.5;
		float along;
		float c = ea_cracks(g, R * 0.95, ft_ease(u / 0.1), seed, variant > 0.5 ? 8 : 6, 1.8, along);
		bool glow = hot && u < 0.35 && along < 0.75 - u;
		if (c < 0.0) rank = glow ? (along < 0.3 ? 4 : 3) : 40;
		else if (c < 1.5) rank = glow ? 2 : 41;
		float crater = R * (variant > 0.5 ? 0.3 : 0.22);
		if (l < crater) rank = l < crater * 0.6 ? 20 : (g.y < 0.0 ? 21 : 20);
		else if (l < crater + 2.0) rank = g.y < 0.0 ? 24 : 22;
		// cascalho solto em volta
		for (int k = 0; k < 6; k++) {
			float fk = float(k);
			float a = fk * 1.05 + seed * 9.0;
			vec2 pc = vec2(cos(a), sin(a)) * R * (0.35 + 0.5 * fm_hash(fk, seed, 7.0));
			if (ft_box(g - pc, vec2(1.8, 1.4), 0.3) < 0.0) rank = g.y - pc.y < 0.0 ? 124 : 122;
		}
		alpha = 1.0 - smoothstep(0.7, 1.0, u);
	} else if (mode < 32.5) {
		// Fenda da Onda Quebradora: a rachadura corre na frente da onda, em zigue-zague, com o fundo em brasa vermelha.
		float L = size_px.x - 16.0;
		float x = q.x + L * 0.5;
		float grow = clamp(u / max(par, 0.05), 0.0, 1.0);
		float xf = L * grow;
		if (x >= 0.0 && x <= xf) {
			float yc = (fm_noise(vec2(x * 0.11 + seed * 10.0, seed)) - 0.5) * 9.0;
			float near_front = clamp((xf - x) / 30.0, 0.0, 1.0);
			float th = mix(0.8, 2.8, near_front) * (1.0 - 0.3 * clamp(x / L, 0.0, 1.0)) + 0.6;
			float d = abs(q.y - yc);
			if (d < th) rank = (u < 0.75 && d < th * 0.5 && near_front < 0.6) ? 3 : 40;
			else if (d < th + 1.6) rank = 41;
			// galhos curtos da rachadura
			float bx = floor(x / 16.0);
			float bh = fm_hash(bx, seed, 2.0);
			float t;
			vec2 b0 = vec2(bx * 16.0 + 8.0 - L * 0.5, (fm_noise(vec2((bx * 16.0 + 8.0) * 0.11 + seed * 10.0, seed)) - 0.5) * 9.0);
			vec2 b1 = b0 + vec2(7.0, (bh > 0.5 ? 1.0 : -1.0) * (6.0 + 5.0 * bh));
			if (rank < 0 && bh > 0.3 && fm_seg(q, b0, b1, t) < 1.2 * (1.0 - t) + 0.4 && b0.x + L * 0.5 < xf) rank = 40;
		}
		alpha = 1.0 - smoothstep(0.7, 1.0, u);
	} else if (mode < 33.5) {
		// Aviso do segundo impacto do Megasoco: a cratera pulsa em vermelho e o anel do raio pisca para dentro.
		float R = size_px.x * 0.5 - 8.0;
		float along;
		float c = ea_cracks(g, R * 0.8, 1.0, seed, 6, 1.8, along);
		float pulse = 0.5 + 0.5 * sin(u * 30.0);
		if (c < 0.0) rank = pulse > 0.5 ? 4 : 3;
		else if (c < 1.4) rank = 1;
		if (abs(l - R * (1.0 - 0.08 * u)) < 1.6 && fract(ang / FT_TAU * 16.0 + u * 2.0) < 0.6) rank = pulse > 0.5 ? 5 : 3;
		if (l < R * 0.25 * (0.4 + u)) rank = 4;
		alpha = 0.6 + 0.4 * u;
	} else if (mode < 40.5) {
		// Vulnerável: insígnia com o escudo rachado à esquerda e a grade de 2 × 4 casas à direita, uma acesa por acúmulo.
		int n = int(par + 0.5);
		vec2 p = q - vec2(-9.0, 0.0);
		float sd = p.y < 0.0 ? max(abs(p.x) - 6.0, -7.0 - p.y) : length(p * vec2(1.0, 1.1)) - 6.0;
		if (sd < 2.0) {
			rank = sd > 0.0 ? 0 : (p.x < -0.5 ? 4 : 3);
			if (n >= 6 && sd <= 0.0 && p.x >= -0.5) rank = 2;
			// racha com 4+; com 8 o escudo parte ao meio
			if (n >= 4 && sd <= 0.0 && abs(p.x - 1.0 + abs(p.y + 1.0) * 0.5) < 1.0) rank = 0;
			if (n >= 8 && abs(p.x) < 1.0) rank = -1;
		}
		vec2 c = floor(q / FT_PX);
		if (c.x >= 0.0 && c.x <= 8.0 && c.y >= -3.0 && c.y <= 1.0) {
			rank = 0;
			bool slot_x = mod(c.x, 2.0) > 0.5;
			bool slot_y = c.y > -2.5 && c.y < -1.5 || c.y > -0.5 && c.y < 0.5;
			if (slot_x && slot_y) {
				int idx = int((c.x - 1.0) / 2.0 + 0.1) + (c.y > -1.0 ? 4 : 0);
				rank = idx < n ? (n >= 8 ? 6 : 5) : 1;
			}
		}
		alpha = 1.0;
	} else if (mode < 41.5) {
		// Agrupados: anel tracejado no pé que se fecha com quatro setas para dentro.
		float rr = 19.0 - 7.0 * ft_ease(u);
		if (abs(l - rr) < 2.0) rank = g.y < 0.0 ? 5 : 4;
		else if (abs(l - rr - 3.0) < 1.2) rank = 0;
		for (int k = 0; k < 4; k++) {
			float a = float(k) * 1.5708 + 0.785;
			vec2 dir = vec2(cos(a), sin(a));
			vec2 p = g - dir * (rr + 4.0);
			float along = dot(p, dir);
			float side = abs(dot(p, vec2(-dir.y, dir.x)));
			if (along > -3.0 && along < 2.0 && side < (along + 3.0) * 0.8) rank = 6;
		}
		alpha = 0.9 * (1.0 - smoothstep(0.85, 1.0, u));
	} else {
		// Defesa baixa: aura vermelha que sobe pelas bordas do corpo e um escudo rachado com seta para baixo sobre a cabeça.
		float t = u;
		float left = par;
		vec2 e = vec2(q.x / 19.0, (q.y - 2.0) / 25.0);
		float le = length(e);
		float lane = floor(q.x / 2.0);
		float rise = fract(q.y * 0.045 + t * 1.6 + fm_hash(lane, 1.0, 2.0));
		if (le > 0.82 && le < 1.12 && rise < 0.45 && fm_hash(lane, floor(t * 3.0), 3.0) > 0.25) {
			rank = le > 1.0 ? 2 : (rise < 0.15 ? 4 : 3);
			alpha = 0.75;
		}
		vec2 p = q - vec2(0.0, -31.0);
		float hy = p.y + 6.0;
		float hw = hy < 4.0 ? 6.0 : 6.0 * (1.0 - (hy - 4.0) / 8.0);
		float sd = max(abs(p.x) - hw, max(-6.0 - p.y, p.y - 6.0));
		if (sd < 2.0 && hy > -2.0) {
			rank = sd > 0.0 ? 0 : (abs(p.x - 0.5 + abs(p.y) * 0.4) < 1.0 ? 0 : 3);
			alpha = 1.0;
		}
		// seta para baixo ao lado do escudo, que pulsa
		vec2 ar = q - vec2(12.0, -30.0 + 2.0 * sin(t * 6.0));
		if (abs(ar.x) < 1.2 && ar.y > -6.0 && ar.y < 2.0) rank = 5;
		if (ar.y >= 1.0 && ar.y < 6.0 && abs(ar.x) < 6.0 - ar.y) rank = ar.y < 2.0 && abs(ar.x) > 2.0 ? 0 : 5;
		alpha *= clamp(left / 0.4, 0.0, 1.0);
	}
	if (rank < 0 || alpha <= 0.01) discard;
	COLOR = vec4(rank >= 100 ? ea_col(rank - 100) : ft_col(rank), alpha);
	COLOR.a *= attack_alpha;
}
