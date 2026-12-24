// Céu do Ginásio de Violet, comum ao mapa (terrain_violet.gdshaderinc) e à arena do Falkner (violet_floor.gdshader): a cidade de
// Violet lá embaixo, os dois andares de nuvem, a madeira clara, o beiral vidrado e a corrente de ar. Tudo em px de arte.
// `aerie_cam`: centro da vista (px de arte); o que está longe acompanha a vista e por isso parece fundo.
// `aerie_wind`: corrente deitada e em pé agora (−1 a 1; o sinal é o rumo) e o aviso das duas (o mesmo sinal).
// `aerie_run`: px de arte que cada corrente já soprou, para os riscos não saltarem quando ela muda.

uniform vec2 aerie_cam = vec2(0.0);
uniform vec4 aerie_wind = vec4(0.0);
uniform vec2 aerie_run = vec2(0.0);

const vec3 VA_INK = vec3(0.150, 0.105, 0.270);
const vec3 VA_GLAZE[5] = vec3[5](vec3(0.180, 0.140, 0.390), vec3(0.260, 0.225, 0.560), vec3(0.370, 0.335, 0.710), vec3(0.525, 0.490, 0.840), vec3(0.760, 0.740, 0.970));
const vec3 VA_HAZE = vec3(0.560, 0.735, 0.900);
const vec3 VA_CLOUD[4] = vec3[4](vec3(0.640, 0.720, 0.890), vec3(0.780, 0.845, 0.955), vec3(0.905, 0.940, 0.990), vec3(1.000, 0.985, 0.945));
const vec3 VA_FIELD[5] = vec3[5](vec3(0.330, 0.560, 0.400), vec3(0.420, 0.650, 0.420), vec3(0.560, 0.740, 0.450), vec3(0.730, 0.780, 0.480), vec3(0.260, 0.460, 0.390));

// A cidade vista de cima: campos em retalho, bosques, o rio, ruas claras e os telhados violeta com a sombra deles.
vec3 va_city(vec2 q) {
	ivec2 i = ivec2(q);
	vec2 w = q + vec2(sc_noise(q / 23.0, 2101), sc_noise(q / 23.0, 2102)) * 9.0;
	ivec2 plot = ivec2(floor(w / vec2(46.0, 30.0)));
	float key = sc_hash(plot, 2103);
	vec3 col = VA_FIELD[int(key * 3.99)];
	if (key > 0.5 && mod(floor(key > 0.75 ? w.x : w.y), 5.0) < 1.0) col *= 0.93; // sulcos da lavoura
	float grove = sc_fbm(q / 40.0, 2104);
	if (grove > 0.60) {
		vec2 c = floor(q / 7.0);
		vec2 l = q - c * 7.0 - vec2(3.0 + floor(sc_hash(ivec2(c), 2105) * 2.0), 3.0);
		col = length(l) < 3.2 ? (l.x + l.y < -1.0 ? VA_FIELD[1] : VA_FIELD[0] * 0.86) : VA_FIELD[4] * 0.84;
	}
	float town = sc_fbm(q / 74.0 + 7.0, 2106);
	if (town > 0.55) {
		vec2 b = floor(q / vec2(17.0, 15.0));
		vec2 l = q - b * vec2(17.0, 15.0);
		float k = sc_hash(ivec2(b), 2107);
		col = vec3(0.820, 0.790, 0.690);
		if (l.x > 2.0 && l.y > 2.0) col = VA_FIELD[2];
		if (k > 0.38) {
			vec2 s = vec2(8.0 + floor(k * 5.0), 7.0 + floor(fract(k * 7.0) * 4.0));
			vec2 h = l - vec2(3.0, 3.0);
			if (h.x >= 2.0 && h.y >= 2.0 && h.x < s.x + 2.0 && h.y < s.y + 2.0) col = VA_FIELD[4] * 0.8;
			if (h.x >= 0.0 && h.y >= 0.0 && h.x < s.x && h.y < s.y) {
				int tone = h.y < floor(s.y * 0.5) ? 3 : 1;
				col = k > 0.86 ? (tone == 3 ? vec3(0.90, 0.60, 0.48) : vec3(0.70, 0.40, 0.38)) : VA_GLAZE[tone];
				if (h.y == floor(s.y * 0.5)) col = VA_GLAZE[4];
			}
		}
	}
	float river = abs(q.y - 40.0 - sin(q.x / 71.0) * 34.0 - sc_noise(vec2(q.x / 29.0, 3.0), 2108) * 18.0);
	if (river < 11.0) col = river > 9.5 ? vec3(0.86, 0.84, 0.68) : (((i.x + i.y * 3) % 17) < 2 ? vec3(0.62, 0.86, 0.95) : vec3(0.340, 0.620, 0.820));
	return mix(col, VA_HAZE, 0.50);
}

// Andar de nuvem: -1 fora dela; de 0 a 3 os tons, com a luz do noroeste.
int va_puff(vec2 q, float thr, int s) {
	float n = sc_fbm(q / vec2(58.0, 31.0), s);
	if (n < thr) return -1;
	float up = sc_fbm((q - vec2(5.0, 7.0)) / vec2(58.0, 31.0), s);
	return up < thr ? 3 : (n - up > 0.015 ? 2 : (n - up > -0.03 ? 1 : 0));
}

vec3 va_far(vec2 p, float t) {
	vec2 q = floor(p - floor(aerie_cam * 0.72));
	float drift = floor(t * 2.0);
	vec2 low = floor(p - floor(aerie_cam * 0.52)) + vec2(-drift, 0.0);
	// A sombra das nuvens corre pelos campos.
	vec3 col = va_city(q);
	if (va_puff(low + vec2(-16.0, -26.0), 0.585, 2110) >= 0) col *= vec3(0.80, 0.84, 0.93);
	int c = va_puff(low, 0.585, 2110);
	if (c >= 0) col = mix(col, VA_CLOUD[c], 0.86);
	return col;
}

