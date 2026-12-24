shader_type canvas_item;

// Faixa do estouro da manada (SafariHerd; plano 2026-12-22-kanto-mapas-secretos, S2v), por cima do chão e por baixo de todo
// mundo. O chão racha e solta poeira nas duas bordas (a largura exata do dano), as pegadas brotam no sentido da corrida e a
// poeira do meio avança em V. Tudo na grade de 2 px de mundo, em passos. No capinzal só as bordas e o V aparecem, rareados;
// atrás de copa, torre e cerca não aparece nada.

#include "res://shaders/scenery_common.gdshaderinc"

uniform vec2 from;
uniform vec2 fwd = vec2(1.0, 0.0);
uniform float width = 230.0;
uniform float clock = 0.0; // s desde o começo do aviso
uniform float heat = 0.0; // 0 mirando, 1 travada
uniform float fade = 1.0;
uniform sampler2D field : filter_nearest, repeat_disable;

varying vec2 world;

const vec3 CRACK = vec3(0.15, 0.065, 0.045);

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	ivec2 ap = ivec2(floor(world / 2.0));
	float b = sc_bayer(ap);
	vec2 rel = vec2(ap) + 0.5 - from * 0.5;
	float along = dot(rel, fwd);
	float across = dot(rel, vec2(-fwd.y, fwd.x));
	float hw = width * 0.25; // meia largura, px de arte
	float in_edge = hw - abs(across); // > 0 dentro
	vec4 cover = texelFetch(field, ivec2(mod(vec2(ap), vec2(textureSize(field, 0)))), 0);
	bool meadow = cover.g > 0.5;
	bool behind = cover.r > 0.0 && !meadow;
	float t = floor(clock * 14.0) / 14.0;
	vec3 dust = mix(vec3(0.95, 0.74, 0.44), vec3(1.0, 0.42, 0.20), heat);
	vec3 pale = mix(vec3(1.0, 0.91, 0.66), vec3(1.0, 0.76, 0.44), heat);
	float n = sc_noise(vec2(along, across * 1.3) / 5.0, 1601);
	vec4 c = vec4(0.0);
	if (in_edge > 0.0 && !behind) {
		// Terra revolvida: escurece em torrões.
		if (n + (b - 0.5) * 0.35 > 0.46) c = vec4(CRACK, 0.34);
		else c = vec4(CRACK, 0.16);
		// Pegadas fendidas que brotam atrás da frente de cada passada.
		vec2 g = vec2(along, across) / vec2(15.0, 13.0);
		ivec2 cell = ivec2(floor(g));
		vec2 l = (g - vec2(cell)) * vec2(15.0, 13.0) - vec2(4.0 + sc_hash(cell, 1602) * 5.0, 3.0 + sc_hash(cell, 1603) * 5.0);
		if (sc_hash(cell, 1604) < 0.62 && fract(t * 1.4 - float(cell.x) * 0.11 + sc_hash(cell, 1605) * 0.2) < 0.7) {
			if (l.x > -3.0 && l.x < 3.0 && abs(abs(l.y) - 1.6) < 1.1) c = vec4(CRACK * 0.6, 0.78);
		}
		// Ondas de poeira em V, no sentido da corrida.
		float v = along + abs(across) * -0.62 - t * 96.0;
		float w = v - 54.0 * floor(v / 54.0);
		float body = 9.0 - abs(w - 9.0);
		if (body + (n - 0.5) * 11.0 > 2.4 && sc_hash(ap >> 1, 1606) < 0.80) c = vec4(body > 6.0 && b > 0.35 ? pale : dust, 0.92);
		// Pedrisco que pula.
		ivec2 pc = ivec2(floor(vec2(ap) / 13.0));
		float pk = sc_hash(pc, 1607);
		if (pk < 0.5) {
			vec2 at = vec2(pc) * 13.0 + 2.0 + vec2(sc_hash(pc, 1608), sc_hash(pc, 1609)) * 8.0;
			float hop = floor(abs(sin(clock * 11.0 + pk * 40.0)) * 5.0);
			vec2 q = vec2(ap) - floor(at);
			if (q.x >= 0.0 && q.x < 2.0 && q.y == 0.0) c = vec4(CRACK, 0.8);
			if (q.x >= 0.0 && q.x < 2.0 && q.y <= -hop && q.y > -hop - 2.0) c = vec4(q.y > -hop - 1.0 ? dust * 0.8 : pale, 1.0);
		}
	}
	// Bordas: fenda escura por fora e um rolo de poeira por dentro, roídos pelo ruído.
	float e = in_edge + (n - 0.5) * 4.0;
	if (!behind) {
		if (e > -3.0 && e <= 0.0) c = vec4(CRACK, 0.85);
		else if (e > 0.0 && e < 4.5) c = vec4(e < 1.6 || b > 0.62 ? pale : dust, 1.0);
		else if (e >= 4.5 && e < 7.5 && b > 0.5) c = vec4(dust, 0.9);
	}
	if (meadow && c.a < 0.9) c.a *= 0.6;
	if (meadow && c.a >= 0.9 && b < 0.3) c.a = 0.0; // as lâminas furam a poeira
	// As pontas da faixa se perdem na distância.
	c.a *= step(b, fade);
	COLOR = c;
}
