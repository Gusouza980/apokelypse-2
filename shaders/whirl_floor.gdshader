shader_type canvas_item;

// Arena das Ilhas Redemoinho, o Leito do Guardião (scripts/arena_whirl.gd; plano docs/plans/2026-12-24-johto.md, "J14 (entrada e
// arena)"). O disco vem pintado em índices (assets/arena/whirl/floor.png, de tools/paint_whirl_floor.py): tom, material e marca. Aqui
// ele ganha as rampas (WhirlArenaArt), a luz que desce pela água (fachos lentos com a teia dentro), a água dos canais e das poças, as
// três penas gravadas no leito (`plume`) e os quatro redemoinhos do mapa (whirl_common.gdshaderinc), nos lugares de `wl_spot`. Fora do
// disco, a parede do poço: ao norte vista de frente, caindo, com algas, peixes e medusas por trás; ao sul, a massa de água vista de
// cima. `fury` (fase final, em degraus): a luz de cima apaga, o chão esfria e chove nele, os canais correm acesos, a espuma avança
// pela beira e a parede passa a rodar. `song`, `light`, `lamps` e `bulge` são da entrada (scripts/intro_whirl.gd).
// `center`, `radius` e `rage` são o contrato com a GymArena (`rage` não é lido: quem anima a fase final é `fury`).

#include "res://shaders/scenery_common.gdshaderinc"

uniform vec2 center = vec2(0.0);
uniform float radius = 832.0;
uniform float rage = 0.0;
uniform vec3 f_moss[5]; // rocha da beira
uniform vec3 f_litter[4]; // conchas
uniform vec4 wl_spot[4]; // meio a partir do centro (px de arte), símbolo, 0 parado / 1 girando
uniform sampler2D floor_tex : filter_nearest, repeat_disable;
uniform vec3 slab[6];
uniform vec3 sand[6];
uniform float fury = 0.0;
uniform float light = 1.0; // a luz que vem de cima (fachos e teia)
uniform float lamps = 1.0; // o que brilha sozinho: limo e medusas atrás da água
uniform vec3 plume = vec3(0.0); // quanto cada pena gravada está acesa
uniform vec4 song = vec4(0.0); // o canto: origem (px de mundo), raio da onda (px de mundo) e força
uniform float bulge = 0.0; // o bater de asas empurra a parede

#include "res://shaders/whirl_common.gdshaderinc"

