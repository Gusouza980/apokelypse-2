// Usina (ground_style 14 de terrain.gdshader): piso, parede e tanque. Tudo na grade de pixel de arte, em tons da paleta.
// plant_gen: xy = centro do gerador (px de arte), z = ligado. plant_art: atlas de tools/paint_power_plant.gd (a base do
// gerador no piso é a célula (3, 1), com o centro em (48, 40)).
uniform vec4 plant_gen[4];
uniform sampler2D plant_art : source_color, filter_nearest, repeat_disable;

const float PLANT_LIGHT = 165.0; // raio da luz do setor, px de arte (light_r 330 de site_themes.json)

vec3 plant_rust(vec3 col, float k) {
	// Três planos: borda alaranjada, miolo marrom, crosta quase preta.
	if (k > 2.0) return f_litter[1] * 0.42;
	if (k > 1.0) return f_litter[1] * 0.72;
	return mix(col, f_litter[1], 0.62);
}

vec3 plant_slab(ivec2 ap, float b) {
	// Contrapiso: concreto gasto com brita, malha de ferro que aflora e rachaduras.
	float n = sc_noise(vec2(ap) / 13.0, 1420);
	vec3 col = f_litter[2] * (n + (b - 0.5) * 0.3 > 0.52 ? 0.8 : 0.69);
	float g = sc_hash(ap >> 1, 1421);
	if (g > 0.985) col = f_litter[2] * 1.05;
	else if (g < 0.03) col = f_litter[2] * 0.52;
	ivec2 m = ap - 12 * ivec2(floor(vec2(ap) / 12.0));
	if ((m.x == 0 || m.y == 0) && n > 0.6) col = m.y == 0 ? f_litter[1] * 0.75 : f_litter[1] * 0.55;
	return col;
}

// Onde o fio `k` do feixe cruza a beira `side` do tile (0 N, 1 E, 2 S, 3 O).
float plant_edge(ivec2 tile, int side, int k) {
	// O ponto em que o fio cruza a beira vem do hash da beira: os dois tiles vizinhos veem o mesmo.
	ivec2 id = side == 2 ? tile + ivec2(0, 1) : (side == 1 ? tile + ivec2(1, 0) : tile);
	int axis = side == 0 || side == 2 ? 1430 : 1440;
	return 8.0 + float(k - 1) * 3.0 + floor((sc_hash(id, axis) - 0.5) * 5.0) + floor(sc_hash(id, axis + 1 + k) * 2.0);
}

// Distância com sinal de um pixel ao fio `k` que liga as beiras `a` e `c`.
float plant_wire(vec2 q, ivec2 tile, int a, int c, int k) {
	float ea = plant_edge(tile, a, k);
	float ec = plant_edge(tile, c, k);
	if (c - a == 2) {
		float u = (a == 0 ? q.y : 16.0 - q.x) / 16.0;
		float s = mix(ea, ec, u * u * (3.0 - 2.0 * u));
		return a == 0 ? q.x - s : q.y - s;
	}
	// Curva em volta da quina do tile entre as duas beiras.
	vec2 corner = vec2(a == 1 || c == 1 ? 16.0 : 0.0, a == 2 || c == 2 ? 16.0 : 0.0);
	vec2 v = abs(q - corner);
	bool east = corner.x > 8.0;
	bool south = corner.y > 8.0;
	int side_h = south ? 2 : 0;
	float eh = side_h == a ? ea : ec; // cruza a beira horizontal (N ou S): posição em x
	float ev = side_h == a ? ec : ea;
	float rh = east ? 16.0 - eh : eh;
	float rv = south ? 16.0 - ev : ev;
	float ang = atan(v.y, v.x) / 1.5708; // 0 na beira horizontal, 1 na vertical
	return length(v) - mix(rh, rv, ang * ang * (3.0 - 2.0 * ang));
}

