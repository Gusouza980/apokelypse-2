// Ginásio de Blackthorn (ground_style 29 de terrain.gdshader; plano 2026-12-24-johto, J12): a Toca dos Dragões. Pisos e faces vêm de
// `bt_house` (tools/paint_blackthorn.py, paint_house): lajes em escama no templo, mosaico no santuário, e um piso por sala. As bacias
// são as contas de BlackthornLayout (pool e depth), em px de arte: meio-fio de pedra com friso, a face de dentro à vista ao norte e o
// que há nelas (blackthorn_liquid.gdshaderinc). Canal B de map_tex: BlackthornArt.zone. Canal A: claridade das lanternas.

#include "res://shaders/blackthorn_liquid.gdshaderinc"

uniform sampler2D bt_house : source_color, filter_nearest, repeat_disable;
uniform vec4 bt_state[8];

vec3 bt_cell(ivec2 q, int col) {
	return texelFetch(bt_house, ivec2(col * 64 + (q.x & 63), 48 + (q.y & 63)), 0).rgb;
}

float bt_lamp(ivec2 t) {
	return texelFetch(map_tex, wrap_tile(t), 0).a;
}

int bt_zone(ivec2 t) {
	return int(texelFetch(map_tex, wrap_tile(t), 0).b * 255.0 + 0.5);
}

vec3 bt_lit(vec3 col, vec2 p, float b) {
	vec2 q = p / 16.0 - 0.5;
	ivec2 i = ivec2(floor(q));
	vec2 f = fract(q);
	float l = mix(mix(bt_lamp(i), bt_lamp(i + ivec2(1, 0)), f.x), mix(bt_lamp(i + ivec2(0, 1)), bt_lamp(i + ivec2(1, 1)), f.x), f.y);
	l = floor(clamp(l * 5.0 + (b - 0.5) * 0.9, 0.0, 5.0)) / 5.0;
	return col * mix(vec3(0.90, 0.88, 0.99), vec3(1.16, 1.18, 1.08), l);
}

// Px de arte da beira para dentro da bacia mais perto (o par de BlackthornLayout.depth).
float bt_depth(vec2 p) {
	vec2 q = abs(p);
	float r = length(vec2(q.x, q.y * 1.15));
	float ring = min(min(256.0 - r, r - 144.0), min(q.x, q.y) - 40.0);
	vec2 d = q - vec2(480.0, 310.0);
	vec2 k = abs(d) - vec2(85.0, 55.0);
	float box = 45.0 - length(max(k, 0.0)) - min(max(k.x, k.y), 0.0);
	float isle = length(d) - 46.0;
	float spit = d.x < 0.0 ? abs(d.y) - 21.0 : 1e6;
	return max(ring, min(box, min(isle, spit)));
}

int bt_which(vec2 p) {
	vec2 q = abs(p);
	return (p.x < 0.0 ? 1 : 0) + (p.y < 0.0 ? 2 : 0) + (length(vec2(q.x, q.y * 1.15)) < 256.0 ? 0 : 4);
}

