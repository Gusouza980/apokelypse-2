// Ilhas Redemoinho (ground_style 31 de terrain.gdshader; plano 2026-12-24-johto, J14): o fundo das grutas marinhas. Canal B de map_tex:
// a zona do tile (WhirlLayout: 0 a 6 a gruta, 7 a galeria, 8 a 13 o leito de um raio); canal A: a luz das peças vivas (WhirlArt.glow).
// Cada gruta tem o seu piso; tudo é molhado e reage a quem pisa. O leito de um raio tem sulcos no rumo da corrente: alagado, vira
// água que corre da Boca do Mar para fora, com setas de espuma; no aviso, os sulcos acendem e a beira ganha traços em marcha.
// f_moss: rocha, 5 tons. f_litter: lodo claro, 4 tons.

#include "res://shaders/whirl_common.gdshaderinc"

uniform vec4 wl_spot[7]; // meio (px de arte), gruta de destino, 0 parado / 1 girando
uniform vec2 wl_wet = vec2(0.0); // raios pares, raios ímpares: 0 seco, 1 alagado
uniform vec2 wl_warn = vec2(0.0); // idem: aviso (0 a 1) de que vai alagar
uniform vec4 wl_foot = vec4(0.0); // jogador: px de arte, e a força das ondinhas

const vec2 WL_WAY[6] = vec2[6](vec2(-0.832, -0.555), vec2(0.0, -1.0), vec2(0.832, -0.555), vec2(0.832, 0.555), vec2(0.0, 1.0), vec2(-0.832, 0.555));

ivec2 wl_tag(ivec2 t) {
	return ivec2(texelFetch(map_tex, wrap_tile(t), 0).ba * 255.0 + 0.5);
}

float wl_light(vec2 p) {
	vec2 q = p / 16.0 - 0.5;
	ivec2 i = ivec2(floor(q));
	vec2 f = fract(q);
	return mix(mix(texelFetch(map_tex, wrap_tile(i), 0).a, texelFetch(map_tex, wrap_tile(i + ivec2(1, 0)), 0).a, f.x),
		mix(texelFetch(map_tex, wrap_tile(i + ivec2(0, 1)), 0).a, texelFetch(map_tex, wrap_tile(i + ivec2(1, 1)), 0).a, f.x), f.y);
}

// Piso de cada gruta: tom de 0 a 4,9 sobre a rampa da rocha (ou do lodo, com `silt`).
float wl_rock(vec2 p, ivec2 ap, int zone, float b, out float silt) {
	float big = sc_noise(p / 34.0, 3120);
	float n = sc_noise(p / vec2(8.0, 5.0), 3121);
	float v = 1.1 + big * 1.5 + (n - 0.5) * 1.3;
	silt = 0.0;
	if (zone == 1 || zone == 6) { // laje do templo; na Boca, só pedaços
		vec2 q = vec2(p.x + (mod(floor(p.y / 13.0), 2.0) > 0.5 ? 11.0 : 0.0), p.y);
		ivec2 id = ivec2(floor(q / vec2(22.0, 13.0)));
		vec2 l = mod(q, vec2(22.0, 13.0));
		if (sc_hash(id, 3122) < (zone == 1 ? 0.80 : 0.24)) {
			v = 2.2 + sc_hash(id, 3123) * 1.3 + (n - 0.5) * 0.9;
			if (l.x < 1.0 || l.y < 1.0) v = 0.2;
			else if (l.x < 2.0 || l.y < 2.0) v += 0.9;
			if (sc_hash(id, 3124) > 0.72 && abs(mod(length(l - vec2(11.0, 6.5)), 4.0) - 2.0) < 0.6 && length(l - vec2(11.0, 6.5)) < 6.0) v -= 1.4;
			return v;
		}
	}
	if (zone == 0 || zone == 5 || zone == 6) { // lodo em ondas de areia
		float dune = sc_noise(p / 26.0 + 3.0, 3125);
		if (dune > 0.42) {
			silt = 1.0;
			float w = fract((p.y + 5.0 * sc_noise(p / 19.0, 3126)) / 7.0);
			return 0.8 + big * 1.4 + (w < 0.22 ? 1.0 : (w > 0.82 ? -0.9 : 0.0)) + (dune < 0.45 ? -0.8 : 0.0);
		}
	}
	// Rocha lavada: placas arredondadas com frestas.
	vec2 c = p / 17.0;
	float crack = abs(sc_noise(c + vec2(0.0, 9.0), 3127) - sc_noise(c.yx + 5.0, 3128));
	if (crack < 0.035) v -= 1.7;
	else if (crack < 0.065) v += 0.6;
	return v;
}

