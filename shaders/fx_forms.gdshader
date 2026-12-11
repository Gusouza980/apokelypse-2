shader_type canvas_item;
render_mode blend_mix, unshaded;
global uniform float attack_alpha; // opacidade dos golpes (Configurações)

// Efeitos das formas corrigidas em lote (FireFx, camadas "formas"; plano 2026-12-04-ataques-erros-e-evolucao,
// T3). Pixel art em células de 2 px nos eixos do mundo, paletas de forms_common.gdshaderinc.
// INSTANCE_CUSTOM: x = progresso 0..1, y = seed, z = parâmetro, w = modo:
//   (0 e 2, o Vento Prateado e a Agulha Dupla, passaram para fx_bug.gdshader no T4 dos golpes de Inseto)
//   1 palmas (Surpresa: duas mãos se fecham à frente e estalam em raios amarelos)
//   3 tremor (Magnitude, no chão: rachaduras, cratera e anel de poeira; z = magnitude 0..1, 1 = ouro;
//     z < 0 = linha lateral da evoluída, mais rasa e apagada, com |z| no lugar da magnitude)
//   4 sopro (Sopro do Dragão: chamas roxo-azuladas saem da boca no leque z)
//   5 corte de ar (Cortador de Ar: três crescentes brancos abrem no leque z)
//   6 estalo do sinal (ponta do Raio Sinal: estrela verde-amarela e anel)
// T4 (zonas de atordoar, Últimos Respeitos e Substituto):
//   7 aviso da zona (chão; z = look 0 punho, 1 gelo, 2 pedras, 3/4 pisada e pisada grande, 5 genérico,
//     6 segunda pisada da Pataleta evoluída)
//   8 impacto da zona (ar; mesmo look; pousa em ZONE_LAND_U, o quad sobe ZONE_FALL px)
//   9 chão congelado (Liofilização)
//   10 fantasma e 11 língua, 12 boneco (camada própria do AreaSystem, que segue os arrays de jogo)
//   13 estouro do boneco, 14 anel da atração do boneco (chão)

#include "res://shaders/forms_common.gdshaderinc"

varying vec4 fx;
varying vec2 size_px;
varying vec2 axis;

void vertex() {
	fx = INSTANCE_CUSTOM;
	size_px = vec2(length(MODEL_MATRIX[0].xy), length(MODEL_MATRIX[1].xy)) * 64.0;
	axis = normalize(MODEL_MATRIX[0].xy);
}

float ease_out(float x) {
	x = clamp(x, 0.0, 1.0);
	return 1.0 - (1.0 - x) * (1.0 - x);
}

// Mão aberta vista de cima (Surpresa): palma arredondada, polegar para fora e punho. Distância
// com sinal (< 0 dentro); `part` = 0 palma, 1 punho.
float hand_sd(vec2 h, float k, out int part) {
	vec2 b = abs(h - vec2(1.0 * k, 0.0)) - vec2(6.0 * k, 3.0 * k);
	float palm = length(max(b, 0.0)) + min(max(b.x, b.y), 0.0) - 2.0 * k;
	float tt;
	float thumb = fm_seg(h, vec2(-2.0 * k, 3.5 * k), vec2(2.5 * k, 6.0 * k), tt) - 1.4 * k;
	vec2 cb = abs(h - vec2(-8.0 * k, 0.0)) - vec2(1.8 * k, 3.6 * k);
	float cuff = length(max(cb, 0.0)) + min(max(cb.x, cb.y), 0.0);
	float d = min(palm, thumb);
	part = cuff < d ? 1 : 0;
	return min(d, cuff);
}

// ---------------------------------------------------------------- T4: zonas, fantasmas e boneco

// Altura de onde caem o punho, as pedras e o pé (px); igual a AreaSystem.ZONE_FALL.
const float ZONE_FALL = 60.0;
// O impacto pousa em 0,1 s de 0,6 s de vida (AreaSystem.ZONE_LAND / ZONE_HIT_LIFE).
const float ZONE_LAND_U = 0.1667;
// Segunda pisada (look 6): raio da primeira em relação ao dela (1 / balance stomp_twin_r = 1 / 1,4).
// Só o desenho usa: as rachaduras nascem na borda da primeira.
const float TWIN_IN = 0.714;

// Paleta da zona por "look": 0 punho (Lutador), 1 gelo, 2 pedra, 3/4 pisada (Terra), 5 genérico (Normal).
// step 0 contorno, 1 escuro, 2 meio, 3 claro, 4 pálido.
int zone_pal(int look, int step) {
	if (look == 0) return 60 + step;
	if (look == 1) return 70 + step;
	if (look == 2) return 80 + step;
	if (look == 3 || look == 4 || look == 6) return 30 + step;
	return 40 + step;
}

