// Brilhos da cinemática da mega (soma de luz): faixas com pontilhado Bayer, sem rampa lisa.
shader_type canvas_item;
render_mode blend_add;
#include "res://shaders/mega_dither.gdshaderinc"

uniform float levels = 5.0;
uniform float alpha_levels = 8.0;

void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	COLOR = mega_dither(c, FRAGCOORD.xy, levels, alpha_levels);
}