vec3 plant_cables(vec3 col, ivec2 ap, ivec2 tile, ivec2 lp, float t) {
	ivec2 at = wrap ? wrap_tile(tile) : tile - map_origin;
	vec4 d = texelFetch(map_tex, at, 0);
	int code = int(d.b * 255.0 + 0.5);
	if (code == 0) return col;
	int gen = code >> 4;
	bool live = plant_gen[gen].z > 0.5;
	float along = d.a * 255.0;
	vec2 q = vec2(lp) + 0.5;
	int wire = -1;
	bool shade = false;
	bool top = false;
	int links = 0;
	for (int a = 0; a < 4; a++) {
		if (((code >> a) & 1) == 0) continue;
		links++;
		for (int c = a + 1; c < 4; c++) {
			if (((code >> c) & 1) == 0) continue;
			for (int k = 0; k < 3; k++) {
				float w = plant_wire(q, tile, a, c, k);
				if (abs(w) < 1.0) {
					wire = k;
					top = plant_wire(q - vec2(0.7, 0.9), tile, a, c, k) < -1.0 || plant_wire(q - vec2(0.7, 0.9), tile, a, c, k) > 1.0;
				} else if (abs(plant_wire(q - vec2(1.0, 1.6), tile, a, c, k)) < 1.0) {
					shade = true;
				}
			}
		}
	}
	if (links >= 3) {
		// Caixa de passagem: tampa de ferro aparafusada onde os cabos se dividem.
		ivec2 j = lp - ivec2(2, 3);
		if (j.x >= 0 && j.y >= 0 && j.x < 13 && j.y < 11) {
			if (j.x == 0 || j.y == 0 || j.x == 12 || j.y >= 9) return j.y == 9 ? f_moss[1] : f_litter[0];
			if ((j.x == 2 || j.x == 10) && (j.y == 2 || j.y == 7)) return f_moss[4];
			if (j.x >= 5 && j.x <= 7 && j.y >= 3 && j.y <= 6) return live ? f_litter[3] : f_litter[0];
			return j.y == 1 || j.x == 1 ? f_moss[4] : f_moss[3];
		}
	}
	// Braçadeira com sinaleira, uma a cada sete tiles retos: mostra o caminho de longe quando o gerador liga.
	if (links == 2 && (code & 15) != 0 && int(along + 0.5) % 7 == 3) {
		bool ns = (code & 5) == 5;
		bool ew = (code & 10) == 10;
		ivec2 j = ns ? lp - ivec2(0, 6) : ivec2(lp.y, lp.x - 6);
		if ((ns || ew) && j.x >= 1 && j.x <= 14 && j.y >= 0 && j.y <= 4) {
			if (j.x >= 7 && j.x <= 9 && j.y >= 1 && j.y <= 3) {
				bool on = live && mod(floor(t * 6.0) + along, 14.0) < 7.0;
				return on ? (j.x == 8 && j.y == 2 ? vec3(1.0) : f_litter[3]) : f_litter[3] * (live ? 0.5 : 0.2);
			}
			return j.y == 4 || j.x == 14 ? f_litter[0] : (j.y == 0 || j.x == 1 ? f_moss[4] : f_moss[2]);
		}
	}
	if (wire < 0) return shade ? col * 0.45 : col;
	// Capas: preta, vinho e ocre. A de cima-esquerda pega a luz.
	vec3 skin = wire == 0 ? vec3(0.10, 0.11, 0.12) : (wire == 1 ? vec3(0.26, 0.09, 0.08) : vec3(0.30, 0.21, 0.08));
	vec3 c = top ? skin * 2.1 + 0.04 : skin;
	if (live) {
		// A corrente sai do gerador em pulsos que saltam de 2 em 2 px pelo feixe.
		vec2 from = vec2(8.0);
		vec2 to = vec2(8.0);
		for (int a = 0; a < 4; a++) {
			if (((code >> a) & 1) == 0) continue;
			ivec2 dir = a == 0 ? ivec2(0, -1) : (a == 1 ? ivec2(1, 0) : (a == 2 ? ivec2(0, 1) : ivec2(-1, 0)));
			ivec2 next = wrap ? wrap_tile(tile + dir) : tile + dir - map_origin;
			vec2 mid = vec2(8.0) + vec2(dir) * 8.0;
			if (texelFetch(map_tex, next, 0).a * 255.0 < along - 0.5) from = mid;
			else to = mid;
		}
		float da = distance(q, from);
		float run = along * 16.0 + floor(16.0 * da / max(0.1, da + distance(q, to))) - floor(t * 45.0) * 2.0 + float(wire) * 29.0;
		float m = mod(run, 88.0);
		if (m < 7.0) c = mix(f_litter[3], vec3(1.0), top ? 0.7 : 0.15);
		else if (m < 18.0) c = f_litter[3] * (top ? 0.85 : 0.6);
		else if (top) c += vec3(0.10, 0.07, 0.0);
	}
	return c;
}

