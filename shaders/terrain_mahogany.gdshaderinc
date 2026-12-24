// Ginásio de Mahogany (ground_style 28 de terrain.gdshader; plano 2026-12-24-johto, J11): a casa de inverno do Pryce. Pisos, faces e
// telhado vêm de `maho_house` (tools/paint_mahogany.py, paint_house). O calor de cada fogareiro abre uma poça: água sobre o piso
// escurecido, com a beira de neve derretida; apagado, a poça vira gelo; atingida pelo estouro, congela inteira e racha.
// Canal B de map_tex: MahoganyArt.zone. Canal A: o fogareiro do tile + 1 (MahoganyArt.hearth). Uma poça por pixel, sem laço.

uniform sampler2D maho_house : source_color, filter_nearest, repeat_disable;
uniform vec4 maho_hearth[10]; // meio (px de arte), calor 0..1, gelo 0..1

const vec3 MH_INK = vec3(0.106, 0.063, 0.102);
const vec3 MH_SNOW = vec3(0.894, 0.933, 0.965);
const vec3 MH_SHADE = vec3(0.557, 0.643, 0.769);
const float MH_R = 50.0; // MahoganyLayout.WARM_R em px de arte

ivec2 mh_tag(ivec2 t) { // sala e fogareiro
	vec2 v = texelFetch(map_tex, wrap_tile(t), 0).ba * 255.0 + 0.5;
	return ivec2(v);
}

vec3 mh_sheet(int cell, ivec2 q) {
	return texelFetch(maho_house, ivec2(cell * 64 + (q.x & 63), q.y & 63), 0).rgb;
}

// Poça de um fogareiro sobre o piso `col`. `m`: do meio dela; `st`: calor e gelo.
vec3 mh_pool(vec3 col, vec2 m, ivec2 ap, vec2 st, float b, float t) {
	float r = length(m);
	float edge = MH_R - 2.0 + 3.0 * sc_noise(vec2(atan(m.y, m.x) * 4.0, st.x > 0.0 ? 1.0 : 2.0), 2801);
	if (r > edge + 5.0) return col;
	if (r > edge) { // beira: neve que derrete, em torrões
		float lump = sc_noise(vec2(ap) / 3.2, 2802);
		if (r < edge + 1.0) return st.x > 0.0 ? MH_SNOW : MH_SHADE;
		return lump > 0.38 ? (lump > 0.6 ? MH_SNOW : MH_SHADE) : col * 0.8;
	}
	if (st.y > 0.0) { // congelada pelo estouro: gelo grosso, branco, com raios
		vec3 ice = mh_sheet(7, ap);
		float ray = abs(fract(atan(m.y, m.x) * 1.4324 + 0.12 * sin(r * 0.5)) - 0.5) * r;
		if (ray < 0.7 && r > 7.0) return MH_INK;
		if (ray < 1.7 && r > 7.0) return vec3(1.0);
		return mix(ice, MH_SNOW, 0.35 + 0.4 * st.y * step(b, 0.6));
	}
	if (st.x <= 0.0) { // apagado: gelo fino, o piso aparece
		vec3 ice = mh_sheet(7, ap + ivec2(17, 5));
		return b < 0.62 ? mix(col, ice, 0.55) : mix(col, ice, 0.30);
	}
	// Aceso: piso molhado, reflexos do fogo que correm para a beira, e o anel do calor tracejado.
	vec3 wet = col * vec3(0.62, 0.60, 0.70);
	float glow = 1.0 - r / edge;
	wet = mix(wet, vec3(0.98, 0.52, 0.18), clamp(floor(glow * 5.0 + b - 0.5) / 5.0, 0.0, 1.0) * 0.62 * (0.4 + 0.6 * st.x));
	float n = sc_noise(vec2(m.x / 9.0, m.y / 3.0 - t * 0.7), 2803);
	if (n > 0.76) wet = mix(wet, vec3(1.0, 0.84, 0.50), 0.55);
	if (abs(r - edge + 5.0) < 1.0 && fract(atan(m.y, m.x) * 3.1831 + t * 0.12) < 0.6) wet = vec3(1.0, 0.72, 0.30);
	if (r > edge - 2.0) wet = MH_INK * 1.6;
	return wet;
}

