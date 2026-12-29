// Sombras longas do HD-2D (plano 2026-12-29-hd2d-nivel-2-floresta), usadas pelo chão (terrain.gdshader) e pelo mato
// (scenery_deco.gdshader). Quem inclui define antes: ART, WALL, `veil`, kind_at(tile) e tree_at(tile), além de scenery_common.

// Sol baixo de cima-esquerda. LOW_SUN = quanto a sombra anda no chão (px de arte) por px de altura
// do que a projeta; árvore e muro usam o mesmo vetor, então todas as sombras correm na mesma direção.
const vec2 LOW_SUN = vec2(0.62, 0.42);
const float TREE_TOP = 66.0; // altura da árvore mais alta do conjunto da floresta (o pinheiro)
const float CROWN_R = 27.0; // meia largura da copa mais larga
const float WALL_TOP = 30.0; // altura do muro, só para a sombra
const vec3 LONG_SHADE = vec3(0.46, 0.52, 0.66);
// Por silhueta (ClearingMap.tree_index: hash 51): meia largura do tronco, altura do meio da copa e os raios dela.
const vec4 CROWN[6] = vec4[6](vec4(4.0, 40.0, 24.0, 19.0), vec4(3.0, 8.0, 19.0, 60.0), vec4(4.0, 35.0, 27.0, 17.0),
	vec4(3.0, 40.0, 22.0, 17.0), vec4(4.0, 27.0, 23.0, 13.0), vec4(3.0, 39.0, 17.0, 19.0));

// Sombra longa das árvores: desfaz a projeção do sol (altura `h` e lado `x` do ponto que cobre o pixel) e pergunta se ele cai no
// tronco ou na copa daquela silhueta. Só olha as fileiras e colunas de tile de onde a sombra pode vir (~8 leituras).
float long_tree_shadow(ivec2 ap, float b) {
	float s = 0.0;
	vec2 p = vec2(ap) + 0.5;
	float leaf = sc_noise(p / 4.5, 241) - 0.5; // recorte das folhas na borda da copa e frestas no miolo
	int row0 = int(ceil((p.y - TREE_TOP * LOW_SUN.y - 14.0) / 16.0));
	int row1 = int(floor((p.y + 3.0 - 14.0) / 16.0));
	for (int ty = row0; ty <= row1; ty++) {
		float dy = p.y - float(ty * ART) - 14.0; // do pé da árvore (tile·16 + (8, 14)) para baixo
		float h = max(dy, 0.0) / LOW_SUN.y;
		float x0 = p.x - h * LOW_SUN.x - 8.0;
		float reach = h < 8.0 ? 9.0 : CROWN_R + 2.0;
		int col1 = int(floor((x0 + reach) / 16.0));
		for (int tx = int(ceil((x0 - reach) / 16.0)); tx <= col1; tx++) {
			ivec2 tt = ivec2(tx, ty);
			if (!tree_at(tt)) {
				continue;
			}
			if (veil.z > 0.0 && distance((vec2(tt * ART) + vec2(8.0, 14.0)) * SC_PX, veil.xy) <= veil.z) {
				continue;
			}
			float x = x0 - float(tx * ART);
			int shape = int(sc_hash(tt, 51) * 6.0) % 6;
			vec4 c = CROWN[shape];
			// Contato: elipse curta em volta das raízes.
			vec2 foot = vec2(p.x - float(tx * ART) - 9.0, dy) / vec2(9.0, 3.2);
			if (dot(foot, foot) < 1.0 - b * 0.3) {
				s = 1.0;
			}
			if (dy >= 0.0 && h < c.y && abs(x) < c.x) {
				s = 1.0;
			}
			float e; // < 1 dentro da copa
			if (shape == 1) {
				e = h < c.y ? 2.0 : abs(x) / max(c.z * (1.0 - (h - c.y) / c.w), 0.01) + mod(h, 12.0) * 0.02;
			} else {
				vec2 d = vec2(x, h - c.y) / c.zw;
				e = dot(d, d);
				if (shape == 3 && h > c.y) {
					e += max(0.0, 1.0 - abs(x) / 5.0) * (h - c.y) * 0.09; // copa dividida em duas
				}
			}
			e += leaf * 0.5;
			if (e < 1.0 - b * 0.22) {
				s = max(s, leaf > 0.27 ? 0.5 : 0.92);
			}
		}
	}
	return s;
}

// Sombra longa dos muros: caminha do pixel em direção ao sol pelas bordas de tile e para no primeiro muro. No alcance são no
// máximo 3 tiles. A borda da sombra é pontilhada.
float long_wall_shadow(ivec2 tile, ivec2 lp, float b) {
	vec2 next = (vec2(lp) + 0.5) / LOW_SUN; // altura em que o raio cruza a próxima borda, em x e em y
	vec2 span = float(ART) / LOW_SUN;
	float top = WALL_TOP - b * 5.0;
	ivec2 q = tile;
	for (int i = 0; i < 3; i++) {
		float h = min(next.x, next.y);
		if (h > top) {
			return 0.0;
		}
		if (next.x < next.y) {
			q.x--;
			next.x += span.x;
		} else {
			q.y--;
			next.y += span.y;
		}
		if (kind_at(q) == WALL) {
			return h < 5.0 ? 1.0 : 0.9; // mais fechada junto do pé
		}
	}
	return 0.0;
}
