// Ginásio de Goldenrod (ground_style 22 de terrain.gdshader; plano 2026-12-24-johto, J5): a galeria da cidade. Pisos, fachadas,
// pilares, quiosques e vitrines vêm de `gold_shop` (tools/paint_goldenrod.py, paint_shop); aqui se escolhe o pedaço, se acende o
// néon (alfa 220 na folha) e se faz o reflexo das lojas no piso encerado.
// Canal B de map_tex: GoldenrodArt.zone. Canal A: claridade do néon (GoldenrodArt.light), lida entre tiles.

uniform sampler2D gold_shop : source_color, filter_nearest, repeat_disable;
uniform vec4 gold_ball[2]; // bola rolando: centro (px de arte), raio da luz e força
uniform float gold_rush = 0.0; // virada: as luzes da galeria caem e o néon pisca

const ivec2 GD_KIOSK[4] = ivec2[4](ivec2(-48, -336), ivec2(-512, -32), ivec2(416, -32), ivec2(-48, 288)); // GoldenrodLayout.KIOSKS × 16
const ivec2 GD_CASE[4] = ivec2[4](ivec2(-400, -320), ivec2(336, -320), ivec2(-400, 272), ivec2(336, 272)); // CASES × 16
const vec3 GD_INK = vec3(0.133, 0.063, 0.122);

float gd_lamp(ivec2 t) {
	return texelFetch(map_tex, wrap_tile(t), 0).a;
}

int gd_zone(ivec2 t) {
	return int(texelFetch(map_tex, wrap_tile(t), 0).b * 255.0 + 0.5);
}

vec3 gd_lit(vec3 col, vec2 p, float b) {
	vec2 q = p / 16.0 - 0.5;
	ivec2 i = ivec2(floor(q));
	vec2 f = fract(q);
	float l = mix(mix(gd_lamp(i), gd_lamp(i + ivec2(1, 0)), f.x), mix(gd_lamp(i + ivec2(0, 1)), gd_lamp(i + ivec2(1, 1)), f.x), f.y);
	l = floor(clamp(l * 5.0 + (b - 0.5) * 0.9, 0.0, 5.0)) / 5.0;
	vec3 low = mix(vec3(0.96, 0.88, 1.0), vec3(0.62, 0.54, 0.84), gold_rush);
	return col * mix(low, vec3(1.26, 1.10, 1.18), l);
}

// Um pixel da folha; o néon volta com `w` = 1 e já piscando.
vec4 gd_tex(ivec2 q, float seed, float t) {
	vec4 c = texelFetch(gold_shop, q, 0);
	if (c.a < 0.8 || c.a > 0.95) return vec4(c.rgb, 0.0);
	float beat = sc_hash(ivec2(int(seed), int(floor(t * 7.0))), 2301);
	bool off = beat < mix(0.03, 0.42, gold_rush);
	return vec4(off ? c.rgb * 0.42 : c.rgb * 1.10, 1.0);
}

// Frente de parede, `up` px acima do pé, com o código de GoldenrodArt.zone.
vec4 gd_face(int x, ivec2 foot, int up, float t) {
	int code = gd_zone(foot);
	if (code < 8) return gd_tex(ivec2(code * 64 + (x & 63), ((x >> 6) & 1) * 32 + 31 - min(up, 31)), float(x >> 5), t);
	if (code == 8) return gd_tex(ivec2(x & 31, 111 - up), float(x >> 5), t);
	int y = foot.y * 16;
	for (int i = 0; i < 4; i++) {
		ivec2 at = code == 9 ? GD_KIOSK[i] : GD_CASE[i];
		int wide = code == 9 ? 96 : 64;
		int lx = x - at.x;
		if (lx < 0 || lx >= wide || y < at.y || y >= at.y + 48) continue;
		return gd_tex(ivec2((code == 9 ? 32 + (i & 1) * 96 : 224 + (code - 10) * 64) + lx, 111 - up), float(i + lx / 24), t);
	}
	return vec4(GD_INK, 0.0);
}

