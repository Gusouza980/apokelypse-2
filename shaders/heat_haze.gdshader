shader_type canvas_item;
render_mode unshaded;

// Ar tremendo de calor: desloca a cópia da tela com ruído. Uma cópia de tela por quadro serve a
// todos os quads deste shader se ficarem no mesmo z, abaixo das chamas (plano vfx-fogo).
// shape 0 = jato (elipse esticada ao longo de UV.x); shape 1 = anel de raio `ring_r` (0..0,5 em UV).
// Pixel art (plano 2026-12-10-fogo-pixel-art): o deslocamento é em pixels de arte inteiros (blocos de 2 px de mundo
// andam juntos, sem esticar o desenho de baixo), muda em poses, e a borda da máscara é em Bayer, não em alfa liso.

#include "res://shaders/fire_pixel.gdshaderinc"

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float strength = 3.0;  // deslocamento máximo em px (agora arredondado para pixels de arte)
uniform float fade = 1.0;
uniform int shape = 0;
uniform float ring_r = 0.31;
uniform float ring_w = 0.08;

void vertex() {
	fp_world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	// SCREEN_UV por px de mundo (o quad não gira na tela em x: eixo x do mundo ≈ eixo x da tela)
	vec2 su_per_px = vec2(length(dFdx(SCREEN_UV)), length(dFdy(SCREEN_UV)))
			/ max(vec2(length(dFdx(fp_world)), length(dFdy(fp_world))), vec2(0.0001));
	vec2 uv = fp_snap(UV);
	vec2 cell = fp_cell();
	float mask;
	if (shape == 1) {
		float r = length(uv - 0.5);
		mask = 1.0 - smoothstep(0.0, ring_w, abs(r - ring_r));
	} else {
		vec2 q = vec2((uv.x - 0.55) / 0.5, (uv.y - 0.5) / 0.5);
		mask = 1.0 - smoothstep(0.4, 1.0, length(q));
	}
	mask *= fade;
	if (mask <= fp_bayer(cell)) {
		discard;
	}
	float now = fp_time(TIME);
	vec2 g = uv * vec2(9.0, 5.0);
	vec2 off = vec2(
		fire_noise(g + vec2(0.0, now * 4.0)),
		fire_noise(g + vec2(5.2, now * 5.0))) - 0.5;
	// deslocamento em pixels de arte inteiros (−1, 0 ou +1 pixel de arte, ou mais com strength alto)
	vec2 shift = floor(off * 2.0 * strength / FP_PX + 0.5) * FP_PX;
	COLOR = vec4(texture(screen_tex, SCREEN_UV + shift * su_per_px).rgb, 1.0);
}
