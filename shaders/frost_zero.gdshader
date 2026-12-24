shader_type canvas_item;
render_mode unshaded, blend_mix;

// Zero Absoluto e a chegada e a saída da Nevasca Branca, na luta do Articuno (S3g; scripts/frost_moves_art.gd). Um quad do
// tamanho da vista.
// Zero Absoluto: o desenho é o NEGATIVO do abrigo. A geada (assets/vfx/frost_fern.png: folhas que crescem da haste para as
// pontas, placas que fecham por último) toma o chão em quatro fases e fecha de longe para as poças abertas. Ela para no
// limite do abrigo (raio da poça + `reach`, a conta de arena_frost.shelter_of): por fora, pontas de gelo desiguais com a
// brasa do perigo (e as emendas das placas em brasa no fim do aviso); por dentro, pedra molhada e línguas de espuma. Sob o Articuno, um floco de seis
// braços cresce com o aviso. No golpe a placa fecha inteira (gelo azul, sem clarão) e trinca; no eco ela se desfaz.
// Nevasca: a frente de neve em rolos fecha de fora até o raio de visão; na saída, abre do jogador para fora.

#include "res://shaders/elite_common.gdshaderinc"

const int POOLS = 5;
const float FPS = 12.0;
const float TILE = 256.0;
const vec3 INK = vec3(0.045, 0.09, 0.16);
const vec3 HOT = vec3(0.98, 0.37, 0.14);
const vec3 HOT_L = vec3(1.0, 0.80, 0.46);
const vec3 FOAM = vec3(0.89, 0.98, 0.95);
const vec3 WET = vec3(0.04, 0.14, 0.19);
const vec3 SAFE = vec3(0.21, 0.84, 0.59);
const vec3 COLD[4] = vec3[4](vec3(0.14, 0.27, 0.40), vec3(0.33, 0.51, 0.65), vec3(0.62, 0.81, 0.89), vec3(0.88, 0.96, 0.98));
const vec3 PUFF[4] = vec3[4](vec3(0.36, 0.45, 0.54), vec3(0.50, 0.59, 0.67), vec3(0.66, 0.75, 0.82), vec3(0.86, 0.91, 0.94));

uniform sampler2D fern : filter_nearest, repeat_enable;
uniform vec3 hero = vec3(0.0); // janela em volta do jogador quando passa por cima dele (na nevasca): centro, raio
uniform vec4 pool[POOLS]; // centro (xy) e o limite do abrigo; só as `pools` primeiras valem (as abertas)
uniform int pools = 0;
uniform vec4 src = vec4(0.0); // Articuno (xy), raio aberto da arena, 1 = sem corpo na cena
uniform vec2 mid = vec2(0.0);
uniform vec4 beat = vec4(0.0); // 0 aviso, 1 golpe, 2 eco, 3 a nevasca chega, 4 ela vai; fração ou s; relógio; na nevasca (1)

// Floco gigante sob o corpo: seis braços com ramos, na grade de arte.
int star(vec2 p, float size) {
	float r = length(p);
	if (r > size || r < 30.0) {
		return 0;
	}
	float a = atan(p.y, p.x) + 0.5236;
	a = abs(mod(a, 1.0472) - 0.5236);
	float x = r * cos(a);
	float y = r * sin(a);
	float d = y;
	// ramos a 60° do braço
	float seg = mod(x, 34.0);
	float at = x - seg;
	float bl = (size - at) * 0.36;
	float t = y / 0.866;
	if (at > 30.0 && t < bl) {
		d = min(d, abs(seg - t * 0.5) * 0.866);
	}
	return d < 3.0 ? 2 : (d < 5.0 ? 1 : 0);
}

// Quanto o gomo recua da frente: 0 no meio dele, fundo na emenda. `n` gomos na volta, cada um de um tamanho.
float puffs(float a, float n, float edge) {
	float x = fract(a) * n;
	float k = floor(x);
	float cut = 0.5 + (h21(vec2(k, n)) - 0.5) * 0.4; // a emenda anda dentro do passo
	float f = x - k;
	float c = f < cut ? k + cut - 1.0 : k + cut;
	float w0 = f < cut ? h21(vec2(mod(k - 1.0, n), n)) : h21(vec2(k, n));
	float w1 = f < cut ? h21(vec2(k, n)) : h21(vec2(mod(k + 1.0, n), n));
	float lo = (f < cut ? k - 1.0 : k) + 0.5 + (w0 - 0.5) * 0.4;
	float hi = (f < cut ? k : k + 1.0) + 0.5 + (w1 - 0.5) * 0.4;
	float t = (x - lo) / (hi - lo) * 2.0 - 1.0;
	float arc = (hi - lo) / n * TAU * edge * 0.5;
	return floor((1.0 - sqrt(max(0.0, 1.0 - t * t))) * min(arc * 0.7, 74.0) / PX) * PX;
}

