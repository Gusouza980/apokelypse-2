shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;
global uniform float attack_alpha; // opacidade dos golpes (Configurações)

// Golpes de Sombrio (plano 2026-12-07-golpes-sombrio, T6). Desenho do Godot, liso (sem as células de 2 px do web): sombra
// preto-azulada que cobre, roxo-noite e magenta-escuro somados nas bordas, olhos que acendem no escuro, presas de osso lilás, fumaça
// que escorre; o Medo em lilás pálido com gotas de suor; a Anticura como um selo de espinhos no chão que acende um por acúmulo.
// Alfa pré-multiplicado: o que é luz soma (alfa 0) e o que é sombra cobre, na mesma passada. Paleta e peças em dark_common.gdshaderinc.
// INSTANCE_CUSTOM: x = progresso 0..1 (idade / vida), y = seed, z = parâmetro, w = modo. Quads girados têm +x para a frente.
// Chão: quad = 2 × raio × DK_PAD, achatado 0,8.
// FireFx, ar:
//   0 Mordida: fauces de sombra com presas que avançam e fecham à frente, olhos acesos atrás (girado na mira; z: 1 = 360°, a evoluída:
//     anel de presas que se fecha em volta); 2 × (raio + 16)
//   1 segunda mordida (evoluída): a nuvem de sombra com olhos cai sobre quem fugiu e as fauces fecham de cima (z = instante da mordida
//     0..1 da vida); quad 120 × 130, centro 20 px acima dos pés
//   2 Pulso Sombrio: onda de sombra que sai do corpo, com borda magenta e fiapos (z: 1 segunda onda, lilás); 2 × (alcance + 20)
//   3 Sombra Noturna (no ar, segue o jogador): fiapos de sombra que sobem da borda e olhos que piscam no escuro (z: 1 rouba);
//     2,4 × raio de largura, (2,4 × 0,8 × raio + 48) de altura, pés 24 px abaixo do centro
//   4 Talho Noturno, uma volta (segue o jogador): lâmina de sombra que gira na cintura com rastro de noite (z = ângulo de saída 0..2π);
//     2 × (raio + 16), achatado 0,62
//   5 talho em cruz (Talho evoluído, última volta): dois cortes que se cruzam e o estalo no meio; 2 × (raio + 20)
//   6 Rosnado: bafo de sombra em cone, rosnados em zigue-zague que correm e olhos na boca (girado; UV.x 0 = boca; z = arco + 10 na
//     evoluída); (alcance + 30) × (largura do leque + 60)
//   7 Perseguição: rastro de sombra com vultos e olhos, e as garras na ponta (girado de a para b; z: 0 corrida, 1 segunda corrida,
//     2 volta); (comprimento + 60) × (largura + 44)
//   8 Derrubar: patada pesada de sombra que varre o arco e bate na frente, com anel e lascas (girado; z: 1 evoluído); 2 × (raio + 20)
//   9 Retaliação: espinhos de sombra rompem o chão em volta e o anel rubro corre (z = força 0..1, o dano devolvido); 2 × (raio + 24)
//   10 lançamento dos potenciadores (z: 0 Trama Maldosa, selo que se fecha sobre a cabeça; 1 Afiar Garras, garras que raspam); quad 84
//   11 alma roubada (Sombra evoluída): fogo-fátuo magenta que voa do caído ao jogador (girado no rumo); quad 36 × 22
// FireFx, acertos (camada própria: podem ser dezenas):
//   30 acerto pequeno (z: 0 sombra, 1 presas, 2 escudo arrancado, 3 gema roubada, 4 susto); quad 44
// FireFx, chão:
//   40 poça da Sombra Noturna (segue o jogador; z: 1 rouba, veias magenta); 41 chão rachado da Retaliação (z = força 0..1);
//   42 sombra no chão sob a segunda mordida (z = instante da mordida)
// FireFx, estados (camada própria: pode haver centenas):
//   50 Anticura (z = acúmulos 1..8): selo de espinhos no chão, um acende por acúmulo; com 3 ou mais, gavinhas sobem pelo corpo; com 6
//      ou mais, pulsa; quad 64 × 60, centro 18 px acima dos pés
//   51 Medo: linhas de arrepio lilás sobre a cabeça, gotas de suor que voam e tremor dos lados; quad 44 × 64, centro 30 px acima dos pés
// DarkAura (nó no jogador, mesmo shader):
//   70 Trama Maldosa (z = acúmulos 1..6 + 10 na passada da frente): selos que giram em volta do corpo e fumaça violeta; com 4 ou
//      mais, olhos estreitos sobre a cabeça · 71 Afiar Garras (idem): garras de aço escuro com fio magenta girando; quad 76

#include "res://shaders/dark_common.gdshaderinc"

