shader_type canvas_item;

// Chão da arena de Veneno (Ginásio de Fuchsia, plano docs/plans/2026-12-09-kanto.md, fatia K5d; scripts/gym_arena.gd e
// scripts/arena_poison.gd). Um quad no mundo, por cima do terreno e do mato e por baixo de tudo que anda. Pixel art na
// grade de arte (SC_PX = 2), paletas dos dados (data/gyms.json, `floor` da arena de Veneno). O dojo ninja do Koga:
// - dentro do disco: tatames de palha (2 × 1 tiles, em blocos alternados deitados/em pé) com a faixa de pano roxo-escuro
//   nas bordas compridas, desgaste e manchas de veneno que apodrecem a palha perto das poças e dos barris; o brasão do dojo
//   (estrela ninja num anel) pintado no meio, desbotado;
// - as poças tóxicas (máscara por bits de pool_rows, tiles do layout) com crosta preta, lodo roxo que gira, película e bolhas
//   verdes que estouram;
// - a sombra do gás no chão (gas) com o tracejado do núcleo (a área que fere) e a sombra das bombas de fumaça (puffs);
// - o anel: parede do dojo com shoji iluminados por trás (treliça de madeira escura), pilares, estandartes roxos com o
//   brasão e sombras de ninjas que correm atrás do papel; na fúria, o papel fica vermelho-arroxeado e pisca;
// - fora: o escuro com névoa roxa.
// GL Compatibility: só aritmética e hash, sem textura e sem leitura da tela (nada de BackBufferCopy).

#include "res://shaders/scenery_common.gdshaderinc"

uniform vec2 center = vec2(0.0);
uniform float radius = 416.0;
uniform vec3 tatami[5];
uniform vec3 heri[3];
uniform vec3 stain = vec3(0.25, 0.14, 0.27);
uniform vec3 ooze[5];
uniform vec3 slime = vec3(0.66, 0.88, 0.29);
uniform vec3 gas[4];
uniform vec3 smoke[3];
uniform vec3 rim[4];
uniform vec3 lamp = vec3(1.0, 0.81, 0.53);
uniform vec3 banner = vec3(0.35, 0.16, 0.49);
uniform vec3 crest = vec3(0.85, 0.77, 0.94);
uniform vec3 hall = vec3(0.04, 0.03, 0.06);
uniform float rage = 0.0;
// Poças: bits por linha do layout (bit x = coluna x), canto do layout no mundo e tamanho.
uniform int pool_rows[32];
uniform vec2 grid_origin = vec2(0.0);
uniform ivec2 grid_size = ivec2(0);
// Barris (centro no mundo): a mancha de veneno em volta.
uniform vec2 spills[8];
uniform int spill_n = 0;
// Gás (x, y, raio agora, opacidade) e o núcleo (fração do raio); bombas de fumaça (x, y, raio, estado: 0..1 estouro, 1..2 junta).
uniform vec4 gas_c[10];
uniform int gas_n = 0;
uniform float core = 0.85;
uniform vec4 puffs[8];
uniform int puff_n = 0;

const float RING = 28.0;
const float TILE = 32.0;

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

int fdiv(int a, int b) {
	return int(floor(float(a) / float(b)));
}

float wet_f(ivec2 t) {
	if (t.x < 0 || t.y < 0 || t.x >= grid_size.x || t.y >= grid_size.y || t.y >= 32) {
		return 0.0;
	}
	return ((pool_rows[t.y] >> t.x) & 1) != 0 ? 1.0 : 0.0;
}

// Distância aproximada (px de mundo) à beira da poça, com sinal: > 0 dentro, < 0 fora (campo suave entre os centros dos
// tiles, como o lago de Celadon).
float shore(vec2 w) {
	vec2 g = (w - grid_origin) / TILE - 0.5;
	ivec2 t = ivec2(floor(g));
	vec2 f = g - vec2(t);
	f = f * f * (3.0 - 2.0 * f);
	float a = wet_f(t);
	float b = wet_f(t + ivec2(1, 0));
	float c = wet_f(t + ivec2(0, 1));
	float d = wet_f(t + ivec2(1, 1));
	float sum = a + b + c + d;
	if (sum < 0.5) {
		return -99.0;
	}
	if (sum > 3.5) {
		return 99.0;
	}
	float v = mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
	v += (sc_noise(w / 30.0, 1301) - 0.5) * 0.16;
	return (v - 0.5) * 32.0;
}

