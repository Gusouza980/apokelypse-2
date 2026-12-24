shader_type canvas_item;

// Arena final da Torre Queimada, o Topo sem Teto (plano docs/plans/2026-12-24-johto.md, "J6 (entrada e arena)"; scripts/gym_arena.gd
// monta o quad e scripts/burned_arena_art.gd manda as rampas e o estado). O disco vem pintado em índices
// (assets/arena/burned/floor.png e detail.png, de tools/paint_burned_arena.py): tom, material, gomo do tomoe, poça, cicatriz de raio
// e brasa nas juntas. Aqui cada besta veste o mesmo chão com a sua rampa e o seu detalhe: Raikou, madeira molhada, poças que
// pingam e as cicatrizes do raio; Entei, carvão seco, poças evaporadas e brasa nas juntas; Suicune, luar, poças que são espelho.
// `fury` (fase final, em degraus) acende as cicatrizes, espalha a brasa ou congela as poças. Fora do disco: a espessura do piso, o
// telhado de baixo em fiadas, a noite e as lanternas da cidade lá embaixo. Tudo em px de arte e em passos; `center`, `radius` e
// `rage` são o contrato com a GymArena (`rage` não é lido: quem anima a fase final é `fury`).

#include "res://shaders/scenery_common.gdshaderinc"

