shader_type canvas_item;

// Arena do Falkner, no último terraço do Ginásio de Violet (plano docs/plans/2026-12-24-johto.md, J2; scripts/gym_arena.gd monta o
// quad). Madeira clara em roda, com o brasão da Insígnia Zéfiro (`art`, de tools/paint_violet_arena.gd); quatro vãos por onde
// passam as duas correntes; parapeito e telhado de telha violeta em volta; por fora, o céu da manhã. O céu, a madeira, o beiral e
// o vento são os do mapa (violet_sky.gdshaderinc).

#include "res://shaders/scenery_common.gdshaderinc"

uniform vec2 center = vec2(0.0);
uniform float radius = 640.0;
uniform float rage = 0.0;
uniform vec3 f_moss[5];
uniform sampler2D art : filter_nearest, repeat_disable;
uniform vec3 aerie_void = vec3(104.0, 200.0, 40.0); // px de arte: começo, fim e meia largura de cada vão

#include "res://shaders/violet_sky.gdshaderinc"

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

// Distância de `p` à beira do vão mais perto (negativa dentro).
float vf_void(vec2 p) {
	vec2 a = abs(p);
	vec2 mid = vec2((aerie_void.x + aerie_void.y) * 0.5, 0.0);
	vec2 ext = vec2((aerie_void.y - aerie_void.x) * 0.5, aerie_void.z);
	vec2 h = abs(a - mid) - ext;
	vec2 v = abs(a - mid.yx) - ext.yx;
	return min(max(h.x, h.y), max(v.x, v.y));
}

vec3 vf_ring(ivec2 ap, vec2 p, float r, float wide) {
	float ring = floor(r / wide);
	float many = floor(6.0 + ring * 2.0);
	float turn = (atan(p.y, p.x) / 6.2831853 + 0.5) * many + ring * 0.37;
	float id = mod(floor(turn), many);
	float arc = 6.2831853 * r / many;
	vec2 l = vec2(fract(turn) * arc, r - ring * wide);
	return va_plank(ap, l, vec2(arc, wide), sc_hash(ivec2(int(id), int(ring)), 2203), vec2(l.x, l.y + ring * 31.0));
}

