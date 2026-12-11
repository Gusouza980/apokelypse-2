shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;
global uniform float attack_alpha; // opacidade dos golpes (Configurações)

// Golpes de Gelo (plano 2026-12-08-golpes-gelo, T6). Desenho do Godot, liso: branco-azulado, azul-glacial e ciano, cristais facetados
// que brilham e refratam (faces de tons diferentes, aresta branca e reflexo que corre), geada que se espalha, neblina fria, estilhaços,
// sopro de vapor; o Raio Aurora e o Velo Aurora nas cores da aurora boreal (verde-ciano a violeta). Alfa pré-multiplicado: o que é luz
// soma (alfa 0) e o que é gelo/neve cobre, na mesma passada. Peças em ice_common.gdshaderinc (usa as ferramentas de dark_common).
// INSTANCE_CUSTOM: x = progresso 0..1 (idade / vida), y = seed, z = parâmetro, w = modo. Quads girados têm +x para a frente.
// Chão: quad = 2 × raio × IC_PAD, achatado 0,8.
// FireFx, ar:
//   0 Raio de Gelo: núcleo branco com hélices frias, cristais que brotam ao longo do raio e se desfazem, neblina e estalo na ponta
//     (girado; z: 1 evoluído); (comprimento + 40) × (2 × largura + 56)
//   1 Raio Aurora: cortinas de aurora com raios verticais, do verde-ciano ao violeta, e fio claro no meio (girado; z: 1 evoluído);
//     (comprimento + 40) × (2 × largura + 70)
//   2 Neve em Pó: anel de neve em pó que gira e abre, flocos que piscam (z: 1 evoluída); 2 × (raio + 22), achatado 0,8
//   3 bola do Granizo que estoura no chão: clarão, lascas que voam e caem, pó de neve e anel de geada (z: 1 com o campo do Alude);
//     2 × (raio + 24), chão 8 px abaixo do centro
//   4 cristal da Ventisca (vive a espera do estouro): aglomerado de cristais que brota do chão, pulsa cada vez mais rápido e racha;
//     64 × 96, chão 12 px acima da borda de baixo
//   5 estouro de gelo (z: 0 cristal da Ventisca, 1 Frio Polar com vapor, 2 avalanche menor do par): clarão, estilhaços e geada;
//     2 × (raio + 30), chão 10 px abaixo do centro
//   6 Liofilização: espinhos de gelo rompem o chão e o vapor sobe (sublimação) (z: 1 evoluída); (2 × raio + 60) × (2 × raio + 90),
//     chão 20 px abaixo do centro
//   7 Nevasca: tempestade de neve que gira e corre para fora (z: 1 evoluída); 2 × (alcance + 30), achatado 0,8
//   8 Sopro Gélido: cone de vapor frio com riscos e cristais que se formam nas bordas (girado; z = abertura + 10 na evoluída;
//     origem 15 px dentro da borda de trás); (alcance + 40) × altura do cone
//   9 Avalanche: muralha de neve com blocos de gelo que rolam para fora (z: 1 evoluída); 2 × (raio + 40), chão 10 px abaixo do centro
//   10 lançamento dos potenciadores (z: 0 Paisagem Nevada, floco-selo e espiral de flocos; 1 Velo Aurora, cortinas que sobem); quad 96
//   11 Carambano: lascas de gelo em cone a partir do alvo (girado; origem 15 px dentro da borda de trás); 150 × 130
// FireFx, acertos (camada própria: podem ser dezenas):
//   30 acerto pequeno (z: 0 estilhaço, 1 pó de neve, 2 lança que racha, 3 quebradiço que estala, 4 brilho de aurora, 5 flor de geada);
//      quad 44 (o estalo, 56)
// FireFx, chão:
//   40 geada que se espalha (Liofilização); 41 onda de frio (Vento Gelado): anel de geada que corre; 42 aviso da Liofilização: o
//   círculo cristaliza da borda para dentro (vive a espera)
// FireFx, estados (camada própria: pode haver centenas):
//   50 Frio (z = acúmulos 0..8 + 16 se quebradiço): geada e cristais no corpo, de leve a forte; rachaduras claras no quebradiço;
//      quad 52 × 64, centro 26 px acima dos pés
//   51 congelado: bloco de gelo facetado com clarão ao fechar e estilhaços ao quebrar; quad 60 × 72, centro 26 px acima dos pés
// AreaSystem, camada viva:
//   60 alvo do Granizo no chão (x = progresso da queda): sombra fria que encolhe e anel; 61 a pedra de granizo caindo (girada no rumo
//   da queda; z = raio da pedra), (rastro + 2 × raio + 8) × (2 × raio + 10), pedra perto da borda da frente; 62 campo de gelo do Alude
//   (x = relógio, z = presença 0..1): placa de gelo que brilha, rachaduras e borda de neve
// IceAura (nó no jogador, mesmo shader; x = relógio, z = acúmulos 1..6 + 10 na passada da frente):
//   70 Paisagem Nevada: flocos que giram em volta e caem, anel de geada nos pés; com 4 ou mais, o floco-selo no chão
//   71 Velo Aurora: cortina de aurora atrás do corpo e véu que cintila na frente; quad 80

#include "res://shaders/dark_common.gdshaderinc"
#include "res://shaders/ice_common.gdshaderinc"

const float IC_PAD = 1.2;

varying vec4 fx;
varying vec2 size_px;

void vertex() {
	fx = INSTANCE_CUSTOM;
	size_px = vec2(length(MODEL_MATRIX[0].xy), length(MODEL_MATRIX[1].xy)) * 64.0;
}

// Lasca que voa de `o` para fora no ângulo `a` (achatado como o chão), subindo e caindo; `k` = índice, `n` = total.
void ic_fly_shard(inout vec4 acc, vec2 q, float a, float dist, float h, float len_, float w, float spin, float alpha) {
	vec2 c = vec2(cos(a) * dist, sin(a) * dist * 0.6 - h);
	vec2 p = dk_rot(q - c, -(a + spin));
	ic_shard(acc, p + vec2(len_ * 0.5, 0.0), len_, w, alpha, 0.5);
}

