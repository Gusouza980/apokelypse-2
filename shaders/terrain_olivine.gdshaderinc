// Ginásio de Olivine (ground_style 26 de terrain.gdshader; plano 2026-12-24-johto, J9): a sala da lanterna do farol. Faces e pisos vêm
// de `oliv_house` (tools/paint_olivine.py, paint_house); o vazado das janelas é o céu e o mar de noite. Fora do salão, o passadiço de
// ferro com a grade e, embaixo, o mar com o rastro da lua. Canal B de map_tex: OlivineArt.zone. Canal A: claridade dos lampiões.
// A luz do farol não é daqui (OlivineBeamView): nada de laço de fachos por pixel.

uniform sampler2D oliv_house : source_color, filter_nearest, repeat_disable;
uniform sampler2D oliv_rose : source_color, filter_nearest, repeat_disable;
uniform float oliv_dark = 0.0; // virada: a lanterna apagada

const vec3 OL_INK = vec3(0.055, 0.071, 0.149);
const vec2 OL_HALF = vec2(704.0, 512.0); // meio salão, em px de arte

vec3 ol_cell(ivec2 q, int col) {
	return texelFetch(oliv_house, ivec2(col * 64 + (q.x & 63), 48 + (q.y & 63)), 0).rgb;
}

float ol_lamp(ivec2 t) {
	return texelFetch(map_tex, wrap_tile(t), 0).a;
}

int ol_zone(ivec2 t) {
	return int(texelFetch(map_tex, wrap_tile(t), 0).b * 255.0 + 0.5);
}

vec3 ol_lit(vec3 col, vec2 p, float b) {
	vec2 q = p / 16.0 - 0.5;
	ivec2 i = ivec2(floor(q));
	vec2 f = fract(q);
	float l = mix(mix(ol_lamp(i), ol_lamp(i + ivec2(1, 0)), f.x), mix(ol_lamp(i + ivec2(0, 1)), ol_lamp(i + ivec2(1, 1)), f.x), f.y);
	l *= 1.0 - oliv_dark * smoothstep(400.0, 120.0, length(p)) * 0.8;
	l = floor(clamp(l * 5.0 + (b - 0.5) * 0.9, 0.0, 5.0)) / 5.0;
	return col * mix(vec3(0.66, 0.72, 0.96) * (1.0 - oliv_dark * 0.14), vec3(1.20, 1.08, 0.88), l);
}

// O mar visto do alto: cristas que andam aos poucos e o rastro da lua, a leste.
vec3 ol_sea(ivec2 ap, float t) {
	int step_ = int(floor(t * 3.0));
	vec3 col = ol_cell(ap + ivec2(step_, step_ / 3), 11);
	float x = abs(float(ap.x) - 330.0 - float(ap.y) * 0.18 - sc_noise(vec2(float(ap.y) / 9.0, floor(t * 2.0) * 0.4), 2601) * 26.0);
	if (x < 46.0 && sc_hash(ivec2(ap.x >> 3, (ap.y >> 1) + step_ / 4), 2602) > 0.62 + x / 130.0) col = mix(col, vec3(0.80, 0.90, 0.90), 0.62);
	return col;
}

vec3 ol_outside(ivec2 ap, float t) {
	vec2 q = abs(vec2(ap) + 0.5) - OL_HALF;
	float d = max(q.x, q.y);
	if (d < 26.0) { // passadiço, com a mureta de latão na beira
		if (d < 2.0) return OL_INK;
		if (d < 22.0) return ol_cell(ap, 12) * (d < 8.0 ? 0.6 : 0.9);
		return d < 23.0 ? OL_INK : (d < 25.0 ? vec3(0.77, 0.53, 0.20) : vec3(0.29, 0.17, 0.13));
	}
	float along = q.x > q.y ? float(ap.y) : float(ap.x);
	vec3 col = ol_sea(ap, t);
	if (d < 38.0) { // balaústres e a sombra deles no vazio
		int m = int(mod(along, 14.0));
		if (d < 34.0 && m < 3) return m == 1 ? vec3(0.93, 0.76, 0.35) : vec3(0.45, 0.29, 0.16);
		if (d > 34.0 && d < 37.0) return d < 35.0 ? vec3(0.93, 0.76, 0.35) : vec3(0.54, 0.32, 0.16);
		return col * 0.55;
	}
	return col;
}