// Salas dos geradores 1 a 3, cada uma com o seu piso: 1 caldeiras (tijolo com fuligem), 2 comando (ladrilho creme e verde),
// 3 bombas (ripas de ferro sobre a água). A beira é comida; 9 = a soleira de aço em volta.
int plant_room(vec2 p, float grime) {
	for (int i = 1; i < 4; i++) {
		vec2 r = abs(p - plant_gen[i].xy);
		if (r.x > 152.0 || r.y > 112.0) continue;
		float e = max(r.x - 142.0, r.y - 102.0) + (grime > 0.6 ? (grime - 0.6) * 60.0 : 0.0);
		if (e < -3.0) return i;
		if (e < 0.0) return 9;
	}
	return 0;
}

vec3 plant_room_floor(int room, ivec2 ap, float b, float grime, float wear, float t) {
	if (room == 9) return ((ap.x + ap.y) & 7) == 0 ? f_litter[0] : f_moss[3];
	if (room == 1) {
		int row = floor_div(ap.y, 6);
		int sx = ap.x + (row & 1) * 7;
		ivec2 q = ivec2(sx - 14 * floor_div(sx, 14), ap.y - row * 6);
		float key = sc_hash(ivec2(floor_div(sx, 14), row), 1470);
		if (key < 0.05) return f_litter[2] * (q.y < 2 ? 0.35 : 0.6);
		vec3 brick = mix(vec3(0.20, 0.11, 0.09), vec3(0.34, 0.17, 0.115), floor(key * 4.0) / 3.0);
		if (q.x == 0 || q.y == 0) brick = vec3(0.09, 0.07, 0.065);
		else if (q.y == 1) brick *= 1.3;
		// Fuligem em placas pontilhadas.
		if (wear + (b - 0.5) * 0.12 > 0.52) brick *= grime > 0.5 ? 0.45 : 0.62;
		return brick;
	}
	if (room == 2) {
		ivec2 c = ivec2(floor_div(ap.x, 14), floor_div(ap.y, 14));
		ivec2 q = ap - c * 14;
		float key = sc_hash(c, 1471);
		if (key < 0.09) return plant_slab(ap, b) * (q.y == 0 || q.x == 0 ? 0.45 : 0.85);
		vec3 tile_c = ((c.x + c.y) & 1) == 0 ? vec3(0.37, 0.38, 0.30) : vec3(0.18, 0.27, 0.235);
		tile_c *= 0.86 + floor(key * 3.0) * 0.07;
		if (q.x == 0 || q.y == 0) tile_c = vec3(0.10, 0.125, 0.11);
		else if (q.x == 1 || q.y == 1) tile_c *= 1.18;
		if (key > 0.84 && abs(q.x - q.y + int(key * 20.0) - 18) < 1) tile_c *= 0.5; // trinca
		if (wear + (grime - 0.5) * 0.5 + (b - 0.5) * 0.08 > 0.62) tile_c *= 0.68; // encardido
		return tile_c;
	}
	// Ripas: barra clara, barra escura e dois px de água que corre por baixo, em passos. Vigas a cada 36 px.
	ivec2 q = ap - ivec2(36, 5) * ivec2(floor_div(ap.x, 36), floor_div(ap.y, 5));
	if (q.x < 3) return q.x == 0 ? f_moss[3] : (q.x == 1 ? f_moss[2] : f_litter[0]);
	if (q.y == 0) return grime > 0.66 ? vec3(0.20, 0.38, 0.31) : f_moss[3];
	if (q.y == 1) return f_moss[1];
	float flow = sc_noise(vec2(float(ap.x) / 9.0 - floor(t * 5.0) * 0.25, float(floor_div(ap.y, 5))), 1472);
	return flow > 0.72 ? vec3(0.22, 0.47, 0.54) : (flow > 0.42 ? vec3(0.07, 0.22, 0.29) : vec3(0.04, 0.14, 0.20));
}