const vec3 PLUME_HUE[3] = vec3[3](vec3(1.0, 0.894, 0.369), vec3(0.663, 0.925, 1.0), vec3(1.0, 0.604, 0.302)); // WhirlTide.FEATHER_HUES
const vec3 STORM = vec3(0.70, 0.79, 0.98);

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	ivec2 ap = ivec2(floor((wpos - center) / SC_PX));
	vec2 p = vec2(ap) + 0.5;
	float r = length(p);
	float ang = atan(p.y, p.x);
	float b = sc_bayer(ap);
	float t = floor(TIME * 12.0) / 12.0;
	vec2 dir = p / max(r, 1.0);
	float edge = radius * 0.5 + 6.0 + (sc_noise(dir * 11.0 + 20.0, 3150) - 0.5) * 10.0;
	vec3 col;
	if (r < edge) {
		vec4 f = texelFetch(floor_tex, ap + ivec2(432), 0);
		int tone = int(f.r * 5.0 + 0.5);
		int mark = int(f.b * 5.1 + 0.5); // 1 a 3: penas; 4: limo
		bool water = f.g > 0.62 && f.g < 0.88;
		// A luz que desce: fachos largos que andam devagar, com a teia da água dentro deles.
		float web = wl_caustic(p, t);
		bool lace = false; // um fio da teia: ganha o verde da água
		if (light > 0.0 && !water) {
			float shaft = sc_noise(vec2((p.x + p.y * 0.55) / 74.0 + t * 0.035, p.y / 240.0), 3161);
			if (shaft > 0.60 + (b - 0.5) * 0.10) {
				lace = web > 0.45;
				if (lace || b < 0.22) tone += 1;
			} else if (web > 0.62 && b > 0.4) {
				lace = true;
			}
		}
		tone = min(tone, 5);
		if (f.g < 0.12) col = slab[tone];
		else if (f.g < 0.37) col = sand[tone];
		else if (f.g < 0.62) col = f_moss[min(tone, 4)];
		else if (water) {
			col = WL_WATER[min(tone, 4)];
			float glint = sc_noise(p / 4.0 + vec2(t * 0.9, -t * 0.5), 3167);
			if (glint > 0.78) col = WL_WATER[min(tone + 1, 4)];
			if (fury > 0.0 && r < 300.0 && fract((r - t * 34.0) / 16.0) < 0.42 * fury) col = mix(col, WL_GLOW, 0.7); // os canais correm
		} else col = f_litter[clamp(tone - 2, 0, 3)];
		if (lace) col = mix(col, WL_WATER[4], 0.2);
		if (mark >= 1 && mark <= 3) { // a pena gravada acende em pontilhado
			float lit = plume[mark - 1];
			if (b < lit * 0.9) col = mix(col, PLUME_HUE[mark - 1], 0.8);
		} else if (mark == 4) {
			float h = sc_hash(ap / 2, 3159);
			col = lamps > 0.5 && sin(t * 1.7 + h * 9000.0) > -0.3 ? WL_GLOW : col * 0.8;
		}
		if (fury > 0.0) { // a tempestade chegou ao fundo: frio, e a chuva abre anéis no chão
			if (b < fury) col *= STORM;
			vec2 cell = floor(p / 22.0);
			float h = sc_hash(ivec2(cell), 3168);
			float ph = fract(h * 7.0 + t * 1.3);
			vec2 mid = (cell + 0.5 + (vec2(h, fract(h * 13.0)) - 0.5) * 0.5) * 22.0;
			if (h < 0.32 * fury && ph < 0.75 && abs(length((p - mid) * vec2(1.0, 1.5)) - ph * 9.0) < 0.6) col = mix(col, WL_WATER[4], 0.4);
		}
		if (song.w > 0.0) { // o canto corre pelo chão em três ondas finas
			float d = distance(wpos, song.xy);
			float gap = song.z - d;
			float band = mod(gap, 56.0);
			if (gap > 0.0 && gap < 168.0 && band < 10.0 && b < song.w * (1.15 - gap / 190.0)) col = band < 4.0 ? mix(col, WL_FOAM, 0.75) : mix(col, WL_WATER[4], 0.45);
		}
		vec4 s = p.y > 0.0 ? (p.x > 0.0 ? wl_spot[2] : wl_spot[3]) : (p.x > 0.0 ? wl_spot[1] : wl_spot[0]); // o do quadrante
		vec2 m = p - s.xy;
		if (dot(m, m) < 62.0 * 62.0) {
			vec4 w = wl_whirl(m, 46.0, WL_HUE[int(s.z + 0.5)], s.w, b, t);
			if (w.a > 0.5) col = w.rgb;
		}
		// A beira: a rocha escura e a espuma da parede, que na fase final avança em golfadas.
		float lap = fury * (3.0 + 5.0 * sc_noise(dir * 14.0 + vec2(t * 1.6, 0.0), 3169));
		if (r > edge - 3.0 - lap) col = r > edge - 3.0 ? f_moss[0] : (b > 0.35 ? WL_FOAM : WL_WATER[4]);
	} else {
		float k = r - edge;
		float churn = sc_noise(p / 5.0 + vec2(0.0, t * 2.2), 3160);
		float foam = 4.0 + 3.0 * churn + 4.0 * fury + 7.0 * bulge;
		float face = clamp((-dir.y + 0.22) * 6.0, 0.0, 1.0);
		if (k < foam) {
			col = k < 1.5 ? WL_WATER[1] : (churn > 0.42 || b > 0.6 ? WL_FOAM : WL_WATER[4]);
		} else if (b < face) { // a parede vista de frente: a água cai em fios
			float h = k - foam;
			float side = fury * t * 26.0; // na fase final ela roda
			float fall = sc_noise(vec2((p.x + side + h * 0.7 * fury) / 4.0, p.y / 34.0 - t * (1.5 + fury)), 3162);
			float v = 3.2 - h / 52.0 + (fall - 0.5) * 2.3;
			// O que se vê através dela: algas que balançam, cardumes, e as medusas acesas.
			float weed = sc_noise(vec2(p.x / 24.0 + 0.35 * sin(p.y / 15.0 + t * 0.9), p.y / 70.0), 3163);
			if (h > 22.0 && weed > 0.60 && h < 60.0 + 130.0 * sc_noise(vec2(p.x / 55.0, 1.5), 3164)) v -= 1.3;
			col = WL_WATER[int(clamp(floor(v + (b - 0.5) * 0.9), 0.0, 4.0))];
			if (fall > 0.87 && h > 3.0 && h < 150.0) col = WL_WATER[4];
			if (h > 30.0 && fury < 0.5) {
				vec2 fp = vec2(p.x + t * 9.0, p.y) / vec2(44.0, 14.0);
				ivec2 fc = ivec2(floor(fp));
				float fh = sc_hash(fc, 3165);
				vec2 fl = (fp - vec2(fc) - vec2(0.3 + 0.4 * fh, 0.5)) * vec2(44.0, 14.0);
				if (fh > 0.5 && sc_noise(vec2(fc) / 3.0, 3166) > 0.6 && abs(fl.y) < 1.0 && fl.x > -3.0 && fl.x < 2.0 - abs(fl.y)) col = WL_WATER[0];
			}
			ivec2 lc = ivec2(floor(p / vec2(40.0, 34.0)));
			float lh = sc_hash(lc, 3170);
			if (lh > 0.72 && h > 36.0) {
				vec2 lp = p - (vec2(lc) + 0.25 + 0.5 * vec2(lh, fract(lh * 17.0))) * vec2(40.0, 34.0);
				lp.y -= floor(sin(t * 0.8 + lh * 40.0) * 2.0);
				bool body = abs(lp.x) < 2.0 && lp.y > -2.0 && lp.y < 1.0;
				bool legs = lp.y >= 1.0 && lp.y < 4.0 && abs(abs(lp.x) - 1.0) < 0.6;
				if (body || legs) col = lamps > (lh - 0.72) * 3.5 ? (body ? WL_GLOW : WL_WATER[3]) : WL_WATER[1];
			}
		} else { // do lado de cá, a massa de água vista de cima
			col = wl_water(p + vec2(t * 30.0 * fury, 0.0), b, t, 1.3 + k / 90.0);
		}
	}
	COLOR = vec4(col, 1.0);
}
