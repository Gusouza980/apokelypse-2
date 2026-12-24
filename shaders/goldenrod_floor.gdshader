shader_type canvas_item;

// Arena da Whitney (plano docs/plans/2026-12-24-johto.md, J5; scripts/gym_arena.gd monta o quad): tatames cor-de-rosa em placas, a
// insígnia no centro (`art`), a raia de madeira clara, a mureta com o letreiro de lâmpadas que corre e, por fora, o piso da galeria
// com as lojas acesas longe. Reage como o piso do mapa: placa que afunda sob a bola e luz dos pilares acesos.

#include "res://shaders/scenery_common.gdshaderinc"

uniform vec2 center = vec2(0.0);
uniform float radius = 640.0;
uniform float rage = 0.0;
uniform vec3 f_moss[5];
uniform sampler2D art : filter_nearest, repeat_disable;
uniform sampler2D gold_shop : source_color, filter_nearest, repeat_disable;
uniform vec4 gold_ball[3]; // px de mundo do centro, raio da luz (px de arte) e força
uniform vec4 gold_post[4]; // px de mundo do centro e 1 = aceso

const vec3 GA_INK = vec3(0.133, 0.063, 0.122);
const vec3 GA_WOOD[3] = vec3[3](vec3(0.52, 0.33, 0.27), vec3(0.66, 0.45, 0.33), vec3(0.78, 0.58, 0.42));

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	ivec2 ap = ivec2(floor((wpos - center) / SC_PX));
	vec2 p = vec2(ap) + 0.5;
	float r = length(p);
	float a = atan(p.y, p.x);
	float b = sc_bayer(ap);
	float t = floor(TIME * 12.0) / 12.0;
	float edge = radius / SC_PX - 14.0; // onde o corpo para
	vec3 col;
	if (r < edge - 22.0) {
		// Placas de tatame em tijolo, com costura, luz em cima e a trama fina.
		float row = floor(p.y / 32.0);
		float u = p.x + (mod(row, 2.0) < 1.0 ? 0.0 : 32.0);
		ivec2 id = ivec2(int(floor(u / 64.0)), int(row));
		vec2 l = vec2(mod(u, 64.0), mod(p.y, 32.0));
		float h = sc_hash(id, 2320);
		int tone = h < 0.42 ? 1 : (h < 0.84 ? 2 : 3);
		vec2 c = (vec2(id) + 0.5) * vec2(64.0, 32.0) - vec2(mod(row, 2.0) < 1.0 ? 0.0 : 32.0, 0.0);
		bool sunk = false;
		for (int i = 0; i < 3; i++) {
			if (gold_ball[i].w > 0.0 && length((gold_ball[i].xy - center) / SC_PX - c) < gold_ball[i].z) sunk = true;
		}
		col = f_moss[tone];
		if ((ap.x + ap.y * 2) % 5 == 0) col *= 0.95;
		if (l.y < 1.0 || l.x < 1.0) col = f_moss[0];
		else if (l.y < 2.0 || l.x < 2.0) col = sunk ? f_moss[1] * 0.8 : f_moss[min(tone + 1, 4)];
		else if (l.y > 30.0 || l.x > 62.0) col = f_moss[max(tone - 1, 0)];
		else if ((l.x < 5.0 || l.x > 60.0) && mod(l.y, 4.0) < 2.0 && (l.x < 4.0 || l.x > 61.0)) col = f_moss[min(tone + 1, 4)]; // costura
		if (sunk) col = mix(col, vec3(1.0, 0.80, 0.52), 0.16 + 0.08 * step(0.5, b));
		// Dois círculos de treino gastos.
		if (abs(r - 92.0) < 1.5 || abs(r - 208.0) < 1.5) col = sc_hash(ap, 2321) < 0.8 ? mix(col, vec3(1.0, 0.90, 0.88), 0.55) : col;
		ivec2 size = textureSize(art, 0);
		ivec2 q = ap + size / 2;
		if (q.x >= 0 && q.y >= 0 && q.x < size.x && q.y < size.y) {
			vec4 s = texelFetch(art, q, 0);
			if (s.a > 0.5 && sc_hash(ap / 2, 2322) < 0.94) col = mix(col, s.rgb, 0.72) * (l.y < 1.0 || l.x < 1.0 ? 0.7 : 1.0);
		}
		if (r > edge - 24.0) col = GA_INK;
	} else if (r < edge) {
		// Raia de madeira clara, em tábuas radiais.
		float seg = (a / 6.2831853 + 0.5) * 72.0;
		float l = fract(seg) * 6.2831853 * r / 72.0;
		float hh = sc_hash(ivec2(int(floor(seg)), 5), 2323);
		col = GA_WOOD[hh < 0.4 ? 0 : (hh < 0.85 ? 1 : 2)];
		if (l < 1.0) col = GA_INK * 1.8;
		else if (l < 2.0) col *= 1.12;
		if (r > edge - 4.0) col *= 0.62;
	} else if (r < edge + 16.0) {
		// Mureta acolchoada, com o letreiro de lâmpadas que corre.
		float d = r - edge;
		float n = floor(6.2831853 * edge / 12.0);
		float turn = (a / 6.2831853 + 0.5) * n;
		vec2 bulb = vec2((fract(turn) - 0.5) * 12.0, d - 7.5);
		col = d < 1.0 || d > 15.0 ? GA_INK : (d < 3.0 ? vec3(1.0, 0.74, 0.84) : (d > 12.0 ? vec3(0.42, 0.13, 0.36) : vec3(0.72, 0.26, 0.52)));
		if (d >= 4.0 && d < 11.0) {
			col = vec3(0.27, 0.10, 0.28);
			float go = mod(floor(turn) + floor(t * (rage > 0.5 ? 10.0 : 4.0)), 3.0);
			if (length(bulb) < 2.6) col = go < 1.0 ? vec3(1.0, 0.95, 0.72) : (rage > 0.5 ? vec3(0.86, 0.28, 0.30) : vec3(0.80, 0.52, 0.30));
			else if (length(bulb) < 3.6 && go < 1.0) col = vec3(0.90, 0.55, 0.40);
		}
	} else {
		// O piso da galeria por fora, no escuro, com poças de luz das lojas.
		col = texelFetch(gold_shop, ivec2(ap.x & 63, 112 + (ap.y & 63)), 0).rgb;
		float glow = clamp(1.0 - (r - edge - 16.0) / 120.0, 0.0, 1.0);
		float pool = 0.5 + 0.5 * sin(a * 9.0 + 0.6);
		glow = floor(clamp(glow * (0.7 + 0.5 * pool), 0.0, 1.0) * 5.0 + (b - 0.5) * 0.9) / 5.0;
		col *= mix(vec3(0.34, 0.26, 0.46), vec3(1.05, 0.80, 0.92), clamp(glow, 0.0, 1.0));
		if (r < edge + 22.0) col *= 0.55; // sombra da mureta
	}
	if (r < edge) {
		// Pilares: sombra de contato no pé e, acesos, a luz fria no tatame em volta.
		float lamp = 0.0;
		for (int i = 0; i < 4; i++) {
			vec2 q = p - (gold_post[i].xy - center) / SC_PX;
			vec2 e = max(abs(q) - 16.0, 0.0);
			float d = length(e);
			if (d > 0.0 && d < 5.0 && q.y > -12.0) col *= b < 0.7 - d * 0.1 ? 0.48 : 0.72;
			lamp = max(lamp, gold_post[i].z * (1.0 - d / 46.0));
		}
		lamp = floor(clamp(lamp, 0.0, 1.0) * 4.0 + (b - 0.5) * 0.9) / 4.0;
		float glow = floor(clamp(1.12 - r / (edge * 1.3), 0.0, 1.0) * 5.0 + (b - 0.5) * 0.9) / 5.0;
		col *= mix(vec3(0.76, 0.68, 0.84), vec3(1.08, 1.0, 1.0), clamp(glow, 0.0, 1.0));
		col += vec3(0.05, 0.11, 0.13) * max(lamp, 0.0);
	}
	COLOR = vec4(col, 1.0);
}
