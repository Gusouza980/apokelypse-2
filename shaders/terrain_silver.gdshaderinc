// Monte Prateado (ground_style 32 de terrain.gdshader; plano 2026-12-24-johto, J15). Chãos, rocha e faces de `sv_house`
// (tools/paint_silver.py): uma coluna por trecho (0 mata, 1 gruta, 2 encosta, 3 cume, 4 acampamento). Canal B de map_tex:
// SilverArt.zone (trecho; +8 = a parede é o vazio sobre as nuvens). Canal A: claridade das fogueiras.

#include "res://shaders/silver_snow.gdshaderinc"

int sv_zone(ivec2 t) {
	return int(texelFetch(map_tex, wrap_tile(t), 0).b * 255.0 + 0.5);
}

float sv_lamp(ivec2 t) {
	return texelFetch(map_tex, wrap_tile(t), 0).a;
}

vec3 sv_light(vec3 col, vec2 p, int z, float b) {
	vec2 q = p / 16.0 - 0.5;
	ivec2 i = ivec2(floor(q));
	vec2 f = fract(q);
	float l = mix(mix(sv_lamp(i), sv_lamp(i + ivec2(1, 0)), f.x), mix(sv_lamp(i + ivec2(0, 1)), sv_lamp(i + ivec2(1, 1)), f.x), f.y);
	l = floor(clamp(l * 5.0 + (b - 0.5) * 0.9, 0.0, 5.0)) / 5.0;
	float n = floor(sc_noise(p / vec2(86.0, 60.0), 3230) * 3.0 + (b - 0.5) * 0.6) / 2.0;
	vec3 day = z == 0 ? mix(vec3(0.74, 0.77, 0.90), vec3(0.93, 0.95, 1.0), n) : z == 1 ? mix(vec3(0.54, 0.52, 0.66), vec3(0.86, 0.84, 0.92), n)
		: z == 4 ? vec3(0.60, 0.60, 0.80) : mix(vec3(0.86, 0.84, 0.94), vec3(0.97), n);
	return col * mix(day, vec3(1.12, 0.98, 0.80), l);
}

vec3 sv_ground(ivec2 ap, ivec2 tile, ivec2 lp, float t) {
	float b = sc_bayer(ap);
	int z = sv_zone(ivec2(floor((vec2(ap) + vec2(0.0, (b - 0.5) * 12.0)) / 16.0))) & 7; // um trecho entra no outro em pontilhado
	vec3 col = sv_surface(ap, z, b);
	int here = sv_zone(tile);
	bool n = kind_at(tile + ivec2(0, -1)) == WALL && sv_zone(tile + ivec2(0, -1)) < 8;
	if (n && float(lp.y) < 6.0 + b * 4.0) col *= lp.y < 2 ? vec3(0.42, 0.40, 0.52) : vec3(0.68, 0.68, 0.80);
	if (kind_at(tile + ivec2(-1, 0)) == WALL && sv_zone(tile + ivec2(-1, 0)) < 8 && float(lp.x) < 5.0 + b * 3.0) col *= vec3(0.72, 0.72, 0.84);
	// Neve que o vento encostou no pé da rocha: esconde a quina reta do paredão.
	if (n) {
		float h = 3.0 + 9.0 * pow(sc_noise(vec2(float(ap.x) / 11.0, float(tile.y)), 3231), 2.0);
		if (float(lp.y) < h) col = float(lp.y) > h - 1.5 ? sv_cell(ap, z, 48) * 0.62 : sv_cell(ap, z, 48) * (float(lp.y) < h * 0.4 ? 1.10 : 0.94);
	}
	return sv_light(col, vec2(ap) + 0.5, here & 7, b);
}

// Copas da mata fechada: pinheiros miúdos em fileiras, com a neve na ponta.
vec3 sv_canopy(ivec2 ap, float b) {
	vec3 col = vec3(0.055, 0.095, 0.145);
	for (int r = -1; r < 2; r++) {
		int row = int(floor(float(ap.y) / 13.0)) + r;
		int off = (row & 1) * 9;
		int cx = int(floor(float(ap.x + off) / 18.0));
		vec2 c = vec2(float(cx * 18 - off) + 9.0 + floor(sc_noise(vec2(float(cx) * 3.7, float(row) * 5.1), 3240) * 5.0) - 2.0, float(row * 13 + 13));
		float d = c.y - float(ap.y);
		float tall = 20.0 + floor(sc_noise(vec2(float(cx) * 2.3, float(row) * 4.7), 3241) * 6.0);
		if (d < 0.0 || d > tall) continue;
		float dx = float(ap.x) + 0.5 - c.x;
		float w = (1.0 - d / tall) * 9.0 + 2.2 * (1.0 - fract(d / 5.5)) - 1.0;
		if (abs(dx) > w) continue;
		bool rim = abs(dx) > w - 1.0;
		col = rim ? vec3(0.045, 0.070, 0.115) : (dx < 0.0 ? vec3(0.13, 0.25, 0.28) : vec3(0.085, 0.165, 0.215));
		if (!rim && fract(d / 5.5) < 0.42 + 0.2 * b && (dx < 1.0 || d > tall - 7.0)) col = dx < 0.0 ? vec3(0.62, 0.71, 0.88) : vec3(0.42, 0.51, 0.72);
	}
	return col;
}

