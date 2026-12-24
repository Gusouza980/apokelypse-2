shader_type canvas_item;

// Arena final da Torre Sino, o Terraço das Sete Cores (scripts/arena_bell.gd; desenho em bell_arena_art.gd; plano 2026-12-24-johto,
// "J13 (entrada e arena)"). O alto da torre: lajes em sete anéis em volta do sol de bronze, cada anel de uma cor do arco-íris, em
// pedra tingida, fosca e de mesmo valor: o arco-íris é o chão inteiro, e fica quieto debaixo dos golpes. Vivo só o filete entre os
// anéis, quando aceso (`lit`). Em volta, o meio-fio de bronze, a testa de laca ao sul, o telhado do andar de baixo e o mar de nuvens.
// `center`, `radius` e `rage` são o contrato com a GymArena. `road` = (ângulo, meia largura em px de arte, 0 apagado / até 1 aviso /
// 1 em chamas, raio do sol) é o do Caminho do Arco-Íris: a mesma conta de arena_bell.gd (on_road), e o que parece queimar queima.
// `calm` (entrada): 1 = pedra sem cor; desce em sétimos e os anéis ganham cor um a um, do meio para fora. `lit`: quantos filetes
// estão acesos, do meio para fora (entrada e fase final). `fury` (fase final, em degraus): a cor sobe um tom, o sol se põe nas nuvens
// e o arco-íris passa a rodear a torre.

#include "res://shaders/scenery_common.gdshaderinc"

uniform vec2 center = vec2(0.0);
uniform float radius = 768.0;
uniform float rage = 0.0;
uniform vec4 road = vec4(0.0, 46.0, 0.0, 65.0);
uniform float calm = 0.0;
uniform float lit = 0.0;
uniform float fury = 0.0;

#include "res://shaders/bell_common.gdshaderinc"

const vec3 SLAB[5] = vec3[5](vec3(0.215, 0.205, 0.215), vec3(0.300, 0.290, 0.295), vec3(0.385, 0.372, 0.372), vec3(0.465, 0.452, 0.442), vec3(0.560, 0.545, 0.520));
// Quanto cada anel puxa a pedra para a sua cor (multiplica; valor quase igual nos sete).
const vec3 HUE[7] = vec3[7](vec3(1.36, 0.80, 0.82), vec3(1.34, 0.96, 0.70), vec3(1.20, 1.12, 0.66), vec3(0.82, 1.16, 0.80), vec3(0.74, 1.10, 1.16), vec3(0.80, 0.92, 1.40), vec3(1.10, 0.82, 1.34));
const vec3 VIVID[7] = vec3[7](vec3(0.94, 0.34, 0.43), vec3(0.97, 0.57, 0.29), vec3(0.98, 0.84, 0.35), vec3(0.50, 0.82, 0.44), vec3(0.35, 0.78, 0.85), vec3(0.44, 0.55, 0.94), vec3(0.71, 0.48, 0.91));
const vec3 PLUM[5] = vec3[5](vec3(0.085, 0.035, 0.115), vec3(0.135, 0.050, 0.170), vec3(0.190, 0.065, 0.225), vec3(0.255, 0.085, 0.285), vec3(0.340, 0.115, 0.350));
const vec3 RED[5] = vec3[5](vec3(0.225, 0.070, 0.078), vec3(0.372, 0.110, 0.094), vec3(0.550, 0.170, 0.122), vec3(0.700, 0.262, 0.165), vec3(0.830, 0.415, 0.247));
const vec3 DAY[5] = vec3[5](vec3(0.420, 0.290, 0.400), vec3(0.610, 0.385, 0.420), vec3(0.800, 0.520, 0.430), vec3(0.920, 0.680, 0.470), vec3(0.965, 0.820, 0.590));
const vec3 DUSK[5] = vec3[5](vec3(0.120, 0.130, 0.225), vec3(0.185, 0.185, 0.290), vec3(0.275, 0.245, 0.340), vec3(0.385, 0.320, 0.385), vec3(0.500, 0.425, 0.440));
const vec3 MAG = vec3(0.940, 0.500, 0.720);
const vec3 TURQ = vec3(0.467, 0.878, 0.824);
const float SUN = 32.0;
const float RING = 48.0;
const float CURB = 368.0;
varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