vec4 storm(vec2 cell, vec2 cw, float fr) {
	vec2 to = cw - src.xy;
	float r = length(to);
	bool going = beat.x > 3.5;
	float u = beat.y;
	float edge = going ? mix(190.0, 980.0, floor(u * 12.0) / 12.0) : mix(860.0, 236.0, floor(u * 12.0) / 12.0);
	float a = atan(to.y, to.x) / TAU + 0.5;
	// rolos de neve: duas camadas de gomos redondos de tamanhos desiguais que rodam em volta do olho
	float turn = fr * (going ? 0.0030 : -0.0036);
	float d = r - edge - min(puffs(a + turn, 13.0, edge), puffs(a - turn * 0.6 + 0.4, 21.0, edge) + 12.0);
	if (d < 0.0) {
		// lascas soltas na frente
		return d > -70.0 && mod(cell.x + fr * 5.0, 14.0) < 5.0 && h21(vec2(floor((cell.x + fr * 5.0) / 14.0) + 3.0, cell.y + 5.0)) < 0.07 * (1.0 + d / 70.0) ? vec4(PUFF[3], 1.0) : vec4(0.0);
	}
	if (d < 22.0) {
		return vec4(d < 8.0 ? PUFF[3] : (d < 14.0 || bayer4(cell) < 0.5 ? PUFF[2] : PUFF[1]), 1.0);
	}
	float thin = going ? 1.0 - u * 0.75 : 1.0;
	float band = floor(d / 26.0);
	float dens = min(0.42 + band * 0.12, 0.94) * thin;
	vec2 sl = vec2(cell.x + fr * 9.0 + cell.y * 0.4, cell.y);
	if (h21(floor(sl / vec2(16.0, 1.0))) < 0.05 * thin && mod(sl.x, 16.0) < 9.0) {
		return vec4(PUFF[3], 1.0); // riscos do vento
	}
	return bayer4(cell) < floor(dens * 8.0) / 8.0 ? vec4(PUFF[1], 1.0) : vec4(0.0);
}

