shader_type canvas_item;
render_mode unshaded;

// Ar tremendo de calor: desloca a cópia da tela com ruído. Uma cópia de tela por quadro serve a
// todos os quads deste shader se ficarem no mesmo z, abaixo das chamas (plano vfx-fogo).
// shape 0 = jato (elipse esticada ao longo de UV.x); shape 1 = anel de raio `ring_r` (0..0,5 em UV).

#include "res://shaders/fire_common.gdshaderinc"

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float strength = 3.0;  // deslocamento máximo em px de tela
uniform float fade = 1.0;
uniform int shape = 0;
uniform float ring_r = 0.31;
uniform float ring_w = 0.08;

void fragment() {
	float mask;
	if (shape == 1) {
		float r = length(UV - 0.5);
		mask = 1.0 - smoothstep(0.0, ring_w, abs(r - ring_r));
	} else {
		vec2 q = vec2((UV.x - 0.55) / 0.5, (UV.y - 0.5) / 0.5);
		mask = 1.0 - smoothstep(0.4, 1.0, length(q));
	}
	mask *= fade;
	vec2 g = UV * vec2(9.0, 5.0);
	vec2 off = vec2(
		fire_noise(g + vec2(0.0, TIME * 4.0)),
		fire_noise(g + vec2(5.2, TIME * 5.0))) - 0.5;
	vec2 uv = SCREEN_UV + off * 2.0 * strength * mask * SCREEN_PIXEL_SIZE;
	// Alfa suave: fora da máscara o quad não cobre nada (sem emenda se a cópia diferir um pouco).
	COLOR = vec4(texture(screen_tex, uv).rgb, smoothstep(0.0, 0.35, mask));
}
