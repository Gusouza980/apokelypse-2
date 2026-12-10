shader_type canvas_item;

// Escuridão da caverna do Monte Lua (plano 2026-12-09-kanto, fatia K6; data/site_themes.json `air.dark`). Um quad do
// tamanho da vista, preso à câmera (atmosphere.gd), por cima do mundo e embaixo dos tiros inimigos e da HUD. Pinta o escuro
// (dark_color) com alfa dark_alpha × (1 − luz), onde a luz é a maior entre as fontes da lista: o jogador (tom quente, raio
// light_r), as peças do mato que brilham (cristais e cogumelos, tom frio; pedra da lua, luar) e os nós do grupo site_light
// (o círculo da Dança da Lua). A borda de cada luz puxa o escuro para a cor dela (o halo colorido na pedra). Alfa em degraus
// pontilhados (Bayer na grade de pixel de arte), como o resto do cenário. Só mistura alfa: não lê a tela (sem
// BackBufferCopy). GL Compatibility: laço com limite fixo, uniform array.

#include "res://shaders/scenery_common.gdshaderinc"

const int MAX_LIGHTS = 32;

uniform vec4 dark_color : source_color = vec4(0.02, 0.03, 0.06, 1.0);
uniform float dark_alpha = 0.86;
// xy = centro (mundo), z = raio (px de mundo), w = tom (0 frio, 1 quente, 2 luar).
uniform vec4 lights[MAX_LIGHTS];
uniform int light_n = 0;

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	float t = TIME;
	vec2 p = wpos;
	float lit = 0.0;
	vec3 rim = vec3(0.0);
	float rim_w = 0.0;
	for (int i = 0; i < MAX_LIGHTS; i++) {
		if (i >= light_n) {
			break;
		}
		vec4 L = lights[i];
		// A luz respira um pouco (chama do jogador mais, cristal menos).
		float breath = L.w > 0.5 && L.w < 1.5 ? 0.04 * sin(t * 6.3) + 0.02 * sin(t * 15.1) : 0.03 * sin(t * 1.3 + float(i) * 2.1);
		float d = distance(p, L.xy) / (L.z * (1.0 + breath));
		float k = 1.0 - smoothstep(0.25, 1.0, d);
		lit = max(lit, k);
		float edge = k * (1.0 - k) * 4.0;
		vec3 tone = L.w < 0.5 ? vec3(0.25, 0.62, 1.0) : (L.w < 1.5 ? vec3(1.0, 0.62, 0.3) : vec3(0.78, 0.74, 1.0));
		rim += tone * edge;
		rim_w += edge;
	}
	// Ar da caverna: o escuro não é chapado, tem bolsões um pouco menos fundos que andam devagar.
	float amb = sc_noise(p / 300.0 + vec2(t * 0.01, 0.0), 1031) * 0.12;
	float a = clamp(dark_alpha * (1.0 - lit) - amb * (1.0 - lit), 0.0, 1.0);
	float b = sc_bayer(ivec2(floor(p / SC_PX)));
	float q = clamp(floor(a * 6.0 + b) / 6.0, 0.0, 1.0);
	vec3 col = dark_color.rgb;
	if (rim_w > 0.001) {
		col = mix(col, rim / rim_w * 0.55, clamp(rim_w * 0.45, 0.0, 0.6));
	}
	COLOR = vec4(col, q);
}
