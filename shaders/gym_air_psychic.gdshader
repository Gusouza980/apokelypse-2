shader_type canvas_item;

// O ar da arena Psíquica (Ginásio de Saffron, plano docs/plans/2026-12-09-kanto.md, fatia K5e; scripts/arena_psychic.gd).
// Um quad no ar, por cima de quem anda e por baixo dos efeitos de golpe; só mistura alfa (sem BackBufferCopy):
// - névoa rosada rente ao chão, que gira devagar em volta do meio e engrossa perto das cortinas (nunca passa de 0,2 de alfa
//   no meio do salão: tiros e inimigos seguem nítidos);
// - um facho de luz da cor do par sobre cada portal aberto, com as faíscas que sobem dele (fecha na troca de pares);
// - o facho vermelho-rosa do salto do Pokémon (mark), que se acende enquanto o anel se fecha;
// - motas de luz que flutuam pelo salão.
// Alfa em degraus pontilhados (pixel art, SC_PX = 2). Na fúria a névoa fica mais densa e avermelhada.
// GL Compatibility: só aritmética e hash.

#include "res://shaders/scenery_common.gdshaderinc"

uniform vec2 center = vec2(0.0);
uniform float radius = 416.0;
uniform vec3 pcol[3];
uniform vec3 mist = vec3(0.95, 0.65, 0.85);
uniform vec3 aura = vec3(1.0, 0.84, 0.94);
uniform vec4 portals[6];
uniform float popen[6];
uniform int portal_n = 0;
uniform float portal_r = 30.0;
uniform float shift_warn = 0.0;
uniform vec3 mark = vec3(0.0, 0.0, -1.0);
uniform float rage = 0.0;

const float RING = 28.0;
const float BEAM_H = 120.0;

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

vec3 pc(float i) {
	return pcol[clamp(int(i + 0.5), 0, 2)];
}

// Facho vertical sobre o ponto `at` (largura `w`): alfa 0..1 e a parte clara no meio.
float beam(vec2 p, vec2 at, float w, float t, out float core) {
	vec2 q = p - at;
	core = 0.0;
	if (q.y > 6.0 || q.y < -BEAM_H || abs(q.x) > w) {
		return 0.0;
	}
	float up = clamp(-q.y / BEAM_H, 0.0, 1.0);
	float wob = sin(q.y * 0.08 + t * 3.0) * 2.0;
	float x = abs(q.x + wob) / w;
	core = smoothstep(0.35, 0.0, x) * (1.0 - up);
	return (1.0 - x) * (1.0 - up) * (1.0 - up);
}

void fragment() {
	ivec2 ap = ivec2(floor(wpos / SC_PX));
	vec2 p = (vec2(ap) + 0.5) * SC_PX;
	float b = sc_bayer(ap);
	float t = TIME;
	vec2 rel = p - center;
	float d = length(rel);
	float open = radius - RING;
	float best = 0.0;
	vec3 col = mist;
	// Névoa: ruído que gira em volta do meio; mais grossa perto das cortinas.
	if (d < radius + 30.0) {
		float ang = atan(rel.y, rel.x) + t * 0.04;
		vec2 sw = vec2(cos(ang), sin(ang)) * d;
		float n = sc_fbm(sw / 46.0 + vec2(t * 0.05, 0.0), 1601) + 0.35 * sc_fbm(p / 18.0 + vec2(0.0, -t * 0.12), 1602);
		float edge = smoothstep(open * 0.55, open + 10.0, d);
		float a = smoothstep(0.55, 1.05, n) * (0.12 + 0.2 * edge) * (1.0 + rage * 0.5);
		if (a > 0.0) {
			best = a;
			col = mix(mist, vec3(1.0, 0.45, 0.5), rage * 0.4);
		}
	}
	// Fachos dos portais e faíscas que sobem.
	for (int i = 0; i < 6; i++) {
		if (i >= portal_n) {
			break;
		}
		vec4 pt = portals[i];
		float op = popen[i];
		if (op <= 0.02) {
			continue;
		}
		float core;
		float a = beam(p, pt.xy, portal_r * 0.85, t, core) * 0.32 * op;
		vec3 c = mix(pc(pt.z), vec3(1.0), core * 0.6);
		// Faíscas: células que sobem e piscam.
		vec2 g = (p - pt.xy) / SC_PX + vec2(0.0, t * 18.0);
		ivec2 cell = ivec2(floor(g / 5.0));
		float h = sc_hash(cell + ivec2(i * 17, 0), 1611);
		if (abs(p.x - pt.x) < portal_r && p.y < pt.y && p.y > pt.y - BEAM_H * 0.9 && h < 0.08) {
			vec2 sp = vec2(cell) * 5.0 + vec2(2.5);
			if (length(g - sp) < 1.0) {
				a = max(a, 0.85 * op);
				c = aura;
			}
		}
		if (a > best) {
			best = a;
			col = c;
		}
	}
	// Facho do salto.
	if (mark.z >= 0.0) {
		float core;
		float a = beam(p, mark.xy, portal_r * (1.2 - 0.5 * mark.z), t * 2.0, core) * (0.2 + 0.5 * mark.z);
		if (a > best) {
			best = a;
			col = mix(vec3(1.0, 0.3, 0.45), vec3(1.0), core * 0.7);
		}
	}
	// Motas de luz que flutuam.
	if (d < open) {
		vec2 g = p / SC_PX + vec2(sin(t * 0.4 + p.y * 0.01) * 6.0, t * 6.0);
		ivec2 cell = ivec2(floor(g / 14.0));
		float h = sc_hash(cell, 1621);
		if (h < 0.05) {
			vec2 sp = vec2(cell) * 14.0 + vec2(3.0 + h * 160.0, 7.0);
			float tw = 0.5 + 0.5 * sin(t * 3.0 + h * 300.0);
			if (length(g - sp) < 1.0 && tw * 0.6 > best) {
				best = tw * 0.6;
				col = aura;
			}
		}
	}
	float step_a = best > 0.5 ? best : (b < best * 2.0 ? best : best * 0.5);
	COLOR = vec4(col, step_a);
}