float plant_oil(vec2 p, float grime) {
	return sc_fbm(p / 40.0 + vec2(31.0, 7.0), 1409) + (grime - 0.5) * 0.08;
}

vec3 plant_ground(ivec2 ap, ivec2 tile, ivec2 lp, float t) {
	vec2 p = vec2(ap);
	float b = sc_bayer(ap);
	// Fiadas de 22 px; chapas de 56 ou 28 px, desencontradas.
	int row = floor_div(ap.y, 22);
	int shift = int(sc_hash(ivec2(row, 3), 1401) * 56.0);
	int cx = floor_div(ap.x + shift, 56);
	ivec2 q = ivec2(ap.x + shift - cx * 56, ap.y - row * 22);
	ivec2 id = ivec2(cx * 2, row);
	int wide = 56;
	if (sc_hash(id, 1402) < 0.45) {
		wide = 28;
		if (q.x >= 28) {
			q.x -= 28;
			id.x += 1;
		}
	}
	float key = sc_hash(id, 1403);
	float wear = sc_fbm(p / 58.0, 1404);
	float grime = sc_noise(p / 11.0, 1405);
	int edge = min(min(q.x, wide - 1 - q.x), min(q.y, 21 - q.y));
	vec3 col;
	bool gone = sc_noise(vec2(id) * vec2(0.36, 0.62), 1406) + key * 0.22 > 0.83;
	int room = plant_room(p, grime);
	if (room > 0) {
		gone = false;
		col = plant_room_floor(room, ap, b, grime, wear, t);
	} else if (gone) {
		col = plant_slab(ap, b);
		// O degrau: a chapa vizinha de cima faz sombra e deixa a quina clara embaixo.
		if (q.y < 3 || q.x < 2) col *= q.y == 0 || q.x == 0 ? 0.35 : 0.62;
		else if (q.y == 21) col = f_moss[3];
	} else {
		float tone = 0.7 + key * 1.5 + (wear - 0.5) * 2.6 + (b - 0.5) * 0.5;
		int i = clamp(int(floor(tone)), 0, 3);
		col = f_moss[i];
		// Relevo antiderrapante, quase todo gasto: gotas alternadas que só sobram em parte das chapas.
		ivec2 g = ap - 6 * ivec2(floor(p / 6.0));
		bool odd = ((floor_div(ap.x, 6) + floor_div(ap.y, 6)) & 1) == 0;
		if (key > 0.42 && edge > 2 && grime + key * 0.3 > 0.62) {
			bool stud = odd ? (g.y == 2 && g.x >= 1 && g.x <= 3) : (g.x == 3 && g.y >= 1 && g.y <= 3);
			if (stud) col = f_moss[i + 1];
			else if (odd ? (g.y == 3 && g.x >= 2 && g.x <= 4) : (g.x == 4 && g.y >= 2 && g.y <= 4)) col = f_moss[max(0, i - 1)];
		}
		// Riscos de arrasto.
		int sk = ap.x + ap.y * 3 + int(key * 90.0);
		if (key < 0.3 && sk - 71 * floor_div(sk, 71) < 2 && grime > 0.45) col = f_moss[min(4, i + 2)];
		// Junta, quina clara e quina escura.
		if (q.x == 0 || q.y == 0) col = f_litter[0];
		else if (q.y == 1 || q.x == 1) col = f_moss[min(4, i + 1)];
		else if (q.y == 21 || q.x == wide - 1) col = f_moss[max(0, i - 1)] * 0.85;
		// Canto empenado: levanta e mostra o escuro de baixo.
		int curl = (wide - 1 - q.x) + (21 - q.y);
		if (key > 0.8 && curl < 7) col = curl == 6 ? f_moss[4] : (curl > 3 ? f_moss[2] : f_litter[0] * 0.6);
		// Rebites; alguns caíram e deixaram o furo enferrujado.
		ivec2 rv = ivec2(min(q.x, wide - 1 - q.x), min(q.y, 21 - q.y)) - 4;
		if (rv.x >= 0 && rv.y >= 0 && rv.x < 2 && rv.y < 2) {
			bool lost = sc_hash(id * 2 + ivec2(q.x > wide / 2 ? 1 : 0, q.y > 11 ? 1 : 0), 1407) < 0.3;
			col = lost ? f_litter[1] * (rv == ivec2(0) ? 0.35 : 0.7) : (rv == ivec2(0) ? f_moss[4] : f_moss[0]);
		}
	}
	// Ferrugem: come a partir das juntas, em manchas, e escorre da junta de cima em filetes.
	float eat = wear * 1.25 + grime * 0.5 + (edge < 4 ? 0.14 - float(edge) * 0.03 : 0.0) + (b - 0.5) * 0.09;
	// Cada chapa resiste de um jeito (key), então a mancha para na junta; o miolo alterna os três tons em torrões.
	eat += (key - 0.5) * 0.34;
	float crumb = sc_noise(p / vec2(5.0, 3.0), 1412);
	if (!gone && room == 0 && eat > 1.19 && crumb < 0.9 - (1.36 - eat) * 1.2) col = plant_rust(col, (eat - 1.19) * 7.0 + (crumb - 0.5) * 3.4);
	float drip = sc_hash(ivec2(ap.x, row), 1408);
	if (!gone && room == 0 && drip > 0.8 && wear > 0.42 && q.y > 0 && float(q.y) < (drip - 0.8) * 85.0) {
		col = mix(col, f_litter[1], float(q.y) < (drip - 0.8) * 40.0 ? 0.6 : 0.3);
	}
	// Óleo: película de borda dura. As juntas da chapa aparecem por baixo (um buraco as cortaria); a beira de cima tem um fio
	// de luz de 1 px e o miolo tem lascas deitadas de reflexo e a mancha furta-cor.
	float oil = plant_oil(p, grime);
	if (oil > 0.745) {
		float dash = sc_hash(ivec2(floor_div(ap.x + (ap.y & 7) * 3, 9), ap.y), 1413);
		col = col * 0.46 + vec3(0.010, 0.030, 0.045);
		if (plant_oil(p - vec2(0.0, 1.0), sc_noise((p - vec2(0.0, 1.0)) / 11.0, 1405)) <= 0.745) col = vec3(0.24, 0.35, 0.40);
		else if (dash < 0.05 && oil > 0.755) col = vec3(0.17, 0.27, 0.33);
		else if (oil > 0.79 && grime > 0.56 && b > 0.4) col += grime > 0.68 ? vec3(0.02, 0.07, 0.08) : vec3(0.08, 0.03, 0.10);
	} else if (oil > 0.733) {
		col *= b > 0.5 ? 0.6 : 0.8; // a chapa em volta fica engordurada
	} else if (oil > 0.70 && sc_hash(ap >> 1, 1410) > 0.92) {
		col *= 0.45;
	}
	// Base do gerador, embutida no piso, e a luz do setor.
	float glow = 0.0;
	for (int i = 0; i < 4; i++) {
		vec2 r = p - plant_gen[i].xy;
		if (abs(r.x) > PLANT_LIGHT || abs(r.y) > PLANT_LIGHT) continue;
		float d = length(r);
		if (d < 44.0) {
			vec4 base = texelFetch(plant_art, ivec2(r) + ivec2(336, 120), 0);
			if (base.a > 0.5) col = base.rgb;
			else if (d < 34.0 + grime * 9.0) col *= 0.72; // fuligem e chapa afundada em volta do bloco
		}
		if (plant_gen[i].z > 0.5) {
			// Degraus pontilhados; a lâmpada falha um passo de vez em quando.
			float power = sc_hash(ivec2(int(t * 9.0), i), 1411) < 0.06 ? 0.75 : 1.0;
			glow = max(glow, floor(clamp((1.0 - d / PLANT_LIGHT) * 1.7, 0.0, 1.0) * 5.0 * power + b) / 5.0);
		}
	}
	col = plant_cables(col, ap, tile, lp, t);
	if (glow > 0.0) col *= mix(vec3(1.0), vec3(2.15, 1.7, 1.08), glow);
	// Encontro com a parede: rodapé escuro, sujeira e a ferrugem lavada.
	if (kind_at(tile + ivec2(0, -1)) == WALL) {
		if (lp.y < 2) col = lp.y == 0 ? f_litter[0] * 0.5 : col * 0.4;
		else if (float(lp.y) < 3.0 + drip * 9.0 && drip > 0.55) col = mix(col, f_litter[1] * 0.7, 0.5);
	}
	float s = wall_shadow(ap, tile, lp) * 0.9;
	return col * mix(vec3(1.0), SC_SHADE * 0.8 * f_shade, s * 0.85);
}

