// A água com nível do Lago da Fúria (J10): paleta, terra, água e o aviso da maré. Usada pelo mapa (terrain_rage.gdshaderinc) e pela
// arena (rage_floor.gdshader); quem inclui declara f_moss (capim e lama, 5 tons) e f_litter (areia, 4 tons).

uniform float rg_level = 0.30;
uniform float rg_next = 0.30;
uniform float rg_tell = 0.0;

const float RG_WADE = 0.07;
const vec3 RG_INK = vec3(0.035, 0.050, 0.070);
const vec3 RG_DEEP[4] = vec3[4](vec3(0.043, 0.094, 0.137), vec3(0.063, 0.145, 0.192), vec3(0.098, 0.216, 0.259), vec3(0.204, 0.373, 0.404));
const vec3 RG_SHOAL[4] = vec3[4](vec3(0.176, 0.345, 0.345), vec3(0.251, 0.447, 0.424), vec3(0.365, 0.557, 0.506), vec3(0.557, 0.722, 0.655));
const vec3 RG_FOAM = vec3(0.800, 0.898, 0.875);
const vec3 RG_WOOD[5] = vec3[5](vec3(0.094, 0.078, 0.082), vec3(0.196, 0.157, 0.141), vec3(0.314, 0.251, 0.212), vec3(0.443, 0.365, 0.302), vec3(0.588, 0.502, 0.416));
const vec3 RG_PINE[5] = vec3[5](vec3(0.027, 0.055, 0.067), vec3(0.047, 0.094, 0.098), vec3(0.075, 0.145, 0.129), vec3(0.118, 0.208, 0.169), vec3(0.200, 0.302, 0.227));

// Anel de gota de chuva; 1 na linha do anel.
float rg_drop(vec2 p, float t, float size, int seed) {
	vec2 c = floor(p / size);
	float k = sc_hash(ivec2(c), seed);
	float u = fract(t * (0.9 + 0.5 * k) + k * 9.0);
	vec2 at = (c + 0.3 + 0.4 * vec2(k, fract(k * 7.0))) * size;
	float r = length((p - at) * vec2(1.0, 1.9));
	return u < 0.55 && abs(r - u * 11.0) < 0.75 ? 1.0 : 0.0;
}

vec3 rg_land(vec2 p, ivec2 ap, float h, float b, float t) {
	float n = sc_fbm(p / vec2(33.0, 21.0), 2710);
	float grain = sc_noise(p / vec2(3.0, 2.0), 2711);
	float grass = h + (n - 0.5) * 0.22 + (sc_noise(p / 5.0, 2712) - 0.5) * 0.07;
	vec3 col;
	if (grass > 0.80) { // capim batido pela chuva: moitas deitadas para o mesmo lado
		vec2 q = vec2(p.x + p.y * 0.6, p.y);
		float cell = sc_noise(q / vec2(4.0, 2.4), 2713);
		float v = 1.1 + (n - 0.5) * 4.5 + (cell - 0.42) * 3.2;
		if (grass < 0.83) v = min(v, 1.0);
		if (sc_noise(p / vec2(11.0, 8.0), 2714) > 0.72) v += cell > 0.55 ? 1.0 : -0.6;
		col = f_moss[int(clamp(floor(v + (b - 0.5) * 0.6), 0.0, 4.0))];
	} else if (grass > 0.70) { // lama: a faixa que a cheia grande lambe
		float v = 0.9 + (grain - 0.5) * 1.6 + (n - 0.5) * 2.0;
		col = mix(f_moss[1], f_litter[0], 0.55) * (0.72 + 0.16 * clamp(floor(v + b), 0.0, 3.0));
		if (sc_noise(p / vec2(9.0, 4.0), 2715) > 0.74) col = RG_SHOAL[0] * 0.9;
	} else { // areia molhada com as ondulações que a água deixa
		float rip = sin((p.y + sc_noise(p / vec2(23.0, 11.0), 2716) * 26.0) * 0.85);
		float v = 1.1 + (n - 0.5) * 2.6 + rip * 0.45 + (grain - 0.5) * 1.1 + (h - 0.45) * 2.0;
		col = f_litter[int(clamp(floor(v + (b - 0.5) * 0.7), 0.0, 3.0))];
		float stone = sc_hash(ivec2(floor(p / vec2(4.0, 3.0))), 2717);
		if (stone > 0.984) col = fract(p.y / 3.0) < 0.4 ? RG_SHOAL[3] * 0.85 : RG_INK * 2.4; // seixo
	}
	// Marca da cheia: alga e graveto na altura em que a água alta sempre para.
	float mark = abs(h - 0.60 + (sc_noise(p / 13.0, 2718) - 0.5) * 0.02);
	if (mark < 0.014 && sc_noise(p / vec2(3.0, 2.0), 2719) > 0.40) col = b > 0.4 ? vec3(0.110, 0.130, 0.090) : vec3(0.225, 0.215, 0.130);
	if (rg_drop(p, t, 19.0, 2720) > 0.5) col *= 1.22; // respingo
	return col;
}

