shader_type canvas_item;

// Névoa de cemitério da Torre Pokémon (plano 2026-12-09-kanto, fatia K6; data/site_themes.json `air.mist`). Um quad do
// tamanho da vista, preso à câmera (atmosphere.gd), que desenha uma névoa rasteira presa ao MUNDO: faixas deitadas que
// escorrem de lado (camadas de ruído esticadas na horizontal, em velocidades diferentes), mais grossas longe do jogador
// (abre clear_r em volta dele) e com fiapos mais claros que se enrolam. Por cima, a névoa ganha um brilho violeta que pulsa
// devagar, como se algo respirasse dentro dela. Alfa em 5 degraus pontilhados. Só mistura alfa (sem leitura de tela).
// GL Compatibility.

#include "res://shaders/scenery_common.gdshaderinc"

uniform vec4 mist_color : source_color = vec4(0.56, 0.45, 0.78, 1.0);
uniform float mist_alpha = 0.5;
uniform vec2 player = vec2(0.0);
uniform float clear_r = 200.0;

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	float t = TIME;
	vec2 p = wpos;
	// Faixas deitadas: o ruído esticado 4× na horizontal, duas camadas que andam em sentidos opostos.
	float low = sc_noise(vec2(p.x / 520.0 + t * 0.035, p.y / 130.0), 1231);
	float mid = sc_noise(vec2(p.x / 260.0 - t * 0.05, p.y / 70.0 + t * 0.01), 1232);
	float a = smoothstep(0.35, 0.85, low * 0.62 + mid * 0.38);
	// Fiapos que se enrolam (riscos claros na borda das faixas).
	float curl = sc_noise(vec2(p.x / 90.0 + sin(p.y / 60.0 + t * 0.4) * 0.8, p.y / 40.0), 1233);
	float wisp = smoothstep(0.62, 0.7, curl) * (1.0 - smoothstep(0.7, 0.8, curl));
	float d = distance(p, player);
	float open = smoothstep(clear_r * 0.4, clear_r * 1.4, d);
	a = a * mix(0.2, 1.0, open);
	float breath = 0.5 + 0.5 * sin(t * 0.7 + sc_noise(p / 400.0, 1234) * 6.0);
	float b = sc_bayer(ivec2(floor(p / SC_PX)));
	float q = floor(clamp(a + wisp * 0.18 * open * a, 0.0, 1.0) * 5.0 + b) / 5.0;
	vec3 col = mix(mist_color.rgb * 0.7, mist_color.rgb * 1.25 + vec3(0.06, 0.02, 0.1), breath * 0.6 + wisp * 0.4);
	COLOR = vec4(col, q * mist_alpha);
}
