shader_type canvas_item;

// Arena da Clair, a nascente da toca (plano docs/plans/2026-12-24-johto.md, J12; scripts/gym_arena.gd monta o quad). Ilha de mosaico com a
// Insígnia Ascensão (`art`), duas bacias em meia-lua (as contas de arena_blackthorn.gd: POOL_IN, POOL_OUT, LANE), o passeio de lajes
// em escama e, em volta, as costelas do dragão ancião na rocha da toca. Pisos de assets/maps/blackthorn_house.png.

#include "res://shaders/scenery_common.gdshaderinc"
#include "res://shaders/blackthorn_liquid.gdshaderinc"

uniform vec2 center = vec2(0.0);
uniform float radius = 640.0;
uniform float rage = 0.0;
uniform vec3 f_moss[5];
uniform sampler2D art : source_color, filter_nearest, repeat_disable;
uniform sampler2D bt_house : source_color, filter_nearest, repeat_disable;
uniform vec4 bt_state[2];

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

vec3 cell(ivec2 q, int col) {
	return texelFetch(bt_house, ivec2(col * 64 + (q.x & 63), 48 + (q.y & 63)), 0).rgb;
}

float pool_depth(vec2 p) {
	float r = length(p);
	return min(min(200.0 - r, r - 95.0), abs(p.x) - 42.0);
}

void fragment() {
	ivec2 ap = ivec2(floor((wpos - center) / SC_PX));
	vec2 p = vec2(ap) + 0.5;
	vec2 q = abs(p);
	float r = length(p);
	float a = atan(p.y, p.x) / 6.2831853 + 0.5;
	float b = sc_bayer(ap);
	float t = TIME;
	float edge = radius / SC_PX - 14.0; // onde o corpo para
	vec3 col;
	if (r < edge) {
		float dep = pool_depth(p);
		vec4 st = bt_state[p.x > 0.0 ? 0 : 1];
		if (dep > 0.0) {
			float up = pool_depth(p - vec2(0.0, 7.0));
			if (up <= 0.0) col = cell(ap, 6) * (up > -2.0 ? 0.42 : 0.62);
			else col = bt_pool(ap, min(dep, up), st, t, b);
		} else {
			col = r < 95.0 ? cell(ap, 1) : cell(ap, 0);
			if (r < 95.0) {
				ivec2 s = textureSize(art, 0);
				ivec2 m = ap + s / 2;
				if (m.x >= 0 && m.y >= 0 && m.x < s.x && m.y < s.y) {
					vec4 c = texelFetch(art, m, 0);
					if (c.a > 0.5) col = c.rgb * (0.92 + 0.10 * b);
				}
			}
			if (dep > -9.0) {
				float d = -dep;
				float along = q.x < 46.0 ? p.y : a * 6.2831853 * r;
				col = cell(ap, 6) * (d < 1.5 ? 1.12 : 0.94);
				if (d > 8.0) col = BT_INK;
				else if (d > 7.0) col *= 0.7;
				else if (mod(floor(along), 18.0) < 1.0) col *= 0.5;
			} else if (dep > -26.0) {
				float k = floor((26.0 + dep) / 17.0 * (st.z > 0.0 ? 0.0 : 1.0) * 3.0 + b * 0.99) / 3.0;
				col *= mix(vec3(1.0), st.x < 0.5 ? vec3(1.24, 0.90, 0.80) : vec3(0.80, 1.08, 1.14), clamp(k, 0.0, 1.0));
			}
			// Sombra dos blocos das estátuas.
			vec2 g = abs(q - vec2(168.0)) - 16.0;
			if (max(g.x, g.y) < 5.0 && max(g.x, g.y) > 0.0 && b < 0.7) col *= 0.6;
			if (r > edge - 26.0) { // borda: friso de escamas de jade
				float d = edge - r;
				float u = fract(a * 120.0) - 0.5;
				float w = 6.2831853 * r / 120.0;
				float arc = 9.0 * sqrt(max(0.0, 1.0 - u * u * 4.0));
				col = d < arc + 6.0 ? mix(vec3(0.11, 0.37, 0.35), vec3(0.23, 0.56, 0.49), step(3.0, arc + 6.0 - d)) : cell(ap, 6) * 0.8;
				if (abs(d - arc - 6.0) < 0.9 || d > 25.0) col = BT_INK;
				if (abs(u) * w > w * 0.5 - 0.8 && d < 7.0) col = BT_INK;
				if (rage > 0.5 && d < arc + 3.0 && mod(floor(a * 120.0) + floor(t * 7.0), 6.0) < 1.0) col = vec3(0.78, 0.93, 0.80);
			}
			if (sc_noise(p / vec2(25.0, 17.0), 2981) > 0.72 + b * 0.10) col *= 0.86;
		}
		float l = 0.9 * clamp(1.0 - r / 330.0, 0.0, 1.0) + 0.3 * smoothstep(edge - 100.0, edge, r);
		l = floor(clamp(l * 5.0 + (b - 0.5) * 0.9, 0.0, 5.0)) / 5.0;
		col *= mix(vec3(0.94, 0.92, 1.02), vec3(1.14, 1.14, 1.08), l);
	} else {
		float d = r - edge;
		// Rocha da toca que sobe em degraus, e as costelas fincadas em volta, curvas para dentro.
		float h = sc_noise(p / vec2(19.0, 14.0), 2982) * 0.65 + sc_noise(p / 6.0, 2983) * 0.35;
		float up = sc_noise((p - vec2(0.0, 2.0)) / vec2(19.0, 14.0), 2982) * 0.65 + sc_noise((p - vec2(0.0, 2.0)) / 6.0, 2983) * 0.35;
		float s0 = floor(h * 5.0 + (b - 0.5) * 0.5), s1 = floor(up * 5.0 + (b - 0.5) * 0.5);
		col = mix(vec3(0.082, 0.063, 0.129), vec3(0.216, 0.180, 0.290), clamp(s0 / 4.0, 0.0, 1.0)) * (s0 > s1 ? 1.35 : 1.0);
		if (d < 14.0) { // degrau de pedra
			col = d < 1.0 || d > 13.0 ? BT_INK : cell(ap, 6) * (d < 4.0 ? 0.95 : 0.55);
			if (d > 1.0 && fract(a * 96.0) * 6.2831853 * r / 96.0 < 1.0) col *= 0.5;
		} else {
			col *= clamp(1.25 - d / 90.0, 0.35, 1.0);
			float n = 28.0;
			float u = (fract(a * n + 0.5) - 0.5) * 6.2831853 * r / n;
			float k = (d - 14.0) / 62.0;
			float bend = 9.0 * k * k;
			float half_w = mix(7.0, 1.5, k) + (k < 0.14 ? 3.0 : 0.0);
			float e = abs(u - bend);
			if (k < 1.0 && e < half_w) {
				col = e > half_w - 1.2 ? BT_INK : (u - bend < -half_w * 0.2 ? vec3(0.94, 0.89, 0.77) : vec3(0.63, 0.54, 0.49));
				if (mod(floor(d), 11.0) < 1.0) col *= 0.72;
			} else if (k < 1.0 && u - bend > 0.0 && e < half_w + 5.0) col *= 0.5;
		}
	}
	COLOR = vec4(col, 1.0);
}
