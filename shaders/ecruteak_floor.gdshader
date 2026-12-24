shader_type canvas_item;

// Arena do Morty (plano docs/plans/2026-12-24-johto.md, J7; scripts/gym_arena.gd monta o quad): o palco giratório do teatro. Tábuas
// largas em setores, a insígnia no centro (`art`), o trilho do giro, a ribalta de velas e, por fora, a plateia no escuro. Os quatro
// alçapões seguem a regra do mapa: tábuas atravessadas que ondulam; a vela do castiçal deles mostra o buraco.

#include "res://shaders/scenery_common.gdshaderinc"

uniform vec2 center = vec2(0.0);
uniform float radius = 640.0;
uniform float rage = 0.0;
uniform vec3 f_moss[5];
uniform sampler2D art : filter_nearest, repeat_disable;
uniform sampler2D ecru_house : source_color, filter_nearest, repeat_disable;
uniform vec4 ecru_post[4]; // px de mundo do pé, raio da luz e força
uniform vec4 ecru_trap[4]; // px de mundo do centro, meio lado e abertura (0 a 1)

const vec3 EA_INK = vec3(0.063, 0.051, 0.125);
const vec3 EA_GOLD[3] = vec3[3](vec3(0.48, 0.30, 0.16), vec3(0.80, 0.56, 0.24), vec3(1.0, 0.86, 0.52));

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

vec3 board(ivec2 q, int zone) {
	return texelFetch(ecru_house, ivec2(zone * 64 + (q.x & 63), 48 + (q.y & 63)), 0).rgb;
}

