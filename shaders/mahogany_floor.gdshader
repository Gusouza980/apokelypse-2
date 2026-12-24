shader_type canvas_item;

// Arena do Pryce (plano docs/plans/2026-12-24-johto.md, J11; scripts/gym_arena.gd monta o quad): o pátio da casa de inverno. Ardósia
// com a insígnia no meio (`art`), em volta o deque de mogno e a varanda; quatro braseiros com o gelo fino e a poça em volta deles.
// Por fora, o jardim na neve e os telhados. Mesmas folhas do mapa (tools/paint_mahogany.py).

#include "res://shaders/scenery_common.gdshaderinc"

uniform vec2 center = vec2(0.0);
uniform float radius = 640.0;
uniform float rage = 0.0;
uniform vec3 f_moss[5];
uniform sampler2D art : filter_nearest, repeat_disable;
uniform sampler2D maho_house : source_color, filter_nearest, repeat_disable;
uniform vec4 maho_pit[4]; // px de mundo do meio; aceso 0/1; gelo 0..1

const vec3 MF_INK = vec3(0.106, 0.063, 0.102);
const vec3 MF_SNOW = vec3(0.894, 0.933, 0.965);
const vec3 MF_SHADE = vec3(0.557, 0.643, 0.769);
const float MF_POOL = 50.0; // MahoganyLayout.WARM_R em px de arte

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

vec3 sheet(int cell, ivec2 q) {
	return texelFetch(maho_house, ivec2(cell * 64 + (q.x & 63), q.y & 63), 0).rgb;
}

// Gelo fino em volta do braseiro: água por baixo e rachaduras quando aceso; grosso e fosco quando apagado.
vec3 pool(vec3 col, vec2 m, ivec2 ap, vec2 st, float b, float t) {
	float r = length(m);
	float a = atan(m.y, m.x);
	float edge = MF_POOL - 2.0 + 3.0 * sc_noise(vec2(a * 4.0, 1.0), 2811);
	if (r > edge + 5.0) return col;
	if (r > edge) return r < edge + 1.0 ? MF_INK : (sc_noise(vec2(ap) / 3.2, 2812) > 0.42 ? MF_SNOW : MF_SHADE);
	vec3 frost = sheet(7, ap);
	float ray = abs(fract(a * 1.1141 + 0.10 * sin(r * 0.45)) - 0.5) * r;
	if (st.y > 0.0) {
		if (ray < 0.8 && r > 9.0) return MF_INK;
		if (ray < 1.8 && r > 9.0) return vec3(1.0);
		return mix(frost, MF_SNOW, 0.35 + 0.35 * step(b, 0.6));
	}
	if (st.x <= 0.0) return mix(mix(frost, MF_SHADE, 0.35), col, b < 0.5 ? 0.15 : 0.35);
	// aceso: a água escura aparece, com o reflexo do fogo e as rachaduras claras de quem vai ceder
	float glow = 1.0 - r / edge;
	vec3 wet = mix(vec3(0.12, 0.22, 0.38), frost, 0.28);
	wet = mix(wet, vec3(0.98, 0.52, 0.18), clamp(floor(glow * 5.0 + b - 0.5) / 5.0, 0.0, 1.0) * 0.8);
	if (sc_noise(vec2(m.x / 9.0, m.y / 3.0 - t * 0.7), 2813) > 0.76) wet = mix(wet, vec3(1.0, 0.84, 0.50), 0.55);
	float ring = abs(r - edge * 0.66 - 2.0 * sin(a * 5.0));
	if ((ray < 0.7 && r > 14.0) || (ring < 0.7 && fract(a * 1.7) < 0.6)) wet = MF_SNOW;
	if (abs(r - edge + 4.0) < 1.0 && fract(a * 3.1831 + t * 0.12) < 0.6) wet = vec3(1.0, 0.72, 0.30);
	return wet;
}

