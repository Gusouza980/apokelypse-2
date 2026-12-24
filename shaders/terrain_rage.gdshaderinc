// Lago da Fúria (ground_style 27 de terrain.gdshader; plano 2026-12-24-johto, J10). O chão tem altura (canal B de map_tex, a mesma
// de RageLayout) e a água tem um nível só, `rg_level`: abaixo dele é água; até RG_WADE é raso (areia à vista, dá pé), mais que isso
// é funda (escura, com ondas). Antes de cada mudança, `rg_tell` (0 a 1) desenha até onde ela vai (`rg_next`): linha de traços em
// marcha, e hachura no que vai alagar ou setas de areia no que vai secar. Canal A: cais (1 deitado, 2 em pé, 3 patamar).
// f_moss: capim e lama, 5 tons. f_litter: areia, 4 tons.

#include "res://shaders/rage_common.gdshaderinc"

float rg_h(vec2 p) {
	vec2 q = p / 16.0 - 0.5;
	ivec2 i = ivec2(floor(q));
	vec2 f = fract(q);
	return mix(mix(texelFetch(map_tex, wrap_tile(i), 0).b, texelFetch(map_tex, wrap_tile(i + ivec2(1, 0)), 0).b, f.x),
		mix(texelFetch(map_tex, wrap_tile(i + ivec2(0, 1)), 0).b, texelFetch(map_tex, wrap_tile(i + ivec2(1, 1)), 0).b, f.x), f.y);
}

int rg_dock(ivec2 t) {
	return int(texelFetch(map_tex, wrap_tile(t), 0).a * 255.0 + 0.5);
}

// Tábuas do cais: 5 px cada, atravessadas no rumo dele, com vão escuro, pregos e uma ou outra gasta.
vec3 rg_plank(ivec2 ap, ivec2 tile, ivec2 lp, int way, float b) {
	bool up = way == 2;
	int a = up ? ap.y : ap.x; // ao longo do cais
	int c = up ? ap.x : ap.y;
	int row = a >= 0 ? a / 5 : (a - 4) / 5;
	int in_row = a - row * 5;
	float key = sc_hash(ivec2(row, up ? 3 : 7), 2700);
	float v = 2.2 + (key - 0.5) * 1.8 + (sc_noise(vec2(float(c) / 9.0, float(row) * 3.1), 2701) - 0.5) * 1.7;
	if (in_row == 0) v = 0.0;
	else if (in_row == 1) v += 0.7;
	if (in_row == 3 && (up ? (lp.x == 3 || lp.x == 12) : (lp.y == 3 || lp.y == 12)) && key > 0.3) v = 0.4;
	if (sc_noise(vec2(ap) / vec2(7.0, 4.0), 2702) > 0.78) v -= 0.9; // molhado
	return RG_WOOD[int(clamp(floor(v + (b - 0.5) * 0.5), 0.0, 4.0))];
}

// Mata fechada em volta do lago: pinheiros em fileiras, a de baixo na frente. Os da beira são novos e baixos e passam por cima do
// chão em volta (até 1,5 tile), para a mata não acabar em degraus. Falso onde não há árvore.
bool rg_tree(ivec2 ap, float t, out vec3 col) {
	vec2 p = vec2(ap) + 0.5;
	float b = sc_bayer(ap);
	int first = int(floor(p.y / 11.0));
	for (int k = 4; k >= 0; k--) {
		int row = first + k;
		float odd = mod(float(row), 2.0) * 8.0;
		for (int s = 0; s < 2; s++) {
			float cx = floor((p.x + odd - (s == 0 ? 0.0 : 8.0)) / 16.0) + (s == 0 ? 0.0 : 1.0);
			ivec2 id = ivec2(int(cx), row);
			float key = sc_hash(id, 2740);
			vec2 foot = vec2(cx * 16.0 - odd + 8.0 + (key - 0.5) * 6.0, float(row) * 11.0 + sc_hash(id, 2741) * 6.0);
			float up = foot.y - p.y;
			if (up < 0.0 || up > 47.0) continue;
			if (kind_at(ivec2(floor(foot / 16.0))) != WALL) continue;
			float tall = kind_at(ivec2(floor((foot - vec2(0.0, 24.0)) / 16.0))) == WALL ? 34.0 + key * 13.0 : 17.0 + key * 8.0;
			if (up > tall) continue;
			float sway = round(sin(t * 1.3 + key * 6.3) * up / tall * 1.4);
			float dx = p.x - foot.x - sway;
			if (up < 5.0) {
				if (abs(dx) < 2.0) {
					col = dx < -0.5 ? RG_WOOD[2] : RG_WOOD[0];
					return true;
				}
				continue;
			}
			float tier = fract((up - 5.0) / 8.0);
			float half_w = (1.0 - (up - 5.0) / (tall - 5.0)) * 9.0 + (1.0 - tier) * 3.6;
			half_w += (sc_hash(ivec2(int(p.y), id.x * 7 + row), 2742) - 0.5) * 2.0;
			if (abs(dx) > half_w) continue;
			float v = 2.2 - dx / max(2.0, half_w) * 1.1 - (tier < 0.24 ? 1.6 : 0.0) + (tier > 0.78 ? 0.8 : 0.0) + (key - 0.5) * 1.1;
			col = RG_PINE[int(clamp(floor(v + (b - 0.5) * 0.8), 0.0, 4.0))];
			return true;
		}
	}
	return false;
}