// Aviso no chão: a sombra do que vai cair cresce, o chão enche do centro ao aro no tempo do aviso
// e o aro tracejado pisca no fim. z = look.
void zone_warn(vec2 q, vec2 cell, vec2 sz, float u, float par, float seed, float t, inout int rank, inout float alpha) {
	int look = int(par + 0.5);
	float R = sz.x * 0.5 - 6.0;
	float k = R / 55.0;
	float l = length(q);
	float an = atan(q.y, q.x);
	float e = ease_out(u);
	float sh = 1e5;
	if (look == 0) {
		sh = length(q / vec2(1.0, 0.7)) - R * (0.12 + 0.36 * u * u);
	} else if (look == 2) {
		for (int i = 0; i < 5; i++) {
			float a = float(i) * 1.2566 + seed;
			vec2 c = vec2(cos(a), sin(a)) * R * 0.74;
			sh = min(sh, length((q - c) / vec2(1.0, 0.7)) - R * (0.05 + 0.15 * u * u));
		}
	} else if (look == 3 || look == 4 || look == 6) {
		float sc = k * (look == 4 ? 1.3 : (look == 6 ? 1.15 : 1.0)) * (0.45 + 0.55 * u);
		vec2 f = q / sc;
		float sole = length((f - vec2(0.0, 3.0)) / vec2(1.0, 0.7)) - 13.0;
		for (int i = 0; i < 3; i++) {
			sole = min(sole, length(f - vec2((float(i) - 1.0) * 9.0, -8.0)) - 4.5);
		}
		sh = sole * sc;
	}
	float fill = R * e;
	float R0 = R * TWIN_IN;
	if (look == 6) {
		// A onda sai da borda da primeira pisada: o chão escurece e levanta do aro dela para fora.
		fill = mix(R0, R, e);
	}
	if (sh < 0.0 && fm_bayer(cell) < 0.35 + 0.55 * u) {
		rank = look == 1 ? 70 : (look == 0 ? 60 : 90);
		alpha = 0.5;
	} else if (look == 6 && l > R0 && l < fill && fm_bayer(cell) < 0.16 + 0.3 * u) {
		rank = 31;
		alpha = 0.6;
	} else if (look != 6 && l < fill && fm_bayer(cell) < 0.1 + 0.18 * u) {
		rank = zone_pal(look, 2);
		alpha = 0.5;
	}
	if (look == 6) {
		// Rachaduras em zigue-zague que correm da borda da primeira até o aro da segunda.
		float run = R0 * 0.8 + (R - R0 * 0.8) * ease_out(min(1.0, u * 1.5));
		for (int i = 0; i < 10; i++) {
			float fi = float(i);
			float a = fi * 0.6283 + seed + (fm_hash(fi, seed, 9.0) - 0.5) * 0.4;
			vec2 dir = vec2(cos(a), sin(a));
			float along = dot(q, dir);
			if (along < R0 * 0.8 || along > run) continue;
			float jag = (fm_noise(vec2(along * 0.14, fi * 7.0 + seed)) - 0.5) * 9.0;
			float off = abs(dot(q, vec2(-dir.y, dir.x)) - jag);
			float w = 0.7 + 1.3 * (1.0 - (along - R0 * 0.8) / max(R - R0 * 0.8, 1.0));
			if (off < w) {
				rank = 30;
				alpha = 0.9;
			} else if (off < w + 1.6) {
				rank = 33;
				alpha = 0.55;
			}
		}
	}
	if (look == 1) {
		// Gelo: cristais que crescem do aro para dentro.
		for (int i = 0; i < 12; i++) {
			float a = float(i) * 0.5236 + seed;
			vec2 dir = vec2(cos(a), sin(a));
			float len = R * (0.08 + 0.2 * fm_hash(float(i), seed, 3.0)) * e;
			float tt;
			if (len > 1.0 && fm_seg(q, dir * R, dir * (R - len), tt) < 1.0) {
				rank = 73;
				alpha = 0.85;
			}
		}
		if (l < R && fm_hash(cell.x, cell.y, floor(t * 10.0) + seed) > 0.985) {
			rank = 75;
			alpha = 1.0;
		}
	}
	if (abs(l - fill) < (look == 6 ? 2.0 : 1.2) && u < 0.97) {
		rank = zone_pal(look, look == 6 ? 4 : 3);
		alpha = look == 6 ? 0.85 : 0.7;
	}
	float n = max(6.0, floor(R * 6.2832 / 12.0));
	float dash = fract(an / 6.2832 * n + t * 0.6);
	// A segunda pisada só tem 0,3 s de aviso: pisca mais cedo e mais rápido.
	bool blink = look == 6 ? (u > 0.5 && fract(t * 18.0) < 0.5) : (u > 0.68 && fract(t * 14.0) < 0.5);
	if (abs(l - R) < 1.6) {
		if (dash < 0.6 || blink) {
			rank = blink ? zone_pal(look, 4) : zone_pal(look, 3);
			alpha = 0.95;
		} else {
			rank = zone_pal(look, 1);
			alpha = 0.6;
		}
	}
	alpha *= smoothstep(0.0, 0.1, u);
}

// Punho visto de cima, apontando para baixo (Soco Dinâmico). Distância com sinal; part: 0 mão,
// 1 punho da luva, 2 polegar, 3 nós dos dedos.
float fist_sd(vec2 b, out int part) {
	vec2 bb = abs(b) - vec2(8.0, 6.0);
	float body = length(max(bb, 0.0)) + min(max(bb.x, bb.y), 0.0) - 4.0;
	float kn = 1e5;
	for (int i = 0; i < 4; i++) {
		kn = min(kn, length(b - vec2(-7.5 + float(i) * 5.0, 7.0)) - 3.2);
	}
	vec2 cb = abs(b - vec2(0.0, -13.0)) - vec2(8.0, 4.0);
	float cuff = length(max(cb, 0.0)) + min(max(cb.x, cb.y), 0.0);
	float tt;
	float thumb = fm_seg(b, vec2(-11.0, -2.0), vec2(-2.0, 3.0), tt) - 3.0;
	float d = min(body, kn);
	part = kn < body ? 3 : 0;
	if (thumb < d) {
		part = 2;
	}
	d = min(d, thumb);
	if (cuff < d) {
		part = 1;
	}
	return min(d, cuff);
}

// Pedra de contorno irregular (Tumba de Pedra). n = posição normalizada no elipsoide.
float rock_sd(vec2 p, vec2 rad, float s, out vec2 n) {
	n = p / rad;
	float a = atan(n.y, n.x);
	float wob = 0.12 * sin(a * 3.0 + s * 5.0) + 0.07 * sin(a * 5.0 + s * 11.0);
	return (length(n) - 1.0 - wob) * min(rad.x, rad.y);
}