void fragment() {
	ivec2 ap = ivec2(floor((wpos - center) / SC_PX));
	vec2 p = vec2(ap) + 0.5;
	float r = length(p);
	float a = atan(p.y, p.x);
	float b = sc_bayer(ap);
	float t = TIME;
	float edge = radius / SC_PX - 14.0; // onde o corpo para
	vec3 col;
	if (r < edge) {
		if (r < 226.0) {
			col = sheet(1, ap);
			float d = sc_noise(p / vec2(27.0, 15.0), 2814) + 0.16 * sc_noise(p / 4.0, 2815) + smoothstep(170.0, 226.0, r) * 0.10;
			if (d > 0.90 + b * 0.05) col = d > 0.99 ? MF_SNOW * (0.93 + 0.07 * b) : MF_SHADE * (1.0 + 0.2 * b);
			else if (d > 0.88) col *= 0.74;
			if (abs(r - 72.0) < 1.0) col *= 0.55; // junta do canteiro: baixa, para não parecer aviso
			ivec2 size = textureSize(art, 0);
			ivec2 q = ap + size / 2;
			if (q.x >= 0 && q.y >= 0 && q.x < size.x && q.y < size.y) {
				vec4 s = texelFetch(art, q, 0);
				if (s.a > 0.5 && sc_hash(ap / 2, 2816) < 0.95) col = mix(col, s.rgb, 0.70);
			}
			if (r > 222.0) col = r > 225.0 ? MF_INK : f_moss[4];
		} else { // deque de mogno, tábuas em volta do pátio
			float board = floor((r - 226.0) / 11.0);
			float u = fract((a / 6.2831853 + 0.5) * 14.0 + board * 0.37);
			col = f_moss[2] * (0.92 + 0.30 * sc_noise(vec2(a * 90.0, r * 0.6), 2817) - 0.12 * mod(board, 2.0));
			float in_ = fract((r - 226.0) / 11.0) * 11.0;
			if (in_ < 1.0 || u < 0.006) col = MF_INK;
			else if (in_ < 2.0) col = f_moss[3];
			if (sc_noise(p / vec2(12.0, 8.0), 2818) > 0.80) col = mix(col, MF_SHADE, 0.7);
			if (rage > 0.5 && in_ > 9.0) col = mix(col, vec3(0.64, 0.88, 0.92), 0.6); // geada nas juntas
		}
		if (r > edge - 6.0) col *= 0.7;
		for (int i = 0; i < 4; i++) {
			vec2 m = p - (maho_pit[i].xy - center) / SC_PX;
			if (dot(m, m) > 3600.0) continue;
			col = pool(col, m, ap, maho_pit[i].zw, b, t);
			vec2 q = m - vec2(0.0, 13.0); // sombra de contato do braseiro
			float d = length(q * vec2(1.0, 1.9));
			if (d < 22.0) col *= b < 0.8 - d * 0.02 ? 0.42 : 0.72;
		}
	} else if (r < edge + 18.0) {
		// Varanda: viga de mogno com beiral de neve e tacha de ouro.
		float d = r - edge;
		float u = fract((a / 6.2831853 + 0.5) * floor(6.2831853 * edge / 52.0)) * 52.0;
		col = f_moss[3] * (d < 6.0 ? 1.25 : (d < 12.0 ? 0.95 : 0.62)) * (0.92 + 0.16 * sc_noise(vec2(a * 160.0, d), 2819));
		if (d < 1.0 || d > 17.0) col = MF_INK;
		else if (u < 2.0) col = MF_INK;
		else if (d > 9.0 + 3.0 * sc_noise(vec2(a * 60.0, 2.0), 2820)) col = d > 14.0 ? MF_SHADE : MF_SNOW;
		else if (length(vec2(u - 26.0, d - 5.0)) < 3.5) col = length(vec2(u - 26.0, d - 5.0)) > 2.5 ? MF_INK : vec3(0.94, 0.78, 0.38);
	} else {
		// Fora: jardim nevado com caminhos de pedra.
		float ring = r - edge - 18.0;
		float n = sc_noise(p / vec2(38.0, 20.0), 2821) + 0.2 * sc_noise(p / 7.0, 2822);
		col = n > 0.44 ? (n + b * 0.12 > 0.80 ? MF_SNOW : mix(MF_SHADE, MF_SNOW, 0.45)) : sheet(5, ap);
		if (n > 0.42 && n < 0.45) col = MF_SHADE * 0.8;
		if (ring < 7.0) col *= 0.60;
		col *= mix(0.86, 0.50, clamp((ring - 30.0) / 220.0, 0.0, 1.0));
	}
	COLOR = vec4(col, 1.0);
}
