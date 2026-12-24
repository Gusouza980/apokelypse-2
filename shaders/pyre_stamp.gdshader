shader_type canvas_item;
render_mode unshaded, blend_mix;

// Um motivo do atlas do Moltres carimbado no mundo (PyreMovesArt._stamp), girado na grade de arte (1 px de arte = 2 px).
// Cada quad é um draw_primitive e leva o próprio motivo, sem uniform por carimbo: UV = centro (px a partir do nó),
// COLOR = (rumo em voltas, motivo / 128, (rampa + 8 × modo) / 32, quanto some em pontilhado).

#include "res://shaders/pyre_moves_common.gdshaderinc"

uniform sampler2D motifs : filter_nearest;

varying vec2 v_world;
varying flat vec2 v_at;
varying flat vec2 v_dir;
varying flat vec4 v_what; // motivo, rampa, modo, dissolução

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	v_at = (MODEL_MATRIX * vec4(UV, 0.0, 1.0)).xy;
	float a = COLOR.r * TAU;
	v_dir = vec2(cos(a), sin(a));
	float w = floor(COLOR.b * 32.0 + 0.5);
	v_what = vec4(floor(COLOR.g * 128.0 + 0.5), mod(w, 8.0), floor(w / 8.0), COLOR.a);
}

void fragment() {
	vec2 cell = floor(v_world / 2.0);
	vec2 d = cell + 0.5 - floor(v_at / 2.0);
	vec2 o = floor(vec2(dot(d, v_dir), dot(d, vec2(-v_dir.y, v_dir.x))) + 32.0);
	if (o.x < 0.0 || o.y < 0.0 || o.x > 63.0 || o.y > 63.0) {
		discard;
	}
	int v = int(v_what.x);
	vec4 t = texelFetch(motifs, ivec2(int(o.x) + (v % 8) * 64, int(o.y) + (v / 8) * 64), 0);
	if (t.a < 0.5 || pm_bayer2(cell * 0.5) * 0.25 + pm_bayer2(cell) < v_what.w) {
		discard;
	}
	COLOR = pm_ink(cell, int(t.r * 15.94 + 0.5), int(v_what.y), int(v_what.z));
	if (COLOR.a <= 0.0) {
		discard;
	}
}
