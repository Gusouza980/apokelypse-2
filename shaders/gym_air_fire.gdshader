shader_type canvas_item;

// O ar da arena de Fogo (Ginásio de Cinnabar, plano docs/plans/2026-12-09-kanto.md, fatia K5f; scripts/arena_fire.gd).
// Um quad no ar, por cima de quem anda e por baixo dos efeitos de golpe; só mistura alfa:
// - o brilho quente sobre a lava e o rio (tinge de laranja quem passa por cima; pulsa no aviso da onda);
// - fumaça escura que sobe da parede da cratera e passa pela borda do salão;
// - os gêiseres: fiapos de vapor no aviso (gys.z) e, na erupção (gys.w 0..1), a coluna de vapor que sobe e se abre;
// - fiapos de vapor sobre as crostas esfriadas (cools).
// Alfa em degraus pontilhados (pixel art, SC_PX = 2). GL Compatibility: só aritmética, hash e texelFetch.

#include "res://shaders/scenery_common.gdshaderinc"
#include "res://shaders/gym_lava_common.gdshaderinc"

uniform vec3 steam = vec3(0.93, 0.9, 0.88);
uniform vec3 lava[5];
uniform float target = 0.0;
uniform float warn_k = 0.0;
uniform float peak = 0.0;
uniform float recede_k = 0.0;
uniform float gy_r = 50.0;

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	ivec2 ap = ivec2(floor(wpos / SC_PX));
	vec2 p = (vec2(ap) + 0.5) * SC_PX;
	float b = sc_bayer(ap);
	float t = TIME;
	vec2 rel = p - center;
	float d = length(rel);
	float open = radius - 28.0;
	vec3 col = vec3(0.0);
	float a = 0.0;
	if (d < open + 60.0) {
		// Brilho quente: forte sobre a lava, fraco sobre o rio (o chão já é claro), e o pulso do aviso.
		float h = lv_height(p + vec2(0.0, 14.0)); // o brilho sobe da lava um pouco abaixo (perspectiva)
		float edge;
		float ck = lv_cool(p, edge);
		float hot = 0.0;
		if (level > 0.0 && h < level && ck <= 0.0) {
			hot = 0.16 + 0.05 * sin(t * 2.0 + p.x * 0.02);
		} else if (h < 0.2) {
			hot = 0.08;
		}
		if (target > 0.0 && h < target && warn_k > 0.0) {
			hot = max(hot, 0.1 * warn_k * (0.6 + 0.4 * sin(t * 12.0)));
		}
		if (hot > 0.0) {
			col = mix(lava[2], lava[3], 0.5);
			a = hot;
		}
		// Fiapos de vapor sobre a crosta esfriada.
		if (ck > 0.0) {
			float w = sc_fbm(vec2(p.x / 14.0, p.y / 9.0 + t * 0.8), 2001);
			if (w > 0.66 - ck * 0.06) {
				col = steam;
				a = max(a, 0.22 * ck);
			}
		}
	}
	// Fumaça da parede da cratera: mais grossa na borda, sobe devagar.
	float smk = smoothstep(open - 70.0, open + 30.0, d);
	if (smk > 0.0) {
		float n = sc_fbm(vec2(p.x / 46.0, p.y / 30.0 + t * 0.06), 2002) + (b - 0.5) * 0.2;
		if (n > 0.52) {
			float sa = (n > 0.62 ? 0.34 : 0.2) * smk;
			if (sa > a) {
				col = mix(vec3(0.12, 0.09, 0.09), vec3(0.32, 0.18, 0.12), step(0.66, n));
				a = sa;
			}
		}
	}
	// Gêiseres: fiapos no aviso e a coluna de vapor da erupção.
	for (int i = 0; i < 4; i++) {
		if (i >= gy_n) {
			break;
		}
		vec4 g = gys[i];
		vec2 gq = p - g.xy;
		if (g.z > 0.0 && gq.y < 4.0 && gq.y > -60.0 - 40.0 * g.z) {
			float wob = sin(-gq.y * 0.12 + t * 7.0) * (3.0 + g.z * 3.0);
			float wid = 5.0 + (-gq.y) * 0.12;
			if (abs(gq.x - wob) < wid) {
				float n = sc_noise(vec2(gq.x / 5.0, gq.y / 7.0 + t * 3.0), 2003 + i);
				if (n > 0.45 - g.z * 0.2) {
					col = steam;
					a = max(a, (0.28 + 0.3 * g.z) * (1.0 + gq.y / 100.0));
				}
			}
		}
		if (g.w >= 0.0) {
			// Coluna: sobe até ~160 px, abre em cima, puffs que giram; some no fim.
			float age = g.w;
			float top = 40.0 + 150.0 * min(1.0, age * 2.4);
			float up = -gq.y;
			if (up > -14.0 && up < top) {
				float u = clamp(up / 160.0, 0.0, 1.0);
				float wid = 12.0 + 26.0 * u + 18.0 * age;
				float wob = sin(up * 0.08 + t * 5.0 + float(i)) * 4.0;
				float dx = abs(gq.x - wob);
				if (dx < wid) {
					float n = sc_fbm(vec2(gq.x / 9.0, (up - t * 120.0) / 10.0), 2007 + i) + (b - 0.5) * 0.15;
					float fade = 1.0 - smoothstep(0.55, 1.0, age);
					float core = 1.0 - dx / wid;
					if (n + core * 0.35 > 0.6) {
						vec3 sc = mix(steam * 0.8, steam, step(0.75, n + core * 0.2));
						float sa = (0.45 + 0.4 * core) * fade;
						if (sa > a) {
							col = sc;
							a = sa;
						}
					}
				}
			}
		}
	}
	// Pontilhado: o alfa em degraus.
	a = floor(a * 8.0 + b) / 8.0;
	COLOR = vec4(col, clamp(a, 0.0, 0.85));
}
