// Ginásio de Azalea (ground_style 21 de terrain.gdshader; plano 2026-12-24-johto, J4): a estufa abandonada. Ladrilho claro com
// losangos escuros nas quinas, rachado e tomado por musgo; canteiros de terra com meio-fio; tapetes de seda. A luz entra pelo
// telhado e desenha no chão os caixilhos do vidro. A parede é de tijolo baixo e vidro sujo, com vidraças quebradas.
// f_moss: ladrilho, 5 tons. f_litter: musgo, 4 tons.
// Canal B de map_tex: 1 canteiro, 2 seda. Canal A: claridade dos potes de vaga-lume (AzaleaArt.light), lida entre tiles.
// O chão reage: `az_skid` é o risco de seda de quem se lançou (px de arte: de, até) e `az_ripe`, as veias do casulo maduro
// (x, y, raio, ligado).

uniform vec4 az_skid = vec4(0.0);
uniform float az_skid_k = 0.0;
uniform vec4 az_ripe = vec4(0.0);

const vec3 AZ_INK = vec3(0.075, 0.110, 0.115);
const vec3 AZ_SOIL[4] = vec3[4](vec3(0.145, 0.105, 0.115), vec3(0.215, 0.150, 0.145), vec3(0.300, 0.205, 0.175), vec3(0.400, 0.285, 0.225));
const vec3 AZ_SILK[3] = vec3[3](vec3(0.42, 0.49, 0.53), vec3(0.62, 0.70, 0.71), vec3(0.83, 0.89, 0.87));

float az_lamp(ivec2 t) {
	return texelFetch(map_tex, wrap_tile(t), 0).a;
}

int az_zone(ivec2 t) {
	return int(texelFetch(map_tex, wrap_tile(t), 0).b * 255.0 + 0.5);
}

// Quanto da zona `z` cobre o ponto, com a borda macia.
float az_in(vec2 p, int z) {
	vec2 q = p / 16.0 - 0.5;
	ivec2 i = ivec2(floor(q));
	vec2 f = fract(q);
	float a = az_zone(i) == z ? 1.0 : 0.0, c = az_zone(i + ivec2(1, 0)) == z ? 1.0 : 0.0;
	float d = az_zone(i + ivec2(0, 1)) == z ? 1.0 : 0.0, e = az_zone(i + ivec2(1, 1)) == z ? 1.0 : 0.0;
	return mix(mix(a, c, f.x), mix(d, e, f.x), f.y);
}

// Sol pelo telhado: vidraças de 46 × 34 deitadas de lado no chão, com a sombra dos caixilhos; as sujas deixam passar menos.
float az_sun(vec2 p) {
	vec2 q = vec2(p.x + p.y * 0.55, p.y);
	float big = sc_fbm(q / vec2(190.0, 120.0), 2310);
	if (big < 0.50) return 0.0;
	vec2 g = q / vec2(46.0, 34.0);
	vec2 f = fract(g) * vec2(46.0, 34.0);
	if (f.x < 3.0 || f.y < 3.0) return 0.0;
	float h = sc_hash(ivec2(floor(g)), 2311);
	if (h < 0.22) return 0.0;
	return big > 0.555 ? (h > 0.55 ? 1.0 : 0.6) : 0.35;
}

vec3 az_lit(vec3 col, vec2 p, float b) {
	vec2 q = p / 16.0 - 0.5;
	ivec2 i = ivec2(floor(q));
	vec2 f = fract(q);
	float l = mix(mix(az_lamp(i), az_lamp(i + ivec2(1, 0)), f.x), mix(az_lamp(i + ivec2(0, 1)), az_lamp(i + ivec2(1, 1)), f.x), f.y);
	l = floor(clamp(l * 5.0 + (b - 0.5) * 0.9, 0.0, 5.0)) / 5.0;
	return col * mix(vec3(0.90, 0.97, 0.95), vec3(1.34, 1.34, 0.86), l);
}