vec3 pit(ivec2 l, int half_, float b, float t) {
	int w = half_ * 2;
	int jag = int(sc_hash(ivec2(l.x >> 2, 1), 2411) * 4.0);
	if (l.y < 1) return vec3(0.98, 0.76, 0.46);
	if (l.y < 6 + jag) return (l.x & 7) == 0 ? EA_INK : vec3(0.50, 0.34, 0.28) * (1.15 - float(l.y) * 0.1);
	int side = min(min(l.x, w - 1 - l.x), w - 1 - l.y);
	int cut = int(sc_hash(ivec2(l.y >> 2, l.x > half_ ? 1 : 0), 2412) * 3.0);
	if (side <= cut) return side == cut ? vec3(0.98, 0.76, 0.46) : vec3(0.40, 0.28, 0.29);
	if (side < 3 + cut || l.y < 8 + jag) return EA_INK;
	vec3 col = vec3(0.075, 0.066, 0.17);
	if ((l.y & 15) < 3) col = (l.y & 15) == 0 ? vec3(0.23, 0.22, 0.40) : vec3(0.15, 0.14, 0.29); // a escada do alçapão
	if (l.x > half_ - 9 && l.x < half_ + 9 && (l.y & 7) < 2) col = vec3(0.34, 0.27, 0.42);
	float fog = sc_noise(vec2(l) / 11.0 + vec2(t * 0.25, -t * 0.1), 2413);
	if (fog > 0.62 + (b - 0.5) * 0.2) col = mix(col, vec3(0.44, 0.34, 0.68), 0.55);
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
	vec3 col;
	if (r < edge - 14.0) {
		col = board(ap, 1);
		// Costuras em cruz: o palco é montado em quatro folhas; a de fora corre em tábuas frias.
		if (r > 214.0) col = board(ivec2(ap.y, ap.x), 0) * 1.12;
		if (abs(p.x) < 1.0 || abs(p.y) < 1.0) col = EA_INK;
		float turn = floor(t * (rage > 0.5 ? 14.0 : 5.0)) / 240.0;
		if (abs(r - 211.0) < 6.0) { // trilho com dentes, que gira
			float tooth = fract((a / 6.2831853 + turn) * 96.0);
			col = abs(r - 211.0) > 4.5 ? EA_INK : (tooth < 0.5 ? EA_GOLD[1] : EA_GOLD[0]);
			if (r < 208.0 && tooth < 0.5) col = EA_GOLD[2];
		}
		if (abs(r - 128.0) < 1.0) col = mix(col, EA_INK, 0.7);
		ivec2 size = textureSize(art, 0);
		ivec2 q = ap + size / 2;
		if (q.x >= 0 && q.y >= 0 && q.x < size.x && q.y < size.y) {
			vec4 s = texelFetch(art, q, 0);
			if (s.a > 0.5 && sc_hash(ap / 2, 2414) < 0.93) col = mix(col, s.rgb, 0.66);
		}
	} else if (r < edge) {
		// Beira do palco: carpete carmim gasto.
		col = board(ivec2(int(a * edge), int(r)), 8);
		if (r < edge - 12.0) col = EA_INK;
		else if (r < edge - 10.0) col = EA_GOLD[1];
	} else if (r < edge + 16.0) {
		// Ribalta: friso dourado e uma vela acesa a cada passo.
		float d = r - edge;
		float n = floor(6.2831853 * edge / 22.0);
		float s = (a / 6.2831853 + 0.5) * n;
		float u = (fract(s) - 0.5) * 22.0;
		col = d < 1.0 || d > 15.0 ? EA_INK : (d < 3.0 ? EA_GOLD[2] : (d > 13.0 ? EA_GOLD[0] : vec3(0.42, 0.10, 0.19)));
		if (d >= 3.0 && d < 13.0 && abs(u) < 5.0) {
			float blink = sc_hash(ivec2(int(floor(s)), int(floor(t * 8.0))), 2415);
			float e = length(vec2(u, d - 8.0));
			if (e < 5.0) col = e < 2.0 ? vec3(1.0, 0.95, 0.72) : (e < 3.4 + blink ? (rage > 0.5 ? vec3(0.62, 0.52, 1.0) : vec3(1.0, 0.68, 0.28)) : vec3(0.58, 0.22, 0.16));
		}
	} else {
		// A plateia no escuro: fileiras de almofadas em volta, com a luz da ribalta nas primeiras.
		float ring = r - edge - 16.0;
		float row = floor(ring / 30.0);
		float rr = edge + 16.0 + row * 30.0 + 15.0;
		float n = floor(6.2831853 * rr / 46.0);
		float s = (a / 6.2831853 + 0.5) * n + 0.5 * mod(row, 2.0);
		vec2 c = vec2((fract(s) - 0.5) * 46.0, mod(ring, 30.0) - 15.0);
		col = board(ap, 0) * 0.62;
		if (row < 7.0 && abs(c.x) < 13.0 && abs(c.y) < 9.0 && sc_hash(ivec2(int(floor(s)), int(row)), 2416) < 0.8) {
			bool rim = abs(c.x) > 12.0 || abs(c.y) > 8.0;
			bool red = sc_hash(ivec2(int(floor(s)), int(row)), 2417) < 0.6;
			col = rim ? EA_INK : (red ? vec3(0.56, 0.16, 0.24) : vec3(0.22, 0.26, 0.48)) * (c.y < -5.0 ? 1.25 : 1.0);
			if (length(c) < 1.5) col = EA_GOLD[1];
		}
		float glow = floor(clamp(1.0 - ring / 110.0, 0.0, 1.0) * 5.0 + (b - 0.5) * 0.9) / 5.0;
		col *= mix(vec3(0.42, 0.40, 0.66), vec3(1.05, 0.84, 0.74), glow);
		if (ring < 6.0) col *= 0.55;
	}
	if (r < edge) {
		// Alçapões.
		for (int i = 0; i < 4; i++) {
			vec4 tr = ecru_trap[i];
			if (tr.z <= 0.0) continue;
			int hf = int(tr.z * 0.5);
			ivec2 l = ap - ivec2(floor((tr.xy - center) * 0.5)) + hf;
			if (l.x < 0 || l.y < 0 || l.x >= hf * 2 || l.y >= hf * 2) continue;
			if (tr.w > 0.05 + sc_hash(ap >> 2, 2418) * 0.8) {
				col = pit(l, hf, b, t);
			} else {
				float w = sin(t * 1.7 + p.x * 0.11 + p.y * 0.05);
				col = board(ivec2(ap.y + int(round(w * 1.6)), ap.x), 1) * vec3(0.86, 0.80, 1.05);
				if (sc_noise(vec2(p.x / 7.0, p.y / 12.0 + t * 0.55), 2419) > 0.72 + b * 0.10) col = mix(col, vec3(0.70, 0.60, 0.94), 0.52);
				if (min(min(l.x, l.y), min(hf * 2 - 1 - l.x, hf * 2 - 1 - l.y)) < 1) col = EA_INK;
			}
			break;
		}
		// Castiçais: sombra de contato e a poça de luz.
		float lamp = 0.0;
		for (int i = 0; i < 4; i++) {
			vec2 q = p - (ecru_post[i].xy - center) / SC_PX;
			vec2 e = max(abs(q) - 16.0, 0.0);
			float d = length(e);
			if (d > 0.0 && d < 5.0 && q.y > -12.0) col *= b < 0.7 - d * 0.1 ? 0.48 : 0.72;
			lamp = max(lamp, ecru_post[i].w * (1.0 - smoothstep(0.3, 1.0, length(q) / (ecru_post[i].z / SC_PX))));
		}
		float mid = 0.24 * clamp(1.0 - r / 150.0, 0.0, 1.0) + 0.42 * smoothstep(edge - 60.0, edge, r);
		lamp = floor(max(lamp, mid) * 5.0 + (b - 0.5) * 0.9 + 0.5) / 5.0;
		col *= mix(vec3(0.72, 0.68, 0.98), vec3(1.40, 1.14, 0.86), clamp(lamp, 0.0, 1.0));
	}
	COLOR = vec4(col, 1.0);
}