// Tatame: blocos de 2 × 2 tiles (32 × 32 px de arte) com dois tatames deitados ou dois em pé, alternados como no dojo.
vec3 mat_px(ivec2 q, float b) {
	ivec2 blk = ivec2(fdiv(q.x, 32), fdiv(q.y, 32));
	ivec2 l = q - blk * 32;
	bool lying = ((blk.x + blk.y) & 1) == 0;
	int along = lying ? l.x : l.y;
	int across = lying ? (l.y & 15) : (l.x & 15);
	int which = lying ? (l.y >> 4) : (l.x >> 4);
	ivec2 mid = blk * 2 + (lying ? ivec2(0, which) : ivec2(which, 0));
	float base = 1.5 + sc_hash(mid, 1311) * 1.3 + (sc_fbm(vec2(q) / 60.0, 1312) - 0.5) * 1.0;
	// Faixa de pano (heri) nas bordas compridas: 1 px escuro e 1 px com o desenho miúdo.
	if (across == 0 || across == 15) {
		return heri[0];
	}
	if (across == 1 || across == 14) {
		return (along & 3) == 1 ? heri[2] : heri[1];
	}
	// Emenda nas pontas.
	if (along == 0 || along == 31) {
		return tatami[0] * 0.8;
	}
	// Palha: fios ao longo do tatame (fileiras alternadas), trama leve a cada 4 px, brilho de um lado do tatame.
	float sheen = float(across - 2) / 11.0;
	float tone = base + ((across & 1) == 0 ? 0.45 : 0.0) + (b - 0.5) * 0.3 + (sheen - 0.5) * 0.5;
	if ((along & 3) == 0 && (across & 1) == 1) {
		tone -= 0.45;
	}
	if (sc_hash(q, 1313) < 0.035) {
		tone += 0.8;
	}
	return tatami[clamp(int(floor(tone)), 0, 4)];
}

// Brasão do dojo no meio: anel e a estrela ninja de 4 pontas, pintados e desbotados (0..1 de tinta).
float crest_ink(vec2 rel) {
	float d = length(rel);
	float k = 0.0;
	if (abs(d - 64.0) < 5.0) {
		k = 1.0;
	}
	float ang = atan(rel.y, rel.x);
	float star = 48.0 * pow(abs(cos(ang * 2.0)), 6.0) + 12.0;
	if (d < star && d > 7.0) {
		k = 1.0;
	}
	return k;
}

// Shoji do anel: pilares, treliça sobre o papel aceso, estandartes, sombras de ninja e o peitoril de madeira por dentro.
vec3 dojo_wall(ivec2 ap, vec2 rel, float u, float t) {
	float ang = atan(rel.y, rel.x);
	float circ = (ang + 3.14159) * radius / SC_PX; // px de arte ao longo do anel
	float rr = (length(rel) - (radius - RING)) / SC_PX; // px de arte para fora
	// Peitoril (engawa) de madeira clara por dentro.
	if (rr < 3.0) {
		return rr < 1.0 ? rim[0] : (fract(circ / 9.0) < 0.1 ? rim[1] : rim[2]);
	}
	float slot = circ / 30.0;
	float si = floor(slot);
	float fs = (slot - si) * 30.0;
	// Pilares escuros entre os painéis.
	if (fs < 3.0 || rr > 17.0) {
		vec3 c = fs < 1.0 ? rim[0] : rim[1];
		if (rr > 17.0) {
			c = rim[0] * (0.8 + 0.4 * sc_hash(ap >> 1, 1321));
		}
		return c;
	}
	// Papel aceso com a treliça (kumiko).
	vec3 glow = mix(lamp, vec3(1.0, 0.32, 0.48), rage * (0.6 + 0.4 * sin(t * 5.0 + si)));
	vec3 c = mix(rim[3], glow, 0.35 + 0.15 * sin(t * 0.7 + si * 1.7));
	float gx = fs - 3.0;
	float gy = rr - 3.0;
	if (mod(gx, 9.0) < 1.0 || mod(gy, 7.0) < 1.0) {
		c = rim[1];
	}
	// Estandarte roxo a cada 4 painéis, com o brasão claro.
	if (mod(si, 4.0) < 1.0 && gx > 5.0 && gx < 22.0) {
		c = banner * (gx < 6.0 ? 0.7 : 1.0);
		vec2 m = vec2(gx - 13.5, gy - 6.5);
		float md = length(m);
		if (abs(md - 3.5) < 0.8 || (abs(m.x) < 0.7 && abs(m.y) < 3.0) || (abs(m.y) < 0.7 && abs(m.x) < 3.0)) {
			c = crest;
		}
	}
	// Sombras de ninja correndo atrás do papel (três, cada uma na sua volta).
	for (int k = 0; k < 3; k++) {
		float sp = 0.18 + 0.07 * float(k);
		float pos = mod(t * sp * radius / SC_PX * (k == 1 ? -1.0 : 1.0) + float(k) * 900.0, 6.28318 * radius / SC_PX);
		float dx = circ - pos;
		vec2 sh = vec2(dx, gy - 6.0);
		float body = (sh.x / 2.4) * (sh.x / 2.4) + (sh.y / 5.0) * (sh.y / 5.0);
		float head = length(sh - vec2(0.6, -6.5)) / 1.9;
		if ((body < 1.0 || head < 1.0) && fs >= 3.0) {
			c = mix(c, rim[0], 0.62);
		}
	}
	return c * mix(0.92, 1.06, smoothstep(0.0, 0.5, u));
}