const float DK_PAD = 1.2;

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
	vec2 g = vec2(q.x, q.y * flat_k);
	float l = length(g);
	vec4 acc = vec4(0.0);

	if (mode < 0.5) {
		// Mordida: as fauces avançam abertas e fecham à frente; no estalo, clarão magenta e brilho na ponta. Depois a sombra se desfaz
		// em fumaça. A evoluída (360°) é um anel de presas que se fecha em volta, com os olhos atrás.
		float R = S.x * 0.5 - 16.0;
		float snap = dk_ease((u - 0.04) / 0.24);
		float open = 1.0 - snap;
		float fade = smoothstep(0.42, 1.0, u);
		float hit_t = smoothstep(0.22, 0.28, u) * (1.0 - smoothstep(0.3, 0.6, u));
		if (par > 0.5) {
			vec2 g2 = vec2(q.x, q.y * 1.2);
			float l2 = length(g2);
			float an = atan(g2.y, g2.x);
			float rr = R * (1.02 - 0.34 * snap);
			float wob = dk_fbm(vec2(an * 2.0 + seed * 7.0, u * 5.0));
			float band = abs(l2 - (rr + 7.0)) - 4.0 - 3.0 * wob;
			dk_glow(acc, DK_MAGENTA, exp(-pow(max(band, 0.0) / 4.0, 2.0)) * 0.7 * (1.0 - fade));
			dk_over(acc, DK_INK, dk_fill(band, 1.2) * 0.95 * (1.0 - fade));
			float n = 14.0;
			float ci = floor(an / DK_TAU * n + 0.5);
			vec2 lp = dk_rot(g2, -ci / n * DK_TAU);
			float Lf = (mod(ci, 7.0) < 0.5 || mod(ci, 7.0) > 3.4 && mod(ci, 7.0) < 3.6 ? 16.0 : 10.0) * (0.75 + 0.25 * snap);
			float d = dk_spike(vec2(rr + 2.0 - lp.x, lp.y), Lf, 3.4);
			dk_over(acc, DK_INK, dk_fill(d - 1.0, 1.0) * (1.0 - fade));
			dk_over(acc, mix(DK_FANG, DK_LILAC, smoothstep(rr - Lf, rr, lp.x) * 0.5), dk_fill(d, 1.0) * (1.0 - fade));
			dk_eyes(acc, q - vec2(0.0, -R * 0.78 * (1.0 - 0.2 * snap)), 1.3, 12.0, 1.0 - 0.7 * smoothstep(0.55, 0.9, u), 1.0 - fade);
			dk_glow(acc, DK_GLOW, exp(-pow((l2 - rr * 0.8) / 3.0, 2.0)) * hit_t * 1.4);
			dk_glow(acc, DK_HOT, exp(-pow((l2 - rr * 0.75) / 1.2, 2.0)) * hit_t);
		} else {
			float J = R * 0.66;
			vec2 c = vec2(R * (0.3 + 0.32 * snap), 0.0);
			vec2 hinge = c - vec2(J * 0.62, 0.0);
			float th = 0.78 * open + 0.03;
			vec2 mc = (q - c) / vec2(J * 1.05, J * 0.75);
			float mist = dk_fbm(q * 0.08 + vec2(seed * 9.0, -u * 3.0));
			dk_over(acc, DK_NIGHT, exp(-dot(mc, mc) * 1.6) * mist * 0.6 * (1.0 - fade));
			dk_jaw(acc, dk_rot(q - hinge, th), J * 1.2, -1.0, fade, seed, TIME);
			dk_jaw(acc, dk_rot(q - hinge, -th), J * 1.2, 1.0, fade, seed + 0.5, TIME);
			vec2 eye_at = hinge + dk_rot(vec2(J * 0.32, -J * 0.3), -th);
			dk_eyes(acc, q - eye_at, 1.0, 9.0, 1.0 - 0.7 * smoothstep(0.5, 0.85, u), 1.0 - fade);
			vec2 tp = q - (hinge + vec2(J * 1.12, 0.0));
			dk_glow(acc, DK_GLOW, exp(-dot(tp, tp) / (R * R * 0.035)) * hit_t * 0.9);
			dk_glow(acc, vec3(1.0), dk_glint(dk_rot(tp, 0.4 + seed), R * 0.38) * hit_t * 0.8);
			for (int k = 0; k < 2; k++) {
				float rr = R * (0.18 + 0.3 * dk_ease((u - 0.25) / 0.35)) + float(k) * 6.0;
				float arc_on = step(abs(atan(tp.y, tp.x)), 1.1);
				dk_glow(acc, DK_MAGENTA, exp(-pow((length(tp) - rr) / 1.4, 2.0)) * arc_on * hit_t * (0.9 - 0.4 * float(k)));
			}
		}
	} else if (mode < 1.5) {
		// Segunda mordida: a nuvem de sombra com dois olhos desce sobre quem fugiu, as fauces (de cima para baixo) abrem e fecham no
		// instante da mordida; clarão e a sombra se desfaz.
		float at = clamp(par, 0.05, 0.95);
		float k = dk_ease(u / at);
		float snap = smoothstep(at - 0.03, at + 0.06, u);
		float fade = smoothstep(at + 0.12, 1.0, u);
		float appear = smoothstep(0.0, 0.15, u);
		vec2 c = vec2(0.0, -46.0 + 40.0 * k);
		vec2 cc = (q - c) / vec2(30.0, 22.0);
		float mist = dk_fbm(q * 0.09 + vec2(seed * 5.0, TIME * 1.2));
		dk_over(acc, DK_INK, exp(-dot(cc, cc) * 1.5) * (0.4 + 0.5 * mist) * appear * (1.0 - fade) * (1.0 - 0.6 * snap));
		float th = 0.95 * (1.0 - snap) + 0.03;
		float J = 34.0;
		vec2 hinge = c - vec2(0.0, 18.0);
		vec2 p0 = dk_rot(q - hinge, -1.5708);
		dk_jaw(acc, dk_rot(p0, th), J, -1.0, fade, seed, TIME);
		dk_jaw(acc, dk_rot(p0, -th), J, 1.0, fade, seed + 0.5, TIME);
		dk_eyes(acc, q - (c - vec2(0.0, 22.0)), 1.15, 11.0, appear * (1.0 - 0.8 * snap), appear * (1.0 - fade));
		float hit_t = snap * (1.0 - smoothstep(at + 0.05, at + 0.3, u));
		vec2 hp = q - vec2(0.0, 8.0);
		dk_glow(acc, DK_GLOW, exp(-dot(hp, hp) / 260.0) * hit_t * 1.4);
		dk_glow(acc, vec3(1.0), dk_glint(hp, 26.0) * hit_t);
	} else if (mode < 2.5) {
		// Pulso Sombrio: no meio, a sombra se fecha e estoura; a onda corre com miolo de tinta, borda magenta e fiapos para fora.
		float R = S.x * 0.5 - 20.0;
		bool echo = par > 0.5;
		float lq = length(q);
		float an = atan(q.y, q.x);
		float rr = R * dk_ease(u / 0.6);
		float fade = 1.0 - smoothstep(0.45, 1.0, u);
		float core = (1.0 - smoothstep(0.0, 0.18, u));
		dk_over(acc, DK_INK, (1.0 - smoothstep(4.0, 14.0 + 10.0 * u, lq)) * core * 0.9);
		dk_glow(acc, DK_GLOW, exp(-lq * lq / 60.0) * core * 0.9);
		float wob = (dk_fbm(vec2(an * 3.0, u * 4.0 + seed * 9.0)) - 0.5) * 8.0;
		float d = lq - rr - wob;
		float w = 3.0 + 6.0 * (1.0 - u);
		vec3 rim = echo ? DK_LILAC : DK_MAGENTA;
		dk_over(acc, DK_INK, dk_fill(abs(d + w * 0.6) - w * 0.6, 1.5) * fade * (echo ? 0.45 : 0.8));
		dk_glow(acc, rim, exp(-pow(d / 2.4, 2.0)) * fade * (echo ? 0.9 : 1.1));
		dk_glow(acc, DK_PURPLE, exp(-pow((d + w) / 5.0, 2.0)) * fade * 0.5);
		float wisp = pow(0.5 + 0.5 * cos(an * 11.0 + seed * 20.0 + wob), 10.0);
		float out_k = smoothstep(0.0, 14.0, d) * (1.0 - smoothstep(14.0, 26.0, d));
		dk_glow(acc, rim, wisp * out_k * fade * 0.6);
	} else if (mode < 3.5) {
		// Sombra Noturna (no ar): fiapos de sombra sobem da borda da poça, balançando, com ponta magenta; um par de olhos pisca no
		// escuro de vez em quando. Roubando (evoluída), motas magenta sobem do meio.
		float R = S.x / (2.0 * DK_PAD);
		bool steal = par > 0.5;
		float show = smoothstep(0.0, 0.2, u) * (1.0 - smoothstep(0.75, 1.0, u));
		vec2 gc = q - vec2(0.0, 24.0);
		for (int k = 0; k < 9; k++) {
			float fk = float(k);
			float a = fk / 9.0 * DK_TAU + seed * 6.0 + TIME * 0.35;
			vec2 b = vec2(cos(a), sin(a) * 0.8) * R * 0.92;
			float H = (20.0 + 16.0 * dk_hash(vec2(fk, floor(seed * 40.0)))) * (sin(a) > 0.2 ? 0.55 : 1.0) * (0.6 + 0.4 * show);
			vec2 rel = gc - b;
			float t = -rel.y / H;
			if (t < -0.1 || t > 1.05) continue;
			float wob = sin(t * 5.0 + TIME * 4.0 + fk * 1.7) * 4.0 * t;
			float wd = 4.6 * (1.0 - t) + 0.6;
			float d = abs(rel.x - wob) - wd;
			float on = smoothstep(-0.1, 0.05, t) * (1.0 - smoothstep(0.85, 1.05, t));
			dk_over(acc, DK_INK, dk_fill(d, 1.0) * on * show * 0.85);
			dk_glow(acc, DK_PURPLE, dk_fill(abs(d + 0.6) - 0.6, 0.8) * on * show * 0.45);
			dk_glow(acc, steal ? DK_GLOW : DK_MAGENTA, exp(-dot(rel - vec2(wob, -H), rel - vec2(wob, -H)) / 10.0) * show * 0.7);
		}
		if (dk_hash(vec2(seed * 31.0, 2.0)) > 0.4) {
			vec2 ep = vec2((dk_hash(vec2(seed, 5.0)) - 0.5) * R * 1.1, (dk_hash(vec2(seed, 6.0)) - 0.5) * R * 0.6);
			float blink = smoothstep(0.2, 0.35, u) * (1.0 - smoothstep(0.65, 0.8, u));
			dk_eyes(acc, gc - ep, 0.8, 8.0, blink, blink * 0.9);
		}
		if (steal) {
			for (int k = 0; k < 5; k++) {
				float fk = float(k);
				float t = fract(TIME * 0.7 + fk * 0.2 + seed);
				vec2 c = vec2((dk_hash(vec2(fk, seed)) - 0.5) * R, (dk_hash(vec2(fk, seed + 1.0)) - 0.5) * R * 0.6 - t * 40.0);
				dk_glow(acc, DK_GLOW, exp(-dot(gc - c, gc - c) / 5.0) * sin(t * 3.14159) * show);
			}
		}
	} else if (mode < 4.5) {
		// Talho Noturno: a lâmina de sombra gira na cintura (achatada); rastro de tinta, borda magenta, fio claro e brilho na ponta.
		float R = S.x * 0.5 - 16.0;
		vec2 e = vec2(q.x, q.y * (S.x / S.y));
		float le = length(e);
		float a = atan(e.y, e.x);
		float a0 = mod(par, 10.0);
		float sweep = dk_ease(u / 0.75);
		float front = a0 + 4.2 * sweep;
		float trail = 1.2 + 1.6 * sweep;
		float da = mod(front - a, DK_TAU);
		float s = clamp(1.0 - da / trail, 0.0, 1.0);
		float fade = 1.0 - smoothstep(0.6, 1.0, u);
		float sm = dk_fbm(vec2(a * 4.0, le * 0.1) + vec2(u * 3.0, seed * 7.0));
		dk_over(acc, DK_INK, dk_fill(abs(le - R * 0.78) - R * 0.2 * s * (0.7 + 0.5 * sm), 1.5) * pow(s, 0.8) * 0.75 * fade);
		dk_glow(acc, DK_MAGENTA, exp(-pow((le - R * 0.98) / 3.0, 2.0)) * s * fade * 0.9);
		dk_glow(acc, DK_PURPLE, exp(-pow((le - R * 0.62) / 4.0, 2.0)) * s * s * fade * 0.4);
		dk_over(acc, DK_HOT, dk_fill(abs(le - R * 0.97) - 1.4 * s, 0.8) * step(0.25, s) * s * fade);
		vec2 fp = vec2(cos(front), sin(front)) * R * 0.97;
		dk_glow(acc, vec3(1.0), dk_glint(e - fp, 9.0) * (1.0 - smoothstep(0.6, 0.9, u)));
	} else if (mode < 5.5) {
		// Talho em cruz: um corte de cima-esquerda para baixo-direita e o outro cruzando logo depois; no cruzamento, estrela magenta.
		float R = S.x * 0.5 - 20.0;
		float fade = 1.0 - smoothstep(0.5, 1.0, u);
		for (int k = 0; k < 2; k++) {
			float fk = float(k);
			float t0 = fk * 0.14;
			float go = dk_ease((u - t0) / 0.14);
			if (go <= 0.0) continue;
			vec2 p = dk_rot(q, fk < 0.5 ? -0.785 : 0.785);
			float x = p.x / R;
			float bend = x * x * R * 0.1;
			float head = -1.0 + 2.0 * go;
			float on = step(-1.0, x) * step(x, head);
			float t = clamp((x + 1.0) * 0.5, 0.0, 1.0);
			float w = (1.0 - abs(x)) * 3.6 + 0.5;
			float d = abs(p.y - bend) - w;
			dk_over(acc, DK_INK, dk_fill(d - 2.0, 1.2) * on * fade * 0.85);
			dk_glow(acc, DK_MAGENTA, exp(-pow(max(d, 0.0) / 3.0, 2.0)) * on * fade * 0.8);
			dk_over(acc, DK_HOT, dk_fill(abs(p.y - bend) - w * 0.22, 0.8) * on * fade * (0.6 + 0.4 * t));
		}
		float star = smoothstep(0.26, 0.3, u) * (1.0 - smoothstep(0.32, 0.65, u));
		dk_glow(acc, DK_GLOW, exp(-dot(q, q) / (R * R * 0.08)) * star * 1.3);
		dk_glow(acc, vec3(1.0), max(dk_glint(q, R * 0.7), dk_glint(dk_rot(q, 0.785), R * 0.45)) * star);
	} else if (mode < 6.5) {
		// Rosnado: bafo de sombra em leque saindo da boca; três rosnados em zigue-zague correm para fora; os olhos brilham na boca.
		// Evoluído (z ≥ 10): rosnados lilás de Medo.
		bool evo = par > 9.5;
		float arc = clamp(mod(par, 10.0), 0.3, 3.0);
		float X = UV.x * S.x;
		float L = S.x - 30.0;
		vec2 m = vec2(X - 6.0, q.y);
		float ang = atan(m.y, max(m.x, 0.001));
		float rho = length(m);
		float inside = step(abs(ang), arc * 0.5 + 0.12) * step(0.0, m.x);
		float fade = 1.0 - smoothstep(0.55, 1.0, u);
		float grow = dk_ease(u / 0.35);
		float mist = dk_fbm(vec2(rho * 0.06 - u * 4.0, ang * 3.0 + seed * 5.0));
		float reach = step(rho, L * (0.2 + 0.85 * grow));
		dk_over(acc, DK_INK, inside * reach * (1.0 - rho / (L + 1.0)) * (0.25 + 0.45 * mist) * fade);
		dk_glow(acc, DK_PURPLE, inside * reach * smoothstep(0.55, 0.9, mist) * (1.0 - rho / (L + 1.0)) * fade * 0.5);
		for (int k = 0; k < 3; k++) {
			float fk = float(k);
			float ph = fract(u * 1.5 - fk * 0.22);
			float rk = 10.0 + ph * L;
			float zz = abs(fract(ang * 6.0 + fk * 0.5) - 0.5) * 2.0;
			float d = abs(rho - rk - zz * 5.0) - 1.3;
			float on = step(abs(ang), arc * 0.5) * (1.0 - smoothstep(0.75, 1.0, ph));
			dk_glow(acc, evo ? DK_LILAC : DK_MAGENTA, exp(-pow(max(d, 0.0) / 2.0, 2.0)) * on * fade);
			dk_over(acc, DK_INK, dk_fill(d - 2.5, 1.2) * on * fade * 0.35);
		}
		dk_eyes(acc, vec2(X, q.y) - vec2(8.0, -9.0), 0.9, 9.0, 1.0, (1.0 - smoothstep(0.5, 0.9, u)));
	} else if (mode < 7.5) {
		// Perseguição: a sombra corre de a para b deixando tinta e linhas de velocidade; três vultos com olhos ficam pelo caminho e
		// somem; na ponta, três garras magenta. Segunda corrida: vultos lilás, mais leves. Volta: só um fiapo de sombra.
		float variant = floor(par + 0.5);
		float Lp = S.x - 60.0;
		float X = q.x + Lp * 0.5;
		float hw = (S.y - 44.0) * 0.5;
		float prog = dk_ease(u / 0.28);
		float fade = 1.0 - smoothstep(0.45, 1.0, u);
		float y = abs(q.y);
		float behind = clamp((Lp * prog - X) / max(Lp, 1.0), 0.0, 1.0);
		float on = step(0.0, X) * step(X, Lp * prog + 6.0);
		float sm = dk_fbm(vec2(X * 0.05 - u * 6.0, q.y * 0.12 + seed * 9.0));
		float wd = (variant > 1.5 ? hw * 0.35 : hw * (0.75 + 0.35 * sm)) * (1.0 - behind * 0.6);
		vec3 rim = variant > 0.5 && variant < 1.5 ? DK_LILAC : DK_MAGENTA;
		dk_over(acc, DK_INK, dk_fill(y - wd, 2.0) * on * fade * (variant > 1.5 ? 0.45 : 0.75) * (1.0 - behind * 0.5));
		dk_glow(acc, rim, exp(-pow((y - wd) / 2.5, 2.0)) * on * fade * 0.6);
		if (variant < 1.5) {
			for (int k = 0; k < 4; k++) {
				float fk = float(k);
				float yy = (fk - 1.5) * hw * 0.5;
				float ln = step(Lp * prog - 70.0 - fk * 12.0, X) * step(X, Lp * prog - 8.0);
				dk_glow(acc, DK_GLOW, clamp(0.8 - abs(q.y - yy), 0.0, 1.0) * ln * fade * 0.3);
			}
			for (int k = 0; k < 3; k++) {
				float fk = float(k);
				float gx = Lp * (0.25 + 0.25 * fk);
				float born = smoothstep(gx / max(Lp, 1.0) - 0.02, gx / max(Lp, 1.0) + 0.05, prog);
				float gone = 1.0 - smoothstep(0.25 + 0.1 * fk, 0.7 + 0.08 * fk, u);
				float ga = born * gone * (variant > 0.5 ? 0.5 : 0.75);
				vec2 gp = q - vec2(gx - Lp * 0.5, -4.0);
				vec2 bd = gp / vec2(13.0, 9.0);
				float body = length(bd) - 1.0;
				float head = length(gp - vec2(10.0, -6.0)) / 6.5 - 1.0;
				float ears = min(dk_spike(dk_rot(gp - vec2(9.0, -10.0), -1.9), 6.0, 2.2), dk_spike(dk_rot(gp - vec2(13.0, -10.0), -1.3), 6.0, 2.2));
				float dd = min(min(body * 9.0, head * 6.5), ears);
				dk_over(acc, variant > 0.5 ? DK_PURPLE : DK_SHADE, dk_fill(dd, 1.4) * ga);
				dk_glow(acc, rim, exp(-pow(max(dd, 0.0) / 1.6, 2.0)) * ga * 1.1);
				dk_eyes(acc, gp - vec2(12.0, -7.0), 0.55, 5.0, 1.0, ga);
			}
			float claw_t = smoothstep(0.2, 0.3, u) * (1.0 - smoothstep(0.45, 0.85, u));
			for (int k = 0; k < 3; k++) {
				float fk = float(k);
				vec2 a0 = vec2(Lp * 0.5 + 2.0 + fk * 5.0, -hw - 6.0 + fk * 2.0);
				vec2 a1 = a0 + vec2(10.0, hw * 2.0 + 10.0);
				float d = dk_seg(q, a0, a1);
				dk_glow(acc, rim, exp(-d * d / 3.0) * claw_t * 1.2);
				dk_glow(acc, DK_HOT, clamp(1.0 - d, 0.0, 1.0) * claw_t);
			}
		}
	} else if (mode < 8.5) {
		// Derrubar: uma patada pesada de sombra varre o arco de cima para baixo (três garras acesas no fio) e bate na frente; anel
		// achatado, clarão e lascas de sombra voando. Evoluído: anel duplo e mais magenta.
		float R = S.x * 0.5 - 20.0;
		bool evo = par > 0.5;
		float a = atan(q.y, q.x);
		float lq = length(q);
		float hw = 1.0;
		float sweep = dk_ease(u / 0.16);
		float front = -hw + 2.0 * hw * sweep;
		float tail = front - 2.0 * hw * (0.3 + 0.7 * sweep);
		float fade = 1.0 - smoothstep(0.4, 1.0, u);
		float on = step(tail, a) * step(a, front);
		float s = clamp((a - tail) / max(front - tail, 0.001), 0.0, 1.0);
		float sm = dk_fbm(vec2(a * 5.0, lq * 0.08) + vec2(seed * 5.0, u * 2.0));
		float band = abs(lq - R * 0.72) - R * 0.26 * (0.6 + 0.4 * s) * (0.8 + 0.4 * sm);
		dk_over(acc, DK_INK, dk_fill(band, 1.5) * on * fade * (0.5 + 0.45 * s));
		for (int k = 0; k < 3; k++) {
			float rk = R * (0.56 + 0.16 * float(k));
			float d = abs(lq - rk);
			dk_glow(acc, DK_MAGENTA, exp(-d * d / 5.0) * on * s * fade);
			dk_over(acc, DK_HOT, dk_fill(d - 0.8 * s, 0.8) * on * s * fade * 0.8);
		}
		float imp = smoothstep(0.13, 0.19, u) * (1.0 - smoothstep(0.22, 0.7, u));
		vec2 F = q - vec2(R * 0.66, 0.0);
		vec2 Fg = vec2(F.x * 0.8, F.y * 1.4);
		float rr = 6.0 + R * 0.36 * dk_ease((u - 0.15) / 0.4);
		dk_glow(acc, DK_GLOW, exp(-dot(F, F) / (R * R * 0.04)) * imp * 0.9);
		dk_glow(acc, vec3(1.0), dk_glint(dk_rot(F, 0.3 + seed), R * 0.4) * imp * 0.8);
		dk_glow(acc, evo ? DK_GLOW : DK_MAGENTA, exp(-pow((length(Fg) - rr) / 2.0, 2.0)) * imp * 1.2);
		if (evo) {
			dk_glow(acc, DK_LILAC, exp(-pow((length(Fg) - rr * 0.65) / 1.5, 2.0)) * imp);
		}
		for (int k = 0; k < 6; k++) {
			float fk = float(k);
			float aa = -1.2 + fk * 0.48 + (dk_hash(vec2(fk, seed)) - 0.5) * 0.4;
			float t = dk_ease((u - 0.15) / 0.55);
			vec2 c = vec2(cos(aa), sin(aa)) * (6.0 + R * 0.6 * t) + vec2(0.0, 30.0 * t * t);
			vec2 p = dk_rot(F - c, u * 10.0 + fk);
			float d = dk_spike(p + vec2(3.0, 0.0), 7.0, 2.6);
			float show = step(0.15, u) * (1.0 - smoothstep(0.6, 0.95, u));
			dk_over(acc, DK_INK, dk_fill(d, 1.0) * show);
			dk_glow(acc, DK_PURPLE, dk_fill(d + 1.0, 1.0) * show * 0.5);
		}
	} else if (mode < 9.5) {
		// Retaliação: o chão se abre em espinhos de sombra num anel em volta e um anel rubro-magenta corre; mais espinhos, mais altos
		// e mais rubros com o dano devolvido (z).
		float R = S.x * 0.5 - 24.0;
		float k = clamp(par, 0.0, 1.0);
		vec2 gq = vec2(q.x, q.y * 1.25);
		float lg = length(gq);
		float rise = dk_ease(u / 0.12) * (1.0 - smoothstep(0.5, 0.9, u));
		float fade = 1.0 - smoothstep(0.55, 1.0, u);
		float rr = R * dk_ease(u / 0.4);
		vec3 hot = mix(DK_MAGENTA, DK_BLOOD, k);
		dk_glow(acc, hot, exp(-pow((lg - rr) / 3.0, 2.0)) * fade * (1.0 + 0.6 * k));
		dk_over(acc, DK_INK, (1.0 - smoothstep(R * 0.2, R * 0.55, lg)) * (1.0 - smoothstep(0.0, 0.35, u)) * 0.7);
		dk_glow(acc, hot, exp(-lg * lg / (R * R * 0.04)) * (1.0 - smoothstep(0.0, 0.25, u)) * 0.6);
		float n = 10.0 + floor(6.0 * k + 0.5);
		for (int j = 0; j < 16; j++) {
			float fj = float(j);
			if (fj >= n) break;
			float a = fj / n * DK_TAU + seed * 3.0 + (dk_hash(vec2(fj, seed)) - 0.5) * 0.3;
			float rho = R * (0.55 + 0.35 * dk_hash(vec2(fj, seed + 2.0)));
			vec2 base = vec2(cos(a) * rho, sin(a) * rho * 0.8 + 8.0);
			float H = (14.0 + 10.0 * dk_hash(vec2(fj, 7.0))) * (1.0 + 0.5 * k) * rise;
			float tilt = -1.5708 + cos(a) * 0.35;
			vec2 p = dk_rot(q - base, -tilt);
			float d = dk_spike(p, H, 3.6 + 1.2 * k);
			dk_over(acc, DK_INK, dk_fill(d, 1.0) * step(0.5, H));
			dk_glow(acc, hot, dk_fill(abs(p.y + 1.0) - 0.7, 0.8) * step(0.0, p.x) * step(p.x, H * 0.9) * 0.6 * step(0.5, H));
			dk_glow(acc, DK_HOT, exp(-dot(p - vec2(H, 0.0), p - vec2(H, 0.0)) / 3.0) * 0.6 * step(0.5, H));
		}
	} else if (mode < 10.5) {
		// Lançamento dos potenciadores. Trama Maldosa: um selo de sombra (anel, triângulo e runas) se fecha sobre a cabeça e os olhos
		// estreitam. Afiar Garras: três garras de aço escuro raspam em X com faíscas e um brilho.
		float lq = length(q);
		float fade = 1.0 - smoothstep(0.55, 1.0, u);
		if (par < 0.5) {
			float rr = 30.0 - 14.0 * dk_ease(u / 0.5);
			float an = atan(q.y, q.x) + u * 4.0;
			dk_glow(acc, DK_MAGENTA, exp(-pow((lq - rr) / 1.5, 2.0)) * fade * 1.1);
			dk_over(acc, DK_INK, dk_fill(abs(lq - rr - 3.0) - 1.5, 1.0) * fade * 0.6);
			float runes = step(0.5, fract(an / DK_TAU * 12.0)) * step(abs(lq - rr - 6.0), 1.6);
			dk_glow(acc, DK_GLOW, runes * fade * 0.8);
			vec2 tq = dk_rot(q, u * -3.0);
			float tri = 1e5;
			for (int k = 0; k < 3; k++) {
				float a0 = float(k) * 2.094 - 1.5708;
				float a1 = a0 + 2.094;
				tri = min(tri, dk_seg(tq, vec2(cos(a0), sin(a0)) * rr * 0.9, vec2(cos(a1), sin(a1)) * rr * 0.9));
			}
			dk_glow(acc, DK_GLOW, exp(-tri * tri / 1.5) * fade * 0.8);
			dk_eyes(acc, q - vec2(0.0, 2.0), 0.8, 8.0, 0.35 + 0.4 * (1.0 - u), fade);
		} else {
			for (int k = 0; k < 3; k++) {
				float fk = float(k);
				float go = dk_ease((u - fk * 0.06) / 0.2);
				vec2 p = dk_rot(q - vec2((fk - 1.0) * 7.0, 0.0), 0.5);
				float x = -26.0 + 52.0 * go;
				float on = step(-26.0, p.y) * step(p.y, x);
				float bend = (p.y / 26.0) * (p.y / 26.0) * 5.0;
				float d = abs(p.x - bend) - 1.6 * (1.0 - abs(p.y) / 28.0);
				dk_over(acc, DK_INK, dk_fill(d - 1.0, 1.0) * on * fade);
				dk_over(acc, DK_BLADE * 0.7, dk_fill(d, 0.8) * on * fade);
				dk_glow(acc, DK_FANG, dk_fill(abs(p.x - bend + 0.6) - 0.4, 0.6) * on * fade * 0.5);
				dk_glow(acc, DK_MAGENTA, exp(-max(d, 0.0) * max(d, 0.0) / 4.0) * on * fade * 0.6);
				vec2 tip = vec2(bend, x);
				dk_glow(acc, vec3(1.0, 0.95, 0.9), dk_glint(p - tip, 6.0) * step(u, 0.3) * 1.2);
			}
			float gl = smoothstep(0.25, 0.35, u) * (1.0 - smoothstep(0.4, 0.7, u));
			dk_glow(acc, vec3(1.0), dk_glint(dk_rot(q - vec2(4.0, -6.0), 0.785), 16.0) * gl);
		}
	} else if (mode < 11.5) {
		// Alma roubada: fogo-fátuo magenta com miolo claro e cauda que tremula atrás (+x = rumo do voo).
		float fade = smoothstep(0.0, 0.1, u) * (1.0 - smoothstep(0.85, 1.0, u));
		vec2 p = q - vec2(6.0, 0.0);
		float tail = clamp(-p.x / 22.0, 0.0, 1.0);
		float wob = sin(p.x * 0.5 + TIME * 20.0 + seed * 9.0) * 1.5 * tail;
		float w = 4.5 * (1.0 - tail) * step(p.x, 0.5) + 0.3;
		float d = max(abs(p.y - wob) - w, -p.x - 22.0);
		dk_glow(acc, DK_GLOW, dk_fill(d, 1.5) * fade * (1.0 - tail * 0.7));
		dk_glow(acc, DK_MAGENTA, exp(-dot(p, p) / 30.0) * fade);
		dk_glow(acc, DK_HOT, exp(-dot(p, p) / 6.0) * fade * 1.2);
	} else if (mode < 35.0) {
		// Acerto pequeno (40 a 44 px).
		float v = floor(par + 0.5);
		float lq = length(q);
		float fade = 1.0 - smoothstep(0.35, 1.0, u);
		if (v < 0.5) {
			// Sombra: nuvem de tinta que estoura e dois riscos magenta em X.
			float sm = dk_fbm(q * 0.15 + seed * 9.0);
			dk_over(acc, DK_INK, (1.0 - smoothstep(4.0, 6.0 + 12.0 * dk_ease(u / 0.4), lq + sm * 6.0)) * fade * 0.75);
			for (int k = 0; k < 2; k++) {
				vec2 p = dk_rot(q, (k == 0 ? 0.7 : -0.7) + seed);
				float L = 13.0 * dk_ease(u / 0.2);
				float d = max(abs(p.y) - 1.2 * (1.0 - abs(p.x) / 14.0), abs(p.x) - L);
				dk_glow(acc, DK_MAGENTA, dk_fill(d, 1.0) * fade * 1.2);
				dk_glow(acc, DK_HOT, dk_fill(d + 0.7, 0.8) * fade);
			}
		} else if (v < 1.5) {
			// Presas: dois furos de presa com brilho e respingo de sombra.
			for (int k = 0; k < 2; k++) {
				vec2 p = q - vec2((float(k) - 0.5) * 9.0, -2.0);
				float go = dk_ease(u / 0.18);
				float d = dk_spike(dk_rot(p - vec2(0.0, -10.0 + 4.0 * go), -1.5708), 11.0, 2.6);
				dk_over(acc, DK_INK, dk_fill(d - 1.0, 1.0) * fade);
				dk_over(acc, DK_FANG, dk_fill(d, 0.9) * fade);
				dk_glow(acc, DK_MAGENTA, exp(-dot(p - vec2(0.0, 2.0), p - vec2(0.0, 2.0)) / 8.0) * smoothstep(0.1, 0.2, u) * fade);
			}
			for (int k = 0; k < 4; k++) {
				float fk = float(k);
				float a = fk * 1.57 + seed * 6.0 + 0.6;
				vec2 c = vec2(cos(a), sin(a)) * (4.0 + 12.0 * dk_ease(u / 0.6)) + vec2(0.0, 4.0 + 10.0 * u * u);
				dk_over(acc, DK_SHADE, dk_fill(length(q - c) - 1.8 * (1.0 - u), 0.8) * fade);
			}
		} else if (v < 2.5) {
			// Escudo arrancado: o casco ciano racha e voa em cacos, com um estalo escuro no meio.
			float crack = smoothstep(0.0, 0.1, u);
			dk_glow(acc, DK_SHIELD, exp(-pow((lq - 13.0) / 1.5, 2.0)) * (1.0 - crack) * 1.2);
			for (int k = 0; k < 6; k++) {
				float fk = float(k);
				float a = fk * 1.047 + seed * 3.0;
				float t = dk_ease(u / 0.7);
				vec2 c = vec2(cos(a), sin(a)) * (12.0 + 12.0 * t) + vec2(0.0, 16.0 * t * t);
				vec2 p = dk_rot(q - c, a + u * 8.0);
				vec2 h = abs(p);
				float hex = max(h.x * 0.866 + h.y * 0.5, h.y) - 3.0;
				dk_over(acc, DK_SHIELD * 0.8, dk_fill(hex, 0.8) * fade * 0.85);
				dk_glow(acc, DK_SHIELD, dk_fill(hex + 1.5, 0.8) * fade * 0.6);
			}
			dk_over(acc, DK_INK, (1.0 - smoothstep(2.0, 7.0, lq)) * fade * 0.8);
			dk_glow(acc, vec3(1.0), dk_glint(q, 18.0) * (1.0 - smoothstep(0.05, 0.3, u)));
		} else if (v < 3.5) {
			// Gema roubada: a mão de sombra se fecha embaixo e a gema dourada salta com brilho.
			float t = dk_ease(u / 0.5);
			vec2 gp = q - vec2(0.0, 4.0 - 16.0 * t);
			vec2 h = abs(gp);
			float dia = (h.x * 1.3 + h.y) - 4.2;
			dk_over(acc, DK_INK, dk_fill(dia - 1.0, 0.8) * fade);
			dk_over(acc, DK_GOLD, dk_fill(dia, 0.8) * fade);
			dk_glow(acc, DK_GOLD, exp(-dot(gp, gp) / 20.0) * fade * 0.8);
			dk_glow(acc, vec3(1.0), dk_glint(gp - vec2(-1.0, -1.5), 9.0) * fade);
			for (int k = 0; k < 3; k++) {
				float fk = float(k);
				float a = -1.5708 + (fk - 1.0) * 0.55;
				float close = 0.5 + 0.5 * dk_ease(u / 0.35);
				vec2 b = vec2(0.0, 14.0);
				vec2 e = b + vec2(cos(a) * (1.0 - close * 0.4), sin(a)) * 10.0;
				float d = dk_seg(q, b, e) - 1.6;
				dk_over(acc, DK_INK, dk_fill(d, 0.8) * fade * 0.9);
				dk_glow(acc, DK_MAGENTA, exp(-max(d, 0.0) * max(d, 0.0) / 2.0) * fade * 0.6);
			}
		} else {
			// Susto: anel lilás que abre, riscos de arrepio em volta e um "!" pálido.
			float rr = 6.0 + 12.0 * dk_ease(u / 0.4);
			dk_glow(acc, DK_LILAC, exp(-pow((lq - rr) / 1.3, 2.0)) * fade);
			float an = atan(q.y, q.x);
			float spokes = pow(0.5 + 0.5 * cos(an * 8.0 + seed * 3.0), 16.0);
			dk_glow(acc, DK_PALE, spokes * step(rr + 2.0, lq) * step(lq, rr + 8.0) * fade * 0.8);
			vec2 e = q - vec2(0.0, -10.0 - 4.0 * dk_ease(u / 0.3));
			float bar = max(abs(e.x) - 1.4 + e.y * 0.08, abs(e.y + 2.0) - 4.0);
			float dot_ = length(e - vec2(0.0, 5.0)) - 1.5;
			float d = min(bar, dot_);
			dk_over(acc, DK_NIGHT, dk_fill(d - 1.0, 0.8) * fade);
			dk_over(acc, DK_PALE, dk_fill(d, 0.8) * fade);
		}
	} else if (mode < 40.5) {
		// Poça da Sombra Noturna: sombra que gira devagar no chão, borda violeta e um anel de runas magenta; roubando, veias acesas.
		float R = S.x * 0.5 / DK_PAD;
		bool steal = par > 0.5;
		float show = smoothstep(0.0, 0.2, u) * (1.0 - smoothstep(0.75, 1.0, u));
		vec2 sw = dk_rot(g, TIME * 0.5 + l * 0.02);
		float sm = dk_fbm(sw * 0.045 + seed * 3.0);
		float inside = 1.0 - smoothstep(R * 0.8, R * 1.02, l + (sm - 0.5) * 14.0);
		dk_over(acc, DK_INK, inside * (0.45 + 0.3 * sm) * show);
		dk_glow(acc, DK_PURPLE, exp(-pow((l - R * 0.97) / 3.0, 2.0)) * show * 0.6);
		float an = atan(g.y, g.x) - TIME * 0.6;
		float runes = step(0.55, fract(an / DK_TAU * 16.0)) * exp(-pow((l - R * 0.8) / 1.5, 2.0));
		dk_glow(acc, DK_MAGENTA, runes * show * 0.55);
		if (steal) {
			float vein = 1.0 - abs(dk_noise(sw * 0.08 + vec2(seed * 7.0, 0.0)) * 2.0 - 1.0);
			dk_glow(acc, DK_GLOW, pow(vein, 14.0) * inside * show * 0.45);
		}
	} else if (mode < 41.5) {
		// Chão rachado da Retaliação: rachas que saem do meio, acesas em rubro-magenta, e a mancha escura.
		float R = S.x * 0.5 / DK_PAD;
		float k = clamp(par, 0.0, 1.0);
		float show = smoothstep(0.0, 0.08, u) * (1.0 - smoothstep(0.55, 1.0, u));
		vec3 hot = mix(DK_MAGENTA, DK_BLOOD, k);
		dk_over(acc, DK_INK, (1.0 - smoothstep(R * 0.3, R * 0.75, l)) * 0.45 * show);
		float an = atan(g.y, g.x);
		float n = 7.0 + floor(4.0 * k);
		float ci = floor(an / DK_TAU * n + 0.5);
		vec2 lp = dk_rot(g, -ci / n * DK_TAU);
		float jag = (dk_noise(vec2(lp.x * 0.15, ci * 3.0 + seed * 9.0)) - 0.5) * 8.0;
		float reach = R * (0.6 + 0.35 * dk_hash(vec2(ci, seed))) * dk_ease(u / 0.2);
		float crack = clamp(1.4 - abs(lp.y - jag), 0.0, 1.0) * step(4.0, lp.x) * step(lp.x, reach);
		dk_over(acc, DK_INK, crack * show);
		dk_glow(acc, hot, crack * show * (1.0 - lp.x / max(reach, 1.0)) * (1.2 + k));
	} else if (mode < 42.5) {
		// Sombra no chão sob a segunda mordida: cresce até o instante da mordida e se desfaz.
		float at = clamp(par, 0.05, 0.95);
		float R = S.x * 0.5 / DK_PAD;
		float grow = dk_ease(u / at);
		float fade = 1.0 - smoothstep(at + 0.05, 1.0, u);
		dk_over(acc, DK_INK, (1.0 - smoothstep(R * 0.4 * grow, R * grow + 1.0, l)) * 0.6 * fade);
		dk_glow(acc, DK_MAGENTA, exp(-pow((l - R * grow) / 2.0, 2.0)) * fade * 0.6);
	} else if (mode < 50.5) {
		// Anticura: selo de espinhos no chão (oito espinhos; acende um por acúmulo, magenta), mancha de sombra embaixo; com 3 ou mais,
		// duas gavinhas de sombra sobem pelo corpo; com 6 ou mais (perto do susto), o selo pulsa e solta faíscas.
		float n = clamp(floor(par + 0.5), 1.0, 8.0);
		float show = smoothstep(0.0, 0.06, u) * (1.0 - smoothstep(0.9, 1.0, u));
		vec2 f = q - vec2(0.0, 17.0);
		vec2 e = vec2(f.x, f.y * 2.2);
		float le = length(e);
		float rr = 11.0 + 0.6 * n;
		float hot = n > 5.5 ? 0.6 + 0.4 * sin(TIME * 9.0 + seed * 6.0) : 0.0;
		dk_over(acc, DK_INK, (1.0 - smoothstep(rr * 0.55, rr * 1.05, le)) * (0.4 + 0.04 * n) * show);
		dk_glow(acc, DK_PURPLE, exp(-pow((le - rr) / 1.4, 2.0)) * show * 0.8);
		float an = atan(e.y, e.x) + TIME * 0.4;
		float ci = floor(an / DK_TAU * 8.0 + 0.5);
		vec2 lp = dk_rot(e, -ci / 8.0 * DK_TAU + TIME * 0.4);
		float sp = dk_spike(vec2(lp.x - rr + 1.5, lp.y), 6.5, 2.6);
		float lit = step(mod(ci + 8.0, 8.0), n - 0.5);
		dk_over(acc, DK_INK, dk_fill(sp - 1.0, 1.0) * show * (0.5 + 0.5 * lit));
		dk_over(acc, mix(DK_SHADE, DK_MAGENTA, lit), dk_fill(sp, 1.0) * show * (0.6 + 0.4 * lit));
		dk_glow(acc, DK_GLOW, dk_fill(sp, 1.0) * lit * show * (0.4 + 0.6 * hot));
		dk_glow(acc, DK_MAGENTA, exp(-max(sp, 0.0) * max(sp, 0.0) / 4.0) * lit * show * 0.3);
		if (n > 2.5) {
			float hgt = 6.0 + 2.4 * n;
			for (int k = 0; k < 2; k++) {
				float side = k == 0 ? -1.0 : 1.0;
				vec2 b = vec2(side * 9.0, 15.0);
				vec2 rel = q - b;
				float t = -rel.y / hgt;
				if (t < 0.0 || t > 1.0) continue;
				float curl = side * (-sin(t * 3.6 + TIME * 2.5 + seed * 4.0) * 3.0 - t * 4.0);
				float d = abs(rel.x - curl) - 1.8 * (1.0 - t) - 0.3;
				dk_over(acc, DK_INK, dk_fill(d, 0.8) * show * 0.85);
				dk_glow(acc, DK_MAGENTA, dk_fill(abs(d + 0.5) - 0.5, 0.8) * show * 0.5);
			}
		}
		if (n > 5.5) {
			for (int k = 0; k < 3; k++) {
				float fk = float(k);
				float t = fract(TIME * 1.3 + fk * 0.33 + seed);
				vec2 c = vec2((dk_hash(vec2(fk, floor(TIME * 1.3 + fk * 0.33 + seed))) - 0.5) * 22.0, 14.0 - t * 26.0);
				dk_glow(acc, DK_GLOW, exp(-dot(q - c, q - c) / 2.0) * sin(t * 3.14159) * show * hot);
			}
		}
	} else if (mode < 51.5) {
		// Medo: linhas de arrepio lilás descem sobre a cabeça, duas gotas de suor voam dos lados e riscos de tremor ao lado do corpo.
		float show = smoothstep(0.0, 0.1, u) * (1.0 - smoothstep(0.85, 1.0, u));
		float shake = sin(TIME * 70.0 + seed * 20.0) * 0.8;
		for (int k = 0; k < 4; k++) {
			float fk = float(k);
			float x = (fk - 1.5) * 4.6 + shake;
			float y0 = -16.0;
			float len_ = 9.0 + 3.0 * mod(fk, 2.0);
			float t = clamp((q.y - y0) / len_, 0.0, 1.0);
			float on = step(y0, q.y) * step(q.y, y0 + len_);
			float wob = sin(q.y * 1.2 + TIME * 30.0 + fk) * 0.5;
			dk_over(acc, DK_LILAC, clamp(1.0 - abs(q.x - x - wob), 0.0, 1.0) * on * (1.0 - t) * show * 0.9);
		}
		for (int k = 0; k < 2; k++) {
			float side = k == 0 ? -1.0 : 1.0;
			float t = fract(u * 1.0 + float(k) * 0.45 + seed);
			vec2 c = vec2(side * (11.0 + 6.0 * t), -12.0 - 8.0 * t + 20.0 * t * t);
			vec2 p = q - c;
			p = dk_rot(p, side * (0.4 + t));
			float tip = max(abs(p.x) - 0.48 * (p.y + 5.0), -p.y - 5.0);
			float d = min(length(p) - 2.4, max(tip, p.y));
			float al = sin(t * 3.14159) * show;
			dk_over(acc, DK_SHADE, dk_fill(d - 0.8, 0.8) * al * 0.8);
			dk_over(acc, DK_PALE, dk_fill(d, 0.8) * al);
			dk_glow(acc, vec3(1.0), exp(-dot(p - vec2(-0.8, 0.0), p - vec2(-0.8, 0.0)) / 0.8) * al * 0.6);
		}
		for (int k = 0; k < 2; k++) {
			float side = k == 0 ? -1.0 : 1.0;
			vec2 p = q - vec2(side * (17.0 + shake), 10.0);
			float zz = abs(fract(p.y / 4.0) - 0.5) * 4.0 - 1.0;
			float d = abs(p.x - zz * 1.6 * side) - 0.7;
			float on = step(abs(p.y), 6.0);
			dk_glow(acc, DK_LILAC, dk_fill(d, 0.8) * on * show * 0.8);
		}
	} else if (mode < 70.5) {
		// Trama Maldosa: n selos giram numa elipse em volta do corpo (a passada de trás, mais escura), fumaça violeta sobe atrás;
		// com 4 ou mais, olhos estreitos flutuam sobre a cabeça (passada da frente).
		float n = clamp(floor(mod(par, 10.0) + 0.5), 1.0, 6.0);
		bool front = par >= 9.5;
		float clock = fx.x;
		vec2 b = q - vec2(0.0, 2.0);
		if (!front) {
			vec2 hb = b / vec2(18.0 + n * 1.5, 22.0 + n * 2.0);
			float sm = dk_fbm(b * 0.12 + vec2(0.0, clock * 1.4));
			dk_over(acc, DK_NIGHT, exp(-dot(hb, hb) * 2.0) * sm * (0.25 + 0.07 * n));
			dk_glow(acc, DK_PURPLE, exp(-pow((length(hb) - 0.9) * 6.0, 2.0)) * (0.2 + 0.05 * n) * sm);
		}
		for (int k = 0; k < 6; k++) {
			float fk = float(k);
			if (fk >= n) break;
			float a = clock * 0.8 + fk / n * DK_TAU;
			float sa = sin(a);
			if ((sa >= 0.0) != front) continue;
			vec2 c = vec2(cos(a) * 20.0, sa * 6.0 - 4.0 + mod(fk, 2.0) * 6.0);
			vec2 p = b - c;
			float sc = 0.75 + 0.25 * sa;
			float rg = length(p) - 4.0 * sc;
			float bright = front ? 1.0 : 0.45;
			dk_over(acc, DK_INK, dk_fill(rg - 1.0, 0.8) * 0.8);
			dk_glow(acc, DK_MAGENTA, exp(-rg * rg / 1.0) * bright);
			vec2 tp = dk_rot(p, clock * 2.0 + fk);
			float tri = max(abs(tp.x) * 0.866 + tp.y * 0.5, -tp.y) - 1.4 * sc;
			dk_glow(acc, DK_GLOW, dk_fill(tri, 0.6) * bright);
		}
		if (front && n > 3.5) {
			float blink = 1.0 - pow(abs(sin(clock * 0.7)), 40.0);
			dk_eyes(acc, b - vec2(0.0, -34.0 + sin(clock * 2.0) * 1.5), 0.75, 9.0, 0.45 * blink, 0.9);
		}
	} else {
		// Afiar Garras: n garras (três lâminas curvas de aço escuro) giram na altura das mãos, o fio magenta brilha e um reflexo corre.
		float n = clamp(floor(mod(par, 10.0) + 0.5), 1.0, 6.0);
		bool front = par >= 9.5;
		float clock = fx.x;
		vec2 b = q - vec2(0.0, 2.0);
		for (int k = 0; k < 6; k++) {
			float fk = float(k);
			if (fk >= n) break;
			float a = clock * 1.1 + fk / n * DK_TAU + 0.5;
			float sa = sin(a);
			if ((sa >= 0.0) != front) continue;
			vec2 c = vec2(cos(a) * 19.0, sa * 7.0 + 2.0);
			vec2 p = dk_rot(b - c, a * 0.5);
			float bright = front ? 1.0 : 0.5;
			for (int j = 0; j < 3; j++) {
				float fj = float(j);
				vec2 pj = p - vec2((fj - 1.0) * 2.6, 0.0);
				float t = clamp((pj.y + 6.0) / 12.0, 0.0, 1.0);
				float bend = t * t * 3.0;
				float d = abs(pj.x - bend) - 1.1 * (1.0 - t) - 0.2;
				float on = step(-6.0, pj.y) * step(pj.y, 6.0);
				dk_over(acc, DK_INK, dk_fill(d - 0.6, 0.8) * on);
				dk_over(acc, mix(DK_BLADE * 0.65, DK_FANG, t * 0.6) * (front ? 1.0 : 0.6), dk_fill(d, 0.7) * on);
				dk_glow(acc, DK_MAGENTA, exp(-max(d, 0.0) * max(d, 0.0) / 1.5) * on * 0.35 * bright);
			}
			float gl = pow(fract(clock * 0.6 + fk * 0.37), 14.0);
			dk_glow(acc, vec3(1.0), dk_glint(p - vec2(1.0, 5.0), 5.0) * gl * bright * 1.4);
		}
	}

	acc = clamp(acc, 0.0, 4.0);
	if (acc.a <= 0.002 && max(acc.r, max(acc.g, acc.b)) <= 0.004) {
		discard;
	}
	COLOR = vec4(min(acc.rgb, vec3(2.0)), clamp(acc.a, 0.0, 1.0));
	COLOR *= attack_alpha;
}
