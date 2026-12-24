shader_type canvas_item;

// Arena do Ancião Li, no alto da Torre Sprout (plano docs/plans/2026-12-24-johto.md, J1; scripts/gym_arena.gd monta o quad). O
// mesmo cedro do salão, em anéis; no centro, o brasão do Bellsprout em laca (`art`, de tools/paint_sprout_arena.gd); cercadura
// de tatame; parapeito de laca vermelha; por fora, a varanda da torre à noite. Reage à inclinação como o piso do salão.

#include "res://shaders/scenery_common.gdshaderinc"

uniform vec2 center = vec2(0.0);
uniform float radius = 448.0;
uniform float rage = 0.0;
uniform vec3 f_moss[5];
uniform sampler2D art : filter_nearest, repeat_disable;

#include "res://shaders/sprout_wood.gdshaderinc"

const vec3 SA_RED[4] = vec3[4](vec3(0.170, 0.043, 0.059), vec3(0.340, 0.082, 0.098), vec3(0.560, 0.170, 0.133), vec3(0.816, 0.408, 0.247));
const vec3 SA_STRAW[3] = vec3[3](vec3(0.435, 0.384, 0.220), vec3(0.560, 0.500, 0.300), vec3(0.660, 0.600, 0.370));

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

vec3 sa_ring(ivec2 ap, vec2 p, float r, float wide) {
	float ring = floor(r / wide);
	float g = r - ring * wide;
	float many = floor(5.0 + ring * 2.0);
	float turn = (atan(p.y, p.x) / 6.2831853 + 0.5) * many + ring * 0.37;
	float id = mod(floor(turn), many);
	float arc = 6.2831853 * r / many;
	return sp_plank(ap, vec2(fract(turn) * arc, g), vec2(arc, wide), sc_hash(ivec2(int(id), int(ring)), 2103), vec2(fract(turn) * arc, g + ring * 31.0));
}

void fragment() {
	ivec2 ap = ivec2(floor((wpos - center) / SC_PX));
	vec2 p = vec2(ap) + 0.5;
	float r = length(p);
	float a = atan(p.y, p.x);
	float b = sc_bayer(ap);
	float t = floor(TIME * 12.0) / 12.0;
	float edge = radius / SC_PX - 14.0; // onde o corpo para
	vec3 col;
	if (r < edge - 26.0) {
		col = sa_ring(ap, p, r, 16.0);
		ivec2 size = textureSize(art, 0);
		ivec2 q = ap + size / 2;
		if (q.x >= 0 && q.y >= 0 && q.x < size.x && q.y < size.y) {
			vec4 s = texelFetch(art, q, 0);
			// Laca gasta: o veio da madeira aparece por baixo.
			if (s.a > 0.5 && sc_noise(vec2(ap) / vec2(9.0, 2.0), 2110) < 0.54) col = s.rgb * (0.26 + 0.85 * dot(col, vec3(0.4)));
		}
		if (r > edge - 28.0) col = SP_INK;
	} else if (r < edge) {
		// Cercadura de tatame, em gomos.
		float d = r - (edge - 26.0);
		float seg = (a / 6.2831853 + 0.5) * 24.0;
		float l = fract(seg) * 6.2831853 * r / 24.0;
		col = SA_STRAW[int(mod(floor(d), 2.0)) == 0 ? 2 : 1] * (0.86 + 0.2 * sc_hash(ivec2(int(floor(seg)), 5), 2111));
		if (mod(floor(l), 8.0) < 1.0) col *= 0.92;
		if (d < 3.0 || d > 23.0) col = mod(floor(l / 2.0), 4.0) < 1.0 ? SP_GREEN[1] : SP_GREEN[0];
		if (l < 1.0) col = SP_INK * 1.6;
		if (d > 19.0) col *= 0.80;
	} else if (r < edge + 14.0) {
		// Parapeito: travessa de laca com luz em cima e balaústres.
		float d = r - edge;
		float l = mod(a * r, 13.0);
		col = d < 1.0 ? SP_INK : (d < 3.0 ? SA_RED[3] : (d < 6.0 ? SA_RED[2] : (d < 7.0 ? SP_INK : (l < 4.0 ? SA_RED[1] : SP_INK * 0.9))));
		if (d >= 12.0) col = d < 13.0 ? SA_RED[2] : SA_RED[0];
		if (rage > 0.5 && d < 3.0 && d >= 1.0 && mod(floor(a * 20.0 + t * 8.0), 4.0) < 1.0) col = vec3(1.0, 0.72, 0.36);
	} else {
		// Varanda: tábuas corridas na penumbra, com a luz que vaza da arena.
		float row = floor(p.y / 12.0);
		float u = p.x + sc_hash(ivec2(int(row), 3), 2112) * 140.0;
		float id = floor(u / 96.0);
		col = sp_plank(ap, vec2(u - id * 96.0, p.y - row * 12.0), vec2(96.0, 12.0), sc_hash(ivec2(int(id), int(row)), 2113), vec2(u, p.y));
		float glow = floor(clamp(1.0 - (r - edge) / 190.0, 0.0, 1.0) * 5.0 + (b - 0.5) * 0.9) / 5.0;
		col *= mix(vec3(0.20, 0.18, 0.30), vec3(0.72, 0.62, 0.62), clamp(glow, 0.0, 1.0));
	}
	if (r < edge) {
		col = sp_litter(ap, col);
		col = sp_react(ap, col, b, t);
		float glow = floor(clamp(1.10 - r / (edge * 1.25), 0.0, 1.0) * 5.0 + (b - 0.5) * 0.9) / 5.0;
		col *= mix(vec3(0.84, 0.78, 0.82), vec3(1.30, 1.14, 0.90), clamp(glow, 0.0, 1.0));
	}
	COLOR = vec4(col, 1.0);
}
