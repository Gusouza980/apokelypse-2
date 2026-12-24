shader_type canvas_item;

// Tauros da manada: some atrás de copa, torre e cerca (mesma profundidade dos outros corpos) e o capim cobre os cascos. O pé
// sai da própria linha do quadro na folha: `frame_h` e `anchor_y` em px de arte.
#include "res://shaders/relief_depth.gdshaderinc"

uniform sampler2D field : filter_nearest, repeat_disable;
uniform float frame_h = 64.0;
uniform float anchor_y = 48.0;

varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	float row = mod(UV.y / TEXTURE_PIXEL_SIZE.y, frame_h);
	if (relief_cover(field, world, world.y + (anchor_y - row) * 2.0) > 0.5) COLOR.a = 0.0;
}
