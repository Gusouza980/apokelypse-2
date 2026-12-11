shader_type canvas_item;
render_mode blend_premul_alpha;

// Chama procedural num quad (UV 0..1, base embaixo): o fogo da pira (erupção), o que transborda a taça
// e o da tocha (plano 2026-12-04-moltres-ultima-volta-da-chama, revisão pixel art). A forma é a de
// antes; o desenho é pixel art (fire_pixel.gdshaderinc): grade de arte do mundo (o quad pode crescer e
// esticar à vontade, os pixels não), 5 tons duros, borda em Bayer, 12 poses por segundo. GL Compatibility.

#include "res://shaders/fire_pixel.gdshaderinc"

uniform float power = 1.0;   // 0 apagada … 1 inteira
uniform float seed = 0.0;
uniform float lean = 0.0;    // a ponta vai para o lado (+x) ou para a frente
uniform float speed = 2.6;
uniform float turb = 0.0;    // 0 chama lisa (tocha) … 1 erupção: bordas rasgadas, lobos, línguas soltas no alto

void vertex() {
	fp_world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 uv = fp_snap(UV);
	vec2 cell = fp_cell();
	if (power <= 0.001 || uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
		discard;
	}
	float y = 1.0 - uv.y;
	float tt = fp_time(TIME) * speed;
	float n = fire_fbm(vec2(uv.x * 3.2 + seed * 7.0, uv.y * 2.4 + tt + seed * 3.0));
	float n2 = fire_fbm(vec2(uv.x * 6.5 - seed, uv.y * 4.2 + tt * 1.6));
	float top = clamp(power, 0.0, 1.0);
	// a coluna inteira se torce (turbulência grande) e as bordas rasgam em lobos
	float warp = (fire_fbm(vec2(y * 2.6 + seed * 5.0, tt * 0.55)) - 0.5) * turb * 0.7 * y;
	float x = uv.x - 0.5 - lean * y * y + (n - 0.5) * (0.26 + 0.2 * turb) * y + warp;
	float w = 0.36 * pow(max(1.0 - y / max(top, 0.01), 0.0), 0.55) * smoothstep(0.0, 0.12, y + 0.06);
	w *= 1.0 + turb * (1.1 * n2 - 0.4) * (0.35 + y);
	float d = abs(x) / max(w, 0.0001);
	float body = 1.0 - smoothstep(0.55, 1.0, d + (n2 - 0.5) * 0.3 * (1.0 + turb));
	body *= step(0.0001, w);
	// no alto, a coluna se solta em línguas e buracos (não termina lisa)
	float tongues = smoothstep(0.3, 0.62, n2 + (1.0 - y / max(top, 0.01)) * 0.95);
	body *= mix(1.0, tongues, turb);
	float temp = body * (1.1 - y / max(top, 0.01) * 0.7) * (0.75 + 0.5 * n) * (0.65 + 0.35 * power);
	float a = clamp(body * 1.7, 0.0, 1.0) * smoothstep(0.0, 0.25, power);
	COLOR = fp_fire(temp, a, cell, false);
}
