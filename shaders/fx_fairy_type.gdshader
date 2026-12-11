shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;
global uniform float attack_alpha; // opacidade dos golpes (Configurações)

// Golpes de Fada (plano 2026-12-07-golpes-fada, T6). Desenho do Godot, liso (sem as células de 2 px do web): encanto em rosa,
// prata e lavanda, brilhos de quatro pontas, corações e purpurina. Alfa pré-multiplicado: o que é luz soma (alfa 0) e o que é
// corpo cobre, na mesma passada. Paleta e peças em fairy_common.gdshaderinc. INSTANCE_CUSTOM: x = progresso 0..1 (idade / vida),
// y = seed, z = parâmetro, w = modo. Quads girados têm +x para a frente. Chão: quad = 2 × raio × FY_PAD, achatado 0,8.
// FireFx, ar:
//   0 Brilho Deslumbrante: aura de cintilância prateada (z: 0 pulso, 1 clarão de estrela do 4.º pulso, 2 clarão evoluído); chão
//   1 Brincadeira Brutal: nuvem de briga com estrelinhas e o soco (girado na mira; z = passo + 10 com o par Voz, P3); 2 × (raio + 16)
//   2 Voz Desarmante: anel sonoro lavanda com notas (z = fração do eco + 10 evoluída: corações); chão
//   3 Explosão Lunar pousando: luar, anel e purpurina da Fraqueza (z: 1 caiu numa fechadura, P4); 2 × (raio + 20)
//   4 Quebra Espiritual: rastro espiritual com vultos (girado de a para b; z: 1 volta da evoluída); (comprimento + 40) × 48
//   5 soco da Quebra e voo do inimigo lançado (girado de a para b); (comprimento + 30) × 40
//   6 Fechadura que salta: as fadas do anel se fecham e o cadeado acende (z: 2 = acabou o tempo); 2 × (raio + 16)
//   7 estouro da Névoa Densa; 2 × (raio + 20)
//   8 cura do Beijo (z = força 0..1 + 10 com o Luar, P2); quad 72 a 112
//   9 relançamento do Beijo evoluído (girado para o alvo); quad 72
//   10 coração que rebate (Encanto Duplo; viaja de a para b); quad 28
//   11 fechadura disparada por fora (z: 0 investida, P5; 1 lua, P4); quad 64
//   12 pétalas acesas pelo clarão (P1); chão
//   13 saída do Vento de Fada (z: 1 evoluído, flor de duas camadas); quad 90 a 110
//   14 selo do Encanto sobre o alvo (vive o atordoamento; z: 1 com o Geocontrol, P6); quad 44 a 56
// FireFx, acertos (camada própria: podem ser dezenas):
//   30 acerto pequeno (z: 0 pétala, 1 marca do beijo, 2 coração do Encanto, 3 lasca da lua, 4 nuvem, 5 estrelas do clarão que
//      atordoa, 6 coração da Voz evoluída); quad 40
// FireFx, chão:
//   40 marca da lua (z: 1 fechadura); 41 anel que prende (vive o atordoamento); 42 puxão da fechadura evoluída; 43 onda da névoa (P7)
// FireFx, estados (camada própria: pode haver centenas):
//   50 Fraqueza: anel rosa-prata no pé com 1 a 6 pontos acesos (z) e purpurina que escorre; quad 40, centro 12 px acima dos pés
// AreaSystem, camadas vivas (x = progresso ou relógio):
//   60 lua caindo (x = progresso); quad 56 × 180, chão 10 px acima da base
//   61 alvo da lua no chão (x = progresso; z: 1 = fechadura, P4); chão
//   62 fechadura armada: anel de fadas no chão (x = relógio, y = seed, z = armada 0..1 + 10 evoluída: anel do puxão); chão
//      (evoluída: quad do raio × 1,6)
//   63 Névoa Encantada (x = relógio, y = pulso do tique 1..0, z = visível 0..1 + 10 evoluída); chão

#include "res://shaders/fairy_common.gdshaderinc"

const float FY_PAD = 1.2;
const float FY_FLAT = 0.8;

varying vec4 fx;
varying vec2 size_px;

void vertex() {
	fx = INSTANCE_CUSTOM;
	size_px = vec2(length(MODEL_MATRIX[0].xy), length(MODEL_MATRIX[1].xy)) * 64.0;
}

// `n` brilhos num anel de raio `rr` (espaço do chão `g`; `sq` desfaz o achatamento para o brilho ficar em pé), cintilando.
float sparkle_ring(vec2 g, float rr, float n, float seed, float t, float size, float sq) {
	float a = atan(g.y, g.x);
	float k = floor((a / FY_TAU + 0.5) * n);
	float best = 0.0;
	for (int j = -1; j <= 1; j++) {
		float kk = k + float(j);
		float h = fy_hash(vec2(kk, seed * 91.0));
		float aa = (kk + 0.5) / n * FY_TAU - 3.14159 + (h - 0.5) * 0.4;
		float r2 = rr * (0.86 + 0.28 * fy_hash(vec2(kk, seed * 37.0 + 3.0)));
		vec2 c = vec2(cos(aa), sin(aa)) * r2;
		float tw = 0.5 + 0.5 * sin(t * 17.0 + h * 40.0);
		vec2 d = g - c;
		d.y *= sq;
		best = max(best, fy_sparkle(d, size * (0.6 + 0.6 * tw)) * (0.45 + 0.55 * tw));
	}
	return best;
}

// Buraco de fechadura (círculo em cima, cunha embaixo), centro em p = 0, altura ~2,6·s. Distância com sinal.
float keyhole(vec2 p, float s) {
	float c = length(p - vec2(0.0, -s * 0.45)) - s * 0.55;
	float y = p.y + s * 0.2;
	float wedge = max(abs(p.x) - (s * 0.22 + y * 0.28), max(-y, y - s * 1.3));
	return min(c, wedge);
}

