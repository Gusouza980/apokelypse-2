// Ilhas Redemoinho (J14): o que o chão do mapa (terrain_whirl.gdshaderinc) e o da arena (whirl_floor.gdshader) têm em comum: as cores,
// a água funda, o limo que brilha e o redemoinho. O giro do redemoinho vem do jogo (`wl_turn`, em rad): ele desacelera e para antes
// de trocar de par, e volta para o outro lado.

const vec3 WL_INK = vec3(0.035, 0.030, 0.082);
const vec3 WL_WATER[5] = vec3[5](vec3(0.022, 0.050, 0.118), vec3(0.035, 0.110, 0.190), vec3(0.055, 0.200, 0.280), vec3(0.120, 0.360, 0.410), vec3(0.300, 0.600, 0.620));
const vec3 WL_FOAM = vec3(0.862, 0.918, 0.957);
const vec3 WL_GLOW = vec3(0.225, 0.830, 0.690);
// WhirlArt.HUES
const vec3 WL_HUE[7] = vec3[7](vec3(0.965, 0.906, 0.741), vec3(1.0, 0.694, 0.306), vec3(0.525, 0.784, 1.0), vec3(1.0, 0.576, 0.824), vec3(0.576, 0.937, 0.486), vec3(0.804, 0.651, 1.0), vec3(0.933, 0.965, 1.0));

uniform float wl_turn = 0.0;

// Teia de luz que a água projeta no fundo: 0 a 1, em linhas finas.
float wl_caustic(vec2 p, float t) {
	float a = sc_noise(p / 13.0 + vec2(t * 0.11, t * 0.05), 3101);
	float b = sc_noise(p / 13.0 + vec2(-t * 0.07, t * 0.10) + 7.3, 3102);
	return 1.0 - smoothstep(0.0, 0.055, abs(a - b));
}

vec3 wl_water(vec2 p, float b, float t, float deep) {
	float n = sc_noise(vec2(p.x / 15.0 + t * 0.16, p.y / 6.0), 3103) + sc_noise(vec2(p.x / 6.0 - t * 0.30, p.y / 3.0), 3104) * 0.45;
	float v = clamp(floor(n * 2.7 - deep + b * 0.7), 0.0, 3.0);
	return n > 1.22 ? WL_WATER[4] : WL_WATER[int(v)];
}

// O redemoinho com o meio em `m` = 0 (px de arte). `hue`: a cor de aonde ele leva; `live`: 0 parado, 1 girando; `r0`: raio da água.
// Alfa 0: fora dele. De fora para dentro: beira de pedra gasta, água que cai em braços de espuma e o olho escuro.
vec4 wl_whirl(vec2 m, float r0, vec3 hue, float live, float b, float t) {
	float r = length(m);
	float ang = atan(m.y, m.x);
	float lip = r0 + 1.5 * sin(ang * 5.0 + 1.0) + 1.2 * sin(ang * 11.0);
	if (r > lip + 7.0) return vec4(0.0);
	if (r > lip) {
		float k = r - lip;
		float seg = fract(ang * 2.5465 + 0.02 * sin(r)); // 16 pedras
		if (seg < 0.055 || k > 6.0) return vec4(WL_INK * 1.6, 1.0);
		float v = 2.2 - m.y / r * -1.0 * 0.0 - (m.x + m.y) / r * 0.9 + (sc_noise(m / 3.0 + 40.0, 3110) - 0.5) * 1.6 + (k > 4.6 ? 0.8 : 0.0);
		vec3 st = v < 1.0 ? vec3(0.20, 0.19, 0.32) : (v < 2.0 ? vec3(0.32, 0.33, 0.47) : (v < 3.0 ? vec3(0.45, 0.50, 0.60) : vec3(0.63, 0.70, 0.74)));
		if (seg > 0.44 && seg < 0.62 && k > 2.0 && k < 4.4) st = mix(st, hue, 0.35 + 0.65 * live); // a marca acesa em cada pedra
		return vec4(st, 1.0);
	}
	float u = r / r0;
	float eye = 0.20;
	float arm = ang + 3.4 * log(max(u, 0.05)) * (1.0) - wl_turn;
	float a3 = abs(fract(arm * 0.47746) - 0.5) * 2.0; // 3 braços
	float thick = 0.20 + 0.14 * sc_noise(vec2(ang * 3.0, r / 4.0 + t * 2.0), 3111);
	vec3 col = WL_WATER[int(clamp(floor(u * 3.6 + b * 0.8 - 0.3), 0.0, 3.0))];
	if (u < eye) {
		col = r < eye * r0 - 2.0 ? WL_WATER[0] * 0.6 : mix(hue, WL_FOAM, 0.35);
		if (live < 0.5 && r >= eye * r0 - 2.0) col = WL_WATER[2];
	} else {
		float f = a3 - (1.0 - thick * (0.55 + 0.75 * u));
		if (live > 0.5 || u > 0.86) {
			if (f > 0.10) col = WL_FOAM;
			else if (f > 0.0) col = hue;
			else if (f > -0.10 && b > 0.45) col = hue * 0.55;
		} else if (f > 0.06 && b > 0.4) {
			col = WL_WATER[3];
		}
		if (r > lip - 2.2) col = mix(WL_FOAM, hue, 0.35);
		else if (r > lip - 4.0) col = WL_WATER[1];
	}
	return vec4(col, 1.0);
}
