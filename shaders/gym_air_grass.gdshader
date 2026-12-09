shader_type canvas_item;

// Nuvens de pólen da arena de Planta (Ginásio de Celadon, plano docs/plans/2026-12-09-kanto.md, fatia K5c;
// scripts/arena_grass.gd). Um quad no ar, por cima de quem anda e por baixo dos efeitos de golpe; só mistura alfa (sem
// BackBufferCopy). Cada nuvem (clouds: centro, raio agora, opacidade) é um tufo de bolhas com borda que ondula, sombra
// embaixo, luz em cima e grãos de pólen que sobem girando; alfa em degraus pontilhados (pixel art, SC_PX = 2). Na fúria
// as nuvens ficam mais densas e alaranjadas.
// GL Compatibility: só aritmética e hash.

#include "res://shaders/scenery_common.gdshaderinc"

uniform vec4 clouds[12];
uniform int cloud_n = 0;
uniform vec3 pollen[3];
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
	for (int i = 0; i < 12; i++) {
		if (i >= cloud_n) {
			break;
		}
		vec4 c = clouds[i];
		if (c.z <= 0.0 || c.w <= 0.0) {
			continue;
		}
		// A nuvem paira um pouco acima do chão (o núcleo no chão é a sombra) e é achatada.
		vec2 q = p - (c.xy + vec2(0.0, -10.0));
		q.y /= 0.8;
		float dd = length(q);
		float ang = atan(q.y, q.x);
		float edge = c.z * (0.82 + 0.18 * sc_noise(vec2(ang * 2.2 + float(i) * 3.0, t * 0.5 + float(i)), 981));
		if (dd > edge) {
			continue;
		}
		float k = 1.0 - dd / edge;
		// Bolhas: o ruído dá os tufos; luz em cima-esquerda, sombra embaixo.
		float puff = sc_fbm(q / 26.0 + vec2(t * 0.08, -t * 0.05) + float(i) * 5.0, 982);
		float lit = dot(normalize(q + vec2(0.001)), vec2(-0.5, -0.85)) * (1.0 - k) + puff * 0.6;
		vec3 cc = lit > 0.55 ? pollen[2] : (lit > 0.05 ? pollen[1] : pollen[0]);
		cc = mix(cc, vec3(1.0, 0.62, 0.3), rage * 0.28);
		float a = c.w * (0.28 + 0.22 * smoothstep(0.0, 0.5, k) + 0.1 * puff + rage * 0.08);
		// Borda que brilha (contorno legível).
		if (k < 0.08) {
			cc = pollen[2];
			a = c.w * 0.62;
		}
		// Grãos de pólen que sobem girando.
		vec2 g = q / SC_PX + vec2(sin(t * 1.3 + float(i)) * 3.0, t * 9.0);
		ivec2 cell = ivec2(floor(g / 7.0));
		if (sc_hash(cell + ivec2(i * 17, 0), 983) < 0.22) {
			vec2 sp = vec2(cell) * 7.0 + vec2(3.0);
			if (length(g - sp) < 1.0) {
				cc = vec3(1.0, 0.97, 0.75);
				a = c.w * 0.9;
			}
		}
		// Alfa em degraus pontilhados.
		float step_a = a > 0.5 ? a : (b < a * 2.0 ? a : a * 0.55);
		if (step_a > best) {
			best = step_a;
			col = cc;
		}
	}
	COLOR = vec4(col, best);
}