vec3 mh_floor(ivec2 ap, ivec2 tile, ivec2 lp, float t) {
	float b = sc_bayer(ap);
	ivec2 tag = mh_tag(tile);
	int zone = tag.x;
	vec3 col = mh_sheet(zone, ap);
	bool wn = kind_at(tile + ivec2(0, -1)) == WALL, ww = kind_at(tile + ivec2(-1, 0)) == WALL, we = kind_at(tile + ivec2(1, 0)) == WALL;
	// Soleira de mogno onde uma sala encontra a outra.
	int n = mh_tag(tile + ivec2(0, -1)).x, w = mh_tag(tile + ivec2(-1, 0)).x;
	if (n != zone && !wn && lp.y < 4) col = lp.y == 0 || lp.y == 3 ? MH_INK : (lp.y == 1 ? f_moss[4] : f_moss[2]);
	else if (w != zone && !ww && lp.x < 4) col = lp.x == 0 || lp.x == 3 ? MH_INK : (lp.x == 1 ? f_moss[4] : f_moss[2]);
	else if (zone == 1 || zone == 5) { // ao ar livre: neve soprada, mais funda junto da soleira
		float d = sc_noise(vec2(ap) / vec2(23.0, 13.0), 2804) + 0.16 * sc_noise(vec2(ap) / 4.0, 2805);
		if (d > 0.84 + b * 0.05) col = d > 0.93 ? MH_SNOW * (0.93 + 0.07 * b) : MH_SHADE * (1.0 + 0.2 * b);
		else if (d > 0.82) col *= 0.74;
		if (zone == 5 && d < 0.80 && sc_noise(vec2(ap) / vec2(17.0, 11.0) + 40.0, 2809) > 0.60 + b * 0.05) { // musgo
			float leaf = sc_hash(ap, 2810);
			col = leaf > 0.82 ? vec3(0.329, 0.565, 0.376) : (leaf > 0.35 ? vec3(0.188, 0.408, 0.290) : vec3(0.110, 0.267, 0.220));
		}
	} else if (zone == 3) { // câmara fria: geada em línguas sobre a chapa
		float d = sc_noise(vec2(ap) / vec2(29.0, 15.0), 2811) + 0.14 * sc_noise(vec2(ap) / 3.5, 2812);
		if (d > 0.80) col = d > 0.92 ? mh_sheet(7, ap) : mix(col, vec3(0.353, 0.667, 0.675), b < (d - 0.80) * 7.0 ? 0.85 : 0.2);
	} else if (zone == 0) { // corredor encerado: brilho das janelas e neve trazida no pé
		if (((ap.x - ap.y) & 127) < 9 && sc_noise(vec2(ap) / 19.0, 2806) > 0.55 && b < 0.45) col *= 1.32;
		if (sc_noise(vec2(ap) / vec2(9.0, 5.0), 2807) > 0.86) col = mix(col, MH_SHADE, 0.6);
	}
	if (tag.y > 0) {
		vec4 h = maho_hearth[tag.y - 1];
		col = mh_pool(col, vec2(ap) + 0.5 - h.xy, ap, h.zw, b, t);
	}
	// Contato com a parede: sombra e, ao ar livre, neve encostada.
	if (wn && float(lp.y) < 5.0 + b * 4.0) col *= lp.y < 2 ? 0.42 : 0.68;
	if (ww && float(lp.x) < 4.0 + b * 3.0) col *= 0.70;
	if (we && lp.x > 13) col *= 0.82;
	if ((zone == 1 || zone == 5) && wn && float(lp.y) < 3.0 + 4.0 * sc_noise(vec2(float(ap.x) / 7.0, 1.0), 2808)) col = lp.y < 1 ? MH_SHADE : MH_SNOW * 0.94;
	return col;
}

vec3 mh_wall(ivec2 ap, ivec2 tile, ivec2 lp, float t) {
	int up = 99;
	ivec2 foot = tile;
	for (int k = 0; k < 2; k++) {
		if (kind_at(tile + ivec2(0, k + 1)) != WALL) {
			up = 15 - lp.y + 16 * k;
			foot.y += k + 1;
			break;
		}
	}
	if (up < 32) {
		int zone = mh_tag(foot).x;
		vec3 col = texelFetch(maho_house, ivec2(zone * 64 + (ap.x & 63), 95 - up), 0).rgb;
		if (up > 27) col *= 0.62; // sombra do beiral
		return col;
	}
	// Telhado: telha escura sob a neve, com o beiral grosso na frente.
	bool n = kind_at(tile + ivec2(0, -1)) == WALL, w = kind_at(tile + ivec2(-1, 0)) == WALL, e = kind_at(tile + ivec2(1, 0)) == WALL;
	int side = min(min(n ? 99 : lp.y, w ? 99 : lp.x), e ? 99 : 15 - lp.x);
	int front = up - 32;
	if (side < 1 || front < 1) return MH_INK;
	if (front < 4) return front == 3 ? MH_SNOW : ((ap.x & 7) < 2 ? MH_INK : MH_SHADE);
	if (side < 3) return side == 1 ? MH_SNOW : MH_SHADE;
	vec3 col = texelFetch(maho_house, ivec2(ap.x & 63, 96 + (ap.y & 31)), 0).rgb;
	float d = sc_noise(vec2(ap) / vec2(31.0, 24.0), 2813) + 0.12 * sc_noise(vec2(ap) / 5.0, 2814);
	float b = sc_bayer(ap);
	if (d > 0.40) col = mix(MH_SHADE, MH_SNOW, step(b, (d - 0.44) * 3.0)) * ((ap.x & 7) > 5 ? 0.86 : 1.0) * 0.90;
	else if (d > 0.375) col *= 0.7;
	// Longe da casa, o telhado some na noite.
	vec2 far = max(abs(vec2(ap) + 0.5) - vec2(704.0, 512.0), 0.0);
	return col * mix(1.0, 0.42, clamp(max(far.x, far.y) / 130.0, 0.0, 1.0));
}
