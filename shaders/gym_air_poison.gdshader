shader_type canvas_item;

// O ar da arena de Veneno (Ginásio de Fuchsia, plano docs/plans/2026-12-09-kanto.md, fatia K5d; scripts/arena_poison.gd).
// Um quad no ar, por cima de quem anda e por baixo dos efeitos de golpe; só mistura alfa (sem BackBufferCopy):
// - o gás (gas_c: centro, raio agora, opacidade): massa pesada e baixa que gira devagar por dentro (ruído torcido), roxa
//   com luz em cima, borda clara que ondula e bolhas verdes que sobem e estouram;
// - as bombas de fumaça (puffs: 0..1 estouro, 1..2 a fumaça juntando em volta de quem vai sumir): bolos de fumaça cinza
//   que se abrem e somem, ou fiapos em espiral que se fecham;
// - a visão fechada (blind 0..1): fora de um círculo de `vision` px em volta do jogador (eye) tudo escurece em roxo, com a
//   borda pontilhada; os tiros por baixo continuam visíveis (alfa máximo 0,74).
// Alfa em degraus pontilhados (pixel art, SC_PX = 2). Na fúria o gás fica mais denso e esverdeado.
// GL Compatibility: só aritmética e hash.

#include "res://shaders/scenery_common.gdshaderinc"

uniform vec4 gas_c[10];
uniform int gas_n = 0;
uniform vec4 puffs[8];
uniform int puff_n = 0;
uniform vec3 gas[4];
uniform vec3 smoke[3];
uniform vec3 slime = vec3(0.66, 0.88, 0.29);
uniform vec2 eye = vec2(0.0);
uniform float blind = 0.0;
uniform float vision = 150.0;
uniform float rage = 0.0;

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	ivec2 ap = ivec2(floor(wpos / SC_PX));
	vec2 p = (vec2(ap) + 0.5) * SC_PX;
	float b = sc_bayer(ap);
	float t = TIME;
	float best = 0.0;
	vec3 col = vec3(0.0);
	for (int i = 0; i < 10; i++) {
		if (i >= gas_n) {
			break;
		}
		vec4 c = gas_c[i];
		if (c.z <= 0.0 || c.w <= 0.0) {
			continue;
		}
		// O gás é baixo e achatado (fica rente ao chão).
		vec2 q = p - (c.xy + vec2(0.0, -6.0));
		q.y /= 0.72;
		float dd = length(q);
		float ang = atan(q.y, q.x);
		float edge = c.z * (0.84 + 0.16 * sc_noise(vec2(ang * 2.6 + float(i) * 3.0, t * 0.6 + float(i)), 1401));
		if (dd > edge) {
			continue;
		}
		float k = 1.0 - dd / edge;
		// Redemoinho: o ruído é torcido pelo ângulo e pelo tempo (gira devagar por dentro), em bolos que se empilham.
		float sw = ang + t * 0.35 + (1.0 - k) * 1.4;
		vec2 rq = vec2(cos(sw), sin(sw)) * dd;
		float puff = sc_fbm(rq / 20.0 + float(i) * 5.0, 1402);
		float puff2 = sc_fbm(q / 11.0 + vec2(t * 0.12, -t * 0.2) + float(i) * 3.0, 1404);
		float dens = smoothstep(0.0, 0.42, k) * (0.62 + 0.6 * puff) + 0.15 * puff2;
		if (dens < 0.18) {
			continue;
		}
		// Luz de cima-esquerda nos bolos, miolo escuro e fiapos claros que giram.
		float lit = dot(normalize(q + vec2(0.001)), vec2(-0.45, -0.89)) * (1.0 - k) * 0.7 + puff * 0.8 + puff2 * 0.3;
		vec3 cc = lit > 0.78 ? gas[2] : (lit > 0.4 ? gas[1] : gas[0]);
		if (abs(puff2 - 0.52) < 0.012) {
			cc = gas[3];
		}
		cc = mix(cc, slime * 0.75, rage * 0.2 + 0.18 * step(0.74, puff));
		float a = c.w * clamp(dens, 0.0, 1.0) * (0.84 + rage * 0.1);
		// Bolhas que sobem e estouram.
		vec2 g = q / SC_PX + vec2(sin(t * 1.1 + float(i)) * 2.0, t * 7.0);
		ivec2 cell = ivec2(floor(g / 8.0));
		float h = sc_hash(cell + ivec2(i * 13, 0), 1403);
		if (h < 0.2 && k > 0.12) {
			vec2 sp = vec2(cell) * 8.0 + vec2(4.0);
			float r = 1.0 + h * 5.0;
			float bd = length(g - sp);
			if (bd < r && bd > r - 0.9) {
				cc = slime;
				a = max(a, c.w * 0.85);
			}
		}
		float step_a = a > 0.5 ? a : (b < a * 2.0 ? a : a * 0.5);
		if (step_a > best) {
			best = step_a;
			col = cc;
		}
	}
	// Bombas de fumaça.
	for (int i = 0; i < 8; i++) {
		if (i >= puff_n) {
			break;
		}
		vec4 c = puffs[i];
		vec2 q = p - (c.xy + vec2(0.0, -22.0));
		float dd = length(q);
		float ang = atan(q.y, q.x);
		float a = 0.0;
		vec3 cc = smoke[1];
		if (c.w < 1.0) {
			// Estouro: bolos de fumaça que se abrem e somem.
			float u = c.w;
			float r = c.z * (0.45 + 0.75 * sqrt(u));
			float edge = r * (0.75 + 0.25 * sc_noise(vec2(ang * 3.0 + float(i) * 2.0, u * 3.0), 1411));
			if (dd < edge) {
				float puff = sc_fbm(q / 14.0 + vec2(0.0, u * 2.0) + float(i) * 7.0, 1412);
				float lit = dot(normalize(q + vec2(0.001)), vec2(-0.5, -0.85)) * 0.6 + puff * 0.8;
				cc = lit > 0.62 ? smoke[2] : (lit > 0.25 ? smoke[1] : smoke[0]);
				a = (1.0 - u) * (0.65 + 0.25 * puff);
				// O miolo abre antes (o estouro fica oco).
				if (dd < r * u * 0.7) {
					a *= 0.35;
				}
			}
		} else {
			// Juntando: fiapos em espiral que se fecham em volta de quem vai sumir.
			float u = c.w - 1.0;
			float r = c.z * (1.2 - 0.7 * u);
			float sp = fract((ang + dd * 0.035 - t * 3.0) * 3.0 / 6.28318);
			if (dd < r && dd > r * 0.25 && sp < 0.22) {
				cc = mix(smoke[1], gas[2], 0.35);
				a = (0.25 + 0.5 * u) * (1.0 - dd / r * 0.5);
			}
		}
		float step_a = a > 0.5 ? a : (b < a * 2.0 ? a : a * 0.5);
		if (step_a > best) {
			best = step_a;
			col = cc;
		}
	}
	// Visão fechada pelo gás: escurece fora do círculo do jogador, com a borda pontilhada.
	if (blind > 0.0) {
		float de = length(p - eye);
		float k = smoothstep(vision * 0.9, vision + 50.0, de + (b - 0.5) * 22.0) * blind * 0.74;
		if (k > 0.0) {
			vec3 dark = mix(vec3(0.05, 0.02, 0.08), gas[0] * 0.4, 0.5);
			float na = best + k * (1.0 - best);
			col = (col * best + dark * k * (1.0 - best)) / max(na, 0.001);
			best = na;
		}
	}
	COLOR = vec4(col, best);
}
