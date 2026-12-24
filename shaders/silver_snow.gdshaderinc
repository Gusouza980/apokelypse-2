// O que o terreno (terrain_silver) e a arena do Red (silver_floor) têm em comum: a neve que se solta e descobre a rocha, e o mar de
// nuvens em volta do alto da montanha. `sv_snow`: 256 × 256 células de 8 px de mundo (scripts/silver_snow.gd), 1 = coberto.

uniform sampler2D sv_house : source_color, filter_nearest, repeat_disable;
uniform sampler2D sv_snow : filter_linear, repeat_disable;
uniform vec2 sv_origin = vec2(1e7); // canto da janela de neve, em px de arte

const vec3 SV_INK = vec3(0.102, 0.078, 0.157);

vec3 sv_cell(ivec2 q, int col, int row) {
	return texelFetch(sv_house, ivec2(col * 128 + (q.x & 127), row + (q.y & 127)), 0).rgb;
}

float sv_cover(vec2 p) {
	vec2 u = (p - sv_origin) / 1024.0;
	if (u.x < 0.0 || u.y < 0.0 || u.x > 1.0 || u.y > 1.0) return 1.0;
	return texture(sv_snow, u).r;
}

// Neve, ou a rocha de baixo com o beiço da placa em volta. `z`: trecho (coluna de silver_house).
vec3 sv_surface(ivec2 ap, int z, float b) {
	vec2 p = vec2(ap) + 0.5;
	ivec2 q = ap;
	if (z == 2 || z == 3) {
		q.y += int(floor(sc_noise(p / vec2(118.0, 74.0), 3210) * 46.0));
		q.x += int(floor(sc_noise(p / vec2(90.0, 130.0), 3211) * 30.0));
	}
	vec3 snow = sv_cell(q, z, 48);
	float v = sv_cover(p);
	if (v > 0.99) return snow;
	float n = (sc_noise(p / 5.0, 3212) - 0.5) * 0.42;
	if (v + n > 0.5) {
		if (sv_cover(p + vec2(0.0, 2.0)) + n <= 0.5) return sv_cell(q, z, 48) * 0.45 + vec3(0.02, 0.0, 0.08); // a espessura da placa
		if (sv_cover(p + vec2(0.0, 4.0)) + n <= 0.5 || sv_cover(p + vec2(2.0, 1.0)) + n <= 0.5) return min(snow * 1.12 + 0.05, vec3(1.0));
		if (sv_cover(p - vec2(0.0, 1.5)) + n <= 0.5) return snow * 0.8;
		return snow;
	}
	vec3 rock = sv_cell(ap, z, 176);
	if (sv_cover(p - vec2(0.0, 4.0)) + n > 0.5 || sv_cover(p - vec2(3.0, 0.0)) + n > 0.5) rock *= 0.55; // sombra do beiço
	return b < (v + n) * 0.9 ? mix(rock, snow, 0.75) : rock; // a neve que volta, em pontilhado
}

// Mar de nuvens visto de cima, com o topo aceso. `high`: 0 na encosta (alvorada), 1 no cume (sol nascendo).
vec3 sv_sky(vec2 p, float t, float high, float b) {
	vec2 w = vec2(t * 2.2, 0.0);
	float h = sc_fbm((p + w) / vec2(74.0, 34.0), 3220);
	float up = sc_fbm((p + w + vec2(-5.0, -6.0)) / vec2(74.0, 34.0), 3220);
	float fine = sc_noise((p + w * 1.6) / vec2(15.0, 8.0), 3222);
	float v = h * 3.4 + (h - up) * 13.0 + (fine - 0.5) * 0.9 - 0.1 + (b - 0.5) * 0.55;
	int s = int(clamp(floor(v), 0.0, 4.0));
	vec3 low[5] = vec3[5](vec3(0.31, 0.27, 0.48), vec3(0.44, 0.36, 0.58), vec3(0.65, 0.48, 0.66), vec3(0.88, 0.66, 0.72), vec3(0.99, 0.86, 0.82));
	vec3 top[5] = vec3[5](vec3(0.38, 0.27, 0.47), vec3(0.58, 0.37, 0.54), vec3(0.83, 0.52, 0.53), vec3(0.97, 0.74, 0.56), vec3(1.0, 0.92, 0.72));
	return mix(low[s], top[s], high);
}