// Tom (0 a 4,x) da laje em `p`: sete anéis de duas fiadas, lajes em amarração, junta de 1 px e o chanfro com a luz de cima-esquerda.
float pave(vec2 p, float r, float ang, out float ring, out float fr) {
	float kf = max(r - SUN, 0.0) / RING;
	ring = min(floor(kf), 6.0);
	fr = (kf - ring) * RING;
	float course = floor(fr / 24.0);
	float cr = fr - course * 24.0;
	float n = 9.0 * (ring + 1.0);
	float a = ang / 6.2831853 * n + course * 0.5 + ring * 0.37;
	float id = floor(a);
	float wide = 6.2831853 * r / n;
	float arc = (a - id) * wide;
	float key = sc_hash(ivec2(int(id) + int(course) * 97, int(ring)), 2981);
	float v = 2.45 + (key - 0.5) * 1.1 + (sc_noise(p / 6.0, 2982) - 0.5) * 0.7 + (sc_noise(p / 70.0, 2983) - 0.5) * 1.5;
	if (cr < 1.0 || arc < 1.0) return 0.7;
	float lr = -(p.x + p.y) / r; // > 0: a face de fora da laje olha para a luz
	float lt = (p.y - p.x) / r; // > 0: a face do fim da laje (ângulo crescente) olha para a luz
	if (cr < 2.0) v += lr < -0.3 ? 0.85 : (lr > 0.3 ? -0.55 : 0.0);
	else if (cr >= 23.0) v += lr > 0.3 ? 0.85 : (lr < -0.3 ? -0.55 : 0.0);
	if (arc < 2.0) v += lt < -0.3 ? 0.85 : (lt > 0.3 ? -0.55 : 0.0);
	else if (arc >= wide - 1.0) v += lt > 0.3 ? 0.85 : (lt < -0.3 ? -0.55 : 0.0);
	return v;
}

// Lótus pequena de fogo sagrado, de pé em `foot`: a mesma do golpe (magenta, miolo claro, pontas turquesa, beira escura). 0 = nada.
int lotus(vec2 d, float tall, float sway) {
	float up = -d.y;
	if (up < 0.0 || up > tall + 1.0) return 0;
	float u = up / tall;
	float dx = d.x - sway * u * 2.0;
	float w = 3.6 * sqrt(max(1.0 - u, 0.0)) * min(1.0, up * 0.3 + 0.45);
	float side = abs(abs(dx) - 3.2 - up * 0.42);
	float w2 = up < tall * 0.52 ? 1.9 * sqrt(1.0 - up / (tall * 0.52)) : -1.0;
	if (abs(dx) < w && u <= 1.0) return abs(dx) < w * 0.42 && u < 0.5 ? 4 : (u > 0.62 ? 3 : 2);
	if (side < w2) return 3;
	if ((abs(dx) < w + 1.0 && u <= 1.0) || side < w2 + 1.0) return 1;
	return 0;
}

