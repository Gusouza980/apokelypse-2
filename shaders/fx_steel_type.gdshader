shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;
global uniform float attack_alpha; // opacidade dos golpes (Configurações)

// Golpes de Aço (plano 2026-12-07-golpes-aco, T6). Desenho do Godot, liso (sem as células de 2 px do web): aço azul-acinzentado e
// prata com reflexo cromado em faixa, brilho frio somado, faíscas de esmeril, engrenagens e placas; o Ímã em azul-elétrico e magenta
// frio com linhas de campo; a Armadura rota com rachaduras e lascas. Alfa pré-multiplicado: o que é luz soma (alfa 0) e o que é corpo
// cobre, na mesma passada. Paleta e peças em steel_common.gdshaderinc. INSTANCE_CUSTOM: x = progresso 0..1 (idade / vida), y = seed,
// z = parâmetro, w = modo. Quads girados têm +x para a frente. Chão: quad = 2 × raio × ST_PAD, achatado 0,8.
// FireFx, ar:
//   0 Garra de Metal: três talhos de aço que varrem o arco (girado na mira; z = meio arco + 10 no 2.º talho, que varre ao contrário);
//     2 × (raio + 16)
//   1 Soco Bala: punho de aço que dispara com rastro e estala na ponta (girado; z = passo + 10 no soco que atordoa); 2 × (raio + 16)
//   2 Canhão de Clarão: feixe branco-frio com anéis cromados correndo e hélice de Ímã (girado; UV.x 0 = boca; z: 1 evoluído);
//     comprimento × largura × 2,4
//   3 clarão de lente (z: 0 boca do canhão, 1 ponta); quad 72
//   4 Soco Meteoro pousando: clarão, riscos de impacto, estilhaços e anel frio (z: 1 esmagou); 2 × (raio + 24)
//   5 Girobola: anel de engrenagem cromada girando na cintura (segue o jogador; z: 1 volta pesada); 2 × raio × 1,2, achatado 0,5
//   6 Espinhos de Aço: espinhos cromados rompem o chão (z: 1 disparou, 0 venceu o tempo); 2 × (raio + 16)
//   7 Cabeçada de Ferro: cunha de aço com rastro cromado e linhas de velocidade (girado de a para b; z: 1 2.ª cabeçada, eco frio);
//     (comprimento + 50) × (largura + 28)
//   8 Corpo Pesado: queda com anel de choque, poeira e lascas (z = lastro 0..1); 2 × (raio + 20)
//   9 estouro da Bomba Ímã: núcleo frio, laços de campo e estilhaços (z: 1 grudada, evoluída); 2 × (raio + 20)
//   10 estilhaços do Tiro Espelhado evoluído: lascas de espelho voando e anel de luz; 2 × (raio + 20)
//   11 esmagar do Soco Meteoro evoluído: linhas de campo que se fecham, implosão e a segunda onda; 2 × (alcance + 20)
//   12 lançamento dos potenciadores (z: 0 Defesa de Ferro, placas que se fecham; 1 Troca de Marcha, engrenagem que engata); quad 84
// FireFx, acertos (camada própria: podem ser dezenas):
//   30 acerto pequeno (z: 0 faísca de metal, 1 reflexo do espelho, 2 atordoado do Soco Bala, 3 Ímã que pega); quad 40
// FireFx, chão:
//   40 cratera do Soco Meteoro (z: 1 esmagou); 41 chão rachado do Corpo Pesado (z = lastro 0..1); 42 onda de choque (quad do raio
//   × 1,6; anel de 1/1,6 a 1); 43 aviso da onda de choque (anel tracejado que carrega)
// FireFx, estados (camada própria: pode haver centenas):
//   50 Ímã e Armadura rota no inimigo (z = Ímã 0..4 + 10 × Armadura rota 0..6): laços de campo em volta do corpo e 4 pontos sobre a
//      cabeça; rachaduras no corpo e lascas; quad 48 × 56, centro 18 px acima dos pés
// AreaSystem, camadas vivas (x = progresso ou relógio):
//   60 punho de aço caindo (x = progresso); quad 56 × 180, chão 10 px acima da base
//   61 mira do punho no chão (x = progresso; z: 1 o alvo tem Ímã); chão
//   62 estrepe armado (x = relógio, y = seed, z = armado 0..1); chão do raio
//   63 trilho do Canhão evoluído (girado; x = relógio, y = vida que sobra 0..1); (comprimento + 24) × (largura + 24)
//   64 canteiro dos Espinhos evoluídos (x = relógio, y = pulso do tique 1..0, z = visível 0..1); chão
//   65 Bomba Ímã grudada (x = progresso); 2 × (puxão + 8)
// SteelAura (nó no jogador, mesmo shader):
//   70 placas da Defesa de Ferro (z = acúmulos 1..6 + 10 na passada da frente); 71 engrenagens da Troca de Marcha (idem); quad 76

#include "res://shaders/steel_common.gdshaderinc"

const float ST_PAD = 1.2;
const float ST_FLAT = 0.8;

varying vec4 fx;
varying vec2 size_px;

void vertex() {
	fx = INSTANCE_CUSTOM;
	size_px = vec2(length(MODEL_MATRIX[0].xy), length(MODEL_MATRIX[1].xy)) * 64.0;
}

