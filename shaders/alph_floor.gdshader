shader_type canvas_item;

// Arena do Enxame, a câmara mais funda das Ruínas de Alph (plano docs/plans/2026-12-24-johto.md, J3; scripts/gym_arena.gd monta o
// quad). Lajes em cunha em anéis; no centro, o medalhão do olho com as 26 letras (`art`, de tools/paint_alph.py); na beira, o
// friso e a mureta; por fora, a câmara na penumbra, com a areia que tomou o resto. Reage à palavra como o piso das câmaras.

#include "res://shaders/scenery_common.gdshaderinc"

uniform vec2 center = vec2(0.0);
uniform float radius = 448.0;
uniform float rage = 0.0;
uniform vec3 f_moss[5];
uniform vec3 f_litter[4];
uniform sampler2D art : filter_nearest, repeat_disable;

#include "res://shaders/alph_stone.gdshaderinc"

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
	float seam = 0.0;
	if (r < edge + 14.0) {
		if (r < edge) {
			float wide = r > edge - 26.0 ? 26.0 : 34.0;
			float ring = r > edge - 26.0 ? 99.0 : floor((edge - 26.0 - r) / 34.0);
			float g = r > edge - 26.0 ? edge - r : mod(edge - 26.0 - r, 34.0);
			float many = max(6.0, floor(6.2831853 * r / 58.0));
			if (ring < 99.0) many = max(6.0, floor(6.2831853 * (edge - 43.0 - ring * 34.0) / 52.0));
			float cut = a * many + ring * 0.37;
			vec2 size = vec2(6.2831853 * r / many, wide);
			vec2 l = vec2(fract(cut) * size.x, g);
			col = al_slab(ap, l, size, sc_hash(ivec2(int(mod(floor(cut), many)), int(ring)), 2301), b);
			vec2 e = size - l;
			seam = e.x < 1.0 || e.y < 1.0 ? 1.0 : 0.0;
			if (ring > 98.0) { // friso
				float u = a * 144.0;
				ivec2 c = ivec2(int(fract(u) * 6.2831853 * r / 144.0) - 3, int(edge - r) - 7);
				if (g < 4.0 || g > 22.0) col = f_moss[g < 1.0 || g > 25.0 ? 0 : 3];
				else if (al_glyph(int(mod(floor(u), 8.0)), c)) {
					col = rage > 0.5 && sin(t * 5.0 + floor(u)) > 0.0 ? vec3(1.0, 0.56, 0.38) : AL_INK * 1.2;
				}
			}
			ivec2 s = textureSize(art, 0);
			ivec2 q = ap + s / 2;
			if (q.x >= 0 && q.y >= 0 && q.x < s.x && q.y < s.y) {
				vec4 m = texelFetch(art, q, 0);
				if (m.a > 0.5) {
					col = m.rgb * 0.90;
					seam = dot(m.rgb, vec3(0.33)) < 0.24 ? 1.0 : 0.0;
				}
			}
			// Areia que entrou pela beira e pelas juntas.
			float n = sc_fbm(p / vec2(47.0, 31.0), 2302) + smoothstep(edge - 90.0, edge, r) * 0.15 + seam * 0.03;
			if (n > 0.70) col = n < 0.715 ? f_litter[3] : al_sand(ap, b, 0.0);
			else if (n > 0.67 && b > 0.62) col = f_litter[1];
			col = al_react(ap, col, seam, b, t);
		} else { // mureta
			float d = r - edge;
			float l = mod(a * 6.2831853 * r, 30.0);
			float v = d < 1.0 ? 0.0 : (d < 6.0 ? 3.6 : (d < 7.0 ? 4.4 : 1.6));
			if (l < 1.0 && d > 1.0) v = 0.2;
			col = f_moss[int(clamp(floor(v + (b - 0.5) * 0.8 + 0.5), 0.0, 4.0))];
			if (rage > 0.5 && d < 3.0 && d >= 1.0 && mod(floor(a * 126.0 + t * 8.0), 4.0) < 1.0) col = vec3(1.0, 0.56, 0.38);
		}
		float glow = floor(clamp(1.15 - r / (edge * 1.3), 0.0, 1.0) * 5.0 + (b - 0.5) * 0.9) / 5.0;
		col *= mix(vec3(0.76, 0.72, 0.86), vec3(1.04, 1.02, 1.08), clamp(glow, 0.0, 1.0));
	} else {
		col = al_sand(ap, b, 0.0);
		float row = floor(p.y / 40.0);
		float u = p.x + sc_hash(ivec2(int(row), 3), 2303) * 64.0;
		if (sc_fbm(p / vec2(47.0, 31.0), 2304) < 0.52) col = al_slab(ap, vec2(mod(u, 64.0), p.y - row * 40.0), vec2(64.0, 40.0), sc_hash(ivec2(int(floor(u / 64.0)), int(row)), 2305), b);
		float glow = floor(clamp(1.0 - (r - edge) / 210.0, 0.0, 1.0) * 5.0 + (b - 0.5) * 0.9) / 5.0;
		// Seis tochas em volta: poças de luz azul.
		float torch = abs(fract(a * 12.0) - 0.5) * 2.0;
		float pool = clamp(1.2 - length(vec2((1.0 - torch) * r * 0.262, (r - edge - 34.0) * 0.9)) / 62.0, 0.0, 1.0);
		col *= mix(vec3(0.16, 0.15, 0.30), vec3(0.60, 0.58, 0.76), clamp(glow, 0.0, 1.0)) + vec3(0.10, 0.34, 0.62) * floor(pool * 4.0 + (b - 0.5) * 0.9) / 4.0;
	}
	COLOR = vec4(col, 1.0);
}
