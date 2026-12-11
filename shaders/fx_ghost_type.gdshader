shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;
global uniform float attack_alpha; // opacidade dos golpes (Configurações)

// Golpes de Fantasma (plano 2026-12-07-golpes-fantasma, T6). Desenho do Godot, liso: translúcido (o corpo cobre pouco e o brilho
// soma), azul-fantasma, verde-espectral e roxo pálido, fiapos de ectoplasma, chamas frias, rostos que gemem e correntes etéreas.
// Alfa pré-multiplicado: o que é luz soma (alfa 0) e o que é corpo cobre pouco, na mesma passada. Peças em ghost_common.gdshaderinc
// (que usa as ferramentas de dark_common.gdshaderinc).
// INSTANCE_CUSTOM: x = progresso 0..1 (idade / vida), y = seed, z = parâmetro, w = modo. Quads girados têm +x para a frente.
// Chão: quad = 2 × raio × GH_PAD, achatado 0,8.
// FireFx, ar:
//   0 Lambida: a língua espectral sai da boca e varre o arco (girado na mira; z = meia abertura + 4 × chicotada + 20 na evoluída);
//     2 × (raio + 16)
//   1 estouro da Bola Sombria (fim do alcance, evoluída): a sombra se fecha, estoura em anel azul com fiapos e um rosto que geme;
//     2 × (raio + 18)
//   2 Feitiço: dois fios de maldição trançados correm de a até b com a chama-fátua na ponta (girado; z: 1 evoluído, verde);
//     (comprimento + 40) × 56
//   3 Feitiço no alvo: o olho do feitiço abre num anel de runas (z: 1 evoluído, chamas verdes em volta); quad 60
//   4 estouro final do Vento Sinistro: onda de névoa e rostos que fogem para fora (z = presos 0..14); 2 × (raio + 30)
//   5 Ladrão Espectral: a corrida como sombra (vultos com olhos que ficam para trás e a mão na frente) (girado de a para b);
//     (comprimento + 60) × (largura + 50)
//   6 Ladrão Espectral, o salto em baixo do alvo: mãos de sombra rompem o chão e agarram para cima (z: 1 a cópia sombria, verde);
//     quad 2 × (raio + 20), chão 14 px acima da borda de baixo
//   7 estilhaços do Osso Sombrio em cone (girado; origem 15 px dentro da borda de trás); 155 × 190
//   8 corrente do Laço Espiritual evoluído ligando dois alvos (girado de a para b); (comprimento + 30) × 36
//   9 névoa filha do Rancor: a alma sobe de quem morreu, gemendo; quad 60 × 90, pés 40 px abaixo do centro
//   10 lançamento dos potenciadores (z: 0 Maldição, selo que se fecha com chamas roxas; 1 Passo Fantasma, véu que gira e some); quad 84
//   11 Últimas Honras: névoa de túmulo e coluna pálida onde o fantasma nasce; quad 50 × 70, pés 28 px abaixo do centro
// FireFx, acertos (camada própria: podem ser dezenas):
//   30 acerto pequeno (z: 0 o tiro etéreo atravessa, 1 baba da lambida, 2 osso que racha, 3 chama fantasma acende, 4 respingo das
//      Últimas Honras evoluídas, 5 a Maldição arde); quad 44
// FireFx, chão:
//   40 sombra sob o salto do Ladrão (z: 1 cópia); 41 anel de ectoplasma no chão (z: 0 azul, 1 verde); 42 pegada fantasma (Passo
//   Fantasma; girado no rumo; z: lado)
// FireFx, estados (camada própria: pode haver centenas):
//   50 Maldição (z = acúmulos 1..4): chamas frias sobre a cabeça, uma por acúmulo, de azul a verde; com 3 ou mais, elo etéreo em volta
//      do corpo; com 4, pulsa e solta fiapos; quad 48 × 64, centro 30 px acima dos pés
//   51 preso pelo Laço Espiritual: algema etérea na cintura e correntes até o chão; quad 56 × 56, centro 14 px acima dos pés
// AreaSystem, camada viva (x = relógio, y = seed, z = presença 0..1 + 10 na evoluída/filha):
//   60 Vento Sinistro no chão: redemoinho de névoa com braços em espiral; 61 no ar: fiapos e rostos que giram e são sugados
//   (2R × (1,6R + 60), pés 30 px abaixo do centro); 62 Rancor no chão: névoa roxa com fiapos verdes e um rosto que aparece;
//   63 no ar: fiapos que sobem (2R × (R + 50), pés 20 px abaixo do centro)
// GhostAura (nó no jogador, mesmo shader; x = relógio, z = acúmulos 1..6 + 10 na passada da frente):
//   70 Maldição: chamas roxas giram em volta dos pés e névoa de maldição atrás; com 4 ou mais, anel de runas no chão
//   71 Passo Fantasma: véu translúcido que escorre para trás e brilhos frios; quad 76

#include "res://shaders/dark_common.gdshaderinc"
#include "res://shaders/ghost_common.gdshaderinc"

const float GH_PAD = 1.2;

varying vec4 fx;
varying vec2 size_px;

void vertex() {
	fx = INSTANCE_CUSTOM;
	size_px = vec2(length(MODEL_MATRIX[0].xy), length(MODEL_MATRIX[1].xy)) * 64.0;
}