void fragment() {
	ivec2 ap = ivec2(floor((wpos - center) / SC_PX));
	vec2 p = vec2(ap) + 0.5;
	float r = length(p);
	float ang = atan(p.y, p.x);
	float b = sc_bayer(ap);
	float t = floor(TIME * 12.0) / 12.0;
	float edge = radius * 0.5 - 2.0;
	vec3 col;
	if (r < edge) {
		float ring;
		float fr;
		float v = pave(p, r, ang, ring, fr);
		int k = int(ring);
		bool danger = false;
		bool on_band = false;
		float side = 0.0;
		float along = 0.0;
		if (road.z > 0.0) {
			vec2 d = vec2(cos(road.x), sin(road.x));
			side = dot(p, vec2(-d.y, d.x));
			along = dot(p, d);
			on_band = abs(side) < road.y && r > road.w;
			danger = !on_band && (road.z >= 1.0 || b < road.z * 0.5);
		}
		if (on_band) {
			// A faixa do arco-íris: sete fiadas de esmalte vivo que correm, com a luz na beira de cima de cada uma.
			float q = (side + road.y) / (2.0 * road.y) * 7.0;
			int s = int(clamp(q, 0.0, 6.0));
			float run = along - t * 10.0 + float(s) * 9.0;
			float key = sc_hash(ivec2(int(floor(run / 18.0)), s), 2984);
			col = VIVID[s] * (0.88 + 0.16 * key);
			if (fract(q) < 0.12 || fract(run / 18.0) < 0.06) col = VIVID[s] * 0.52;
			else if (fract(q) < 0.26) col = mix(VIVID[s], vec3(1.0, 0.97, 0.90), 0.35);
		} else if (danger) {
			// Fora da faixa: a pedra escurece para o roxo do fogo sagrado e as lótus ficam de pé nela, poucas, devagar.
			float t6 = floor(TIME * 6.0) / 6.0;
			col = PLUM[bl_ix(v - 0.5 + (sc_noise(p / 26.0 + vec2(0.0, t6 * 0.5), 2985) - 0.5) * 1.5, b)];
			if (road.z >= 1.0) {
				vec2 cell = vec2(26.0, 22.0);
				vec2 g = floor(p / cell);
				for (int y = 0; y <= 1; y++) {
					for (int x = -1; x <= 1; x++) {
						ivec2 id = ivec2(g) + ivec2(x, y);
						float key = sc_hash(id, 2986);
						if (key < 0.52) continue;
						float k2 = sc_hash(id, 2987);
						vec2 foot = floor((vec2(id) + 0.5 + 0.6 * (vec2(k2, fract(key * 7.3)) - 0.5)) * cell);
						vec2 dd = p - foot;
						float f = mod(floor(t6 * 6.0 + key * 8.0), 4.0);
						int m = lotus(dd, 12.0 + floor(k2 * 5.0) + mod(f, 2.0), f == 1.0 ? 1.0 : (f == 3.0 ? -1.0 : 0.0));
						if (m == 0) {
							if (dd.x * dd.x / 64.0 + dd.y * dd.y / 9.0 < 1.0 && b > 0.3) col = PLUM[4]; // a luz dela no chão
							continue;
						}
						col = m == 1 ? PLUM[0] : (m == 4 ? vec3(1.0, 0.86, 0.93) : (m == 3 ? (key > 0.7 ? TURQ : MAG * 0.72) : MAG));
					}
				}
			}
		} else {
			col = SLAB[bl_ix(v, b)];
			bool born = ring + 0.5 < (1.0 - calm) * 7.0;
			bool hot = ring + 0.5 < fury * 7.0;
			col *= born ? mix(vec3(1.0), HUE[k], hot ? 0.78 : 0.52) : vec3(0.93, 0.96, 1.0);
			// O filete entre os anéis: bronze velho; aceso, a cor do anel, com um ponto de luz que corre em passos.
			if (fr < 2.0 && r >= SUN) {
				bool fire = ring + 0.5 < lit;
				if (fire) col = fr < 1.0 ? (mod(ang * r * 0.25 + t * 6.0 + ring * 3.0, 9.0) < 1.5 ? vec3(1.0, 0.96, 0.86) : VIVID[k]) : VIVID[k] * 0.62;
				else col = fr < 1.0 ? BL_GOLD[0] : (mod(ang * r, 6.0) < 3.0 ? BL_GOLD[2] : BL_GOLD[1]);
			}
			if (r < SUN) col = BL_LACQ[bl_ix(1.2 + (sc_noise(p / 4.0, 2988) - 0.5) * 1.4, b)];
			if (r >= CURB) { // meio-fio de bronze com cravos
				float q = r - CURB;
				float stud = mod(ang * r, 14.0);
				float lr = -(p.x + p.y) / r;
				col = BL_GOLD[bl_ix(2.0 + lr * 1.1 + (sc_noise(p / 5.0, 2989) - 0.5) * 0.9, b)];
				if (q < 1.5) col = BL_GOLD[0];
				else if (q < 3.0) col = BL_GOLD[lr < 0.0 ? 4 : 2];
				else if (q > 4.5 && q < 9.0 && stud < 4.0) col = BL_GOLD[stud < 1.5 && q < 7.0 ? 4 : (stud > 3.0 || q > 8.0 ? 0 : 3)];
				else if (q > 12.5) col = BL_INK;
				else if (q > 10.5) col = BL_GOLD[lr > 0.0 ? 4 : 1];
			} else if (r > 110.0) { // folhas que o vento junta: ralas no piso, mais na beira
				vec3 leaf;
				float heap = clamp((sc_noise(p / vec2(52.0, 36.0), 2990) - 0.60) * 1.1, 0.0, 0.16) + smoothstep(CURB - 52.0, CURB, r) * 0.22;
				if (fr >= 3.0 && bl_leaf(p, heap, leaf)) col = leaf * 0.94;
			}
		}
	} else {
		float south = max(p.y / r, 0.0);
		float face = floor(south * 11.0); // a espessura do piso, que só se vê do lado de cá
		float q = r - edge;
		float run = ang * r;
		if (q < face) { // testa de laca com cravos de ouro
			float stud = mod(run, 16.0);
			col = RED[bl_ix(3.2 - q * 0.36 + (sc_noise(vec2(run / 9.0, q / 2.0), 2991) - 0.5) * 0.9, b)];
			if (q < 1.0) col = RED[4];
			else if (q > face - 1.5) col = BL_INK;
			else if (stud < 3.0 && q > 2.5 && q < 5.5) col = BL_GOLD[stud < 1.5 && q < 4.5 ? 4 : 2];
		} else if (q < face + 44.0) { // telhado do andar de baixo, em gomos que descem para fora
			float qq = q - face;
			float gomo = mod(run, 10.0);
			float row = mod(qq, 9.0);
			float v = 2.7 + (gomo < 1.4 ? -2.0 : (gomo < 3.4 ? 1.2 : 0.0)) - (row < 1.2 ? 1.2 : 0.0) - qq * 0.022 - (1.0 - smoothstep(-0.2, 0.3, p.y / r)) * 0.5 + (sc_noise(p / 12.0, 2992) - 0.5) * 1.3;
			col = BL_LACQ[bl_ix(v, b)] * vec3(1.10, 1.04, 1.02);
			if (qq < 5.0) col *= 0.62;
			if (qq > 38.0) col = qq > 42.5 ? BL_INK : BL_GOLD[gomo < 1.5 ? 1 : (gomo < 5.0 ? 4 : 2)];
		} else { // mar de nuvens: fim de tarde dourado; na fase final o sol se põe e o arco-íris rodeia a torre
			float n = sc_fbm(p / vec2(130.0, 34.0) + vec2(t * 0.03, 0.0), 2993) + (sc_noise(p / vec2(15.0, 8.0) + vec2(t * 0.05, 0.0), 2994) - 0.5) * 0.18;
			int i = bl_ix((n - 0.30) * 9.0, b);
			col = mix(DAY[i], DUSK[i], fury);
			float halo = (q - face - 62.0) / 6.0;
			if (fury > 0.0 && halo >= 0.0 && halo < 7.0 && b < fury * 0.62 && mod(run + t * 8.0, 23.0) > 5.0) col = mix(col, VIVID[int(halo)], 0.6);
		}
	}
	COLOR = vec4(col, 1.0);
}
