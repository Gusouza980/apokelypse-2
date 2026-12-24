shader_type canvas_item;

// Arena do Chuck (plano docs/plans/2026-12-24-johto.md, J8; scripts/gym_arena.gd monta o quad): o tatame redondo do dojo, com a
// insígnia no meio (`art`), cortado por dois leitos de pedra que a mecânica enche. Moldura de cedro e corda; por fora, a laje molhada,
// a rocha ao norte e o mar raso ao sul. Mesmas folhas e a mesma água do mapa (terrain_cianwood.gdshaderinc).

#include "res://shaders/scenery_common.gdshaderinc"

uniform vec2 center = vec2(0.0);
uniform float radius = 640.0;
uniform float rage = 0.0;
uniform vec3 f_moss[5];
uniform sampler2D art : filter_nearest, repeat_disable;
uniform sampler2D cian_house : source_color, filter_nearest, repeat_disable;
uniform float bed_half = 72.0;
uniform vec4 cian_bed[2]; // px de mundo: frente e fim da água a partir do norte; aviso 0..1; x do meio
uniform vec4 cian_post[4]; // px de mundo do pé

const vec3 CF_INK = vec3(0.094, 0.086, 0.125);
const vec3 CF_BLUE = vec3(0.078, 0.243, 0.337);
const vec3 CF_TEAL = vec3(0.118, 0.376, 0.463);
const vec3 CF_AQUA = vec3(0.212, 0.565, 0.604);
const vec3 CF_PALE = vec3(0.612, 0.878, 0.863);
const vec3 CF_FOAM = vec3(0.92, 0.985, 0.97);
const vec3 CF_CEDAR = vec3(0.55, 0.35, 0.23);

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

vec3 sheet(int cell, ivec2 q) {
	return texelFetch(cian_house, ivec2(cell * 64 + (q.x & 63), q.y & 63), 0).rgb;
}

vec3 bed(ivec2 ap, vec2 m, vec4 st, float half_, float b, float t) {
	float side = abs(m.y);
	float edge = half_ - 5.0 + 1.6 * sc_noise(vec2(m.x / 7.0, sign(m.y) * 5.0 + st.w), 2520);
	bool on = st.x >= 0.0 && st.z <= 0.0 && m.x <= st.x * 0.5 && m.x >= st.y * 0.5;
	if (side > edge) {
		vec3 rim = side > edge + 1.0 && side < half_ - 1.0 ? (int(floor(m.x)) % 13 == 0 ? CF_INK : (m.y < 0.0 ? vec3(0.66, 0.61, 0.53) : vec3(0.46, 0.45, 0.41))) : CF_INK;
		return on ? mix(rim, CF_PALE, 0.35) : rim;
	}
	vec3 col = sheet(8, ap);
	if (side > edge - 5.0) col *= m.y < 0.0 ? 0.62 : 0.86;
	float chev = mod(m.x, 80.0) - 40.0 + side * 0.9;
	if (side < 15.0 && chev > 0.0 && chev < 5.0) col = chev < 1.2 || chev > 4.0 ? CF_INK : vec3(0.62, 0.57, 0.47);
	if (st.z > 0.0) {
		float v = mod(m.x - t * 150.0, 32.0) - 16.0 + side * 0.42;
		if (m.x < st.z * 1500.0) {
			if (v > -1.5 && v < 8.5 && side < edge - 3.0) col = v > 0.0 && v < 7.0 ? (st.z > 0.6 ? CF_FOAM : CF_PALE) : CF_INK;
			else if (b < 0.25 + st.z * 0.35) col = mix(col, CF_TEAL, 0.55);
		}
	}
	if (on) {
		float behind = st.x * 0.5 - m.x;
		float left = m.x - st.y * 0.5;
		float flow = m.x - t * 230.0;
		float n = sc_noise(vec2(flow / 15.0 + side * 0.10, m.y / 5.0), 2521);
		col = n > 0.60 + (b - 0.5) * 0.14 ? CF_AQUA : (n > 0.34 + (b - 0.5) * 0.14 ? CF_TEAL : CF_BLUE);
		float v = mod(flow + side * 0.75, 44.0);
		if (v < 4.0 && sc_noise(vec2(flow / 9.0, m.y / 4.0), 2522) > 0.34) col = v < 2.5 ? CF_FOAM : CF_PALE;
		if (side > edge - 3.0 - 2.0 * n) col = CF_FOAM;
		if (behind < 30.0 && n + b * 0.3 > behind / 34.0) col = behind < 12.0 ? CF_FOAM : CF_PALE;
		if (st.y > 0.0 && left < 26.0 && b > left / 26.0) col = CF_AQUA;
	}
	return col;
}