// Tábua clara lavada de sol: `l` dentro dela (x ao longo), `size`, `key` sorteada, `g` posição do veio; `pal`: f_moss.
vec3 va_plank(ivec2 ap, vec2 l, vec2 size, float key, vec2 g) {
	int tone = key < 0.14 ? 1 : (key < 0.80 ? 2 : 3);
	float grain = sc_noise(vec2(g.x / 17.0, g.y / 1.6 + key * 90.0), 2120);
	if (grain > 0.82) tone -= 1;
	else if (grain < 0.14) tone += 1;
	vec3 col = f_moss[clamp(tone, 1, 4)];
	vec2 e = size - l;
	if (e.y < 1.0 || e.x < 1.0) return f_moss[0];
	if (l.y < 1.0) col = mix(col, f_moss[4], 0.6);
	if ((abs(l.x - 2.5) < 0.6 || abs(e.x - 2.5) < 0.6) && abs(l.y - floor(size.y * 0.5)) < 0.6) col = f_moss[0];
	if (sc_fbm(vec2(ap) / vec2(61.0, 47.0), 2121) > 0.60) col = mix(col, f_moss[4], 0.28);
	return col;
}

vec3 va_boards(ivec2 ap, bool upright) {
	vec2 p = upright ? vec2(ap.yx) + 0.5 : vec2(ap) + 0.5;
	float row = floor(p.y / 10.0);
	float wide = 62.0 + sc_hash(ivec2(int(row), 2), 2122) * 50.0;
	float u = p.x + sc_hash(ivec2(int(row), 3), 2123) * 120.0;
	float id = floor(u / wide);
	return va_plank(ap, vec2(u - id * wide, p.y - row * 10.0), vec2(wide, 10.0), sc_hash(ivec2(int(id), int(row)), 2124), vec2(u, p.y));
}

// Beiral visto de frente, `d` px abaixo da beira do piso: capas de telha, a testeira com as pontas das vigas, a mão-francesa e os
// esteios que somem na bruma. x < 0: já é céu.
vec3 va_eave(ivec2 ap, float d, float b) {
	float x = mod(float(ap.x), 6.0);
	if (d < 1.0) return VA_GLAZE[4];
	if (d < 6.0) {
		if (x < 1.0 || (d >= 5.0 && (x < 2.0 || x > 4.0))) return VA_INK;
		return VA_GLAZE[d < 3.0 ? 3 : (x < 3.0 ? 2 : 1)];
	}
	if (d < 7.0) return VA_INK;
	float k = mod(float(ap.x), 24.0);
	if (d < 13.0) {
		if (k < 6.0) return d < 8.0 || k < 1.0 ? f_moss[3] : (k > 4.0 || d > 11.0 ? f_moss[0] * 0.7 : f_moss[2]);
		return d < 8.0 ? f_moss[1] : f_moss[0] * (d > 11.0 ? 0.62 : 0.86);
	}
	float fade = (d - 13.0) / 32.0;
	if (fade > b * 0.55 + 0.45) return vec3(-1.0);
	vec3 col = vec3(-1.0);
	float brace = abs(k - 3.0) - (d - 13.0);
	if (k < 6.0) col = k < 2.0 ? f_moss[1] : f_moss[0] * 0.66;
	else if (abs(brace) < 2.0 && d < 24.0) col = f_moss[0] * 0.75;
	else if (d < 17.0) col = VA_INK * 1.3;
	return col.x < 0.0 ? col : mix(col, VA_HAZE, clamp(floor(fade * 5.0) / 5.0, 0.0, 0.8));
}

// Corrente de ar por cima do que já foi pintado: `along` e `v` são px de arte ao longo dela e a partir do eixo dela.
vec3 va_wind(vec3 col, float along, float v, float half_w, float now, float soon, float run, float b, float t, bool sky) {
	float edge = half_w - abs(v);
	if (soon != 0.0) {
		// Aviso: divisas que correm no rumo, com o contorno escuro para valer no claro e no céu.
		float w = fract((along * sign(soon) + abs(v) - floor(t * 15.0) * 4.0) / 44.0) * 44.0;
		if (edge > 4.0 && w < 9.0) return w < 2.0 || w >= 7.0 ? VA_INK : (abs(soon) > 0.5 ? vec3(1.0, 0.99, 0.90) : VA_GLAZE[4]);
	}
	float k = abs(now);
	if (k > 0.02) {
		float s = along - run;
		col = mix(col, vec3(0.900, 0.970, 1.000), (sky ? 0.30 : 0.20) * k);
		float row = floor((v + sin(s / 37.0) * 3.0) / 2.0);
		float lane = sc_hash(ivec2(int(row), 11), 2130);
		float dash = fract(s / 120.0 + lane * 7.0);
		if (lane < 0.46 && dash < 0.34 * k) col = mix(col, vec3(1.0), dash < 0.05 || dash > 0.29 ? 0.45 : 0.88);
		// A borda enrola: quem olha sabe onde a corrente acaba.
		float curl = 3.0 + sin(s / 9.0) * 2.0;
		if (edge < curl) col = mix(col, edge > curl - 1.5 ? VA_GLAZE[2] : vec3(1.0), 0.80 * k);
	} else if (soon == 0.0 && edge < 2.0 && mod(floor(along), 14.0) < 5.0) {
		col = mix(col, sky ? vec3(1.0) : VA_GLAZE[2], 0.62); // calma: só o tracejado de onde ela passa
	}
	return col;
}
