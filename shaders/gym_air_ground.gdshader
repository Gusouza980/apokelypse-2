shader_type canvas_item;

// O ar da arena de Terra (Ginásio de Viridian, plano docs/plans/2026-12-09-kanto.md, fatia K5g; scripts/arena_ground.gd).
// Um quad no ar, por cima de quem anda e por baixo dos efeitos de golpe; só mistura alfa:
// - as lâmpadas penduradas (vista 3/4: a cúpula de metal fica acima do ponto de luz no chão, o cabo sobe até o teto) e o
//   cone de luz empoeirado até a poça no chão; balançam juntas com a luz do chão (gym_ground_common.gdshaderinc);
// - a poeira que cai do teto sobre a zona do aviso (fiapos que descem, mais densos perto do desabamento);
// - a nuvem de poeira que sobe do fosso logo depois do desabamento;
// - na fúria, a luz das lâmpadas vira a de emergência vermelha.
// Alfa em degraus pontilhados (pixel art, SC_PX = 2). GL Compatibility: só aritmética e hash.

#include "res://shaders/scenery_common.gdshaderinc"
#include "res://shaders/gym_ground_common.gdshaderinc"

const float HANG = 78.0; // altura da cúpula acima do chão (px de mundo na tela)
const float CABLE = 190.0; // do ponto de descanso até o teto

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float seg_dist(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / max(dot(ba, ba), 0.001), 0.0, 1.0);
	return length(pa - ba * h);
}

void fragment() {
	ivec2 ap = ivec2(floor(wpos / SC_PX));
	vec2 p = (vec2(ap) + 0.5) * SC_PX;
	float b = sc_bayer(ap);
	float t = TIME;
	vec3 col = vec3(0.0);
	float a = 0.0;
	vec3 lc = g_light_col(t);
	for (int i = 0; i < 8; i++) {
		if (i >= lamp_n) {
			break;
		}
		vec2 floor_pt = g_lamp(i, t);
		vec2 shade = floor_pt - vec2(0.0, HANG);
		vec2 anchor = lamps[i] - vec2(0.0, HANG + CABLE);
		// Cabo.
		float cd = seg_dist(p, shade - vec2(0.0, 5.0), anchor);
		if (cd < 1.2) {
			col = vec3(0.06, 0.06, 0.07);
			a = max(a, 0.9);
		}
		// Cone de luz: trapézio da cúpula até a poça, com poeira que passa por dentro.
		vec2 axis = floor_pt - shade;
		float h = clamp(dot(p - shade, axis) / dot(axis, axis), 0.0, 1.0);
		vec2 on = shade + axis * h;
		float half_w = mix(7.0, light_r * 0.42, h);
		float off = length(p - on);
		float inside = dot(p - shade, axis) > 0.0 && dot(p - floor_pt, -axis) > 0.0 ? 1.0 : 0.0;
		if (inside > 0.0 && off < half_w) {
			float k = (1.0 - off / half_w) * (1.0 - h * 0.7);
			float motes = sc_noise((p + vec2(t * 6.0, t * 11.0)) / 9.0, 2601);
			float al = k * (0.16 + 0.08 * motes) * (1.0 + tremor * 0.15);
			if (al > b * 0.06) {
				col = mix(col, lc, al / max(a + al, 0.001));
				a = max(a, al);
			}
		}
		// Cúpula de metal vista de cima e um pouco de lado: elipse escura com o aro claro e a lâmpada acesa embaixo.
		vec2 sq = (p - shade) / vec2(14.0, 9.0);
		float sr = length(sq);
		if (sr < 1.0) {
			vec3 sc = sq.y < -0.2 ? vec3(0.22, 0.23, 0.26) : vec3(0.1, 0.1, 0.12);
			if (sr > 0.82) {
				sc = vec3(0.45, 0.46, 0.5);
			}
			if (length((p - shade - vec2(0.0, 4.0)) / vec2(7.0, 4.0)) < 1.0) {
				sc = mix(lc, vec3(1.0), 0.6);
			}
			col = sc;
			a = 1.0;
		} else if (sr < 2.2) {
			// Halo da lâmpada.
			float al = (1.0 - (sr - 1.0) / 1.2) * 0.25;
			if (al > b * 0.1 && a < 0.9) {
				col = mix(col, lc, 0.7);
				a = max(a, al);
			}
		}
	}
	// Zonas: a poeira que cai do teto no aviso e a nuvem que sobe do fosso.
	for (int z = 0; z < 8; z++) {
		if (z >= zone_n) {
			break;
		}
		vec4 st = zones[z];
		vec2 zc = zone_c[z];
		if (st.x > 0.0) {
			vec2 dq = p - zc;
			if (abs(dq.x) < 70.0 && dq.y < 40.0 && dq.y > -260.0) {
				float col_n = sc_hash(ivec2(int(floor(p.x / 4.0)), 3), 2611);
				float fall = fract(p.y / 70.0 + t * (1.6 + col_n) + col_n * 7.0);
				float streak = step(0.72, col_n) * step(fall, 0.35);
				float edge = (1.0 - abs(dq.x) / 70.0) * clamp((dq.y + 260.0) / 80.0, 0.0, 1.0);
				float al = streak * edge * st.x * 0.55;
				if (al > b * 0.2) {
					col = mix(col, vec3(0.72, 0.64, 0.5), 0.85);
					a = max(a, al);
				}
			}
		}
		if (st.y > 0.0 && st.w < 1.6) {
			float age = st.w / 1.6;
			vec2 dq = (p - zc - vec2(0.0, -26.0 * age)) / (60.0 + 40.0 * age);
			float n = sc_fbm(p / 18.0 + vec2(0.0, t * 0.6), 2612);
			float k = 1.0 - length(dq * vec2(1.0, 1.4)) + (n - 0.5) * 0.6;
			float al = clamp(k, 0.0, 1.0) * (1.0 - age) * 0.8;
			if (al > b * 0.25) {
				col = mix(col, vec3(0.6, 0.52, 0.42), 0.9);
				a = max(a, al);
			}
		}
	}
	COLOR = vec4(col, a);
}
