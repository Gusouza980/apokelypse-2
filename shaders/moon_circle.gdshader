shader_type canvas_item;

// Círculo de luar da Dança da Lua (plano 2026-12-09-kanto, fatia K6; moon_circle.gd). Um quad no chão, embaixo dos
// Clefairy: a poça de luar prateada (mais forte no meio, pontilhada), o anel de runas que gira devagar, o arco do tempo
// que falta (progress: some no sentido horário conforme a dança anda) e estrelinhas que piscam dentro. Tudo em elipse (o chão
// em 3/4), na grade de pixel de arte. `fade` apaga no fim; `flare` (0..1) é o clarão da bênção. GL Compatibility.

#include "res://shaders/scenery_common.gdshaderinc"

uniform float ring_r = 46.0;   // raio da roda (px de mundo)
uniform float progress = 1.0;  // fração do tempo que falta
uniform float fade = 1.0;
uniform float flare = 0.0;
uniform vec4 moon : source_color = vec4(0.86, 0.85, 1.0, 1.0);
uniform vec4 rune : source_color = vec4(1.0, 0.74, 0.93, 1.0);

varying vec2 wpos;
varying vec2 lpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	lpos = VERTEX;
}

void fragment() {
	float t = TIME;
	vec2 g = floor(lpos / SC_PX) * SC_PX + SC_PX * 0.5; // na grade de pixel de arte
	vec2 e = vec2(g.x, g.y / 0.62); // elipse do chão -> círculo
	float r = length(e) / (ring_r + 22.0);
	float ang = atan(e.y, e.x);
	float b = sc_bayer(ivec2(floor(wpos / SC_PX)));
	vec4 c = vec4(0.0);
	// Poça de luar: forte no meio, cai até a borda.
	float pool = (1.0 - smoothstep(0.0, 1.0, r)) * (0.55 + 0.45 * flare);
	float pq = floor(pool * 4.0 + b) / 4.0;
	if (pq > 0.0) {
		c = vec4(moon.rgb, pq * 0.32);
	}
	// Anel de runas: faixa fina em r≈0,86 com traços que giram; o arco do tempo acende o anel até `progress`.
	float band = abs(r - 0.86);
	float turn = fract((ang + 3.14159) / 6.28318 - t * 0.03);
	float tick = step(0.55, fract(turn * 24.0));
	if (band < 0.035) {
		float lit = step(fract((ang + 1.5708) / 6.28318 + 1.0), progress);
		vec3 col = mix(moon.rgb * 0.6, rune.rgb, lit);
		c = vec4(col, (0.55 + 0.4 * lit) * (0.6 + 0.4 * tick));
	} else if (band < 0.06 && tick > 0.5) {
		c = vec4(rune.rgb * 0.8, 0.45);
	}
	// Estrelinhas que piscam dentro do círculo.
	ivec2 cell = ivec2(floor(lpos / 6.0));
	float h = sc_hash(cell, 1041);
	if (r < 0.8 && h < 0.08 && sin(t * 3.0 + h * 200.0) > 0.7) {
		vec2 sp = vec2(cell) * 6.0 + 3.0;
		if (length(lpos - sp) < 1.5) {
			c = vec4(1.0, 0.95, 1.0, 0.95);
		}
	}
	c.a *= fade;
	COLOR = c;
}