uniform vec2 center = vec2(0.0);
uniform float radius = 768.0;
uniform float rage = 0.0;
uniform sampler2D floor_tex : filter_nearest, repeat_disable;
uniform sampler2D detail_tex : filter_nearest, repeat_disable;
uniform int kind = 0; // 0 Raikou, 1 Entei, 2 Suicune
uniform float fury = 0.0;
uniform float fx = 1.0; // quanto do detalhe da besta já apareceu (a entrada leva de 0 a 1)
uniform vec2 fx_at = vec2(0.0); // Entei: de onde a brasa se espalha...
uniform float fx_r = 4000.0; // ...e até onde chegou, em px de mundo
uniform float glow = 0.0; // Raikou: cicatrizes acesas (a entrada)
uniform float still = 0.0; // as poças param de pingar
uniform float flash = 0.0; // Raikou: relâmpago, só na cunha `flash_a` da beira e do céu
uniform float flash_a = 0.0;
uniform vec3 wood[6];
uniform vec3 joist[6];
uniform vec3 stone[6];
uniform vec3 ash[6];
uniform vec3 hot[4]; // a cor da besta, do escuro ao claro
uniform vec3 water[4]; // fundo, meio, beira, brilho
uniform vec3 roof[5];
uniform vec3 night[3];
uniform vec3 lamp = vec3(0.78, 0.54, 0.23);

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	ivec2 ap = ivec2(floor((wpos - center) / SC_PX));
	vec2 p = vec2(ap) + 0.5;
	float r = length(p);
	float b = sc_bayer(ap);
	float ang = atan(p.y, p.x);
	float beat = floor(TIME * 8.0);
	float wedge = abs(mod(ang - flash_a + 3.14159, 6.28318) - 3.14159);
	bool lit = flash > 0.0 && wedge < 0.75 && flash > b * 0.98;
	bool reached = distance(wpos, fx_at) < fx_r + (b - 0.5) * 24.0; // Entei: o calor já passou aqui
	vec4 f = vec4(0.0);
	ivec2 tp = ap + ivec2(416);
	if (r < 392.0) f = texelFetch(floor_tex, tp, 0);
	vec3 col;
	if (f.a > 0.5) {
		vec4 d = texelFetch(detail_tex, tp, 0);
		int tone = int(f.r * 5.0 + 0.5);
		int pud = int(d.r * 255.0 + 0.5);
		int scar = int(d.g * 255.0 + 0.5);
		int ember = int(d.b * 255.0 + 0.5);
		int lobe = int(f.b * 4.0 + 0.5);
		bool dry = kind == 1 && reached;
		if (lit && r > 318.0) tone = min(5, tone + 1);
		if (f.g < 0.16) col = wood[tone];
		else if (f.g < 0.5) col = joist[tone];
		else if (f.g < 0.83) col = stone[tone];
		else col = ash[tone];
		if (lobe > 0) {
			if (lobe == kind + 1) {
				col = tone <= 1 ? hot[0] : ((p.x + p.y < -8.0 || b < 0.3) ? hot[2] : hot[1]);
				if (fury > 0.0 && tone > 1 && mod(beat, 8.0) < 4.0 && b < fury * 0.45) col = hot[3];
			} else {
				col = joist[max(0, tone - 1)];
			}
		} else if (pud >= 64) {
			if (dry) { // evaporou: fundo queimado com um aro de cinza
				col = pud < 100 ? ash[2] : (pud < 160 && b < 0.5 ? ash[1] : wood[max(0, tone - 1)]);
			} else if (kind == 2 && b < fx) { // espelho
				if (fury > b) { // congelou
					float cell = sc_hash(ivec2(floor(p / 14.0)), 2716);
					col = hot[2];
					if (abs(fract((p.x + p.y * 0.5 + cell * 20.0) / 17.0) - 0.5) < 0.035) col = hot[1];
					if (fract((p.x - p.y) / 23.0) < 0.10) col = hot[3];
					if (pud < 160) col = hot[3];
				} else {
					float s = p.y + floor(sin(p.x / 37.0) * 3.0);
					col = sc_hash(ivec2(0, int(floor(s / 5.0))), 2717) > 0.72 ? water[1] : water[0];
					if (pud == 200) col = sc_hash(tp, int(mod(beat / 4.0, 64.0))) > 0.3 ? water[3] : water[2];
					if (pud < 100) col = water[2];
					else if (pud < 160 && p.y < 0.0 == (b < 0.5)) col = water[1];
				}
			} else { // poça de chuva: escura, com os anéis das gotas
				col = pud < 100 ? water[2] : (pud < 160 ? water[1] : water[0]);
				if (pud >= 160 && still < 0.5) {
					vec2 cell = floor(p / 22.0);
					ivec2 ci = ivec2(cell);
					float age = fract(sc_hash(ci, 2718) + floor(TIME * 10.0) * 0.1 * (0.7 + sc_hash(ci, 2719) * 0.6));
					vec2 mid = (cell + 0.25 + 0.5 * vec2(sc_hash(ci, 2721), sc_hash(ci, 2722))) * 22.0;
					if (age < 0.7 && abs(length((p - mid) * vec2(1.0, 1.6)) - age * 12.0) < 0.75) col = age < 0.4 ? water[2] : water[1];
				}
				if (lit && pud < 160) col = water[3];
			}
		} else if (kind == 0 && scar > 0 && float(scar) > 255.0 * (1.0 - fx)) {
			float heat = max(fury, glow);
			float w = fract(float(scar) / 85.0 + beat * 0.125);
			col = joist[0];
			if (heat > 0.0 && w < 0.10 + 0.22 * heat) col = w < 0.07 ? hot[3] : hot[1 + int(heat > 0.6)];
		} else if (dry && ember > int(mix(170.0, 80.0, fury))) {
			float k = sc_hash(ivec2(floor(p / 9.0)) + ivec2(int(mod(beat / 3.0, 97.0))), 2723);
			col = hot[int(k > 0.6) + int(fury > 0.5 && k > 0.86)];
		} else if (kind == 2 && pud > 0 && fury > 0.0 && float(pud) / 39.0 > 1.25 - fury * 0.75 + (b - 0.5) * 0.6) {
			col = ash[min(5, tone + 1)]; // a geada sobe das poças para as tábuas
		}
	} else {
		float rr = r - 386.0;
		bool face = p.y > 0.0 && r < 400.0 && texelFetch(floor_tex, tp - ivec2(0, 6), 0).a > 0.5;
		if (face) { // a espessura do piso, vista do sul
			bool top = texelFetch(floor_tex, tp - ivec2(0, 2), 0).a > 0.5;
			col = (ap.x % 10 == 0) ? joist[0] : (top ? joist[2] : joist[1]);
		} else if (rr < 118.0) { // o telhado do andar de baixo, em fiadas
			float row = floor(max(rr, 0.0) / 8.0);
			float ly = max(rr, 0.0) - row * 8.0;
			float n = floor(6.28318 * (390.0 + row * 8.0) / 12.0);
			float u = (ang / 6.28318 + 0.5) * n + mod(row, 2.0) * 0.5;
			float key = sc_hash(ivec2(int(floor(u)), int(row)), 2720);
			float lx = fract(u) * 12.0;
			float v = 2.3 + dot(p / r, vec2(-0.6, -0.8)) * 0.9 + (key - 0.5) * 1.3 - row * 0.1;
			if (ly > 6.8 || lx < 1.0) v -= 1.7;
			else if (ly < 1.6) v += 0.6;
			float hip = abs(fract(ang / 0.785398 + 0.5) - 0.5) * 0.785398 * r; // oito espigões
			if (hip < 3.0) v = hip < 1.5 ? 3.7 : 0.6;
			bool gone = key < 0.09 && hip >= 3.0;
			if (gone) v = 0.0;
			if (kind == 2) v += fury * 1.2 * step(b, 0.6);
			if (lit) v += 1.0;
			v -= smoothstep(50.0, 118.0, rr) * 1.6;
			col = roof[clamp(int(floor(v + (b - 0.5) * 0.7)), 0, 4)];
			if (kind == 1 && reached && ((gone && key < 0.04) || key > 1.0 - 0.16 * fury) && hip >= 3.0 && ly > 2.0 && ly < 6.8 && lx > 2.0) // o madeirame de baixo em brasa
				col = hot[int(sc_hash(ivec2(int(floor(u)), int(row) + int(mod(beat / 4.0, 50.0))), 2724) > 0.6)] * (fury > 0.5 ? 1.0 : 0.7);
		} else if (rr < 121.0) {
			col = rr < 119.5 ? roof[3] : night[0];
		} else {
			float v = sc_noise(p / vec2(31.0, 13.0), 2710) + (b - 0.5) * 0.10;
			int n = v > 0.62 ? 2 : (v > 0.40 ? 1 : 0);
			if (lit && v > 0.34) n = min(2, n + 1);
			col = night[n];
			if (lit && v > 0.62) col = water[2];
			ivec2 cell = ivec2(floor(p / 5.0));
			if (rr > 150.0 && sc_fbm(p / 90.0, 2730) > 0.6 && sc_hash(cell, 2731) > 0.9 && all(lessThan(fract(p / 5.0), vec2(0.45))))
				col = sc_hash(cell, int(mod(beat / 16.0, 32.0))) > 0.2 ? lamp : lamp * 0.55; // lanternas de Ecruteak
			if (kind == 1 && fury > 0.0 && fury * (1.0 - (rr - 121.0) / 90.0) > b + 0.15) col = hot[0] * 0.6;
			if (kind == 2 && fx > 0.5) { // aurora do vento norte
				float s = p.y * 0.7 + p.x * 0.25 + floor(sin(p.x / 55.0) * 14.0);
				float au = sc_noise(vec2(p.x / 130.0, s / 13.0 + floor(TIME * 2.0) * 0.02), 2740);
				if (au > 0.60 - 0.08 * fury && (au - 0.56) * 4.0 > b) col = au > 0.74 ? hot[1] * 0.8 : water[1];
			}
		}
	}
	COLOR = vec4(col, 1.0);
}
