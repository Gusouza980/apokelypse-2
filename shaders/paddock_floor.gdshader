shader_type canvas_item;

// Chão do recinto do raro gigante, final da Zona Safari (plano docs/plans/2026-12-22-kanto-mapas-secretos.md, S2v;
// scripts/gym_arena.gd monta o quad e scripts/paddock_arena_art.gd entrega a textura, de tools/paint_paddock_arena.py). O
// capim da savana, fora da cerca, balança um pixel com a rajada; na fúria (`rage`) corre poeira rala junto da cerca.
// Uma leitura por pixel; GL Compatibility.

#include "res://shaders/scenery_common.gdshaderinc"

uniform vec2 center = vec2(0.0);
uniform float radius = 640.0;
uniform sampler2D art : filter_nearest, repeat_disable;
uniform float rage = 0.0;
uniform vec3 hall = vec3(0.557, 0.427, 0.18);

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 q = floor((wpos - center) / SC_PX);
	ivec2 size = textureSize(art, 0);
	ivec2 ap = ivec2(q) + size / 2;
	float r2 = dot(q, q);
	if (r2 > 104976.0) { // 324 px de arte: fora da cerca
		float t = floor(TIME * 6.0) / 6.0;
		float wave = sin(q.x * 0.035 + q.y * 0.012 - t * 1.6) * sin(q.x * 0.011 - q.y * 0.03 - t * 0.7);
		if (wave > 0.55 && (ap.y & 3) != 3) ap.x -= 1;
	}
	vec3 col = hall;
	if (ap.x >= 0 && ap.y >= 0 && ap.x < size.x && ap.y < size.y) col = texelFetch(art, ap, 0).rgb;
	if (rage > 0.0 && r2 > 56000.0 && r2 < 97000.0) {
		float lane = floor(sqrt(r2) / 3.0);
		float a = atan(q.y, q.x) * 46.0 - floor(TIME * 12.0) * (0.5 + mod(lane, 3.0) * 0.18) + lane * 7.7;
		if (sc_hash(ivec2(int(floor(a)), int(lane)), 91) < 0.045 * rage) col = mix(col, vec3(0.80, 0.62, 0.43), 0.55);
	}
	COLOR = vec4(col, 1.0);
}