void fragment() {
	ivec2 ap = ivec2(floor(wpos / SC_PX));
	vec2 snapped = (vec2(ap) + 0.5) * SC_PX;
	vec2 rel = snapped - center;
	float d = length(rel);
	float open = radius - RING;
	float b = sc_bayer(ap);
	float t = TIME;
	vec3 col;
	if (d < open) {
		ivec2 q = ivec2(floor(rel / SC_PX)) + ivec2(16, 16);
		float sd = shore(snapped);
		if (sd > 0.0) {
			// Poça tóxica: crosta, lodo que gira, película e bolhas.
			if (sd < 3.0) {
				col = sd < 1.5 ? ooze[0] * 0.6 : ooze[1];
			} else {
				vec2 p = snapped / SC_PX;
				vec2 sw = vec2(sc_noise(p / 14.0 + vec2(t * 0.06, 0.0), 1331), sc_noise(p / 14.0 + vec2(0.0, t * 0.05), 1332));
				float n = sc_fbm(p / 18.0 + sw * 1.6 + vec2(t * 0.03, -t * 0.02), 1333) + (b - 0.5) * 0.18;
				col = n > 0.66 ? ooze[3] : (n > 0.5 ? ooze[2] : (n > 0.34 ? ooze[1] : ooze[0]));
				if (sd < 7.0) {
					col = mix(col, ooze[0], 0.4);
				}
				float film = sc_fbm(p / 9.0 - vec2(t * 0.05, t * 0.04), 1334);
				if (film > 0.64 && film < 0.675) {
					col = mix(col, slime, 0.5);
				}
				ivec2 bc = ivec2(fdiv(ap.x, 7), fdiv(ap.y, 7));
				float ph = fract(t * (0.35 + sc_hash(bc, 1335) * 0.5) + sc_hash(bc, 1336));
				if (sc_hash(bc, 1337) < 0.5 && sd > 6.0) {
					vec2 bp = vec2(bc * 7) + vec2(2.0 + sc_hash(bc, 1338) * 3.0, 2.0 + sc_hash(bc, 1339) * 3.0);
					float bd = length(vec2(ap) + 0.5 - bp);
					float br = ph * 3.2;
					if (ph < 0.82 && bd < br) {
						col = bd > br - 0.9 ? ooze[4] : ooze[3];
						if (bd < 0.9 && br > 1.6) {
							col = vec3(1.0, 0.94, 1.0);
						}
					} else if (ph >= 0.82 && abs(bd - br * 1.35) < 0.6) {
						col = slime;
					}
				}
			}
		} else {
			col = mat_px(q, b);
			// Desgaste da palha (mais claro) e as manchas de veneno perto das poças, dos barris e soltas.
			float wear = sc_fbm(snapped / 90.0, 1341);
			if (wear > 0.64 && b < (wear - 0.64) * 4.0) {
				col = mix(col, tatami[4], 0.35);
			}
			float sp = clamp((sd + 44.0) / 44.0, 0.0, 1.0);
			for (int i = 0; i < 8; i++) {
				if (i >= spill_n) {
					break;
				}
				float dd = length(snapped - spills[i]);
				sp = max(sp, clamp(1.0 - dd / 70.0, 0.0, 1.0));
			}
			float blot = sc_fbm(snapped / 26.0, 1342) + sp * 0.55 + (b - 0.5) * 0.08;
			if (blot > 0.78) {
				col = blot > 0.84 ? stain : mix(col, stain, 0.5);
				if (blot > 0.9 && sc_hash(ap, 1343) < 0.2) {
					col = ooze[2]; // gota fresca
				}
			}
			if (sd > -3.0) {
				col = ooze[0] * 0.7; // crosta preta na beira
			}
			// Brasão desbotado no meio.
			if (d < 74.0) {
				float k = crest_ink(rel);
				if (k > 0.0 && sc_fbm(snapped / 6.0, 1344) > 0.3) {
					col = mix(col, crest, 0.55);
				}
			}
		}
		// Sombra do gás no chão e o tracejado do núcleo.
		for (int i = 0; i < 10; i++) {
			if (i >= gas_n) {
				break;
			}
			vec4 g = gas_c[i];
			if (g.z <= 0.0) {
				continue;
			}
			float gd = length(snapped - g.xy);
			if (gd < g.z) {
				float k = 0.38 * g.w * (1.0 - 0.35 * gd / g.z);
				if (b < 0.8) {
					col = mix(col, gas[0] * 0.8, k);
				}
				float cr = g.z * core;
				float ang = atan(snapped.y - g.y, snapped.x - g.x);
				if (abs(gd - cr) < 2.0 && fract(ang * 14.0 / 6.28318 - t * 0.15) < 0.55 && g.w > 0.3) {
					col = mix(col, slime, 0.7);
				}
			}
		}
		// Bombas de fumaça: sombra redonda que abre (estouro) ou que fecha (junta).
		for (int i = 0; i < 8; i++) {
			if (i >= puff_n) {
				break;
			}
			vec4 p = puffs[i];
			float pd = length(snapped - p.xy);
			float k = p.w < 1.0 ? (1.0 - p.w) : (p.w - 1.0);
			float pr = p.w < 1.0 ? p.z * (0.5 + 0.6 * p.w) : p.z * (1.2 - 0.5 * (p.w - 1.0));
			if (pd < pr && b < 0.85) {
				col = mix(col, smoke[0] * 0.6, 0.35 * k);
			}
			if (p.w >= 1.0 && abs(pd - pr) < 2.0 && fract(atan(snapped.y - p.y, snapped.x - p.x) * 10.0 / 6.28318 + t * 0.6) < 0.5) {
				col = mix(col, gas[2], 0.6); // aviso: o círculo que fecha em volta de quem vai sumir
			}
		}
		// Luz dos shoji: mais clara perto da parede, tom quente; oclusão na beira.
		float near = open - d;
		vec3 warm = mix(lamp, vec3(1.0, 0.35, 0.5), rage * 0.6);
		col = mix(col, col * warm * 1.25, clamp(1.0 - near / 120.0, 0.0, 1.0) * 0.35);
		float kk = rel.y < 0.0 ? 22.0 : 10.0;
		if (near < kk * (0.6 + b * 0.4)) {
			col *= 0.72;
		} else if (near < kk * 1.6 * (0.6 + b * 0.4)) {
			col *= 0.86;
		}
		// Penumbra do dojo no meio (a luz vem das paredes).
		col *= mix(0.92, 1.0, smoothstep(40.0, open * 0.9, d));
	} else if (d < radius + 40.0) {
		float u = (d - open) / (radius + 40.0 - open);
		col = dojo_wall(ap, rel, u, t);
	} else {
		float f = sc_fbm(vec2(ap) / 9.0 + vec2(t * 0.02, 0.0), 1351) + (b - 0.5) * 0.3;
		col = hall * (0.8 + 0.6 * step(0.55, f));
		if (f > 0.62) {
			col = mix(col, gas[0], 0.25);
		}
		float fade = smoothstep(radius + 40.0, radius + 520.0, d + (b - 0.5) * 40.0);
		col *= mix(1.0, 0.35, fade);
	}
	COLOR = vec4(col, 1.0);
}