// Galpão: a cara ocupa 24 px (um tile e meio) de telha ondulada com cano, vigia e porta de serviço; o alto é a laje técnica
// com dutos. O cano e a telha correm sem emenda de um tile para o outro.
vec3 plant_wall(ivec2 ap, ivec2 tile, ivec2 lp, float t) {
	bool s1 = kind_at(tile + ivec2(0, 1)) == WALL;
	bool s2 = kind_at(tile + ivec2(0, 2)) == WALL;
	int up = !s1 ? 15 - lp.y : (!s2 ? 31 - lp.y : 99); // altura acima do pé
	bool w = kind_at(tile + ivec2(-1, 0)) == WALL;
	bool e = kind_at(tile + ivec2(1, 0)) == WALL;
	float b = sc_bayer(ap);
	float grime = sc_noise(vec2(ap) / 9.0, 1450);
	vec3 col;
	if (up < 24) {
		int fl = ap.x & 3;
		int foot_y = ap.y + up;
		col = fl == 0 ? f_moss[3] : (fl == 1 ? f_moss[2] : (fl == 2 ? f_moss[1] : f_moss[0]));
		if (up > 20) col = up == 23 ? f_moss[4] : (up == 21 ? f_litter[0] : f_moss[3]); // calha
		else if (up > 17) col *= 0.62; // sombra da calha
		// Ferrugem que escorre da calha e sobe do pé.
		float run = sc_hash(ivec2(ap.x, foot_y), 1451);
		if (up <= 20 && run > 0.72 && float(20 - up) < (run - 0.72) * 70.0) col = mix(col, f_litter[1], 0.62);
		if (up < 5 && grime + float(4 - up) * 0.09 > 0.55) col = plant_rust(col, 1.2 + b);
		// Remendo de chapa lisa, um a cada poucos tiles.
		int pc = floor_div(ap.x, 24);
		int px = ap.x - pc * 24;
		float ph = sc_hash(ivec2(pc, foot_y), 1452);
		if (ph < 0.26 && px > 2 && px < 19 && up > 3 && up < 18) {
			// Exaustor: moldura e pás paradas.
			vec2 r = vec2(float(px) - 10.5, float(up) - 10.5);
			float d = length(r);
			col = f_moss[2];
			if (px == 3 || up == 17) col = f_moss[4];
			if (px == 18 || up == 4) col = f_moss[0];
			if (d < 6.0) {
				float blade = fract(atan(r.y, r.x) / 6.2832 * 5.0 + d * 0.05);
				col = blade < 0.45 ? f_moss[3] : f_litter[0];
				if (d < 1.6) col = f_litter[1];
			} else if (d < 7.0) {
				col = f_litter[0];
			}
		} else if (ph > 0.8 && px > 4 && px < 17 && up < 19) {
			// Porta de serviço, com a luz de emergência vermelha em passos.
			col = px == 5 || px == 16 || up == 18 ? f_litter[0] : (px == 6 ? f_moss[3] : f_moss[1] * 0.85);
			if (up > 10 && up < 15 && px > 8 && px < 14) col = f_litter[0];
			if (px == 14 && up == 8) col = f_moss[4];
			if (up == 17 && px > 8 && px < 13) col = fract(t * 0.5 + ph * 9.0) < 0.5 ? vec3(0.95, 0.24, 0.14) : vec3(0.28, 0.07, 0.05);
		} else if (up >= 7 && up <= 11) {
			// Cano que corre a parede, com flange a cada 24 px.
			col = up == 11 ? f_moss[3] : (up == 10 ? f_moss[4] : (up == 9 ? f_moss[3] : (up == 8 ? f_moss[1] : f_litter[0])));
			if (px <= 2) col = up == 11 || up == 10 ? f_moss[4] : (px == 2 ? f_litter[0] : f_moss[2]);
			if (grime > 0.66) col = mix(col, f_litter[1], 0.6);
		}
		if (up == 0) col = f_litter[0] * 0.6;
	} else {
		// Laje técnica: chapas largas, manchas, dutos retangulares e o ressalto da beira.
		ivec2 c = ivec2(floor_div(ap.x, 20), floor_div(ap.y, 16));
		ivec2 q = ap - c * ivec2(20, 16);
		float key = sc_hash(c, 1453);
		int i = key < 0.5 ? 0 : 1;
		col = f_moss[i];
		if (q.x == 0 || q.y == 0) col = f_litter[0];
		else if (q.x == 1 || q.y == 1) col = f_moss[i + 1];
		if (grime * 0.7 + sc_noise(vec2(ap) / 30.0, 1454) * 0.7 > 0.94) col = plant_rust(col, 0.7 + b * 0.9);
		if (key > 0.62 && q.x > 3 && q.x < 17 && q.y > 3 && q.y < 14) {
			// Grelha de ventilação com a caixa em relevo.
			col = q.y == 4 || q.x == 4 ? f_moss[4] : (q.y == 13 || q.x == 16 ? f_litter[0] : ((q.y & 1) == 0 ? f_moss[2] : f_litter[0]));
		}
		if (kind_at(tile + ivec2(0, -1)) != WALL && lp.y < 3) col = lp.y == 1 ? f_moss[4] : f_moss[1];
		if (up == 24) col = f_litter[0];
	}
	if (!w && lp.x < 2) col = lp.x == 0 ? f_litter[0] : (up < 24 ? f_moss[2] : f_moss[4]);
	if (!e && lp.x > 13) col = lp.x == 15 ? f_litter[0] : f_moss[1];
	return col;
}