// Impacto da zona, no ar: o quad começa ZONE_FALL px acima e o chão fica em g = 0. z = look.
void zone_hit(vec2 q, vec2 cell, vec2 sz, float u, float par, float seed, float t, inout int rank, inout float alpha) {
	int look = int(par + 0.5);
	float R = sz.x * 0.5 - 20.0;
	float k = clamp(R / 55.0, 0.7, 1.8);
	vec2 g = q - vec2(0.0, ZONE_FALL * 0.5);
	float f = clamp(u / ZONE_LAND_U, 0.0, 1.0);
	float v = clamp((u - ZONE_LAND_U) / (1.0 - ZONE_LAND_U), 0.0, 1.0);
	bool landed = u >= ZONE_LAND_U;
	float l = length(g);
	alpha = 1.0;
	// Onda de choque no chão, comum a todos.
	if (landed) {
		for (int w = 0; w < 3; w++) {
			if (w == 1 && look != 4 && look != 6) break;
			if (w == 2 && look != 6) break;
			float vv = clamp((v - float(w) * 0.12) / 0.4, 0.0, 1.0);
			if (vv <= 0.0 || vv >= 1.0) continue;
			// A segunda pisada solta três anéis; o último passa do aro (sem sair do quad).
			float rr = min(R * (0.25 + 0.75 * ease_out(vv)) * (w == 1 ? 1.15 : (w == 2 ? 1.25 : 1.0)), R + 17.0);
			float th = (2.5 * (1.0 - vv) + 0.8) * (look == 6 && w == 0 ? 1.5 : 1.0);
			if (abs(l - rr) < th && fm_bayer(cell) > vv * 0.9) rank = zone_pal(look, g.y < 0.0 ? 4 : 3);
		}
	}
	if (look == 0) {
		// Soco Dinâmico: o punho cai, amassa no chão, estrela de impacto, e sobe sumindo.
		if (landed && v < 0.45) {
			for (int i = 0; i < 8; i++) {
				float a = float(i) * 0.7854 + 0.39 + seed;
				vec2 dir = vec2(cos(a), sin(a) * 0.7);
				float d0 = 8.0 * k + ease_out(v / 0.45) * 18.0 * k;
				float d1 = d0 + 12.0 * k * (1.0 - v / 0.45);
				float tt;
				if (fm_seg(g, dir * d0, dir * d1, tt) < 1.3) rank = i % 2 == 0 ? 45 : 65;
			}
		}
		float drop = landed ? 0.0 : (1.0 - f * f) * (ZONE_FALL + 10.0);
		float lift = landed ? max(0.0, v - 0.5) * 50.0 : 0.0;
		float sq = landed && v < 0.18 ? (1.0 - v / 0.18) * 0.28 : 0.0;
		float fk = k * 1.6; // o punho é maior que a zona padrão pede (lê melhor no meio da horda)
		vec2 b = (g - vec2(0.0, -12.0 * fk - drop - lift)) / fk;
		b.y /= 1.0 - sq;
		b.x /= 1.0 + sq * 0.6;
		if (!landed) {
			// Traços da queda acima do punho.
			for (int i = 0; i < 3; i++) {
				float x = (float(i) - 1.0) * 7.0;
				if (abs(b.x - x) < 0.8 && b.y < -17.0 && b.y > -17.0 - 24.0 * (1.0 - f * 0.5)) rank = 64;
			}
		}
		int part;
		float d = fist_sd(b, part) * fk;
		if (d < 0.0 && !(landed && v > 0.55 && fm_bayer(cell) < (v - 0.55) * 2.4)) {
			if (d > -1.6) rank = 60;
			else if (part == 1) rank = abs(b.y + 13.0) < 1.2 ? 62 : 65;
			else if (part == 2) rank = b.y < 0.0 ? 64 : 63;
			else if (part == 3) rank = b.y < 6.0 ? 63 : 61;
			else if (b.x < -4.0 && b.y < -2.0) rank = 64;
			else if (b.x > 5.0) rank = 61;
			else rank = 62;
		}
	} else if (look == 1) {
		// Liofilização: brilho frio que se junta e estacas de gelo que rompem o chão e se partem.
		if (!landed) {
			for (int i = 0; i < 8; i++) {
				float a = float(i) * 0.7854 + seed + f * 1.5;
				vec2 c = vec2(cos(a), sin(a) * 0.7) * R * (1.0 - f) * 0.9;
				if (length(g - c) < 1.5) rank = 75;
			}
		}
		vec2 P[7] = vec2[7](vec2(-0.15, -0.62), vec2(0.45, -0.45), vec2(-0.58, -0.2), vec2(0.08, -0.04),
			vec2(0.62, 0.14), vec2(-0.36, 0.36), vec2(0.26, 0.52));
		float best = -1e5;
		int sel = -1;
		for (int i = 0; i < 7; i++) {
			float fi = float(i);
			float grow = ease_out(clamp((u - ZONE_LAND_U + 0.04 - fi * 0.012) / 0.08, 0.0, 1.0));
			if (grow <= 0.0) continue;
			vec2 base = P[i] * R * 0.82 + (vec2(fm_hash(fi, seed, 1.0), fm_hash(fi, seed, 2.0)) - 0.5) * 6.0;
			float h = (i == 3 ? 30.0 : 15.0 + 11.0 * fm_hash(fi, seed, 3.0)) * k * grow;
			float wb = h * 0.34 + 2.0;
			float top = base.y - h;
			if (g.y > base.y + 1.0 || g.y < top) continue;
			float half_w = wb * clamp((g.y - top) / max(h, 0.01), 0.0, 1.0);
			float dx = g.x - base.x - (fm_hash(fi, seed, 4.0) - 0.5) * (base.y - g.y) * 0.3;
			if (abs(dx) < half_w && base.y > best) {
				best = base.y;
				if (abs(dx) > half_w - 1.6 || g.y > base.y - 1.0) sel = 70;
				else if (dx < -half_w * 0.3) sel = 75;
				else if (dx < 0.6) sel = 74;
				else if (dx < half_w * 0.5) sel = 73;
				else sel = 72;
			}
		}
		if (sel >= 0 && !(v > 0.6 && fm_bayer(cell) < (v - 0.6) * 2.6)) rank = sel;
	} else if (look == 2) {
		// Tumba de Pedra: cinco pedras caem no aro e deslizam para dentro, fechando a tumba.
		float best = -1e5;
		int sel = -1;
		for (int i = 0; i < 5; i++) {
			float fi = float(i);
			float a = fi * 1.2566 + seed;
			float fall_u = clamp((u + 0.06 - fi * 0.012) / ZONE_LAND_U, 0.0, 1.0);
			float drop = (1.0 - fall_u * fall_u) * (ZONE_FALL + 20.0);
			float close = ease_out(clamp(v / 0.14, 0.0, 1.0));
			vec2 base = vec2(cos(a), sin(a)) * R * mix(0.74, 0.58, close);
			vec2 rad = vec2(9.0, 10.5) * k * (0.85 + 0.3 * fm_hash(fi, seed, 7.0));
			float sink = max(0.0, v - 0.65) * 14.0;
			vec2 c = base - vec2(0.0, rad.y * 0.8 + drop - sink);
			if (g.y > base.y + 2.0) continue;
			vec2 n;
			float d = rock_sd(g - c, rad, fi + seed, n);
			if (d < 0.0 && base.y > best) {
				best = base.y;
				if (d > -1.6) sel = 80;
				else if (n.x + n.y < -0.55) sel = 84;
				else if (n.x + n.y > 0.55) sel = 81;
				else if (abs(n.x * 0.8 - n.y + 0.2) < 0.08) sel = 81; // rachadura
				else sel = fm_hash(cell.x, cell.y, fi) > 0.8 ? 82 : 83;
			}
		}
		if (sel >= 0 && !(v > 0.65 && fm_bayer(cell) < (v - 0.65) * 2.8)) rank = sel;
	} else if (look == 3 || look == 4 || look == 6) {
		// Pataleta: um pé com três garras desce, pisa e sobe; a 3ª pisada é maior, e a segunda onda
		// da evoluída (6) cai de cima com traços de queda e amassa mais.
		bool twin = look == 6;
		float big = look == 4 ? 1.35 : (twin ? 1.15 : 1.0);
		float kk = k * big;
		float drop = landed ? 0.0 : (1.0 - f * f) * ZONE_FALL;
		float lift = landed ? max(0.0, v - 0.4) * 60.0 : 0.0;
		float sq = landed && v < 0.15 ? (1.0 - v / 0.15) * (twin ? 0.32 : 0.22) : 0.0;
		vec2 b = (g - vec2(0.0, -drop - lift)) / kk;
		b.y /= 1.0 - sq;
		b.x /= 1.0 + sq * 0.5;
		bool gone = landed && v > 0.4 && fm_bayer(cell) < (v - 0.4) * 2.0;
		if (twin && !landed) {
			for (int i = 0; i < 4; i++) {
				float x = (float(i) - 1.5) * 9.0;
				if (abs(b.x - x) < 0.8 && b.y < -46.0 && b.y > -46.0 - 16.0 * (1.0 - f * 0.6)) rank = 34;
			}
		}
		// perna, domo do pé e garras
		bool leg = abs(b.x) < 11.0 && b.y < -12.0 && b.y > -44.0;
		float dome = length((b - vec2(0.0, -8.0)) / vec2(19.0, 10.0)) - 1.0;
		bool foot = dome < 0.0 && b.y < 0.0;
		int claw = -1;
		for (int i = 0; i < 3; i++) {
			vec2 c = b - vec2((float(i) - 1.0) * 9.0, -1.0);
			if (c.y > -2.0 && c.y < 3.0 && abs(c.x) < 2.6 * (1.0 - (c.y + 2.0) / 5.5)) claw = c.x < 0.0 ? 43 : 42;
		}
		if (!gone && b.y > -44.0) {
			if (claw >= 0) rank = claw;
			else if (foot) {
				float edge = dome * 11.0;
				if (edge > -1.6 / kk || b.y > -1.6 / kk) rank = 30;
				else if (b.x < -6.0 && b.y < -12.0) rank = 34;
				else if (b.x > 8.0 || b.y > -4.0) rank = 32;
				else rank = 33;
			} else if (leg && fm_bayer(cell) < clamp((b.y + 44.0) / 16.0, 0.0, 1.0)) {
				rank = abs(b.x) > 9.6 ? 30 : (b.x < -4.0 ? 34 : (b.x > 5.0 ? 32 : 33));
			}
		}
		// Poeira dos lados.
		if (landed && v < 0.5 && rank < 0) {
			for (int s = 0; s < 4; s++) {
				if (s >= 2 && !twin) break;
				float side = s % 2 == 0 ? -1.0 : 1.0;
				// Na segunda pisada a poeira vai mais longe e sobe um par de nuvens atrás do pé.
				float far = twin ? 34.0 : 24.0;
				vec2 c = s < 2 ? vec2(side * (12.0 + far * ease_out(v / 0.5)) * kk, -4.0 - 6.0 * v)
					: vec2(side * (8.0 + 16.0 * ease_out(v / 0.5)) * kk, (-12.0 - 10.0 * v) * kk);
				if (length(g - c) < (5.0 + 4.0 * v) * kk && fm_bayer(cell) > v * 1.6) rank = g.y < c.y ? 34 : 33;
			}
		}
	} else if (landed && v < 0.3 && l < 6.0 * (1.0 - v / 0.3)) {
		rank = 44;
	}
	alpha = 1.0 - smoothstep(0.82, 1.0, u);
}

