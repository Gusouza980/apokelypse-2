shader_type canvas_item;

// Neblina da mata (plano 2026-12-09-kanto, K2; data/site_themes.json `air`). Um quad do tamanho da vista, preso à câmera
// (atmosphere.gd), que desenha bancos de névoa presos ao MUNDO: dois ruídos de valor que andam devagar em direções
// diferentes, abertos em volta do jogador (clear_r) para não esconder a luta. A opacidade sai em 4 degraus pontilhados
// (Bayer na grade de pixel de arte), como o resto do cenário. Só mistura alfa: não lê a tela (sem BackBufferCopy).
// GL Compatibility: sem compute, só float/int.

#include "res://shaders/scenery_common.gdshaderinc"

uniform vec4 fog_color : source_color = vec4(0.66, 0.78, 0.64, 1.0);
uniform float fog_alpha = 0.3;
uniform vec2 player = vec2(0.0);
uniform float clear_r = 230.0;

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	float t = TIME;
	vec2 p = wpos;
	float n = sc_noise(p / 430.0 + vec2(t * 0.020, t * 0.006), 7001) * 0.6
		+ sc_noise(p / 160.0 + vec2(-t * 0.034, t * 0.011), 7002) * 0.4;
	float a = smoothstep(0.32, 0.86, n);
	float d = distance(p, player);
	a *= mix(0.25, 1.0, smoothstep(clear_r * 0.45, clear_r * 1.5, d));
	float b = sc_bayer(ivec2(floor(p / SC_PX)));
	float q = floor(a * 4.0 + b) * 0.25;
	COLOR = vec4(fog_color.rgb, q * fog_alpha);
}
