// Camada de efeitos da cinemática da mega (mistura normal): cor e alfa em faixas com pontilhado Bayer.
shader_type canvas_item;
render_mode blend_mix;
#include "res://shaders/mega_dither.gdshaderinc"

uniform float levels = 6.0;
uniform float alpha_levels = 4.0;

void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	COLOR = mega_dither(c, FRAGCOORD.xy, levels, alpha_levels);
}