// Uma mão de sombra que sobe do chão: palma em `p` (y para cima negativo), `s` escala, `open` 0..1 abre os dedos, `col` borda.
void gh_hand(inout vec4 acc, vec2 p, float s, float open, vec3 col, float a) {
	vec2 f = p / max(s, 0.001);
	float palm = length(f * vec2(1.0, 0.8)) - 3.2;
	float d = min(palm, max(abs(f.x) - 2.1, max(-f.y, f.y - 10.0)));
	for (int k = 0; k < 4; k++) {
		float fk = float(k);
		float ang = -1.5708 + (fk - 1.5) * (0.28 + 0.22 * open);
		vec2 b = vec2((fk - 1.5) * 1.4, -1.8);
		vec2 dir = vec2(cos(ang), sin(ang));
		float len_ = 5.0 - abs(fk - 1.5) * 0.8;
		vec2 tip = b + dir * len_;
		vec2 tip2 = tip + vec2(cos(ang + 0.9 * (1.0 - open) * sign(fk - 1.5 + 0.01)), sin(ang)) * 2.5;
		d = min(d, min(dk_seg(f, b, tip) - 0.75, dk_seg(f, tip, tip2) - 0.55));
	}
	d *= s;
	dk_glow(acc, col, exp(-max(d, 0.0) * max(d, 0.0) / (6.0 * s)) * 0.6 * a);
	dk_over(acc, GH_DEEP, dk_fill(d, 1.0) * 0.55 * a);
	dk_glow(acc, col, dk_fill(abs(d + 0.9) - 0.7, 0.8) * 0.8 * a);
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
		// Lambida: a língua espectral (rosa-lilás translúcida, brilho molhado) sai da boca, varre de um lado ao outro do arco e volta;
		// atrás dela fica um rastro de ectoplasma no arco varrido. A evoluída tem borda verde.
		float R = S.x * 0.5 - 16.0;
		bool evo = par > 19.5;
		float p2 = par - (evo ? 20.0 : 0.0);
		float stp = floor(p2 / 4.0 + 0.001);
		float half_a = clamp(p2 - stp * 4.0, 0.2, 3.1416);
		float side = mod(stp, 2.0) < 0.5 ? 1.0 : -1.0;
		float sweep = min(half_a * 0.8, 1.2);
		float go = dk_ease(u / 0.32);
		float back = smoothstep(0.55, 0.9, u);
		float Lt = R * (0.25 + 0.75 * go) * (1.0 - 0.85 * back);
		float ang = side * sweep * (1.0 - 2.0 * smoothstep(0.08, 0.6, u));
		float fade = 1.0 - smoothstep(0.85, 1.0, u);
		vec3 rim = evo ? GH_GREEN : GH_LAV;
		// Rastro no arco varrido.
		float an = atan(q.y, q.x);
		float a0 = side * sweep;
		float lo = min(a0, ang);
		float hi = max(a0, ang);
		float in_arc = smoothstep(lo - 0.08, lo + 0.02, an) * (1.0 - smoothstep(hi - 0.02, hi + 0.08, an));
		float lq = length(q);
		float band = exp(-pow((lq - R * 0.78) / (R * 0.2), 2.0));
		float wis = gh_wisps(dk_rot(q, -an) + vec2(lq * 0.5, seed * 40.0), TIME, seed);
		dk_glow(acc, rim, band * in_arc * (0.25 + 0.6 * wis) * (1.0 - smoothstep(0.4, 1.0, u)));
		dk_over(acc, GH_DUSK, band * in_arc * 0.12 * (1.0 - smoothstep(0.4, 1.0, u)));
		// A língua no próprio eixo.
		vec2 p = dk_rot(q, -ang);
		float x0 = 6.0;
		float t = clamp((p.x - x0) / max(Lt - x0, 1.0), 0.0, 1.0);
		float c = sin(t * 3.1416) * Lt * 0.1 * side + t * t * t * Lt * 0.22 * -side + sin(t * 9.0 - TIME * 18.0) * 1.2 * t;
		float w = 7.5 * (1.0 - 0.35 * t) * (0.7 + 0.3 * go);
		float body = max(abs(p.y - c) - w, max(x0 - p.x, p.x - Lt));
		float c_tip = -side * Lt * 0.22 + sin(9.0 - TIME * 18.0) * 1.2;
		vec2 tip = vec2(Lt, c_tip);
		float tip_c = length(p - vec2(Lt - 4.2, c_tip)) - 4.6 * (0.7 + 0.3 * go);
		float d = min(body, tip_c);
		dk_glow(acc, rim, exp(-max(d, 0.0) * max(d, 0.0) / 30.0) * 0.55 * fade);
		dk_over(acc, GH_TONGUE * 0.8, dk_fill(d, 1.2) * 0.72 * fade);
		dk_glow(acc, GH_TONGUE, dk_fill(d, 1.2) * 0.25 * fade);
		float groove = abs(p.y - c) - 0.7;
		dk_over(acc, GH_TONGUE * 0.45, dk_fill(groove, 0.8) * dk_fill(d + 3.0, 1.0) * 0.6 * fade);
		float shine = abs(p.y - c + w * 0.5 * side) - 1.2;
		dk_glow(acc, GH_TONGUE_HI, dk_fill(shine, 1.0) * dk_fill(d + 2.0, 1.0) * 0.7 * fade);
		dk_glow(acc, rim, dk_fill(abs(d + 0.8) - 0.8, 0.8) * 0.5 * fade);
		// Respingo de baba na ponta no auge da varrida.
		float hit_t = smoothstep(0.25, 0.32, u) * (1.0 - smoothstep(0.4, 0.7, u));
		for (int k = 0; k < 4; k++) {
			float fk = float(k);
			vec2 dir = vec2(cos(fk * 1.6 + seed * 7.0), sin(fk * 1.6 + seed * 7.0));
			vec2 dp = p - (tip + dir * (4.0 + 14.0 * smoothstep(0.25, 0.6, u)) + vec2(0.0, 10.0 * smoothstep(0.3, 0.8, u)));
			dk_over(acc, GH_TONGUE, dk_fill(length(dp) - 2.2 * (1.0 - smoothstep(0.4, 0.9, u)), 0.8) * 0.8 * step(0.25, u) * fade);
		}
		dk_glow(acc, GH_WHITE, dk_glint(p - tip, 10.0) * hit_t * 0.8);
	} else if (mode < 1.5) {
		// Estouro da Bola Sombria: a sombra se fecha num miolo índigo, estoura em anel azul-fantasma com fiapos, um rosto geme no meio e
		// tudo se desfaz em névoa.
		float R = S.x * 0.5 - 18.0;
		float lq = length(q);
		float gather = 1.0 - smoothstep(0.0, 0.16, u);
		float boom = smoothstep(0.12, 0.2, u);
		float grow = dk_ease((u - 0.12) / 0.45);
		float fade = 1.0 - smoothstep(0.45, 1.0, u);
		float rr = R * (0.3 + 0.75 * grow);
		float sm = dk_fbm(q * 0.09 + vec2(seed * 9.0, -u * 2.0));
		// Antes: anel que se fecha sobre o miolo.
		dk_glow(acc, GH_LAV, exp(-pow((lq - R * 0.9 * gather - 3.0) / 2.0, 2.0)) * gather * 0.9);
		dk_over(acc, GH_DEEP, (1.0 - smoothstep(R * 0.2, R * 0.38, lq)) * (0.8 - 0.4 * boom) * fade);
		dk_glow(acc, GH_VIOLET, exp(-lq * lq / (R * R * 0.08)) * 0.8 * fade);
		// Depois: anel de chama fria e névoa.
		float ring = abs(lq - rr + (sm - 0.5) * R * 0.3) - R * 0.12 * (1.0 - grow * 0.6);
		dk_over(acc, GH_DUSK, dk_fill(ring - 2.0, 2.0) * boom * fade * 0.55);
		dk_glow(acc, GH_BLUE, exp(-max(ring, 0.0) * max(ring, 0.0) / (R * 0.3)) * boom * fade * 0.55);
		dk_glow(acc, GH_CYAN, dk_fill(ring, 1.2) * boom * fade * 0.35);
		float an = atan(q.y, q.x);
		float spikes = pow(dk_noise(vec2(an * 3.0 + seed * 20.0, 0.0)), 3.0);
		float out_ = step(rr, lq) * (1.0 - smoothstep(rr, rr + R * 0.5 * spikes + 4.0, lq));
		dk_glow(acc, GH_LAV, out_ * boom * fade * 0.3);
		dk_over(acc, GH_DUSK, (1.0 - smoothstep(rr * 0.4, rr, lq)) * sm * boom * fade * 0.35);
		float face_a = smoothstep(0.14, 0.24, u) * (1.0 - smoothstep(0.45, 0.75, u));
		gh_face(acc, q - vec2(0.0, -2.0 - 8.0 * grow), R / 22.0, 1.0, GH_CYAN, face_a, TIME, seed);
		dk_glow(acc, GH_WHITE, dk_glint(q, R * 0.9) * smoothstep(0.12, 0.16, u) * (1.0 - smoothstep(0.16, 0.32, u)));
	} else if (mode < 2.5) {
		// Feitiço: dois fios de maldição trançados correm de a até b, com uma chama-fátua na ponta; o rastro some do começo para o fim.
		bool evo = par > 0.5;
		vec3 col = evo ? GH_GREEN : GH_VIOLET;
		vec3 hot = evo ? GH_MINT : GH_LAV;
		float L = max(S.x - 40.0, 1.0);
		float xa = q.x + L * 0.5;
		float head = L * dk_ease(u / 0.3);
		float tail = L * smoothstep(0.32, 0.95, u);
		float on = step(tail, xa) * step(xa, head) * smoothstep(0.0, 6.0, xa);
		float env = sin(clamp(xa / L, 0.0, 1.0) * 3.1416);
		float fade = 1.0 - smoothstep(0.7, 1.0, u);
		for (int k = 0; k < 2; k++) {
			float ph = float(k) * 3.1416;
			float y = sin(xa * 0.11 - TIME * 16.0 + ph + seed * 6.0) * (3.0 + 5.0 * env);
			float d = abs(q.y - y) - 1.3;
			dk_glow(acc, col, exp(-max(d, 0.0) * max(d, 0.0) / 10.0) * on * 0.6 * fade);
			dk_over(acc, GH_DEEP, dk_fill(d - 0.8, 0.8) * on * 0.45 * fade);
			dk_glow(acc, hot, dk_fill(d, 0.8) * on * fade);
		}
		float mist = gh_wisps(vec2(xa * 1.4, q.y * 3.0), TIME * 2.0, seed);
		dk_glow(acc, col, mist * on * exp(-q.y * q.y / 70.0) * 0.6 * fade);
		vec2 hp = q - vec2(head - L * 0.5, 0.0);
		float alive = 1.0 - smoothstep(0.3, 0.5, u);
		gh_flame(acc, dk_rot(hp, 1.5708) + vec2(0.0, 2.0), 4.5, 13.0, col, hot, alive, TIME, seed);
		dk_glow(acc, GH_WHITE, exp(-dot(hp, hp) / 10.0) * alive);
	} else if (mode < 3.5) {
		// Feitiço no alvo: o olho do feitiço abre num anel de runas que gira e fecha; evoluído, chamas verdes sobem do anel.
		bool evo = par > 0.5;
		vec3 col = evo ? GH_GREEN : GH_VIOLET;
		float lq = length(q * vec2(1.0, 1.25));
		float open = smoothstep(0.0, 0.25, u) * (1.0 - smoothstep(0.6, 0.9, u));
		float show = smoothstep(0.0, 0.1, u) * (1.0 - smoothstep(0.8, 1.0, u));
		float rr = 15.0 + 4.0 * dk_ease(u / 0.3);
		dk_glow(acc, col, exp(-pow((lq - rr) / 1.3, 2.0)) * show);
		float an = atan(q.y * 1.25, q.x) + TIME * 1.5;
		float tick = step(0.6, fract(an / DK_TAU * 12.0)) * step(abs(lq - rr - 4.0), 1.6);
		dk_glow(acc, GH_LAV, tick * show * 0.8);
		vec2 e = q / vec2(11.0, 5.5 * open + 0.3);
		float de = (length(e) - 1.0) * 5.0;
		dk_over(acc, GH_DEEP, dk_fill(de, 1.0) * show * 0.7);
		dk_glow(acc, col, exp(-max(de, 0.0) * max(de, 0.0) / 6.0) * show * 0.7);
		vec2 ir = q / vec2(4.2, 4.2);
		float di = (length(ir) - 1.0) * 4.2;
		dk_glow(acc, col, dk_fill(max(di, de), 0.8) * show * 1.2);
		float pupil = max(abs(q.x) - 1.0, abs(q.y) - 3.6);
		dk_over(acc, GH_DEEP, dk_fill(max(pupil, de), 0.7) * show);
		if (evo) {
			for (int k = 0; k < 3; k++) {
				float a = float(k) * 2.094 + TIME * 1.5 + seed * 6.0;
				vec2 fp = q - vec2(cos(a) * rr, sin(a) * rr * 0.8 + 3.0);
				gh_flame(acc, fp, 3.0, 9.0, GH_GREEN, GH_MINT, show, TIME, seed + float(k));
			}
		}
	} else if (mode < 4.5) {
		// Estouro final do Vento Sinistro: anel de névoa que corre para fora, rostos que fogem gemendo, clarão no meio.
		float R = S.x * 0.5 - 30.0;
		float k = clamp(par / 14.0, 0.0, 1.0);
		vec2 gg = vec2(q.x, q.y * 1.35);
		float lg = length(gg);
		float grow = dk_ease(u / 0.5);
		float fade = 1.0 - smoothstep(0.4, 1.0, u);
		float rr = R * (0.2 + 0.9 * grow);
		float sm = dk_fbm(gg * 0.05 + vec2(seed * 7.0, -u * 3.0));
		float ring = abs(lg - rr + (sm - 0.5) * 18.0) - (6.0 + 10.0 * (1.0 - grow));
		dk_over(acc, GH_DUSK, dk_fill(ring, 4.0) * 0.4 * fade);
		dk_glow(acc, GH_BLUE, exp(-max(ring, 0.0) * max(ring, 0.0) / 60.0) * (0.6 + 0.4 * k) * fade);
		dk_glow(acc, GH_CYAN, dk_fill(ring + 3.0, 2.0) * 0.35 * fade);
		dk_over(acc, GH_DEEP, (1.0 - smoothstep(0.0, rr * 0.8, lg)) * sm * 0.3 * fade);
		dk_glow(acc, GH_LAV, exp(-lg * lg / (R * R * 0.03)) * (1.0 - smoothstep(0.0, 0.25, u)) * 0.6);
		float nf = 4.0 + floor(k * 4.0 + 0.5);
		for (int j = 0; j < 8; j++) {
			float fj = float(j);
			if (fj >= nf) break;
			float a = fj / nf * DK_TAU + seed * 3.0;
			vec2 c = vec2(cos(a), sin(a) * 0.74) * rr * 0.9;
			float fa = smoothstep(0.05, 0.2, u) * (1.0 - smoothstep(0.55, 0.95, u));
			gh_face(acc, q - c, 0.9 + 0.3 * k, 0.8, mix(GH_CYAN, GH_LAV, mod(fj, 2.0)), fa, TIME, seed + fj);
		}
	} else if (mode < 5.5) {
		// Ladrão Espectral, a corrida: a sombra corre de a até b deixando vultos que somem (olhos acesos), a mão vai na frente.
		float L = max(S.x - 60.0, 1.0);
		float W = S.y - 50.0;
		float xa = q.x + L * 0.5;
		float run = L * dk_ease(u / 0.35);
		float fade = 1.0 - smoothstep(0.55, 1.0, u);
		float trail = step(xa, run) * (1.0 - smoothstep(0.0, L * 0.9, run - xa));
		float sm = dk_fbm(vec2(xa * 0.06 - u * 4.0, q.y * 0.1 + seed * 5.0));
		float band = exp(-q.y * q.y / (W * W * 0.12 + 40.0));
		dk_over(acc, GH_DEEP, band * trail * (0.25 + 0.35 * sm) * fade);
		dk_glow(acc, GH_VIOLET, band * trail * gh_wisps(vec2(xa, q.y * 2.0), TIME, seed) * 0.8 * fade);
		for (int k = 0; k < 4; k++) {
			float fk = float(k);
			float x = L * (0.15 + 0.22 * fk);
			float seen = step(x, run) * (1.0 - smoothstep(0.0, 0.5, u - (x / L) * 0.35)) * fade;
			gh_face(acc, dk_rot(q - vec2(x - L * 0.5, -4.0), -1.5708 * 0.0) , 1.2, 0.2, GH_VIOLET, seen * (0.5 + 0.12 * fk), TIME, seed + fk);
		}
		vec2 hp = q - vec2(run - L * 0.5 + 8.0, 0.0);
		float reach = 1.0 - smoothstep(0.35, 0.55, u);
		gh_hand(acc, dk_rot(hp, 1.5708), 2.4, 0.4 + 0.6 * reach, GH_LAV, reach);
	} else if (mode < 6.5) {
		// Ladrão Espectral, o salto em baixo do alvo: mãos de sombra rompem o chão (saem da poça, desenhada no chão) e se fecham para
		// cima; a cópia (z = 1) é verde e espelhada.
		bool twin = par > 0.5;
		vec3 col = twin ? GH_GREEN : GH_LAV;
		float mir = twin ? -1.0 : 1.0;
		float R = S.x * 0.5 - 20.0;
		vec2 fp = q - vec2(0.0, S.y * 0.5 - 14.0);
		float rise = dk_ease(u / 0.28);
		float grab = smoothstep(0.18, 0.42, u);
		float fade = 1.0 - smoothstep(0.55, 1.0, u);
		float ground = smoothstep(3.0, -2.0, fp.y);
		for (int k = 0; k < 4; k++) {
			float fk = float(k);
			float side = (fk - 1.5) / 1.5;
			float x = side * R * 0.55 * mir + (dk_hash(vec2(fk, seed)) - 0.5) * 6.0;
			float h = (8.0 + 9.0 * (1.0 - abs(side))) * rise;
			float lean = -side * 0.35 * mir;
			vec2 base = vec2(x, 0.0);
			vec2 top = base + vec2(sin(lean) * h, -h);
			float arm = dk_seg(fp, base, top) - 1.6;
			dk_over(acc, GH_DEEP, dk_fill(arm, 0.8) * 0.6 * fade * ground);
			dk_glow(acc, col, exp(-max(arm, 0.0) * max(arm, 0.0) / 3.0) * 0.35 * fade * ground);
			gh_hand(acc, dk_rot(fp - top, lean), 0.9 + 0.15 * (1.0 - abs(side)), 1.0 - grab * 0.9, col, fade * ground * step(0.02, rise));
		}
		float col_a = exp(-fp.x * fp.x / (R * R * 0.03)) * step(fp.y, 0.0) * (1.0 - smoothstep(0.0, S.y * 0.6, -fp.y));
		dk_glow(acc, col, col_a * smoothstep(0.12, 0.22, u) * (1.0 - smoothstep(0.22, 0.5, u)) * 0.45);
	} else if (mode < 7.5) {
		// Estilhaços do Osso Sombrio em cone: as lascas de osso espectral voam girando, com rastro azul; o leque pisca atrás.
		vec2 o = q - vec2(-S.x * 0.5 + 15.0, 0.0);
		float lo = length(o);
		float an = atan(o.y, o.x);
		float fan = (1.0 - smoothstep(0.55, 0.65, abs(an))) * (1.0 - smoothstep(60.0, 140.0, lo));
		dk_glow(acc, GH_BLUE, fan * (1.0 - smoothstep(0.0, 0.3, u)) * 0.2);
		float fade = 1.0 - smoothstep(0.6, 1.0, u);
		for (int k = 0; k < 7; k++) {
			float fk = float(k);
			float a = (fk / 6.0 - 0.5) * 1.15 + (dk_hash(vec2(fk, seed * 10.0)) - 0.5) * 0.1;
			float dist = (70.0 + 55.0 * dk_hash(vec2(seed, fk))) * dk_ease(u / 0.5);
			vec2 dir = vec2(cos(a), sin(a));
			vec2 c = dir * dist;
			vec2 rel = o - c;
			float along = dot(rel, dir);
			float side_ = dot(rel, vec2(-dir.y, dir.x));
			float tr = step(-24.0, along) * step(along, 0.0) * exp(-side_ * side_ / 2.0) * (1.0 + along / 24.0);
			dk_glow(acc, GH_CYAN, tr * fade * 0.45);
			vec2 bp = dk_rot(rel, -(a + u * 14.0 * (mod(fk, 2.0) - 0.5)));
			float bd = gh_bone_d(bp, 4.0, 1.4);
			dk_glow(acc, GH_BLUE, exp(-max(bd, 0.0) * max(bd, 0.0) / 6.0) * fade * 0.4);
			dk_over(acc, GH_BONE, dk_fill(bd, 0.8) * 0.85 * fade);
		}
	} else if (mode < 8.5) {
		// Corrente do Laço Espiritual: os elos se formam de a até b, a corrente estica com um pulso de luz e se desfaz em névoa.
		float L = max(S.x - 30.0, 1.0);
		float xa = q.x + L * 0.5;
		float grow = dk_ease(u / 0.25);
		float tight = smoothstep(0.2, 0.35, u);
		float fade = 1.0 - smoothstep(0.6, 1.0, u);
		float sag = sin(clamp(xa / L, 0.0, 1.0) * 3.1416) * 6.0 * (1.0 - tight) + sin(xa * 0.2 - TIME * 10.0) * 0.8;
		vec2 p = vec2(xa, q.y - sag);
		float pulse = exp(-pow((xa - L * smoothstep(0.25, 0.55, u)) / 10.0, 2.0)) * step(0.25, u);
		gh_chain(acc, p, L * grow, 8.0, 2.2, GH_CYAN, fade);
		dk_glow(acc, GH_WHITE, pulse * exp(-q.y * q.y / 12.0) * fade);
		for (int k = 0; k < 2; k++) {
			vec2 e = (q - vec2((float(k) - 0.5) * L, 0.0)) / vec2(5.0, 9.0);
			float d = abs(length(e) - 1.0) * 5.0 - 1.2;
			dk_glow(acc, GH_CYAN, dk_fill(d, 0.8) * fade * (k == 0 ? 1.0 : grow));
		}
	} else if (mode < 9.5) {
		// Névoa filha do Rancor: a alma sobe de quem morreu gemendo, e a névoa verde se abre no chão.
		vec2 fp = q - vec2(0.0, 40.0);
		float fade = 1.0 - smoothstep(0.6, 1.0, u);
		vec2 e = fp / vec2(24.0, 8.0);
		float le = length(e);
		float burst = dk_ease(u / 0.3);
		dk_glow(acc, GH_GREEN, exp(-pow((le - burst) * 4.0, 2.0)) * fade * 0.8);
		dk_over(acc, GH_DUSK, (1.0 - smoothstep(0.4, 1.0, le)) * 0.3 * fade);
		float y = -10.0 - 56.0 * dk_ease(u / 0.9);
		gh_face(acc, fp - vec2(sin(u * 9.0 + seed * 6.0) * 4.0, y), 1.35, 1.0, GH_GREEN, smoothstep(0.0, 0.15, u) * fade, TIME, seed);
	} else if (mode < 10.5) {
		// Lançamento dos potenciadores. Maldição: selo roxo que se fecha em volta do corpo com chamas frias; Passo Fantasma: véu pálido
		// que gira e some, com brilhos.
		bool phantom = par > 0.5;
		float lq = length(q * vec2(1.0, 1.3) - vec2(0.0, 4.0));
		float close = dk_ease(u / 0.45);
		float fade = 1.0 - smoothstep(0.6, 1.0, u);
		if (!phantom) {
			float rr = 38.0 - 22.0 * close;
			dk_glow(acc, GH_VIOLET, exp(-pow((lq - rr) / 1.6, 2.0)) * fade * 1.2);
			float an = atan(q.y * 1.3, q.x) - u * 4.0;
			float rune = step(0.55, fract(an / DK_TAU * 10.0)) * step(abs(lq - rr - 4.0), 1.5);
			dk_glow(acc, GH_LAV, rune * fade);
			for (int k = 0; k < 4; k++) {
				float a = float(k) * 1.5708 + u * 5.0;
				vec2 fp = q - vec2(cos(a) * rr, sin(a) * rr / 1.3 + 4.0 + 6.0);
				gh_flame(acc, fp, 3.5, 11.0, GH_VIOLET, GH_LAV, fade, TIME, seed + float(k));
			}
		} else {
			float an = atan(q.y * 1.3, q.x);
			float spiral = sin(an * 2.0 + lq * 0.25 - u * 18.0);
			float veil = smoothstep(0.3, 1.0, spiral) * exp(-pow((lq - 26.0 * (1.0 - 0.5 * close)) / 9.0, 2.0));
			dk_over(acc, GH_DUSK, veil * 0.25 * fade);
			dk_glow(acc, GH_CYAN, veil * 0.7 * fade);
			for (int k = 0; k < 5; k++) {
				float a = float(k) * 1.2566 + seed * 6.0 + u * 3.0;
				vec2 c = vec2(cos(a), sin(a)) * (14.0 + 18.0 * u);
				dk_glow(acc, GH_WHITE, dk_glint(q - c, 7.0) * fade * 0.8);
			}
		}
	} else if (mode < 11.5) {
		// Últimas Honras: névoa de túmulo no chão e uma coluna pálida com motas onde o fantasma nasce.
		vec2 fp = q - vec2(0.0, 28.0);
		float fade = 1.0 - smoothstep(0.5, 1.0, u);
		vec2 e = fp / vec2(20.0, 7.0);
		float le = length(e);
		float sm = dk_fbm(fp * 0.12 + vec2(seed * 4.0, -u * 2.0));
		dk_over(acc, GH_DUSK, (1.0 - smoothstep(0.3, 1.1, le + sm * 0.4)) * 0.45 * fade);
		dk_glow(acc, GH_LAV, exp(-pow((le - 0.8 - 0.3 * u) * 4.0, 2.0)) * 0.6 * fade);
		float colm = exp(-fp.x * fp.x / 40.0) * step(fp.y, 2.0) * (1.0 - smoothstep(0.0, 64.0, -fp.y));
		dk_glow(acc, GH_CYAN, colm * (1.0 - smoothstep(0.1, 0.7, u)) * 0.8);
		for (int k = 0; k < 4; k++) {
			float fk = float(k);
			float t = fract(u * 1.5 + fk * 0.25);
			vec2 c = vec2((dk_hash(vec2(fk, seed)) - 0.5) * 22.0, -t * 50.0);
			dk_glow(acc, GH_WHITE, exp(-dot(fp - c, fp - c) / 2.0) * sin(t * 3.1416) * fade);
		}
	} else if (mode < 35.0) {
		// Acerto pequeno (44 px).
		float v = floor(par + 0.5);
		float lq = length(q);
		float fade = 1.0 - smoothstep(0.35, 1.0, u);
		if (v < 0.5) {
			// O tiro etéreo atravessa: ondulação translúcida que abre e fiapos azuis que escapam.
			float rr = 5.0 + 13.0 * dk_ease(u / 0.5);
			vec2 e = q * vec2(1.0, 1.3);
			float le = length(e);
			dk_glow(acc, GH_CYAN, exp(-pow((le - rr) / 1.5, 2.0)) * fade * 0.8);
			dk_over(acc, GH_DUSK, (1.0 - smoothstep(rr * 0.5, rr, le)) * 0.2 * fade);
			for (int k = 0; k < 3; k++) {
				float a = float(k) * 2.094 + seed * 6.0;
				vec2 c = vec2(cos(a), sin(a)) * rr * 1.1 + vec2(0.0, -8.0 * u);
				dk_glow(acc, GH_BLUE, exp(-dot(q - c, q - c) / 6.0) * fade);
			}
		} else if (v < 1.5) {
			// Baba da lambida: gotas rosa-lilás que voam e um brilho molhado.
			for (int k = 0; k < 5; k++) {
				float fk = float(k);
				float a = -1.5708 + (fk - 2.0) * 0.6 + (dk_hash(vec2(fk, seed)) - 0.5) * 0.4;
				float t = dk_ease(u / 0.7);
				vec2 c = vec2(cos(a), sin(a)) * (4.0 + 13.0 * t) + vec2(0.0, 18.0 * u * u);
				float d = length(q - c) - 2.4 * (1.0 - 0.5 * u);
				dk_over(acc, GH_TONGUE, dk_fill(d, 0.8) * 0.85 * fade);
				dk_glow(acc, GH_TONGUE_HI, dk_fill(d + 1.2, 0.6) * 0.6 * fade);
			}
			dk_glow(acc, GH_LAV, exp(-lq * lq / 30.0) * (1.0 - smoothstep(0.0, 0.3, u)));
		} else if (v < 2.5) {
			// Osso que racha: lascas de osso que voam, clarão azul e estalo.
			for (int k = 0; k < 4; k++) {
				float fk = float(k);
				float a = fk * 1.5708 + seed * 4.0 + 0.4;
				float t = dk_ease(u / 0.6);
				vec2 c = vec2(cos(a), sin(a)) * (3.0 + 15.0 * t) + vec2(0.0, 12.0 * u * u);
				vec2 bp = dk_rot(q - c, a + u * 9.0);
				float bd = gh_bone_d(bp, 2.6, 1.1);
				dk_over(acc, GH_BONE, dk_fill(bd, 0.7) * fade);
			}
			dk_glow(acc, GH_BLUE, exp(-lq * lq / 40.0) * (1.0 - smoothstep(0.0, 0.3, u)) * 1.2);
			dk_glow(acc, GH_WHITE, dk_glint(q, 16.0) * (1.0 - smoothstep(0.05, 0.3, u)));
		} else if (v < 3.5) {
			// A chama fantasma acende no alvo: chama verde-azulada que sobe e apaga.
			float t = smoothstep(0.0, 0.15, u);
			gh_flame(acc, q - vec2(0.0, 10.0), 5.5 * t, 22.0 * t * (1.0 - 0.4 * u), GH_GREEN, GH_MINT, fade, TIME, seed);
			dk_glow(acc, GH_BLUE, exp(-pow((length(q * vec2(1.0, 2.0) - vec2(0.0, 20.0)) - 10.0 * t) / 2.0, 2.0)) * fade * 0.6);
		} else if (v < 4.5) {
			// Respingo das Últimas Honras evoluídas: anel lilás que abre em volta do alvo.
			float rr = 4.0 + 16.0 * dk_ease(u / 0.5);
			dk_glow(acc, GH_LAV, exp(-pow((lq - rr) / 1.6, 2.0)) * fade);
			dk_glow(acc, GH_CYAN, exp(-pow((lq - rr * 0.7) / 1.0, 2.0)) * fade * 0.5);
		} else {
			// A Maldição arde: chaminha verde que sobe com faíscas.
			gh_flame(acc, q - vec2(0.0, 6.0 - 10.0 * u), 4.0 * (1.0 - u * 0.5), 14.0, GH_GREEN, GH_MINT, fade, TIME, seed);
			for (int k = 0; k < 3; k++) {
				float fk = float(k);
				vec2 c = vec2((fk - 1.0) * 6.0, 2.0 - 20.0 * u - fk * 3.0);
				dk_glow(acc, GH_MINT, exp(-dot(q - c, q - c) / 1.5) * fade);
			}
		}
	} else if (mode < 40.5) {
		// Sombra sob o salto do Ladrão: poça índigo que se abre com borda violeta (verde na cópia) e ondas.
		float R = S.x * 0.5 / GH_PAD;
		vec3 col = par > 0.5 ? GH_GREEN : GH_VIOLET;
		float grow = dk_ease(u / 0.25);
		float fade = 1.0 - smoothstep(0.5, 1.0, u);
		float sm = dk_fbm(g * 0.05 + seed * 3.0);
		float rr = R * grow;
		dk_over(acc, GH_DEEP, (1.0 - smoothstep(rr * 0.6, rr + (sm - 0.5) * 10.0, l)) * 0.6 * fade);
		dk_glow(acc, col, exp(-pow((l - rr) / 2.5, 2.0)) * fade * 0.8);
		dk_glow(acc, col, exp(-pow((l - rr * fract(u * 3.0)) / 1.5, 2.0)) * fade * 0.3);
	} else if (mode < 41.5) {
		// Anel de ectoplasma no chão (estouros): mancha translúcida e borda brilhante que corre e some.
		float R = S.x * 0.5 / GH_PAD;
		vec3 col = par > 0.5 ? GH_GREEN : GH_BLUE;
		float grow = dk_ease(u / 0.35);
		float fade = 1.0 - smoothstep(0.3, 1.0, u);
		float sm = dk_fbm(g * 0.06 + seed * 5.0);
		dk_over(acc, GH_DUSK, (1.0 - smoothstep(R * 0.4 * grow, R * grow, l + (sm - 0.5) * 12.0)) * 0.3 * fade);
		dk_glow(acc, col, exp(-pow((l - R * grow) / 3.0, 2.0)) * fade * 0.8);
	} else if (mode < 42.5) {
		// Pegada fantasma do Passo Fantasma: pegada pálida que brilha e some.
		float side = par > 0.5 ? 1.0 : -1.0;
		vec2 p = q - vec2(0.0, side * 3.0);
		float sole = length(p / vec2(4.2, 2.6)) - 1.0;
		float fade = 1.0 - smoothstep(0.2, 1.0, u);
		dk_glow(acc, GH_CYAN, dk_fill(sole * 3.0, 1.0) * 0.6 * fade);
		for (int k = 0; k < 3; k++) {
			vec2 t = p - vec2(5.5, (float(k) - 1.0) * 2.2);
			dk_glow(acc, GH_CYAN, dk_fill(length(t) - 1.0, 0.8) * 0.6 * fade);
		}
		dk_glow(acc, GH_BLUE, exp(-dot(p, p) / 30.0) * 0.4 * fade);
	} else if (mode < 50.5) {
		// Maldição no inimigo: uma chama fria por acúmulo sobre a cabeça (de azul a verde com mais acúmulos); com 3 ou mais, um elo
		// etéreo gira em volta do corpo; com 4, tudo pulsa e sobem fiapos.
		float n = clamp(floor(par + 0.5), 1.0, 4.0);
		float show = smoothstep(0.0, 0.08, u) * (1.0 - smoothstep(0.88, 1.0, u));
		float hot = n > 3.5 ? 0.75 + 0.25 * sin(TIME * 8.0 + seed * 6.0) : 1.0;
		vec3 col = mix(GH_BLUE, GH_GREEN, (n - 1.0) / 3.0);
		vec3 core = mix(GH_CYAN, GH_MINT, (n - 1.0) / 3.0);
		for (int k = 0; k < 4; k++) {
			float fk = float(k);
			if (fk >= n) break;
			float off = (fk - (n - 1.0) * 0.5) * 9.5;
			vec2 fp = q - vec2(off, -12.0 + abs(off) * 0.35 + sin(TIME * 3.0 + fk * 1.7 + seed * 6.0) * 1.2);
			gh_flame(acc, fp, 3.6 + 0.3 * n, 11.0 + 1.8 * n, col, core, show * hot, TIME, seed + fk * 0.37);
		}
		if (n > 2.5) {
			vec2 e = (q - vec2(0.0, 14.0)) / vec2(17.0, 5.0);
			float le = length(e);
			float an = atan(e.y, e.x) + TIME * 1.6;
			float dash = step(0.35, fract(an / DK_TAU * 7.0));
			float front = step(0.0, e.y);
			dk_glow(acc, col, exp(-pow((le - 1.0) * 9.0, 2.0)) * dash * show * (0.35 + 0.4 * front) * hot);
		}
		if (n > 3.5) {
			for (int k = 0; k < 2; k++) {
				float fk = float(k);
				float t = fract(TIME * 0.9 + fk * 0.5 + seed);
				vec2 c = vec2((fk - 0.5) * 16.0 + sin(t * 6.0) * 2.0, 18.0 - t * 40.0);
				dk_glow(acc, col, exp(-dot(q - c, q - c) / 5.0) * sin(t * 3.1416) * show * 0.7);
			}
		}
	} else if (mode < 51.5) {
		// Preso pelo Laço Espiritual: a algema etérea fecha na cintura (estalo) e duas correntes descem até o chão.
		float show = smoothstep(0.0, 0.05, u) * (1.0 - smoothstep(0.85, 1.0, u));
		float snap = 1.0 - smoothstep(0.0, 0.12, u);
		vec2 e = (q - vec2(0.0, 2.0)) / vec2(14.0 + 8.0 * snap, 5.0 + 3.0 * snap);
		float le = length(e);
		float ring = abs(le - 1.0) * 5.0 - 1.1;
		float front = step(0.0, e.y);
		dk_over(acc, GH_DUSK, dk_fill(ring, 0.8) * show * 0.5 * (0.4 + 0.6 * front));
		dk_glow(acc, GH_CYAN, dk_fill(ring, 0.8) * show * (0.5 + 0.5 * front));
		dk_glow(acc, GH_BLUE, exp(-pow((le - 1.0) * 4.0, 2.0)) * show * 0.4);
		for (int k = 0; k < 2; k++) {
			float side = float(k) * 2.0 - 1.0;
			vec2 a = vec2(side * 12.0, 4.0);
			vec2 b = vec2(side * 20.0, 15.0);
			vec2 dir = normalize(b - a);
			vec2 rel = q - a;
			vec2 p = vec2(dot(rel, dir), dot(rel, vec2(-dir.y, dir.x)));
			gh_chain(acc, p, length(b - a), 5.0, 1.4, GH_CYAN, show * 0.85);
		}
		dk_glow(acc, GH_WHITE, exp(-dot(q, q) / 60.0) * snap * show);
	} else if (mode < 60.5) {
		// Vento Sinistro no chão: redemoinho de névoa índigo com braços em espiral azul-fantasma que giram para dentro; borda que respira.
		float R = S.x * 0.5 / GH_PAD;
		float clock = fx.x;
		bool evo = par >= 9.5;
		float shown = clamp(par - (evo ? 10.0 : 0.0), 0.0, 1.0);
		float an = atan(g.y, g.x);
		float arms = sin(an * 3.0 + l * 0.09 - clock * 5.0) * 0.5 + 0.5;
		float inside = 1.0 - smoothstep(R * 0.85, R * 1.02, l);
		float sm = dk_fbm(dk_rot(g, clock * 1.5) * 0.04 + seed * 3.0);
		dk_over(acc, GH_DEEP, inside * (0.18 + 0.2 * sm) * shown);
		dk_glow(acc, evo ? mix(GH_BLUE, GH_GREEN, 0.5) : GH_BLUE, pow(arms, 4.0) * inside * (l / R) * 0.55 * shown);
		dk_glow(acc, GH_LAV, exp(-pow((l - R * (0.96 + 0.03 * sin(clock * 3.0))) / 2.5, 2.0)) * 0.5 * shown);
		dk_over(acc, GH_DEEP, (1.0 - smoothstep(0.0, R * 0.25, l)) * 0.35 * shown);
	} else if (mode < 61.5) {
		// Vento Sinistro no ar: fiapos de névoa giram em espiral e rostos que gemem são sugados para o olho do redemoinho.
		float clock = fx.x;
		bool evo = par >= 9.5;
		float shown = clamp(par - (evo ? 10.0 : 0.0), 0.0, 1.0);
		float R = S.x * 0.5;
		vec2 c = q - vec2(0.0, 30.0);
		vec2 e = vec2(c.x, c.y / 0.45);
		float le = length(e);
		float an = atan(e.y, e.x);
		float sw = gh_wisps(vec2(an * 30.0 + le * 0.6 - clock * 90.0, le * 0.4 + c.y), clock, seed);
		float ring = (1.0 - smoothstep(R * 0.8, R, le)) * smoothstep(R * 0.1, R * 0.4, le);
		float hgt = 1.0 - smoothstep(-10.0, -R * 0.9 - 40.0, c.y - 0.0);
		vec3 col = evo ? GH_GREEN : GH_CYAN;
		dk_glow(acc, col, sw * ring * 0.6 * shown);
		dk_over(acc, GH_DUSK, sw * ring * 0.15 * shown);
		for (int k = 0; k < 4; k++) {
			float fk = float(k);
			float t = fract(clock * 0.35 + fk * 0.25 + seed);
			float a = clock * 2.2 + fk * 1.5708 + t * 3.0;
			float rr = R * (0.85 - 0.7 * t);
			vec2 fc = vec2(cos(a) * rr, sin(a) * rr * 0.45 - 14.0 - 10.0 * (1.0 - t));
			float fa = sin(t * 3.1416) * shown;
			gh_face(acc, c - fc, 0.85, 0.9, mix(GH_LAV, col, 0.4), fa * 0.9, clock, seed + fk);
		}
	} else if (mode < 62.5) {
		// Rancor no chão: névoa roxa-escura que ferve devagar, fiapos verdes e um rosto rancoroso que aparece e some.
		float R = S.x * 0.5 / GH_PAD;
		float clock = fx.x;
		bool kid = par >= 9.5;
		float shown = clamp(par - (kid ? 10.0 : 0.0), 0.0, 1.0);
		float sm = dk_fbm(g * 0.04 + vec2(seed * 4.0, clock * 0.3));
		float sm2 = dk_fbm(g * 0.08 - vec2(clock * 0.4, seed * 2.0));
		float inside = 1.0 - smoothstep(R * 0.7, R * 1.05, l + (sm - 0.5) * R * 0.4);
		dk_over(acc, mix(GH_DEEP, vec3(0.16, 0.05, 0.22), 0.6), inside * (0.3 + 0.25 * sm2) * shown);
		dk_glow(acc, kid ? GH_GREEN : GH_VIOLET, inside * pow(sm2, 3.0) * 0.8 * shown);
		dk_glow(acc, GH_GREEN, exp(-pow((l - R * 0.9 - (sm - 0.5) * 14.0) / 3.0, 2.0)) * (0.1 + 0.3 * sm2) * shown);
		float blink = smoothstep(0.3, 0.6, sin(clock * 0.9 + seed * 10.0));
		vec2 ep = g - vec2(sin(clock * 0.5 + seed * 5.0) * R * 0.3, -R * 0.1);
		for (int k = 0; k < 2; k++) {
			vec2 e = (ep - vec2((float(k) - 0.5) * 12.0, 0.0)) / vec2(3.5, 1.6);
			dk_glow(acc, GH_GREEN, dk_fill((length(e) - 1.0) * 3.0, 1.0) * blink * inside * shown * 0.9);
		}
	} else if (mode < 63.5) {
		// Rancor no ar: fiapos verdes e roxos que sobem da névoa.
		float clock = fx.x;
		bool kid = par >= 9.5;
		float shown = clamp(par - (kid ? 10.0 : 0.0), 0.0, 1.0);
		float R = S.x * 0.5;
		vec2 c = q - vec2(0.0, 20.0);
		float t = clamp(-c.y / (S.y - 40.0), 0.0, 1.0);
		float foot = length(vec2(c.x / R, max(c.y, 0.0) / (R * 0.55)));
		float wid = (1.0 - smoothstep(0.45, 0.85, foot)) * (1.0 - smoothstep(0.0, R * 0.4, c.y));
		float w1 = gh_wisps(vec2(c.x * 1.4, c.y + clock * 30.0), clock, seed);
		float w2 = gh_wisps(vec2(c.x * 1.1 + 40.0, c.y * 0.8 + clock * 22.0), clock * 1.3, seed + 0.5);
		float up = (1.0 - t) * smoothstep(0.0, 0.1, 1.0 - t) * wid;
		dk_glow(acc, kid ? GH_MINT : GH_GREEN, w1 * up * 0.35 * shown);
		dk_glow(acc, GH_VIOLET, w2 * up * 0.4 * shown);
	} else if (mode < 70.5) {
		// Maldição (potenciador): n chamas roxas giram em volta dos pés (a passada de trás, mais escura) e a névoa de maldição sobe
		// atrás; com 4 ou mais, anel de runas no chão.
		float n = clamp(floor(mod(par, 10.0) + 0.5), 1.0, 6.0);
		bool front = par >= 9.5;
		float clock = fx.x;
		vec2 b = q - vec2(0.0, 10.0);
		if (!front) {
			vec2 hb = (q - vec2(0.0, -4.0)) / vec2(16.0 + n, 24.0 + n * 2.0);
			float sm = dk_fbm(q * 0.1 + vec2(0.0, clock * 1.5));
			dk_over(acc, vec3(0.14, 0.05, 0.22), exp(-dot(hb, hb) * 2.2) * sm * (0.15 + 0.05 * n));
			dk_glow(acc, GH_VIOLET, exp(-pow((length(hb) - 0.85) * 5.0, 2.0)) * (0.15 + 0.05 * n) * sm);
			if (n > 3.5) {
				vec2 e = (q - vec2(0.0, 20.0)) / vec2(26.0, 8.0);
				float an = atan(e.y, e.x) + clock * 0.8;
				float rune = step(0.5, fract(an / DK_TAU * 12.0));
				dk_glow(acc, GH_VIOLET, exp(-pow((length(e) - 1.0) * 10.0, 2.0)) * (0.4 + 0.4 * rune));
			}
		}
		for (int k = 0; k < 6; k++) {
			float fk = float(k);
			if (fk >= n) break;
			float a = clock * 1.2 + fk / n * DK_TAU;
			float sa = sin(a);
			if ((sa >= 0.0) != front) continue;
			vec2 c = vec2(cos(a) * 20.0, sa * 6.0 + 8.0);
			float bright = front ? 1.0 : 0.55;
			gh_flame(acc, q - c, 2.8, 9.0, GH_VIOLET, GH_LAV, bright, clock, fk * 0.31);
		}
	} else {
		// Passo Fantasma: véu translúcido que escorre para trás e para cima do corpo e brilhos frios que piscam.
		float n = clamp(floor(mod(par, 10.0) + 0.5), 1.0, 6.0);
		bool front = par >= 9.5;
		float clock = fx.x;
		vec2 b = q - vec2(0.0, 2.0);
		if (!front) {
			float w1 = gh_wisps(vec2(b.x * 1.6, b.y + clock * 40.0), clock, 0.3);
			float body = exp(-pow(b.x / (16.0 + n), 2.0) - pow(b.y / (26.0 + n * 1.5), 2.0));
			dk_glow(acc, GH_CYAN, w1 * body * (0.35 + 0.08 * n));
			dk_over(acc, GH_DUSK, body * 0.08 * n);
			dk_glow(acc, GH_BLUE, exp(-pow((length(b / vec2(18.0 + n, 26.0 + n)) - 1.0) * 6.0, 2.0)) * (0.15 + 0.05 * n));
		}
		for (int k = 0; k < 6; k++) {
			float fk = float(k);
			if (fk >= n) break;
			float t = fract(clock * 0.7 + fk / n);
			float a = fk * 2.4 + floor(clock * 0.7 + fk / n) * 1.7;
			vec2 c = vec2(sin(a) * 18.0, 18.0 - t * 44.0);
			bool is_front = mod(fk, 2.0) < 0.5;
			if (is_front != front) continue;
			dk_glow(acc, GH_WHITE, dk_glint(b - c, 6.0) * sin(t * 3.1416) * 0.9);
		}
	}

	acc = clamp(acc, 0.0, 4.0);
	if (acc.a <= 0.002 && max(acc.r, max(acc.g, acc.b)) <= 0.004) {
		discard;
	}
	COLOR = vec4(min(acc.rgb, vec3(2.0)), clamp(acc.a, 0.0, 1.0));
	COLOR *= attack_alpha;
}