vec3 sv_wall(ivec2 ap, ivec2 tile, ivec2 lp, float t) {
	float b = sc_bayer(ap);
	int zone = sv_zone(tile);
	bool w = kind_at(tile + ivec2(-1, 0)) == WALL, e = kind_at(tile + ivec2(1, 0)) == WALL;
	if (zone >= 8) { // o vazio: beira de neve, a rocha que cai e as nuvens
		int down = 99;
		for (int k = 0; k < 2; k++) {
			if (kind_at(tile + ivec2(0, -k - 1)) != WALL) {
				down = lp.y + 16 * k;
				break;
			}
		}
		vec3 sky = sv_sky(vec2(ap), t, zone == 11 ? 1.0 : 0.0, b);
		float cut = 20.0 + 9.0 * sc_noise(vec2(float(ap.x) / 9.0, 0.0), 3250);
		int side = min(w ? 99 : lp.x, e ? 99 : 15 - lp.x);
		int up = kind_at(tile + ivec2(0, 1)) == WALL ? 99 : 15 - lp.y;
		if (down < 3) return down == 2 ? SV_INK : sv_cell(ap, zone & 7, 48) * (down == 0 ? 0.92 : 0.70);
		if (float(down) < cut) {
			vec3 rock = texelFetch(sv_house, ivec2((zone & 7) * 128 + (ap.x & 127), 12 + down), 0).rgb;
			return float(down) > cut - 9.0 && b < (float(down) - cut + 9.0) / 9.0 ? sky : rock * (1.05 - float(down) * 0.014);
		}
		int lip = min(side, up);
		if (lip < 4) return lip == 3 ? SV_INK : sv_cell(ap, zone & 7, 48) * (lip == 0 ? 1.0 : 0.76);
		if (lip < 9 && b > float(lip - 4) / 6.0) return sv_cell(ap, zone & 7, 176) * 0.8;
		return sky;
	}
	int up = 99;
	for (int k = 0; k < 3; k++) {
		if (kind_at(tile + ivec2(0, k + 1)) != WALL) {
			up = 15 - lp.y + 16 * k;
			break;
		}
	}
	int side = min(w ? 99 : lp.x, e ? 99 : 15 - lp.x);
	if (up < 48 && side < 5) { // quina: neve encostada embaixo, risco de tinta em cima
		float h = 6.0 + 14.0 * sc_noise(vec2(float(ap.x) / 4.0, float(tile.y)), 3233) - float(side) * 3.0;
		if (float(up) < h) return sv_light(sv_cell(ap, zone, 48) * (float(up) > h - 2.0 ? 1.0 : 0.82), vec2(ap) + 0.5, zone, b);
		if (float(side) < 1.0 + 3.0 * step(0.62, sc_noise(vec2(float(up) / 5.0, float(tile.x)), 3234))) return SV_INK;
	}
	if (up < 48) return sv_light(texelFetch(sv_house, ivec2(zone * 128 + (ap.x & 127), 47 - up), 0).rgb, vec2(ap) + vec2(0.5, float(up) * 0.7), zone, b);
	bool n = kind_at(tile + ivec2(0, -1)) == WALL;
	int edge = min(min(n ? 99 : lp.y, w ? 99 : lp.x), e ? 99 : 15 - lp.x);
	if (zone == 0) return edge < 2 ? SV_INK : sv_canopy(ap, b);
	if (edge < 1) return SV_INK;
	if (zone == 1) {
		vec2 q = vec2(ap) + 0.5;
		float h = sc_noise(q / vec2(19.0, 14.0), 3251) * 0.65 + sc_noise(q / 6.0, 3252) * 0.35;
		float above = sc_noise((q - vec2(0.0, 2.0)) / vec2(19.0, 14.0), 3251) * 0.65 + sc_noise((q - vec2(0.0, 2.0)) / 6.0, 3252) * 0.35;
		int s0 = int(floor(h * 5.0 + (b - 0.5) * 0.5)), s1 = int(floor(above * 5.0 + (b - 0.5) * 0.5));
		vec3 top = mix(vec3(0.060, 0.055, 0.105), vec3(0.150, 0.140, 0.215), clamp(float(s0) / 4.0, 0.0, 1.0));
		return edge < 3 ? vec3(0.45, 0.43, 0.53) : s0 > s1 ? top * 1.45 : top;
	}
	// Por cima da rocha: neve com lajes à mostra.
	vec2 q = vec2(ap) + 0.5;
	float h = sc_fbm(q / vec2(30.0, 17.0), 3253);
	vec3 top = h > 0.56 ? (h < 0.585 ? SV_INK : sv_cell(ap, zone, 176)) : sv_cell(ap, zone, 48);
	return sv_light(top, q, zone, b) * (edge < 3 ? 1.05 : 0.74);
}