void fragment() {
	ivec2 ap = ivec2(floor((wpos - center) / SC_PX));
	vec2 p = vec2(ap) + 0.5;
	float r = length(p);
	float a = atan(p.y, p.x);
	float b = sc_bayer(ap);
	float t = TIME;
	float edge = radius / SC_PX - 14.0; // onde o corpo para
	float half_ = bed_half / SC_PX;
	vec3 col;
	int lane = -1;
	for (int i = 0; i < 2; i++) {
		if (abs(p.x - (cian_bed[i].w - center.x) / SC_PX) < half_) lane = i;
	}
	if (r < edge) {
		if (r < 208.0) {
			col = sheet(1, ap);
			float wet = sc_noise(p / vec2(19.0, 9.0) + vec2(0.0, t * 0.03), 2523);
			if (wet > 0.66 + (b - 0.5) * 0.10) {
				col = mix(col, vec3(0.45, 0.66, 0.68), 0.34);
				if (((ap.x - ap.y) & 15) < 2 && wet > 0.72) col = mix(col, CF_FOAM, 0.5);
			}
			if (abs(r - 204.0) < 4.0) col = abs(r - 204.0) > 3.0 ? CF_INK : vec3(0.60, 0.19, 0.23) * (0.85 + 0.3 * b);
			if (abs(r - 84.0) < 1.5 && sc_noise(p / 4.0, 2524) > 0.3) col = vec3(0.55, 0.16, 0.21);
			ivec2 size = textureSize(art, 0);
			ivec2 q = ap + size / 2;
			if (q.x >= 0 && q.y >= 0 && q.x < size.x && q.y < size.y) {
				vec4 s = texelFetch(art, q, 0);
				if (s.a > 0.5 && sc_hash(ap / 2, 2525) < 0.94) col = mix(col, s.rgb, 0.72);
			}
		} else {
			col = sheet(2, ap) * (r < 213.0 ? 0.62 : 1.0); // a volta em cedro, um degrau abaixo
		}
		if (r > edge - 6.0) col *= 0.7;
		// Rebordo dos leitos no piso.
		for (int i = 0; i < 2; i++) {
			float d = abs(p.x - (cian_bed[i].w - center.x) / SC_PX) - half_;
			if (d >= 0.0 && d < 4.0) col = d < 1.0 ? CF_INK : (d < 3.0 ? vec3(0.80, 0.56, 0.37) : CF_INK);
		}
		// Postes: sombra de contato.
		for (int i = 0; i < 4; i++) {
			vec2 q = p - (cian_post[i].xy - center) / SC_PX;
			float d = length(max(abs(q) - 16.0, 0.0));
			if (d > 0.0 && d < 5.0 && q.y > -12.0) col *= b < 0.7 - d * 0.1 ? 0.48 : 0.72;
		}
	} else if (r < edge + 16.0 && lane < 0) {
		// Moldura: tora de cedro amarrada de corda, com tacha de bronze.
		float d = r - edge;
		float u = fract((a / 6.2831853 + 0.5) * floor(6.2831853 * edge / 46.0)) * 46.0;
		col = CF_CEDAR * (d < 5.0 ? 1.45 : (d < 11.0 ? 1.05 : 0.66)) * (0.9 + 0.2 * sc_noise(vec2(a * 160.0, d), 2526));
		if (d < 1.0 || d > 15.0) col = CF_INK;
		else if (u < 10.0) col = mod(floor(u) + floor(d * 0.7), 4.0) < 1.0 ? vec3(0.42, 0.36, 0.33) : vec3(0.93, 0.87, 0.74) * (d < 11.0 ? 1.0 : 0.75);
		else if (length(vec2(u - 28.0, d - 8.0)) < 3.5) col = length(vec2(u - 28.0, d - 8.0)) > 2.5 ? CF_INK : (rage > 0.5 ? CF_PALE : vec3(0.93, 0.77, 0.38));
	} else {
		// Fora: laje, rocha ao norte e o mar ao sul, com a beira de espuma.
		float ring = r - edge - 16.0;
		float shore = p.y - (edge * 0.62 + 40.0 + 16.0 * sc_noise(vec2(p.x / 34.0, 1.0), 2527) - abs(p.x) * 0.22);
		if (shore > 0.0) {
			float n = sc_noise(p / vec2(26.0, 13.0) + vec2(t * 0.05, 0.0), 2528);
			col = n > 0.62 + (b - 0.5) * 0.2 ? CF_TEAL : (n > 0.36 + (b - 0.5) * 0.2 ? CF_BLUE : vec3(0.047, 0.133, 0.212));
			if (shore < 3.0 + 2.0 * sin(t * 1.1 + p.x * 0.06)) col = CF_PALE;
			if (abs(shore) < 1.0) col = CF_INK;
		} else if (shore > -46.0 + 14.0 * sc_noise(p / 9.0, 2529)) {
			col = sheet(4, ap) * (shore > -10.0 ? 0.72 : 1.0);
		} else {
			col = sheet(p.y < -edge * 0.72 + 30.0 * sc_noise(p / 20.0, 2530) ? 3 : 0, ap);
		}
		if (ring < 6.0) col *= 0.62;
		col *= mix(1.0, 0.66, clamp((ring - 60.0) / 220.0, 0.0, 1.0));
	}
	if (lane >= 0 && r < edge + 150.0) {
		vec4 st = cian_bed[lane];
		vec2 m = vec2((wpos.y - center.y + radius) / SC_PX, p.x - (st.w - center.x) / SC_PX);
		col = bed(ap, vec2(floor(m.x) + 0.5, m.y), st, half_, b, t);
		// Boca do norte: a comporta de madeira.
		float gate = m.x - (radius / SC_PX - sqrt(max(0.0, edge * edge - pow((st.w - center.x) / SC_PX, 2.0))));
		if (gate > -44.0 && gate < -6.0) {
			bool open = st.x >= 0.0 && st.z <= 0.0 && st.y <= 0.0;
			int gx = int((m.y / half_ * 0.5 + 0.5) * 79.0);
			int gy = int((gate + 44.0) / 38.0 * 63.0);
			if (!(open && gx > 9 && gx < 70 && gy > 21)) col = texelFetch(cian_house, ivec2(256 + (open ? 80 : 0) + gx, 64 + gy), 0).rgb;
		} else if (gate >= -6.0 && gate < 0.0) {
			col *= 0.6;
		}
	}
	COLOR = vec4(col, 1.0);
}
