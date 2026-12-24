shader_type canvas_item;

// Arena do Red, o cume do Monte Prateado (plano docs/plans/2026-12-24-johto.md, J15; scripts/gym_arena.gd monta o quad): neve batida de
// vento acima das nuvens, sem nenhuma peça. Ao norte, a ponta de pedra onde o Red espera; em volta, a beira, a rocha que cai e os
// picos mais baixos furando o mar de nuvens. A neve se solta e descobre a rocha como na subida (silver_snow.gdshaderinc).

#include "res://shaders/scenery_common.gdshaderinc"
#include "res://shaders/silver_snow.gdshaderinc"

uniform vec2 center = vec2(0.0);
uniform float radius = 640.0;
uniform float rage = 0.0;
uniform vec3 f_moss[5];

varying vec2 wpos;

const vec4 PEAKS[7] = vec4[7](vec4(-470.0, -250.0, 90.0, 1.0), vec4(-560.0, 60.0, 120.0, 2.0), vec4(500.0, -190.0, 110.0, 3.0), vec4(590.0, 130.0, 80.0, 4.0),
	vec4(-196.0, -352.0, 74.0, 5.0), vec4(214.0, -372.0, 92.0, 6.0), vec4(-420.0, 420.0, 100.0, 7.0));

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	ivec2 ap = ivec2(floor(wpos / SC_PX));
	vec2 p = vec2(ap) + 0.5 - floor(center / SC_PX);
	float r = length(p);
	float b = sc_bayer(ap);
	float edge = radius / SC_PX - 14.0; // onde o corpo para
	float lip = edge + 5.0 + 6.0 * sc_noise(vec2(atan(p.y, p.x) * 14.0, 3.0), 3301);
	vec3 col;
	vec2 s = p - vec2(0.0, -(edge + 24.0)); // a ponta do Red
	float spur = length(s / vec2(58.0, 26.0)) + (sc_noise(p / 9.0, 3302) - 0.5) * 0.14;
	if (r < lip) {
		col = sv_surface(ap, 3, b);
		// Sulcos do vento em volta do meio e a luz do sol nascendo ao nordeste.
		float l = dot(p, normalize(vec2(0.55, -0.83))) / edge * 0.5 + 0.5;
		l = floor(l * 4.0 + (b - 0.5) * 0.9) / 4.0;
		col *= mix(vec3(0.80, 0.76, 0.90), vec3(1.0, 0.99, 0.95), clamp(l, 0.0, 1.0));
		if (r > edge - 3.0) col = r > lip - 2.0 ? SV_INK : sv_cell(ap, 3, 48) * (r < edge ? 0.80 : 1.02);
		else if (r > edge - 14.0 && b < (r - edge + 14.0) / 16.0) col *= 0.82;
		if (rage > 0.5 && r > edge - 12.0 && r < edge - 3.0 && mod(floor(atan(p.y, p.x) * 60.0) + floor(TIME * 9.0), 7.0) < 1.0) col = vec3(1.0, 0.88, 0.36);
	} else {
		col = sv_sky(vec2(ap), TIME, 1.0, b);
		col = mix(col, vec3(1.0, 0.90, 0.66), floor(clamp((-p.y - 200.0 - abs(p.x) * 0.25) / 190.0, 0.0, 1.0) * 5.0 + b) / 5.0 * 0.8);
		for (int k = 0; k < 7; k++) { // picos
			vec2 q = p - PEAKS[k].xy;
			float up = -q.y;
			if (up < -34.0 || up > PEAKS[k].z) continue;
			float wob = (sc_noise(vec2(p.y / 7.0, PEAKS[k].w * 9.0), 3303) - 0.5) * 16.0;
			float w = (PEAKS[k].z - up) * 0.74;
			float x = q.x + wob * (1.0 - up / PEAKS[k].z);
			if (abs(x) > w) continue;
			float cover = clamp((up + 34.0) / 30.0, 0.0, 1.0);
			if (b > cover) continue;
			bool snow = up > PEAKS[k].z * 0.42 + 11.0 * sc_noise(vec2(p.x / 5.0, PEAKS[k].w), 3304);
			bool sun = x > -2.0 + 5.0 * sc_noise(vec2(p.y / 5.0, 1.0), 3305);
			col = abs(x) > w - 1.5 ? vec3(0.34, 0.25, 0.42) : snow ? (sun ? vec3(1.0, 0.87, 0.68) : vec3(0.68, 0.52, 0.66)) : (sun ? vec3(0.66, 0.44, 0.44) : vec3(0.42, 0.30, 0.44));
		}
		float d = r - lip;
		if (p.y > -40.0 && d < 46.0) { // a rocha que cai, ao sul
			float deep = d / 46.0;
			vec3 rock = texelFetch(sv_house, ivec2(3 * 128 + (ap.x & 127), 12 + int(clamp(d * 0.7, 0.0, 35.0))), 0).rgb * (1.0 - 0.45 * deep);
			float show = clamp((p.y + 40.0) / 120.0, 0.0, 1.0) * (1.15 - deep);
			if (b < show) col = rock;
		}
		if (d < 2.0) col = SV_INK;
	}
	if (spur < 1.0 && r > edge + 1.0) { // degrau da ponta: neve em cima, pedra na frente
		col = sv_cell(ap, 3, 48);
		if (spur > 0.94) col = SV_INK;
		else if (length((s + vec2(0.0, 9.0)) / vec2(58.0, 26.0)) > 0.86 && s.y > 4.0) col = texelFetch(sv_house, ivec2(3 * 128 + (ap.x & 127), 24 + int(s.y)), 0).rgb;
	}
	COLOR = vec4(col, 1.0);
}