// Chão congelado da Liofilização: geada pontilhada e veios de gelo que somem.
void zone_frost(vec2 q, vec2 cell, vec2 sz, float u, float seed, inout int rank, inout float alpha) {
	float R = sz.x * 0.5 - 6.0;
	float l = length(q);
	float e = ease_out(u / 0.1);
	if (l < R * e) {
		float n = fm_noise(cell * 0.35 + seed);
		if (fm_bayer(cell) < 0.5 - u * 0.55 + n * 0.25 - (l / R) * 0.25) rank = n > 0.55 ? 74 : 73;
	}
	for (int i = 0; i < 6; i++) {
		float a = float(i) * 1.0472 + seed + (fm_hash(float(i), seed, 9.0) - 0.5) * 0.4;
		vec2 dir = vec2(cos(a), sin(a));
		vec2 tip = dir * R * 0.9 * e;
		float tt;
		if (fm_seg(q, vec2(0.0), tip, tt) < 1.0) rank = 75;
		vec2 mid = tip * 0.55;
		for (int s = 0; s < 2; s++) {
			float b = a + (s == 0 ? 0.6 : -0.6);
			if (fm_seg(q, mid, mid + vec2(cos(b), sin(b)) * R * 0.22 * e, tt) < 1.0) rank = 74;
		}
	}
	if (abs(l - R * e) < 1.2) rank = 72;
	alpha = 0.85 * (1.0 - smoothstep(0.5, 1.0, u));
}