vec3 ol_floor(ivec2 ap, ivec2 tile, ivec2 lp, float t) {
	float b = sc_bayer(ap);
	vec2 p = vec2(ap) + 0.5;
	int zone = ol_zone(tile);
	vec3 col = ol_cell(ap, zone);
	ivec2 r = ap + 112;
	if (r.x >= 0 && r.y >= 0 && r.x < 224 && r.y < 224) {
		vec4 s = texelFetch(oliv_rose, r, 0);
		if (s.a > 0.5) col = s.rgb;
		else if (length(p) < 114.0) col *= 0.5;
	}
	// Soleira de latão onde uma sala encontra a outra.
	if (lp.y < 3 && ol_zone(tile + ivec2(0, -1)) != zone && kind_at(tile + ivec2(0, -1)) != WALL) col = lp.y == 1 ? vec3(0.77, 0.53, 0.20) : OL_INK;
	if (lp.x < 3 && ol_zone(tile + ivec2(-1, 0)) != zone && kind_at(tile + ivec2(-1, 0)) != WALL) col = lp.x == 1 ? vec3(0.77, 0.53, 0.20) : OL_INK;
	// Maresia: manchas claras de sal, só na laje e no convés.
	if ((zone == 0 || zone == 6 || zone == 10) && sc_noise(p / vec2(23.0, 15.0), 2603) > 0.72 + b * 0.12) col = mix(col, vec3(0.80, 0.84, 0.84), 0.16);
	// Contato com a parede.
	if (kind_at(tile + ivec2(0, -1)) == WALL && float(lp.y) < 6.0 + b * 4.0) col *= lp.y < 2 ? 0.44 : 0.68;
	if (kind_at(tile + ivec2(-1, 0)) == WALL && float(lp.x) < 5.0 + b * 3.0) col *= 0.70;
	if (kind_at(tile + ivec2(0, 1)) == WALL && lp.y > 13) col *= 0.8;
	return ol_lit(col, p, b);
}

vec3 ol_wall(ivec2 ap, ivec2 tile, ivec2 lp, float t) {
	float b = sc_bayer(ap);
	vec2 p = vec2(ap) + 0.5;
	bool out_ = abs(p.x) > OL_HALF.x || p.y > OL_HALF.y || p.y < -OL_HALF.y - 50.0;
	if (out_) return ol_outside(ap + (p.y < -OL_HALF.y - 50.0 ? ivec2(0, 50) : ivec2(0)), t);
	int up = 99;
	for (int k = 0; k < 3; k++) {
		if (kind_at(tile + ivec2(0, k + 1)) != WALL) {
			up = 15 - lp.y + 16 * k;
			break;
		}
	}
	if (up < 48) {
		int face = ol_zone(tile);
		int x = ap.x;
		if (face == 11) x = int(mod(float(ap.x) + 32.0, 224.0));
		if (face == 12) x = int(mod(float(ap.x) - 80.0, 224.0));
		vec4 s = texelFetch(oliv_house, ivec2(face * 64 + (x & 63), 47 - up), 0);
		if (s.a < 0.5) {
			// Céu da noite, linha do mar e o brilho da lua na água.
			if (up > 21) {
				vec3 sky = up > 34 ? vec3(0.07, 0.10, 0.24) : (float(up) + b * 6.0 > 28.0 ? vec3(0.10, 0.15, 0.32) : vec3(0.16, 0.24, 0.42));
				if (sc_hash(ap, 2604) > 0.985) sky = vec3(0.86, 0.92, 0.94) * (sin(t * 1.3 + float(ap.x)) > -0.4 ? 1.0 : 0.6);
				return sky;
			}
			if (up == 21) return vec3(0.42, 0.62, 0.72);
			vec3 sea = up > 14 ? vec3(0.11, 0.22, 0.40) : vec3(0.07, 0.14, 0.28);
			if (sc_hash(ivec2(ap.x >> 2, up + int(floor(t * 1.5))), 2605) > 0.86) sea = vec3(0.34, 0.54, 0.66);
			return sea;
		}
		return ol_lit(s.rgb, vec2(ap) + vec2(0.5, float(up) * 0.7), b);
	}
	// Por cima: a pedra do maciço, com o friso de latão, como um terraço de ferro.
	bool n = kind_at(tile + ivec2(0, -1)) == WALL, w = kind_at(tile + ivec2(-1, 0)) == WALL, e = kind_at(tile + ivec2(1, 0)) == WALL;
	int edge = min(min(n ? 99 : lp.y, w ? 99 : lp.x), min(e ? 99 : 15 - lp.x, up - 48));
	if (edge < 1) return OL_INK;
	if (edge < 3) return edge == 1 ? vec3(0.93, 0.76, 0.35) : vec3(0.54, 0.32, 0.16);
	if (edge < 4) return OL_INK;
	// Chapa escura em losangos rasos: não parece piso.
	int dg = (ap.x + ap.y) & 15, du = (ap.x - ap.y) & 15;
	vec3 top = vec3(0.075, 0.095, 0.17);
	if (dg == 0 || du == 0) top = vec3(0.12, 0.15, 0.25);
	return edge < 9 ? top * 0.7 : top;
}
