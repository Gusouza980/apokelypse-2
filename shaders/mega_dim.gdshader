// Escuro da cinemática da mega: índigo profundo com vinheta e um foco mais claro em volta do Pokémon,
// em faixas pontilhadas (Bayer 4x4 por pixel da SubViewport).
shader_type canvas_item;
render_mode blend_mix;
#include "res://shaders/mega_dither.gdshaderinc"

uniform float dim = 0.0;          // 0 = mundo normal, 1 = escuro cheio
uniform vec2 focus = vec2(320.0, 180.0); // centro do foco em pixels da SubViewport
uniform vec2 view = vec2(640.0, 360.0);  // tamanho da SubViewport
uniform float spot = 0.0;         // força do foco claro (0 a 1)
uniform vec4 deep : source_color = vec4(0.035, 0.02, 0.11, 1.0);
uniform vec4 glow : source_color = vec4(0.22, 0.07, 0.30, 1.0);

void fragment() {
	vec2 px = floor(UV * view);
	vec2 d = (px - focus) / view.y;
	float r = length(d);
	float edge = length((px - view * 0.5) / view);
	float vign = smoothstep(0.25, 0.75, edge);
	float b = mega_bayer4(FRAGCOORD.xy);
	// foco em 4 faixas de paleta, com pontilhado só na divisa entre faixas
	float lit = spot * (1.0 - smoothstep(0.04, 0.46, r));
	lit = floor(lit * 4.0 + b) / 4.0;
	vec3 col = mix(deep.rgb, glow.rgb, lit);
	float a = dim * mix(0.75, 1.0, floor(vign * 2.0 + b) / 2.0) * (1.0 - lit * 0.25);
	// cor quase contínua (64 degraus: sem pontilhado no índigo); alfa em oitavos
	COLOR = mega_dither(vec4(col, a), FRAGCOORD.xy, 64.0, 8.0);
}