vec3 wl_floor(ivec2 ap, ivec2 tile, ivec2 lp, float t) {
	vec2 p = vec2(ap) + 0.5;
	float b = sc_bayer(ap);
	int zone = wl_tag(tile).x;
	float glow = wl_light(p);
	int bed = zone >= 8 && zone < 14 ? zone - 8 : -1;
	if (zone < 7) {
		vec4 spot = wl_spot[zone];
		vec2 m = p - spot.xy;
		if (dot(m, m) < 62.0 * 62.0) {
			vec4 w = wl_whirl(m, 46.0, WL_HUE[int(spot.z + 0.5)], spot.w, b, t);
			if (w.a > 0.5) return w.rgb;
		}
	}
	float wet = bed >= 0 ? ((bed & 1) == 0 ? wl_wet.x : wl_wet.y) : 0.0;
	float warn = bed >= 0 ? ((bed & 1) == 0 ? wl_warn.x : wl_warn.y) : 0.0;
	float silt = 0.0;
	vec3 col;
	if (bed >= 0) {
		vec2 way = WL_WAY[bed];
		float along = dot(p, way);
		float side = dot(p, vec2(-way.y, way.x));
		if (wet > 0.0 && sc_noise(p / 9.0, 3130) * 0.5 + 0.25 < wet) { // a corrente
			col = wl_water(p - way * floor(t * 46.0), b, t, 0.3);
			float ch = mod(along - t * 46.0 - abs(side) * -0.55, 40.0);
			if (abs(side) < 17.0 && ch < 5.0) col = ch < 3.0 ? WL_FOAM : WL_WATER[4];
			float lane = sc_noise(vec2((along - t * 70.0) / 30.0, side / 3.0), 3131);
			if (lane > 0.74) col = WL_WATER[3];
			for (int k = 0; k < 4; k++) { // espuma na beira
				ivec2 d = k == 0 ? ivec2(1, 0) : (k == 1 ? ivec2(-1, 0) : (k == 2 ? ivec2(0, 1) : ivec2(0, -1)));
				if (wl_tag(tile + d).x != zone) {
					int e = k == 0 ? 15 - lp.x : (k == 1 ? lp.x : (k == 2 ? 15 - lp.y : lp.y));
					if (float(e) < 2.0 + 2.0 * sc_noise(vec2(p.x + p.y, t * 3.0) / 4.0, 3132)) col = WL_FOAM;
				}
			}
			return col;
		}
		// Leito seco: rocha alisada, com sulcos no rumo da corrente.
		float line = fract((side + 2.6 * sin(along / 23.0)) / 9.0);
		float v = 1.5 + sc_noise(p / 30.0, 3133) * 1.2 + (line < 0.12 ? -1.6 : (line < 0.24 ? 0.7 : 0.0)) + (sc_noise(vec2(along / 14.0, side / 3.0), 3134) - 0.5) * 1.1;
		col = mix(f_moss[int(clamp(floor(v + (b - 0.5) * 0.7), 0.0, 4.0))], WL_WATER[3], 0.16);
		if (warn > 0.0) {
			if (line < 0.12) col = fract((along - t * 60.0) / 26.0) < 0.5 ? WL_FOAM : WL_WATER[4];
			else if (sc_noise(p / 9.0, 3130) < warn * 0.55) col = mix(col, WL_WATER[2], 0.55);
		}
	} else {
		float v = wl_rock(p, ap, zone, b, silt);
		int step_v = int(clamp(floor(v + (b - 0.5) * 0.7), 0.0, 4.0));
		col = silt > 0.5 ? f_litter[min(step_v, 3)] : f_moss[step_v];
	}
	// Molhado: película que anda, com a teia de luz; e as poças rasas, que espelham.
	float film = sc_noise(p / 21.0, 3135);
	float web = wl_caustic(p, t);
	if (film > 0.66 && silt < 0.5) {
		float edge = film - 0.66;
		col = edge < 0.018 ? col * 0.62 : mix(col * 0.55, WL_WATER[2], 0.5);
		if (edge > 0.018 && web > 0.55) col = mix(col, WL_WATER[4], 0.5);
	} else if (web > 0.6 && b > 0.35) {
		col = mix(col, WL_WATER[4], 0.20 + 0.25 * glow);
	}
	// Quem pisa abre ondinhas de luz no limo.
	vec2 fd = (p - wl_foot.xy) * vec2(1.0, 1.5);
	float fr = length(fd);
	if (fr < 26.0) {
		float ring = abs(mod(fr - t * 13.0, 13.0) - 6.5);
		if (ring < 0.9 && b < wl_foot.z * (1.0 - fr / 26.0)) col = mix(col, WL_GLOW, 0.65);
	}
	// A luz viva, em degraus, e a penumbra onde ela não chega.
	float lit = clamp(floor(glow * 5.0 + b - 0.1) / 5.0, 0.0, 1.0);
	vec3 hue = zone < 7 ? mix(WL_GLOW, WL_HUE[zone], zone == 3 ? 0.55 : 0.25) : WL_GLOW;
	col = col * (0.80 + 0.36 * lit) + hue * lit * 0.17;
	float speck = sc_hash(ap, 3136);
	if (speck > 0.9962 - glow * 0.008 && sin(t * 1.7 + speck * 9000.0) > -0.2) col = mix(hue, vec3(1.0), 0.25); // plâncton
	// Pé da rocha: sombra de contato ao norte e dos lados, e a poça de espuma sob cada queda.
	if (kind_at(tile + ivec2(0, -1)) == WALL) {
		if (lp.y < 5) col *= lp.y < 2 ? 0.45 : 0.66;
		float fall = sc_noise(vec2(p.x / 21.0, 2.0), 3140);
		if (fall > 0.70 && zone < 7) {
			float s = (fall - 0.70) * 60.0;
			float foam = sc_noise(vec2(p.x / 2.5, float(lp.y) / 2.0 - t * 4.0), 3141);
			if (float(lp.y) < min(s, 8.0) + foam * 4.0) col = foam > 0.5 ? WL_FOAM : WL_WATER[4];
			else if (float(lp.y) < min(s, 8.0) + 6.0) col = WL_WATER[2];
		}
	}
	if (kind_at(tile + ivec2(-1, 0)) == WALL && lp.x < 3) col *= 0.62;
	if (kind_at(tile + ivec2(1, 0)) == WALL && lp.x > 13) col *= 0.7;
	return col;
}