vec3 rg_water(vec2 p, ivec2 ap, float h, float b, float t, vec3 bed) {
	float d = rg_level - h;
	vec2 flow = p + vec2(t * 5.0, t * 1.6);
	if (d < RG_WADE) { // raso: a areia aparece por baixo, com a rede de luz da água
		float net = abs(sc_noise(flow / vec2(9.0, 5.0), 2731) - 0.5);
		float v = 2.6 - d * 28.0 + (b - 0.5) * 0.8 + (net < 0.05 ? 0.9 : 0.0);
		vec3 col = mix(bed, RG_SHOAL[int(clamp(floor(v), 0.0, 3.0))], 0.66);
		float lap = d * 150.0 + (sc_noise(p / 6.0, 2732) - 0.5) * 3.0 + sin(t * 1.7 + p.x * 0.05) * 1.1;
		if (lap < 2.3) return RG_FOAM; // espuma na beira
		if (abs(lap - 5.2) < 0.7 && b > 0.35) return mix(RG_FOAM, col, 0.35);
		if (rg_drop(p, t, 15.0, 2733) > 0.5) col = RG_SHOAL[3];
		return col;
	}
	// Funda: cristas curtas empurradas pelo vento, com o alto claro e a sombra embaixo.
	float swell = sc_noise(vec2(flow.x / 26.0, flow.y / 8.0), 2734) + 0.35 * sc_noise(vec2(flow.x / 9.0 - t, flow.y / 4.0), 2735);
	float v = (swell - 0.48) * 4.6 - smoothstep(0.07, 0.34, d) * 0.7 + 0.8;
	vec3 col = RG_DEEP[int(clamp(floor(v + (b - 0.5) * 0.5), 0.0, 2.0))];
	float crest = fract(swell * 5.0);
	if (swell > 0.80 && crest < 0.16) col = RG_DEEP[3];
	if (swell > 0.99 && crest < 0.10) col = RG_FOAM * 0.8;
	if (rg_drop(p, t, 17.0, 2736) > 0.5) col = RG_DEEP[3];
	// Degrau do raso para o fundo: linha escura e um fio claro, para não depender só do tom.
	float lip = (d - RG_WADE) * 150.0;
	if (lip < 1.6) col = RG_INK * 1.4;
	else if (lip < 2.8) col = RG_SHOAL[1];
	return col;
}

// Aviso da mudança: até onde a água vai. `g`: quanto a altura muda por px de arte.
vec3 rg_mark(vec3 col, vec2 p, float h, vec2 g, float t) {
	float goal = rg_next - RG_WADE;
	float px = (h - goal) / max(0.0016, length(g));
	bool rise = rg_next > rg_level;
	bool band = rise ? (h < goal && h > rg_level - RG_WADE) : (h > goal && h < rg_level - RG_WADE);
	if (abs(px) < 3.8) {
		float run = dot(p, vec2(-g.y, g.x) / max(0.0004, length(g)));
		bool dash = mod(run - t * 9.0, 13.0) < 8.0;
		if (abs(px) < 2.3 && dash) return rise ? vec3(1.0, 0.98, 0.90) : vec3(0.99, 0.90, 0.62);
		if (dash || abs(px) < 2.3) return RG_INK;
	}
	if (band && rise) { // hachura: vai alagar
		float k = mod(p.x + p.y - floor(t * 8.0), 14.0);
		if (k < 2.0) col = mix(col, RG_FOAM, 0.72);
		else if (k < 3.0) col *= 0.55;
	} else if (band) { // areia que vai subir: pontos
		ivec2 q = ivec2(mod(p + vec2(0.0, floor(t * 5.0)), 9.0));
		if (q.x < 2 && q.y < 2) col = vec3(0.86, 0.78, 0.56);
	}
	return col;
}
