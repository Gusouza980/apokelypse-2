shader_type canvas_item;
render_mode blend_mix, unshaded;
global uniform float attack_alpha; // opacidade dos golpes (Configurações)

// Golpes de Pedra (plano 2026-12-06-golpes-pedra, T5). Desenho do Godot, não o do web: golpes pesados que racham — rocha
// facetada cinza-areia, lascas pontudas, poeira de pedra em torrões, estilhaços que caem com gravidade e quicam; cristal
// rubi na Gema do Poder e branco-lilás nos diamantes. Sem fogo e sem brasa. Células de 2 px nos eixos do mundo, como os
// outros efeitos de golpe. (O nome fx_rock.gdshader já é da rocha de lava do Fogo, por isso este se chama fx_rock_type.)
// Paleta e peças em rock_common.gdshaderinc. INSTANCE_CUSTOM: x = progresso 0..1 (idade / vida), y = seed, z = parâmetro,
// w = modo. Quads girados têm +x para a frente.
// FireFx, ar:
//   0 estouro de pedra (z = força 0..1 + 10 × variante: 0 rocha, 1 rubi, 2 diamante); quad = 2 × (raio + 16)
//   1 pilar da Cabeçada que sobe do chão e racha no fim; quad 40 × 76, chão 10 px acima da base
//   2 pilar que estoura para fora (z = ângulo de saída); quad = 2 × (raio + 16)
//   3 lajes da Tumba de Rochas em volta do alvo; quad = 2 × (raio + 14) × (2 × (raio + 14) × 0,8 + 40), chão do centro 20 px
//     abaixo do meio do quad
//   4 lâminas do Gume de Pedra (z: 0 comum, 1 último gume que atordoa, 2 linha lateral); quad 56 × 84, chão 10 px acima da base
//   5 Detonação Rochosa (z: 0 o matacão cai e estoura, 1 o segundo estouro, só lascas do chão); quad = 2 × (raio + 20)
//   6 anel de cristal da Gema do Poder evoluída; quad = 2 × (raio + 12)
//   7 estouro do Rolamento evoluído (Avalanche); quad = 2 × (raio + 16)
//   8 pedra furtiva que se parte em duas (Campo Rochoso); quad 48
//   9 pedra furtiva engolida pelo matacão (viaja até ele; girado no rumo); quad 24
//   10 estouro das 4 pedrinhas cravadas (Rajada Dupla); quad = 2 × (raio + 12)
//   11 pedrinhas arrancadas pela Detonação (z = quantas, 1..4); quad 56
//   12 meteoro que detona a pedra furtiva; quad 64
//   13 a gema toca a rocha em órbita; quad 34
//   14 pedra furtiva que estoura (z: 1 pisada, 0 acabou); quad = 2 × (raio + 10)
//   15 entulho da Armadilha de Pedras (fica a vida inteira); quad = 2 × (raio + 6) × (2 × (raio + 6) × 0,8 + 24), chão do
//      centro 12 px abaixo do meio
// FireFx, chão:
//   30 cratera rachada (z: 0 impacto, 1 rachadura do entulho, 2 Detonação); quad = 2 × (raio + 8), achatado
//   31 fenda do Gume de Pedra (girado; z = fração da vida em que ela cresce); quad = (comprimento + 16) × 20
//   32 anel de poeira no chão; quad = 2 × (raio + 12), achatado
// FireFx, estalos (camada própria: podem ser dezenas):
//   40 estouro das Astilhas (z = nível da cadeia 0/1 + 10 com Tempestade de Areia); quad 134, centro no corpo
//   41 lasca no acerto (z: 0 rocha, 1 rubi, 2 diamante, 3 pedrinha); quad 30
// FireFx, estados (camada própria: pode haver centenas):
//   50 Fragmentado e pedras cravadas (z = acúmulos 0..6 + 10 × cravadas 0..4); quad 40 × 52, centro 30 px acima dos pés
// AreaSystem, camadas vivas (x = idade ou relógio, y = seed):
//   60 pedra furtiva flutuando (z = s que faltam + 100 se é filha); quad 32 × 44, chão 8 px acima da base
//   61 rocha do Poder Ancestral (z = 1 diamante); quad = 4 × tamanho
//   62 rocha do Deslize caindo (x = progresso; z = raio do acerto); quad (2 × raio da rocha + 12) × 150, chão 10 px acima da base
//   63 sombra e alvo da rocha que cai (x = progresso); quad = 2 × (raio + 6), achatado
//   64 carga da Detonação: as pedras se juntam num matacão sobre a cabeça (x = progresso); quad 96 × 112

#include "res://shaders/forms_common.gdshaderinc"
#include "res://shaders/earth_common.gdshaderinc"
#include "res://shaders/rock_common.gdshaderinc"

const float FALL_H = 120.0;

varying vec4 fx;
varying vec2 size_px;
varying vec2 axis;

void vertex() {
	fx = INSTANCE_CUSTOM;
	size_px = vec2(length(MODEL_MATRIX[0].xy), length(MODEL_MATRIX[1].xy)) * 64.0;
	axis = normalize(MODEL_MATRIX[0].xy);
}

// Lâmina de pedra em pé (ponta para cima; `p` com y para cima a partir da base; altura H, meia largura W, `tilt` px de
// desvio da ponta). Faces lascadas: a da esquerda clara, a da direita escura, aresta branca no meio perto da ponta.
int blade(vec2 p, float H, float W, float tilt) {
	if (p.y < -1.0 || p.y > H + 1.0 || H < 2.0) return -1;
	float k = clamp(p.y / H, 0.0, 1.0);
	float cx = tilt * k;
	float hw = W * pow(1.0 - k, 0.8) + 0.5;
	float x = p.x - cx;
	if (abs(x) > hw + 1.4) return -1;
	if (abs(x) > hw) return 0;
	float rel = x / max(hw, 0.5);
	if (abs(rel + 0.05) < 0.16 && k > 0.35) return k > 0.7 ? 50 : 5;
	if (k > 0.86) return 5;
	if (abs(fract(p.y / 9.0 + 0.3) - 0.5) < 0.06 && rel > 0.0) return 2;
	return rel < -0.4 ? 4 : (rel < 0.15 ? 3 : 2);
}

