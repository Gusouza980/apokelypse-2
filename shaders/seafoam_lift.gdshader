shader_type canvas_item;

// Subida da galeria das Ilhas Espuma (SeafoamLift): bacia de colunas, água que ferve e o facho de luz do teto. Tudo na grade de
// px de arte, em passos, com o pontilhado do cenário.

#include "res://shaders/scenery_common.gdshaderinc"

uniform float ring = 30.0; // raio da regra, em px de arte
uniform float progress = 0.0;

const vec3 ROCK[5] = vec3[5](vec3(0.090, 0.082, 0.118), vec3(0.169, 0.157, 0.200), vec3(0.267, 0.247, 0.290), vec3(0.430, 0.400, 0.430), vec3(0.620, 0.580, 0.565));
const vec3 SEA[4] = vec3[4](vec3(0.027, 0.082, 0.129), vec3(0.063, 0.200, 0.255), vec3(0.122, 0.318, 0.365), vec3(0.322, 0.557, 0.573));
const vec3 FOAM = vec3(0.890, 0.965, 0.945);
const vec3 LIT = vec3(1.0, 0.945, 0.690);
const float STONES = 16.0;

varying vec2 local;
varying vec2 wpos;

void vertex() {
	local = VERTEX;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	ivec2 ap = ivec2(floor(local / SC_PX));
	vec2 p = vec2(ap) + 0.5;
	float b = sc_bayer(ivec2(floor(wpos / SC_PX)));
	float r = length(p);
	float turn = fract(atan(p.x, -p.y) / 6.2831853 + 1.0); // 0 no alto, relógio
	vec4 col = vec4(0.0);
	if (r < ring + 1.0) {
		// Bacia: degrau molhado, espiral de espuma que gira para dentro e a boca escura no meio.
		float st = floor(TIME * 9.0) / 9.0;
		float swirl = fract(turn * 3.0 + log(max(r, 1.0)) * 1.15 - st * (0.5 + progress));
		float boil = progress * (ring - 3.0);
		float n = sc_noise(p / 3.2 + vec2(0.0, st * 5.0), 1802);
		vec3 w = SEA[r < 9.0 ? 0 : (swirl < 0.45 ? 1 : 2)];
		if (swirl < 0.11 + b * 0.07 && r > 6.0) w = r > ring * 0.6 ? SEA[3] : FOAM;
		if (r < 5.0) w = SEA[0] * 0.6;
		if (r < boil + (n - 0.5) * 7.0) w = n > 0.56 ? FOAM : (n > 0.40 ? vec3(0.62, 0.82, 0.83) : SEA[3]);
		if (r > ring - 4.0) w = p.y < 0.0 ? ROCK[0] : SEA[r > ring - 2.5 ? 3 : 1];
		col = vec4(w, 1.0);
	} else if (r < ring + 8.0 && b < 1.0 - (r - ring) / 8.0) {
		col = vec4(0.03, 0.05, 0.10, 0.5); // chão molhado e sombra em volta
	}
	// Borda: 16 cabeças de coluna, cada uma com a sua altura e a cara da frente embaixo. A mais ao sul cobre a vizinha.
	int mid_s = int(floor(turn * STONES));
	float front = -1.0e6;
	for (int o = -2; o <= 2; o++) {
		float s = float((mid_s + o + int(STONES)) % int(STONES));
		float key = sc_hash(ivec2(int(s), 9), 1801);
		float a = (s + 0.5) / STONES * 6.2831853;
		vec2 c = vec2(sin(a), -cos(a)) * ring;
		if (c.y < front) continue;
		float size = 5.6 + key * 1.6;
		float high = 5.0 + floor(key * 5.0);
		vec2 f = p - c;
		vec2 q = f + vec2(0.0, high);
		vec2 m = abs(q) * vec2(1.0, 1.25);
		float hex = max(m.x, m.x * 0.5 + m.y * 0.8660254);
		bool lit = progress > 0.0 && (s + 0.5) / STONES <= progress;
		if (hex < size) {
			// Cabeça com sal na beira do alto; no meio, a cova por onde a luz passa.
			vec3 top = ROCK[key > 0.5 ? 4 : 3];
			if (hex > size - 0.9) top = ROCK[0];
			else if (hex > size - 2.0) top = q.y < 0.5 ? FOAM * 0.92 : ROCK[2];
			else if (hex < size - 3.0) top = lit ? (hex < 1.2 ? vec3(1.0) : LIT) : ROCK[1];
			else if (lit) top = LIT * 0.72;
			col = vec4(top, 1.0);
			front = c.y;
		} else if (abs(f.x) < size - 0.5 && f.y > -high && f.y < size * 0.62 - max(0.0, abs(f.x) - size * 0.5)) {
			col = vec4(abs(f.x) > size - 1.5 ? ROCK[0] : (f.x < -size * 0.3 ? ROCK[3] : (f.x < size * 0.4 ? ROCK[2] : ROCK[1])), 1.0);
			if (lit && f.y < 4.0 - high) col.rgb = mix(col.rgb, LIT, 0.45);
			front = c.y;
		}
	}
	// Facho: fenda estreita no alto, largo na bacia; três degraus pontilhados e poeira de gelo que desce.
	float up = -p.y;
	if (up > -ring * 0.5) {
		float k = clamp((up + ring * 0.5) / 118.0, 0.0, 1.0);
		float mid = p.x - k * 16.0;
		float wide = mix(ring * 0.86, 11.0, k);
		float e = abs(mid) / wide;
		float strength = (e < 0.45 ? 0.42 : (e < 0.75 ? 0.30 : (e < 1.0 ? 0.16 : 0.0))) * (1.0 - k * 0.35) * (1.0 + progress * 0.5);
		if (strength > b * 0.36) {
			col.rgb = col.a > 0.5 ? min(col.rgb + vec3(0.09, 0.13, 0.13), vec3(1.0)) : vec3(0.72, 0.90, 0.92);
			col.a = col.a > 0.5 ? col.a : (e < 0.45 ? 0.46 : 0.32);
		}
		ivec2 dq = ivec2(ap.x, ap.y - int(floor(TIME * 14.0)));
		if (e < 0.9 && sc_hash(dq, 1803) < 0.006) col = vec4(FOAM, 0.9);
	}
	if (col.a <= 0.0) discard;
	COLOR = col;
}
