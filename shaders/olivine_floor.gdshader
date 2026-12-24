shader_type canvas_item;

// Arena da Jasmine, o alto do farol (plano docs/plans/2026-12-24-johto.md, J9; scripts/gym_arena.gd monta o quad). Laje da galeria com a
// Insígnia Mineral (`art`) em volta da lanterna, os trilhos de latão por onde a luz corre de um espelho a outro, a borda de chapa, a
// vidraça baixa, o passadiço e o mar de noite. Pisos de assets/maps/olivine_house.png. `heat`: calor da luz concentrada no chão.

#include "res://shaders/scenery_common.gdshaderinc"

uniform vec2 center = vec2(0.0);
uniform float radius = 640.0;
uniform float rage = 0.0;
uniform vec3 f_moss[5];
uniform sampler2D art : source_color, filter_nearest, repeat_disable;
uniform sampler2D oliv_house : source_color, filter_nearest, repeat_disable;
uniform float dark = 0.0;

const vec3 INK = vec3(0.055, 0.071, 0.149);
const vec3 BRASS = vec3(0.77, 0.53, 0.20);
const float ARM = 136.0; // px de arte do meio ao espelho, em x e em y

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

vec3 cell(ivec2 q, int col) {
	return texelFetch(oliv_house, ivec2(col * 64 + (q.x & 63), 48 + (q.y & 63)), 0).rgb;
}

void fragment() {
	ivec2 ap = ivec2(floor((wpos - center) / SC_PX));
	vec2 p = vec2(ap) + 0.5;
	vec2 q = abs(p);
	float r = length(p);
	float a = atan(p.y, p.x) / 6.2831853 + 0.5;
	float b = sc_bayer(ap);
	float t = TIME;
	float edge = radius / SC_PX - 14.0; // onde o corpo para
	vec3 col;
	if (r < edge) {
		col = cell(ap, 0);
		float diag = abs(q.x - q.y) * 0.7071;
		float side = min(abs(q.x - ARM), abs(q.y - ARM));
		float rail = max(q.x, q.y) < ARM + 2.0 ? min(diag, side) : diag;
		if (r > 84.0 && rail < 3.0) col = rail < 1.0 ? INK : (rail < 2.0 ? BRASS : BRASS * 0.55); // trilho de latão
		if (r < 84.0) {
			col = cell(ap, 1) * 1.05;
			if (r > 80.0) col = r > 83.0 ? INK : (r > 81.0 ? BRASS * 1.2 : BRASS * 0.6);
			else if (r > 62.0) {
				float tick = fract(a * 72.0);
				if (tick < 0.16 && (r > 74.0 || fract(a * 8.0 + 0.01) < 0.05)) col = BRASS * 1.15;
			}
		}
		ivec2 s = textureSize(art, 0);
		ivec2 m = ap - ivec2(0, 214) + s / 2; // a insígnia, no lado do jogador
		if (m.x >= 0 && m.y >= 0 && m.x < s.x && m.y < s.y) {
			vec4 c = texelFetch(art, m, 0);
			if (c.a > 0.5) col = mix(col, c.rgb, 0.62);
		}
		if (r > edge - 34.0) { // borda de chapa rebitada
			float d = edge - r;
			col = cell(ap, 3);
			if (d > 32.0) col = d > 33.0 ? INK : BRASS;
			float u = fract(a * 96.0) - 0.5;
			if (abs(d - 17.0) < 2.0 && abs(u) * 6.28 * r / 96.0 < 2.0) col = f_moss[3];
		}
		// Plinto da lanterna: o retângulo sólido.
		vec2 e = q - vec2(40.0, 24.0);
		if (e.x < 0.0 && e.y < 0.0) {
			float rim = min(-e.x, -e.y);
			col = rim < 1.0 ? INK : (rim < 3.0 ? BRASS : f_moss[2] * (0.92 + 0.14 * sc_noise(p / vec2(5.0, 3.0), 2620)));
		} else if (max(e.x, e.y) < 6.0 && p.y > -24.0) col *= b < 0.6 ? 0.55 : 0.78;
		// Sombra dos blocos dos espelhos.
		vec2 g = abs(q - vec2(ARM)) - 16.0;
		if (max(g.x, g.y) < 5.0 && max(g.x, g.y) > 0.0 && b < 0.7) col *= 0.6;
		if (sc_noise(p / vec2(23.0, 15.0), 2621) > 0.72 + b * 0.12) col = mix(col, vec3(0.80, 0.84, 0.84), 0.12);
		float l = 0.75 * clamp(1.0 - r / 190.0, 0.0, 1.0) * (1.0 - dark * 0.8) + 0.35 * smoothstep(edge - 90.0, edge, r);
		l = floor(clamp(l * 5.0 + (b - 0.5) * 0.9, 0.0, 5.0)) / 5.0;
		col *= mix(vec3(0.72, 0.78, 1.0), vec3(1.18, 1.06, 0.88), l);
	} else if (r < edge + 18.0) { // vidraça baixa em caixilhos de latão
		float d = r - edge;
		float u = fract(a * 60.0);
		float w = 6.2831853 * edge / 60.0;
		if (d < 1.0 || d > 17.0) col = INK;
		else if (d < 4.0) col = d < 3.0 ? BRASS * 1.2 : BRASS * 0.6;
		else if (d > 14.0) col = BRASS * 0.75;
		else if (u * w < 2.0) col = BRASS;
		else {
			col = vec3(0.13, 0.25, 0.42);
			if (mod(u * w + d, 23.0) < 4.0) col = vec3(0.38, 0.60, 0.72);
			if (rage > 0.5 && mod(floor(a * 60.0) + floor(t * 6.0), 5.0) < 1.0) col = vec3(0.98, 0.66, 0.30);
		}
	} else if (r < edge + 46.0) {
		float d = r - edge - 18.0;
		col = d > 26.0 ? BRASS * 0.9 : cell(ap, 12) * (d < 6.0 ? 0.6 : 0.9);
		if (d > 25.0 && d < 26.0) col = INK;
	} else {
		float d = r - edge - 46.0;
		int step_ = int(floor(t * 3.0));
		col = cell(ap + ivec2(step_, step_ / 3), 11);
		float x = abs(p.x - 150.0 - p.y * 0.2 - sc_noise(vec2(p.y / 9.0, floor(t * 2.0) * 0.4), 2622) * 26.0);
		if (x < 40.0 && sc_hash(ivec2(ap.x >> 3, (ap.y >> 1) + step_ / 4), 2623) > 0.62 + x / 120.0) col = mix(col, vec3(0.80, 0.90, 0.90), 0.6);
		if (d < 10.0) {
			float u = fract(a * 150.0);
			if (d > 7.0) col = d < 9.0 ? BRASS * 1.2 : BRASS * 0.55;
			else col = u < 0.25 ? BRASS * 0.8 : col * 0.5;
		}
	}
	COLOR = vec4(col, 1.0);
}