const float GHOST_SCALE = 1.35; // o desenho do fantasma em unidades de 1 px, ampliado
const float GHOST_BODY = 24.0; // meio do corpo acima do chão (AreaSystem.GHOST_BODY)
const float GHOST_FLOOR = 28.0; // o chão fica abaixo do centro do quad (AreaSystem.GHOST_FLOOR)

// Fantasminha: dentro do contorno?
bool ghost_in(vec2 b, float ph) {
	if (length(b - vec2(0.0, -3.0)) < 8.0) return true;
	return abs(b.x) < 8.0 && b.y > -3.0 && b.y < 4.5 + 1.8 * sin(b.x * 0.9 + ph * 9.0);
}

// Cor do pixel do fantasma em coordenadas do corpo (olhando para +x); −1 = fora.
int ghost_px(vec2 b, float mouth, float ph) {
	if (!ghost_in(b, ph)) return -1;
	if (!ghost_in(b + vec2(2.0, 0.0), ph) || !ghost_in(b - vec2(2.0, 0.0), ph)
			|| !ghost_in(b + vec2(0.0, 2.0), ph) || !ghost_in(b - vec2(0.0, 2.0), ph)) return 90;
	// Olhos de 4 × 4 px com brilho no alto (os dois deslocados para o lado que olha).
	for (int i = 0; i < 2; i++) {
		vec2 e = b - vec2(i == 0 ? 3.0 : -3.0, -6.0);
		if (e.x > -0.5 && e.x < 2.5 && e.y > -0.5 && e.y < 2.5) return e.x < 1.0 && e.y < 1.0 ? 97 : 90;
	}
	if (mouth > 0.05) {
		vec2 m = b - vec2(2.0, 0.0);
		if (abs(m.x) < 2.5 && m.y > -0.5 && m.y < 0.5 + 2.6 * mouth) return m.y > 1.0 ? 96 : 90;
	}
	if (b.x < -3.0 && b.y < -6.0) return 97;
	if (b.y > 3.0) return 92;
	if (b.x > 4.0 || b.y > 1.0) return 93;
	return 94;
}

// Fantasma de Últimos Respeitos. g: origem no chão. app: 0..1 nasce da sombra, 1..2 se desfaz.
// zf = lado (±) × (1 + boca aberta 0..1).
void ghost(vec2 g, vec2 cell, float app, float seed, float zf, float t, inout int rank, inout float alpha) {
	float face = zf < 0.0 ? -1.0 : 1.0;
	float mouth = clamp(abs(zf) - 1.0, 0.0, 1.0);
	float rise = min(app, 1.0);
	float gone = max(app - 1.0, 0.0);
	float pool = 1.0 - smoothstep(0.55, 1.0, rise);
	float srx = mix(8.0, 14.0, pool) * clamp(rise / 0.25, 0.0, 1.0) * (1.0 - gone * 0.8);
	float sl = length(g / vec2(srx, srx * 0.4));
	if (srx > 0.5 && sl < 1.0) {
		rank = pool > 0.0 && sl > 0.7 && fm_bayer(cell) < pool ? 91 : 90;
		alpha = 0.3 + 0.5 * pool;
	}
	float up = ease_out(clamp((rise - 0.25) / 0.75, 0.0, 1.0));
	vec2 b = (g - vec2(0.0, -GHOST_BODY * up - gone * 12.0)) / GHOST_SCALE;
	b.x *= face;
	int r = ghost_px(b, mouth, t * 0.9 + seed);
	if (r >= 0 && !(rise < 1.0 && g.y > -1.0) && !(gone > 0.0 && fm_bayer(cell) < gone * 1.1)
			&& !(b.y > 3.0 && fm_bayer(cell) < 0.2)) {
		rank = r;
		alpha = 0.92;
	}
}

// Língua da lambida: o quad vai da boca (x = −L/2) ao alvo. p = tempo da lambida / 0,3 s; a ponta
// chega no alvo em p = 0,3 (o acerto, ghost_lash_hit) e volta.
void tongue(vec2 q, vec2 sz, float p, float t, inout int rank, inout float alpha) {
	float L = sz.x - 8.0;
	float x = q.x + L * 0.5;
	float e = p < 0.3 ? ease_out(p / 0.3) : 1.0 - (p - 0.3) / 0.7;
	float tip = L * e;
	if (x < -1.0 || x > tip + 4.0) return;
	float wave = sin(x * 0.35 - t * 25.0) * 1.2 * clamp(x / 10.0, 0.0, 1.0) * (p < 0.3 ? 1.0 : 0.4);
	float y = q.y - wave;
	float dt = length(vec2(x - tip, y));
	bool stem = x <= tip && abs(y) < 2.0;
	if (!stem && dt >= 3.4) return;
	rank = (stem && abs(y) > 1.0 && dt > 2.4) || (!stem && dt > 2.2) ? 96 : 95;
	if (dt < 3.4 && abs(y) < 0.6 && x > tip - 0.5) rank = 96;
	alpha = 1.0;
}

// Boneco de palha e retalho: dentro do contorno?
bool doll_in(vec2 b) {
	if (length(b - vec2(0.0, -31.0)) < 7.0) return true;
	if (b.y > -25.0 && b.y < -5.0 && abs(b.x) < 6.0 + (b.y + 25.0) / 20.0 * 3.0) return true;
	if (b.y > -6.0 && b.y < 0.0 && abs(abs(b.x) - 3.5) < 2.0) return true;
	float tt;
	vec2 a = vec2(abs(b.x), b.y);
	if (fm_seg(a, vec2(7.0, -20.0), vec2(13.0, -23.0), tt) < 2.2) return true;
	if (b.y < -36.0 && abs(b.x) < 5.5) {
		float col = floor((b.x + 6.0) / 2.0);
		return b.y > -38.0 - 4.0 * fm_hash(col, 3.0, 7.0);
	}
	return false;
}