vec3 az_floor(ivec2 ap, ivec2 tile, ivec2 lp, float t) {
	float b = sc_bayer(ap);
	vec2 p = vec2(ap) + 0.5;
	float grow = sc_fbm(p / vec2(39.0, 27.0), 2320);
	float soil = az_in(p, 1) + (sc_noise(p / 7.0, 2321) - 0.5) * 0.12;
	vec3 col;
	float seam = 0.0;
	if (soil > 0.62) {
		// Canteiro: terra revolvida em sulcos, com brotos.
		float row = mod(p.y + sin(p.x / 19.0) * 2.0, 12.0);
		float v = 1.1 + (row < 3.0 ? -1.0 : (row > 8.0 ? 0.9 : 0.0)) + (sc_noise(p / 3.0, 2322) - 0.5) * 1.6;
		col = AZ_SOIL[int(clamp(floor(v + b * 0.6), 0.0, 3.0))];
		ivec2 c = ap / ivec2(13, 12);
		vec2 l = vec2(ap - c * ivec2(13, 12)) - vec2(6.0, 9.0);
		if (sc_hash(c, 2323) > 0.62) { // broto de três folhas
			float n = abs(l.x) * 0.9 + abs(l.y + 1.0);
			if (n < 3.2) col = f_litter[l.y < -1.0 ? 3 : 1];
		}
	} else if (soil > 0.44) {
		// Meio-fio de tijolo deitado.
		float along = abs(az_in(p + vec2(3.0, 0.0), 1) - az_in(p - vec2(3.0, 0.0), 1)) > abs(az_in(p + vec2(0.0, 3.0), 1) - az_in(p - vec2(0.0, 3.0), 1)) ? p.y : p.x;
		col = vec3(0.50, 0.33, 0.29) * (mod(along, 9.0) < 1.0 ? 0.55 : (soil < 0.49 ? 1.22 : 0.92));
		if (soil < 0.462 || soil > 0.605) col *= 0.52;
	} else {
		// Ladrilho de 24 com o losango na quina.
		vec2 g = p / 24.0;
		ivec2 id = ivec2(floor(g));
		vec2 l = fract(g) * 24.0;
		vec2 k = min(l, 24.0 - l);
		float key = sc_hash(id, 2324);
		float v = 2.45 + (key - 0.5) * 1.1 + (sc_noise(p / vec2(17.0, 9.0), 2325) - 0.5) * 1.5;
		if (k.x + k.y < 6.5) {
			col = f_moss[k.x + k.y > 5.4 ? 0 : 1];
			seam = k.x + k.y > 5.4 ? 1.0 : 0.0;
		} else {
			if (l.x < 1.0 || l.y < 1.0) { v = 0.7; seam = 1.0; }
			else if (l.x < 2.0 || l.y < 2.0) v += 0.8;
			else if (l.x > 22.0 || l.y > 22.0) v -= 0.6;
			// Rachadura que corta o ladrilho.
			if (key > 0.70) {
				float line = l.x + (sc_noise(vec2(l.y / 3.0, float(id.x)), 2326) - 0.5) * 9.0 - 8.0 - key * 6.0;
				if (abs(line) < 0.7) { v = 0.5; seam = 1.0; }
				else if (line > 0.0 && line < 1.7) v += 0.7;
			}
			col = f_moss[int(clamp(floor(v + (b - 0.5) * 0.6), 0.0, 4.0))];
			if (key < 0.03) col = f_litter[sc_noise(p / 3.0, 2327) > 0.5 ? 1 : 0]; // ladrilho tomado pelo musgo
		}
	}
	// Musgo: vem das juntas, das paredes e da borda dos canteiros.
	float n = grow + seam * 0.075 + smoothstep(0.15, 0.44, soil) * 0.12;
	if (kind_at(tile + ivec2(0, -1)) == WALL) n += max(0.0, 1.0 - float(lp.y) / 14.0) * 0.17;
	if (kind_at(tile + ivec2(0, 1)) == WALL) n += max(0.0, 1.0 - float(15 - lp.y) / 9.0) * 0.17;
	if (kind_at(tile + ivec2(-1, 0)) == WALL) n += max(0.0, 1.0 - float(lp.x) / 9.0) * 0.17;
	if (kind_at(tile + ivec2(1, 0)) == WALL) n += max(0.0, 1.0 - float(15 - lp.x) / 9.0) * 0.17;
	if (soil < 0.44 && n + (b - 0.5) * 0.06 > 0.70) {
		float tuft = sc_noise(p / vec2(2.6, 3.4), 2330) + (n - 0.70) * 1.1;
		col = f_litter[int(clamp(floor(tuft * 3.6), 0.0, 3.0))];
		if (n < 0.718) col *= 0.80;
	}
	// Seda no chão: véu com a trama por cima, mais fechado no meio.
	float silk = az_in(p, 2);
	if (silk > 0.05 && soil < 0.44) {
		float cover = silk * 0.72 + (sc_fbm(p / vec2(31.0, 21.0), 2331) - 0.5) * 1.5;
		vec2 q = p + vec2(sin(p.y / 13.0), sin(p.x / 11.0)) * 4.0;
		float net = min(abs(mod(q.x + q.y * 0.5, 15.0) - 7.5), abs(mod(q.y - q.x * 0.35, 12.0) - 6.0));
		if (cover > 0.62 + (b - 0.5) * 0.16) col = AZ_SILK[net < 0.8 ? 1 : 0] * (net < 0.8 ? 1.0 : 0.92 + 0.16 * sc_noise(p / 5.0, 2332));
		else if (cover > 0.30 && net < 0.7) col = mix(col, AZ_SILK[1], 0.45);
	}
	// Sombra no pé da parede e luz do telhado.
	bool shade = false;
	if (kind_at(tile + ivec2(0, -1)) == WALL && float(lp.y) < 7.0 + b * 3.0) { col *= lp.y < 2 ? 0.46 : 0.70; shade = true; }
	if (kind_at(tile + ivec2(-1, 0)) == WALL && float(lp.x) < 4.0 + b * 3.0) { col *= 0.72; shade = true; }
	float sun = shade ? 0.0 : az_sun(p);
	if (sun > 0.0) col = min(col * mix(vec3(1.0), vec3(1.24, 1.36, 1.02), sun) + vec3(0.010, 0.022, 0.0) * sun, vec3(0.94));
	// Risco do arremesso: três sulcos claros e fiapos de seda no rumo do voo.
	if (az_skid_k > 0.0) {
		vec2 d = az_skid.zw - az_skid.xy;
		float len = max(length(d), 0.01);
		d /= len;
		vec2 r = p - az_skid.xy;
		float a = dot(r, d), w = abs(r.x * d.y - r.y * d.x);
		if (a > -8.0 && a < len && w < 13.0 && b < az_skid_k * 1.05) {
			float broken = sc_noise(vec2(a / 13.0, w / 2.0), 2333);
			if (w < 1.5 || (abs(w - 7.0) < 1.0 && broken > 0.35)) col = AZ_SILK[broken > 0.6 ? 2 : 1];
			else if (w < 9.0) col *= 0.82;
		}
	}
	// Veias do casulo maduro.
	if (az_ripe.w > 0.5) {
		vec2 r = (p - az_ripe.xy) * vec2(1.0, 1.35);
		float d = length(r);
		if (d < az_ripe.z) {
			float a = atan(r.y, r.x) / 6.2831853 + 0.5;
			float vein = abs(fract(a * 11.0 + (sc_noise(r / 13.0, 2334) - 0.5) * 1.1) - 0.5) * d * 0.55;
			float beat = fract(d / 26.0 - floor(t * 9.0) / 9.0 * 1.3);
			if (vein > d * 0.275 - 1.6 - (az_ripe.z - d) * 0.02) col = beat < 0.3 ? vec3(0.93, 0.74, 1.0) : vec3(0.52, 0.24, 0.72);
			else if (d < az_ripe.z * 0.55) col *= vec3(0.86, 0.72, 0.94);
		}
	}
	return az_lit(col, p, b);
}