// Nuvem de briga: círculo com bolhas na borda que se mexem. Distância com sinal.
float cloud(vec2 p, float r, float t, float seed) {
	float an = atan(p.y, p.x);
	float wob = sin(an * 5.0 + seed * 20.0 + t * 6.0) * 0.11 + sin(an * 9.0 - t * 9.0 + seed * 7.0) * 0.06;
	return length(p) - r * (1.0 + wob);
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
		// Brilho Deslumbrante. Pulso: anel prateado que abre com brilhos que piscam. Clarão (4.º pulso): disco claro, estrela
		// de 8 raios, anel rosa que corre até a borda e brilhos; evoluído, anel lavanda duplo e raios mais longos.
		float R = S.x * 0.5 / FY_PAD;
		if (par < 0.5) {
			float rr = R * (0.55 + 0.45 * fy_ease(u * 1.6));
			float fade = 1.0 - smoothstep(0.4, 1.0, u);
			float ring = exp(-pow((l - rr) / 2.5, 2.0)) * 0.55 + exp(-pow((l - rr) / 9.0, 2.0)) * 0.18;
			float shimmer = (1.0 - smoothstep(rr * 0.2, rr, l)) * fy_noise(g * 0.08 + vec2(TIME * 1.5, seed * 30.0)) * 0.16;
			fy_glow(acc, FY_SILVER, (ring + shimmer) * fade);
			fy_glow(acc, FY_LAVENDER, exp(-pow((l - rr) / 14.0, 2.0)) * 0.18 * fade);
			fy_glow(acc, FY_BLUSH, sparkle_ring(g, rr, 10.0, seed, TIME + seed * 5.0, 7.0, sq) * fade * 1.3);
		} else {
			bool evo = par > 1.5;
			float burst = fy_ease(u / 0.18);
			float fade = 1.0 - smoothstep(0.25, 1.0, u);
			float disc = (1.0 - smoothstep(0.0, R * (0.25 + 0.45 * burst), l)) * (1.0 - smoothstep(0.0, 0.3, u));
			fy_glow(acc, FY_PINK, disc * 0.35);
			float rr = R * (0.2 + 0.85 * fy_ease(u / 0.35));
			fy_glow(acc, FY_PINK, exp(-pow((l - rr) / 4.0, 2.0)) * fade * 0.9);
			fy_glow(acc, FY_SILVER, exp(-pow((l - rr * 0.84) / 1.8, 2.0)) * fade * 0.6);
			if (evo) {
				fy_glow(acc, FY_LAVENDER, (exp(-pow((l - rr * 1.1) / 2.0, 2.0)) + exp(-pow((l - rr * 1.2) / 1.5, 2.0))) * fade * 1.1);
			}
			float longr = R * (evo ? 1.3 : 1.05) * (0.4 + 0.6 * burst);
			vec2 s = q - vec2(0.0, -6.0);
			float rays = max(fy_rays4(fy_rot(s, u * 0.5), longr, 7.0), fy_rays4(fy_rot(s, 0.785 + u * 0.5), longr * 0.55, 5.0));
			float rf = 1.0 - smoothstep(0.15, 0.75, u);
			fy_glow(acc, vec3(1.0), rays * rf * 0.8);
			fy_glow(acc, evo ? FY_LAVENDER : FY_PINK, rays * rf * 0.6);
			fy_glow(acc, FY_BLUSH, sparkle_ring(g, rr * 0.92, 14.0, seed, TIME + seed * 3.0, 9.0, sq) * fade * 1.4);
		}
	} else if (mode < 1.5) {
		// Brincadeira Brutal: nuvem de poeira rosada à frente, que ferve; estrelinhas saltam dela e o soco estala na ponta, com
		// linhas de velocidade. Com o par Voz (z ≥ 10) a nuvem incha com ondas lavanda em volta.
		float R = S.x * 0.5 - 16.0;
		bool swell = par >= 9.5;
		float stp = mod(par, 10.0);
		float fade = 1.0 - smoothstep(0.6, 1.0, u);
		vec2 c = vec2(R * 0.48, 0.0);
		float cr = R * 0.42 * (0.8 + 0.3 * fy_ease(u / 0.25));
		vec2 p = q - c;
		float d = cloud(p, cr, u + stp, seed);
		float lit = clamp(0.55 + dot(p / max(cr, 1.0), vec2(-0.45, -0.6)) * 0.5, 0.0, 1.0);
		float grain = fy_fbm(p * 0.12 + vec2(u * 3.0, seed * 9.0));
		vec3 dust = mix(FY_DUST_DARK, FY_DUST, clamp(lit * 0.75 + grain * 0.45 - 0.1, 0.0, 1.0));
		float sw = sin(atan(p.y, p.x) * 3.0 + length(p) * 0.3 - u * 22.0 + stp);
		dust = mix(dust, FY_PINK, 0.3 * smoothstep(0.55, 1.0, sw) * step(length(p), cr * 0.85));
		if (swell) {
			float lp = length(p);
			fy_glow(acc, FY_LAVENDER, (exp(-pow((lp - cr * 1.3) / 2.2, 2.0)) + 0.6 * exp(-pow((lp - cr * 1.6) / 1.8, 2.0))) * fade * 1.2);
		}
		fy_over(acc, FY_PLUM, fy_fill(d - 1.6, 1.0) * fade * 0.85);
		fy_over(acc, dust, fy_fill(d, 1.0) * fade);
		for (int k = 0; k < 3; k++) {
			float fk = float(k);
			float ak = seed * 6.28 + fk * 2.1 + stp * 1.3;
			vec2 pos = c + vec2(cos(ak), sin(ak)) * cr * (0.85 + 0.7 * u);
			vec3 sc = k == 0 ? vec3(1.0) : (k == 1 ? FY_PINK : FY_SILVER);
			float st = fy_star5(fy_rot(q - pos, u * 5.0 + fk), 5.0 * (1.0 - u * 0.4));
			fy_over(acc, FY_PLUM, fy_fill(st - 1.0, 1.0) * fade);
			fy_over(acc, sc, fy_fill(st, 1.0) * fade);
		}
		float hit_t = smoothstep(0.0, 0.12, u) * (1.0 - smoothstep(0.3, 0.65, u));
		vec2 hp = q - vec2(R * 0.95, 0.0);
		float rays = max(fy_rays4(fy_rot(hp, 0.4 + seed), 15.0, 3.0), fy_rays4(fy_rot(hp, 1.19 + seed), 10.0, 2.5));
		fy_glow(acc, vec3(1.0), rays * hit_t * 1.6);
		fy_glow(acc, FY_ROSE, exp(-dot(hp, hp) / 70.0) * hit_t * 1.1);
		for (int k = 0; k < 3; k++) {
			float y = (float(k) - 1.0) * 6.0;
			float x0 = c.x + cr * 0.9;
			float x1 = R * 0.85;
			float m = step(x0, q.x) * step(q.x, x1);
			fy_over(acc, FY_BLUSH, fy_line(q.y - y * (1.0 + (q.x - x0) / max(R, 1.0)), 0.7) * m * hit_t * 0.9);
		}
	} else if (mode < 2.5) {
		// Voz Desarmante: anel sonoro lavanda com dois ecos atrás e um fio claro; notas sobem do anel (evoluída: corações).
		float R = S.x * 0.5 / FY_PAD;
		bool evo = par >= 9.5;
		float rr = R * (0.78 + 0.22 * fy_ease(u / 0.5));
		float fade = 1.0 - smoothstep(0.35, 1.0, u);
		for (int k = 0; k < 3; k++) {
			float fk = float(k);
			float rk = rr - fk * 7.0 * (1.0 + u);
			fy_glow(acc, k == 0 ? FY_LAVENDER : FY_LILAC, exp(-pow((l - rk) / (2.6 - fk * 0.6), 2.0)) * fade * (0.85 - 0.25 * fk));
		}
		fy_glow(acc, FY_BLUSH, exp(-pow((l - rr) / 1.1, 2.0)) * fade * 0.4);
		for (int k = 0; k < 4; k++) {
			float fk = float(k);
			float ang = seed * 6.28 + fk * 1.571 + u * 0.7;
			vec2 pos = vec2(cos(ang) * rr, sin(ang) * rr * sq) - vec2(0.0, 5.0 + u * 12.0);
			vec2 p = q - pos;
			if (evo) {
				float hd = fy_heart(p, 4.5);
				fy_over(acc, FY_PLUM, fy_fill(hd - 1.0, 1.0) * fade);
				fy_over(acc, FY_ROSE, fy_fill(hd, 1.0) * fade);
			} else {
				float head = length((p - vec2(-2.0, 3.5)) * vec2(1.0, 1.35)) - 3.0;
				float stem = max(abs(p.x - 0.6) - 0.8, abs(p.y + 2.0) - 6.0);
				float flag = abs(p.y + 7.5 - (p.x - 0.6) * 0.8) - 1.0;
				flag = max(flag, max(-(p.x - 0.6), p.x - 4.6));
				float nd = min(head, min(stem, flag));
				fy_over(acc, FY_PLUM, fy_fill(nd - 1.0, 1.0) * fade);
				fy_over(acc, k % 2 == 0 ? FY_SILVER : FY_LAVENDER, fy_fill(nd, 1.0) * fade);
			}
		}
	} else if (mode < 3.5) {
		// Explosão Lunar pousando: clarão branco-lavanda, raios de luar, anel de prata que abre no chão e a purpurina rosa da
		// Fraqueza caindo sobre quem pegou. Na fechadura (P4), anel dourado e o buraco da fechadura acende no meio.
		float R = S.x * 0.5 - 20.0;
		bool lock = par > 0.5;
		vec2 gg = vec2(q.x, q.y / FY_FLAT);
		float lg = length(gg);
		float fade = 1.0 - smoothstep(0.3, 1.0, u);
		float fl = 1.0 - smoothstep(0.0, 0.35, u);
		fy_glow(acc, vec3(1.0), exp(-dot(q, q) / (R * R * 0.08)) * fl * 0.7);
		fy_glow(acc, FY_LAVENDER, exp(-dot(q, q) / (R * R * 0.3)) * fl * 0.4);
		float rr = R * fy_ease(u / 0.4);
		fy_glow(acc, lock ? FY_GOLD : FY_SILVER, exp(-pow((lg - rr) / 3.0, 2.0)) * fade * 1.3);
		fy_glow(acc, lock ? FY_GOLD : FY_PINK, exp(-pow((lg - rr * 0.9) / 8.0, 2.0)) * fade * 0.55);
		float rays = max(fy_rays4(q, R * (0.5 + 0.6 * fy_ease(u / 0.2)), 6.0), fy_rays4(fy_rot(q, 0.785), R * 0.6, 4.0));
		fy_glow(acc, FY_BLUSH, rays * fl * 0.9);
		for (int k = 0; k < 10; k++) {
			float fk = float(k);
			vec2 c = vec2((fy_hash(vec2(fk, seed * 13.0)) - 0.5) * R * 1.6, (fy_hash(vec2(fk, seed * 7.0 + 1.0)) - 0.65) * R * 0.9 + u * 26.0);
			fy_glow(acc, FY_ROSE, fy_sparkle(q - c, 5.0) * fade * smoothstep(0.08, 0.25, u) * 1.4);
		}
		if (lock) {
			float kd = keyhole(q - vec2(0.0, -4.0), 6.0);
			fy_glow(acc, FY_GOLD, fy_fill(kd, 1.5) * fade * 1.4);
		}
	} else if (mode < 4.5) {
		// Quebra Espiritual: fita espiritual lavanda que abre para a frente, miolo claro, vultos que ficam e faíscas rosa; a
		// volta (z: 1) é mais fina e prateada.
		float L = S.x - 40.0;
		bool back = par > 0.5;
		float x = q.x + L * 0.5;
		float t = x / max(L, 1.0);
		float fade = 1.0 - smoothstep(0.3, 1.0, u);
		if (t > -0.05 && t < 1.05) {
			float wv = (back ? 6.0 : 12.0) * smoothstep(-0.05, 0.3, t) * (1.0 - smoothstep(0.98, 1.05, t));
			float wob = (fy_noise(vec2(x * 0.08 - u * 12.0, seed * 9.0)) - 0.5) * 6.0 * t;
			float wn = 0.6 + 0.5 * fy_noise(vec2(x * 0.06 - u * 16.0, seed * 3.0 + q.y * 0.1));
			float d = abs(q.y + wob) - wv * wn;
			vec3 body = back ? FY_SILVER : FY_LAVENDER;
			fy_glow(acc, body, fy_fill(d, 5.0) * fade * 0.45 * (0.3 + 0.7 * t));
			fy_glow(acc, FY_BLUSH, fy_fill(abs(q.y + wob * 0.5) - wv * 0.28, 2.0) * fade * 0.55 * (0.3 + 0.7 * t));
			fy_over(acc, back ? FY_SILVER : FY_LAVENDER, fy_fill(d + 1.0, 1.5) * fade * 0.25 * t);
		}
		if (!back) {
			for (int k = 0; k < 3; k++) {
				float fk = float(k);
				vec2 p = q - vec2(L * (0.2 + 0.25 * fk) - L * 0.5, 0.0);
				float ed = length(p * vec2(0.55, 1.0)) - 11.0;
				fy_glow(acc, FY_SILVER, fy_fill(ed, 4.0) * fade * 0.22 * (fk + 1.0) / 3.0);
			}
			vec2 hp = q - vec2(L * 0.5, 0.0);
			fy_glow(acc, FY_BLUSH, exp(-dot(hp, hp) / 90.0) * fade * 0.5);
		}
		for (int k = 0; k < 6; k++) {
			float fk = float(k);
			vec2 c = vec2((fy_hash(vec2(fk, seed * 17.0)) - 0.5) * L, (fy_hash(vec2(fk, seed * 5.0 + 2.0)) - 0.5) * 26.0 - u * 12.0);
			fy_glow(acc, FY_PINK, fy_sparkle(q - c, 4.5) * fade * 1.2);
		}
	} else if (mode < 5.5) {
		// Soco da Quebra (estrela branca no começo) e o voo do inimigo lançado (três riscos rosa até onde ele caiu).
		float L = S.x - 30.0;
		float fade = 1.0 - smoothstep(0.35, 1.0, u);
		float reach = L * fy_ease(u / 0.25);
		for (int k = 0; k < 3; k++) {
			float y = (float(k) - 1.0) * 7.0;
			float x = q.x + L * 0.5;
			float m = step(6.0, x) * step(x, reach) * (x / max(L, 1.0));
			fy_over(acc, k == 1 ? FY_BLUSH : FY_PINK, fy_line(q.y - y, 0.9) * m * fade * 0.85);
		}
		vec2 hp = q - vec2(-L * 0.5 + 2.0, 0.0);
		float hit_t = 1.0 - smoothstep(0.0, 0.45, u);
		float big = 0.5 + 0.5 * fy_ease(u / 0.1);
		float rays = max(fy_rays4(fy_rot(hp, 0.3), 19.0 * big, 4.0), fy_rays4(fy_rot(hp, 1.09), 12.0 * big, 3.0));
		fy_glow(acc, vec3(1.0), rays * hit_t * 1.5);
		fy_glow(acc, FY_ROSE, exp(-dot(hp, hp) / 100.0) * hit_t * 1.2);
		if (L > 4.0) {
			vec2 ep = q - vec2(L * 0.5, 0.0);
			fy_glow(acc, FY_BLUSH, sparkle_ring(ep, 9.0, 5.0, seed, u * 3.0, 5.0, 1.0) * fade * smoothstep(0.15, 0.3, u));
		}
	} else if (mode < 6.5) {
		// Fechadura que salta: oito fadas (luzes) espiralam do anel para dentro, o anel aperta e o cadeado-coração acende no
		// meio. Sem pisar (z: 2), o anel só se desfaz.
		float R = S.x * 0.5 - 16.0;
		bool expire = par > 1.5;
		vec2 gg = vec2(q.x, q.y / FY_FLAT);
		float lg = length(gg);
		float conv = fy_ease(u / 0.35);
		float fade = 1.0 - smoothstep(0.5, 1.0, u);
		float rr = R * (1.0 - 0.12 * conv);
		fy_glow(acc, FY_SILVER, exp(-pow((lg - rr) / 2.2, 2.0)) * fade * (expire ? 0.5 : 1.1));
		fy_glow(acc, FY_PINK, exp(-pow((lg - rr) / 7.0, 2.0)) * fade * (expire ? 0.2 : 0.5));
		if (!expire) {
			float lights = 1.0 - smoothstep(0.32, 0.45, u);
			for (int k = 0; k < 8; k++) {
				float a = float(k) / 8.0 * FY_TAU + conv * 2.2 + seed * 6.28;
				vec2 pos = vec2(cos(a), sin(a) * FY_FLAT) * R * (1.0 - 0.8 * conv);
				vec2 d = q - pos;
				fy_glow(acc, FY_PINK, exp(-dot(d, d) / 20.0) * lights * 1.4);
				fy_glow(acc, vec3(1.0), exp(-dot(d, d) / 3.0) * lights);
			}
			float on = smoothstep(0.28, 0.42, u);
			float sc = 0.9 + 0.6 * on;
			vec2 lp = q - vec2(0.0, -16.0 - 5.0 * u);
			float body = fy_heart(lp - vec2(0.0, 3.0 * sc), 8.0 * sc);
			float shackle = max(abs(length(lp - vec2(0.0, -3.0 * sc)) - 5.0 * sc) - 1.5 * sc, lp.y + 3.0 * sc);
			float hole = keyhole(lp - vec2(0.0, 4.0 * sc), 2.4 * sc);
			float show = on * fade;
			fy_glow(acc, FY_PINK, exp(-dot(lp, lp) / (200.0 * sc)) * show * 1.2);
			fy_over(acc, FY_PLUM, fy_fill(min(body, shackle) - 1.2, 1.0) * show);
			fy_over(acc, FY_SILVER, fy_fill(shackle, 1.0) * show);
			fy_over(acc, mix(FY_ROSE, FY_PINK, smoothstep(6.0, -6.0, lp.y)), fy_fill(body, 1.0) * show);
			fy_over(acc, FY_PLUM, fy_fill(hole, 1.0) * show);
			fy_glow(acc, FY_BLUSH, exp(-dot(lp, lp) / 40.0) * (1.0 - smoothstep(0.35, 0.55, u)) * on * 0.6);
		} else {
			fy_glow(acc, FY_BLUSH, sparkle_ring(gg, rr, 8.0, seed, u * 4.0, 5.0, FY_FLAT) * fade);
		}
	} else if (mode < 7.5) {
		// Estouro da Névoa Densa: a névoa sai num anel fofo rosa-lavanda com purpurina e um clarão no meio.
		float R = S.x * 0.5 - 40.0;
		vec2 gg = vec2(q.x, q.y / FY_FLAT);
		float lg = length(gg);
		float rr = R * (0.5 + 0.5 * fy_ease(u / 0.5));
		float fade = 1.0 - smoothstep(0.3, 1.0, u);
		float n = fy_fbm(vec2(atan(gg.y, gg.x) * 2.5, lg * 0.05 - u * 3.0) + seed * 10.0);
		float puff = exp(-pow((lg - rr) / (10.0 + 12.0 * n), 2.0));
		fy_over(acc, mix(FY_LAVENDER, FY_PINK, n), puff * fade * 0.55);
		fy_glow(acc, FY_BLUSH, puff * fade * 0.15);
		fy_glow(acc, FY_PINK, exp(-lg * lg / (R * R * 0.12)) * (1.0 - smoothstep(0.0, 0.3, u)) * 0.45);
		fy_glow(acc, FY_BLUSH, sparkle_ring(gg, rr, 12.0, seed, u * 5.0, 7.0, FY_FLAT) * fade * 1.2);
	} else if (mode < 8.5) {
		// Cura do Beijo: luz verde-rosada, anel que abre e corações que sobem; com o Luar (P2) uma lua prateada acima.
		bool moon = par >= 9.5;
		float k = clamp(mod(par, 10.0), 0.0, 1.0);
		float fade = 1.0 - smoothstep(0.45, 1.0, u);
		vec2 p0 = q - vec2(0.0, 6.0);
		float lq = length(p0 * vec2(1.0, 1.2));
		fy_glow(acc, mix(FY_MINT, FY_PINK, 0.35), exp(-lq * lq / (260.0 * (0.7 + 0.7 * k))) * fade * 1.2);
		float rr = 8.0 + (20.0 + 10.0 * k) * fy_ease(u / 0.5);
		fy_glow(acc, FY_MINT, exp(-pow((lq - rr) / 2.0, 2.0)) * fade * 0.9);
		for (int j = 0; j < 5; j++) {
			float fj = float(j);
			if (fj < 3.0 + k * 2.0) {
				vec2 c = vec2((fj - 2.0) * 9.0 + sin(u * 8.0 + fj) * 3.0, 10.0 - u * 42.0 - mod(fj * 7.0, 13.0));
				float hd = fy_heart(q - c, 3.6);
				float hf = smoothstep(0.0, 0.15, u) * fade;
				fy_over(acc, FY_PLUM, fy_fill(hd - 0.9, 1.0) * hf * 0.8);
				fy_over(acc, j % 2 == 0 ? FY_PINK : mix(FY_MINT, FY_BLUSH, 0.4), fy_fill(hd, 1.0) * hf);
			}
		}
		if (moon) {
			vec2 mp = q - vec2(0.0, -S.y * 0.5 + 16.0);
			float md = fy_crescent(fy_rot(mp, -0.6), 7.5, 0.42);
			fy_glow(acc, FY_SILVER, exp(-dot(mp, mp) / 120.0) * fade * 0.9);
			fy_over(acc, FY_SILVER, fy_fill(md, 1.0) * fade);
		}
	} else if (mode < 9.5) {
		// Relançamento do Beijo: estouro rosa no Pokémon e o rastro do beijo saindo para o novo alvo.
		float fade = 1.0 - u;
		fy_glow(acc, FY_ROSE, exp(-dot(q, q) / 140.0) * fade * 1.2);
		float rr = 6.0 + 22.0 * fy_ease(u / 0.6);
		fy_glow(acc, FY_PINK, exp(-pow((length(q) - rr) / 2.0, 2.0)) * fade);
		float x = q.x;
		float m = step(0.0, x) * step(x, 34.0);
		fy_glow(acc, FY_BLUSH, fy_fill(abs(q.y) - 2.2 * (1.0 - x / 34.0), 1.0) * m * fade * 1.2);
		float hd = fy_heart(q - vec2(10.0 + 22.0 * u, 0.0), 5.0);
		fy_over(acc, FY_ROSE, fy_fill(hd, 1.0) * fade);
	} else if (mode < 10.5) {
		// Coração que rebate (Encanto Duplo).
		vec2 p = fy_rot(q, sin(u * 12.0) * 0.3);
		float hd = fy_heart(p, 7.0);
		fy_glow(acc, FY_PINK, exp(-dot(q, q) / 50.0) * 0.8);
		fy_over(acc, FY_PLUM, fy_fill(hd - 1.0, 1.0));
		fy_over(acc, FY_ROSE, fy_fill(hd, 1.0));
		fy_over(acc, FY_BLUSH, fy_fill(length(p - vec2(-3.0, -2.5)) - 1.6, 1.0) * 0.9);
	} else if (mode < 11.5) {
		// Fechadura disparada por fora: anel que acende, a fechadura e quatro brilhos (dourado quando foi a lua, P4).
		bool moon = par > 0.5;
		float fade = 1.0 - smoothstep(0.3, 1.0, u);
		vec3 col = moon ? FY_GOLD : FY_SILVER;
		float rr = 8.0 + 18.0 * fy_ease(u / 0.4);
		fy_glow(acc, col, exp(-pow((length(q) - rr) / 2.0, 2.0)) * fade * 1.2);
		fy_glow(acc, FY_PINK, exp(-dot(q, q) / 160.0) * fade);
		float kd = keyhole(q, 5.0);
		fy_over(acc, FY_PLUM, fy_fill(kd - 1.2, 1.0) * fade);
		fy_over(acc, col, fy_fill(kd, 1.0) * fade);
		for (int k = 0; k < 4; k++) {
			float a = float(k) * 1.571 + 0.785;
			vec2 c = vec2(cos(a), sin(a)) * rr * 0.9;
			fy_glow(acc, vec3(1.0), fy_sparkle(q - c, 5.0) * fade);
		}
	} else if (mode < 12.5) {
		// P1: as pétalas acendem no clarão: oito pétalas de luz giram em volta e um anel claro.
		float R = S.x * 0.5 / FY_PAD;
		float fade = 1.0 - smoothstep(0.3, 1.0, u);
		fy_glow(acc, FY_BLUSH, exp(-pow((l - R * 0.95) / 2.5, 2.0)) * fade * 0.9);
		for (int k = 0; k < 8; k++) {
			float a = float(k) * 0.785 + u * 1.6 + seed * 6.0;
			vec2 c = vec2(cos(a), sin(a) * sq) * R * (0.7 + 0.25 * u);
			vec2 p = fy_rot(q - c, -a - 1.2);
			float pd = fy_petal(p, 8.0, 3.2);
			fy_glow(acc, FY_PINK, fy_fill(pd, 1.5) * fade * 1.3);
			fy_glow(acc, vec3(1.0), fy_sparkle(q - c, 6.0) * fade);
		}
	} else if (mode < 13.5) {
		// Saída do Vento de Fada: uma coroa de pétalas abre girando; evoluído, duas coroas em sentidos opostos (a flor).
		bool twin = par > 0.5;
		float fade = 1.0 - smoothstep(0.25, 0.7, u);
		float lq = length(q);
		float a0 = atan(q.y, q.x);
		fy_glow(acc, FY_BLUSH, exp(-lq * lq / 160.0) * (1.0 - smoothstep(0.0, 0.4, u)) * 1.1);
		for (int j = 0; j < 2; j++) {
			if (j == 1 && !twin) {
				break;
			}
			float dir = j == 0 ? 1.0 : -1.0;
			float rr = (10.0 + 30.0 * fy_ease(u / 0.6)) * (j == 0 ? 1.0 : 0.72);
			float rot = dir * u * 2.6 + float(j) * 0.39;
			float sector = FY_TAU / 8.0;
			float la = mod(a0 - rot + sector * 0.5, sector) - sector * 0.5;
			vec2 p = vec2(cos(la), sin(la)) * lq - vec2(rr, 0.0);
			float pd = fy_petal(p, 9.0, 3.6);
			vec3 pc = j == 0 ? mix(FY_ROSE, FY_BLUSH, smoothstep(-9.0, 9.0, p.x)) : mix(FY_LAVENDER, FY_BLUSH, smoothstep(-9.0, 9.0, p.x));
			fy_over(acc, FY_PLUM, fy_fill(pd - 1.0, 1.0) * fade * 0.7);
			fy_over(acc, pc, fy_fill(pd, 1.0) * fade);
		}
		if (twin) {
			fy_glow(acc, vec3(1.0), fy_sparkle(q, 10.0 * (1.0 - u)) * 1.2);
		}
	} else if (mode < 14.5) {
		// Selo do Encanto: coração que bate sobre o alvo e três coraçõezinhos em órbita; com o Geocontrol (P6), maior e com
		// brilhos dourados.
		bool geo = par > 0.5;
		float show = smoothstep(0.0, 0.08, u) * (1.0 - smoothstep(0.85, 1.0, u));
		float beat = 1.0 + 0.12 * pow(abs(sin(TIME * 7.0)), 4.0);
		float hs = (geo ? 9.5 : 7.5) * beat;
		vec2 p = q - vec2(0.0, 2.0);
		float hd = fy_heart(p, hs);
		fy_glow(acc, geo ? FY_GOLD : FY_PINK, exp(-dot(p, p) / (hs * hs * 3.0)) * show * 0.8);
		fy_over(acc, FY_PLUM, fy_fill(hd - 1.4, 1.0) * show);
		fy_over(acc, mix(FY_ROSE, FY_PINK, smoothstep(hs, -hs, p.y)), fy_fill(hd, 1.0) * show);
		fy_over(acc, FY_BLUSH, fy_fill(length((p - vec2(-hs * 0.4, -hs * 0.35)) * vec2(1.0, 1.4)) - hs * 0.22, 1.0) * show * 0.9);
		for (int k = 0; k < 3; k++) {
			float a = TIME * 4.0 + float(k) * 2.094;
			vec2 c = vec2(cos(a) * hs * 1.9, sin(a) * hs * 0.6 + hs * 0.9);
			float sd = fy_heart(q - c, 2.6);
			fy_over(acc, k == 0 ? FY_BLUSH : FY_PINK, fy_fill(sd, 1.0) * show * (sin(a) > -0.2 ? 1.0 : 0.6));
			if (geo) {
				fy_glow(acc, FY_GOLD, fy_sparkle(q - c * 1.25, 4.0) * show);
			}
		}
	} else if (mode < 35.0) {
		// Acertos pequenos.
		float v = floor(par + 0.5);
		float fade = 1.0 - smoothstep(0.35, 1.0, u);
		if (v < 0.5) {
			// pétala: quatro pétalas voam do acerto
			for (int k = 0; k < 4; k++) {
				float a = seed * 6.28 + float(k) * 1.571;
				vec2 c = vec2(cos(a), sin(a)) * (3.0 + 14.0 * fy_ease(u));
				vec2 p = fy_rot(q - c, -a - u * 3.0);
				float pd = fy_petal(p, 4.5, 2.0);
				fy_over(acc, FY_ROSE, fy_fill(pd, 1.0) * fade);
			}
			fy_glow(acc, FY_BLUSH, fy_sparkle(q, 9.0 * (1.0 - u)) * 1.3);
		} else if (v < 1.5) {
			// marca do beijo: coração que estala e um anel rosa
			float hs = 4.0 + 5.0 * fy_ease(u / 0.3);
			float hd = fy_heart(q, hs);
			fy_glow(acc, FY_PINK, exp(-pow((length(q) - hs * 2.0) / 1.8, 2.0)) * fade);
			fy_over(acc, FY_PLUM, fy_fill(hd - 1.0, 1.0) * fade * 0.8);
			fy_over(acc, FY_ROSE, fy_fill(hd, 1.0) * fade);
		} else if (v < 2.5) {
			// coração do Encanto: anel de coração e cinco coraçõezinhos que saem
			fy_glow(acc, FY_ROSE, exp(-pow((length(q) - 4.0 - 14.0 * fy_ease(u / 0.5)) / 2.0, 2.0)) * fade * 1.2);
			for (int k = 0; k < 5; k++) {
				float a = float(k) * 1.2566 - 1.571;
				vec2 c = vec2(cos(a), sin(a)) * (4.0 + 13.0 * fy_ease(u));
				fy_over(acc, FY_PINK, fy_fill(fy_heart(q - c, 2.6), 1.0) * fade);
			}
		} else if (v < 3.5) {
			// lasca da lua: brilho prateado
			fy_glow(acc, vec3(1.0), fy_sparkle(fy_rot(q, 0.4), 12.0 * (1.0 - u * 0.6)) * fade * 1.4);
			fy_glow(acc, FY_LAVENDER, exp(-pow((length(q) - 10.0 * fy_ease(u)) / 1.8, 2.0)) * fade);
		} else if (v < 4.5) {
			// nuvem: um tufo de poeira e uma estrelinha
			float d = cloud(q, 6.0 + 6.0 * fy_ease(u), u, seed);
			fy_over(acc, FY_DUST, fy_fill(d, 1.0) * fade * 0.9);
			float st = fy_star5(fy_rot(q - vec2(6.0, -6.0 - 6.0 * u), u * 4.0), 4.0);
			fy_over(acc, vec3(1.0), fy_fill(st, 1.0) * fade);
		} else if (v < 5.5) {
			// atordoado pelo clarão: três estrelas prateadas giram
			float show = smoothstep(0.0, 0.1, u) * (1.0 - smoothstep(0.8, 1.0, u));
			for (int k = 0; k < 3; k++) {
				float a = u * 12.0 + float(k) * 2.094;
				vec2 c = vec2(cos(a) * 11.0, sin(a) * 3.5);
				float st = fy_star5(q - c, 3.6);
				fy_over(acc, FY_LILAC, fy_fill(st - 0.9, 1.0) * show);
				fy_over(acc, sin(a) > 0.0 ? vec3(1.0) : FY_SILVER, fy_fill(st, 1.0) * show);
			}
		} else {
			// Voz evoluída: coração que estoura no teto da Fraqueza
			float hd = fy_heart(q, 5.0 + 3.0 * fy_ease(u / 0.3));
			fy_glow(acc, FY_LAVENDER, exp(-pow((length(q) - 6.0 - 12.0 * fy_ease(u / 0.5)) / 2.0, 2.0)) * fade * 1.2);
			fy_over(acc, FY_PLUM, fy_fill(hd - 1.0, 1.0) * fade);
			fy_over(acc, FY_ROSE, fy_fill(hd, 1.0) * fade);
		}
	} else if (mode < 40.5) {
		// Marca da lua no chão: poça de luz rosa, anel de prata e brilhos que somem (dourado na fechadura, P4).
		float R = S.x * 0.5 / FY_PAD;
		bool lock = par > 0.5;
		float fade = 1.0 - smoothstep(0.2, 1.0, u);
		fy_glow(acc, FY_PINK, (1.0 - smoothstep(0.0, R, l)) * fade * 0.35);
		fy_glow(acc, lock ? FY_GOLD : FY_SILVER, exp(-pow((l - R * 0.95) / 2.0, 2.0)) * fade * 0.9);
		fy_glow(acc, FY_BLUSH, sparkle_ring(g, R * 0.6, 7.0, seed, TIME + seed * 9.0, 5.0, sq) * fade);
	} else if (mode < 41.5) {
		// Anel que prende: dois anéis de luz girando, corações-runa no anel e elos apontando para dentro.
		float R = S.x * 0.5 / FY_PAD;
		float show = smoothstep(0.0, 0.08, u) * (1.0 - smoothstep(0.75, 1.0, u));
		float a = atan(g.y, g.x);
		fy_glow(acc, FY_PINK, exp(-pow((l - R) / 2.0, 2.0)) * show * 1.1);
		float dash = step(0.45, fract(a / FY_TAU * 24.0 - TIME * 0.8));
		fy_glow(acc, FY_SILVER, exp(-pow((l - R * 0.9) / 1.2, 2.0)) * dash * show);
		float sector = FY_TAU / 8.0;
		float la = mod(a + TIME * 0.6 + sector * 0.5, sector) - sector * 0.5;
		vec2 lp = vec2(cos(la), sin(la)) * l;
		float link = max(abs(lp.y) - 1.4, abs(lp.x - R * 0.78) - R * 0.07);
		fy_glow(acc, FY_LAVENDER, fy_fill(link, 1.2) * show * 1.1);
		for (int k = 0; k < 6; k++) {
			float ha = float(k) * 1.047 - TIME * 0.6;
			vec2 c = vec2(cos(ha) * R, sin(ha) * R * sq);
			fy_over(acc, FY_ROSE, fy_fill(fy_heart(q - c, 3.2), 1.0) * show);
		}
	} else if (mode < 42.5) {
		// Puxão da fechadura evoluída: três braços em espiral correm para o anel.
		float R = S.x * 0.5 / FY_PAD;
		float fade = 1.0 - smoothstep(0.5, 1.0, u);
		float a = atan(g.y, g.x);
		float arms = pow(0.5 + 0.5 * sin(a * 3.0 + l * 0.09 + u * 16.0), 8.0);
		float band = smoothstep(R * 0.3, R * 0.5, l) * (1.0 - smoothstep(R * (1.0 - 0.5 * u), R * (1.05 - 0.5 * u), l));
		fy_glow(acc, FY_LAVENDER, arms * band * fade * 1.1);
		fy_glow(acc, FY_PINK, exp(-pow((l - R * (1.0 - 0.55 * fy_ease(u))) / 2.5, 2.0)) * fade * 0.8);
	} else if (mode < 43.5) {
		// P7: onda rosa que corre pela névoa e brilhos na frente da onda.
		float R = S.x * 0.5 / FY_PAD;
		float fade = 1.0 - smoothstep(0.4, 1.0, u);
		float rr = R * fy_ease(u / 0.7);
		float band = exp(-pow((l - rr) / 6.0, 2.0));
		fy_glow(acc, FY_ROSE, band * fade * 0.9 * step(l, R * 1.02));
		fy_glow(acc, FY_BLUSH, sparkle_ring(g, rr, 12.0, seed, u * 4.0, 6.0, sq) * fade);
	} else if (mode < 55.0) {
		// Fraqueza: anel rosa-prata no pé com 6 pontos (acesos = acúmulos) e purpurina rosa que escorre do corpo para o chão;
		// mais pontos acesos e mais purpurina com mais acúmulos.
		float n = clamp(floor(par + 0.5), 1.0, 6.0);
		float k = n / 6.0;
		float show = smoothstep(0.0, 0.15, u) * (1.0 - smoothstep(0.8, 1.0, u));
		vec2 f = q - vec2(0.0, 12.0);
		float e = length(f * vec2(1.0, 2.6));
		fy_glow(acc, FY_ROSE, exp(-pow((e - 13.0) / 1.3, 2.0)) * show * (0.35 + 0.4 * k));
		fy_glow(acc, FY_PINK, exp(-pow((e - 13.0) / 4.0, 2.0)) * show * 0.15 * k);
		for (int j = 0; j < 6; j++) {
			float fj = float(j);
			float a = fj / 6.0 * FY_TAU + 0.52;
			vec2 c = vec2(cos(a) * 13.0, sin(a) * 5.0 + 12.0);
			vec2 d = q - c;
			if (fj < n) {
				fy_glow(acc, FY_BLUSH, fy_sparkle(d, 3.4) * show * 1.2);
				fy_glow(acc, FY_ROSE, exp(-dot(d, d) / 4.0) * show);
			} else {
				fy_glow(acc, FY_SILVER, exp(-dot(d, d) / 1.6) * show * 0.35);
			}
		}
		for (int j = 0; j < 8; j++) {
			float fj = float(j);
			if (fj < 1.0 + n) {
				float hx = fy_hash(vec2(fj, seed * 31.0));
				float hy = fy_hash(vec2(fj + 7.0, seed * 17.0));
				float t = fract(u + hy);
				vec2 c = vec2((hx - 0.5) * 20.0, -12.0 + hy * 4.0 + t * 22.0);
				fy_glow(acc, fj < 3.0 ? FY_ROSE : FY_PINK, fy_sparkle(q - c, 2.8) * sin(t * 3.14159) * show * 1.1);
			}
		}
	} else if (mode < 60.5) {
		// Lua caindo: o disco prateado com a borda de crescente acesa desce acelerando, com halo lavanda e rastro de purpurina.
		float H = S.y;
		float uu = clamp(u, 0.0, 1.0);
		float my = -H * 0.5 + 22.0 + (H - 42.0) * uu * uu;
		vec2 p = q - vec2(0.0, my);
		float Rm = 11.0 + 5.0 * uu;
		float appear = smoothstep(0.0, 0.12, uu);
		fy_glow(acc, FY_LAVENDER, exp(-dot(p, p) / (Rm * Rm * 3.0)) * 0.7 * appear);
		if (q.y < my) {
			float t = (my - q.y) / 80.0;
			if (t < 1.0) {
				float wd = Rm * 0.7 * (1.0 - t) + 0.5;
				fy_glow(acc, FY_PINK, exp(-q.x * q.x / (wd * wd)) * (1.0 - t) * 0.45 * appear);
			}
		}
		for (int k = 0; k < 6; k++) {
			float fk = float(k);
			float h = fy_hash(vec2(fk, seed * 11.0 + 4.0));
			float t = fract(fk / 6.0 + TIME * 1.5);
			vec2 c = vec2((h - 0.5) * Rm * 1.6, my - Rm - t * 70.0);
			fy_glow(acc, k % 2 == 0 ? FY_BLUSH : FY_PINK, fy_sparkle(q - c, 4.0 * (1.0 - t)) * (1.0 - t) * appear * 1.2);
		}
		float d = length(p) - Rm;
		vec3 mc = mix(FY_SILVER * 0.86, FY_BLUSH, smoothstep(-Rm, Rm, -p.x - p.y * 0.6));
		float mare = smoothstep(0.58, 0.7, fy_noise(p * 0.3 + seed * 20.0));
		mc = mix(mc, FY_LAVENDER * 0.85, mare * 0.5);
		fy_over(acc, FY_LILAC * 0.7, fy_fill(d - 1.4, 1.0) * appear);
		fy_over(acc, mc, fy_fill(d, 1.0) * appear);
		float cres = fy_crescent(fy_rot(p, 2.5), Rm * 0.96, 0.3);
		fy_glow(acc, vec3(1.0), fy_fill(cres, 1.5) * 0.4 * appear);
	} else if (mode < 61.5) {
		// Alvo da lua no chão: sombra que escurece, anel de prata que se fecha com quatro brilhos e borda pontilhada rosa;
		// na fechadura (P4), dourado com o buraco da fechadura.
		float R = S.x * 0.5 / FY_PAD;
		bool lock = par > 0.5;
		float uu = clamp(u, 0.0, 1.0);
		float a = atan(g.y, g.x);
		fy_over(acc, FY_PLUM * 0.6, (1.0 - smoothstep(0.0, R * (0.2 + 0.5 * uu), l)) * 0.35 * uu);
		float rr = R * (1.25 - 0.3 * uu);
		vec3 col = lock ? FY_GOLD : FY_SILVER;
		fy_glow(acc, col, exp(-pow((l - rr) / 1.6, 2.0)) * (0.35 + 0.55 * uu));
		float dash = step(0.5, fract(a / FY_TAU * 20.0 + uu));
		fy_glow(acc, FY_PINK, exp(-pow((l - R) / 1.0, 2.0)) * dash * 0.5);
		for (int k = 0; k < 4; k++) {
			float ka = float(k) * 1.571 + uu * 2.0;
			vec2 c = vec2(cos(ka) * rr, sin(ka) * rr * sq);
			fy_glow(acc, vec3(1.0), fy_sparkle(q - c, 6.0) * (0.4 + 0.6 * uu));
		}
		if (lock) {
			fy_glow(acc, FY_GOLD, fy_fill(keyhole(q, 5.0), 1.2) * (0.5 + 0.5 * uu));
		}
	} else if (mode < 62.5) {
		// Fechadura armada: anel de fadas no chão (círculo rosa fino e seis fadinhas de luz com asas que giram e flutuam);
		// apagada e crescendo até armar. Evoluída, o anel pontilhado do puxão em volta (o quad já vem 1,6× maior).
		bool evo = par >= 9.5;
		float armed = clamp(mod(par, 10.0), 0.0, 1.0);
		float clock = fx.x;
		float R = S.x * 0.5 / FY_PAD / (evo ? 1.6 : 1.0);
		float rr = R * (0.6 + 0.4 * armed);
		fy_glow(acc, FY_PINK, exp(-pow((l - rr) / 1.3, 2.0)) * (0.3 + 0.5 * armed));
		fy_glow(acc, FY_SILVER, exp(-pow((l - rr * 0.92) / 0.8, 2.0)) * 0.35 * armed);
		fy_over(acc, FY_PINK, (1.0 - smoothstep(rr * 0.7, rr, l)) * 0.07 * armed);
		for (int k = 0; k < 6; k++) {
			float fk = float(k);
			float a = fk * 1.047 + clock * 0.7 + seed * 6.28;
			vec2 c = vec2(cos(a) * rr, sin(a) * rr * sq) - vec2(0.0, 6.0 + 2.0 * sin(clock * 3.0 + fk));
			vec2 d = q - c;
			fy_glow(acc, FY_PINK, exp(-dot(d, d) / 7.0) * (0.5 + 0.7 * armed));
			fy_glow(acc, vec3(1.0), exp(-dot(d, d) / 1.6) * (0.4 + 0.6 * armed));
			float flap = 0.35 + 0.65 * abs(sin(clock * 18.0 + fk * 1.7));
			vec2 wl = (d - vec2(-2.6, -1.4)) * vec2(1.0 / flap, 1.6);
			vec2 wr = (d - vec2(2.6, -1.4)) * vec2(1.0 / flap, 1.6);
			fy_glow(acc, FY_LAVENDER, (fy_fill(length(wl) - 2.2, 1.0) + fy_fill(length(wr) - 2.2, 1.0)) * 0.55 * armed);
		}
		fy_glow(acc, FY_PINK, fy_fill(keyhole(q - vec2(0.0, -2.0), 3.6), 1.0) * 0.35 * armed);
		if (evo) {
			float a = atan(g.y, g.x);
			float dots = step(0.6, fract(a / FY_TAU * 36.0 - clock * 0.3));
			fy_glow(acc, FY_LAVENDER, exp(-pow((l - R * 1.6) / 1.0, 2.0)) * dots * 0.5 * armed);
		}
	} else {
		// Névoa Encantada: bruma de chão rosa-lavanda que se mexe devagar, borda bem marcada no raio (onde a lógica fere),
		// purpurina que pisca dentro e, a cada tique, um anel claro que corre do meio para a borda. Evoluída: mais densa.
		bool evo = par >= 9.5;
		float shown = clamp(mod(par, 10.0), 0.0, 1.0);
		float clock = fx.x;
		float pulse = clamp(fx.y, 0.0, 1.0);
		float R = S.x * 0.5 / FY_PAD;
		float n = fy_fbm(g * 0.035 + vec2(clock * 0.25, clock * 0.12));
		float n2 = fy_fbm(g * 0.06 - vec2(clock * 0.18, -clock * 0.1) + 5.0);
		float edge = R * (0.96 + 0.06 * (n - 0.5));
		float inside = 1.0 - smoothstep(edge - 16.0, edge, l);
		float dens = (0.3 + 0.9 * n * n2) * inside;
		fy_over(acc, mix(FY_LAVENDER, FY_PINK, n2), dens * (evo ? 0.55 : 0.42) * shown);
		fy_glow(acc, FY_PINK, exp(-pow((l - edge) / 2.4, 2.0)) * 0.6 * shown);
		fy_glow(acc, FY_BLUSH, exp(-pow((l - edge) / 0.9, 2.0)) * 0.4 * shown);
		if (evo) {
			fy_glow(acc, FY_LAVENDER, exp(-pow((l - edge * 0.92) / 1.2, 2.0)) * 0.35 * shown);
		}
		vec2 cp = g / 18.0;
		vec2 ci = floor(cp);
		vec2 cf = fract(cp) - 0.5;
		float h = fy_hash(ci + 3.1);
		vec2 off = vec2(fy_hash(ci + 1.7), fy_hash(ci + 9.2)) - 0.5;
		float tw = pow(0.5 + 0.5 * sin(clock * 3.0 + h * 40.0), 6.0);
		vec2 sd = (cf - off * 0.5) * 18.0;
		sd.y *= sq;
		fy_glow(acc, FY_BLUSH, fy_sparkle(sd, 4.5) * tw * inside * shown * step(0.5, h) * 1.3);
		float pr = R * (1.0 - pulse);
		fy_glow(acc, FY_ROSE, exp(-pow((l - pr) / 5.0, 2.0)) * pulse * 0.45 * shown * inside);
	}

	acc = clamp(acc, 0.0, 4.0);
	if (acc.a <= 0.002 && max(acc.r, max(acc.g, acc.b)) <= 0.004) {
		discard;
	}
	COLOR = vec4(min(acc.rgb, vec3(2.0)), clamp(acc.a, 0.0, 1.0));
	COLOR *= attack_alpha;
}