int doll_px(vec2 b) {
	if (!doll_in(b)) return -1;
	if (!doll_in(b + vec2(2.0, 0.0)) || !doll_in(b - vec2(2.0, 0.0))
			|| !doll_in(b + vec2(0.0, 2.0)) || !doll_in(b - vec2(0.0, 2.0))) return 100;
	float col = floor((b.x + 20.0) / 2.0);
	float row = floor((b.y + 50.0) / 2.0);
	if (b.y < -36.5) return mod(col, 2.0) < 1.0 ? 107 : 104; // cabelo de palha
	if (length(b - vec2(0.0, -31.0)) < 7.0) {
		for (int i = 0; i < 2; i++) {
			if (length(b - vec2(i == 0 ? -3.0 : 3.0, -32.0)) < 1.6) return 100; // olhos de botão
		}
		if (b.y > -28.5 && b.y < -26.5 && abs(b.x) < 4.0) return mod(col, 2.0) < 1.0 ? 101 : 103; // boca costurada
		if (b.x < -2.0 && b.y < -33.0) return 104;
		return b.x > 3.0 ? 102 : 103;
	}
	if (b.y > -25.5 && b.y < -23.0) return 107; // cordão do pescoço
	if (b.y > -6.0) return b.y > -4.0 && b.y < -2.0 ? 101 : (mod(col, 2.0) < 1.0 ? 107 : 104); // pernas
	if (abs(b.x) > 6.5 && b.y < -17.0) return mod(row + col, 2.0) < 1.0 ? 107 : 104; // braços
	if (b.y > -14.5 && b.y < -12.0) return 107; // cinto
	vec2 pa = b - vec2(2.5, -19.0);
	if (abs(pa.x) < 3.0 && abs(pa.y) < 3.0) return abs(pa.x) > 1.5 && abs(pa.y) > 1.5 ? 100 : 105; // retalho
	vec2 pb = b - vec2(-3.0, -9.0);
	if (abs(pb.x) < 2.0 && abs(pb.y) < 2.0) return 106;
	if (abs(b.x + 0.5) < 0.6 && mod(row, 2.0) < 1.0) return 101; // costura
	if (b.x > 4.0) return 102;
	if (b.x < -4.0) return 104;
	return fm_hash(col, row, 1.0) > 0.78 ? 102 : 103;
}

// Boneco do Substituto. age e left em s; shake 0..1 (inimigo perto).
void doll(vec2 g, vec2 cell, float age, float left, float shake, float t, inout int rank, inout float alpha) {
	if (length(g / vec2(11.0, 3.5)) < 1.0) {
		rank = 100;
		alpha = 0.35;
	}
	float off_y = 0.0;
	float bx = 1.0;
	float by = 1.0;
	if (age < 0.12) {
		float a = 1.0 - age / 0.12;
		off_y = -18.0 * a * a;
	} else if (age < 0.34) {
		float s = (age - 0.12) / 0.22;
		float sq = sin(s * 3.1416) * 0.25 * (1.0 - s);
		by = 1.0 - sq;
		bx = 1.0 + sq;
	}
	bool flash = false;
	if (left < 0.35) {
		float sw = 1.0 - left / 0.35;
		bx *= 1.0 + 0.16 * sw;
		by *= 1.0 + 0.16 * sw;
		flash = sw > 0.3 && fract(t * 16.0) < 0.5;
	}
	float sx = sin(t * 38.0) * 1.6 * shake;
	vec2 b = vec2((g.x - sx) / bx, (g.y - off_y) / by);
	b.x += b.y * sin(t * 21.0) * 0.07 * shake;
	int r = doll_px(b);
	if (r >= 0) {
		rank = flash && r != 100 ? 43 : r;
		alpha = 1.0;
	}
}

// Estouro do boneco: nuvem, fiapos de palha voando e o anel do estouro (raio do dano) no chão.
// O quad fica 14 px acima do chão.
void doll_pop(vec2 q, vec2 cell, vec2 sz, float u, float seed, inout int rank, inout float alpha) {
	float R = sz.x * 0.5 - 12.0;
	vec2 g = q - vec2(0.0, 14.0);
	float v = u / 0.35;
	if (v < 1.0 && abs(length(g / vec2(1.0, 1.0)) - R * ease_out(v)) < 2.0 * (1.0 - v) + 0.8 && fm_bayer(cell) > v * 0.9) {
		rank = 104;
	}
	for (int i = 0; i < 6; i++) {
		float fi = float(i);
		float a = fi * 1.0472 + seed;
		vec2 c = vec2(cos(a), sin(a) * 0.8) * (4.0 + 12.0 * ease_out(u)) - vec2(0.0, 6.0 * u);
		float rr = (6.0 + 6.0 * ease_out(u / 0.4)) * (1.0 - u * 0.6);
		if (length(q - c) < rr && fm_bayer(cell) > u * 1.15) rank = q.y - c.y < -rr * 0.3 ? 43 : 42;
	}
	if (u < 0.85) {
		for (int i = 0; i < 10; i++) {
			float fi = float(i);
			float a = fm_hash(fi, seed, 1.0) * 6.2832;
			vec2 c = vec2(cos(a), sin(a)) * (6.0 + R * 0.85 * ease_out(u)) + vec2(0.0, 34.0 * u * u);
			float o = a + u * 9.0 * (fm_hash(fi, seed, 2.0) - 0.5);
			vec2 h = vec2(cos(o), sin(o)) * 3.0;
			float tt;
			if (fm_seg(q, c - h, c + h, tt) < 1.0) rank = i % 3 == 0 ? 104 : (i % 3 == 1 ? 107 : 105);
		}
	}
	if (u < 0.2) {
		float s = 9.0 * (1.0 - u / 0.2);
		if ((abs(q.x) < 1.2 && abs(q.y) < s) || (abs(q.y) < 1.2 && abs(q.x) < s)) rank = 44;
	}
	alpha = 1.0 - smoothstep(0.7, 1.0, u);
}