vec3 rg_ground(ivec2 ap, ivec2 tile, ivec2 lp, float t) {
	if (kind_at(tile + ivec2(0, 1)) == WALL || kind_at(tile + ivec2(0, 2)) == WALL || kind_at(tile + ivec2(1, 0)) == WALL || kind_at(tile - ivec2(1, 0)) == WALL || kind_at(tile + ivec2(1, 1)) == WALL || kind_at(tile + ivec2(-1, 1)) == WALL) {
		vec3 tree;
		if (rg_tree(ap, t, tree)) return tree;
	}
	vec2 p = vec2(ap) + 0.5;
	float b = sc_bayer(ap);
	int way = rg_dock(tile);
	float h = rg_h(p);
	if (way > 0) {
		bool s = rg_dock(tile + ivec2(0, 1)) == 0;
		bool n = rg_dock(tile + ivec2(0, -1)) == 0;
		bool w = rg_dock(tile + ivec2(-1, 0)) == 0;
		bool e = rg_dock(tile + ivec2(1, 0)) == 0;
		int edge = min(min(n ? lp.y : 99, w ? lp.x : 99), min(e ? 15 - lp.x : 99, s ? 15 - lp.y : 99));
		vec3 col = rg_plank(ap, tile, lp, way == 3 ? 1 : way, b);
		if (edge == 0) col = RG_INK;
		else if (edge < 3) col = RG_WOOD[edge == 1 ? 4 : 2]; // viga da beira
		// Estacas nas quinas e a cada 3 tiles, com a cinta clara.
		bool post = ((n && lp.y < 5) || (s && lp.y > 10) || (w && lp.x < 5) || (e && lp.x > 10));
		int along = way == 2 ? tile.y : tile.x;
		if (post && (((n || s) && (w || e)) || ((along % 3 + 3) % 3 == 0 && (way == 2 ? lp.y : lp.x) < 5))) {
			ivec2 q = ivec2(w || (n || s) && way != 2 ? min(lp.x, 4) : (e ? lp.x - 11 : lp.x), n ? lp.y : (s ? lp.y - 11 : lp.y % 5));
			col = RG_WOOD[q.x == 0 || q.y == 4 ? 0 : (q.x < 3 && q.y < 3 ? 4 : 2)];
		}
		if (rg_drop(p, t, 21.0, 2721) > 0.5) col *= 1.25;
		return col;
	}
	bool under = h < rg_level;
	vec3 col = !under || rg_level - h < RG_WADE ? rg_land(p, ap, h, b, t) : vec3(0.0);
	if (under) col = rg_water(p, ap, h, b, t, col * 0.72);
	else if (h < rg_level + 0.022) col *= 0.74; // areia encharcada na beira
	if (rg_dock(tile + ivec2(0, -1)) > 0) { // debaixo do cais: sombra e estacas
		int along = (tile.x % 3 + 3) % 3;
		if (along == 0 && lp.x < 5 && lp.y < 9 && lp.x > 0) col = RG_WOOD[lp.x == 1 ? 3 : 1];
		else if (lp.y < 6) col *= 0.55;
		else if (lp.y < 8 && b > 0.5) col *= 0.7;
	}
	if (rg_tell > 0.0) {
		col = rg_mark(col, p, h, vec2(rg_h(p + vec2(2.0, 0.0)) - h, rg_h(p + vec2(0.0, 2.0)) - h) * 0.5, t);
	}
	return col;
}

vec3 rg_wood(ivec2 ap, ivec2 tile, ivec2 lp, float t) {
	vec3 col;
	if (rg_tree(ap, t, col)) return col;
	vec2 p = vec2(ap) + 0.5;
	// Chão da mata, escuro.
	float n = sc_noise(p / vec2(6.0, 3.0), 2743);
	return n > 0.62 ? RG_PINE[2] : (n > 0.4 ? RG_PINE[1] : RG_PINE[0]);
}