vec3 wl_wall(ivec2 ap, ivec2 tile, ivec2 lp, float t) {
	vec2 p = vec2(ap) + 0.5;
	float b = sc_bayer(ap);
	int up = -1; // px acima do pé da face
	if (kind_at(tile + ivec2(0, 1)) != WALL) up = 15 - lp.y;
	else if (kind_at(tile + ivec2(0, 2)) != WALL) up = 31 - lp.y;
	if (up >= 0) {
		int zone = wl_tag(tile + ivec2(0, up > 15 ? 2 : 1)).x;
		float fall = sc_noise(vec2(p.x / 21.0, 2.0), 3140);
		if (fall > 0.70 && zone < 7) { // cachoeira: cordões que descem, mais claros no meio
			float s = sc_noise(vec2(p.x / 1.7, (p.y - floor(t * 60.0)) / 17.0), 3142);
			float e = (fall - 0.70) * 9.0;
			if (e < 0.10) return WL_WATER[1];
			return s > 0.66 ? WL_FOAM : (s > 0.45 ? WL_WATER[4] : (s > 0.25 ? WL_WATER[3] : WL_WATER[2]));
		}
		// Rocha em gomos verticais, com estratos e veio que brilha.
		float col_n = sc_noise(vec2(p.x / 6.0, p.y / 40.0), 3143);
		float v = 0.5 + float(up) / 31.0 * 1.7 + (col_n - 0.5) * 3.0 + (sc_noise(p / vec2(9.0, 3.0), 3144) - 0.5) * 1.3;
		if (up < 3) v -= 1.0;
		if (up > 28) v += 1.4;
		vec3 col = f_moss[int(clamp(floor(v + (b - 0.5) * 0.7), 0.0, 4.0))] * 0.82;
		float vein = abs(sc_noise(vec2(p.x / 26.0, p.y / 13.0), 3145) - 0.5);
		if (vein < 0.016 && up > 3) col = WL_GLOW * (0.62 + 0.25 * sin(t * 1.4 + p.x * 0.05));
		else if (vein < 0.045 && b > 0.5 && up > 3) col = mix(col, WL_GLOW, 0.3);
		if (up > 25 && sc_noise(vec2(p.x / 4.0, 5.0), 3146) * 14.0 > float(31 - up)) col = vec3(0.13, 0.32, 0.31) * (b > 0.5 ? 1.25 : 0.9); // limo no alto
		return col;
	}
	// O alto da rocha: escuro, com a beira que recebe luz.
	float n = sc_noise(p / 9.0, 3147) + sc_noise(p / 4.0, 3148) * 0.35;
	vec3 top = n > 0.95 ? f_moss[1] * 0.62 : (n > 0.55 ? f_moss[0] * 0.72 : WL_INK * 1.15);
	int rim = 99;
	if (kind_at(tile + ivec2(0, -1)) != WALL) rim = min(rim, lp.y);
	if (kind_at(tile + ivec2(-1, 0)) != WALL) rim = min(rim, lp.x);
	if (kind_at(tile + ivec2(1, 0)) != WALL) rim = min(rim, 15 - lp.x);
	if (kind_at(tile + ivec2(-1, -1)) != WALL) rim = min(rim, max(lp.x, lp.y));
	if (kind_at(tile + ivec2(1, -1)) != WALL) rim = min(rim, max(15 - lp.x, lp.y));
	if (rim == 0) return WL_INK;
	if (rim < 3) return f_moss[rim == 1 ? 3 : 2];
	if (rim < 7) return f_moss[b > 0.5 ? 1 : 0] * 0.9;
	return top;
}