// Anel discreto da atração do boneco: fecha até o raio, com setas para dentro. O quad tem 1,15 ×
// o raio de folga.
void lure_ring(vec2 q, vec2 cell, vec2 sz, float u, float seed, float t, inout int rank, inout float alpha) {
	float W = (sz.x * 0.5 - 4.0) / 1.15;
	float l = length(q);
	float an = atan(q.y, q.x);
	float e = ease_out(u / 0.5);
	float rr = W * (1.12 - 0.12 * e);
	float n = max(8.0, floor(W * 6.2832 / 14.0));
	if (abs(l - rr) < 1.6 && fract(an / 6.2832 * n - t * 0.3) < 0.55) rank = 43;
	for (int i = 0; i < 6; i++) {
		float a = float(i) * 1.0472 + seed;
		vec2 dir = vec2(cos(a), sin(a));
		vec2 c = dir * (rr - 6.0 - 14.0 * e);
		vec2 p = vec2(dot(q - c, dir), dot(q - c, vec2(-dir.y, dir.x)));
		if (abs(p.x - abs(p.y) * 0.8) < 1.2 && abs(p.y) < 5.0) rank = 107;
	}
	alpha = 0.8 * (1.0 - smoothstep(0.45, 1.0, u));
}

void fragment() {
	float u = fx.x;
	float seed = fx.y * 997.0;
	float par = fx.z;
	float mode = fx.w;
	// q: eixos do quad (x = para a frente); w: eixos do mundo, presos à célula de 2 px.
	vec2 q = (UV - 0.5) * size_px;
	vec2 w = vec2(q.x * axis.x - q.y * axis.y, q.x * axis.y + q.y * axis.x);
	vec2 cell = floor(w / FM_PX);
	w = (cell + 0.5) * FM_PX;
	q = vec2(w.x * axis.x + w.y * axis.y, -w.x * axis.y + w.y * axis.x);
	float t = TIME;
	int rank = -1;
	float alpha = 1.0;

	if (mode < 1.5) {
		// Surpresa: as mãos chegam acelerando, batem em u = 0,3 e tremem; raios e clarão saem do meio.
		float k = size_px.x / 52.0;
		float meet = 0.3;
		float e = clamp(u / meet, 0.0, 1.0);
		e = e * e;
		float gap = (1.0 - e) * 16.0 * k;
		float v = clamp((u - meet) / (1.0 - meet), 0.0, 1.0);
		float shake = u > meet ? sin(u * 90.0) * (1.0 - v) * 1.5 : 0.0;
		if (u > meet) {
			for (int i = 0; i < 8; i++) {
				float a = float(i) * 0.7854 + 0.39 + seed;
				vec2 dir = vec2(cos(a), sin(a));
				float d0 = 9.0 * k + ease_out(v) * 16.0 * k;
				float d1 = d0 + 8.0 * k * (1.0 - v);
				float tt;
				if (d1 > d0 + 1.0 && fm_seg(q, dir * d0, dir * d1, tt) < 1.2) rank = i % 2 == 0 ? 45 : 44;
			}
			if (v < 0.3 && abs(length(q) - (5.0 + v * 30.0) * k) < 1.5) rank = 44;
			if (v < 0.15 && length(q) < 5.0 * k) rank = 44;
		}
		for (int s = 0; s < 2; s++) {
			float side = s == 0 ? -1.0 : 1.0;
			vec2 h = q - vec2(-4.0 * k, side * (gap + 4.2 * k) + shake);
			h.y *= side; // polegar para fora
			int part;
			float d = hand_sd(h, k, part);
			if (d < 0.0) {
				if (d > -1.6) rank = 40;
				else if (part == 1) rank = 41;
				// Dedos: dois vãos na frente da palma.
				else if (h.x > 2.5 * k && h.y < 2.6 * k && abs(abs(h.y + 0.4 * k) - 1.7 * k) < 0.7) rank = 41;
				else if (h.y > 2.0 * k) rank = 42;
				else if (h.y < -2.5 * k && h.x > -3.0 * k) rank = 44;
				else rank = 43;
			}
		}
		alpha = 1.0 - smoothstep(0.75, 1.0, u);
	} else if (mode < 3.5) {
		// Tremor no chão: rachaduras que abrem em 0,12 da vida, cratera e anel de poeira; ficam e somem.
		bool side = par < 0.0;
		bool gold = par > 0.99;
		float m = clamp(abs(par), 0.0, 1.0);
		float thin = side ? 0.7 : 1.0;
		vec2 g = vec2(q.x, q.y * size_px.x / max(size_px.y, 1.0));
		float R = size_px.x * 0.5 - 2.0;
		float l = length(g);
		float grow = ease_out(u / 0.12);
		int n = side ? 3 + int(m * 2.0) : 5 + int(m * 3.0);
		for (int i = 0; i < 8; i++) {
			if (i >= n) break;
			float fi = float(i);
			float a = fi / float(n) * 6.2832 + (fm_hash(fi, seed, 1.0) - 0.5) * 0.6 + seed;
			vec2 dir = vec2(cos(a), sin(a));
			vec2 perp = vec2(-dir.y, dir.x);
			float L = R * (0.4 + 0.25 * fm_hash(fi, seed, 2.0) + 0.25 * m) * grow;
			vec2 p1 = dir * L * 0.35 + perp * (fm_hash(fi, seed, 3.0) - 0.5) * R * 0.18;
			vec2 p2 = dir * L * 0.7 + perp * (fm_hash(fi, seed, 4.0) - 0.5) * R * 0.18;
			vec2 p3 = dir * L;
			float t1;
			float t2;
			float t3;
			float d1 = fm_seg(g, vec2(0.0), p1, t1);
			float d2 = fm_seg(g, p1, p2, t2);
			float d3 = fm_seg(g, p2, p3, t3);
			float along = d1 < d2 && d1 < d3 ? t1 * 0.33 : (d2 < d3 ? 0.33 + t2 * 0.33 : 0.66 + t3 * 0.34);
			float d = min(d1, min(d2, d3));
			float th = mix(2.4 + m, 0.8, along) * thin;
			if (d < th) rank = 30;
			else if (d < th + 1.6 && rank < 0) rank = 33;
		}
		float crater = R * 0.15 * (1.0 + m * 0.6);
		if (side) {
			// Sem cratera: a lateral só racha.
		} else if (l < crater) rank = l < crater * 0.6 ? 30 : 31;
		else if (l < crater + 1.6 && rank != 30) rank = gold ? 36 : 34;
		float v = u / 0.35;
		if (v < 1.0) {
			float rr = R * (0.25 + 0.75 * ease_out(v));
			float th = ((2.0 + 2.5 * m) * (1.0 - v) + 1.0) * thin;
			if (abs(l - rr) < th && fm_bayer(cell) > v * 0.7) {
				rank = g.y < 0.0 ? (gold ? 36 : 34) : (gold ? 35 : 33);
			} else if (rr - l > 0.0 && rr - l < R * 0.3 && fm_bayer(cell) < 0.3 * (1.0 - v) && rank < 0) {
				rank = 32;
			}
		}
		alpha = (1.0 - smoothstep(0.6, 1.0, u)) * (side ? 0.7 : 1.0);
	} else if (mode < 4.5) {
		// Sopro do Dragão: chamas roxas no leque, mais quentes perto da boca; o quad começa na boca.
		float L = size_px.x;
		float x = q.x + L * 0.5;
		float half_a = par * 0.5 + 0.12;
		float an = atan(q.y, max(x, 0.001));
		float reach = L * (0.35 + 0.65 * ease_out(u / 0.45));
		if (x > 0.0 && abs(an) < half_a && x < reach) {
			float n = fm_noise(vec2(x * 0.09 - t * 11.0, q.y * 0.13 + seed)) * 0.6
				+ fm_noise(vec2(x * 0.2 - t * 17.0, q.y * 0.26 - seed)) * 0.4;
			float heat = n + 0.62 - x / reach * 0.85 - abs(an) / half_a * 0.4 - u * 0.55;
			if (heat > 0.78) rank = 5;
			else if (heat > 0.62) rank = 4;
			else if (heat > 0.46) rank = 3;
			else if (heat > 0.32) rank = 2;
			else if (heat > 0.22) rank = 1;
		}
		alpha = 1.0 - smoothstep(0.7, 1.0, u);
	} else if (mode < 5.5) {
		// Cortador de Ar: três crescentes que abrem no leque, com sombra azul atrás.
		float L = size_px.x;
		vec2 p = vec2(q.x + L * 0.5, q.y);
		float r = length(p);
		float an = atan(p.y, max(p.x, 0.001));
		for (int i = 2; i >= 0; i--) {
			float fi = float(i);
			float rr = L * (0.22 + 0.6 * ease_out(u)) - fi * 7.0;
			float span = par * 0.5 * (1.0 - fi * 0.15) + 0.1;
			float taper = 1.0 - smoothstep(span * 0.4, span, abs(an));
			float th = (2.6 - fi * 0.6) * taper;
			if (p.x > 0.0 && th > 0.5) {
				if (abs(r - rr) < th) rank = i == 0 ? 14 : (i == 1 ? 13 : 12);
				else if (r < rr - th && r > rr - th - 2.0 && i == 0) rank = 11;
			}
		}
		alpha = 1.0 - smoothstep(0.6, 1.0, u);
	} else if (mode < 6.5) {
		// Estalo do sinal: estrela de 6 pontas e anel.
		float v = u;
		float l = length(q);
		float a = atan(q.y, q.x) + seed;
		float arm = 5.0 + 10.0 * ease_out(v);
		float ray = abs(sin(a * 3.0));
		if (l < arm * (1.0 - v * 0.5) && ray < 0.18 + 2.0 / max(l, 1.0)) rank = l < 4.0 ? 25 : 24;
		if (l < 3.0 * (1.0 - v)) rank = 25;
		if (abs(l - (3.0 + 12.0 * v)) < 1.0 && fm_bayer(cell) > v * 0.8) rank = 23;
		alpha = 1.0 - smoothstep(0.6, 1.0, u);
	} else if (mode < 7.5) {
		zone_warn(q, cell, size_px, u, par, fx.y * 6.2832, t, rank, alpha);
	} else if (mode < 8.5) {
		zone_hit(q, cell, size_px, u, par, fx.y * 6.2832, t, rank, alpha);
	} else if (mode < 9.5) {
		zone_frost(q, cell, size_px, u, fx.y * 6.2832, rank, alpha);
	} else if (mode < 10.5) {
		// Fantasma (camada própria do AreaSystem): x = aparição, y = fase, z = lado × (1 + boca). O chão
		// fica 20 px abaixo do centro do quad.
		ghost(q - vec2(0.0, GHOST_FLOOR), cell, fx.x, fx.y * 6.2832, par, t, rank, alpha);
	} else if (mode < 11.5) {
		tongue(q, size_px, u, t, rank, alpha);
	} else if (mode < 12.5) {
		// Boneco (camada do AreaSystem): x = idade, y = vida que falta, z = tremor.
		doll(q - vec2(0.0, 20.0), cell, fx.x, fx.y, par, t, rank, alpha);
	} else if (mode < 13.5) {
		doll_pop(q, cell, size_px, u, fx.y * 6.2832, rank, alpha);
	} else {
		lure_ring(q, cell, size_px, u, fx.y * 6.2832, t, rank, alpha);
	}
	if (rank < 0 || alpha <= 0.0) discard;
	COLOR = vec4(fm_col(rank), alpha);
	COLOR.a *= attack_alpha;
}
