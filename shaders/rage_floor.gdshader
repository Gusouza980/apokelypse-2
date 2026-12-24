shader_type canvas_item;

// Arena do Lago da Fúria (scripts/arena_rage.gd, J10): um pedaço do lago, com a mesma terra, a mesma água e o mesmo aviso do mapa
// (rage_common.gdshaderinc). `ra_h` é a mesma conta de arena_rage.gd (height_of): o que parece fundo é fundo. Fora do disco, o barranco
// e o lago aberto. `center`, `radius` e `rage` são o contrato com a GymArena.

#include "res://shaders/scenery_common.gdshaderinc"

uniform vec2 center = vec2(0.0);
uniform float radius = 768.0;
uniform float rage = 0.0;
uniform float calm = 0.0; // a entrada: a chuva para e o vulto cresce debaixo d'água
uniform vec2 omen_at = vec2(0.0);
uniform float omen = 0.0;
uniform vec3 f_moss[5];
uniform vec3 f_litter[4];

#include "res://shaders/rage_common.gdshaderinc"

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float ra_h(vec2 p) { // p em px de mundo, a partir do centro
	float r = length(p);
	float a = atan(p.y, p.x);
	float wob = 11.0 * sin(3.0 * a + 1.0) + 7.0 * sin(7.0 * a + 0.4) + 4.0 * sin(13.0 * a);
	float bar = min(abs(p.x - p.y), abs(p.x + p.y)) * 0.70711;
	// Mínimo macio das três distâncias até o seco (monte, margem e línguas): o fosso fica sem quinas.
	float m = -34.0 * log(exp((230.0 - r + wob) / 34.0) + exp((r - 560.0 + wob) / 34.0) + exp((55.0 - bar + wob * 0.6) / 34.0));
	float h = 0.68 - 0.00265625 * m;
	h = max(h, 0.43);
	vec2 q = abs(p);
	float pool = min(distance(q, vec2(395.0, 0.0)), distance(q, vec2(0.0, 395.0))) + wob;
	return max(0.05, min(h, 0.43 + 0.00265625 * 1.7 * (pool - 130.0)));
}

void fragment() {
	ivec2 ap = ivec2(floor((wpos - center) / SC_PX));
	vec2 p = vec2(ap) + 0.5;
	float r = length(p);
	float b = sc_bayer(ap);
	float t = floor(TIME * 12.0) / 12.0;
	float edge = radius * 0.5 + 9.0 + (sc_noise(vec2(atan(p.y, p.x) * 26.0, 3.0), 2750) - 0.5) * 11.0;
	vec3 col;
	if (r < edge) {
		float hh = ra_h(p * 2.0);
		float h = min(hh, 0.94);
		col = rg_land(p, ap, h, b, calm > 0.5 ? 0.45 : t);
		if (h < rg_level) {
			col = rg_water(p, ap, h, b, t, col);
		} else {
			float wet = (h - rg_level) * 180.0; // a areia que a água acabou de largar
			if (wet < 7.0) col *= wet < 3.0 ? 0.62 : 0.80;
		}
		if (rg_tell > 0.0)
			col = rg_mark(col, p, hh, vec2(ra_h(p * 2.0 + vec2(4.0, 0.0)) - hh, ra_h(p * 2.0 + vec2(0.0, 4.0)) - hh) * 0.5, t);
		if (r > edge - 3.0) col = f_moss[r > edge - 1.4 ? 4 : 2];
	} else {
		float out_px = r - edge;
		float face = p.y > 0.0 ? 13.0 : 5.0;
		if (out_px < face) { // barranco de lama com raízes
			float v = 1.6 - out_px * 0.12 + (sc_noise(vec2(atan(p.y, p.x) * 90.0, out_px * 0.3), 2751) - 0.5) * 2.2;
			col = RG_WOOD[int(clamp(floor(v + b * 0.6), 0.0, 3.0))];
		} else if (out_px < face + 1.6 + sin(t * 2.0 + p.x * 0.07)) {
			col = RG_FOAM;
		} else {
			col = rg_water(p, ap, rg_level - 0.13 - min(out_px, 90.0) * 0.003, b, t, vec3(0.2));
			if (out_px < face + 5.0) col = RG_INK * 1.6;
		}
	}
	if (omen > 0.0) { // o vulto vermelho na água, antes de ele sair
		vec2 d = (p - floor((omen_at - center) * 0.5)) * vec2(1.0, 1.55);
		float ang = atan(d.y, d.x);
		float rr = length(d);
		float most = omen * 62.0 + 2.0 * sin(ang * 7.0);
		float turnn = fract(rr / 15.0 - ang / 6.28318 - t * 0.35); // o corpo enrolado, girando
		if (rr < most && r < edge && ra_h(p * 2.0) < rg_level) {
			float along = (ang + 6.28318 * floor(rr / 15.0)) * rr * 0.35;
			vec3 body = turnn < 0.16 ? vec3(0.62, 0.20, 0.18) : (turnn < 0.55 ? vec3(0.45, 0.11, 0.13) : vec3(0.27, 0.06, 0.09));
			if (turnn < 0.55 && mod(along, 5.0) < 1.1) body *= 0.72;
			col = turnn > 0.78 || rr > most - 2.0 ? RG_DEEP[0] : body;
			if (b > 0.80) col = RG_DEEP[1];
			if (omen > 0.70 && rr < 15.0) { // a cabeça sobe por último: os dois olhos
				col = vec3(0.20, 0.04, 0.07);
				if (abs(abs(d.x) - 7.0 + d.y * 0.4) < 2.6 && abs(d.y) < 2.4) col = abs(abs(d.x) - 7.0) < 1.0 ? RG_INK : vec3(1.0, 0.83, 0.42);
			}
		}
	}
	COLOR = vec4(col, 1.0);
}