void fragment() {
	ivec2 ap = ivec2(floor((wpos - center) / SC_PX));
	vec2 p = vec2(ap) + 0.5;
	float r = length(p);
	float a = atan(p.y, p.x);
	float b = sc_bayer(ap);
	float t = floor(TIME * 12.0) / 12.0;
	float edge = radius / SC_PX - 14.0; // onde o corpo para
	float roof = edge + 40.0;
	float hole = vf_void(p);
	vec3 col;
	bool sky = false;
	if (r < edge && hole >= 0.0) {
		col = vf_ring(ap, p, r, 14.0);
		// Cercadura de lajota vidrada.
		float d = edge - r;
		if (d < 26.0) {
			float seg = (a / 6.2831853 + 0.5) * 120.0;
			float l = fract(seg) * 6.2831853 * r / 120.0;
			bool dark = mod(floor(seg) + floor(d / 13.0), 2.0) < 1.0;
			float key = sc_hash(ivec2(int(floor(seg)), int(d / 13.0)), 2204);
			col = dark ? mix(VA_GLAZE[3], f_moss[3], 0.40 + key * 0.14) : f_moss[key > 0.5 ? 4 : 3];
			if (l < 1.0 || mod(d, 13.0) < 1.0) col = f_moss[0];
			if (d < 3.0) col *= 0.80;
		} else if (d < 28.0) col = f_moss[0];
		ivec2 size = textureSize(art, 0);
		ivec2 q = ap + size / 2;
		if (q.x >= 0 && q.y >= 0 && q.x < size.x && q.y < size.y) {
			vec4 s = texelFetch(art, q, 0);
			if (s.a > 0.5 && sc_noise(p / vec2(8.0, 2.5), 2205) < 0.80) col = s.rgb * (0.56 + 0.62 * dot(col, vec3(0.4)));
		}
		// Boca da corrente: as tábuas caiadas de azul do mapa.
		vec2 m = abs(p);
		bool flat_ = m.y < aerie_void.z && m.x > aerie_void.x - 34.0;
		bool up = m.x < aerie_void.z && m.y > aerie_void.x - 34.0;
		if ((flat_ || up) && d > 28.0) {
			vec2 l = flat_ ? p : p.yx;
			if (sc_noise(p / vec2(7.0, 4.0), 2158) < 0.72) col = mix(col, vec3(0.600, 0.800, 0.880), 0.46);
			float wave = l.y + sin(l.x / 11.0) * 4.0;
			if (abs(mod(wave, 24.0) - 12.0) < 1.3 && mod(l.x + floor(wave / 24.0) * 19.0, 52.0) < 34.0) col = mix(col, vec3(0.98, 0.99, 1.0), 0.85);
		}
		// Beira do vão: o mesmo caibro vidrado dos terraços.
		if (hole < 5.0) {
			float u = max(m.x, m.y) == m.x ? p.y : p.x;
			col = hole < 1.0 ? VA_INK : (hole >= 4.0 ? f_moss[0] : VA_GLAZE[mod(u, 8.0) < 1.0 ? 0 : (hole < 2.0 ? 4 : 2)]);
		} else if (hole < 8.0) col *= 0.86;
		// Penugem no chão.
		ivec2 cell = ap >> 4;
		float key = sc_hash(cell, 2160);
		if (key < 0.13 && hole > 12.0 && d > 30.0) {
			vec2 l = vec2(ap - (cell << 4)) - 4.0 - 7.0 * vec2(sc_hash(cell, 2161), sc_hash(cell, 2162));
			float bow = l.y + l.x * l.x * 0.12;
			if (abs(l.x) < 3.6 && abs(bow) < 1.0) col = key < 0.05 ? VA_GLAZE[3] : vec3(1.0, 0.99, 0.96);
			else if (abs(l.x - 1.0) < 3.6 && abs(bow - 1.6) < 1.0) col *= 0.80;
		}
		// Sol baixo do noroeste, em degraus.
		float lit = floor(clamp(0.55 - (p.x + p.y) / (edge * 2.6), 0.0, 1.0) * 5.0 + (b - 0.5) * 0.9) / 5.0;
		col *= mix(vec3(0.94, 0.91, 0.98), vec3(1.20, 1.15, 1.05), clamp(lit, 0.0, 1.0));
	} else if (r >= edge && r < edge + 9.0) {
		// Parapeito: travessa branca com luz em cima e balaústres violeta.
		float d = r - edge;
		float l = mod(a * r, 13.0);
		col = d < 1.0 ? VA_INK : (d < 2.0 ? vec3(1.0) : (d < 4.0 ? vec3(0.87, 0.90, 0.95) : (d < 5.0 ? VA_INK : (l < 4.0 ? VA_GLAZE[2] : VA_INK * 1.3))));
		if (rage > 0.5 && d >= 1.0 && d < 4.0 && mod(floor(a * 20.0 + t * 8.0), 4.0) < 1.0) col = vec3(0.90, 0.26, 0.40);
	} else if (r >= edge && r < roof) {
		// Telhado: fiadas de telha que descem para fora, com o caibro a cada tanto e a luz do noroeste.
		float d = r - edge - 9.0;
		float row = floor(d / 6.0);
		float many = 200.0;
		float seg = (a / 6.2831853 + 0.5) * many + mod(row, 2.0) * 0.5;
		float l = fract(seg);
		float key = sc_hash(ivec2(int(mod(floor(seg), many)), int(row)), 2206);
		float shine = dot(p / r, vec2(-0.6, -0.8));
		int tone = 2 + (shine > 0.35 ? 1 : (shine < -0.45 ? -1 : 0)) + (key > 0.88 ? 1 : 0);
		col = VA_GLAZE[clamp(tone, 0, 4)];
		float m = mod(d, 6.0);
		if (l < 0.13) col = VA_GLAZE[0];
		else if (m >= 5.0) col = l > 0.35 && l < 0.80 ? VA_GLAZE[min(tone + 1, 4)] : VA_INK;
		if (d < 3.0) col *= 0.70;
		if (r > roof - 2.0) col = r > roof - 1.0 ? VA_INK : VA_GLAZE[4];
	} else {
		sky = true;
		col = va_far(p, t);
		// Beiral de frente: sob a beira norte dos vãos e sob a borda sul do telhado.
		float d = -1.0;
		if (hole < 0.0) d = p.y - (abs(p.x) < aerie_void.z ? (p.y > 0.0 ? aerie_void.x : -aerie_void.y) : -aerie_void.z);
		else if (p.y > 0.0 && abs(p.x) < roof) d = p.y - sqrt(roof * roof - p.x * p.x);
		if (d >= 0.0 && d < 46.0) {
			vec3 e = va_eave(ap, d, b);
			if (e.x >= 0.0) col = e;
		}
	}
	// As correntes, só onde se anda.
	if (r < edge) {
		if (abs(p.y) < aerie_void.z) col = va_wind(col, p.x, p.y, aerie_void.z, aerie_wind.x, aerie_wind.z, aerie_run.x, b, t, sky);
		if (abs(p.x) < aerie_void.z) col = va_wind(col, p.y, p.x, aerie_void.z, aerie_wind.y, aerie_wind.w, aerie_run.y, b, t, sky);
	}
	COLOR = vec4(col, 1.0);
}
