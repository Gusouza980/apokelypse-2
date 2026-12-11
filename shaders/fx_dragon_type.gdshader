shader_type canvas_item;
render_mode blend_mix, unshaded;
global uniform float attack_alpha; // opacidade dos golpes (Configurações)

// Golpes de Dragão (plano 2026-12-06-golpes-dragao, T6). Desenho do Godot, não o do web: energia de dragão em índigo, violeta,
// cobalto e ciano-elétrico, com escamas, raios que serpenteiam, cristais e toques dourados (olhos, pontas das garras). Sem fogo
// laranja (é do Fogo). O brilho somado à cena vem das camadas de luz do FireFx (LIGHT_DRAGON*). Células de 2 px nos eixos do
// mundo, como os outros efeitos de golpe. Paleta e peças em dragon_common.gdshaderinc. INSTANCE_CUSTOM: x = progresso 0..1
// (idade / vida), y = seed, z = parâmetro, w = modo. Quads girados têm +x para a frente.
// FireFx, ar:
//   0 Fúria do Dragão: raio de energia com duas hélices, escamas que correm e a mandíbula na ponta (z: 1 evoluída); quad =
//     (comprimento + 24) × (largura × 2,6), +x da boca para a ponta, centro no meio do raio
//   1 Garra de Dragão: três riscos de garra que varrem o arco (z = meio arco + 10 no bote); quad = 2 × (raio + 16)
//   2 Cauda do Dragão: varrida larga de escamas (z = meio arco + 10 na volta pela frente); quad = 2 × (raio + 16)
//   3 golpe do Enfado (z = intensidade 0..1 do crescendo + 10 com o par Cauda); quad = 2 × (raio + 20)
//   4 rugido do Enfado evoluído; quad = 2 × (raio + 24)
//   5 impacto do Meteoro do Dragão (z: 1 caiu na fenda, par P2); quad = 2 × (raio + 20)
//   6 fragmento do Meteoro em voo (viaja até o alvo; girado no rumo); quad 26
//   8 ramo da Fúria evoluída (girado de a para b); quad = (distância + 12) × 30
//   9 bote da Garra evoluída (rastro de a para b; z: 1 com a Dança, par P5); quad = (distância + 30) × 44
//   10 fenda (z: 0 corte ao fechar, 1 abre, 2 guia do meteoro, par P2); quad = (comprimento + 40) × 48
//   12 estouro da Dracoflecha evoluída ao virar; quad = 2 × (raio + 14)
//   13 sopro na boca (Sopro do Dragão; z = arco); quad 96
//   14 salto do Pulso (girado de a para b; z: 1 com a Muda, par P4); quad = (distância + 20) × 40
//   15 crescendo extra do Enfado (par P3; z = Feridos 1..4); quad 48
//   16 a Alma Estrondosa encurta o cansaço (par P6); quad 64
//   17 brasa detonada pelo raio (par P1); quad = 2 × (raio + 16)
// FireFx, estalos (camada própria: podem ser dezenas):
//   30 acerto pequeno (z: 0 pulso, 1 escama, 2 flecha, 3 baforada, 4 fragmento); quad 36
//   31 fragmento que explode (Meteoro evoluído); quad = 2 × (raio + 12)
//   32 fragmento que desvia da presa da flecha (par P7); quad 28
//   33 brasa que nasce (Sopro evoluído); quad 28
// FireFx, chão:
//   40 cratera do Meteoro (rachas cobalto acesas; z: 1 na fenda); quad = 2 × (raio + 8), achatado
//   41 anel do rugido no chão; quad = 2 × (raio + 12), achatado
// FireFx, estados (camada própria: pode haver centenas):
//   50 Ferida: fissura cobalto brilhante sobre o corpo; quad 30 × 30, centro 16 px acima dos pés
// AreaSystem, camadas vivas (x = idade, relógio ou progresso; y = seed):
//   60 brasa flutuante do Sopro evoluído (x = relógio, z = fração da vida que falta); quad 24 × 32
//   61 meteoro caindo (x = progresso); quad 44 × 170, chão 10 px acima da base
//   62 alvo do meteoro no chão (x = progresso; z = 1 na fenda); quad = 2 × (raio + 6), achatado
//   63 fenda aberta (x = progresso da vida, girado na linha); quad = (comprimento + 24) × 56
//   64 aura do Enfado no jogador (x = relógio, z = intensidade 0..1); quad 96
//   65 Muda no jogador (x = relógio, z = acúmulos 1..3); quad 56
//   66 cansaço no jogador (x = relógio); quad 36 × 30, acima da cabeça

#include "res://shaders/forms_common.gdshaderinc"
#include "res://shaders/dragon_common.gdshaderinc"

varying vec4 fx;
varying vec2 size_px;
varying vec2 axis;

void vertex() {
	fx = INSTANCE_CUSTOM;
	size_px = vec2(length(MODEL_MATRIX[0].xy), length(MODEL_MATRIX[1].xy)) * 64.0;
	axis = normalize(MODEL_MATRIX[0].xy);
}

// Raio serpenteante de `a` a `b` (eixos do quad): devolve a distância à curva e, em `t`, a fração ao longo.
float serpent(vec2 q, float L, float amp, float waves, float phase, out float t) {
	t = clamp((q.x + L * 0.5) / max(L, 1.0), 0.0, 1.0);
	float env = sin(t * 3.14159);
	float y = sin(t * waves * DR_TAU + phase) * amp * env;
	return abs(q.y - y);
}

