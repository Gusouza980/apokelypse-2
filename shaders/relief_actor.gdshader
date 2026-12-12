shader_type canvas_item;
#include "res://shaders/relief_depth.gdshaderinc"
uniform sampler2D field : filter_nearest, repeat_disable;
uniform vec2 pivot;
uniform bool above = false;
uniform float behind = 0.0;
varying vec2 world;
varying float feet_y;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	feet_y = (MODEL_MATRIX * vec4(pivot, 0.0, 1.0)).y;
}

void fragment() {
	if (!above && COLOR.a > 0.0 && relief_cover(field, world, feet_y) > 0.5) {
		// Uma silhueta discreta mantém a posição do jogador legível no bullet hell.
		COLOR.rgb = mix(COLOR.rgb, vec3(0.62, 0.82, 1.0), 0.35);
		COLOR.a *= behind;
	}
}
