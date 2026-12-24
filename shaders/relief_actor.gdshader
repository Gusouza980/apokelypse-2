shader_type canvas_item;
#include "res://shaders/relief_depth.gdshaderinc"
uniform sampler2D field : filter_nearest, repeat_disable;
uniform vec2 pivot;
uniform bool above = false;
uniform float behind = 0.0;
// Usina: as máquinas são largas e cheias de detalhe; o contorno claro do corpo mantém o jogador achável atrás delas.
uniform bool rim = false;
// Zona Safari: o canal G do campo marca o capinzal. Ele só vela o corpo do jogador, sem contorno nem tom de vulto.
uniform bool meadow = false;
varying vec2 world;
varying float feet_y;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	feet_y = (MODEL_MATRIX * vec4(pivot, 0.0, 1.0)).y;
}

void fragment() {
	bool covered = !above && COLOR.a > 0.0 && relief_cover(field, world, feet_y) > 0.5;
	if (covered && meadow && texelFetch(field, ivec2(mod(floor(world * 0.5), vec2(textureSize(field, 0)))), 0).g > 0.5) {
		COLOR.a *= behind > 0.0 ? 0.22 : 0.0;
	} else if (covered) {
		float around = 1.0;
		if (rim) {
			around = min(min(texture(TEXTURE, UV + vec2(TEXTURE_PIXEL_SIZE.x, 0.0)).a, texture(TEXTURE, UV - vec2(TEXTURE_PIXEL_SIZE.x, 0.0)).a),
					min(texture(TEXTURE, UV + vec2(0.0, TEXTURE_PIXEL_SIZE.y)).a, texture(TEXTURE, UV - vec2(0.0, TEXTURE_PIXEL_SIZE.y)).a));
		}
		// Uma silhueta discreta mantém a posição do jogador legível no bullet hell.
		COLOR.rgb = mix(COLOR.rgb, vec3(0.62, 0.82, 1.0), 0.35);
		COLOR.a *= rim ? 0.62 : behind;
		if (around < 0.5) COLOR = vec4(0.72, 0.95, 1.0, 0.95);
	}
}