void fragment() {
	vec2 cell = floor(v_world / PX);
	vec2 cw = (cell + 0.5) * PX;
	vec2 hd = cw - hero.xy;
	if (v_slot > 0.5 || dot(hd, hd) < hero.z * hero.z) {
		discard;
	}
	float fr = floor(beat.z * FPS);
	vec4 col = vec4(0.0);
	if (beat.x > 2.5) {
		col = storm(cell, cw, fr);
	} else {
		vec2 cr = cw - mid;
		if (dot(cr, cr) > src.z * src.z) {
			discard;
		}
		float d = 9999.0;
		vec4 near = vec4(0.0);
		for (int i = 0; i < pools; i++) {
			float s = length(cw - pool[i].xy) - pool[i].z;
			if (s < d) {
				d = s;
				near = pool[i];
			}
		}
		vec4 t = texelFetch(fern, ivec2(int(mod(cell.x, TILE)), int(mod(cell.y, TILE))), 0);
		int tone = int(t.g * 255.0 / 64.0 + 0.1);
		float a = ang(cw - near.xy);
		if (beat.x < 0.5) {
			float u = beat.y;
			bool hot = u > 0.87; // acende uma vez e fica: numa área deste tamanho nada pisca
			if (d >= 0.0) {
				// quatro fases: as folhas crescem em toda parte e a placa fecha de longe para a poça
				float phase = floor(u * 4.0);
				float inside = fract(u * 4.0);
				float leaf = (phase + min(1.0, floor(inside * 3.0 + 1.0) / 2.0)) * 0.13;
				float front = mix(760.0, -40.0, floor(u * 16.0) / 15.0);
				float grown = max(leaf, clamp((d - front) / 150.0, 0.0, 1.0));
				// a beira da placa: pontas de gelo desiguais (2 a 11 px de arte) que nascem no limite e apontam para fora
				float arc = a * near.z / 15.0;
				float ak = floor(arc);
				float peak = 0.25 + 0.5 * h21(vec2(ak, near.y));
				float af = fract(arc);
				float tri = af < peak ? af / peak : (1.0 - af) / (1.0 - peak);
				float tooth = floor(1.5 + tri * (2.0 + 8.0 * h21(vec2(ak, near.x)))) * PX * (0.4 + 0.6 * min(1.0, floor(u * 6.0) / 3.0));
				tooth = floor(tooth / PX) * PX;
				if (d < PX) {
					col = vec4(INK, 1.0);
				} else if (d < PX * 2.0 + tooth && u > 0.12) {
					col = vec4(d > tooth ? (hot ? HOT_L : HOT) : (af < peak ? COLD[3] : (d < tooth * 0.5 ? COLD[1] : COLD[2])), 1.0);
				} else if (d < PX * 3.0 + tooth && u > 0.12) {
					col = vec4(0.22, 0.05, 0.04, 1.0);
				} else if (t.r * 1.02 < grown) {
					vec3 c = COLD[tone];
					bool plate = t.r > 0.56 && tone < 2;
					if (plate && (grown - t.r * 1.02 < 0.035 || (tone == 0 && u > 0.6))) {
						c = hot ? HOT_L : HOT; // a brasa: a frente da placa que avança e, no fim, as emendas de todas
					}
					col = vec4(c, 1.0);
				}
			} else {
				// por dentro: a espuma chega até o limite e a pedra fica molhada
				float n = floor(TAU * near.z / 38.0);
				float ax = a / TAU * n;
				float k = floor(ax);
				float hump = 1.0 - pow(abs(fract(ax) - 0.5) * 2.0, 2.0);
				float lap = floor(mod(fr * 0.5 + h21(vec2(k, 3.0)) * 6.0, 6.0));
				float wave = -d - floor((1.0 - hump) * (5.0 + 2.0 * h21(vec2(k, near.x)))) * PX; // a língua da onda recua nas emendas
				float ax2 = ax + 0.5;
				float k2 = floor(ax2);
				float hump2 = 1.0 - pow(abs(fract(ax2) - 0.5) * 2.0, 2.0);
				float wave2 = -d - 16.0 - lap * PX - floor((1.0 - hump2) * 6.0) * PX;
				if (wave >= 0.0 && wave < PX * (hump > 0.6 ? 2.0 : 1.0)) {
					col = vec4(FOAM, 1.0);
				} else if (wave >= PX && wave < PX * 3.0 && hump > 0.3) {
					col = vec4(SAFE, 1.0);
				} else if (wave2 >= 0.0 && wave2 < PX && h21(vec2(k2, 8.0)) < 0.6 && hump2 > 0.25) {
					col = vec4(SAFE, 1.0);
				} else if (d > -44.0 && bayer4(cell) < floor((44.0 + d) / 44.0 * 5.0) / 6.0) {
					col = vec4(WET, 0.9);
				}
			}
			// o floco sob o Articuno
			int s = star((floor((cw - src.xy) / PX) + 0.5) * PX, 60.0 + 150.0 * floor(u * 10.0) / 10.0);
			if (s > 0 && d > 14.0) {
				col = vec4(s == 1 ? INK : (hot ? HOT_L : (mod(fr, 6.0) < 1.0 ? COLD[2] : COLD[3])), 1.0);
			}
		} else if (d >= 0.0) {
			if (beat.x < 1.5) {
				float f = floor(beat.y * FPS);
				// a placa fecha: o fundo da geada vira gelo maciço; rachas escuras abrem do Articuno para fora
				vec3 c = COLD[tone];
				if (f < 1.0) {
					c = mix(c, COLD[2], tone < 2 ? 0.35 : 0.0);
				}
				vec2 rel = cw - src.xy;
				float r = length(rel);
				float ca = ang(rel) / TAU * 14.0;
				float kk = floor(ca);
				float off = (fract(ca) - 0.5) * TAU / 14.0 * r + (h21(vec2(floor(r / 26.0), kk)) - 0.5) * 26.0;
				if (f >= 1.0 && r < 160.0 + f * 190.0 && abs(off) < 5.0) {
					c = abs(off) < 2.0 ? INK : COLD[3];
				}
				col = vec4(c, tone == 0 && f < 1.0 ? 0.9 : 1.0);
			} else {
				float q = beat.y;
				float keep = 1.0 - q * 1.15;
				if (t.r * 0.8 + bayer4(cell) * 0.2 < keep) {
					col = vec4(COLD[tone], 1.0);
				}
			}
			if (d < PX * 2.0 && col.a > 0.0) {
				col = vec4(INK, 1.0);
			}
		} else if (beat.x < 1.5 && d > -PX * 3.0 && h21(vec2(floor(a * near.z / 12.0), 2.0)) < 0.7) {
			col = vec4(FOAM, 1.0);
		}
	}
	if (col.a <= 0.001) {
		discard;
	}
	COLOR = col;
}