vec3 gd_floor(ivec2 ap, ivec2 tile, ivec2 lp, float t) {
	float b = sc_bayer(ap);
	vec2 p = vec2(ap) + 0.5;
	int zone = gd_zone(tile);
	vec3 col;
	if (zone == 8) { // o que sobrou da vitrine
		col = f_moss[1];
		for (int i = 0; i < 4; i++) {
			ivec2 l = ap - GD_CASE[i];
			if (l.x >= 0 && l.y >= 0 && l.x < 64 && l.y < 48) col = texelFetch(gold_shop, ivec2(352, 64) + l, 0).rgb;
		}
	} else {
		col = texelFetch(gold_shop, ivec2(zone * 64 + (ap.x & 63), 112 + (ap.y & 63)), 0).rgb;
		// Filete de latão onde um piso encontra o outro.
		int w = gd_zone(tile + ivec2(-1, 0)), n = gd_zone(tile + ivec2(0, -1));
		bool edge_x = lp.x < 3 && w != zone && w < 8 && kind_at(tile + ivec2(-1, 0)) != WALL;
		bool edge_y = lp.y < 3 && n != zone && n < 8 && kind_at(tile + ivec2(0, -1)) != WALL;
		if (edge_x || edge_y) {
			int e = edge_x ? lp.x : lp.y;
			if (edge_x && edge_y) e = min(lp.x, lp.y);
			col = e == 1 ? f_litter[2] : f_moss[0];
		}
	}
	// A estrela do átrio: mosaico em roda, com a bússola da cidade.
	float r = length(p);
	if (r < 84.0) {
		float a = atan(p.y, p.x);
		float seg = floor((a / 6.2831853 + 0.5) * 24.0);
		if (r > 82.0 || (r > 66.0 && r < 68.0)) col = f_moss[0];
		else if (r > 68.0) col = mod(seg, 2.0) < 1.0 ? f_litter[1] * 0.92 : f_moss[3];
		else {
			// Estrela de cinco pontas, uma para o norte: distância à reta entre a ponta (60) e o vale (25).
			float k = mod(a + 1.5707963 + 0.6283185, 1.2566371) - 0.6283185;
			vec2 q = r * vec2(cos(k), sin(abs(k)));
			float d = -(-39.8 * q.y - 14.7 * (q.x - 60.0)) / 42.4;
			col = d < 0.0 ? f_litter[k < 0.0 ? 2 : 1] : f_moss[2];
			if (abs(d) < 1.2) col = f_moss[0];
			if (d > 1.2 && d < 3.0) col = f_moss[1];
			if (r < 11.0) col = r > 9.5 ? f_moss[0] : f_litter[3];
		}
		if (abs(fract((a / 6.2831853 + 0.5) * 24.0) - 0.5) > 0.485 && r > 68.0) col = f_moss[0];
	}
	// Piso encerado: a fachada de cima aparece espelhada e some em dois tiles.
	int deep = -1;
	ivec2 foot = tile + ivec2(0, -1);
	if (kind_at(foot) == WALL) deep = lp.y;
	else if (kind_at(foot + ivec2(0, -1)) == WALL) { foot.y -= 1; deep = lp.y + 16; }
	float wax = zone == 3 || zone == 1 || zone == 6 ? 0.30 : 0.62; // carpete, tapete e lona quase não espelham
	bool glare = false;
	if (deep >= 0 && zone != 8) {
		vec4 s = gd_face(ap.x + int(sin(float(ap.y) * 0.8) * 1.2), foot, deep, t);
		float fade = wax * (1.0 - float(deep) / 32.0);
		glare = s.w > 0.5;
		if (b < fade * (glare ? 1.5 : 1.0)) col = mix(col, s.rgb, glare ? 0.62 : 0.42);
		if (float(deep) < 5.0 + b * 3.0) col *= deep < 2 ? 0.46 : 0.70;
	}
	if (kind_at(tile + ivec2(-1, 0)) == WALL && float(lp.x) < 4.0 + b * 3.0) col *= 0.72;
	col = gd_lit(col, p, b);
	// A bola acende o piso por onde passa, tile a tile.
	for (int i = 0; i < 2; i++) {
		vec4 g = gold_ball[i];
		if (g.w <= 0.0) continue;
		vec2 c = (floor(p / 8.0) + 0.5) * 8.0;
		float d = length(c - g.xy) / g.z;
		if (d < 1.0 && sc_hash(ivec2(floor(p / 8.0)), 2302) > d * 0.8) {
			ivec2 q = ap & ivec2(7);
			bool rim = q.x == 0 || q.y == 0;
			col = rim ? col * 0.8 : mix(col, vec3(1.0, 0.62, 0.84), 0.34 * g.w * (1.0 - d * 0.6));
		}
	}
	return col;
}

vec3 gd_wall(ivec2 ap, ivec2 tile, ivec2 lp, float t) {
	vec2 p = vec2(ap) + 0.5;
	float b = sc_bayer(ap);
	int up = 99;
	ivec2 foot = tile;
	for (int k = 0; k < 3; k++) {
		if (kind_at(tile + ivec2(0, k + 1)) != WALL) {
			up = 15 - lp.y + 16 * k;
			foot.y += k;
			break;
		}
	}
	int code = gd_zone(foot);
	if (up < 32 || (up < 48 && code >= 8)) {
		vec4 s = gd_face(ap.x, foot, up, t);
		if (s.w > 0.5) return s.rgb;
		return gd_lit(s.rgb, p + vec2(0.0, float(up) * 0.7), b);
	}
	// Laje do andar de cima: penumbra, beira cor-de-rosa e claraboias que deixam passar a noite.
	bool n = kind_at(tile + ivec2(0, -1)) == WALL, w = kind_at(tile + ivec2(-1, 0)) == WALL, e = kind_at(tile + ivec2(1, 0)) == WALL;
	int edge = min(min(n ? 99 : lp.y, w ? 99 : lp.x), min(e ? 99 : 15 - lp.x, up - 32));
	if (edge < 1) return GD_INK;
	if (edge < 3) return f_moss[4] * 0.92;
	if (edge < 4) return f_moss[0];
	vec2 q = mod(p, 64.0);
	ivec2 cell = ivec2(floor(p / 64.0));
	if (up > 98 && q.x > 10.0 && q.x < 54.0 && q.y > 10.0 && q.y < 40.0 && sc_hash(cell, 2303) < 0.55) {
		vec2 g = mod(q - 10.0, 11.0);
		if (g.x < 1.0 || g.y < 1.0) return f_moss[1] * 0.7;
		return mix(vec3(0.10, 0.09, 0.24), vec3(0.23, 0.17, 0.42), step(0.5, b) * step(q.y, 22.0));
	}
	float v = 0.6 + (mod(p.x, 16.0) < 1.0 || mod(p.y, 16.0) < 1.0 ? -0.6 : 0.0) + (sc_hash(ap >> 1, 2304) - 0.5) * 0.5;
	return f_moss[v > 0.5 ? 1 : 0] * vec3(0.80, 0.72, 0.95);
}