// Laje da tumba: bloco em pé com o topo cortado em diagonal (p: y para cima a partir da base).
int slab(vec2 p, float H, float W, float cut) {
	if (p.y < -1.0 || abs(p.x) > W + 1.4) return -1;
	float top = H + cut * p.x / max(W, 1.0);
	if (p.y > top + 1.4) return -1;
	if (abs(p.x) > W || p.y > top) return 0;
	if (p.y > top - 2.0) return 5;
	if (abs(fract(p.y / 7.0) - 0.5) < 0.08) return 1;
	return p.x < -W * 0.3 ? 4 : (p.x < W * 0.35 ? 3 : 2);
}

// Estrela de 4 pontas (estalo de impacto). 0 fora, 1 borda, 2 miolo.
int star4(vec2 p, float S, float rot) {
	vec2 q = rk_rot(p, rot);
	float a = min(abs(q.x) + abs(q.y) * 3.5, abs(q.y) + abs(q.x) * 3.5);
	if (a > S) return 0;
	return a > S * 0.5 ? 1 : 2;
}

void fragment() {
	float u = fx.x;
	float seed = fx.y;
	float par = fx.z;
	float mode = fx.w;
	vec2 q0 = (UV - 0.5) * size_px;
	vec2 w = vec2(q0.x * axis.x - q0.y * axis.y, q0.x * axis.y + q0.y * axis.x);
	vec2 cell = floor(w / RK_PX);
	w = (cell + 0.5) * RK_PX;
	vec2 q = vec2(w.x * axis.x + w.y * axis.y, -w.x * axis.y + w.y * axis.x);
	float flat_k = size_px.x / max(size_px.y, 1.0);
	vec2 g = vec2(q.x, q.y * flat_k);
	float l = length(g);
	float ang = atan(g.y, g.x);
	int rank = -1;
	float alpha = 1.0;

	if (mode < 0.5) {
		// Estouro de pedra: estalo claro no centro, poeira em torrões que sobe e lascas que voam em arco e quicam.
		float variant = floor(par / 10.0 + 0.001);
		float s = clamp(par - variant * 10.0, 0.0, 1.0);
		float R = size_px.x * 0.5 - 16.0;
		int base = variant > 1.5 ? 30 : (variant > 0.5 ? 20 : 0);
		if (u > 0.04) {
			int d = rk_dust(q + vec2(0.0, u * 10.0), vec2(0.0, 3.0), R * (0.3 + 0.5 * rk_ease(u / 0.5)), seed, u, cell);
			if (d >= 0) {
				rank = d;
				alpha = 0.8;
			}
		}
		int deb = rk_debris(q - vec2(0.0, 4.0), u, 7 + int(s * 5.0), R * 0.95, R * 0.55, 2.2 + 1.6 * s, seed, base);
		if (deb >= 0) {
			rank = deb;
			alpha = 1.0;
		}
		if (u < 0.18) {
			int st = star4(q, R * (0.35 + 0.25 * s) * sin(min(u / 0.18, 1.0) * 3.14159), seed * 3.0);
			if (st > 0) {
				rank = st == 2 ? 50 : (base == 0 ? 14 : base + 4);
				alpha = 1.0;
			}
		}
		alpha *= 1.0 - smoothstep(0.8, 1.0, u);
	} else if (mode < 1.5) {
		// Pilar da Cabeçada: a coluna rompe o chão de uma vez, fica de pé com poeira no pé e racha e treme antes de estourar.
		float floor_y = size_px.y * 0.5 - 10.0;
		float rise = rk_ease(u / 0.09);
		float H = 46.0 * rise;
		float shake = u > 0.8 ? sin(u * 160.0 + seed * 9.0) * 1.2 : 0.0;
		vec2 p = vec2(q.x - shake, floor_y - q.y);
		float jag = 3.0 * fm_noise(vec2(p.x * 0.4 + seed * 7.0, seed));
		float hw = mix(10.0, 7.0, clamp(p.y / 46.0, 0.0, 1.0));
		float top = H - jag;
		if (p.y > -1.0 && p.y < top + 1.4 && abs(p.x) < hw + 1.4) {
			if (abs(p.x) > hw || p.y > top) rank = 0;
			else if (p.y > top - 2.5) rank = 5;
			else if (abs(fract((p.y + seed * 9.0) / 10.0) - 0.5) < 0.07) rank = 1;
			else rank = p.x < -hw * 0.35 ? 4 : (p.x < hw * 0.3 ? 3 : 2);
			// rachaduras que sobem no fim
			float crack_up = clamp((u - 0.7) / 0.25, 0.0, 1.0) * top;
			float cx = sin(p.y * 0.45 + seed * 5.0) * 2.5;
			if (rank > 0 && p.y < crack_up && abs(p.x - cx) < 1.0) rank = 40;
			float cx2 = -4.0 + sin(p.y * 0.6 + seed * 3.0) * 1.5;
			if (rank > 0 && u > 0.85 && p.y < crack_up * 0.7 && abs(p.x - cx2) < 0.8) rank = 41;
		}
		// sombra e chão rachado no pé
		if (rank < 0 && abs(p.y) < 3.0 && abs(p.x) < 14.0) {
			rank = 41;
			alpha = 0.5;
		}
		if (u < 0.35) {
			for (int k = 0; k < 2; k++) {
				float sg = k == 0 ? -1.0 : 1.0;
				int d = rk_dust(vec2(q.x, q.y), vec2(sg * (12.0 + 10.0 * u), floor_y - 4.0 - 10.0 * u), 9.0, seed + float(k), u / 0.35, cell);
				if (d >= 0 && rank < 0) {
					rank = d;
					alpha = 0.85;
				}
			}
		}
		alpha *= 1.0 - smoothstep(0.96, 1.0, u);
	} else if (mode < 2.5) {
		// Pilar que estoura para fora: blocos grandes saem no rumo `par`, com poeira atrás e lascas menores.
		float R = size_px.x * 0.5 - 16.0;
		vec2 dir = vec2(cos(par), sin(par) * 0.7);
		for (int i = 0; i < 9; i++) {
			float fi = float(i);
			float a = par + (fm_hash(fi, seed, 1.0) - 0.5) * 1.6;
			float sp = 0.45 + 0.55 * fm_hash(fi, seed, 2.0);
			float t = rk_ease(u * 1.3);
			vec2 h = vec2(cos(a), sin(a) * 0.6) * R * sp * t;
			float tt = min(u * 1.3, 1.0);
			float hop = R * (0.25 + 0.3 * fm_hash(fi, seed, 3.0)) * 4.0 * tt * (1.0 - tt);
			vec2 c = h - vec2(0.0, hop + 12.0 * (1.0 - tt));
			int r = rk_rock(q - c, (i < 3 ? 7.5 : 4.5) * (1.0 - 0.3 * u), seed + fi, u * 7.0 * (fm_hash(fi, seed, 5.0) - 0.5), 0);
			if (r >= 0) rank = r;
		}
		if (rank < 0) {
			int d = rk_dust(q, dir * R * 0.4 * rk_ease(u / 0.6), R * 0.45, seed, u, cell);
			if (d >= 0) {
				rank = d;
				alpha = 0.8;
			}
		}
		alpha *= 1.0 - smoothstep(0.82, 1.0, u);
	} else if (mode < 3.5) {
		// Tumba de Rochas: seis lajes rompem o chão em volta do alvo, uma depois da outra, inclinadas para dentro; no fim afundam
		// e se desfazem em pó. A laje mais à frente (pé mais baixo na tela) cobre as de trás.
		float r0 = size_px.x * 0.5 - 14.0;
		vec2 gc = q - vec2(0.0, 20.0);
		float best_y = -1e4;
		for (int k = 0; k < 6; k++) {
			float fk = float(k);
			float a = fk / 6.0 * RK_TAU + seed * 6.0;
			vec2 b = vec2(cos(a), sin(a) * 0.8) * r0 * 0.92;
			float rise = rk_ease((u - fk * 0.025) / 0.08);
			float sink = clamp((u - 0.82) / 0.18, 0.0, 1.0);
			float H = (16.0 + 8.0 * fm_hash(fk, seed, 2.0)) * rise * (1.0 - sink * 0.8);
			float W = 5.0 + 2.0 * fm_hash(fk, seed, 3.0);
			vec2 p = vec2(gc.x - b.x, b.y - gc.y);
			p.x += p.y * cos(a) * 0.18;
			int r = H > 1.0 ? slab(p, H, W, (fm_hash(fk, seed, 4.0) - 0.5) * 8.0) : -1;
			if (r >= 0 && sink > 0.0 && fm_bayer(cell) < sink * 0.9) r = -1;
			if (r >= 0 && b.y > best_y) {
				rank = r;
				best_y = b.y;
			}
			// poeira que sai do chão quando a laje rompe
			if (rank < 0 && u < 0.3) {
				int d = rk_dust(gc, b - vec2(0.0, 3.0 + 8.0 * u), 7.0, seed + fk, u / 0.3, cell);
				if (d >= 0) {
					rank = d;
					alpha = 0.75;
				}
			}
		}
		alpha *= 1.0 - smoothstep(0.95, 1.0, u);
	} else if (mode < 4.5) {
		// Gume de Pedra: três lâminas pontudas brotam do chão num estalo, ficam e esfarelam de cima para baixo.
		float floor_y = size_px.y * 0.5 - 10.0;
		float big = par > 0.5 && par < 1.5 ? 1.2 : (par > 1.5 ? 0.72 : 1.0);
		float rise = rk_ease(u / 0.07);
		float crumble = clamp((u - 0.45) / 0.45, 0.0, 1.0);
		float best_y = -1e3;
		for (int k = 0; k < 3; k++) {
			float fk = float(k);
			// só a lâmina do meio e uma lateral (o lado muda a cada gume): a linha não vira um muro que esconde a horda
			if (k != 1 && (k == 0) == (fm_hash(seed, 1.0, 9.0) > 0.5)) continue;
			float x0 = (fk - 1.0) * 8.0 + (fm_hash(fk, seed, 1.0) - 0.5) * 3.0;
			float y0 = (fk == 1.0 ? 2.0 : -1.0) + fm_hash(fk, seed, 6.0) * 2.0;
			float H = (k == 1 ? 32.0 : 18.0 + 5.0 * fm_hash(fk, seed, 2.0)) * big * rk_ease((u - fk * 0.02) / 0.07);
			float W = (k == 1 ? 5.0 : 3.5) * big;
			vec2 p = vec2(q.x - x0, floor_y + y0 - q.y);
			float top = H * (1.0 - crumble);
			if (p.y > top) continue;
			int r = blade(p, H, W, (fk - 1.0) * 5.0 * big);
			if (r >= 0 && crumble > 0.0 && p.y > top - 4.0 && fm_bayer(cell) < 0.6) r = -1;
			if (r >= 0 && y0 > best_y) {
				rank = r;
				best_y = y0;
			}
		}
		// pedaços que caem do esfarelamento
		if (rank < 0 && crumble > 0.0) {
			for (int k = 0; k < 5; k++) {
				float fk = float(k);
				float x0 = (fm_hash(fk, seed, 7.0) - 0.5) * 24.0;
				float y = floor_y - 30.0 * big * (1.0 - crumble) - 10.0 + crumble * crumble * 40.0 * fm_hash(fk, seed, 8.0);
				if (y > floor_y) continue;
				vec2 d = q - vec2(x0, y);
				if (abs(d.x) < 1.6 && abs(d.y) < 1.6) rank = d.y < 0.0 ? 4 : 2;
			}
		}
		// poeira no pé
		if (rank < 0 && u < 0.45) {
			int d = rk_dust(q, vec2(0.0, floor_y - 4.0 - 8.0 * u), 15.0 * big, seed, u / 0.45, cell);
			if (d >= 0) {
				rank = d;
				alpha = 0.8;
			}
		}
		// estalo branco na ponta do último gume (o que atordoa)
		if (par > 0.5 && par < 1.5 && u > 0.05 && u < 0.3) {
			vec2 tip = vec2(0.0, floor_y + 2.0 - 32.0 * big);
			int st = star4(q - tip, 14.0 * sin((u - 0.05) / 0.25 * 3.14159), 0.3);
			if (st > 0) rank = st == 2 ? 50 : 14;
		}
		alpha *= 1.0 - smoothstep(0.92, 1.0, u);
	} else if (mode < 5.5) {
		// Detonação Rochosa: o matacão desce e estoura em blocos grandes, poeira larga e estalo; o segundo estouro (z = 1) só
		// rompe o chão em lascas que saltam.
		float R = size_px.x * 0.5 - 20.0;
		bool redo = par > 0.5;
		float land = redo ? 0.0 : 0.14;
		float v = clamp((u - land) / (1.0 - land), 0.0, 1.0);
		if (!redo && u < land) {
			float k = u / land;
			vec2 c = vec2(0.0, -size_px.y * 0.5 * (1.0 - k * k) + 4.0);
			int r = rk_rock(q - c, 18.0, seed, k * 2.0, 0);
			if (r >= 0) rank = r;
			// riscos da queda
			if (rank < 0 && q.y < c.y - 10.0 && q.y > c.y - 10.0 - 30.0 * k && abs(q.x) < 14.0
					&& abs(fract(q.x / 6.0 + seed) - 0.5) < 0.15) {
				rank = 13;
				alpha = 0.6;
			}
		} else {
			// poeira larga achatada no chão
			vec2 gd = vec2(q.x, (q.y - 4.0) / 0.7);
			float puff = R * (0.35 + 0.65 * rk_ease(v / 0.5));
			float n = fm_noise(vec2(atan(gd.y, gd.x) * 3.0 + seed * 11.0, length(gd) * 0.06 - v * 2.0));
			float lg = length(gd + vec2(0.0, 8.0 * v));
			if (lg < puff * (0.7 + 0.3 * n) && lg > puff * (0.45 + 0.2 * v) && fm_bayer(cell) < 0.6 - v * 0.8 + (n - 0.5) * 0.5) {
				rank = n > 0.6 ? 13 : (n > 0.35 ? 12 : 11);
				alpha = 0.7;
			}
			int deb = rk_debris(q - vec2(0.0, 4.0), v, redo ? 8 : 12, R * (redo ? 0.7 : 1.0), R * (redo ? 0.5 : 0.7), redo ? 3.0 : 5.0, seed, 0);
			if (deb >= 0) {
				rank = deb;
				alpha = 1.0;
			}
			if (redo) {
				// lascas pontudas que rompem o chão em volta
				for (int k = 0; k < 6; k++) {
					float fk = float(k);
					float a = fk / 6.0 * RK_TAU + seed * 4.0;
					vec2 b = vec2(cos(a), sin(a) * 0.7) * R * 0.6 + vec2(0.0, 6.0);
					float H = 16.0 * rk_ease(v / 0.1) * (1.0 - clamp((v - 0.5) / 0.4, 0.0, 1.0));
					int r = blade(vec2(q.x - b.x, b.y - q.y), H, 3.5, cos(a) * 4.0);
					if (r >= 0) rank = r;
				}
			}
			if (v < 0.2) {
				int st = star4(q - vec2(0.0, 2.0), min(R * (redo ? 0.25 : 0.35), 36.0) * sin(v / 0.2 * 3.14159), seed * 2.0);
				if (st > 0) rank = st == 2 ? 50 : 14;
			}
		}
		alpha *= 1.0 - smoothstep(0.82, 1.0, u);
	} else if (mode < 6.5) {
		// Anel de cristal da Gema do Poder: lascas de rubi que correm para fora num anel achatado, fio claro na frente e brilhos.
		float R = size_px.x * 0.5 - 12.0;
		vec2 e = vec2(q.x, q.y / 0.8);
		float le = length(e);
		float an = atan(e.y, e.x);
		float front = R * (0.15 + 0.85 * rk_ease(u / 0.55));
		if (abs(le - front) < 1.6 * (1.0 - u) + 0.6 && fm_bayer(cell) > u * 0.9) {
			rank = 24;
			alpha = 0.9;
		}
		for (int k = 0; k < 10; k++) {
			float fk = float(k);
			float a = fk / 10.0 * RK_TAU + seed * 3.0;
			vec2 c = vec2(cos(a), sin(a)) * front * 0.92;
			int r = rk_shard(e - c, 6.0 * (1.0 - 0.5 * u), 2.2, a, 20);
			if (r >= 0) rank = r;
		}
		if (u < 0.2) {
			int st = star4(q, R * 0.45 * sin(u / 0.2 * 3.14159), 0.4);
			if (st > 0) rank = st == 2 ? 25 : 23;
		}
		// brilhos que piscam ao longo do anel
		float sa = floor((an + 3.14159) / RK_TAU * 7.0);
		float tw = fm_hash(sa, floor(u * 12.0), seed);
		vec2 sc = vec2(cos((sa + 0.5) / 7.0 * RK_TAU - 3.14159), sin((sa + 0.5) / 7.0 * RK_TAU - 3.14159)) * front * 1.1;
		if (tw > 0.6 && u > 0.15) {
			int st = star4(e - sc, 5.0, 0.0);
			if (st > 0) rank = st == 2 ? 25 : 24;
		}
		alpha *= 1.0 - smoothstep(0.7, 1.0, u);
	} else if (mode < 7.5) {
		// Avalanche: o matacão se parte em seis blocos que rolam para fora, com uma onda de poeira no chão.
		float R = size_px.x * 0.5 - 16.0;
		vec2 e = vec2(q.x, (q.y - 6.0) / 0.7);
		float le = length(e);
		float wave = R * rk_ease(u / 0.6);
		float n = fm_noise(vec2(atan(e.y, e.x) * 4.0 + seed * 9.0, u * 3.0));
		if (abs(le - wave) < 6.0 * (1.0 - u) + 2.0 * n && fm_bayer(cell) > u * 0.8) {
			rank = n > 0.5 ? 13 : 12;
			alpha = 0.85;
		}
		float best_y = -1e3;
		for (int k = 0; k < 6; k++) {
			float fk = float(k);
			float a = fk / 6.0 * RK_TAU + seed * 5.0;
			float tt = min(u * 1.15, 1.0);
			vec2 h = vec2(cos(a), sin(a) * 0.6) * R * 0.75 * rk_ease(tt);
			float hop = R * 0.3 * 4.0 * tt * (1.0 - tt) * (0.6 + 0.4 * fm_hash(fk, seed, 2.0));
			vec2 c = h - vec2(0.0, hop + 4.0);
			int r = rk_rock(q - c, (6.5 + 2.0 * fm_hash(fk, seed, 3.0)) * (1.0 - 0.3 * u), seed + fk, u * 8.0 * (mod(fk, 2.0) - 0.5), 0);
			if (r >= 0 && h.y > best_y) {
				rank = r;
				best_y = h.y;
			}
		}
		int deb = rk_debris(q, u, 8, R * 1.0, R * 0.5, 2.0, seed + 3.0, 0);
		if (rank < 0 && deb >= 0) rank = deb;
		if (u < 0.15) {
			int st = star4(q, R * 0.5 * sin(u / 0.15 * 3.14159), 0.8);
			if (st > 0) rank = st == 2 ? 50 : 14;
		}
		alpha *= 1.0 - smoothstep(0.8, 1.0, u);
	} else if (mode < 8.5) {
		// Pedra furtiva que se parte: racha ao meio com estalo e as duas metades saltam para os lados.
		float tt = min(u * 1.3, 1.0);
		float hop = 10.0 * 4.0 * tt * (1.0 - tt);
		for (int k = 0; k < 2; k++) {
			float sg = k == 0 ? -1.0 : 1.0;
			vec2 p = q - vec2(sg * 14.0 * rk_ease(tt), -hop - 6.0 + 6.0 * tt);
			int r = rk_rock(p, 7.0, seed, sg * tt * 1.5, 0);
			if (r >= 0 && p.x * sg > -0.5) rank = (abs(p.x) < 1.5 && tt < 0.3) ? 50 : r;
		}
		if (rank < 0 && u < 0.4) {
			int d = rk_dust(q, vec2(0.0, 8.0 - 6.0 * u), 10.0, seed, u / 0.4, cell);
			if (d >= 0) {
				rank = d;
				alpha = 0.8;
			}
		}
		alpha *= 1.0 - smoothstep(0.85, 1.0, u);
	} else if (mode < 9.5) {
		// Pedra furtiva engolida: encolhe enquanto corre para o matacão, com um rastro de poeira.
		int r = rk_rock(q, 6.0 * (1.0 - 0.6 * u), seed, u * 6.0, 0);
		if (r >= 0) rank = r;
		else if (q.x < 0.0 && q.x > -12.0 && abs(q.y) < 3.0 * (1.0 + q.x / 12.0) && fm_bayer(cell) < 0.6) {
			rank = 12;
			alpha = 0.7;
		}
	} else if (mode < 10.5) {
		// Rajada Dupla: as quatro pedrinhas cravadas estouram para fora em cruz, com estalo e poeira.
		float R = size_px.x * 0.5 - 12.0;
		for (int k = 0; k < 4; k++) {
			float fk = float(k);
			float a = fk * 1.5708 + 0.785 + seed;
			float tt = min(u * 1.4, 1.0);
			vec2 c = vec2(cos(a), sin(a) * 0.7) * R * rk_ease(tt) - vec2(0.0, 10.0 * 4.0 * tt * (1.0 - tt) + 8.0);
			int r = rk_rock(q - c, 4.0, seed + fk, tt * 9.0, 0);
			if (r >= 0) rank = r;
			// risco atrás de cada pedrinha
			float t;
			float d = fm_seg(q, vec2(0.0, -8.0), c, t);
			if (rank < 0 && d < 1.0 && t > 0.5 && u < 0.4 && fm_bayer(cell) < 0.7) {
				rank = 13;
				alpha = 0.7;
			}
		}
		if (rank < 0) {
			int d = rk_dust(q, vec2(0.0, -4.0 - 6.0 * u), R * 0.45 * rk_ease(u / 0.4), seed, u, cell);
			if (d >= 0) {
				rank = d;
				alpha = 0.75;
			}
		}
		if (u < 0.16) {
			int st = star4(q - vec2(0.0, -8.0), 18.0 * sin(u / 0.16 * 3.14159), 0.0);
			if (st > 0) rank = st == 2 ? 50 : 14;
		}
		alpha *= 1.0 - smoothstep(0.8, 1.0, u);
	} else if (mode < 11.5) {
		// Pedrinhas arrancadas pela Detonação: saem do corpo para cima e para fora, girando, com um estalo cada.
		int n = int(clamp(par, 1.0, 4.0) + 0.5);
		for (int k = 0; k < 4; k++) {
			if (k >= n) break;
			float fk = float(k);
			float sx = (fk - float(n - 1) * 0.5) * 7.0;
			vec2 start = vec2(sx, 4.0 + mod(fk, 2.0) * 4.0);
			float tt = min(u * 1.2, 1.0);
			vec2 c = start + vec2(sx * 1.6 * tt, -30.0 * tt + 34.0 * tt * tt);
			int r = rk_rock(q - c, 3.6, seed + fk, tt * 10.0, 0);
			if (r >= 0) rank = r;
			if (u < 0.25) {
				int st = star4(q - start, 7.0 * sin(u / 0.25 * 3.14159), 0.4);
				if (st > 0) rank = st == 2 ? 50 : 4;
			}
		}
		alpha *= 1.0 - smoothstep(0.8, 1.0, u);
	} else if (mode < 12.5) {
		// Meteoro que detona a pedra furtiva: estalo em rachas claras e lascas que saltam alto.
		if (u < 0.35) {
			for (int k = 0; k < 6; k++) {
				float fk = float(k);
				float a = fk / 6.0 * RK_TAU + seed * 5.0;
				float L = (14.0 + 8.0 * fm_hash(fk, seed, 1.0)) * rk_ease(u / 0.12);
				vec2 b = vec2(cos(a), sin(a) * 0.7) * L;
				vec2 m = b * 0.5 + vec2(-b.y, b.x) * 0.2 * (fm_hash(fk, seed, 2.0) - 0.5);
				float t;
				float d = min(fm_seg(q, vec2(0.0), m, t), fm_seg(q, m, b, t));
				if (d < 1.2) rank = u < 0.18 ? 50 : 14;
			}
		}
		int deb = rk_debris(q - vec2(0.0, 6.0), u, 7, 26.0, 26.0, 2.6, seed, 0);
		if (deb >= 0) rank = deb;
		alpha *= 1.0 - smoothstep(0.8, 1.0, u);
	} else if (mode < 13.5) {
		// A gema toca a rocha em órbita: brilho de rubi que gira e um anel curto.
		int st = star4(q, 14.0 * sin(min(u / 0.6, 1.0) * 3.14159), u * 4.0);
		if (st > 0) rank = st == 2 ? 25 : 23;
		if (rank < 0 && abs(length(q) - 6.0 - 8.0 * u) < 1.0 && fm_bayer(cell) > u) rank = 24;
	} else if (mode < 14.5) {
		// Pedra furtiva que estoura: ela se desfaz em pedaços onde flutuava e a poeira corre no chão até o raio.
		float R = size_px.x * 0.5 - 10.0;
		bool trig = par > 0.5;
		float le = length(vec2(q.x, (q.y - 6.0) / 0.8));
		float front = R * rk_ease(u / 0.5);
		if (abs(le - front) < 3.0 * (1.0 - u) + 0.8 && fm_bayer(cell) > u * 0.9) {
			rank = 12;
			alpha = trig ? 0.8 : 0.5;
		}
		int deb = rk_debris(q - vec2(0.0, -6.0), u, trig ? 8 : 5, R * 0.6, 14.0, 2.6, seed, 0);
		if (deb >= 0) {
			rank = deb;
			alpha = 1.0;
		}
		if (u < 0.15) {
			int st = star4(q - vec2(0.0, -10.0), (trig ? 14.0 : 9.0) * sin(u / 0.15 * 3.14159), 0.3);
			if (st > 0) rank = st == 2 ? 50 : 14;
		}
		alpha *= 1.0 - smoothstep(0.8, 1.0, u);
	} else if (mode < 15.5) {
		// Entulho da Armadilha de Pedras: rochas amontoadas que caem e ficam; no fim tremem e racham antes de estourar.
		float r0 = (size_px.x * 0.5 - 6.0) * 0.6;
		vec2 gc = q - vec2(0.0, 12.0);
		float drop = 1.0 - rk_ease(u / 0.04);
		float shake = u > 0.85 ? sin(u * 200.0 + seed * 7.0) * 1.0 : 0.0;
		float best_y = -1e4;
		for (int k = 0; k < 5; k++) {
			float fk = float(k);
			float a = fk / 5.0 * RK_TAU + seed * 6.0;
			float rr = k == 0 ? 0.0 : r0 * (0.55 + 0.35 * fm_hash(fk, seed, 1.0));
			vec2 b = vec2(cos(a), sin(a) * 0.75) * rr;
			float R = k == 0 ? 10.0 : 6.5 + 2.0 * fm_hash(fk, seed, 2.0);
			vec2 c = b - vec2(-shake, R * 0.7 + 20.0 * drop);
			// sombra embaixo
			vec2 sd = gc - b;
			if (length(sd * vec2(1.0, 2.2)) < R && best_y < -1e3 && rank < 0) {
				rank = 40;
				alpha = 0.3;
			}
			int r = rk_rock(gc - c, R, seed + fk, fk * 1.3, 0);
			if (r >= 0 && b.y + (k == 0 ? -2.0 : 0.0) > best_y) {
				rank = r;
				alpha = 1.0;
				best_y = b.y + (k == 0 ? -2.0 : 0.0);
				if (u > 0.88 && abs(rk_rot(gc - c, fk).x) < 0.9) rank = 40;
			}
		}
		alpha *= 1.0 - smoothstep(0.97, 1.0, u);
	} else if (mode < 30.5) {
		// Cratera rachada com cascalho; a da Detonação é maior e mais funda.
		float R = size_px.x * 0.5 - 8.0;
		float along;
		int arms = par > 1.5 ? 8 : (par > 0.5 ? 7 : 6);
		float c = ea_cracks(g, R * 0.95, rk_ease(u / 0.1), seed, arms, par > 1.5 ? 2.4 : 1.8, along);
		if (c < 0.0) rank = 40;
		else if (c < 1.5) rank = 41;
		float crater = R * (par > 1.5 ? 0.38 : 0.24);
		if (l < crater) rank = l < crater * 0.6 ? 1 : (g.y < 0.0 ? 2 : 1);
		else if (l < crater + 2.0) rank = g.y < 0.0 ? 13 : 3;
		for (int k = 0; k < 7; k++) {
			float fk = float(k);
			float a = fk * 0.9 + seed * 9.0;
			vec2 pc = vec2(cos(a), sin(a)) * R * (0.35 + 0.5 * fm_hash(fk, seed, 7.0));
			vec2 d = g - pc;
			if (abs(d.x) < 2.2 && abs(d.y) < 1.8) rank = d.y < 0.0 ? 4 : 2;
		}
		alpha = 1.0 - smoothstep(0.7, 1.0, u);
	} else if (mode < 31.5) {
		// Fenda do Gume de Pedra: a rachadura corre no chão na frente das lâminas, com as bordas levantadas.
		float L = size_px.x - 16.0;
		float x = q.x + L * 0.5;
		float grow = clamp(u / max(par, 0.05), 0.0, 1.0);
		float xf = L * grow;
		if (x >= 0.0 && x <= xf) {
			float yc = (fm_noise(vec2(x * 0.12 + seed * 10.0, seed)) - 0.5) * 7.0;
			float near_front = clamp((xf - x) / 24.0, 0.0, 1.0);
			float th = mix(0.8, 2.4, near_front) + 0.5;
			float d = abs(q.y - yc);
			if (d < th) rank = 40;
			else if (d < th + 1.6) rank = q.y < yc ? 4 : 41;
			float bx = floor(x / 14.0);
			float bh = fm_hash(bx, seed, 2.0);
			float t;
			vec2 b0 = vec2(bx * 14.0 + 7.0 - L * 0.5, (fm_noise(vec2((bx * 14.0 + 7.0) * 0.12 + seed * 10.0, seed)) - 0.5) * 7.0);
			vec2 b1 = b0 + vec2(6.0, (bh > 0.5 ? 1.0 : -1.0) * (4.0 + 4.0 * bh));
			if (rank < 0 && bh > 0.35 && fm_seg(q, b0, b1, t) < 1.1 * (1.0 - t) + 0.4 && b0.x + L * 0.5 < xf) rank = 40;
		}
		alpha = 1.0 - smoothstep(0.7, 1.0, u);
	} else if (mode < 32.5) {
		// Anel de poeira de pedra que corre no chão.
		float R = size_px.x * 0.5 - 12.0;
		float front = R * (0.2 + 0.8 * rk_ease(u / 0.7));
		float n = fm_noise(vec2(ang * 5.0 + seed * 7.0, u * 4.0));
		float th = (5.0 + 3.0 * n) * (1.0 - u * 0.7);
		if (l < front && l > front - th && fm_bayer(cell) > u * 0.85 - 0.1) {
			rank = l > front - 2.0 ? (g.y < 0.0 ? 14 : 13) : (n > 0.5 ? 12 : 11);
			alpha = 0.8;
		}
		alpha *= 1.0 - smoothstep(0.75, 1.0, u);
	} else if (mode < 40.5) {
		// Estouro das Astilhas: o alvo racha (rachas claras do centro), lascas finas voam até o raio do estouro e caem, e a
		// poeira marca o raio no chão. Na cadeia (z = 1) é menor e mais apagado; com Tempestade de Areia, grãos dourados
		// giram junto.
		float depth = mod(par, 10.0);
		bool sand = par >= 9.5;
		bool chain = depth > 0.5;
		float R = 55.0;
		// rachas do centro
		if (u < 0.3) {
			for (int k = 0; k < 5; k++) {
				float fk = float(k);
				float a = fk / 5.0 * RK_TAU + seed * 7.0;
				float L = (9.0 + 5.0 * fm_hash(fk, seed, 1.0)) * rk_ease(u / 0.1) * (chain ? 0.7 : 1.0);
				vec2 b = vec2(cos(a), sin(a)) * L;
				vec2 m = b * 0.5 + vec2(-b.y, b.x) * 0.25 * (fm_hash(fk, seed, 2.0) - 0.5);
				float t;
				float d = min(fm_seg(q, vec2(0.0), m, t), fm_seg(q, m, b, t));
				if (d < 1.0) rank = u < 0.15 ? 50 : 4;
			}
		}
		// anel de poeira no chão, 10 px abaixo do corpo
		vec2 e = vec2(q.x, (q.y - 10.0) / 0.6);
		float le = length(e);
		float front = R * rk_ease(u / 0.55);
		if (rank < 0 && u > 0.1 && abs(le - front) < 2.2 * (1.0 - u) + 0.6 && fm_bayer(cell) > (u - 0.1) * 1.1
				&& fract(atan(e.y, e.x) / RK_TAU * 14.0 + seed) < 0.7) {
			rank = sand ? 45 : 12;
			alpha = chain ? 0.55 : 0.8;
		}
		// lascas finas que voam para fora, apontadas no rumo
		int n = chain ? 6 : 10;
		for (int k = 0; k < 10; k++) {
			if (k >= n) break;
			float fk = float(k);
			float a = (fk + fm_hash(fk, seed, 3.0) * 0.6) / float(n) * RK_TAU;
			float tt = min(u / 0.65, 1.0);
			float far = R * (0.75 + 0.25 * fm_hash(fk, seed, 4.0)) * rk_ease(tt);
			float hop = 14.0 * 4.0 * tt * (1.0 - tt);
			vec2 c = vec2(cos(a) * far, sin(a) * far * 0.6 + 10.0 * tt - hop);
			vec2 dv = vec2(cos(a), sin(a) * 0.6);
			int r = rk_shard(q - c, (chain ? 3.5 : 4.5) * (1.0 - 0.3 * u), 1.6, atan(dv.y, dv.x), 0);
			if (r >= 0 && u < 0.85) {
				rank = r;
				alpha = 1.0;
			}
		}
		if (sand) {
			// grãos que giram em espiral
			for (int k = 0; k < 8; k++) {
				float fk = float(k);
				float a = fk / 8.0 * RK_TAU + u * 6.0 + seed;
				float rr = R * 0.25 + R * 0.6 * u;
				vec2 c = vec2(cos(a), sin(a) * 0.55) * rr + vec2(0.0, 4.0);
				if (abs(q.x - c.x) < 1.2 && abs(q.y - c.y) < 1.2) {
					rank = mod(fk, 2.0) > 0.5 ? 45 : 46;
					alpha = 1.0;
				}
			}
		}
		alpha *= 1.0 - smoothstep(0.75, 1.0, u);
	} else if (mode < 41.5) {
		// Lasca no acerto: estalo pequeno e três ou quatro pedacinhos (rubi na gema, branco no diamante).
		int base = par > 1.5 && par < 2.5 ? 30 : (par > 0.5 && par < 1.5 ? 20 : 0);
		bool pebble = par > 2.5;
		int deb = rk_debris(q - vec2(0.0, 2.0), u, pebble ? 3 : 4, pebble ? 9.0 : 12.0, 8.0, pebble ? 1.6 : 2.0, seed, base);
		if (deb >= 0) rank = deb;
		if (u < 0.3) {
			int st = star4(q, (pebble ? 7.0 : 10.0) * sin(u / 0.3 * 3.14159), seed * 4.0);
			if (st > 0) rank = st == 2 ? (base == 0 ? 50 : base + 5) : (base == 0 ? 14 : base + 4);
		}
		alpha = 1.0 - smoothstep(0.75, 1.0, u);
	} else if (mode < 50.5) {
		// Fragmentado: aglomerado de seis cristais de pedra sobre a cabeça, um aceso por acúmulo (escuros os que faltam); com
		// seis eles tremem e uma racha branca pisca. Embaixo, no corpo, as pedrinhas cravadas da Rajada de Pedras (até 4).
		int n = int(mod(par, 10.0) + 0.5);
		int stuck = int(floor(par / 10.0 + 0.001));
		vec2 ic = q - vec2(0.0, -14.0);
		if (n > 0) {
			float full = n >= 6 ? 1.0 : 0.0;
			float jit = full > 0.5 ? floor(sin(u * 40.0 + seed * 9.0) * 1.5) : 0.0;
			// base: lasca de pedra deitada
			if (abs(ic.x) < 12.0 && ic.y > 4.0 && ic.y < 8.0) rank = ic.y > 6.0 ? 0 : 2;
			for (int k = 0; k < 6; k++) {
				float fk = float(k);
				float x0 = -10.0 + fk * 4.0 + (k >= 3 ? 0.0 : 0.0);
				float H = k == 2 || k == 3 ? 12.0 : (k == 1 || k == 4 ? 9.0 : 6.0);
				vec2 p = vec2(ic.x - x0 - jit * (mod(fk, 2.0) - 0.5), 4.0 - ic.y);
				float lean = (fk - 2.5) * 0.35;
				p.x -= lean * p.y * 0.3;
				if (p.y < -0.5 || p.y > H + 1.0) continue;
				float hw = 1.8 * clamp((H - p.y) / 3.0, 0.0, 1.0) + 0.2;
				if (abs(p.x) > hw + 1.0) continue;
				bool lit = k < n;
				if (abs(p.x) > hw) rank = 0;
				else if (lit) rank = p.x < 0.0 ? (p.y > H - 3.0 ? 50 : 5) : 4;
				else rank = p.x < 0.0 ? 2 : 1;
			}
			if (full > 0.5 && fract(u * 3.0) < 0.5 && abs(ic.x + 1.0 - abs(ic.y + 2.0) * 0.4) < 0.9 && ic.y < 4.0 && ic.y > -9.0) rank = 50;
		}
		// pedrinhas cravadas no corpo
		vec2 bc = q - vec2(0.0, 12.0);
		for (int k = 0; k < 4; k++) {
			if (k >= stuck) break;
			float fk = float(k);
			vec2 at = vec2(k == 0 ? -7.0 : (k == 1 ? 7.0 : (k == 2 ? -2.0 : 4.0)), k == 0 ? 0.0 : (k == 1 ? 3.0 : (k == 2 ? 8.0 : -5.0)));
			int r = rk_rock(bc - at, 4.2, fk + 0.3, fk, 0);
			if (r >= 0) rank = r;
		}
		alpha = 1.0;
	} else if (mode < 60.5) {
		// Pedra furtiva: lasca de pedra pontuda que flutua sobre a sombra, sobe do chão ao armar e pisca quando vai acabar.
		float t = u;
		bool child = par >= 99.5;
		float left = child ? par - 100.0 : par;
		float k = child ? 0.7 : 1.0;
		float floor_y = size_px.y * 0.5 - 8.0;
		float arm = rk_ease(t / 0.35);
		float h = (9.0 * arm + 2.0 * sin(t * 3.0 + seed * 6.0) * arm) * k + 4.0;
		vec2 c = vec2(0.0, floor_y - h - 6.0 * k);
		vec2 d = q - c;
		float tilt = 0.15 * sin(t * 2.0 + seed * 4.0);
		int r = rk_shard(d - vec2(0.0, -4.0 * k), 9.0 * k, 4.2 * k, -1.5708 + tilt, 0);
		int r2 = rk_rock(d + vec2(0.0, -1.0 * k), 5.2 * k, seed, tilt, 0);
		if (r2 >= 0) rank = r2;
		if (r >= 0 && (rank < 0 || d.y < -3.0 * k)) rank = r;
		// sombra no chão
		vec2 sd = vec2(q.x, (q.y - floor_y) * 2.4);
		if (rank < 0 && length(sd) < (6.0 - h * 0.15) * k + 2.0) {
			rank = 40;
			alpha = 0.3;
		}
		if (left < 0.8 && rank >= 0 && rank != 40 && fract(t * 6.0) < 0.35) rank = rank == 0 ? 0 : 1;
		if (t < 0.35 && rank < 0) {
			int du = rk_dust(q, vec2(0.0, floor_y - 2.0 - 6.0 * t), 8.0 * k, seed, t / 0.35, cell);
			if (du >= 0) {
				rank = du;
				alpha = 0.7;
			}
		}
	} else if (mode < 61.5) {
		// Rocha do Poder Ancestral (runa de ouro pálido que pulsa) ou diamante da evoluída (gira e cintila).
		float t = u;
		float R = size_px.x * 0.25;
		if (par > 0.5) {
			int r = rk_diamond(q, R * 1.35, t * 2.5 + seed * 3.0, 30);
			if (r >= 0) rank = r;
			float tw = fract(t * 1.3 + seed * 5.0);
			if (tw < 0.18) {
				int st = star4(q - vec2(-R * 0.4, -R * 0.5), 7.0 * sin(tw / 0.18 * 3.14159), 0.0);
				if (st > 0) rank = st == 2 ? 34 : 33;
			}
		} else {
			int r = rk_rock(q, R * 1.05, seed * 7.0 + 1.0, t * 0.8 + seed, 0);
			if (r >= 0) {
				rank = r;
				// runa: anel e traço vertical, acesos com o pulso
				float pulse = 0.5 + 0.5 * sin(t * 5.0 + seed * 6.0);
				float lr = length(q);
				if (r > 0 && (abs(lr - R * 0.42) < 0.8 || (abs(q.x) < 0.8 && abs(q.y) < R * 0.6))) rank = pulse > 0.4 ? 45 : 46;
			} else {
				// motas de ouro em volta
				for (int k = 0; k < 3; k++) {
					float a = t * 3.0 + float(k) * 2.094 + seed * 4.0;
					vec2 c = vec2(cos(a), sin(a) * 0.7) * R * 1.4;
					if (abs(q.x - c.x) < 1.1 && abs(q.y - c.y) < 1.1) {
						rank = 45;
						alpha = 0.8;
					}
				}
			}
		}
	} else if (mode < 62.5) {
		// Rocha do Deslize caindo do alto, girando, com riscos de queda atrás.
		float floor_y = size_px.y * 0.5 - 10.0;
		float R = clamp(size_px.x * 0.5 - 6.0, 7.0, 18.0);
		float drop = FALL_H * (1.0 - u * u);
		vec2 c = vec2(0.0, floor_y - R * 0.6 - drop);
		int r = rk_rock(q - c, R, seed, u * 3.0 + seed * 6.0, 0);
		if (r >= 0) rank = r;
		float above = c.y - R - q.y;
		if (rank < 0 && u > 0.1 && above > 0.0 && above < 34.0 * u && abs(q.x) < R * 0.7
				&& abs(fract(q.x / 5.0 + seed) - 0.5) < 0.16) {
			rank = 13;
			alpha = 0.55 * (1.0 - above / (34.0 * u));
		}
	} else if (mode < 63.5) {
		// Sombra e alvo da rocha que cai: a sombra cresce e escurece; o anel tracejado marca o raio do acerto.
		float R = size_px.x * 0.5 - 6.0;
		float sh = R * (0.18 + 0.4 * u);
		if (l < sh) {
			rank = 40;
			alpha = 0.18 + 0.3 * u;
		}
		if (abs(l - R) < 1.2 && fract(ang / RK_TAU * 12.0 + u * 0.6) < 0.55) {
			rank = g.y < 0.0 ? 13 : 11;
			alpha = 0.45 + 0.45 * u;
		}
	} else {
		// Carga da Detonação: pedras do chão sobem em espiral e se fundem num matacão sobre a cabeça, que treme e racha antes
		// do lançamento.
		vec2 bc = vec2(0.0, -6.0);
		float grow = rk_ease(u / 0.85);
		float R = 5.0 + 13.0 * grow;
		float shake = u > 0.8 ? sin(u * 140.0) * 1.2 : 0.0;
		int r = rk_rock(q - bc - vec2(shake, 0.0), R, seed, u * 1.5, 0);
		if (r >= 0) {
			rank = r;
			if (u > 0.75 && r > 0) {
				vec2 cq = rk_rot(q - bc, 0.7);
				if (abs(cq.y - sin(cq.x * 0.4) * 2.0) < 0.8 && abs(cq.x) < R * (u - 0.7) * 3.0) rank = 50;
			}
		}
		for (int k = 0; k < 7; k++) {
			float fk = float(k);
			float ph = fract(u * 1.6 + fk / 7.0);
			if (u > 0.85) break;
			float a = fk / 7.0 * RK_TAU + ph * 2.4;
			float rr = 44.0 * (1.0 - ph);
			vec2 c = bc + vec2(cos(a) * rr, sin(a) * rr * 0.5 + 40.0 * (1.0 - ph) * 0.8);
			int rk = rk_rock(q - c, 3.0 + 1.5 * fm_hash(fk, seed, 1.0), fk, ph * 6.0, 0);
			if (rk >= 0 && rank < 0) rank = rk;
		}
		alpha = 1.0;
	}
	if (rank < 0 || alpha <= 0.01) discard;
	COLOR = vec4(rk_col(rank), alpha);
	COLOR.a *= attack_alpha;
}
