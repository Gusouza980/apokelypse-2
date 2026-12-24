shader_type canvas_item;

// Arena do Bugsy, a rotunda da estufa (plano docs/plans/2026-12-24-johto.md, J4; scripts/gym_arena.gd monta o quad). O ladrilho da
// estufa em anéis, com o losango escuro nas quinas; no meio, a Insígnia Colmeia (`art`, de tools/paint_azalea.py); a cúpula de
// vidro desenha no chão a sombra dos caixilhos, em gomos. Na beira, a mureta de tijolo e ferro; por fora, a mata.

#include "res://shaders/scenery_common.gdshaderinc"

uniform vec2 center = vec2(0.0);
uniform float radius = 448.0;
uniform float rage = 0.0;
uniform vec3 f_moss[5];
uniform vec3 f_litter[4];
uniform sampler2D art : filter_nearest, repeat_disable;

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	ivec2 ap = ivec2(floor((wpos - center) / SC_PX));
	vec2 p = vec2(ap) + 0.5;
	float r = length(p);
	float a = atan(p.y, p.x) / 6.2831853 + 0.5;
	float b = sc_bayer(ap);
	float t = floor(TIME * 12.0) / 12.0;
	float edge = radius / SC_PX - 14.0; // onde o corpo para
	vec3 col;
	if (r < edge) {
		float ring = floor((edge - r) / 26.0);
		float g = mod(edge - r, 26.0);
		float many = max(6.0, floor(6.2831853 * max(20.0, edge - 13.0 - ring * 26.0) / 26.0));
		float cut = a * many + mod(ring, 2.0) * 0.5;
		float arc = 6.2831853 * r / many;
		vec2 l = vec2(fract(cut) * arc, g);
		vec2 k = min(l, vec2(arc, 26.0) - l);
		float key = sc_hash(ivec2(int(mod(floor(cut), many)), int(ring)), 2401);
		float v = 2.45 + (key - 0.5) * 1.1 + (sc_noise(p / vec2(17.0, 9.0), 2402) - 0.5) * 1.4;
		float seam = 0.0;
		if (ring < 1.0) { // friso: hexágonos de colmeia
			float u = fract(a * 108.0) - 0.5;
			float h = max(abs(u) * 6.2831853 * r / 108.0, abs(g - 13.0) * 0.9);
			v = h > 7.4 ? 1.4 : (h > 6.0 ? 3.9 : (h < 2.6 ? 0.3 : 2.4));
			if (g < 2.0 || g > 24.0) v = 0.4;
		} else if (k.x + k.y < 6.5) {
			v = k.x + k.y > 5.4 ? 0.0 : 1.0;
			seam = 1.0;
		} else if (k.x < 0.6 || k.y < 0.6) { v = 0.6; seam = 1.0; }
		else if (key > 0.78) {
			float line = l.x + (sc_noise(vec2(l.y / 3.0, key * 40.0), 2403) - 0.5) * 9.0 - 12.0;
			if (abs(line) < 0.7) { v = 0.5; seam = 1.0; }
		}
		col = f_moss[int(clamp(floor(v + (b - 0.5) * 0.6), 0.0, 4.0))];
		float n = sc_fbm(p / vec2(39.0, 27.0), 2404) + smoothstep(edge - 60.0, edge, r) * 0.12 + seam * 0.06;
		if (ring > 0.5 && n + (b - 0.5) * 0.06 > 0.725) col = f_litter[int(clamp(floor((sc_noise(p / vec2(2.6, 3.4), 2405) + n - 0.725) * 3.6), 0.0, 3.0))];
		ivec2 s = textureSize(art, 0);
		ivec2 q = ap + s / 2;
		if (q.x >= 0 && q.y >= 0 && q.x < s.x && q.y < s.y) {
			vec4 m = texelFetch(art, q, 0);
			if (m.a > 0.5) col = mix(vec3(dot(m.rgb, vec3(0.35, 0.5, 0.15))), m.rgb, 0.62) * (0.80 + (sc_noise(p / 9.0, 2407) - 0.5) * 0.24); // mosaico gasto
		}
		// Sol pela cúpula: gomos e anéis de luz, com a sombra dos caixilhos, deslocados para a direita e para baixo.
		vec2 o = p - vec2(34.0, 26.0);
		float d = length(o * vec2(1.0, 1.12));
		float w = (atan(o.y, o.x) / 6.2831853 + 0.5) * 24.0;
		float rib = abs(fract(w) - 0.5) * d * 0.26;
		float hoop = mod(d, 62.0);
		float pane = sc_hash(ivec2(int(floor(w)), int(floor(d / 62.0))), 2406);
		if (d < 214.0 && d > 30.0 && rib < d * 0.13 - 2.0 && hoop > 4.0 && pane > 0.16) col = min(col * (pane > 0.5 ? vec3(1.24, 1.36, 1.02) : vec3(1.12, 1.18, 1.0)), vec3(0.94));
		else col *= vec3(0.88, 0.96, 0.95);
		if (edge - r < 5.0 + b * 3.0 && p.y < 0.0) col *= 0.66;
	} else if (r < edge + 14.0) { // mureta: ferro e tijolo
		float d = r - edge;
		float u = mod(a * 6.2831853 * edge + floor((d - 5.0) / 4.0) * 5.0, 10.0);
		if (d < 1.0) col = vec3(0.075, 0.110, 0.115);
		else if (d < 4.0) col = d < 2.0 ? vec3(0.52, 0.66, 0.58) : vec3(0.26, 0.37, 0.35);
		else col = u < 1.0 || mod(d - 5.0, 4.0) < 1.0 ? vec3(0.20, 0.17, 0.18) : vec3(0.43, 0.29, 0.27) * (0.85 + b * 0.25);
		if (rage > 0.5 && d < 4.0 && mod(floor(a * 126.0 + t * 8.0), 4.0) < 1.0) col = vec3(1.0, 0.45, 0.38);
	} else {
		float v = sc_noise(p / vec2(7.0, 6.0), 2410) * 1.9 + sc_noise(p / vec2(21.0, 17.0), 2411) * 1.8 - 0.9 + (b - 0.5) * 0.6;
		col = v < 0.0 ? vec3(0.05, 0.09, 0.095) : f_litter[int(clamp(floor(v), 0.0, 3.0))];
		float glow = floor(clamp(1.0 - (r - edge) / 190.0, 0.0, 1.0) * 5.0 + (b - 0.5) * 0.9) / 5.0;
		col *= mix(vec3(0.26, 0.34, 0.38), vec3(0.72, 0.80, 0.70), clamp(glow, 0.0, 1.0));
	}
	COLOR = vec4(col, 1.0);
}
