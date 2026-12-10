shader_type canvas_item;

// Luzes de alerta do Esconderijo Rocket (plano 2026-12-09-kanto, fatia K6; data/site_themes.json `air.alarm`). Um quad do
// tamanho da vista, preso à câmera (atmosphere.gd), que desenha luzes presas ao MUNDO: um giroflex vermelho a cada célula de
// CELL px (sorteado por hash) varre o chão com dois fachos opostos que giram; perto do giroflex a luz é mais forte. Por cima,
// um pulso vermelho de alarme que cobre a vista quando o local está em alerta (alarm_k: emboscada ou assalto em curso) e a
// penumbra do esconderijo nas bordas da vista. Só mistura alfa (sem leitura de tela). GL Compatibility.

#include "res://shaders/scenery_common.gdshaderinc"

const float CELL = 384.0;

uniform float strength = 0.55;
uniform float alarm_k = 0.0;
uniform vec2 focus = vec2(0.0);
uniform vec2 half_view = vec2(640.0, 360.0);

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	float t = TIME;
	vec2 p = wpos;
	float light = 0.0;
	ivec2 c0 = ivec2(floor(p / CELL));
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			ivec2 c = c0 + ivec2(x, y);
			if (sc_hash(c, 1131) > 0.7) {
				continue;
			}
			vec2 o = (vec2(c) + vec2(0.25 + sc_hash(c, 1132) * 0.5, 0.25 + sc_hash(c, 1133) * 0.5)) * CELL;
			vec2 q = p - o;
			float d = length(q);
			if (d > 240.0) {
				continue;
			}
			float spin = t * (2.2 + sc_hash(c, 1134)) + sc_hash(c, 1135) * 6.28;
			float ang = atan(q.y, q.x * 0.75);
			// Dois fachos opostos de ~0,35 rad que giram, mais fracos longe.
			float beam = pow(max(0.0, cos(ang - spin)), 18.0) + pow(max(0.0, cos(ang - spin - 3.14159)), 18.0);
			float fall = 1.0 - smoothstep(30.0, 240.0, d);
			float core = 1.0 - smoothstep(6.0, 26.0, d);
			light = max(light, beam * fall * 0.85 + core * (0.6 + 0.4 * sin(spin * 2.0)));
		}
	}
	float b = sc_bayer(ivec2(floor(p / SC_PX)));
	float red = floor(light * strength * 5.0 + b) / 5.0;
	// Pulso de alarme (alerta do local): a vista toda pisca em vermelho, mais nas bordas.
	vec2 e = abs(p - focus) / half_view;
	float edge = smoothstep(0.55, 1.05, max(e.x, e.y));
	float pulse = alarm_k * (0.5 + 0.5 * sin(t * 6.5));
	float alarm = floor((pulse * (0.08 + 0.3 * edge)) * 6.0 + b) / 6.0;
	// Penumbra do esconderijo nas bordas (o fundo dos corredores some no escuro).
	float shade = floor(edge * 0.35 * 4.0 + b) / 4.0;
	vec3 col = mix(vec3(0.02, 0.02, 0.04), vec3(1.0, 0.16, 0.1), clamp((red + alarm) / max(red + alarm + shade, 0.001), 0.0, 1.0));
	COLOR = vec4(col, clamp(red * 0.55 + alarm + shade, 0.0, 0.85));
}
