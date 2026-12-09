// Pokémon da cinemática da mega: vira silhueta de luz em degraus pontilhados (pixel a pixel, sem fade liso).
shader_type canvas_item;
render_mode blend_mix;
#include "res://shaders/mega_dither.gdshaderinc"

uniform float white = 0.0;
uniform vec4 ink : source_color = vec4(1.0, 0.96, 1.0, 1.0);

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float b = mega_bayer4(FRAGCOORD.xy);
	float w = step(b + 0.03125, white);
	COLOR = vec4(mix(c.rgb, ink.rgb, w), c.a * COLOR.a);
}