// Tanque de óleo: mureta de concreto, lábio enferrujado e óleo preto com a película que desliza em passos.
vec3 plant_sump(ivec2 ap, float d, float t) {
	float b = sc_bayer(ap);
	if (d < 3.0) return d < 1.0 ? f_litter[2] * 1.15 : f_litter[2] * (0.62 + b * 0.16);
	if (d < 4.5) return f_litter[1] * 0.5;
	vec2 p = vec2(ap);
	float n = sc_fbm(p / 26.0 + vec2(floor(t * 4.0) * 0.012, 0.0), 1460);
	vec3 col = d < 7.0 ? vec3(0.02, 0.03, 0.035) : (n > 0.5 ? vec3(0.045, 0.062, 0.078) : vec3(0.032, 0.045, 0.058));
	// Reflexos deitados que andam 1 px por passo e se juntam nas faixas claras; a película roxa fica nas beiras delas.
	int slide = ap.x + (ap.y & 3) * 5 + int(floor(t * 3.0)) * ((ap.y & 1) * 2 - 1);
	float dash = sc_hash(ivec2(floor_div(slide, 11), ap.y), 1461);
	if (d > 6.0 && dash < (n > 0.55 ? 0.12 : 0.025)) col = n > 0.6 ? vec3(0.22, 0.33, 0.39) : vec3(0.13, 0.20, 0.25);
	else if (abs(n - 0.55) < 0.012 && b > 0.5) col = vec3(0.20, 0.13, 0.23);
	return col;
}