void fragment() {
	float u = fx.x;
	float seed = fx.y;
	float par = fx.z;
	float mode = fx.w;
	vec2 q0 = (UV - 0.5) * size_px;
	vec2 w = vec2(q0.x * axis.x - q0.y * axis.y, q0.x * axis.y + q0.y * axis.x);
	vec2 cell = floor(w / DR_PX);
	w = (cell + 0.5) * DR_PX;
	vec2 q = vec2(w.x * axis.x + w.y * axis.y, -w.x * axis.y + w.y * axis.x);
	float flat_k = size_px.x / max(size_px.y, 1.0);
	vec2 g = vec2(q.x, q.y * flat_k);
	float l = length(g);
	float ang = atan(g.y, g.x);
	int rank = -1;
	float alpha = 1.0;

	if (mode < 0.5) {
		// Fúria do Dragão: o raio sai da boca e chega à ponta em 0,1 da vida; o miolo ciano-branco é enrolado por duas
		// hélices violeta, escamas correm para a frente e a ponta abre uma mandíbula de energia. No fim afina e se desfaz.
		bool evo = par > 0.5;
		float L = size_px.x - 24.0;
		float W = size_px.y / 2.6 * 0.5 * (evo ? 1.15 : 1.0);
		float x = q.x + L * 0.5; // 0 na boca
		float front = L * dr_ease(u / 0.1);
		float thin = 1.0 - smoothstep(0.55, 1.0, u);
		float open = min(x / 14.0, 1.0);
		if (x > -4.0 && x < front + 6.0) {
			float wv = W * (0.45 + 0.55 * open) * (0.35 + 0.65 * thin);
			float ay = abs(q.y);
			float flick = fm_noise(vec2(x * 0.15 - u * 40.0, seed * 7.0));
			// halo pontilhado
			if (ay < wv * 1.05 + 2.0 * flick && fm_bayer(cell) < 0.55 * thin + 0.1) {
				rank = 2;
				alpha = 0.7;
			}
			// corpo e escamas
			if (ay < wv * 0.7) {
				rank = 3;
				alpha = 1.0;
				if (dr_scales(vec2(x - u * 520.0, q.y + W), 9.0) > 0.5) rank = 2;
			}
			// hélices
			for (int k = 0; k < 2; k++) {
				float ph = float(k) * 3.14159;
				float hy = sin(x * 0.075 - u * 34.0 + ph + seed * 6.0) * wv * 0.62;
				float front_side = cos(x * 0.075 - u * 34.0 + ph + seed * 6.0);
				if (abs(q.y - hy) < 1.6) {
					rank = front_side > 0.0 ? 5 : 4;
					if (evo && fract(x / 23.0 + u * 3.0 + float(k) * 0.5) < 0.12) rank = 12;
				}
			}
			// miolo
			float core = wv * 0.16 * (0.8 + 0.4 * flick) + 0.6;
			if (ay < core) rank = ay < core * 0.5 ? 7 : 6;
			// cabeça de energia na ponta: mandíbula em V aberta para a frente
			vec2 h = vec2(x - front, q.y);
			if (u < 0.75 && x > front - 26.0) {
				float jaw = 0.55 + 0.25 * sin(u * 30.0);
				float hx = -h.x;
				if (hx > 0.0 && hx < 24.0 && abs(abs(q.y) - hx * jaw) < 1.8 && abs(q.y) > 3.0) rank = hx < 6.0 ? 7 : 5;
				// chifres para trás
				if (hx > 14.0 && hx < 28.0 && abs(abs(q.y) - (W * 0.9 + (hx - 14.0) * 0.5)) < 1.3) rank = 4;
				// olhos dourados
				if (abs(hx - 12.0) < 1.5 && abs(abs(q.y) - 5.0) < 1.5) rank = 12;
			}
			if (x > front + 1.0 && rank >= 0 && rank != 12) {
				rank = -1;
			}
			// desfaz no fim
			if (rank >= 0 && u > 0.7 && fm_bayer(cell) < (u - 0.7) * 3.3) rank = -1;
		}
		// estrela da boca
		if (u < 0.35) {
			int st = dr_star(q - vec2(-L * 0.5 + 2.0, 0.0), W * 1.3 * sin(u / 0.35 * 3.14159), 0.0);
			if (st > 0) {
				rank = st == 2 ? 7 : 5;
				alpha = 1.0;
			}
		}
	} else if (mode < 1.5) {
		// Garra: três riscos paralelos que varrem o arco num instante, brancos no fio e cobalto nas bordas, pontas douradas e
		// um eco pontilhado atrás. No bote (z ≥ 10) os riscos são mais longos e deixam faíscas.
		bool rake = par >= 9.5;
		float half_a = par - (rake ? 10.0 : 0.0);
		float R = size_px.x * 0.5 - 16.0;
		float t = (ang + half_a) / max(2.0 * half_a, 0.01);
		float reveal = dr_ease(u / 0.16) * 1.15;
		if (t >= -0.05 && t <= 1.05) {
			for (int k = 0; k < 3; k++) {
				float fk = float(k);
				float rk = R * (0.5 + 0.2 * fk) + (rake ? 4.0 : 0.0);
				float tk = clamp(t, 0.0, 1.0);
				float th = (2.2 + (rake ? 1.0 : 0.0)) * sin(tk * 3.14159) + 0.5;
				float off = (fk - 1.0) * 0.06;
				float dt = t - off;
				if (dt < 0.0 || dt > reveal) continue;
				float d = abs(l - rk - sin(dt * 3.14159) * 3.0);
				if (d < th) {
					float age_k = clamp((reveal - dt) / 0.6, 0.0, 1.0);
					rank = d < th * 0.4 ? (age_k < 0.4 ? 7 : 6) : (age_k < 0.5 ? 5 : 4);
					if (dt > 0.9 || dt < 0.08) rank = 12;
					alpha = 1.0;
				} else if (d < th + 3.0 && fm_bayer(cell) < 0.35 * (1.0 - u)) {
					if (rank < 0) {
						rank = 2;
						alpha = 0.6;
					}
				}
			}
		}
		if (rake && u < 0.5) {
			for (int k = 0; k < 5; k++) {
				float fk = float(k);
				float a = (fm_hash(fk, seed, 1.0) - 0.5) * half_a * 2.0;
				float rr = R * (0.7 + 0.5 * u * fm_hash(fk, seed, 2.0)) + 6.0 * u;
				vec2 c = vec2(cos(a), sin(a)) * rr;
				if (abs(g.x - c.x) < 1.2 && abs(g.y - c.y) < 1.2) rank = 12;
			}
		}
		alpha *= 1.0 - smoothstep(0.6, 1.0, u);
	} else if (mode < 2.5) {
		// Cauda: uma faixa larga de escamas varre o arco (a ponta acesa na frente), com rastro de motas violeta; a volta
		// pela frente (z ≥ 10) é mais fina, com o fio dourado.
		bool back = par >= 9.5;
		float half_a = par - (back ? 10.0 : 0.0);
		float R = size_px.x * 0.5 - 16.0;
		float t = (ang + half_a) / max(2.0 * half_a, 0.01);
		float head = dr_ease(u / 0.3) * 1.25;
		float inner = R * (back ? 0.6 : 0.42);
		float outer = R * 1.0;
		if (t >= 0.0 && t <= 1.0 && t < head && l > inner - 3.0 && l < outer + 3.0) {
			// cauda que afina: grossa na ponta que varre, fina no rastro
			float tail_k = clamp((head - t) / 0.8, 0.0, 1.0);
			float band = (outer - inner) * (1.0 - 0.8 * tail_k);
			float mid = outer - band * 0.5 - (outer - inner) * 0.1 * tail_k;
			float d = abs(l - mid);
			if (d < band * 0.5) {
				float sc = dr_scales(vec2(t * R * 3.2, l - mid), 6.0);
				rank = sc > 0.5 ? (l > mid ? 4 : 3) : (l > mid ? 3 : 2);
				if (d > band * 0.5 - 1.6) rank = l > mid ? (back ? 12 : 5) : 1;
				if (head - t < 0.05) rank = back ? 13 : 6;
				alpha = 1.0;
				if (tail_k > 0.35 && fm_bayer(cell) < (tail_k - 0.35) * 1.6) rank = -1;
			}
		}
		// motas
		for (int k = 0; k < 6; k++) {
			float fk = float(k);
			float tk = fm_hash(fk, seed, 1.0) * min(head, 1.0);
			float a = -half_a + tk * 2.0 * half_a;
			float rr = R * (0.8 + 0.3 * fm_hash(fk, seed, 2.0)) + 14.0 * u;
			vec2 c = vec2(cos(a), sin(a)) * rr - vec2(0.0, 10.0 * u);
			if (abs(g.x - c.x) < 1.2 && abs(g.y - c.y) < 1.2) {
				rank = k % 2 == 0 ? 5 : 3;
				alpha = 1.0;
			}
		}
		alpha *= 1.0 - smoothstep(0.65, 1.0, u);
	} else if (mode < 3.5) {
		// Golpe do Enfado: corte em anel que gira em volta do jogador; com o crescendo fica mais grosso, mais claro e ganha
		// raios magenta; com o par Cauda (z ≥ 10) um segundo fio dourado.
		bool pair = par >= 9.5;
		float k = clamp(par - (pair ? 10.0 : 0.0), 0.0, 1.0);
		float R = size_px.x * 0.5 - 20.0;
		float span = 1.7 + 0.8 * k;
		float a0 = -span * 0.5 + u * 2.4;
		float da = mod(ang - a0 + DR_TAU * 2.0, DR_TAU);
		if (da < span) {
			float t = da / span;
			float th = (2.0 + 3.5 * k) * sin(t * 3.14159) + 0.6;
			float jag = 2.0 * fm_noise(vec2(t * 18.0, seed * 5.0 + u * 6.0));
			float d = abs(l - R + jag);
			if (d < th) {
				int hot = k > 0.66 ? 42 : (k > 0.33 ? 41 : 3);
				rank = d < th * 0.35 ? 7 : (t > 0.75 ? 6 : (d < th * 0.7 ? 5 : hot));
				alpha = 1.0;
			} else if (d < th + 4.0 + 6.0 * k && fm_bayer(cell) < 0.3 + 0.3 * k) {
				rank = k > 0.5 ? 40 : 2;
				alpha = 0.7;
			}
			if (pair && abs(l - R * 0.82) < 1.0 && t > 0.2 && t < 0.9) rank = 12;
		}
		// raios que estalam para fora com a fúria alta
		if (k > 0.4) {
			for (int j = 0; j < 4; j++) {
				float fj = float(j);
				float a = a0 + span * fm_hash(fj, seed, 3.0);
				vec2 dir = vec2(cos(a), sin(a));
				vec2 pa = dir * R;
				vec2 pb = dir * (R + 10.0 + 14.0 * k) + vec2(-dir.y, dir.x) * (fm_hash(fj, seed, 4.0) - 0.5) * 10.0;
				float tt;
				if (fm_seg(g, pa, pb, tt) < 1.0 && u < 0.6) rank = j % 2 == 0 ? 42 : 6;
			}
		}
		alpha *= 1.0 - smoothstep(0.55, 1.0, u);
	} else if (mode < 4.5) {
		// Rugido: três ondas serrilhadas que correm para fora e chevrons de energia (a boca do dragão) em volta.
		float R = size_px.x * 0.5 - 24.0;
		for (int k = 0; k < 3; k++) {
			float fk = float(k);
			float ph = clamp(u * 1.4 - fk * 0.16, 0.0, 1.0);
			if (ph <= 0.0 || ph >= 1.0) continue;
			float rr = R * dr_ease(ph) * 1.05;
			float saw = 2.5 * abs(fract(ang / DR_TAU * 24.0) - 0.5);
			float d = abs(l - rr - saw);
			if (d < 1.4 * (1.0 - ph) + 0.6) {
				rank = ph < 0.25 ? 6 : (ph < 0.6 ? 5 : 3);
				alpha = 1.0 - ph * 0.4;
			}
		}
		for (int j = 0; j < 8; j++) {
			float fj = float(j);
			float a = fj / 8.0 * DR_TAU + seed;
			vec2 dir = vec2(cos(a), sin(a));
			vec2 c = dir * R * (0.35 + 0.6 * dr_ease(u / 0.7));
			vec2 lq = dr_rot(g - c, a);
			if (lq.x < 0.0 && lq.x > -8.0 && abs(abs(lq.y) + lq.x * 0.8) < 1.3 && u < 0.7) rank = j % 2 == 0 ? 6 : 12;
		}
		if (u < 0.2) {
			int st = dr_star(g, 11.0 * sin(u / 0.2 * 3.14159), seed);
			if (st > 0) rank = st == 2 ? 7 : 5;
		}
		alpha *= 1.0 - smoothstep(0.75, 1.0, u);
	} else if (mode < 5.5) {
		// Impacto do Meteoro: clarão branco-ciano, anel violeta que corre, cristais que voam em arco e caem; na fenda (z = 1)
		// um X de rasgos acesos.
		bool rift = par > 0.5;
		float R = size_px.x * 0.5 - 20.0;
		if (u < 0.22) {
			float rr = R * 0.38 * sin(min(u / 0.22, 1.0) * 3.14159);
			if (l < rr) {
				rank = l < rr * 0.5 ? 7 : (l < rr * 0.8 ? 6 : 5);
				alpha = 1.0;
			}
		}
		float front = R * dr_ease(u / 0.5);
		if (abs(l - front) < 1.8 * (1.0 - u) + 0.6 && u > 0.05 && u < 0.7) {
			rank = u < 0.35 ? 5 : 3;
			alpha = 0.9;
		} else if (l < front && l > front - 10.0 && fm_bayer(cell) < 0.4 * (1.0 - u)) {
			if (rank < 0) {
				rank = 2;
				alpha = 0.6;
			}
		}
		for (int i = 0; i < 9; i++) {
			float fi = float(i);
			float a = (fi + fm_hash(fi, seed, 1.0) * 0.6) / 9.0 * DR_TAU;
			float tt = min(u * 1.3, 1.0);
			float far = R * (0.6 + 0.4 * fm_hash(fi, seed, 2.0)) * dr_ease(tt);
			float hop = R * 0.5 * 4.0 * tt * (1.0 - tt);
			vec2 c = vec2(cos(a) * far, sin(a) * far * 0.6 - hop);
			int r = dr_crystal(q - c, 4.5 * (1.0 - 0.4 * u), 2.0, a + u * 6.0);
			if (r >= 0 && u < 0.9) {
				rank = r;
				alpha = 1.0;
			}
		}
		if (rift && u < 0.7) {
			for (int k = 0; k < 2; k++) {
				float a = (k == 0 ? 0.7 : -0.7) + 1.5708;
				vec2 dir = vec2(cos(a), sin(a) * 0.6);
				float al = dot(g, normalize(dir));
				float side = abs(dot(g, vec2(-normalize(dir).y, normalize(dir).x)));
				if (abs(al) < R * 0.9 * dr_ease(u / 0.2) && side < 1.6 * (1.0 - abs(al) / R)) rank = side < 0.8 ? 7 : 12;
			}
		}
		alpha *= 1.0 - smoothstep(0.8, 1.0, u);
	} else if (mode < 6.5) {
		// Fragmento em voo: cristal cobalto com ponta clara e um rastro ciano atrás.
		int r = dr_crystal(q, 6.0, 2.6, 0.0);
		if (r >= 0) rank = r;
		else if (q.x < -4.0 && q.x > -13.0 && abs(q.y) < 1.4 * (1.0 + (q.x + 4.0) / 9.0) + 0.3 && fm_bayer(cell) < 0.8) {
			rank = q.x > -8.0 ? 5 : 3;
			alpha = 0.8;
		}
	} else if (mode < 8.5) {
		// Ramo da Fúria evoluída: um fio de energia serpenteia do raio até o ferido, com a cabeça acesa que corre na frente.
		float L = size_px.x - 12.0;
		float t;
		float d = serpent(q, L, 7.0, 1.2, seed * 6.0 + u * 8.0, t);
		float head = dr_ease(u / 0.3);
		if (t <= head && d < 2.4) {
			rank = d < 1.0 ? 6 : (head - t < 0.15 ? 5 : 3);
			if (head - t < 0.06) rank = 7;
			alpha = 1.0;
			if (u > 0.5 && fm_bayer(cell) < (u - 0.5) * 2.2) rank = -1;
		}
		if (u > 0.25 && u < 0.6) {
			int st = dr_star(q - vec2(L * 0.5, 0.0), 9.0 * sin((u - 0.25) / 0.35 * 3.14159), seed);
			if (st > 0) rank = st == 2 ? 7 : 5;
		}
	} else if (mode < 9.5) {
		// Bote: três vultos do dragão (ovais violeta) e riscos de velocidade de a até b; com a Dança (z = 1), fios dourados.
		bool dance = par > 0.5;
		float L = size_px.x - 30.0;
		float x = q.x + L * 0.5;
		for (int k = 0; k < 3; k++) {
			float fk = float(k);
			float cx = L * (0.25 + 0.3 * fk);
			vec2 e = vec2((x - cx) / 13.0, q.y / 9.0);
			float d = length(e);
			float vis = 1.0 - u * 1.4 + fk * 0.15;
			if (d < 1.0 && vis > 0.0 && fm_bayer(cell) < vis * (0.4 + 0.2 * fk)) {
				rank = d > 0.75 ? 4 : (k == 2 ? 3 : 2);
				alpha = 0.85;
			}
		}
		for (int j = 0; j < 4; j++) {
			float fj = float(j);
			float yy = (fj - 1.5) * 6.0;
			float x0 = L * (0.1 + 0.15 * fm_hash(fj, seed, 1.0)) + L * 0.3 * u;
			if (abs(q.y - yy) < 0.9 && x > x0 && x < L * 0.95 && u < 0.6) rank = dance && j % 2 == 0 ? 12 : 5;
		}
		alpha *= 1.0 - smoothstep(0.6, 1.0, u);
	} else if (mode < 10.5) {
		// Fenda: z 0 o corte ao fechar (linha branca que estala e rasgos que saltam), 1 a fenda que se abre do meio para as
		// pontas, 2 a linha dourada que chama o meteoro (par P2).
		float L = size_px.x - 40.0;
		float t = abs(q.x) / max(L * 0.5, 1.0);
		if (par < 0.5) {
			float th = 3.0 * (1.0 - u) * (1.0 - t * t) + 0.6;
			if (t < 1.0 && abs(q.y) < th) {
				rank = abs(q.y) < th * 0.5 ? 7 : 5;
				alpha = 1.0;
			}
			for (int k = 0; k < 7; k++) {
				float fk = float(k);
				float x = (fm_hash(fk, seed, 1.0) - 0.5) * L;
				float up = (fm_hash(fk, seed, 2.0) > 0.5 ? 1.0 : -1.0);
				float y = up * (4.0 + 18.0 * dr_ease(u));
				int r = dr_crystal(q - vec2(x, y), 3.5 * (1.0 - u), 1.4, up * 1.5708);
				if (r >= 0 && u < 0.8) rank = r;
			}
			alpha *= 1.0 - smoothstep(0.6, 1.0, u);
		} else if (par < 1.5) {
			float reach_t = dr_ease(u / 0.6);
			if (t < reach_t && abs(q.y) < 1.4 + 2.0 * (1.0 - t)) rank = t > reach_t - 0.1 ? 7 : 6;
			if (t < reach_t && abs(q.y) < 6.0 && abs(q.y) > 2.0 && fm_bayer(cell) < 0.3) {
				if (rank < 0) {
					rank = 3;
					alpha = 0.7;
				}
			}
			alpha *= 1.0 - smoothstep(0.8, 1.0, u);
		} else {
			float pulse = 0.5 + 0.5 * sin(u * 25.0);
			if (t < 1.0 && abs(q.y) < 1.2 + pulse) rank = pulse > 0.5 ? 13 : 12;
			if (t < 1.0 && abs(abs(q.y) - 5.0 - 6.0 * u) < 0.8 && fm_bayer(cell) < 0.6) rank = 11;
			alpha = 1.0 - smoothstep(0.7, 1.0, u);
		}
	} else if (mode < 12.5) {
		// Dracoflecha que estoura ao virar: anel ciano e seis pontas de flecha que voam para fora.
		float R = size_px.x * 0.5 - 14.0;
		float front = R * dr_ease(u / 0.45);
		if (abs(l - front) < 2.0 * (1.0 - u) + 0.6) {
			rank = u < 0.3 ? 6 : 4;
			alpha = 1.0;
		}
		for (int k = 0; k < 6; k++) {
			float a = float(k) / 6.0 * DR_TAU + seed * 3.0;
			vec2 c = vec2(cos(a), sin(a)) * front * 0.95;
			vec2 lq = dr_rot(g - c, a);
			if (lq.x < 2.0 && lq.x > -10.0 && abs(lq.y) < (2.0 - lq.x) * 0.45 && u < 0.75) rank = lq.x > -3.0 ? 7 : (abs(lq.y) > (2.0 - lq.x) * 0.3 ? 1 : 5);
		}
		if (u < 0.2 && l < 10.0 * sin(u / 0.2 * 3.14159)) rank = 7;
		alpha *= 1.0 - smoothstep(0.7, 1.0, u);
	} else if (mode < 13.5) {
		// Sopro na boca: o leque de chama de dragão (violeta por fora, cobalto e ciano no miolo) abre da boca para a frente
		// com volutas que correm e se dissolvem.
		float half_a = max(par * 0.5, 0.2);
		vec2 m = q + vec2(size_px.x * 0.5 - 4.0, 0.0);
		float lm = length(m);
		float am = abs(atan(m.y, m.x));
		float reach = (size_px.x - 8.0) * dr_ease(u / 0.35);
		if (lm < reach && am < half_a * (0.5 + 0.5 * min(lm / 30.0, 1.0)) + 0.1) {
			float n = fm_noise(vec2(lm * 0.12 - u * 18.0, am * 4.0 + seed * 5.0));
			float k = lm / max(reach, 1.0);
			float heat = 1.0 - k * 0.9 + 0.35 * n - am / half_a * 0.4 - u * 0.4;
			if (heat > 0.05 && fm_bayer(cell) < 0.95 - k * 0.5) {
				rank = dr_heat(heat);
				alpha = 1.0 - smoothstep(0.7, 1.0, u);
			}
		}
	} else if (mode < 14.5) {
		// Salto do Pulso: arco de energia que sobe e desce de a até b com a cabeça clara; com a Muda (z = 1) solta escamas.
		bool muda = par > 0.5;
		float L = size_px.x - 20.0;
		float x = q.x + L * 0.5;
		float t = clamp(x / max(L, 1.0), 0.0, 1.0);
		float hy = -14.0 * 4.0 * t * (1.0 - t);
		float head = dr_ease(u / 0.35);
		if (x >= 0.0 && x <= L && t <= head && abs(q.y - hy) < 1.8) {
			rank = head - t < 0.1 ? 7 : (muda ? 5 : 4);
			alpha = 1.0;
			if (u > 0.4 && fm_bayer(cell) < (u - 0.4) * 1.8) rank = -1;
		}
		if (muda) {
			for (int k = 0; k < 4; k++) {
				float fk = float(k);
				float tk = 0.2 + 0.2 * fk;
				vec2 c = vec2(-L * 0.5 + L * tk, -14.0 * 4.0 * tk * (1.0 - tk) + 12.0 * u);
				int r = dr_scale(q - c, 3.0, u * 8.0 + fk, abs(cos(u * 12.0 + fk)), true);
				if (r >= 0 && u > tk * 0.5 && u < 0.9) rank = r;
			}
		}
	} else if (mode < 15.5) {
		// Par Cauda + Enfado: chevrons violeta sobem do jogador, um por Ferido (até 4).
		int n = int(clamp(par, 1.0, 4.0) + 0.5);
		for (int k = 0; k < 4; k++) {
			if (k >= n) break;
			float fk = float(k);
			float y0 = 10.0 - 26.0 * dr_ease(u) - fk * 5.0;
			vec2 c = vec2((fk - float(n - 1) * 0.5) * 7.0, y0);
			vec2 d = q - c;
			if (abs(d.y + abs(d.x) * 0.8) < 1.3 && abs(d.x) < 4.0) rank = k == n - 1 ? 42 : 41;
		}
		alpha = 1.0 - smoothstep(0.6, 1.0, u);
	} else if (mode < 16.5) {
		// Par Alma + Enfado: dois anéis dourados que tilintam e se abrem em volta do jogador, com placas de escama.
		for (int k = 0; k < 2; k++) {
			float ph = clamp(u * 1.3 - float(k) * 0.2, 0.0, 1.0);
			float rr = 10.0 + 18.0 * dr_ease(ph);
			if (ph > 0.0 && ph < 1.0 && abs(length(vec2(q.x, q.y * 1.4)) - rr) < 1.2) rank = ph < 0.5 ? 13 : 12;
		}
		for (int k = 0; k < 5; k++) {
			float a = float(k) / 5.0 * DR_TAU + u * 3.0;
			vec2 c = vec2(cos(a), sin(a) * 0.7) * (12.0 + 12.0 * u);
			if (abs(q.x - c.x) + abs(q.y - c.y) < 2.5) rank = 11;
		}
		alpha = 1.0 - smoothstep(0.7, 1.0, u);
	} else if (mode < 17.5) {
		// Par Fúria + Sopro: a brasa tocada pelo raio explode em estrela violeta, anel ciano e chispas.
		float R = size_px.x * 0.5 - 16.0;
		if (u < 0.3) {
			int st = dr_star(g, R * 0.8 * sin(u / 0.3 * 3.14159), seed * 4.0);
			if (st > 0) {
				rank = st == 2 ? 7 : 5;
				alpha = 1.0;
			}
		}
		float front = R * dr_ease(u / 0.5);
		if (rank < 0 && abs(l - front) < 2.0 * (1.0 - u) + 0.6) rank = 4;
		if (rank < 0 && l < front * 0.8 && fm_noise(vec2(g.x * 0.2 + seed * 9.0, g.y * 0.2 - u * 6.0)) > 0.55 + u * 0.4) {
			rank = l < front * 0.4 ? 3 : 2;
			alpha = 0.85;
		}
		for (int k = 0; k < 8; k++) {
			float fk = float(k);
			float a = fk / 8.0 * DR_TAU + fm_hash(fk, seed, 1.0);
			vec2 c = vec2(cos(a), sin(a) * 0.7) * R * 1.1 * dr_ease(u / 0.7) - vec2(0.0, 8.0 * u);
			if (abs(g.x - c.x) < 1.1 && abs(g.y - c.y) < 1.1 && u < 0.85) rank = k % 2 == 0 ? 6 : 41;
		}
		alpha *= 1.0 - smoothstep(0.75, 1.0, u);
	} else if (mode < 30.5) {
		// Acerto pequeno: z 0 pulso (anel e chevron), 1 escama (lascas azuis), 2 flecha (cruz fina), 3 baforada (fumo violeta),
		// 4 fragmento (cristal que se parte).
		int v = int(par + 0.5);
		if (v == 0) {
			float rr = 12.0 * dr_ease(u / 0.6);
			if (abs(l - rr) < 1.6 * (1.0 - u) + 0.5) rank = u < 0.4 ? 6 : 4;
			int st = dr_star(g, 11.0 * sin(min(u / 0.35, 1.0) * 3.14159), 0.785);
			if (st > 0) rank = st == 2 ? 7 : 5;
		} else if (v == 1) {
			for (int k = 0; k < 4; k++) {
				float fk = float(k);
				float a = fk / 4.0 * DR_TAU + seed * 5.0;
				float tt = min(u * 1.3, 1.0);
				vec2 c = vec2(cos(a), sin(a) * 0.6) * 12.0 * dr_ease(tt) - vec2(0.0, 10.0 * tt * (1.0 - tt) * 2.0);
				int r = dr_scale(q - c, 2.6, a + u * 9.0, abs(cos(u * 14.0 + fk)), false);
				if (r >= 0) rank = r;
			}
			if (u < 0.25) {
				int st = dr_star(g, 7.0 * sin(u / 0.25 * 3.14159), seed);
				if (st > 0) rank = st == 2 ? 33 : 32;
			}
		} else if (v == 2) {
			int st = dr_star(g, 14.0 * sin(min(u / 0.4, 1.0) * 3.14159), seed * 2.0);
			if (st > 0) rank = st == 2 ? 7 : 5;
			if (rank < 0 && abs(l - 9.0 * dr_ease(u)) < 0.8 && u < 0.6) rank = 3;
		} else if (v == 3) {
			float n = fm_noise(vec2(g.x * 0.25 + seed * 7.0, g.y * 0.25 + u * 5.0));
			float rr = 5.0 + 9.0 * dr_ease(u);
			if (l < rr * (0.7 + 0.4 * n) && fm_bayer(cell) > u * 0.9) {
				rank = l < rr * 0.4 ? 4 : (n > 0.5 ? 3 : 2);
				alpha = 0.85;
			}
		} else {
			for (int k = 0; k < 5; k++) {
				float fk = float(k);
				float a = fk / 5.0 * DR_TAU + seed * 4.0;
				vec2 c = vec2(cos(a), sin(a)) * 13.0 * dr_ease(u);
				int r = dr_crystal(q - c, 3.2 * (1.0 - 0.5 * u), 1.4, a);
				if (r >= 0) rank = r;
			}
			if (u < 0.3) {
				int st = dr_star(g, 10.0 * sin(u / 0.3 * 3.14159), 0.0);
				if (st > 0) rank = st == 2 ? 7 : 6;
			}
		}
		alpha *= 1.0 - smoothstep(0.7, 1.0, u);
	} else if (mode < 31.5) {
		// Fragmento que explode: estrela branca, anel cobalto e cristais miúdos.
		float R = size_px.x * 0.5 - 12.0;
		if (u < 0.25) {
			int st = dr_star(g, R * 0.9 * sin(u / 0.25 * 3.14159), seed * 3.0);
			if (st > 0) rank = st == 2 ? 7 : 6;
		}
		float front = R * dr_ease(u / 0.5);
		if (rank < 0 && abs(l - front) < 1.2 * (1.0 - u) + 0.5 && u < 0.6) rank = u < 0.3 ? 5 : 3;
		if (rank < 0 && l < front && fm_bayer(cell) < 0.25 * (1.0 - u)) {
			rank = 2;
			alpha = 0.7;
		}
		for (int k = 0; k < 6; k++) {
			float fk = float(k);
			float a = fk / 6.0 * DR_TAU + seed * 5.0;
			vec2 c = vec2(cos(a), sin(a) * 0.7) * front;
			int r = dr_crystal(q - c, 3.0, 1.3, a);
			if (r >= 0 && u < 0.8) rank = r;
		}
		alpha *= 1.0 - smoothstep(0.7, 1.0, u);
	} else if (mode < 32.5) {
		// Par P7: o fragmento desvia da presa da flecha (chevron ciano-dourado que vira de lado).
		vec2 d = dr_rot(q, u * 2.5);
		if (abs(d.y + abs(d.x) * 0.7) < 1.2 && abs(d.x) < 7.0) rank = abs(d.x) < 2.0 ? 13 : 5;
		if (abs(l - 10.0 * dr_ease(u)) < 0.7 && fm_bayer(cell) < 0.6) rank = 12;
		alpha = 1.0 - smoothstep(0.6, 1.0, u);
	} else if (mode < 33.5) {
		// Brasa que nasce: chama pequena sobe e acende.
		float rr = 9.0 * sin(min(u, 1.0) * 3.14159);
		if (l < rr && fm_bayer(cell) < 0.9 - u * 0.5) rank = l < rr * 0.4 ? 6 : (l < rr * 0.75 ? 4 : 2);
		alpha = 1.0;
	} else if (mode < 40.5) {
		// Cratera do Meteoro: chão rachado com veios cobalto acesos que esfriam; na fenda, um X.
		float R = size_px.x * 0.5 - 8.0;
		float cool = clamp(u * 1.3, 0.0, 1.0);
		if (l < R * 0.45) {
			rank = l < R * 0.3 ? 20 : 21;
			alpha = 0.5 * (1.0 - u);
		}
		for (int k = 0; k < 7; k++) {
			float fk = float(k);
			float a = fk / 7.0 * DR_TAU + seed * 5.0;
			float L = R * (0.6 + 0.4 * fm_hash(fk, seed, 1.0));
			vec2 b = vec2(cos(a), sin(a)) * L;
			vec2 m = b * 0.5 + vec2(-b.y, b.x) * 0.2 * (fm_hash(fk, seed, 2.0) - 0.5);
			float t;
			float d = min(fm_seg(g, vec2(0.0), m, t), fm_seg(g, m, b, t));
			if (d < 1.0) {
				rank = cool < 0.3 ? 6 : (cool < 0.6 ? 5 : (cool < 0.85 ? 4 : 2));
				alpha = 1.0 - smoothstep(0.7, 1.0, u);
			}
		}
		if (par > 0.5 && abs(abs(g.x) - abs(g.y)) < 1.2 && l < R) {
			rank = 12;
			alpha = 1.0 - smoothstep(0.5, 1.0, u);
		}
	} else if (mode < 41.5) {
		// Anel do rugido no chão.
		float R = size_px.x * 0.5 - 12.0;
		float front = R * dr_ease(u / 0.6);
		if (abs(l - front) < 2.2 * (1.0 - u) + 0.6 && fract(ang / DR_TAU * 16.0) < 0.7) {
			rank = u < 0.4 ? 5 : 3;
			alpha = 0.8 * (1.0 - u);
		}
	} else if (mode < 50.5) {
		// Ferida: fissura em zigue-zague cobalto sobre o corpo, com o miolo ciano que pulsa, um brilho que corre pelo risco
		// e uma gota de energia que pinga. Discreta: só o risco e a borda escura.
		vec2 p = q - vec2(0.0, 2.0);
		float pulse = 0.5 + 0.5 * sin((u + seed) * 6.2832 * 1.6);
		float best = 99.0;
		float tb = 0.0;
		vec2 pts[5] = vec2[5](vec2(-7.0, -8.0), vec2(-2.0, -3.0), vec2(-4.0, 1.0), vec2(3.0, 5.0), vec2(6.0, 10.0));
		for (int k = 0; k < 4; k++) {
			float t;
			float d = fm_seg(p, pts[k], pts[k + 1], t);
			if (d < best) {
				best = d;
				tb = (float(k) + t) / 4.0;
			}
		}
		if (best < 2.6) {
			rank = 0;
			alpha = 0.75;
		}
		if (best < 1.3) {
			rank = pulse > 0.55 ? 5 : 4;
			alpha = 1.0;
			float run = fract(u * 1.6 + seed);
			if (abs(tb - run) < 0.09) rank = 7;
		}
		float drip = fract(u * 1.6 + seed * 0.5);
		vec2 dc = vec2(6.0, 11.0 + drip * 8.0);
		if (length(p - dc) < 1.2 && drip < 0.8) {
			rank = 5;
			alpha = 1.0 - drip;
		}
	} else if (mode < 60.5) {
		// Brasa flutuante do Sopro evoluído: labareda de dragão em pé, violeta na borda e ciano no miolo, que balança e
		// pisca; apaga nos últimos 20% da vida.
		float t = u;
		float left = par;
		float floor_y = size_px.y * 0.5 - 4.0;
		float bob = 2.0 * sin(t * 4.0 + seed * 9.0);
		vec2 c = vec2(0.0, floor_y - 14.0 + bob);
		vec2 d = q - c;
		float k = clamp(left / 0.2, 0.0, 1.0);
		float H = 15.0 * (0.6 + 0.4 * k);
		float wv = 7.0 * k + 1.5;
		float yn = -d.y / H; // 1 na ponta
		float n = fm_noise(vec2(d.x * 0.3 + seed * 5.0, d.y * 0.25 + t * 9.0));
		float hw = wv * (yn < 0.0 ? sqrt(max(1.0 - yn * yn * 4.0, 0.0)) : max(1.0 - yn, 0.0)) * (0.8 + 0.4 * n);
		if (yn > -0.45 && yn < 1.0 && abs(d.x + sin(yn * 3.0 + t * 7.0) * 1.5 * yn) < hw) {
			float heat = 1.0 - abs(d.x) / max(hw, 0.5) * 0.6 - max(yn, 0.0) * 0.5 + 0.2 * n;
			rank = dr_heat(heat * 0.9);
			alpha = 1.0;
		}
		// sombra/brilho no chão
		vec2 sd = vec2(q.x, (q.y - floor_y) * 2.5);
		if (rank < 0 && length(sd) < 6.0 * k + 1.0) {
			rank = 2;
			alpha = 0.35;
		}
	} else if (mode < 61.5) {
		// Meteoro caindo: bola de energia de dragão (miolo cristal branco-ciano, casca violeta) que desce em diagonal da
		// esquerda com um rastro longo que afina e chispas.
		float floor_y = size_px.y * 0.5 - 10.0;
		float drop = 140.0 * (1.0 - u * u);
		vec2 dir = normalize(vec2(0.35, 1.0));
		vec2 c = vec2(-drop * 0.35 * 0.5, floor_y - 10.0 - drop);
		vec2 d = q - c;
		float R = 9.0;
		float n = fm_noise(vec2(d.x * 0.3 + u * 20.0, d.y * 0.3 + seed * 5.0));
		float ld = length(d);
		if (ld < R * (0.9 + 0.2 * n)) {
			rank = ld < R * 0.35 ? 7 : (ld < R * 0.6 ? 6 : (ld < R * 0.82 ? 5 : 3));
		}
		// rastro para cima e para trás
		float along = -dot(d, dir);
		float side = abs(dot(d, vec2(-dir.y, dir.x)));
		if (rank < 0 && along > 0.0 && along < 70.0 * min(u * 3.0, 1.0)) {
			float hw = R * (1.0 - along / 70.0) * (0.8 + 0.4 * n);
			if (side < hw) {
				float k = along / 70.0;
				rank = side < hw * 0.35 ? (k < 0.3 ? 6 : 4) : (k < 0.5 ? 3 : 2);
				alpha = k > 0.6 ? 0.7 : 1.0;
				if (k > 0.5 && fm_bayer(cell) < (k - 0.5) * 1.6) rank = -1;
			}
		}
		for (int k = 0; k < 4; k++) {
			float fk = float(k);
			float ph = fract(u * 3.0 + fk * 0.25);
			vec2 sc = c - dir * (14.0 + 40.0 * ph) + vec2(-dir.y, dir.x) * (fm_hash(fk, seed, 1.0) - 0.5) * 18.0;
			if (abs(q.x - sc.x) < 1.1 && abs(q.y - sc.y) < 1.1) {
				rank = k % 2 == 0 ? 12 : 5;
				alpha = 1.0 - ph;
			}
		}
	} else if (mode < 62.5) {
		// Alvo do meteoro no chão: anel violeta que se fecha, quatro marcas que giram e sombra que escurece; na fenda, dourado.
		float R = size_px.x * 0.5 - 6.0;
		bool rift = par > 0.5;
		float sh = R * (0.2 + 0.45 * u);
		if (l < sh) {
			rank = 20;
			alpha = 0.18 + 0.3 * u;
		}
		float rr = R * (1.0 - 0.15 * u);
		if (abs(l - rr) < 1.1 && fract(ang / DR_TAU * 10.0 + u * 0.8) < 0.6) {
			rank = rift ? 12 : (g.y < 0.0 ? 5 : 3);
			alpha = 0.5 + 0.45 * u;
		}
		for (int k = 0; k < 4; k++) {
			float a = float(k) * 1.5708 + u * 2.0;
			vec2 c = vec2(cos(a), sin(a)) * rr * 0.62;
			vec2 lq = dr_rot(g - c, a);
			if (abs(lq.x) < 1.0 && abs(lq.y) < 3.0) {
				rank = rift ? 13 : 4;
				alpha = 0.6 + 0.4 * u;
			}
		}
	} else if (mode < 63.5) {
		// Fenda aberta: um rasgo no espaço, vazio preto-violeta com estrelas que piscam, borda branca-ciano e halo cobalto;
		// riscos de puxão correm para a linha. Abre do meio em 0,12 da vida e fecha de uma vez no fim.
		float L = size_px.x - 24.0;
		float t = abs(q.x) / max(L * 0.5, 1.0);
		float open = dr_ease(u / 0.12) * (1.0 - smoothstep(0.85, 1.0, u));
		float reach_t = dr_ease(u / 0.12);
		float jag = 2.0 * fm_noise(vec2(q.x * 0.18 + seed * 13.0, u * 4.0));
		float th = (7.0 + 2.0 * jag) * open * sqrt(max(1.0 - t * t, 0.0));
		float ay = abs(q.y + sin(q.x * 0.09 + seed * 6.0) * 2.0);
		if (t < reach_t) {
			if (ay < th) {
				rank = ay < th - 2.0 ? 20 : 6;
				if (rank == 20) {
					float tw = fm_hash(floor(q.x / 4.0), floor(q.y / 4.0) + floor(u * 8.0), seed);
					if (tw > 0.88) rank = tw > 0.95 ? 7 : 5;
					else if (fm_noise(vec2(q.x * 0.1 - u * 3.0, q.y * 0.3)) > 0.62) rank = 21;
				}
				alpha = 1.0;
			} else if (ay < th + 2.5 * open) {
				rank = 4;
				alpha = 1.0;
			} else if (ay < th + 7.0 && fm_bayer(cell) < 0.4 * open) {
				rank = 2;
				alpha = 0.65;
			}
		}
		// riscos de puxão
		if (rank < 0 && open > 0.3) {
			for (int k = 0; k < 6; k++) {
				float fk = float(k);
				float x = (fm_hash(fk, seed, 1.0) - 0.5) * L * 0.9;
				float sgn = fk < 3.0 ? 1.0 : -1.0;
				float ph = fract(u * 2.5 + fm_hash(fk, seed, 2.0));
				float y = sgn * (size_px.y * 0.5 - 4.0) * (1.0 - ph);
				if (abs(q.x - x) < 0.9 && abs(q.y - y) < 3.0 && abs(q.y) > th + 3.0) {
					rank = 3;
					alpha = 0.6 + 0.4 * ph;
				}
			}
		}
	} else if (mode < 64.5) {
		// Aura do Enfado: chamas de energia em volta do jogador que giram; com o crescendo, magenta e mais altas.
		float k = clamp(par, 0.0, 1.0);
		vec2 p = vec2(q.x, (q.y - 10.0) * 1.4);
		float lp = length(p);
		float ap = atan(p.y, p.x);
		float R = 22.0 + 4.0 * k;
		float n = fm_noise(vec2(ap * 3.0 + u * 6.0, seed * 4.0 + u * 2.0));
		float tongue = R + (6.0 + 10.0 * k) * n * (p.y < 0.0 ? 1.4 : 0.6);
		if (lp > R - 3.0 && lp < tongue) {
			float h = (lp - R + 3.0) / max(tongue - R + 3.0, 1.0);
			rank = h < 0.3 ? (k > 0.6 ? 42 : 5) : (h < 0.65 ? (k > 0.4 ? 41 : 3) : (k > 0.5 ? 40 : 2));
			alpha = 0.85;
			if (fm_bayer(cell) < h * 0.6) rank = -1;
		}
	} else if (mode < 65.5) {
		// Muda: 1 a 3 escamas azuis que orbitam o jogador e cintilam; com 3 brilham em ciano.
		int n = int(clamp(par, 1.0, 3.0) + 0.5);
		bool full = n >= 3;
		for (int k = 0; k < 3; k++) {
			if (k >= n) break;
			float fk = float(k);
			float a = u * 2.2 + fk / 3.0 * DR_TAU;
			vec2 c = vec2(cos(a) * 22.0, sin(a) * 8.0 + 2.0);
			int r = dr_scale(q - c, 2.8, a + 1.5708, abs(cos(u * 3.0 + fk * 1.3)) * 0.8 + 0.2, full);
			if (r >= 0 && (sin(a) > -0.2 || rank < 0)) rank = r;
		}
		if (full && fract(u * 0.9) < 0.12) {
			int st = dr_star(q - vec2(cos(u * 2.2) * 22.0, sin(u * 2.2) * 8.0 - 2.0), 6.0, 0.0);
			if (st > 0) rank = st == 2 ? 7 : 5;
		}
	} else {
		// Cansaço: fôlego cinza-violeta que sai da cabeça em baforadas e uma gota de suor que escorre.
		for (int k = 0; k < 2; k++) {
			float fk = float(k);
			float ph = fract(u * 1.2 + fk * 0.5);
			vec2 c = vec2(6.0 + 6.0 * ph, 4.0 - 10.0 * ph);
			float rr = 2.5 + 3.5 * ph;
			if (length(q - c) < rr && fm_bayer(cell) > ph * 0.8) {
				rank = ph < 0.5 ? 61 : 60;
				alpha = 0.8;
			}
		}
		float dp = fract(u * 0.8);
		vec2 dc = vec2(-7.0, -2.0 + dp * 8.0);
		vec2 dd = q - dc;
		if (length(vec2(dd.x, max(dd.y, 0.0) * 1.2)) < 1.6 && dd.y > -3.0 + abs(dd.x) * 2.0 && dp < 0.85) {
			rank = dd.x < 0.0 ? 33 : 32;
			alpha = 1.0;
		}
	}
	if (rank < 0 || alpha <= 0.01) discard;
	COLOR = vec4(dr_col(rank), alpha);
	COLOR.a *= attack_alpha;
}