vec3 bt_ground(ivec2 ap, ivec2 tile, ivec2 lp, float t) {
	float b = sc_bayer(ap);
	vec2 p = vec2(ap) + 0.5;
	float dep = bt_depth(p);
	if (dep > 0.0) {
		vec4 st = bt_state[bt_which(p)];
		// A face de dentro do meio-fio, à vista na beira do norte: a bacia é mais baixa que o piso.
		float up = bt_depth(p - vec2(0.0, 7.0));
		if (up <= 0.0) {
			vec3 face = bt_cell(ap, 6) * (up > -2.0 ? 0.42 : 0.62);
			bool hot = st.x < 0.5 && st.z <= 0.0;
			if (up > -3.0 && b < 0.5) face = hot ? vec3(0.66, 0.20, 0.17) : face;
			return face;
		}
		return bt_pool(ap, min(dep, max(up, 0.0)), st, t, b);
	}
	int zone = bt_zone(tile);
	float r = length(vec2(p.x, p.y * 1.15));
	vec3 col = r < 128.0 ? bt_cell(ap, 1) : bt_cell(ap, zone);
	if (r < 134.0 && r > 126.0) { // aro do santuário: marfim entre dois fios
		float d = r - 126.0;
		col = d < 1.2 || d > 6.8 ? BT_INK : (d < 2.6 ? vec3(0.94, 0.89, 0.77) : vec3(0.82, 0.74, 0.61) * (0.9 + 0.14 * b));
		if (d > 3.0 && d < 5.6 && fract(atan(p.y * 1.15, p.x) * 15.28) < 0.34) col = vec3(0.23, 0.56, 0.49);
	}
	// Soleira de marfim onde uma sala encontra a outra.
	if (lp.y < 3 && bt_zone(tile + ivec2(0, -1)) != zone && kind_at(tile + ivec2(0, -1)) != WALL) col = lp.y == 1 ? vec3(0.82, 0.74, 0.61) : BT_INK;
	if (lp.x < 3 && bt_zone(tile + ivec2(-1, 0)) != zone && kind_at(tile + ivec2(-1, 0)) != WALL) col = lp.x == 1 ? vec3(0.82, 0.74, 0.61) : BT_INK;
	if (dep > -9.0) { // meio-fio: pedra clara em blocos, com fio de sombra por fora
		float d = -dep;
		vec2 q = abs(p);
		float along = min(q.x, q.y) - 40.0 < 9.0 && dep > -9.0 && length(vec2(q.x, q.y * 1.15)) < 262.0 && r > 144.0 && min(q.x, q.y) < 41.0 ? (q.x < q.y ? p.y : p.x) : atan(p.y, p.x) * length(p);
		col = bt_cell(ap, 6) * (d < 1.5 ? 1.12 : 0.94);
		if (d > 8.0) col = BT_INK;
		else if (d > 7.0) col *= 0.7;
		else if (mod(floor(along), 18.0) < 1.0) col *= 0.5;
	} else {
		// O que há na bacia clareia a laje em volta, em três degraus de pontilhado.
		if (dep > -26.0) {
			vec4 st = bt_state[bt_which(p)];
			float k = (26.0 + dep) / 17.0 * (st.z > 0.0 ? 0.0 : 1.0);
			k = floor(k * 3.0 + b * 0.99) / 3.0;
			col *= mix(vec3(1.0), st.x < 0.5 ? vec3(1.24, 0.90, 0.80) : vec3(0.80, 1.08, 1.14), clamp(k, 0.0, 1.0));
		}
		// Desgaste: caminho pisado mais claro, manchas de fuligem.
		float n = sc_noise(p / vec2(25.0, 17.0), 2961);
		if (n > 0.70 + b * 0.10) col *= 0.84;
	}
	if (kind_at(tile + ivec2(0, -1)) == WALL && float(lp.y) < 6.0 + b * 4.0) col *= lp.y < 2 ? 0.44 : 0.68;
	if (kind_at(tile + ivec2(-1, 0)) == WALL && float(lp.x) < 5.0 + b * 3.0) col *= 0.70;
	if (kind_at(tile + ivec2(0, 1)) == WALL && lp.y > 13) col *= 0.8;
	return bt_lit(col, p, b);
}

vec3 bt_wall(ivec2 ap, ivec2 tile, ivec2 lp, float t) {
	float b = sc_bayer(ap);
	int up = 99;
	for (int k = 0; k < 3; k++) {
		if (kind_at(tile + ivec2(0, k + 1)) != WALL) {
			up = 15 - lp.y + 16 * k;
			break;
		}
	}
	if (up < 48) {
		int face = bt_zone(tile);
		int x = ap.x;
		if (face == 7) x = ap.x < 0 ? ap.x + 288 : ap.x - 224; // a cara do dragão, no meio do maciço
		return bt_lit(texelFetch(bt_house, ivec2(face * 64 + (x & 63), 47 - up), 0).rgb, vec2(ap) + vec2(0.5, float(up) * 0.7), b);
	}
	// Por cima: a rocha da toca, em degraus escuros, com a quina clara. Fora do salão, some no breu.
	bool n = kind_at(tile + ivec2(0, -1)) == WALL, w = kind_at(tile + ivec2(-1, 0)) == WALL, e = kind_at(tile + ivec2(1, 0)) == WALL;
	int edge = min(min(n ? 99 : lp.y, w ? 99 : lp.x), min(e ? 99 : 15 - lp.x, up - 48));
	if (edge < 1) return BT_INK;
	if (edge < 3) return edge == 1 ? vec3(0.588, 0.549, 0.627) : vec3(0.322, 0.275, 0.392);
	vec2 q = vec2(ap) + 0.5;
	float h = sc_noise(q / vec2(19.0, 14.0), 2971) * 0.65 + sc_noise(q / 6.0, 2972) * 0.35;
	int st = int(floor(h * 5.0 + (b - 0.5) * 0.5));
	vec3 top = mix(vec3(0.082, 0.063, 0.129), vec3(0.176, 0.145, 0.247), clamp(float(st) / 4.0, 0.0, 1.0));
	float above = sc_noise((q - vec2(0.0, 2.0)) / vec2(19.0, 14.0), 2971) * 0.65 + sc_noise((q - vec2(0.0, 2.0)) / 6.0, 2972) * 0.35;
	if (st > int(floor(above * 5.0 + (b - 0.5) * 0.5))) top *= 1.3;
	return top;
}
