// Ginásio de Ecruteak (ground_style 24 de terrain.gdshader; plano 2026-12-24-johto, J7): o teatro abandonado. Faces e pisos vêm de
// `ecru_house` (tools/paint_ecruteak.py, paint_house). O chão falso é LIQUID: no escuro parece piso, com as tábuas atravessadas que
// ondulam e soltam fiapos de névoa; a luz da vela dele o desfaz e mostra o porão.
// Canal B de map_tex: EcruteakArt.zone. Canal A: a vela do tile + 1 (EcruteakArt.lamp). Uma vela por pixel, sem laço de luzes.

uniform sampler2D ecru_house : source_color, filter_nearest, repeat_disable;
uniform vec4 ecru_lamp[21]; // chama (px de arte), alcance e força 0..1
uniform vec4 ecru_hand = vec4(0.0); // vela de mão: o mesmo
uniform float ecru_hush = 0.0; // virada: o chão falso treme mais antes da troca

const vec3 EC_INK = vec3(0.063, 0.051, 0.125);

ivec2 ec_tag(ivec2 t) { // sala e vela
	vec2 v = texelFetch(map_tex, wrap_tile(t), 0).ba * 255.0 + 0.5;
	return ivec2(v);
}

float ec_glow(vec4 l, vec2 p) {
	return l.w <= 0.0 ? 0.0 : l.w * (1.0 - smoothstep(0.25, 0.92, length((p - l.xy) * vec2(1.0, 1.12)) / l.z));
}

float ec_light(int lamp, vec2 p) {
	return max(lamp > 0 ? ec_glow(ecru_lamp[lamp - 1], p) : 0.0, ec_glow(ecru_hand, p));
}

vec3 ec_lit(vec3 col, float l, float b) {
	l = floor(l * 5.0 + (b - 0.5) * 0.9 + 0.5) / 5.0;
	return col * mix(vec3(0.70, 0.72, 0.98), vec3(1.42, 1.16, 0.84), clamp(l, 0.0, 1.0));
}

vec3 ec_board(ivec2 q, int zone) {
	return texelFetch(ecru_house, ivec2(zone * 64 + (q.x & 63), 48 + (q.y & 63)), 0).rgb;
}

// O porão: a beira de tábuas quebradas, as vigas e a névoa no fundo.
vec3 ec_pit(ivec2 ap, ivec2 tile, ivec2 lp, float b, float t) {
	bool n = kind_at(tile + ivec2(0, -1)) != LIQUID, s = kind_at(tile + ivec2(0, 1)) != LIQUID;
	bool w = kind_at(tile + ivec2(-1, 0)) != LIQUID, e = kind_at(tile + ivec2(1, 0)) != LIQUID;
	int jag = int(sc_hash(ivec2(ap.x >> 2, tile.y), 2401) * 4.0);
	if (n) {
		if (lp.y < 1) return vec3(0.98, 0.76, 0.46);
		if (lp.y < 6 + jag) return (ap.x & 7) == 0 ? EC_INK : vec3(0.46, 0.31, 0.27) * (1.15 - float(lp.y) * 0.1);
		if (lp.y < 8 + jag) return EC_INK;
	}
	int side = min(w ? lp.x : 99, e ? 15 - lp.x : 99);
	int cut = int(sc_hash(ivec2(ap.y >> 2, tile.x), 2402) * 3.0);
	if (side < 1 + cut || (s && 15 - lp.y < 1 + (jag >> 1))) return side == cut || (s && 15 - lp.y == jag >> 1) ? vec3(0.98, 0.76, 0.46) : vec3(0.40, 0.28, 0.29);
	if (side < 3 + cut) return EC_INK;
	vec3 col = vec3(0.075, 0.066, 0.17);
	ivec2 q = ap + ivec2(3, 11);
	if ((q.y & 31) < 5) col = (q.y & 31) == 0 ? vec3(0.23, 0.22, 0.40) : ((q.y & 31) == 4 ? EC_INK : vec3(0.15, 0.14, 0.29));
	if ((q.x & 63) < 5) col = (q.x & 63) == 0 ? vec3(0.27, 0.25, 0.45) : ((q.x & 63) == 4 ? EC_INK : vec3(0.18, 0.16, 0.33));
	float fog = sc_noise(vec2(ap) / 13.0 + vec2(t * 0.22, -t * 0.1), 2403);
	if (fog > 0.62 + (b - 0.5) * 0.22) col = mix(col, vec3(0.44, 0.34, 0.68), 0.55);
	return col;
}

