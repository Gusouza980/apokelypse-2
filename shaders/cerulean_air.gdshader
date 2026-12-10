shader_type canvas_item;

// Ar da Caverna Cerúlea (plano 2026-12-09-kanto, fatia K7; data/site_themes.json `air.psy`). Um quad do tamanho da vista,
// preso à câmera (atmosphere.gd), só mistura alfa (sem leitura de tela). GL Compatibility. Camadas:
// - a penumbra azul-funda da caverna nas bordas da vista (sempre);
// - o reflexo dos rios: faixas de luz ciano (glint) presas ao MUNDO que ondulam devagar no ar, como a luz da água no teto;
// - a aura psíquica do Mewtwo (psy_color), que cresce com aura_k (0 no começo da run, 1 no fim): véus violeta que sobem
//   presos ao mundo, a borda da vista que acende e pulsa como um coração, e anéis que saem do jogador a cada PULSE s (só a
//   partir da metade da run). Alfa em degraus pontilhados (5), como as outras camadas de ar.

#include "res://shaders/scenery_common.gdshaderinc"

const float PULSE = 4.2;

uniform vec4 psy_color : source_color = vec4(0.71, 0.55, 1.0, 1.0);
uniform vec4 glint : source_color = vec4(0.5, 0.95, 1.0, 1.0);
uniform float strength = 0.6;
uniform float aura_k = 0.0;
uniform vec2 focus = vec2(0.0);
uniform vec2 half_view = vec2(640.0, 360.0);
uniform vec2 player = vec2(0.0);

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	float t = TIME;
	vec2 p = wpos;
	float b = sc_bayer(ivec2(floor(p / SC_PX)));
	// Borda da vista: 0 no meio, 1 no canto (elipse da proporção da tela).
	vec2 e = (p - focus) / half_view;
	float edge = clamp(length(e * vec2(0.92, 1.0)) - 0.55, 0.0, 1.0) / 0.6;
	// Penumbra azul-funda.
	float shade_a = smoothstep(0.0, 1.0, edge) * 0.55;
	vec3 col = vec3(0.01, 0.03, 0.07);
	float a = shade_a;
	// Reflexo dos rios: faixas de luz que ondulam, presas ao mundo.
	float rip = sin(p.x * 0.012 + sin(p.y * 0.008 + t * 0.35) * 2.2 + t * 0.25) * sin(p.y * 0.016 - t * 0.3 + sc_noise(p / 300.0, 1341) * 3.0);
	float band = smoothstep(0.78, 0.95, rip) * sc_noise(p / 520.0 + vec2(t * 0.02, 0.0), 1342);
	if (band > 0.08) {
		float k = band * 0.3;
		col = mix(col, glint.rgb, k / max(a + k, 0.001));
		a = max(a, k);
	}
	// Aura psíquica: véus que sobem (ruído esticado na vertical que anda para cima).
	float veil = sc_noise(vec2(p.x / 160.0, p.y / 420.0 + t * 0.09), 1343) * 0.65 + sc_noise(vec2(p.x / 70.0 - t * 0.05, p.y / 160.0 + t * 0.16), 1344) * 0.35;
	float va = smoothstep(0.55, 0.85, veil) * aura_k * 0.55;
	// A borda acende e pulsa (batimento duplo), mais forte perto do fim.
	float beat = pow(0.5 + 0.5 * sin(t * 2.4), 6.0) + 0.6 * pow(0.5 + 0.5 * sin(t * 2.4 - 0.7), 10.0);
	float rim = smoothstep(0.1, 1.0, edge) * aura_k * (0.25 + 0.3 * aura_k + 0.4 * beat * aura_k);
	// Anéis que saem do jogador (da metade da run em diante).
	float ring = 0.0;
	if (aura_k > 0.5) {
		float u = fract(t / PULSE);
		float r = u * 900.0;
		float d = distance(p, player);
		ring = (1.0 - smoothstep(0.0, 14.0, abs(d - r))) * (1.0 - u) * (aura_k - 0.5) * 1.2;
	}
	float pa = clamp(va + rim + ring, 0.0, 1.0);
	if (pa > 0.0) {
		vec3 pc = mix(psy_color.rgb * 0.75, psy_color.rgb * 1.2 + vec3(0.08, 0.04, 0.1), beat * 0.5 + ring);
		col = mix(col, pc, pa / max(a + pa, 0.001));
		a = max(a, pa);
	}
	float q = floor(clamp(a, 0.0, 1.0) * 5.0 + b) / 5.0;
	COLOR = vec4(col, q * strength);
}