// Bloco de neve ou de gelo rolando (quadrado de cantos cortados), `s` = meia largura, `ice` 0 neve, 1 gelo.
void ic_block(inout vec4 acc, vec2 p, float s, float ice, float a) {
	vec2 b = abs(p);
	float d = max(max(b.x - s, b.y - s * 0.85), (b.x + b.y) - s * 1.45);
	float body = dk_fill(d, 0.9);
	vec3 top = mix(IC_SNOW, IC_ICE, ice);
	vec3 low = mix(IC_SHADE, IC_BLUE, ice);
	dk_over(acc, mix(top, low, smoothstep(-s, s, p.y + p.x * 0.3)), body * (0.92 - 0.25 * ice) * a);
	dk_glow(acc, IC_WHITE, dk_fill(abs(d + 0.7) - 0.5, 0.6) * step(p.y, 0.0) * 0.5 * a);
	dk_glow(acc, IC_CYAN, exp(-max(d, 0.0) * max(d, 0.0) / 6.0) * 0.25 * ice * a);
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
		// Raio de Gelo: o raio corre da boca à ponta; núcleo branco com duas hélices frias; cristais brotam dos dois lados por onde ele
		// passou, brilham e se desfazem; neblina fria e estalo de geada na ponta.
		bool evo = par > 0.5;
		float L = max(S.x - 40.0, 1.0);
		float hw = max((S.y - 56.0) * 0.25, 4.0);
		float xa = q.x + L * 0.5;
		float head = L * dk_ease(u / 0.14);
		float on = step(xa, head) * smoothstep(-2.0, 4.0, xa);
		float core_f = 1.0 - smoothstep(0.32, 0.62, u);
		float fade = 1.0 - smoothstep(0.7, 1.0, u);
		float dy = abs(q.y + sin(xa * 0.08 - TIME * 20.0) * 0.6);
		dk_glow(acc, IC_BLUE, exp(-dy * dy / (hw * hw * 1.2)) * on * core_f * 0.28);
		dk_glow(acc, IC_CYAN, exp(-dy * dy / (hw * hw * 0.12)) * on * core_f * 0.55);
		dk_over(acc, IC_ICE, exp(-dy * dy / (hw * hw * 0.35)) * on * core_f * 0.22);
		dk_glow(acc, IC_WHITE, dk_fill(dy - hw * (evo ? 0.14 : 0.1), 1.0) * on * core_f * 0.9);
		for (int k = 0; k < 2; k++) {
			float ph = float(k) * 3.1416;
			float y = sin(xa * 0.16 - TIME * 24.0 + ph + seed * 6.0) * hw * 0.7;
			float d = abs(q.y - y) - 0.7;
			dk_glow(acc, k == 0 ? IC_CYAN : IC_BLUE, dk_fill(d, 0.8) * on * core_f * 0.75);
		}
		float sm = dk_fbm(vec2(xa * 0.05 - u * 2.0, q.y * 0.08 + seed * 4.0));
		float band = exp(-q.y * q.y / (hw * hw * 4.0)) * on;
		dk_over(acc, IC_MIST, band * smoothstep(0.35, 0.8, sm) * 0.2 * fade);
		dk_glow(acc, IC_WHITE, band * ic_specks(q + vec2(-u * 40.0, 0.0), 8.0, TIME, seed) * 0.8 * fade);
		// Cristais: um ou dois por célula de `sp` px, nascem quando o raio passa.
		float sp = evo ? 11.0 : 14.0;
		float cell = floor(xa / sp);
		for (int j = -1; j <= 1; j++) {
			float c = cell + float(j);
			for (int m = 0; m < 2; m++) {
				if (m == 1 && !evo) {
					break;
				}
				vec2 hk = vec2(c, float(m) * 17.0 + seed * 13.0);
				float h1 = dk_hash(hk);
				float h2 = dk_hash(hk + 3.7);
				float h3 = dk_hash(hk + 9.1);
				float x0 = (c + 0.5) * sp + (h1 - 0.5) * sp * 0.6;
				if (x0 < 4.0 || x0 > L) {
					continue;
				}
				float side = (h2 < 0.5) == (m == 0) ? 1.0 : -1.0;
				float born = (x0 / L) * 0.14;
				float grow = dk_ease((u - born) / 0.12);
				float len_ = (0.55 + 0.75 * h3) * hw * 1.35 * grow * (1.0 + 0.35 * float(evo));
				float lean = 0.35 + 0.8 * h1;
				float th = side * (1.5708 - lean) + (h3 - 0.5) * 0.3;
				vec2 base = vec2(x0 - L * 0.5, side * hw * 0.15);
				float drift = smoothstep(0.72, 1.0, u) * 6.0;
				vec2 p = dk_rot(q - base - vec2(cos(th), sin(th)) * drift, -th);
				ic_shard(acc, p, len_, 1.8 + 1.6 * h2, fade * step(born, u), fract(u * 1.6 + h1));
			}
		}
		vec2 tp = q - vec2(head - L * 0.5, 0.0);
		float burst = smoothstep(0.12, 0.16, u);
		float rr = 4.0 + hw * 1.6 * dk_ease((u - 0.12) / 0.3);
		dk_glow(acc, IC_CYAN, exp(-pow((length(tp) - rr) / 2.0, 2.0)) * burst * (1.0 - smoothstep(0.3, 0.6, u)) * 0.8);
		dk_glow(acc, IC_WHITE, dk_glint(tp, hw * 1.6) * burst * (1.0 - smoothstep(0.16, 0.4, u)));
		dk_glow(acc, IC_WHITE, dk_glint(q - vec2(-L * 0.5, 0.0), 16.0) * (1.0 - smoothstep(0.0, 0.25, u)));
	} else if (mode < 1.5) {
		// Raio Aurora: três cortinas de aurora ondulam ao longo do raio, com raios verticais e cor que corre do verde-ciano ao violeta;
		// borda de baixo nítida e clara, a de cima se desfaz; fio claro no meio e brilhos.
		bool evo = par > 0.5;
		float L = max(S.x - 40.0, 1.0);
		float hw = max((S.y - 70.0) * 0.25, 4.0);
		float xa = q.x + L * 0.5;
		float head = L * dk_ease(u / 0.16);
		float on = step(xa, head) * smoothstep(-2.0, 6.0, xa) * (1.0 - smoothstep(L - 10.0, L + 4.0, xa) * 0.6);
		float fade = 1.0 - smoothstep(0.45, 1.0, u);
		for (int k = 0; k < 3; k++) {
			float fk = float(k);
			float y = sin(xa * 0.045 + TIME * 3.0 + fk * 2.1 + seed * 6.0) * (hw * 0.6 + 5.0) + (fk - 1.0) * hw * 0.55;
			float dy = q.y - y;
			float prof = dy > 0.0 ? exp(-dy * dy / 5.0) : exp(-dy * dy / (hw * hw * 1.6 + 30.0));
			float rays = 0.55 + 0.45 * sin(xa * 0.9 + fk * 3.0 + TIME * 7.0 + dk_noise(vec2(xa * 0.05, fk + TIME)) * 6.0);
			vec3 col = au_col(xa / L * 1.3 + TIME * 0.2 + fk * 0.3 + seed);
			dk_glow(acc, col, prof * rays * on * fade * (evo ? 0.7 : 0.58));
			dk_glow(acc, evo ? AU_PINK : AU_TEAL, exp(-pow((dy - 2.0) / 1.2, 2.0)) * on * fade * 0.35);
		}
		dk_glow(acc, IC_WHITE, dk_fill(abs(q.y) - 0.6, 0.8) * on * (1.0 - smoothstep(0.2, 0.5, u)) * 0.6);
		dk_glow(acc, au_col(xa / L + TIME * 0.2), exp(-q.y * q.y / (hw * hw * 0.25)) * on * (1.0 - smoothstep(0.2, 0.55, u)) * 0.3);
		dk_glow(acc, IC_WHITE, ic_specks(q + vec2(0.0, TIME * 8.0), 9.0, TIME, seed) * exp(-q.y * q.y / (hw * hw * 6.0)) * on * fade);
		vec2 tp = q - vec2(head - L * 0.5, 0.0);
		dk_glow(acc, au_col(TIME * 0.3), exp(-dot(tp, tp) / (hw * hw * 0.9)) * smoothstep(0.1, 0.16, u) * (1.0 - smoothstep(0.2, 0.55, u)));
		dk_glow(acc, IC_WHITE, dk_glint(q - vec2(-L * 0.5, 0.0), 14.0) * (1.0 - smoothstep(0.0, 0.25, u)));
	} else if (mode < 2.5) {
		// Neve em Pó: um anel de neve em pó gira em volta do Pokémon e abre até o raio, com flocos que piscam e borda fria.
		bool evo = par > 0.5;
		float R = S.x * 0.5 - 22.0;
		vec2 gg = vec2(q.x, q.y * 1.25);
		float lg = length(gg);
		float rr = R * (0.35 + 0.68 * dk_ease(u / 0.55));
		float fade = 1.0 - smoothstep(0.45, 1.0, u);
		float an = atan(gg.y, gg.x) + u * 2.4 + lg * 0.012;
		float pw = dk_fbm(vec2(an * 2.6 + seed * 10.0, lg * 0.05 - u * 1.5));
		float band = exp(-pow((lg - rr * 0.82) / (R * 0.3), 2.0));
		float puff = smoothstep(0.38, 0.78, pw) * band;
		dk_over(acc, mix(IC_SNOW, IC_SHADE, smoothstep(-R, R, gg.y) * 0.45), puff * 0.42 * fade);
		dk_glow(acc, IC_ICE, puff * 0.1 * fade);
		dk_glow(acc, IC_CYAN, exp(-pow((lg - rr) / 2.5, 2.0)) * fade * (evo ? 0.55 : 0.35));
		dk_over(acc, IC_MIST, (1.0 - smoothstep(rr * 0.6, rr, lg)) * 0.07 * fade);
		float sp = ic_specks(dk_rot(gg, u * 1.4), 7.0, TIME, seed) * (1.0 - smoothstep(rr * 0.9, rr * 1.05, lg));
		dk_glow(acc, IC_WHITE, sp * fade);
		if (evo) {
			for (int k = 0; k < 6; k++) {
				float a = float(k) * 1.0472 + u * 2.4 + seed * 6.0;
				vec2 c = vec2(cos(a), sin(a) / 1.25) * rr;
				dk_glow(acc, IC_WHITE, dk_glint(q - c, 9.0) * fade * 0.8);
			}
		}
	} else if (mode < 3.5) {
		// Granizo: a bola estoura no chão. Clarão, lascas de gelo que voam e caem, pó de neve que sobe e anel de geada no chão.
		bool field = par > 0.5;
		float R = S.x * 0.5 - 24.0;
		vec2 fp = q - vec2(0.0, 8.0);
		vec2 gf = vec2(fp.x, fp.y * 1.6);
		float lf = length(gf);
		float fade = 1.0 - smoothstep(0.5, 1.0, u);
		float rr = R * (field ? 1.1 : 0.95) * dk_ease(u / 0.35);
		dk_glow(acc, IC_CYAN, exp(-pow((lf - rr) / 2.2, 2.0)) * fade * 0.7);
		dk_over(acc, IC_SNOW, (1.0 - smoothstep(rr * 0.4, rr, lf)) * 0.3 * fade);
		dk_glow(acc, IC_ICE, ic_fern(gf, 6.0, seed) * (1.0 - smoothstep(rr * 0.7, rr, lf)) * 0.35 * fade);
		dk_glow(acc, IC_WHITE, exp(-dot(fp, fp) / (R * R * 0.06)) * (1.0 - smoothstep(0.0, 0.15, u)) * 0.5);
		vec2 pc = fp - vec2(0.0, -10.0 * u);
		float pf = dk_fbm(pc * 0.09 + vec2(seed * 5.0, -u * 2.0));
		dk_over(acc, IC_SNOW, exp(-dot(pc, pc) / (R * R * 0.22)) * smoothstep(0.35, 0.75, pf) * 0.55 * fade);
		for (int k = 0; k < 7; k++) {
			float fk = float(k);
			float h = dk_hash(vec2(fk, seed * 9.0));
			float a = fk * 0.8976 + seed * 6.0 + (h - 0.5) * 0.4;
			float t = clamp(u / 0.65, 0.0, 1.0);
			float dist = R * (0.5 + 0.5 * h) * dk_ease(t);
			float up = (16.0 + 18.0 * h) * sin(t * 3.1416);
			ic_fly_shard(acc, fp, a, dist, up, 6.0 + 4.0 * h, 2.0, u * 9.0 * (h - 0.5), 1.0 - smoothstep(0.65, 1.0, u));
		}
		dk_glow(acc, IC_WHITE, dk_glint(fp, R * 0.7) * (1.0 - smoothstep(0.02, 0.18, u)) * 0.7);
	} else if (mode < 4.5) {
		// Cristal da Ventisca: o aglomerado brota do chão na ponta do raio, brilha num pulso cada vez mais rápido e racha antes do estouro.
		vec2 fp = q - vec2(0.0, S.y * 0.5 - 12.0);
		fp.x += sin(TIME * 80.0) * 1.2 * smoothstep(0.85, 1.0, u);
		float grow = dk_ease(u / 0.12);
		float pulse = 0.5 + 0.5 * sin(TIME * (5.0 + 22.0 * u) + seed * 6.0);
		vec2 e = fp / vec2(26.0, 8.0);
		float le = length(e);
		dk_glow(acc, IC_ICE, ic_fern(fp * vec2(1.0, 2.6), 5.0, seed) * (1.0 - smoothstep(0.5, 1.0, le)) * 0.45 * grow);
		dk_over(acc, IC_SNOW, (1.0 - smoothstep(0.45, 1.0, le)) * 0.45 * grow);
		dk_glow(acc, IC_CYAN, exp(-dot(fp - vec2(0.0, -26.0), fp - vec2(0.0, -26.0)) / 520.0) * (0.25 + 0.6 * pulse * u) * grow);
		for (int k = 0; k < 5; k++) {
			float fk = float(k);
			float dx = k == 0 ? 0.0 : (mod(fk, 2.0) < 0.5 ? 1.0 : -1.0) * (k < 3 ? 9.0 : 16.0);
			float tilt = k == 0 ? 0.04 : sign(dx) * (k < 3 ? 0.42 : 0.88);
			float len_ = k == 0 ? 58.0 : (k < 3 ? 36.0 : 22.0);
			float w = k == 0 ? 7.5 : (k < 3 ? 5.0 : 3.8);
			float th = -1.5708 + tilt;
			vec2 p = dk_rot(fp - vec2(dx, 1.0), -th);
			ic_shard(acc, p, len_ * grow, w, 1.0, fract(TIME * 0.6 + fk * 0.23));
			if (k == 0) {
				float crack = abs(p.y - (dk_noise(vec2(p.x * 0.3, seed * 9.0)) - 0.5) * w * 1.3) - 0.5;
				float in_c = step(ic_shard_d(p, len_ * grow, w), -0.5);
				dk_glow(acc, IC_WHITE, dk_fill(crack, 0.6) * in_c * smoothstep(0.62, 0.95, u) * 1.2);
			}
		}
		dk_glow(acc, IC_WHITE, dk_glint(fp - vec2(0.0, -58.0 * grow), 12.0) * (0.3 + 0.7 * pulse) * grow);
	} else if (mode < 5.5) {
		// Estouro de gelo: clarão, estilhaços que voam e caem, anel de geada no chão. Frio Polar solta vapor; a avalanche menor, neve.
		float v = floor(par + 0.5);
		float R = S.x * 0.5 - 30.0;
		vec2 fp = q - vec2(0.0, 10.0);
		vec2 gf = vec2(fp.x, fp.y * 1.6);
		float lf = length(gf);
		float fade = 1.0 - smoothstep(0.55, 1.0, u);
		float rr = R * dk_ease(u / 0.4);
		dk_glow(acc, v > 1.5 ? IC_ICE : IC_CYAN, exp(-pow((lf - rr) / 3.0, 2.0)) * fade * 0.8);
		dk_glow(acc, IC_ICE, ic_fern(gf, 7.0, seed) * (1.0 - smoothstep(rr * 0.75, rr, lf)) * 0.45 * fade);
		dk_over(acc, IC_SNOW, (1.0 - smoothstep(rr * 0.3, rr, lf)) * (v > 1.5 ? 0.5 : 0.18) * fade);
		dk_glow(acc, IC_WHITE, exp(-dot(fp, fp) / (R * R * 0.05)) * (1.0 - smoothstep(0.0, 0.18, u)) * 0.6);
		dk_glow(acc, v > 0.5 && v < 1.5 ? IC_WHITE : IC_CYAN, dk_glint(fp + vec2(0.0, 8.0), R * 1.1) * (1.0 - smoothstep(0.02, 0.22, u)));
		if (v > 0.5 && v < 1.5) {
			vec2 vp = fp + vec2(0.0, 14.0 + 30.0 * u);
			float vf = dk_fbm(vp * 0.06 + vec2(seed * 3.0, u * 2.0 + TIME * 0.5));
			dk_over(acc, IC_MIST, exp(-vp.x * vp.x / (R * R * 0.3) - vp.y * vp.y / (R * R * 0.5)) * smoothstep(0.4, 0.8, vf)
				* smoothstep(0.08, 0.25, u) * fade * 0.5);
		}
		for (int k = 0; k < 10; k++) {
			float fk = float(k);
			float h = dk_hash(vec2(fk, seed * 11.0));
			float a = fk * 0.6283 + seed * 6.0 + (h - 0.5) * 0.5;
			float t = clamp(u / 0.7, 0.0, 1.0);
			float dist = R * (0.55 + 0.55 * h) * dk_ease(t);
			float up = (14.0 + 22.0 * h) * sin(t * 3.1416);
			float alpha = 1.0 - smoothstep(0.65, 1.0, u);
			if (v > 1.5) {
				vec2 c = vec2(cos(a) * dist, sin(a) * dist * 0.6 - up);
				ic_block(acc, dk_rot(fp - c, u * 7.0 * (h - 0.5)), 3.0 + 3.0 * h, step(0.6, h), alpha);
			} else {
				ic_fly_shard(acc, fp, a, dist, up, (v < 0.5 ? 10.0 : 7.0) + 7.0 * h, 2.4, u * 8.0 * (h - 0.5), alpha);
			}
		}
	} else if (mode < 6.5) {
		// Liofilização: espinhos de gelo rompem o chão no raio, da borda de dentro para fora, e o vapor sobe (sublimação); no fim racham
		// e se desfazem.
		bool evo = par > 0.5;
		float R = max((S.x - 60.0) * 0.5, 8.0);
		vec2 fp = q - vec2(0.0, 20.0);
		vec2 gf = vec2(fp.x, fp.y / 0.6);
		float lf = length(gf);
		float fade = 1.0 - smoothstep(0.6, 1.0, u);
		dk_glow(acc, IC_CYAN, exp(-pow((lf - R * dk_ease(u / 0.2)) / 3.0, 2.0)) * (1.0 - smoothstep(0.15, 0.5, u)) * 0.8);
		dk_over(acc, IC_ICE, (1.0 - smoothstep(R * 0.6, R, lf)) * 0.18 * fade);
		dk_glow(acc, IC_WHITE, exp(-dot(fp, fp) / (R * R * 0.06)) * (1.0 - smoothstep(0.0, 0.15, u)) * 0.45);
		for (int k = 0; k < 12; k++) {
			float fk = float(k);
			float h = dk_hash(vec2(fk, seed * 7.0));
			float rad = k == 0 ? 0.0 : R * (0.35 + 0.6 * dk_hash(vec2(seed, fk)));
			float a = fk * 2.39996 + seed * 6.0;
			vec2 b = vec2(cos(a) * rad, sin(a) * rad * 0.6);
			float lean = k == 0 ? 0.0 : cos(a) * 0.55 * rad / R;
			float delay = rad / R * 0.07;
			float grow = dk_ease((u - delay) / 0.08) * (1.0 - 0.6 * smoothstep(0.7, 1.0, u));
			float len_ = (k == 0 ? 30.0 : 12.0 + 14.0 * h) * (evo ? 1.3 : 1.0);
			vec2 p = dk_rot(fp - b, -(-1.5708 + lean));
			ic_shard(acc, p, len_ * grow, (k == 0 ? 5.0 : 2.6 + 1.6 * h) * (evo ? 1.15 : 1.0), fade * step(delay, u), fract(u * 2.0 + h));
		}
		vec2 vp = fp + vec2(0.0, 10.0 + 34.0 * u);
		float vf = dk_fbm(vec2(vp.x * 0.05, vp.y * 0.04) + vec2(seed * 3.0, u * 1.5 + TIME * 0.6));
		float plume = exp(-vp.x * vp.x / (R * R * 0.7)) * (1.0 - smoothstep(0.0, R + 30.0, -vp.y)) * smoothstep(12.0 + 34.0 * u, 34.0 * u - 4.0, vp.y);
		dk_over(acc, IC_MIST, smoothstep(0.42, 0.8, vf) * plume * smoothstep(0.1, 0.3, u) * fade * 0.42);
		dk_glow(acc, IC_CYAN, smoothstep(0.5, 0.85, vf) * plume * smoothstep(0.1, 0.3, u) * fade * 0.12);
	} else if (mode < 7.5) {
		// Nevasca: a tempestade de neve gira e corre para fora; riscos de vento, pó de neve, flocos e borda fria.
		bool evo = par > 0.5;
		float R = S.x * 0.5 - 30.0;
		vec2 gg = vec2(q.x, q.y * 1.25);
		float lg = length(gg);
		float front = R * (0.1 + 0.9 * dk_ease(u / 0.75));
		float fade = 1.0 - smoothstep(0.6, 1.0, u);
		float an = atan(gg.y, gg.x);
		float band = smoothstep(front - R * 0.5, front - R * 0.08, lg) * (1.0 - smoothstep(front, front + 10.0, lg));
		float streak = pow(max(sin(an * 18.0 + lg * 0.12 - u * 14.0 + seed * 6.0), 0.0), 14.0);
		float pw = dk_fbm(vec2(an * 4.0 + u * 3.0 + seed * 8.0, lg * 0.035 - u * 2.0));
		dk_over(acc, mix(IC_SNOW, IC_SHADE, smoothstep(-R, R, gg.y) * 0.4), smoothstep(0.42, 0.8, pw) * band * 0.45 * fade);
		dk_glow(acc, IC_WHITE, streak * band * 0.5 * fade);
		dk_glow(acc, IC_CYAN, exp(-pow((lg - front) / 4.0, 2.0)) * fade * (evo ? 0.5 : 0.32));
		dk_over(acc, IC_MIST, (1.0 - smoothstep(front * 0.5, front, lg)) * 0.08 * fade);
		dk_glow(acc, IC_WHITE, ic_specks(dk_rot(gg, u * 2.2), 7.0, TIME, seed) * band * fade);
		if (evo) {
			dk_glow(acc, IC_ICE, ic_specks(dk_rot(gg, -u * 1.6) + 31.0, 11.0, TIME * 1.3, seed + 0.4) * band * 1.4 * fade);
		}
	} else if (mode < 8.5) {
		// Sopro Gélido: cone de vapor frio que corre e abre, riscos de vento, cristais que se formam nas bordas e flocos.
		bool evo = par > 9.5;
		float half_a = clamp((par - (evo ? 10.0 : 0.0)) * 0.5, 0.2, 1.4);
		vec2 o = q - vec2(-S.x * 0.5 + 15.0, 0.0);
		float lo = length(o);
		float an = atan(o.y, o.x);
		float reach = S.x - 40.0;
		float front = reach * dk_ease(u / 0.5);
		float fade = 1.0 - smoothstep(0.5, 1.0, u);
		float cone = 1.0 - smoothstep(half_a * 0.8, half_a * 1.08, abs(an));
		float along = smoothstep(0.0, 10.0, lo) * (1.0 - smoothstep(front * 0.75, front + 4.0, lo));
		float vf = dk_fbm(vec2(lo * 0.06 - u * 5.0, an * 3.0 / half_a + seed * 4.0));
		dk_over(acc, IC_MIST, smoothstep(0.35, 0.8, vf) * cone * along * 0.5 * fade);
		dk_glow(acc, IC_CYAN, cone * along * (0.12 + 0.25 * smoothstep(0.5, 0.9, vf)) * fade);
		float streak = pow(max(sin(an / half_a * 9.0 + seed * 5.0 + lo * 0.02), 0.0), 10.0);
		dk_glow(acc, IC_WHITE, streak * cone * along * 0.4 * fade);
		dk_glow(acc, IC_WHITE, ic_specks(o - vec2(u * 60.0, 0.0), 7.0, TIME, seed) * cone * along * fade);
		for (int k = 0; k < 8; k++) {
			float fk = float(k);
			float side = mod(fk, 2.0) < 0.5 ? 1.0 : -1.0;
			float h = dk_hash(vec2(fk, seed * 5.0));
			float t = 0.3 + 0.6 * (floor(fk * 0.5) / 3.0) + (h - 0.5) * 0.1;
			float d0 = reach * t;
			float born = t * 0.5;
			float grow = dk_ease((u - born) / 0.15);
			float ea = side * half_a * 0.9;
			vec2 b = vec2(cos(ea), sin(ea)) * d0;
			float th = ea + side * (0.9 + 0.5 * h);
			vec2 p = dk_rot(o - b, -th);
			ic_shard(acc, p, (6.0 + 7.0 * h) * grow * (evo ? 1.3 : 1.0), 2.0, fade * step(born, u), 0.5);
		}
		dk_glow(acc, IC_WHITE, dk_glint(o - vec2(6.0, 0.0), 14.0) * (1.0 - smoothstep(0.0, 0.25, u)));
	} else if (mode < 9.5) {
		// Avalanche: a muralha de neve corre para fora em volta do Pokémon com blocos de gelo e neve rolando na frente; pó que sobe.
		bool evo = par > 0.5;
		float R = S.x * 0.5 - 40.0;
		vec2 fp = q - vec2(0.0, 10.0);
		vec2 gg = vec2(fp.x, fp.y * 1.35);
		float lg = length(gg);
		float an = atan(gg.y, gg.x);
		float front = R * (0.25 + 0.75 * dk_ease(u / 0.4));
		float fade = 1.0 - smoothstep(0.55, 1.0, u);
		float T = R * 0.32;
		float sn = dk_fbm(vec2(an * 5.0 + seed * 7.0, lg * 0.05 - u * 3.0));
		float edge = front + (sn - 0.5) * 12.0;
		float wall = smoothstep(edge - T, edge - T * 0.4, lg) * (1.0 - smoothstep(edge - 1.0, edge + 2.0, lg));
		dk_over(acc, IC_SNOW, (1.0 - smoothstep(0.0, edge - T, lg)) * smoothstep(0.0, 0.1, u) * 0.18 * fade);
		dk_over(acc, mix(IC_SHADE, IC_SNOW, 0.45 + 0.55 * sn), wall * 0.82 * fade);
		dk_glow(acc, IC_WHITE, exp(-pow((lg - edge + 1.5) / 1.6, 2.0)) * step(gg.y, 0.0) * 0.5 * fade);
		dk_glow(acc, IC_CYAN, exp(-pow((lg - edge) / 5.0, 2.0)) * 0.18 * fade);
		vec2 sp = fp + vec2(0.0, 10.0 + 20.0 * u);
		float spray = dk_fbm(sp * 0.07 + vec2(seed * 3.0, u * 3.0));
		float near_edge = exp(-pow((length(vec2(sp.x, sp.y * 1.35)) - front) / (T * 0.8), 2.0));
		dk_over(acc, IC_SNOW, smoothstep(0.5, 0.85, spray) * near_edge * step(sp.y, 6.0) * 0.4 * fade);
		int nb = evo ? 14 : 10;
		for (int k = 0; k < 14; k++) {
			if (k >= nb) {
				break;
			}
			float fk = float(k);
			float h = dk_hash(vec2(fk, seed * 3.0));
			float a = fk / float(nb) * DK_TAU + seed * 6.0 + (h - 0.5) * 0.3;
			float dist = edge - T * 0.35 + (h - 0.5) * 8.0;
			float bounce = abs(sin(u * 12.0 + h * 6.0)) * 6.0 * (1.0 - u);
			vec2 c = vec2(cos(a) * dist, sin(a) * dist / 1.35 - bounce - 3.0);
			ic_block(acc, dk_rot(fp - c, u * 9.0 * (h - 0.5) + h * 3.0), (3.5 + 4.5 * h) * (evo ? 1.2 : 1.0), step(0.45, h), fade);
		}
		dk_glow(acc, IC_WHITE, exp(-dot(fp, fp) / (R * R * 0.04)) * (1.0 - smoothstep(0.0, 0.15, u)) * 0.4);
	} else if (mode < 10.5) {
		// Lançamento dos potenciadores. Paisagem Nevada: floco-selo que gira no chão e espiral de flocos que sobe; Velo Aurora: cortinas
		// de aurora que sobem em volta do corpo.
		bool veil = par > 0.5;
		float close = dk_ease(u / 0.4);
		float fade = 1.0 - smoothstep(0.6, 1.0, u);
		if (!veil) {
			vec2 gp = (q - vec2(0.0, 18.0)) * vec2(1.0, 2.2);
			float fl = ic_flake(dk_rot(gp, u * 2.0 + seed), 34.0 * (0.55 + 0.45 * close));
			dk_glow(acc, IC_CYAN, fl * 0.8 * fade);
			dk_glow(acc, IC_WHITE, fl * 0.35 * fade);
			dk_glow(acc, IC_CYAN, exp(-pow((length(gp) - 36.0 * close) / 2.0, 2.0)) * fade * 0.6);
			for (int k = 0; k < 8; k++) {
				float fk = float(k);
				float t = fract(u * 0.9 + fk / 8.0);
				float a = fk * 0.785 + u * 6.0;
				vec2 c = vec2(cos(a) * (12.0 + 14.0 * t), sin(a) * 5.0 + 18.0 - 52.0 * t);
				dk_glow(acc, IC_WHITE, ic_flake(dk_rot(q - c, u * 5.0 + fk), 4.0) * sin(t * 3.1416) * fade);
			}
		} else {
			for (int k = 0; k < 3; k++) {
				float fk = float(k);
				float y = 14.0 - 46.0 * close + fk * 7.0 + sin(q.x * 0.08 + TIME * 3.0 + fk) * 4.0;
				float dy = q.y - y;
				float prof = dy > 0.0 ? exp(-dy * dy / 4.0) : exp(-dy * dy / 260.0);
				float rays = 0.5 + 0.5 * sin(q.x * 0.8 + TIME * 6.0 + fk * 2.0);
				float win = exp(-q.x * q.x / (36.0 * 36.0));
				dk_glow(acc, au_col(q.x / 90.0 + TIME * 0.2 + fk * 0.25 + seed), prof * rays * win * 0.75 * fade);
			}
			for (int k = 0; k < 5; k++) {
				float a = float(k) * 1.2566 + seed * 6.0 + u * 3.0;
				vec2 c = vec2(cos(a) * 26.0, sin(a) * 9.0 + 6.0 - 20.0 * u);
				dk_glow(acc, IC_WHITE, dk_glint(q - c, 7.0) * fade * 0.8);
			}
		}
	} else if (mode < 11.5) {
		// Carambano: o estilhaço se parte em lascas de gelo que voam em cone a partir do alvo, com rastro frio; o leque pisca atrás.
		vec2 o = q - vec2(-S.x * 0.5 + 15.0, 0.0);
		float lo = length(o);
		float an = atan(o.y, o.x);
		float fan = (1.0 - smoothstep(0.55, 0.65, abs(an))) * (1.0 - smoothstep(50.0, 120.0, lo));
		dk_glow(acc, IC_CYAN, fan * (1.0 - smoothstep(0.0, 0.3, u)) * 0.22);
		dk_glow(acc, IC_WHITE, dk_glint(o, 18.0) * (1.0 - smoothstep(0.0, 0.2, u)));
		float fade = 1.0 - smoothstep(0.6, 1.0, u);
		for (int k = 0; k < 6; k++) {
			float fk = float(k);
			float a = (fk / 5.0 - 0.5) * 1.1 + (dk_hash(vec2(fk, seed * 10.0)) - 0.5) * 0.12;
			float dist = (60.0 + 45.0 * dk_hash(vec2(seed, fk))) * dk_ease(u / 0.45);
			vec2 dir = vec2(cos(a), sin(a));
			vec2 rel = o - dir * dist;
			float al = dot(rel, dir);
			float sd = dot(rel, vec2(-dir.y, dir.x));
			float tr = step(-26.0, al) * step(al, 0.0) * exp(-sd * sd / 2.5) * (1.0 + al / 26.0);
			dk_glow(acc, IC_CYAN, tr * fade * 0.5);
			ic_shard(acc, dk_rot(rel, -a) + vec2(9.0, 0.0), 11.0, 2.4, fade, fract(u * 2.0 + fk * 0.3));
		}
	} else if (mode < 35.0) {
		// Acerto pequeno.
		float v = floor(par + 0.5);
		float lq = length(q);
		float fade = 1.0 - smoothstep(0.35, 1.0, u);
		if (v < 0.5 || (v > 1.5 && v < 2.5)) {
			// Estilhaço (e a lança, maior): lascas que voam, clarão frio e anel.
			bool big = v > 1.5;
			int n = big ? 5 : 4;
			for (int k = 0; k < 5; k++) {
				if (k >= n) {
					break;
				}
				float fk = float(k);
				float a = fk * (6.2832 / float(n)) + seed * 5.0 + 0.3;
				float t = dk_ease(u / 0.6);
				vec2 c = vec2(cos(a), sin(a)) * (3.0 + (big ? 16.0 : 12.0) * t) + vec2(0.0, 10.0 * u * u);
				vec2 p = dk_rot(q - c, -(a + u * 6.0));
				ic_shard(acc, p + vec2(3.0, 0.0), big ? 8.0 : 6.0, 1.6, fade, 0.5);
			}
			dk_glow(acc, IC_CYAN, exp(-pow((lq - 4.0 - 12.0 * dk_ease(u / 0.4)) / 1.4, 2.0)) * fade * 0.6);
			dk_glow(acc, IC_WHITE, dk_glint(q, big ? 18.0 : 13.0) * (1.0 - smoothstep(0.0, 0.3, u)));
		} else if (v < 1.5) {
			// Pó de neve que se abre e cai.
			vec2 c = q - vec2(0.0, -4.0 + 8.0 * u);
			float pf = dk_fbm(c * 0.18 + vec2(seed * 7.0, u * 2.0));
			float rr = 5.0 + 11.0 * dk_ease(u / 0.5);
			dk_over(acc, IC_SNOW, (1.0 - smoothstep(rr * 0.5, rr, length(c))) * smoothstep(0.35, 0.7, pf) * 0.7 * fade);
			dk_glow(acc, IC_WHITE, ic_specks(c, 5.0, TIME, seed) * fade);
		} else if (v < 3.5) {
			// Quebradiço que estala: rachaduras em estrela, clarão branco e lascas.
			float t = dk_ease(u / 0.2);
			float d = 1e3;
			for (int k = 0; k < 6; k++) {
				float fk = float(k);
				float a = fk * 1.0472 + seed * 4.0 + (dk_hash(vec2(fk, seed)) - 0.5) * 0.5;
				vec2 dir = vec2(cos(a), sin(a));
				vec2 mid = dir * 7.0 * t + vec2(-dir.y, dir.x) * (dk_hash(vec2(seed, fk)) - 0.5) * 5.0;
				vec2 tip = dir * (14.0 + 8.0 * dk_hash(vec2(fk + 3.0, seed))) * t;
				d = min(d, min(dk_seg(q, vec2(0.0), mid), dk_seg(q, mid, tip)));
			}
			dk_glow(acc, IC_WHITE, dk_fill(d - 0.7, 0.7) * fade * 1.2);
			dk_glow(acc, IC_CYAN, exp(-d * d / 6.0) * fade * 0.6);
			dk_glow(acc, IC_WHITE, exp(-lq * lq / 50.0) * (1.0 - smoothstep(0.0, 0.25, u)) * 1.2);
			for (int k = 0; k < 4; k++) {
				float fk = float(k);
				float a = fk * 1.5708 + seed * 3.0 + 0.7;
				vec2 c = vec2(cos(a), sin(a)) * (6.0 + 16.0 * dk_ease(u / 0.6)) + vec2(0.0, 12.0 * u * u);
				ic_shard(acc, dk_rot(q - c, -(a + u * 8.0)) + vec2(3.0, 0.0), 6.0, 1.5, 1.0 - smoothstep(0.5, 1.0, u), 0.5);
			}
		} else if (v < 4.5) {
			// Brilho de aurora: anel colorido que abre e brilhos.
			float an = atan(q.y, q.x);
			float rr = 4.0 + 14.0 * dk_ease(u / 0.5);
			dk_glow(acc, au_col(an / DK_TAU + TIME * 0.3 + seed), exp(-pow((lq - rr) / 1.8, 2.0)) * fade * 0.9);
			for (int k = 0; k < 3; k++) {
				float a = float(k) * 2.094 + seed * 6.0;
				dk_glow(acc, IC_WHITE, dk_glint(q - vec2(cos(a), sin(a)) * rr, 6.0) * fade * 0.8);
			}
		} else {
			// Flor de geada (crítico do Sopro Gélido em quem tem Frio): floco que desabrocha e brilha.
			float R = 4.0 + 14.0 * dk_ease(u / 0.35);
			float fl = ic_flake(dk_rot(q, u * 1.5 + seed), R);
			dk_glow(acc, IC_CYAN, fl * fade);
			dk_glow(acc, IC_WHITE, fl * 0.6 * fade);
			dk_glow(acc, IC_WHITE, dk_glint(q, 16.0) * (1.0 - smoothstep(0.0, 0.3, u)));
		}
	} else if (mode < 40.5) {
		// Geada que se espalha no chão: samambaias de gelo crescem do centro até a borda, base branca e brilhos; somem devagar.
		float R = S.x * 0.5 / IC_PAD;
		float grow = dk_ease(u / 0.2);
		float fade = 1.0 - smoothstep(0.45, 1.0, u);
		float sm = dk_fbm(g * 0.05 + seed * 3.0);
		float inside = 1.0 - smoothstep(R * grow * (0.75 + 0.3 * sm), R * grow * (0.85 + 0.3 * sm), l);
		float fern = max(ic_fern(g, 7.0, seed), ic_fern(g * 1.3 + 13.0, 5.0, seed + 1.0) * 0.7);
		dk_over(acc, IC_ICE, inside * 0.16 * fade);
		dk_glow(acc, IC_ICE, fern * inside * 0.5 * fade);
		dk_over(acc, IC_WHITE, fern * inside * 0.3 * fade);
		dk_glow(acc, IC_CYAN, exp(-pow((l - R * grow * 0.95) / 2.5, 2.0)) * fade * 0.4);
		dk_glow(acc, IC_WHITE, ic_specks(g, 9.0, TIME, seed) * inside * fade);
	} else if (mode < 41.5) {
		// Onda de frio: anel de neve e geada corre para fora com cristais na frente e deixa geada atrás.
		float R = S.x * 0.5 / IC_PAD;
		float rr = R * dk_ease(u / 0.6);
		float fade = 1.0 - smoothstep(0.55, 1.0, u);
		float ring = exp(-pow((l - rr) / 5.0, 2.0));
		dk_over(acc, IC_SNOW, ring * 0.28 * fade);
		dk_glow(acc, IC_CYAN, ring * 0.3 * fade);
		float behind = step(l, rr) * (1.0 - smoothstep(0.0, R * 0.35, rr - l));
		dk_glow(acc, IC_ICE, ic_fern(g, 6.0, seed) * behind * 0.3 * fade);
		for (int k = 0; k < 10; k++) {
			float a = float(k) * 0.6283 + seed * 6.0;
			vec2 c = vec2(cos(a), sin(a)) * rr;
			dk_glow(acc, IC_WHITE, dk_glint(g - c, 7.0) * fade * 0.5);
		}
	} else if (mode < 42.5) {
		// Aviso da Liofilização: o círculo cristaliza da borda para dentro, um floco-selo gira e o meio acende no fim.
		float R = S.x * 0.5 / IC_PAD;
		float in_r = R * (1.0 - 0.95 * u);
		float sm = dk_fbm(g * 0.06 + seed * 4.0);
		float frost = step(in_r + (sm - 0.5) * 8.0, l) * (1.0 - smoothstep(R * 0.95, R * 1.02, l));
		dk_glow(acc, IC_CYAN, exp(-pow((l - R) / 2.0, 2.0)) * (0.5 + 0.3 * sin(TIME * 20.0)));
		dk_glow(acc, IC_ICE, ic_fern(g, 6.0, seed) * frost * 0.6);
		dk_over(acc, IC_ICE, frost * 0.12);
		dk_glow(acc, IC_CYAN, ic_flake(dk_rot(g, u * 2.0), R * 0.8) * 0.3 * (1.0 - smoothstep(R * 0.9, R, l)));
		dk_glow(acc, IC_WHITE, exp(-l * l / (R * R * 0.05)) * smoothstep(0.6, 1.0, u) * 0.35);
	} else if (mode < 50.5) {
		// Frio no inimigo: geada e cristais crescem no contorno do corpo, de leve (poucos pontos) a forte (crosta branca, pingentes e
		// neblina nos pés); no quebradiço, rachaduras claras sobre o corpo.
		float n = clamp(floor(mod(par, 16.0) + 0.5), 0.0, 8.0);
		bool brit = par > 15.5;
		float k8 = n / 8.0;
		float show = smoothstep(0.0, 0.08, u) * (1.0 - smoothstep(0.88, 1.0, u));
		vec2 bc = q - vec2(0.0, 12.0);
		vec2 be = bc / vec2(13.0, 15.0);
		float lb = length(be);
		if (n > 0.5) {
			// A geada sobe dos pés com os acúmulos (1: só a base; 8: o corpo todo), com borda irregular e samambaias de gelo.
			float line = 24.0 - 34.0 * k8;
			float edge = dk_fbm(vec2(q.x * 0.2, seed * 5.0)) * 8.0 - 4.0;
			float frost = smoothstep(line + edge - 3.0, line + edge + 3.0, q.y) * (1.0 - smoothstep(0.75, 1.0, lb));
			dk_over(acc, IC_BLUE, (1.0 - smoothstep(0.7, 1.0, lb)) * (0.05 + 0.1 * k8) * show);
			dk_over(acc, IC_ICE, frost * (0.16 + 0.16 * k8) * show);
			dk_glow(acc, IC_WHITE, ic_fern(q * 1.3, 4.0, seed) * frost * 0.45 * show);
			dk_glow(acc, IC_CYAN, exp(-pow((q.y - line - edge) / 1.6, 2.0)) * (1.0 - smoothstep(0.7, 1.0, lb)) * 0.35 * show);
			if (n > 3.5) {
				int m = int(n) - 3;
				for (int k = 0; k < 5; k++) {
					if (k >= m) {
						break;
					}
					float fk = float(k);
					float side = mod(fk, 2.0) < 0.5 ? 1.0 : -1.0;
					float a = side * (0.35 + 0.45 * floor(fk * 0.5)) + (side > 0.0 ? 0.0 : 3.1416);
					vec2 dir = vec2(cos(a), sin(a) - 0.35);
					vec2 b = vec2(0.0, 14.0) + vec2(dir.x * 11.0, dir.y * 9.0);
					ic_shard(acc, dk_rot(q - b, -atan(dir.y, dir.x)), 3.0 + 3.5 * k8, 1.3, show * 0.85, fract(TIME * 0.5 + fk * 0.2));
				}
			}
			if (n > 5.5) {
				for (int k = 0; k < 3; k++) {
					float fk = float(k);
					vec2 b = vec2((fk - 1.0) * 9.0, 20.0 - abs(fk - 1.0) * 3.0);
					ic_shard(acc, dk_rot(q - b, -1.5708), 3.0 + 2.0 * fk * (2.0 - fk), 1.2, show * 0.85, 0.5);
				}
				vec2 fp = (q - vec2(0.0, 26.0)) / vec2(18.0, 5.0);
				float mf = dk_fbm(q * 0.12 + vec2(TIME * 0.4, seed * 3.0));
				dk_over(acc, IC_MIST, exp(-dot(fp, fp) * 1.5) * smoothstep(0.35, 0.7, mf) * 0.3 * show);
			}
		}
		if (brit) {
			float d = 1e3;
			vec2 o = vec2(-3.0, 8.0);
			for (int k = 0; k < 5; k++) {
				float fk = float(k);
				float a = fk * 1.2566 + 0.4 + (dk_hash(vec2(fk, 2.0)) - 0.5) * 0.6;
				vec2 dir = vec2(cos(a), sin(a));
				vec2 mid = o + dir * 6.0 + vec2(-dir.y, dir.x) * (dk_hash(vec2(fk, 5.0)) - 0.5) * 6.0;
				vec2 tip = o + dir * (11.0 + 5.0 * dk_hash(vec2(fk, 9.0)));
				d = min(d, min(dk_seg(q, o, mid), dk_seg(q, mid, tip)));
			}
			float flick = 0.75 + 0.25 * sin(TIME * 9.0 + seed * 6.0);
			dk_glow(acc, IC_WHITE, dk_fill(d - 0.6, 0.6) * show * flick);
			dk_glow(acc, IC_CYAN, exp(-d * d / 4.0) * show * 0.5 * flick);
		}
	} else if (mode < 51.5) {
		// Congelado: o bloco de gelo fecha de baixo para cima com um clarão, fica (faces translúcidas, aresta branca, reflexo que corre)
		// e no fim racha e se parte em lascas.
		vec2 fp = q - vec2(0.0, 26.0);
		vec2 c = q - vec2(0.0, 8.0);
		float form = dk_ease(u / 0.12);
		float brk = smoothstep(0.8, 0.9, u);
		float hx = 17.0;
		float hy = 21.0;
		vec2 b = abs(c);
		float d = max(max(b.x - hx, b.y - hy), (b.x * 0.9 + b.y * 0.55) - hx * 1.25);
		float cut = step(-fp.y, 48.0 * form);
		float body = dk_fill(d, 0.9) * cut * (1.0 - brk);
		dk_over(acc, mix(IC_ICE, IC_BLUE, smoothstep(-hy, hy, c.y) * 0.5), body * 0.4);
		dk_glow(acc, IC_CYAN, body * 0.18);
		float facet = min(abs(c.x - hx * 0.42), abs(c.x + hx * 0.42));
		dk_glow(acc, IC_WHITE, dk_fill(facet - 0.5, 0.7) * body * 0.3);
		dk_glow(acc, IC_WHITE, dk_fill(abs(c.y + hy * 0.55) - 0.6, 0.7) * body * 0.25);
		dk_glow(acc, IC_CYAN, dk_fill(abs(d + 0.6) - 0.7, 0.7) * cut * (1.0 - brk) * 0.9);
		float sweep = exp(-pow((c.x + c.y * 0.6 - (u * 90.0 - 40.0)) / 4.0, 2.0));
		dk_glow(acc, IC_WHITE, sweep * body * 0.6);
		float crack = abs(c.x * 0.7 + (dk_noise(vec2(c.y * 0.25, seed * 7.0)) - 0.5) * 10.0) - 0.5;
		dk_glow(acc, IC_WHITE, dk_fill(crack, 0.6) * body * smoothstep(0.6, 0.8, u));
		dk_glow(acc, IC_WHITE, exp(-dot(c, c) / 200.0) * (1.0 - smoothstep(0.0, 0.15, u)) * 0.45);
		for (int k = 0; k < 8; k++) {
			float fk = float(k);
			float h = dk_hash(vec2(fk, seed * 3.0));
			float a = fk * 0.785 + seed * 6.0;
			float t = clamp((u - 0.82) / 0.18, 0.0, 1.0);
			vec2 cc = vec2(0.0, 8.0) + vec2(cos(a) * hx, sin(a) * hy) * (0.6 + 0.9 * t) + vec2(0.0, 14.0 * t * t);
			ic_shard(acc, dk_rot(q - cc, -(a + t * 4.0)) + vec2(3.5, 0.0), 6.0 + 4.0 * h, 2.0, step(0.82, u) * (1.0 - t), 0.5);
		}
	} else if (mode < 60.5) {
		// Alvo do Granizo no chão: sombra fria que encolhe e escurece enquanto a pedra cai, anel tracejado que gira.
		float R = S.x * 0.5 / IC_PAD;
		float rr = R * (1.05 - 0.45 * u);
		dk_over(acc, IC_DEEP, (1.0 - smoothstep(rr * 0.5, rr, l)) * (0.1 + 0.25 * u));
		float an = atan(g.y, g.x) + u * 3.0;
		float dash = step(0.4, fract(an / DK_TAU * 10.0));
		dk_glow(acc, IC_CYAN, exp(-pow((l - R) / 1.6, 2.0)) * dash * (0.3 + 0.4 * u));
		dk_glow(acc, IC_WHITE, exp(-l * l / 10.0) * u * 0.6);
	} else if (mode < 61.5) {
		// Pedra de granizo caindo: esfera de gelo facetada com reflexo, rastro frio e vapor atrás (girada no rumo da queda).
		float br = max(par, 3.0);
		vec2 c = q - vec2(S.x * 0.5 - br - 4.0, 0.0);
		float lc = length(c);
		float d = lc - br;
		float t = clamp(-c.x / (S.x - br * 2.0 - 8.0), 0.0, 1.0);
		float trail = step(c.x, 0.0) * exp(-c.y * c.y / (br * br * (0.5 + 0.8 * t))) * (1.0 - t);
		dk_glow(acc, IC_CYAN, trail * 0.55);
		dk_over(acc, IC_MIST, trail * smoothstep(0.4, 0.8, dk_fbm(c * 0.2 + vec2(TIME * 6.0, seed))) * 0.3);
		float body = dk_fill(d, 0.8);
		float an = atan(c.y, c.x);
		float facet = dk_hash(vec2(floor((an + 3.1416) / 1.0472 + seed * 5.0), seed));
		vec3 col = mix(IC_BLUE, IC_ICE, 0.35 + 0.45 * facet + 0.2 * clamp(-c.y / br, -1.0, 1.0));
		dk_glow(acc, IC_CYAN, exp(-max(d, 0.0) * max(d, 0.0) / (br * 1.5)) * 0.5);
		dk_over(acc, col, body * 0.9);
		dk_glow(acc, IC_WHITE, dk_fill(length(c - vec2(br * 0.25, -br * 0.35)) - br * 0.3, 1.0) * 0.6);
		dk_glow(acc, IC_WHITE, dk_fill(abs(d + 0.6) - 0.5, 0.6) * 0.5);
	} else if (mode < 62.5) {
		// Campo de gelo do Alude: placa de gelo azul-clara que brilha, reflexo que passa, rachaduras, borda de neve e neblina rasteira.
		float R = S.x * 0.5 / IC_PAD;
		float clock = fx.x;
		float shown = clamp(par, 0.0, 1.0);
		float sm = dk_fbm(g * 0.07 + seed * 4.0);
		float edge = l + (sm - 0.5) * R * 0.3;
		float inside = 1.0 - smoothstep(R * 0.82, R * 0.98, edge);
		dk_over(acc, mix(IC_ICE, IC_BLUE, 0.3 + 0.2 * sm), inside * 0.42 * shown);
		dk_glow(acc, IC_CYAN, inside * 0.08 * shown);
		float sheen = exp(-pow((g.x + g.y * 0.7 - (fract(clock * 0.35 + seed) * 4.0 - 2.0) * R) / (R * 0.18), 2.0));
		dk_glow(acc, IC_WHITE, sheen * inside * 0.35 * shown);
		float cr = pow(1.0 - abs(dk_noise(g * 0.09 + seed * 9.0) * 2.0 - 1.0), 14.0);
		dk_glow(acc, IC_WHITE, cr * inside * 0.55 * shown);
		float rim = exp(-pow((edge - R * 0.9) / 3.0, 2.0));
		dk_over(acc, IC_SNOW, rim * 0.5 * shown);
		dk_glow(acc, IC_CYAN, rim * 0.25 * shown);
		float mist = dk_fbm(g * 0.05 + vec2(clock * 0.3, seed));
		dk_over(acc, IC_MIST, inside * smoothstep(0.5, 0.85, mist) * 0.18 * shown);
	} else if (mode < 70.5) {
		// Paisagem Nevada (potenciador): flocos giram em volta e descem (a passada de trás, mais apagada), anel de geada nos pés; com 4 ou
		// mais, o floco-selo gira no chão.
		float n = clamp(floor(mod(par, 10.0) + 0.5), 1.0, 6.0);
		bool front = par >= 9.5;
		float clock = fx.x;
		if (!front) {
			vec2 gp = (q - vec2(0.0, 14.0)) * vec2(1.0, 2.4);
			dk_glow(acc, IC_CYAN, exp(-pow((length(gp) - 24.0) / 2.0, 2.0)) * (0.25 + 0.06 * n));
			dk_glow(acc, IC_ICE, ic_fern(gp, 4.0, 0.3) * (1.0 - smoothstep(18.0, 25.0, length(gp))) * 0.08 * n);
			if (n > 3.5) {
				dk_glow(acc, IC_CYAN, ic_flake(dk_rot(gp, clock * 0.4), 22.0) * 0.4);
			}
			vec2 hb = (q - vec2(0.0, -6.0)) / vec2(18.0 + n, 24.0 + n);
			dk_over(acc, IC_MIST, exp(-dot(hb, hb) * 2.0) * 0.04 * n);
		}
		int m = int(n) + 2;
		for (int k = 0; k < 8; k++) {
			if (k >= m) {
				break;
			}
			float fk = float(k);
			float a = clock * 0.9 + fk / float(m) * DK_TAU;
			float sa = sin(a);
			if ((sa >= 0.0) != front) {
				continue;
			}
			float t = fract(clock * 0.25 + fk * 0.37);
			vec2 c = vec2(cos(a) * 22.0, sa * 7.0 - 26.0 + 40.0 * t);
			float fl = ic_flake(dk_rot(q - c, clock * 1.5 + fk), 3.6);
			dk_glow(acc, IC_WHITE, fl * sin(t * 3.1416) * (front ? 1.0 : 0.55));
		}
	} else {
		// Velo Aurora (potenciador): cortina de aurora em arco atrás do corpo com raios que sobem; na frente, véu fino que cintila.
		float n = clamp(floor(mod(par, 10.0) + 0.5), 1.0, 6.0);
		bool front = par >= 9.5;
		float clock = fx.x;
		if (!front) {
			for (int k = 0; k < 2; k++) {
				float fk = float(k);
				float y = -4.0 - sqrt(max(0.0, 900.0 - q.x * q.x)) * 0.8 + fk * 6.0 + sin(q.x * 0.12 + clock * 2.0 + fk) * 2.0;
				float dy = q.y - y;
				float prof = dy > 0.0 ? exp(-dy * dy / 3.0) : exp(-dy * dy / 160.0);
				float rays = 0.55 + 0.45 * sin(q.x * 0.7 + clock * 5.0 + fk * 2.0);
				float win = 1.0 - smoothstep(26.0, 34.0, abs(q.x));
				dk_glow(acc, au_col(q.x / 70.0 + clock * 0.12 + fk * 0.3), prof * rays * win * (0.22 + 0.07 * n));
			}
		} else {
			float rays = 0.5 + 0.5 * sin(q.x * 0.9 + clock * 4.0);
			float win = (1.0 - smoothstep(18.0, 26.0, abs(q.x))) * smoothstep(-34.0, -20.0, q.y) * (1.0 - smoothstep(4.0, 14.0, q.y));
			dk_glow(acc, au_col(q.y / 60.0 + clock * 0.15), rays * win * 0.03 * n);
			int m = int(n);
			for (int k = 0; k < 6; k++) {
				if (k >= m) {
					break;
				}
				float fk = float(k);
				float t = fract(clock * 0.6 + fk / n);
				vec2 c = vec2(sin(fk * 2.4 + floor(clock * 0.6 + fk / n) * 1.7) * 20.0, 12.0 - t * 44.0);
				dk_glow(acc, mix(IC_WHITE, au_col(fk * 0.2 + clock * 0.1), 0.4), dk_glint(q - c, 6.0) * sin(t * 3.1416) * 0.9);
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