// Folhagem escura atrás do vidro.
vec3 az_bush(vec2 p, float b) {
	float v = sc_noise(p / vec2(5.0, 4.0), 2340) * 1.7 + sc_noise(p / vec2(13.0, 11.0), 2341) * 1.5 - 0.6 + (b - 0.5) * 0.5;
	return mix(vec3(0.045, 0.085, 0.085), f_litter[int(clamp(floor(v), 0.0, 2.0))], v < 0.55 ? 0.12 : 0.62);
}

vec3 az_wall(ivec2 ap, ivec2 tile, ivec2 lp, float t) {
	vec2 p = vec2(ap) + 0.5;
	float b = sc_bayer(ap);
	int up = 99;
	int foot = tile.y;
	if (kind_at(tile + ivec2(0, 1)) != WALL) up = 15 - lp.y;
	else if (kind_at(tile + ivec2(0, 2)) != WALL) { up = 31 - lp.y; foot = tile.y + 1; }
	bool w = kind_at(tile + ivec2(-1, 0)) == WALL;
	bool e = kind_at(tile + ivec2(1, 0)) == WALL;
	const vec3 IRON[4] = vec3[4](vec3(0.10, 0.15, 0.16), vec3(0.19, 0.28, 0.28), vec3(0.32, 0.45, 0.42), vec3(0.52, 0.66, 0.58));
	if (up < 31) {
		vec2 at = p + vec2(0.0, float(up) * 0.8);
		if (up < 1) return AZ_INK * 0.7;
		vec3 col;
		if (up < 9) { // mureta de tijolo com musgo
			float row = floor(float(up - 1) / 4.0);
			float u = p.x + row * 5.0;
			float key = sc_hash(ivec2(int(floor(u / 10.0)), foot * 3 + int(row)), 2350);
			col = vec3(0.43, 0.29, 0.27) * (0.82 + key * 0.42);
			if (mod(u, 10.0) < 1.0 || (up - 1) % 4 == 0) col = vec3(0.20, 0.17, 0.18);
			if (sc_noise(p / vec2(9.0, 4.0), 2351) > 0.60 + float(up) * 0.02) col = f_litter[b > 0.5 ? 1 : 0];
		} else if (up < 12) {
			col = IRON[up == 11 ? 3 : (up == 9 ? 0 : 2)];
		} else if (up > 27) {
			col = IRON[up == 30 ? 3 : (up == 28 ? 0 : 1)];
		} else {
			// Vidraças de 16: vidro fosco com reflexo, ou quebrada com a mata dentro.
			int x = lp.x;
			int pane = tile.x;
			float key = sc_hash(ivec2(pane, foot), 2352);
			if (x < 2) col = IRON[x == 0 ? 3 : 1];
			else if (up == 19) col = IRON[2];
			else {
				vec2 l = vec2(float(x) - 8.5, float(up) - 20.0);
				bool hole = false;
				bool rim = false;
				if (key > 0.56) { // furo em estrela
					float a = atan(l.y, l.x);
					float r = 4.6 + key * 2.0 + (abs(fract(a * 1.1 + key * 7.0) - 0.5) - 0.25) * 9.0;
					hole = length(l) < r;
					rim = !hole && length(l) < r + 1.2;
				}
				if (hole) col = az_bush(p, b);
				else if (rim) col = vec3(0.80, 0.92, 0.86);
				else {
					float shine = mod(float(x) + float(up) + key * 20.0, 21.0);
					col = mix(vec3(0.25, 0.38, 0.36), az_bush(p * 0.7, b), 0.38);
					if (sc_noise(p / vec2(7.0, 6.0), 2353) > 0.52) col *= 1.22; // sujeira
					if (shine < 2.0 || (shine > 4.0 && shine < 5.0)) col = vec3(0.56, 0.72, 0.64);
				}
				// Teia velha de canto: cinza, miúda e sem orvalho; não prende ninguém.
				if (key < 0.20) {
					vec2 c = vec2(float(x) - 2.0, 27.0 - float(up));
					float d = c.x + c.y;
					if (d < 9.0 && (abs(c.x - c.y) < 0.6 || mod(d, 4.0) < 1.0)) col = vec3(0.50, 0.57, 0.56);
				}
			}
		}
		if (!w && lp.x < 2) col *= 1.25;
		if (!e && lp.x > 13) col *= 0.70;
		// Folhas que passam por cima da viga.
		float over = sc_noise(vec2(p.x / 6.0, float(foot)), 2354) * 11.0 - 4.0;
		if (float(30 - up) < over) col = f_litter[int(clamp(floor(sc_noise(p / 2.6, 2355) * 3.4), 0.0, 2.0))] * 0.82;
		return az_lit(col, at, b);
	}
	// Topo: viga de ferro na beira e a copa da mata por cima do resto.
	bool n = kind_at(tile + ivec2(0, -1)) == WALL;
	int edge = min(min(n ? 99 : lp.y, w ? 99 : lp.x), min(e ? 99 : 15 - lp.x, up - 31));
	if (edge < 1) return AZ_INK * 0.8;
	if (edge < 4) return IRON[edge == 1 ? 3 : (edge == 2 ? 2 : 0)] * 0.80;
	// Divisória de 2 tiles: vista de cima ela é um telhadinho de vidro, com cumeeira, vidraças e furos.
	if (w != e && kind_at(tile + ivec2(w ? -2 : 2, 0)) != WALL) {
		int x = w ? lp.x + 16 : lp.x; // 0..31 de lado a lado
		if (x == 15 || x == 16) return IRON[x == 15 ? 3 : 1];
		if (x == 14 || x == 17) return IRON[0];
		if (lp.y < 2) return IRON[lp.y == 0 ? 2 : 0] * (x < 15 ? 1.0 : 0.75);
		float key = sc_hash(ivec2(tile.x, tile.y), 2362);
		vec2 l = vec2(float(x < 15 ? x - 9 : x - 23), float(lp.y) - 8.5);
		float r = 3.6 + key * 2.2 + (abs(fract(atan(l.y, l.x) * 1.1 + key * 7.0) - 0.5) - 0.25) * 7.0;
		float moss = sc_noise(p / vec2(6.0, 8.0), 2363);
		vec3 glass = mix(vec3(0.25, 0.40, 0.37), vec3(0.17, 0.28, 0.28), x < 15 ? 0.0 : 1.0);
		if (key > 0.55 && length(l) < r) glass = vec3(0.05, 0.09, 0.095);
		else if (key > 0.55 && length(l) < r + 1.2) glass = vec3(0.66, 0.80, 0.74);
		else {
			float shine = mod(float(x) + float(lp.y) + key * 20.0, 19.0);
			if (shine < 2.0 || (shine > 4.0 && shine < 5.0)) glass *= 1.7;
			else if (moss > 0.5) glass *= 0.82;
		}
		if (moss > 0.70 + (b - 0.5) * 0.08) glass = f_litter[moss > 0.80 ? 2 : 1] * 0.8;
		return glass;
	}
	float v = sc_noise(p / vec2(7.0, 6.0), 2360) * 1.9 + sc_noise(p / vec2(21.0, 17.0), 2361) * 1.7 - 0.9 + (b - 0.5) * 0.6;
	vec3 col = v < 0.0 ? vec3(0.05, 0.09, 0.095) : f_litter[int(clamp(floor(v), 0.0, 2.0))] * 0.52;
	return col;
}