void fragment() {
	float u = fx.x;
	float seed = fx.y;
	float par = fx.z;
	float mode = fx.w;
	vec2 S = size_px;
	vec2 q = (UV - 0.5) * S;
	float flat_k = S.x / max(S.y, 1.0);
	float sq = 1.0 / max(flat_k, 0.001);
	vec2 g = vec2(q.x, q.y * flat_k);
	float l = length(g);
	vec4 acc = vec4(0.0);

	if (mode < 0.5) {
		// Garra de Metal: três talhos concêntricos varrem o arco (brilho frio na borda, fio branco, corpo de aço que esfria), com o
		// leque de ar atrás e faíscas nas pontas. O 2.º talho da evoluída varre do outro lado.
		float R = S.x * 0.5 - 16.0;
		bool second = par >= 9.5;
		float hw = clamp(mod(par, 10.0), 0.3, 3.0);
		float sgn = second ? -1.0 : 1.0;
		float a = atan(q.y, q.x) * sgn;
		float sweep = st_ease(u / 0.32);
		float front = -hw + 2.0 * hw * sweep;
		float tail = front - 2.0 * hw * (0.25 + 0.75 * sweep);
		float fade = 1.0 - smoothstep(0.35, 1.0, u);
		float fan = step(tail, a) * step(a, front) * smoothstep(R * 0.35, R * 0.6, l) * (1.0 - smoothstep(R * 0.95, R * 1.05, l));
		st_glow(acc, ST_COLD, fan * 0.13 * fade);
		for (int k = 0; k < 3; k++) {
			float fk = float(k);
			float rk = R * (0.66 + 0.15 * fk) + 3.0 * sin(a * 2.0 + seed * 6.0 + fk);
			float s = clamp((a - tail) / max(front - tail, 0.001), 0.0, 1.0);
			float on = step(tail, a) * step(a, front);
			float tip_k = smoothstep(0.0, 0.35, (front - a) / max(hw, 0.3)) * 0.7 + 0.3;
			float th = (0.6 + 2.8 * s * (1.0 - s * 0.3)) * tip_k * (1.0 - 0.6 * smoothstep(0.3, 1.0, u));
			float d = abs(l - rk);
			st_glow(acc, ST_COLD, exp(-d * d / 18.0) * on * fade * 0.55);
			st_over(acc, ST_INK, st_fill(d - th - 1.0, 1.0) * on * fade * 0.8);
			vec3 c = mix(ST_STEEL, ST_SILVER, s);
			st_over(acc, c, st_fill(d - th, 1.0) * on * fade);
			st_glow(acc, ST_WHITE, st_fill(d - th * 0.35, 0.8) * on * fade * (0.5 + 0.5 * s));
			vec2 tip = vec2(cos(front * sgn), sin(front * sgn)) * rk;
			st_glow(acc, ST_SPARK, st_glint(q - tip, 7.0 * (1.0 - u)) * (1.0 - smoothstep(0.25, 0.5, u)) * 1.2);
		}
	} else if (mode < 1.5) {
		// Soco Bala: o punho de aço dispara do corpo até a ponta com dois ecos frios atrás e riscos de velocidade; na ponta, estrela
		// de impacto e anel. O soco que atordoa (evoluída) tem anel duplo e mais faísca.
		float R = S.x * 0.5 - 16.0;
		bool stun = par >= 9.5;
		float stp = mod(par, 10.0);
		float y0 = (mod(stp, 3.0) - 1.0) * 7.0;
		float go = st_ease(u / 0.22);
		float x = R * (0.22 + 0.62 * go);
		float fade = 1.0 - smoothstep(0.45, 0.85, u);
		for (int k = 0; k < 3; k++) {
			float fk = float(k);
			float yy = y0 + (fk - 1.0) * 5.0;
			float x0 = R * 0.15;
			float m = step(x0, q.x) * step(q.x, x - 6.0);
			float t = clamp((q.x - x0) / max(x - x0, 1.0), 0.0, 1.0);
			st_glow(acc, ST_ICE, clamp(0.8 - abs(q.y - yy), 0.0, 1.0) * m * t * fade * (1.0 - smoothstep(0.2, 0.5, u)) * 0.9);
		}
		for (int k = 1; k < 3; k++) {
			float fk = float(k);
			vec2 gp = q - vec2(x - fk * 9.0 * go, y0);
			float d = st_box(gp - vec2(-1.0, 0.0), vec2(7.0, 6.5), 3.0);
			st_glow(acc, ST_COLD, st_fill(d, 2.0) * (0.35 - 0.12 * fk) * fade);
		}
		st_fist(acc, q - vec2(x, y0), stun ? 1.35 : 1.15, fade);
		float hit_t = smoothstep(0.12, 0.2, u) * (1.0 - smoothstep(0.3, 0.6, u));
		vec2 hp = q - vec2(x + 10.0, y0);
		float rays = max(st_glint(st_rot(hp, 0.4 + seed), 15.0), st_glint(st_rot(hp, 1.19 + seed), 10.0));
		st_glow(acc, vec3(1.0), rays * hit_t * 1.4);
		float rr = 4.0 + 14.0 * st_ease((u - 0.14) / 0.3);
		st_glow(acc, ST_ICE, exp(-pow((length(hp) - rr) / 1.4, 2.0)) * hit_t * 0.9);
		if (stun) {
			st_glow(acc, ST_COLD, exp(-pow((length(hp) - rr * 1.5) / 1.6, 2.0)) * hit_t * 1.1);
			st_glow(acc, ST_SPARK, st_glint(st_rot(hp, 0.785), 22.0) * hit_t);
		}
	} else if (mode < 2.5) {
		// Canhão de Clarão: feixe com miolo branco, corpo gelo e bainha fria; anéis cromados correm da boca para a ponta; hélice de
		// Ímã azul-magenta em volta (mais forte na evoluída); abre nos primeiros 30 px e fecha na ponta.
		bool evo = par > 0.5;
		float X = UV.x * S.x;
		float L = S.x;
		float hw = S.y / 2.4 * 0.5;
		float open = 0.35 + 0.65 * st_ease(X / 30.0);
		float ends = smoothstep(0.0, 14.0, L - X);
		float grow = st_ease(u / 0.1);
		float fade = 1.0 - smoothstep(0.45, 1.0, u);
		float w = hw * open * (0.6 + 0.4 * grow) * (1.0 - 0.5 * smoothstep(0.5, 1.0, u));
		float y = abs(q.y);
		float reach = step(X, L * (0.1 + 0.9 * grow));
		float k = reach * ends * fade;
		st_glow(acc, ST_COLD, exp(-pow(y / (w * 1.1), 2.0)) * k * 0.45);
		st_over(acc, ST_COLD * 0.55, st_fill(y - w * 0.66, 1.5) * k * 0.55);
		st_glow(acc, ST_ICE, st_fill(y - w * 0.6, 1.5) * k * 0.3);
		st_glow(acc, vec3(1.0), st_fill(y - w * 0.24, 1.2) * k * (0.75 + 0.2 * sin(TIME * 60.0 + X * 0.3)));
		float rings = pow(0.5 + 0.5 * sin((X - u * 900.0) * 0.16), 24.0);
		st_glow(acc, ST_SILVER, rings * st_fill(y - w * 1.0, 1.2) * (1.0 - st_fill(y - w * 0.55, 1.5)) * k * 0.6);
		for (int j = 0; j < 2; j++) {
			float ph = float(j) * 3.14159;
			float hy = sin(X * 0.09 - TIME * 26.0 + ph) * w * 1.05;
			float front_side = cos(X * 0.09 - TIME * 26.0 + ph);
			float line = clamp(1.0 - abs(q.y - hy) / (evo ? 1.4 : 0.9), 0.0, 1.0);
			st_glow(acc, j == 0 ? ST_MAG : ST_MAG_PINK, line * k * (evo ? 0.95 : 0.45) * (0.55 + 0.45 * front_side));
		}
		float spk = st_hash(vec2(floor(X / 18.0), floor(TIME * 20.0) + seed * 50.0));
		vec2 sp = vec2(mod(X, 18.0) - 9.0, y - w * (0.9 + 0.3 * spk));
		st_glow(acc, ST_WHITE, st_glint(sp, 4.0) * step(0.6, spk) * k * 0.8);
	} else if (mode < 3.5) {
		// Clarão de lente: miolo, estrela de oito raios, anel e dois fantasmas hexagonais da lente. Na ponta, menor, com faíscas.
		bool tip = par > 0.5;
		float fade = 1.0 - smoothstep(0.1, 1.0, u);
		float sc = tip ? 0.6 : 1.0;
		float lq = length(q);
		st_glow(acc, ST_ICE, exp(-lq * lq / (90.0 * sc)) * fade * 1.4);
		float rays = max(st_glint(q, 34.0 * sc * (1.0 - 0.3 * u)), st_glint(st_rot(q, 0.785), 20.0 * sc));
		st_glow(acc, vec3(1.0), rays * fade * 1.2);
		st_glow(acc, ST_COLD, exp(-pow((lq - 6.0 - 22.0 * sc * st_ease(u / 0.6)) / 1.6, 2.0)) * fade * 0.8);
		if (!tip) {
			for (int k = 0; k < 2; k++) {
				vec2 c = vec2(-10.0 - 9.0 * float(k), 7.0 + 5.0 * float(k));
				vec2 h = abs(q - c);
				float hex = max(h.x * 0.866 + h.y * 0.5, h.y) - (3.5 - float(k));
				st_glow(acc, k == 0 ? ST_COLD : ST_MAG, st_fill(hex, 1.2) * fade * 0.35);
			}
		} else {
			for (int k = 0; k < 5; k++) {
				float a = seed * 6.28 + float(k) * 1.257;
				vec2 b = vec2(cos(a), sin(a)) * (4.0 + 18.0 * st_ease(u / 0.5));
				st_glow(acc, ST_SPARK, st_streak(q, b * 0.6, b, 0.7) * fade);
			}
		}
	} else if (mode < 4.5) {
		// Soco Meteoro pousando: clarão, estrela de impacto, riscos que saem do centro, estilhaços de aço que voam em arco e o anel
		// frio que corre no chão. Esmagando (evoluída), o anel e os riscos puxam para o azul-magenta do Ímã.
		float R = S.x * 0.5 - 24.0;
		bool crush = par > 0.5;
		float fade = 1.0 - smoothstep(0.3, 1.0, u);
		vec2 gq = vec2(q.x, (q.y - 8.0) * 1.25);
		float lg = length(gq);
		float flash = 1.0 - smoothstep(0.0, 0.18, u);
		st_glow(acc, vec3(1.0), (1.0 - smoothstep(0.0, R * (0.25 + 0.5 * st_ease(u / 0.12)), lg)) * flash * 1.2);
		float rays = max(st_glint(q - vec2(0.0, 4.0), R * 1.1 * (1.0 - 0.5 * u)), st_glint(st_rot(q - vec2(0.0, 4.0), 0.785), R * 0.6));
		st_glow(acc, ST_ICE, rays * (1.0 - smoothstep(0.1, 0.5, u)) * 1.1);
		float rr = R * (0.2 + 0.9 * st_ease(u / 0.45));
		vec3 ring_c = crush ? ST_MAG : ST_COLD;
		st_glow(acc, ring_c, exp(-pow((lg - rr) / 3.0, 2.0)) * fade * 1.1);
		st_glow(acc, ST_WHITE, exp(-pow((lg - rr * 0.94) / 1.2, 2.0)) * fade * 0.7);
		float an = atan(gq.y, gq.x);
		float spokes = pow(0.5 + 0.5 * cos(an * 9.0 + seed * 20.0), 18.0);
		float band = smoothstep(R * 0.1, R * 0.25, lg) * (1.0 - smoothstep(rr * 0.6, rr * 1.05, lg));
		st_glow(acc, crush ? ST_MAG_PINK : ST_SILVER, spokes * band * (1.0 - smoothstep(0.15, 0.6, u)) * 1.2);
		for (int k = 0; k < 7; k++) {
			float fk = float(k);
			float a = seed * 6.28 + fk * 0.897 + st_hash(vec2(fk, seed)) * 0.5;
			float sp = R * (0.7 + 0.5 * st_hash(vec2(fk + 3.0, seed)));
			float t = st_ease(u / 0.7);
			vec2 c = vec2(cos(a) * sp * t, sin(a) * sp * t * 0.8 + 8.0 - 60.0 * t * (1.0 - t) * (0.6 + 0.4 * st_hash(vec2(fk, 9.0))));
			vec2 p = st_rot(q - c, u * 14.0 + fk);
			float d = st_spike(p + vec2(2.0, 0.0), 6.0, 2.4);
			float show = 1.0 - smoothstep(0.6, 1.0, u);
			st_over(acc, ST_INK, st_fill(d - 0.8, 1.0) * show);
			st_over(acc, mix(ST_STEEL, ST_SILVER, step(0.0, p.y)), st_fill(d, 1.0) * show);
		}
	} else if (mode < 5.5) {
		// Girobola: anel de engrenagem cromada (16 dentes) que gira em volta da cintura, com borrão de giro, faixa de reflexo que corre
		// e faíscas que saem pela tangente. Volta pesada: anel mais grosso e escuro, anel de choque na borda e faíscas maiores.
		bool heavy = par > 0.5;
		float R = S.x * 0.5 / ST_PAD;
		float rot = u * (heavy ? 5.0 : 7.0) + seed * 6.28;
		float a = atan(g.y, g.x);
		float show = smoothstep(0.0, 0.12, u) * (1.0 - smoothstep(0.6, 1.0, u));
		float inner = R * (heavy ? 0.7 : 0.78);
		float teeth = 0.5 + 0.5 * cos((a - rot) * 16.0);
		teeth = mix(teeth, 0.5, 0.35);
		float outer = R * (0.95 + (heavy ? 0.08 : 0.06) * smoothstep(0.35, 0.65, teeth));
		float d = max(l - outer, inner - l);
		float depth = sin(a);
		float t = (l - (inner + outer) * 0.5) / max(outer - inner, 1.0) * 1.6 + depth * 0.4;
		vec3 c = st_chrome(t);
		c = mix(c, c * 0.62, 0.5 - 0.5 * depth);
		if (heavy) c = mix(c, ST_DARK, 0.25);
		st_glow(acc, ST_COLD, exp(-pow((l - R * 0.88) / (R * 0.18), 2.0)) * show * 0.35);
		st_over(acc, ST_INK, st_fill(d - 1.2, 1.0) * show);
		st_over(acc, c, st_fill(d, 1.0) * show);
		float sweep = pow(0.5 + 0.5 * cos(a - rot * 1.4), 24.0);
		st_glow(acc, ST_WHITE, sweep * st_fill(d, 1.0) * show * 0.9);
		st_glow(acc, ST_ICE, pow(0.5 + 0.5 * cos(a - rot * 1.4 + 0.5), 6.0) * exp(-pow((l - R * 1.02) / 2.5, 2.0)) * show * 0.7);
		for (int k = 0; k < 4; k++) {
			float ka = rot * 1.4 + float(k) * 1.571;
			vec2 b = vec2(cos(ka), sin(ka)) * outer;
			vec2 tg = vec2(-sin(ka), cos(ka));
			vec2 bp = vec2(b.x, b.y * sq);
			vec2 e = bp + vec2(tg.x, tg.y * sq) * (heavy ? 16.0 : 10.0);
			st_glow(acc, ST_SPARK, st_streak(q, bp, e, heavy ? 1.0 : 0.7) * show * 1.2);
		}
		if (heavy) {
			float rr = R * (0.95 + 0.25 * st_ease(u / 0.6));
			st_glow(acc, ST_ICE, exp(-pow((l - rr) / 2.0, 2.0)) * (1.0 - smoothstep(0.3, 1.0, u)) * 0.9);
		}
	} else if (mode < 6.5) {
		// Espinhos de Aço: dez espinhos cromados rompem o chão em volta e recolhem; anel frio no chão e poeira. Sem disparar (tempo),
		// menores e apagados.
		bool trig = par > 0.5;
		float R = S.x * 0.5 - 16.0;
		float k = trig ? 1.0 : 0.6;
		float fade = 1.0 - smoothstep(0.55, 1.0, u);
		vec2 gq = vec2(q.x, (q.y - 8.0) * 1.25);
		float lg = length(gq);
		float rr = R * st_ease(u / 0.3);
		st_glow(acc, ST_COLD, exp(-pow((lg - rr) / 2.5, 2.0)) * fade * 0.8 * k);
		st_over(acc, ST_DUST, (1.0 - smoothstep(R * 0.2, R, lg)) * st_noise(gq * 0.12 + seed * 9.0) * 0.25 * fade * k);
		for (int j = 0; j < 10; j++) {
			float fj = float(j);
			float h1 = st_hash(vec2(fj, seed * 13.0));
			float h2 = st_hash(vec2(fj + 5.0, seed * 7.0));
			float a = fj * 0.628 + h1 * 0.5;
			float rk = R * (0.3 + 0.62 * h2);
			vec2 base = vec2(cos(a) * rk, sin(a) * rk * 0.8 + 8.0);
			float up = st_ease((u - h1 * 0.08) / 0.12) * (1.0 - smoothstep(0.5, 0.95, u));
			float H = (11.0 + 9.0 * h2) * up * k;
			if (H < 0.5) continue;
			float tilt = -1.5708 + cos(a) * 0.35;
			vec2 p = st_rot(q - base, -tilt);
			float d = st_spike(p, H, 3.2 * k);
			vec3 c = mix(ST_LIGHT, ST_DARK, step(0.0, p.y));
			c = mix(c, ST_WHITE, st_fill(abs(p.y + 0.6) - 0.5, 0.8) * 0.6);
			st_over(acc, ST_INK, st_fill(d - 0.8, 1.0) * fade);
			st_over(acc, c, st_fill(d, 1.0) * fade);
			st_glow(acc, ST_WHITE, st_glint(p - vec2(H, 0.0), 4.0) * up * (1.0 - smoothstep(0.1, 0.35, u)));
		}
	} else if (mode < 7.5) {
		// Cabeçada de Ferro: rastro cromado que afina para trás, linhas de velocidade, a cunha de aço na frente e o estalo do impacto. A
		// 2.ª cabeçada (evoluída) é um eco frio translúcido que passa pelo mesmo traço.
		bool second = par > 0.5;
		float L = S.x - 50.0;
		float W = S.y - 28.0;
		float xf = L * 0.5;
		float x0 = -L * 0.5;
		float fade = 1.0 - smoothstep(0.4, 1.0, u);
		float run = st_ease(u / 0.18);
		float head = x0 + (xf - x0) * run;
		float t = clamp((q.x - x0) / max(head - x0, 1.0), 0.0, 1.0);
		float m = step(x0, q.x) * (1.0 - smoothstep(head - 4.0, head + 6.0, q.x));
		float hw = W * 0.5 * (0.25 + 0.75 * t) * (1.0 - smoothstep(head - 18.0, head + 4.0, q.x) * 0.7);
		vec3 trail = second ? ST_COLD : ST_SILVER;
		st_glow(acc, ST_COLD, exp(-pow(q.y / max(hw * 1.3, 1.0), 2.0)) * m * t * fade * 0.6);
		st_over(acc, trail * (second ? 0.8 : 1.0), st_fill(abs(q.y) - hw * 0.45, 1.5) * m * t * t * fade * (second ? 0.35 : 0.55));
		for (int k = 0; k < 5; k++) {
			float fk = float(k);
			float yy = (st_hash(vec2(fk, seed * 3.0)) - 0.5) * W * 1.2;
			float len_ = 18.0 + 22.0 * st_hash(vec2(fk + 4.0, seed));
			float xs = head - 16.0 - fk * 11.0 - u * 60.0;
			float on = step(xs - len_, q.x) * step(q.x, xs);
			st_glow(acc, ST_ICE, clamp(0.7 - abs(q.y - yy), 0.0, 1.0) * on * fade * 0.8);
		}
		vec2 hp = q - vec2(head + 12.0, 0.0);
		float wedge = max(abs(hp.y) * 1.1 + hp.x - 4.0, -hp.x - 10.0);
		wedge = max(wedge, abs(hp.y) - W * 0.3);
		float wa = (1.0 - smoothstep(0.35, 0.7, u)) * (second ? 0.55 : 1.0);
		vec3 wc = mix(ST_LIGHT, ST_DARK, 0.5 + 0.5 * clamp(hp.y / (W * 0.3), -1.0, 1.0));
		wc = mix(wc, ST_WHITE, exp(-pow(hp.y / (W * 0.3) + 0.4, 2.0) * 20.0) * 0.8);
		if (second) wc = mix(wc, ST_COLD, 0.5);
		st_over(acc, ST_INK, st_fill(wedge - 1.2, 1.0) * wa);
		st_over(acc, wc, st_fill(wedge, 1.0) * wa);
				float hit_t = smoothstep(0.12, 0.2, u) * (1.0 - smoothstep(0.3, 0.7, u));
		vec2 ip = q - vec2(xf + 6.0, 0.0);
		st_glow(acc, vec3(1.0), max(st_glint(ip, W * 0.9), st_glint(st_rot(ip, 0.785), W * 0.5)) * hit_t * 1.2);
		st_glow(acc, second ? ST_COLD : ST_ICE, exp(-pow((length(ip) - 4.0 - W * 0.6 * st_ease((u - 0.15) / 0.35)) / 1.5, 2.0)) * hit_t);
	} else if (mode < 8.5) {
		// Corpo Pesado: a queda levanta um anel de choque no chão, uma coroa de poeira que sobe e lascas de pedra; com o lastro (z),
		// mais alto e mais largo.
		float R = S.x * 0.5 - 20.0;
		float k = clamp(par, 0.0, 1.0);
		float fade = 1.0 - smoothstep(0.35, 1.0, u);
		vec2 gq = vec2(q.x, (q.y - 10.0) * 1.25);
		float lg = length(gq);
		float flash = 1.0 - smoothstep(0.0, 0.15, u);
		st_glow(acc, ST_ICE, (1.0 - smoothstep(0.0, R * 0.35, lg)) * flash * 0.5);
		float rr = R * (0.25 + 0.8 * st_ease(u / 0.4));
		st_glow(acc, ST_COLD, exp(-pow((lg - rr) / 3.0, 2.0)) * fade * 0.9);
		st_glow(acc, ST_WHITE, exp(-pow((lg - rr) / 1.2, 2.0)) * fade * 0.6);
		float an = atan(gq.y, gq.x);
		float puff = st_noise(vec2(an * 3.0 + seed * 10.0, u * 3.0)) * 0.6 + 0.4;
		float rise = (8.0 + 10.0 * k) * st_ease(u / 0.5) * puff;
		vec2 dq = vec2(gq.x, gq.y + rise * smoothstep(0.0, 1.0, -gq.y / max(rr, 1.0) * 0.5 + 0.5));
		float dl = length(dq);
		float dust = exp(-pow((dl - rr * 0.92) / (5.0 + 5.0 * k), 2.0)) * (0.5 + 0.5 * st_noise(dq * 0.15 + seed * 4.0));
		st_over(acc, mix(ST_DUST * 0.7, ST_DUST, st_noise(dq * 0.2)), dust * fade * (0.55 + 0.25 * k));
		for (int j = 0; j < 6; j++) {
			float fj = float(j);
			float a = seed * 6.28 + fj * 1.047;
			float t = st_ease(u / 0.8);
			vec2 c = vec2(cos(a) * R * 0.8 * t, sin(a) * R * 0.6 * t + 10.0 - (40.0 + 30.0 * k) * t * (1.0 - t));
			float d = st_box(st_rot(q - c, u * 9.0 + fj), vec2(2.4, 1.8), 0.6);
			st_over(acc, ST_DARK, st_fill(d, 1.0) * (1.0 - smoothstep(0.7, 1.0, u)));
		}
	} else if (mode < 9.5) {
		// Estouro da Bomba Ímã: núcleo frio que apaga, três laços de campo azul-magenta que se abrem girando, anel e estilhaços.
		bool evo = par > 0.5;
		float R = S.x * 0.5 - 20.0;
		float fade = 1.0 - smoothstep(0.3, 1.0, u);
		float lq = length(q);
		st_glow(acc, vec3(1.0), (1.0 - smoothstep(0.0, R * (0.25 + 0.3 * st_ease(u / 0.1)), lq)) * (1.0 - smoothstep(0.0, 0.25, u)) * 1.3);
		st_glow(acc, ST_MAG, exp(-lq * lq / (R * R * 0.5)) * fade * 0.5);
		for (int k = 0; k < 3; k++) {
			float fk = float(k);
			vec2 lp = st_rot(q, fk * 1.047 + u * 2.0 + seed * 3.0);
			float sc = R * (0.35 + 0.75 * st_ease(u / 0.5));
			float e = length(lp * vec2(1.0, 2.4)) - sc;
			st_glow(acc, k == 1 ? ST_MAG_PINK : ST_MAG, exp(-e * e / 3.0) * fade * (evo ? 1.2 : 0.9));
		}
		float rr = R * st_ease(u / 0.4);
		st_glow(acc, ST_ICE, exp(-pow((lq - rr) / 2.0, 2.0)) * fade * 0.8);
		for (int k = 0; k < 8; k++) {
			float fk = float(k);
			float a = seed * 6.28 + fk * 0.785;
			vec2 c = vec2(cos(a), sin(a)) * R * 0.95 * st_ease(u / 0.6);
			vec2 p = st_rot(q - c, a);
			float d = st_spike(p + vec2(2.5, 0.0), 6.0, 1.8);
			st_over(acc, mix(ST_STEEL, ST_SILVER, step(0.0, p.y)), st_fill(d, 1.0) * (1.0 - smoothstep(0.5, 0.9, u)));
		}
	} else if (mode < 10.5) {
		// Estilhaços do espelho: oito lascas triangulares cromadas voam girando, cada uma com um reflexo; anel de luz.
		float R = S.x * 0.5 - 20.0;
		float fade = 1.0 - smoothstep(0.4, 1.0, u);
		float lq = length(q);
		st_glow(acc, ST_ICE, exp(-pow((lq - R * st_ease(u / 0.35)) / 2.0, 2.0)) * fade);
		st_glow(acc, vec3(1.0), st_glint(q, 18.0 * (1.0 - u)) * (1.0 - smoothstep(0.0, 0.3, u)) * 1.4);
		for (int k = 0; k < 8; k++) {
			float fk = float(k);
			float a = seed * 6.28 + fk * 0.785 + st_hash(vec2(fk, seed)) * 0.3;
			vec2 c = vec2(cos(a), sin(a)) * R * (0.15 + 0.95 * st_ease(u / 0.5));
			vec2 p = st_rot(q - c, a + u * (8.0 + 6.0 * st_hash(vec2(fk + 2.0, seed))));
			float d = st_spike(p + vec2(3.0, 0.0), 7.5, 3.0);
			float flip = 0.5 + 0.5 * sin(u * 30.0 + fk * 2.0);
			vec3 c2 = mix(ST_STEEL, ST_WHITE, flip);
			st_over(acc, ST_INK, st_fill(d - 0.8, 1.0) * fade);
			st_over(acc, mix(c2, ST_ICE, step(0.0, p.y) * 0.4), st_fill(d, 1.0) * fade);
			st_glow(acc, ST_WHITE, st_glint(q - c, 5.0) * pow(flip, 4.0) * fade);
		}
	} else if (mode < 11.5) {
		// Esmagar: linhas de campo que correm do anel para o centro, o anel que se fecha (os marcados vêm junto), a implosão e a segunda
		// onda de aço.
		float R = S.x * 0.5 - 20.0;
		vec2 gq = vec2(q.x, (q.y - 6.0) * 1.25);
		float lg = length(gq);
		float an = atan(gq.y, gq.x);
		float pullu = clamp(u / 0.45, 0.0, 1.0);
		float rr = R * (1.0 - 0.85 * st_ease(pullu));
		float pre = 1.0 - smoothstep(0.4, 0.5, u);
		st_glow(acc, ST_MAG, exp(-pow((lg - rr) / 2.2, 2.0)) * pre * 1.1);
		float lines = pow(0.5 + 0.5 * cos(an * 12.0 + seed * 9.0), 30.0);
		float dash = step(0.5, fract(lg / 14.0 + u * 4.0));
		st_glow(acc, ST_MAG_PINK, lines * dash * step(rr * 0.2, lg) * step(lg, rr * 1.15) * pre * 0.9);
		float boom = smoothstep(0.42, 0.5, u) * (1.0 - smoothstep(0.55, 0.75, u));
		st_glow(acc, vec3(1.0), (1.0 - smoothstep(0.0, R * 0.3, lg)) * boom * 1.3);
		st_glow(acc, ST_MAG, st_glint(q, R * 0.7) * boom);
		float w2 = clamp((u - 0.5) / 0.5, 0.0, 1.0);
		float r2 = R * 0.7 * st_ease(w2);
		float f2 = step(0.5, u) * (1.0 - smoothstep(0.75, 1.0, u));
		st_glow(acc, ST_ICE, exp(-pow((lg - r2) / 2.6, 2.0)) * f2 * 1.1);
		st_glow(acc, ST_MAG_PINK, exp(-pow((lg - r2 * 0.9) / 1.4, 2.0)) * f2 * 0.6);
	} else if (mode < 12.5) {
		// Lançamento dos potenciadores. Defesa de Ferro: quatro placas de aço se fecham sobre o corpo com um anel de estalo. Troca de
		// Marcha: uma engrenagem acelera e engata, com faíscas.
		bool gear = par > 0.5;
		float fade = 1.0 - smoothstep(0.4, 1.0, u);
		float lq = length(q);
		if (!gear) {
			// Defesa de Ferro: a casca fria se fecha em volta do corpo e dois reflexos correm pelas placas.
			vec2 e = q / vec2(22.0, 28.0);
			float el = length(e);
			float close = 1.0 + 0.5 * (1.0 - st_ease(u / 0.3));
			st_glow(acc, ST_COLD, exp(-pow((el - close) * 14.0, 2.0)) * fade * 0.8);
			st_glow(acc, ST_ICE, exp(-pow((el - close) * 30.0, 2.0)) * fade * 0.6);
			for (int k = 0; k < 2; k++) {
				float a = u * 5.0 + float(k) * 3.14159;
				vec2 c = vec2(cos(a) * 22.0, sin(a) * 9.0) * close;
				st_glow(acc, vec3(1.0), st_glint(q - c, 8.0) * fade);
			}
		} else {
			// Troca de Marcha: uma engrenagem pequena engata sobre a cabeça e solta duas faíscas.
			vec2 c = q - vec2(0.0, -30.0);
			float spin = u * 9.0 + u * u * 10.0;
			float d = st_gear(st_rot(c, spin), 6.0, 8.0, 1.8, 2.0);
			st_over(acc, ST_INK, st_fill(d - 1.0, 1.0) * fade);
			st_over(acc, mix(ST_LIGHT, ST_DARK, 0.5 + 0.5 * clamp(c.y / 7.0, -1.0, 1.0)), st_fill(d, 1.0) * fade);
			float click = smoothstep(0.3, 0.35, u) * (1.0 - smoothstep(0.4, 0.7, u));
			st_glow(acc, ST_COLD, exp(-pow((length(c) - 9.0 - 8.0 * st_ease((u - 0.32) / 0.4)) / 1.2, 2.0)) * click);
			for (int k = 0; k < 2; k++) {
				float a = spin + float(k) * 3.14159;
				vec2 b = vec2(cos(a), sin(a)) * 8.0;
				st_glow(acc, ST_SPARK, st_streak(c, b, b + vec2(-sin(a), cos(a)) * 7.0, 0.6) * click * 1.2);
			}
		}
	} else if (mode < 35.0) {
		// Acertos pequenos.
		float v = floor(par + 0.5);
		float fade = 1.0 - smoothstep(0.3, 1.0, u);
		if (v < 0.5) {
			// faísca de metal: estrela branca e riscos de esmeril
			st_glow(acc, vec3(1.0), st_glint(st_rot(q, seed * 3.0), 12.0 * (1.0 - u * 0.6)) * fade * 1.3);
			for (int k = 0; k < 5; k++) {
				float a = seed * 6.28 + float(k) * 1.257;
				vec2 b = vec2(cos(a), sin(a)) * (5.0 + 14.0 * st_ease(u / 0.6));
				st_glow(acc, ST_SPARK, st_streak(q, b * 0.55, b, 0.6) * fade * 1.2);
			}
		} else if (v < 1.5) {
			// reflexo do espelho: hexágono de luz e estrela fria
			vec2 h = abs(st_rot(q, seed));
			float hex = max(h.x * 0.866 + h.y * 0.5, h.y) - (3.0 + 8.0 * st_ease(u / 0.4));
			st_glow(acc, ST_ICE, exp(-hex * hex / 2.0) * fade * 1.2);
			st_glow(acc, vec3(1.0), st_glint(q, 13.0 * (1.0 - u * 0.5)) * fade * 1.3);
		} else if (v < 2.5) {
			// atordoado pelo Soco Bala: engrenagenzinha girando e duas faíscas em volta, sobre a cabeça
			float show = smoothstep(0.0, 0.12, u) * (1.0 - smoothstep(0.75, 1.0, u));
			vec2 c = q - vec2(0.0, -6.0);
			float d = st_gear(st_rot(c, u * 9.0), 4.5, 7.0, 1.6, 1.6);
			st_over(acc, ST_INK, st_fill(d - 0.9, 1.0) * show);
			st_over(acc, st_chrome(c.y / 6.0 - 0.2), st_fill(d, 1.0) * show);
			for (int k = 0; k < 2; k++) {
				float a = u * 12.0 + float(k) * 3.14159;
				vec2 p = c - vec2(cos(a) * 11.0, sin(a) * 3.5);
				st_glow(acc, ST_ICE, st_glint(p, 5.0) * show * 1.2);
			}
		} else {
			// Ímã que pega: anel azul-magenta que fecha e duas linhas de campo
			float lq = length(q);
			float rr = 16.0 - 10.0 * st_ease(u / 0.5);
			st_glow(acc, ST_MAG, exp(-pow((lq - rr) / 1.3, 2.0)) * fade * 1.2);
			vec2 e1 = q * vec2(1.0, 2.2);
			st_glow(acc, ST_MAG_PINK, exp(-pow((length(e1) - rr * 0.8) / 1.0, 2.0)) * fade * 0.6);
		}
	} else if (mode < 40.5) {
		// Cratera do Soco Meteoro: amassado escuro com borda clara do lado da luz, rachaduras em raio e brilho frio que apaga (esmagou:
		// as rachaduras brilham em magenta).
		float R = S.x * 0.5 / ST_PAD;
		bool crush = par > 0.5;
		float fade = 1.0 - smoothstep(0.5, 1.0, u);
		float an = atan(g.y, g.x);
		float rim = R * 0.62 * (1.0 + 0.06 * sin(an * 7.0 + seed * 20.0));
		st_over(acc, ST_INK, (1.0 - smoothstep(rim * 0.5, rim, l)) * 0.35 * fade);
		float lit = clamp(-g.y / max(l, 1.0), -1.0, 1.0);
		st_over(acc, mix(ST_DARK, ST_LIGHT, 0.5 + 0.5 * lit), exp(-pow((l - rim) / 2.2, 2.0)) * 0.5 * fade);
		float crack = 0.0;
		for (int k = 0; k < 6; k++) {
			float fk = float(k);
			float a = seed * 6.28 + fk * 1.047 + (st_hash(vec2(fk, seed)) - 0.5) * 0.6;
			vec2 dir = vec2(cos(a), sin(a));
			float along = dot(g, dir);
			float side = dot(g, vec2(-dir.y, dir.x)) + sin(along * 0.4 + fk) * 2.0;
			float len_ = R * (0.75 + 0.3 * st_hash(vec2(fk + 7.0, seed)));
			crack = max(crack, clamp(1.0 - abs(side) / 0.9, 0.0, 1.0) * step(rim * 0.7, along) * step(along, len_) * (1.0 - along / len_));
		}
		st_over(acc, ST_INK, crack * 0.7 * fade);
		st_glow(acc, crush ? ST_MAG_PINK : ST_COLD, crack * (1.0 - smoothstep(0.0, 0.6, u)) * 0.8);
	} else if (mode < 41.5) {
		// Chão rachado do Corpo Pesado: anel de fenda, rachaduras em raio que se ramificam e lajes que levantam; poeira assentando.
		float R = S.x * 0.5 / ST_PAD;
		float k = clamp(par, 0.0, 1.0);
		float fade = 1.0 - smoothstep(0.55, 1.0, u);
		float an = atan(g.y, g.x);
		st_over(acc, ST_DUST * 0.6, (1.0 - smoothstep(R * 0.3, R, l)) * st_noise(g * 0.08 + seed * 5.0) * 0.3 * fade);
		float rc = R * (0.55 + 0.05 * sin(an * 5.0 + seed * 9.0));
		float ring = clamp(1.0 - abs(l - rc) / 1.0, 0.0, 1.0);
		float crack = ring;
		for (int j = 0; j < 9; j++) {
			float fj = float(j);
			float a = seed * 6.28 + fj * 0.698 + (st_hash(vec2(fj, seed)) - 0.5) * 0.4;
			vec2 dir = vec2(cos(a), sin(a));
			float along = dot(g, dir);
			float side = dot(g, vec2(-dir.y, dir.x)) + sin(along * 0.35 + fj * 2.0) * 2.5;
			float len_ = R * (0.7 + 0.25 * st_hash(vec2(fj + 3.0, seed)) + 0.15 * k);
			crack = max(crack, clamp(1.1 - abs(side) / (1.0 + 0.6 * (1.0 - along / len_)), 0.0, 1.0) * step(R * 0.12, along) * step(along, len_));
		}
		st_over(acc, ST_INK, crack * 0.75 * fade);
		st_glow(acc, ST_COLD, crack * (1.0 - smoothstep(0.0, 0.18, u)) * 0.35);
		float slab = step(0.72, st_noise(g * 0.07 + seed * 11.0)) * (1.0 - smoothstep(rc * 0.9, rc, l));
		st_over(acc, ST_LIGHT * 0.8, slab * 0.25 * fade);
	} else if (mode < 42.5) {
		// Onda de choque do Corpo Pesado evoluído: o chão levanta num anel que corre de dentro (raio do golpe) até a borda (1,6 ×),
		// com crista fria, poeira e lascas.
		float R = S.x * 0.5 / ST_PAD;
		float fade = 1.0 - smoothstep(0.55, 1.0, u);
		float r0 = R / 1.6;
		float rr = mix(r0, R, st_ease(u / 0.6));
		float an = atan(g.y, g.x);
		float wob = 1.5 * sin(an * 11.0 + seed * 30.0);
		st_glow(acc, ST_COLD, exp(-pow((l - rr - wob) / 3.0, 2.0)) * fade * 1.0);
		st_glow(acc, ST_WHITE, exp(-pow((l - rr - wob) / 1.0, 2.0)) * fade * 0.7);
		float band = smoothstep(r0 * 0.95, r0, l) * (1.0 - smoothstep(rr - 2.0, rr + 4.0, l));
		st_over(acc, ST_DUST * 0.75, band * st_noise(vec2(an * 8.0, l * 0.1) + seed * 3.0) * 0.35 * fade);
		float chunk = step(0.8, st_noise(vec2(an * 14.0 + seed * 7.0, 3.0))) * exp(-pow((l - rr + 4.0) / 3.0, 2.0));
		st_over(acc, ST_DARK, chunk * fade);
	} else if (mode < 43.5) {
		// Aviso da onda de choque: anel tracejado frio na borda (1,6 ×) que carrega enquanto o chão treme no raio do golpe.
		float R = S.x * 0.5 / ST_PAD;
		float an = atan(g.y, g.x);
		float show = smoothstep(0.0, 0.3, u);
		float dash = step(0.45, fract(an / ST_TAU * 28.0 + u * 0.8));
		st_glow(acc, ST_COLD, exp(-pow((l - R) / 1.3, 2.0)) * dash * show * 0.8);
		st_glow(acc, ST_ICE, exp(-pow((l - R / 1.6) / 2.0, 2.0)) * (0.4 + 0.4 * sin(u * 40.0)) * show * 0.6);
	} else if (mode < 55.0) {
		// Ímã (z % 10, 0..4): laços de campo azul-magenta em volta do corpo, que correm do polo de cima ao de baixo, e quatro pontos
		// sobre a cabeça (acesos = acúmulos). Armadura rota (z / 10, 0..6): rachaduras escuras com fio prateado no corpo e lascas que
		// caem; mais com mais acúmulos.
		float mg = clamp(floor(mod(par, 10.0) + 0.5), 0.0, 4.0);
		float bk = clamp(floor(par / 10.0 + 0.01), 0.0, 6.0);
		float show = smoothstep(0.0, 0.15, u) * (1.0 - smoothstep(0.8, 1.0, u));
		vec2 b = q - vec2(0.0, 2.0); // meio do corpo (16 px acima dos pés)
		if (mg > 0.5) {
			for (int k = 0; k < 4; k++) {
				float fk = float(k);
				if (fk >= mg) break;
				float side = (k % 2 == 0) ? 1.0 : -1.0;
				float rx = 9.0 + 5.0 * floor(fk * 0.5 + 0.5) + 2.0 * fk;
				vec2 c = vec2(side * rx * 0.55, 0.0);
				vec2 e = (b - c) / vec2(rx * 0.75, 15.0);
				float el = length(e);
				float ang = atan(e.y, e.x * side);
				float flow = 0.55 + 0.45 * sin(ang * 3.0 - u * 18.0 - fk);
				float line = exp(-pow((el - 1.0) * 15.0 / 1.1, 2.0));
				st_glow(acc, k % 2 == 0 ? ST_MAG : ST_MAG_PINK, line * flow * show * 0.9);
			}
			st_glow(acc, ST_MAG, exp(-dot(b - vec2(0.0, -15.0), b - vec2(0.0, -15.0)) / 6.0) * show * 0.5);
			st_glow(acc, ST_MAG_PINK, exp(-dot(b - vec2(0.0, 15.0), b - vec2(0.0, 15.0)) / 6.0) * show * 0.5);
			for (int j = 0; j < 4; j++) {
				float fj = float(j);
				vec2 c = vec2((fj - 1.5) * 6.0, -23.0);
				vec2 d = abs(q - c);
				float dia = (d.x + d.y) - 2.4;
				if (fj < mg) {
					st_over(acc, ST_INK, st_fill(dia - 0.9, 0.8) * show);
					st_over(acc, j % 2 == 0 ? ST_MAG : ST_MAG_PINK, st_fill(dia, 0.8) * show);
					st_glow(acc, ST_ICE, exp(-dot(q - c, q - c) / 3.0) * show * 0.7);
				} else {
					st_over(acc, ST_DARK, st_fill(dia + 0.6, 0.8) * show * 0.5);
				}
			}
		}
		if (bk > 0.5) {
			float crack = 0.0;
			float edge = 0.0;
			for (int k = 0; k < 6; k++) {
				float fk = float(k);
				if (fk >= bk) break;
				float a = fk * 2.4 + 0.6;
				vec2 p0 = vec2(cos(a) * 3.0, sin(a) * 5.0 - 1.0);
				vec2 dir = vec2(cos(a), sin(a) * 1.3);
				vec2 p1 = p0 + dir * 3.5 + vec2(st_hash(vec2(fk, 1.0)) - 0.5, st_hash(vec2(fk, 2.0)) - 0.5) * 2.5;
				vec2 p2 = p1 + st_rot(dir, 0.6 * (st_hash(vec2(fk, 3.0)) - 0.5) * 2.0) * 3.5;
				vec2 p3 = p2 + st_rot(dir, -0.5) * 2.5;
				float d = min(st_seg(b, p0, p1), min(st_seg(b, p1, p2), st_seg(b, p2, p3)));
				crack = max(crack, clamp(1.1 - d, 0.0, 1.0));
				float d2 = min(st_seg(b - vec2(0.8, 0.8), p0, p1), st_seg(b - vec2(0.8, 0.8), p1, p2));
				edge = max(edge, clamp(0.8 - d2, 0.0, 1.0));
			}
			st_over(acc, ST_SILVER, edge * show * 0.85);
			st_glow(acc, ST_ICE, edge * show * 0.35);
			st_over(acc, ST_INK, crack * show * 0.95);
			if (bk > 2.5) {
				for (int j = 0; j < 3; j++) {
					float fj = float(j);
					float t = fract(u * 1.4 + fj * 0.33);
					vec2 c = vec2((st_hash(vec2(fj, seed * 9.0)) - 0.5) * 18.0 + t * 4.0 * (fj - 1.0), -4.0 + t * 22.0);
					float d = st_box(st_rot(q - c, t * 8.0 + fj), vec2(1.4, 1.0), 0.3);
					st_over(acc, fj < 1.0 ? ST_LIGHT : ST_STEEL, st_fill(d, 0.8) * show * sin(t * 3.14159));
				}
			}
		}
	} else if (mode < 60.5) {
		// Punho de aço caindo: desce acelerando, com rastro frio de cometa e riscos de velocidade; os nós dos dedos para baixo.
		float H = S.y;
		float uu = clamp(u, 0.0, 1.0);
		float my = -H * 0.5 + 26.0 + (H - 50.0) * uu * uu;
		float appear = smoothstep(0.0, 0.12, uu);
		vec2 p = q - vec2(0.0, my);
		if (q.y < my) {
			float t = (my - q.y) / 90.0;
			if (t < 1.0) {
				float wd = 12.0 * (1.0 - t) + 1.0;
				st_glow(acc, ST_COLD, exp(-q.x * q.x / (wd * wd)) * (1.0 - t) * 0.55 * appear);
				st_glow(acc, ST_WHITE, exp(-q.x * q.x / (wd * wd * 0.12)) * (1.0 - t) * 0.5 * appear);
			}
		}
		for (int k = 0; k < 4; k++) {
			float fk = float(k);
			float x = (fk - 1.5) * 7.0;
			float y1 = my - 14.0 - fk * 6.0;
			float len_ = 30.0 + 20.0 * uu;
			float on = step(y1 - len_, q.y) * step(q.y, y1);
			st_glow(acc, ST_ICE, clamp(0.7 - abs(q.x - x), 0.0, 1.0) * on * appear * 0.6 * uu);
		}
		st_glow(acc, ST_ICE, exp(-dot(p, p) / 160.0) * appear * (0.3 + 0.5 * uu));
		st_fist(acc, vec2(p.y, -p.x), 1.8, appear);
	} else if (mode < 61.5) {
		// Mira do punho no chão: sombra que escurece, anel de aço com quatro marcas que se fecha e ponto no meio; se o alvo tem Ímã, a
		// mira é azul-magenta e um laço de campo pulsa.
		float R = S.x * 0.5 / ST_PAD;
		bool mag = par > 0.5;
		float uu = clamp(u, 0.0, 1.0);
		float an = atan(g.y, g.x);
		st_over(acc, ST_INK, (1.0 - smoothstep(0.0, R * (0.2 + 0.5 * uu), l)) * 0.3 * uu);
		float rr = R * (1.2 - 0.3 * uu);
		vec3 c = mag ? ST_MAG : ST_COLD;
		st_glow(acc, c, exp(-pow((l - rr) / 1.4, 2.0)) * (0.35 + 0.55 * uu));
		float tick = pow(0.5 + 0.5 * cos(an * 4.0 + uu * 1.5), 40.0) * step(rr * 0.7, l) * step(l, rr * 1.12);
		st_glow(acc, ST_WHITE, tick * (0.5 + 0.5 * uu));
		st_glow(acc, c, exp(-l * l / 6.0) * (0.4 + 0.6 * uu));
		if (mag) {
			st_glow(acc, ST_MAG_PINK, exp(-pow((l - R * 0.6 * (1.0 - fract(uu * 3.0))) / 1.5, 2.0)) * 0.6);
		}
	} else if (mode < 62.5) {
		// Estrepe armado: três espinhos de aço em pé no meio (sobem do chão enquanto arma) com reflexo que corre; armado, anel frio
		// tracejado no raio de disparo, pulsando devagar.
		float clock = fx.x;
		float armed = clamp(par, 0.0, 1.0);
		float R = S.x * 0.5 / ST_PAD;
		float an = atan(g.y, g.x);
		float pulse = 0.5 + 0.5 * sin(clock * 3.0 + seed * 6.0);
		float dash = step(0.5, fract(an / ST_TAU * 24.0 + clock * 0.15));
		st_glow(acc, ST_COLD, exp(-pow((l - R) / 1.2, 2.0)) * dash * armed * (0.25 + 0.2 * pulse));
		st_over(acc, ST_INK, (1.0 - smoothstep(4.0, 11.0, length(q * vec2(1.0, 2.0)))) * 0.3);
		float hgt = 0.4 + 0.6 * armed;
		for (int k = 0; k < 3; k++) {
			float fk = float(k);
			vec2 base = vec2((fk - 1.0) * 5.0, (fk == 1.0 ? -1.5 : 1.5));
			float tilt = -1.5708 + (fk - 1.0) * 0.5;
			vec2 p = st_rot(q - base, -tilt);
			float H = (fk == 1.0 ? 11.0 : 8.0) * hgt;
			float d = st_spike(p, H, 2.6);
			vec3 c = mix(ST_LIGHT, ST_DARK, step(0.0, p.y));
			st_over(acc, ST_INK, st_fill(d - 0.8, 1.0));
			st_over(acc, c, st_fill(d, 1.0));
		}
		float gl = pow(fract(clock * 0.5 + seed), 12.0);
		st_glow(acc, ST_WHITE, st_glint(q - vec2(0.0, -10.0 * hgt), 6.0) * gl * armed * 1.2);
	} else if (mode < 63.5) {
		// Trilho do Canhão evoluído: dois trilhos de aço com dormentes e, entre eles, o campo azul-magenta que crepita; apaga quando a
		// vida acaba.
		float clock = fx.x;
		float left = clamp(fx.y, 0.0, 1.0);
		float L = S.x - 24.0;
		float W = S.y - 24.0;
		float X = q.x + L * 0.5;
		float inside = step(0.0, X) * step(X, L);
		float show = smoothstep(0.0, 0.25, left) * inside;
		float y = abs(q.y);
		float rail = st_fill(abs(y - W * 0.42) - 1.2, 1.0);
		st_over(acc, ST_INK, st_fill(abs(y - W * 0.42) - 2.2, 1.0) * show * 0.7);
		st_over(acc, mix(ST_STEEL, ST_SILVER, step(q.y, 0.0)), rail * show);
		float tie = step(fract(X / 12.0), 0.25) * step(y, W * 0.5);
		st_over(acc, ST_DARK, tie * show * 0.55);
		float crackle = st_noise(vec2(X * 0.15 - clock * 9.0, q.y * 0.3 + clock * 3.0));
		float arc = clamp(1.0 - abs(q.y - (crackle - 0.5) * W * 0.8) / 1.0, 0.0, 1.0) * step(y, W * 0.45);
		st_glow(acc, ST_MAG, arc * show * 0.9);
		st_glow(acc, ST_MAG_PINK, exp(-y * y / (W * W * 0.12)) * show * 0.3 * (0.7 + 0.3 * sin(clock * 20.0 + X * 0.2)));
		float run = pow(0.5 + 0.5 * sin(X * 0.08 - clock * 18.0), 12.0);
		st_glow(acc, ST_ICE, run * rail * show * 0.8);
	} else if (mode < 64.5) {
		// Canteiro dos Espinhos evoluídos: espinhos pequenos em pé espalhados no raio, com um anel frio na borda; a cada tique, um
		// reflexo corre do meio para a borda.
		float clock = fx.x;
		float pulse = clamp(fx.y, 0.0, 1.0);
		float shown = clamp(par, 0.0, 1.0);
		float R = S.x * 0.5 / ST_PAD;
		st_over(acc, ST_DARK, (1.0 - smoothstep(R * 0.85, R, l)) * 0.12 * shown);
		st_glow(acc, ST_COLD, exp(-pow((l - R) / 1.5, 2.0)) * 0.45 * shown);
		float pr = R * (1.0 - pulse);
		st_glow(acc, ST_ICE, exp(-pow((l - pr) / 3.0, 2.0)) * pulse * 0.5 * shown * step(l, R));
		vec2 cell = vec2(10.0, 8.0);
		vec2 base_c = floor(q / cell);
		for (int j = 0; j < 2; j++) {
			for (int i = -1; i <= 0; i++) {
				vec2 ci = base_c + vec2(float(i), float(j));
				float h = st_hash(ci + seed * 17.0);
				vec2 bp = (ci + vec2(0.5 + (h - 0.5) * 0.6, 0.85)) * cell;
				vec2 bg = vec2(bp.x, bp.y * flat_k);
				if (length(bg) > R * 0.92 || h < 0.25) continue;
				vec2 p = st_rot(q - bp, 1.5708);
				float H = 6.0 + 3.0 * h;
				float d = st_spike(vec2(-p.x, p.y), H, 1.8);
				vec3 c = mix(ST_LIGHT, ST_DARK, step(0.0, p.y));
				st_over(acc, ST_INK, st_fill(d - 0.7, 1.0) * shown);
				st_over(acc, c, st_fill(d, 1.0) * shown);
				st_glow(acc, ST_WHITE, st_glint(q - bp + vec2(0.0, H), 2.5) * pow(0.5 + 0.5 * sin(clock * 4.0 + h * 30.0), 8.0) * shown);
			}
		}
	} else if (mode < 65.5) {
		// Bomba Ímã grudada: a bomba pisca cada vez mais rápido, linhas de campo correm da borda do puxão para ela e o brilho magenta
		// cresce até estourar.
		float uu = clamp(fx.x, 0.0, 1.0);
		float R = S.x * 0.5 - 8.0;
		float lq = length(q);
		float an = atan(q.y, q.x);
		float lines = pow(0.5 + 0.5 * cos(an * 8.0 + seed * 9.0), 20.0);
		float dash = step(0.55, fract(lq / 12.0 + uu * 6.0 + TIME * 2.0));
		st_glow(acc, ST_MAG, lines * dash * smoothstep(9.0, 14.0, lq) * (1.0 - smoothstep(R * 0.85, R, lq)) * 0.8);
		st_glow(acc, ST_MAG_PINK, exp(-pow((lq - R * (1.0 - uu * 0.7)) / 1.6, 2.0)) * 0.7);
		float blink = 0.5 + 0.5 * sin(uu * uu * 70.0);
		st_bomb(acc, q, 8.0 * (1.0 + 0.12 * uu), TIME, blink * uu);
	} else if (mode < 70.5) {
		// Placas da Defesa de Ferro: n placas de aço com rebites giram devagar numa elipse em volta do corpo (a passada de trás desenha
		// as de trás, mais escuras); com 3 ou mais, um escudo frio tremeluz na frente.
		float n = clamp(floor(mod(par, 10.0) + 0.5), 1.0, 6.0);
		bool front = par >= 9.5;
		float clock = fx.x;
		vec2 b = q - vec2(0.0, 2.0);
		for (int k = 0; k < 6; k++) {
			float fk = float(k);
			if (fk >= n) break;
			float a = clock * 0.6 + fk / n * ST_TAU;
			float sa = sin(a);
			if ((sa >= 0.0) != front) continue;
			float row = mod(fk, 2.0) * 7.0 - 3.5;
			vec2 c = vec2(cos(a) * 19.0, sa * 6.0 + row);
			float wdt = 1.6 + 3.4 * abs(sa);
			vec2 p = b - c;
			float d = st_box(p, vec2(wdt, 7.0), 1.2);
			vec3 col = st_chrome(p.y / 8.0 - 0.3 + cos(a) * 0.3);
			col = mix(col, col * 0.55, front ? 0.0 : 0.6);
			st_over(acc, ST_INK, st_fill(d - 1.0, 1.0));
			st_over(acc, col, st_fill(d, 1.0));
			st_over(acc, ST_DARK, st_fill(length(p - vec2(0.0, -4.5)) - 0.9, 0.8) * step(2.4, wdt));
			st_over(acc, ST_DARK, st_fill(length(p - vec2(0.0, 4.5)) - 0.9, 0.8) * step(2.4, wdt));
			st_glow(acc, ST_WHITE, st_fill(abs(p.x + wdt * 0.4) - 0.5, 0.8) * st_fill(abs(p.y) - 6.0, 1.0) * 0.5 * (front ? 1.0 : 0.3));
		}
		if (front && n > 2.5) {
			float e = length(b / vec2(21.0, 25.0));
			float shim = 0.5 + 0.5 * sin(b.y * 0.5 - clock * 4.0);
			st_glow(acc, ST_COLD, exp(-pow((e - 1.0) * 22.0, 2.0)) * (0.15 + 0.06 * n) * (0.6 + 0.4 * shim));
		}
	} else {
		// Engrenagens da Troca de Marcha: n engrenagens em volta do corpo, cada uma girando ao contrário da vizinha, mais rápidas com
		// mais acúmulos; faíscas onde engatam.
		float n = clamp(floor(mod(par, 10.0) + 0.5), 1.0, 6.0);
		bool front = par >= 9.5;
		float clock = fx.x;
		vec2 b = q - vec2(0.0, 2.0);
		float speed = 2.0 + 0.9 * n;
		for (int k = 0; k < 6; k++) {
			float fk = float(k);
			if (fk >= n) break;
			float a = clock * 0.9 + fk / n * ST_TAU + 0.4;
			float sa = sin(a);
			if ((sa >= 0.0) != front) continue;
			vec2 c = vec2(cos(a) * 18.0, sa * 7.0 - 2.0 + mod(fk, 2.0) * 6.0);
			float rg = 4.5 + mod(fk, 3.0) * 0.8;
			vec2 p = (b - c) * vec2(1.0 / max(0.45 + 0.55 * abs(sa), 0.2), 1.0);
			float dir = mod(fk, 2.0) < 0.5 ? 1.0 : -1.0;
			float d = st_gear(st_rot(p, clock * speed * dir), rg, 8.0, 1.6, 1.4);
			vec3 col = st_chrome(p.y / (rg + 2.0) - 0.2);
			col = mix(col, col * 0.55, front ? 0.0 : 0.6);
			st_over(acc, ST_INK, st_fill(d - 0.9, 1.0));
			st_over(acc, col, st_fill(d, 1.0));
			if (front) {
				float sp = pow(fract(clock * speed * 0.5 + fk * 0.37), 10.0);
				st_glow(acc, ST_SPARK, st_glint(b - c - vec2(rg + 1.5, 0.0), 4.0) * sp * 1.2);
			}
		}
	}

	acc = clamp(acc, 0.0, 4.0);
	if (acc.a <= 0.002 && max(acc.r, max(acc.g, acc.b)) <= 0.004) {
		discard;
	}
	COLOR = vec4(min(acc.rgb, vec3(2.0)), clamp(acc.a, 0.0, 1.0));
	COLOR *= attack_alpha;
}