vec3 ec_floor(ivec2 ap, ivec2 tile, ivec2 lp, bool fake, float t) {
	float b = sc_bayer(ap);
	vec2 p = vec2(ap) + 0.5;
	ivec2 tag = ec_tag(tile);
	int zone = tag.x;
	float l = ec_light(tag.y, p);
	vec3 col;
	if (fake) {
		// A luz desfaz em lascas de 4 px, do lado da vela para o outro.
		vec4 own = tag.y > 0 ? ecru_lamp[tag.y - 1] : vec4(0.0);
		float open = own.w * 1.7 - length(p - own.xy) / max(own.z, 1.0) * 0.6;
		if (ecru_hand.w > 0.0) open = max(open, (1.0 - length(p - ecru_hand.xy) / ecru_hand.z) * 3.0 * ecru_hand.w);
		float chip = sc_hash(ap >> 2, 2404);
		if (open > 0.05 + chip * 0.8) return ec_pit(ap, tile, lp, b, t);
		// Tábuas atravessadas, que ondulam: é o que denuncia sem luz.
		float sway = sin(t * 1.7 + p.x * 0.11 + p.y * 0.05) * (1.6 + ecru_hush * 2.0);
		ivec2 q = ivec2(ap.y + int(round(sway)), ap.x);
		col = ec_board(q, zone) * vec3(0.96, 0.94, 1.05);
		if (sin(t * 1.7 + p.x * 0.11 + p.y * 0.05) > 0.93) col *= 1.16;
		float wisp = sc_noise(vec2(p.x / 7.0, p.y / 12.0 + t * 0.55), 2405);
		if (wisp > 0.78 + b * 0.10) col = mix(col, vec3(0.70, 0.60, 0.94), 0.42);
		// Fresta em volta, tracejada.
		bool edge = (lp.y == 0 && kind_at(tile + ivec2(0, -1)) != LIQUID) || (lp.y == 15 && kind_at(tile + ivec2(0, 1)) != LIQUID)
			|| (lp.x == 0 && kind_at(tile + ivec2(-1, 0)) != LIQUID) || (lp.x == 15 && kind_at(tile + ivec2(1, 0)) != LIQUID);
		if (edge && ((ap.x + ap.y) & 7) < 6) col = EC_INK;
		if (open > chip * 0.8 - 0.12) col = vec3(1.0, 0.82, 0.52); // a beira em brasa da lasca que sai
	} else {
		col = ec_board(ap, zone);
		// Soleira onde uma sala encontra a outra; a do palco é a ribalta, um degrau com friso dourado.
		int n = ec_tag(tile + ivec2(0, -1)).x;
		if (lp.y < 5 && n != zone && kind_at(tile + ivec2(0, -1)) != WALL) {
			if (n == 1) col = lp.y == 0 ? f_litter[2] : (lp.y < 4 ? f_litter[0] * (1.1 - float(lp.y) * 0.12) : EC_INK);
			else if (lp.y < 3) col = lp.y == 1 ? f_moss[4] : f_moss[0];
		}
		int w = ec_tag(tile + ivec2(-1, 0)).x;
		if (lp.x < 3 && w != zone && kind_at(tile + ivec2(-1, 0)) != WALL) col = lp.x == 1 ? f_moss[4] : f_moss[0];
		// Palco giratório: o trilho redondo e as tábuas gastas.
		float r = length(p - vec2(0.0, -432.0));
		if (zone == 1 && abs(r - 70.0) < 2.0) col = abs(r - 70.0) < 1.0 ? EC_INK : f_litter[1];
		// Pó: clareia onde ninguém pisa.
		if (sc_noise(p / 26.0, 2406) > 0.60 + b * 0.16) col = mix(col, f_moss[4], 0.16);
	}
	if (kind_at(tile + ivec2(0, -1)) == WALL && float(lp.y) < 5.0 + b * 3.0) col *= lp.y < 2 ? 0.46 : 0.70;
	if (kind_at(tile + ivec2(-1, 0)) == WALL && float(lp.x) < 4.0 + b * 3.0) col *= 0.72;
	// Sombra dos pés do castiçal aceso: a poça de luz tem o miolo quente.
	return ec_lit(col, l, b);
}

vec3 ec_wall(ivec2 ap, ivec2 tile, ivec2 lp, float t) {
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
	ivec2 tag = ec_tag(foot);
	bool tall = tag.x == 1 || tag.x >= 9;
	if (up < (tall ? 48 : 32)) {
		int x = ap.x;
		if (tag.x == 1) x += int(round(sin(t * 0.7 + float(ap.x) * 0.05 + float(up) * 0.06) * 1.4)); // a cortina respira
		x = tag.x == 10 ? 640 + (x < 0 ? x + 320 : x - 272) : tag.x * 64 + (tag.x == 9 ? (x + 16) & 31 : x & 63);
		vec3 col = texelFetch(ecru_house, ivec2(x, 47 - up), 0).rgb;
		return ec_lit(col, ec_light(tag.y, vec2(ap) + vec2(0.5, float(up) * 0.7)), b);
	}
	// Por cima: o vigamento do telhado, no escuro.
	bool n = kind_at(tile + ivec2(0, -1)) == WALL, w = kind_at(tile + ivec2(-1, 0)) == WALL, e = kind_at(tile + ivec2(1, 0)) == WALL;
	int edge = min(min(n ? 99 : lp.y, w ? 99 : lp.x), min(e ? 99 : 15 - lp.x, up - (tall ? 48 : 32)));
	if (edge < 1) return EC_INK;
	if (edge < 3) return f_moss[2];
	if (edge < 4) return EC_INK;
	if ((ap.y & 31) < 6) return (ap.y & 31) == 0 ? f_moss[2] : ((ap.y & 31) == 5 ? EC_INK : f_moss[1]);
	if ((ap.x & 15) == 0) return EC_INK;
	return f_moss[0] * (0.82 + 0.3 * sc_hash(ivec2(ap.x >> 4, ap.y >> 5), 2407));
}
