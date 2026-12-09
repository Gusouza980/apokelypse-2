shader_type canvas_item;

// Chão da arena de Planta (Ginásio de Celadon, plano docs/plans/2026-12-09-kanto.md, fatia K5c; scripts/gym_arena.gd e
// scripts/arena_grass.gd). Um quad no mundo, por cima do terreno e do mato e por baixo de tudo que anda. Pixel art na
// grade de arte (SC_PX = 2), paletas dos dados (data/gyms.json, `floor` da arena de Planta). O jardim japonês da Erika:
// - dentro do disco: cascalho rastelado (sulcos ondulados) com anéis de rastelo em volta de cada peça e da beira do lago,
//   ilhas de musgo, pedras de pisar no caminho da ponte, sombra da armação da estufa e luz que passa pelo vidro;
// - o lago (máscara por bits de pond_rows, tiles do layout) com beira de pedrinhas e musgo, água funda com ninfeias, flores
//   de lótus e carpas que nadam; a ponte de madeira laqueada (bridge) por cima;
// - as trepadeiras (vines/vine_src): a linha que rasteja do canteiro até o alvo, o círculo tracejado com brotos (aviso),
//   o emaranhado que prende e o recolher;
// - a sombra das nuvens de pólen (clouds) no chão, com o pontilhado do núcleo (a área que confunde);
// - o anel: cerca de bambu com amarras e lanternas de papel (na fúria, piscam em magenta);
// - fora: a folhagem escura da estufa.
// GL Compatibility: só aritmética e hash, sem textura e sem leitura da tela (nada de BackBufferCopy).

#include "res://shaders/scenery_common.gdshaderinc"

uniform vec2 center = vec2(0.0);
uniform float radius = 416.0;
uniform vec3 stone[5];
uniform vec3 joint = vec3(0.56, 0.54, 0.48);
uniform vec3 rim[4];
uniform vec3 hall = vec3(0.06, 0.12, 0.06);
uniform vec3 moss[4];
uniform vec3 path[3];
uniform vec3 water[4];
uniform vec3 pad[3];
uniform vec3 lotus = vec3(0.96, 0.66, 0.78);
uniform vec3 koi[2];
uniform vec3 wood[3];
uniform vec3 lacquer = vec3(0.78, 0.2, 0.17);
uniform vec3 lamp = vec3(1.0, 0.81, 0.48);
uniform vec3 vine[4];
uniform vec3 pollen[3];
uniform float rage = 0.0;
// Lago: bits por linha do layout (bit x = coluna x), canto do layout no mundo e tamanho; ponte (x0, y0, x1, y1).
uniform int pond_rows[32];
uniform vec2 grid_origin = vec2(0.0);
uniform ivec2 grid_size = ivec2(0);
uniform vec4 bridge = vec4(0.0);
uniform vec2 koi_at[2];
// Anéis do rastelo (centro e meia-largura de cada peça).
uniform vec4 rings[12];
uniform int ring_n = 0;
// Nuvens (x, y, raio agora, opacidade) e trepadeiras (alvo x, y, raio, estado) com a origem de cada uma.
uniform vec4 clouds[12];
uniform int cloud_n = 0;
uniform vec4 vines[8];
uniform vec4 vine_src[8];
uniform int vine_n = 0;

const float RING = 28.0;
const float TILE = 32.0;
const int ART = 16;

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

int fdiv(int a, int b) {
	return int(floor(float(a) / float(b)));
}

// Tile do layout com água (lago ou o vão sob a ponte).
bool in_bridge(vec2 w) {
	return bridge.z > bridge.x && w.x > bridge.x && w.x < bridge.z && w.y > bridge.y && w.y < bridge.w;
}

bool wet_tile(ivec2 t) {
	if (t.x < 0 || t.y < 0 || t.x >= grid_size.x || t.y >= grid_size.y || t.y >= 32) {
		return false;
	}
	if (((pond_rows[t.y] >> t.x) & 1) != 0) {
		return true;
	}
	vec2 c = grid_origin + (vec2(t) + 0.5) * TILE;
	return in_bridge(c);
}

// Distância aproximada (px de arte) à beira, com sinal: > 0 dentro da água, < 0 em terra. Campo suave entre os centros dos
// tiles (bilinear com smoothstep e um pouco de ruído): a beira acompanha a grade nas retas e arredonda os cantos.
float wet_f(ivec2 t) {
	return wet_tile(t) ? 1.0 : 0.0;
}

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
		return -99.0; // longe da água
	}
	if (sum > 3.5) {
		return 99.0; // no meio do lago
	}
	float v = mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
	v += (sc_noise(w / 36.0, 991) - 0.5) * 0.12;
	return (v - 0.5) * 32.0;
}

// Cascalho rastelado: sulcos que ondulam devagar (as linhas do rastelo), com luz na crista.
vec3 gravel(ivec2 ap, float b) {
	vec2 p = vec2(ap);
	float tone = 1.6 + sc_fbm(p / 70.0, 901) * 1.6 + (sc_hash(ap, 902) - 0.5) * 0.9 + (b - 0.5) * 0.5;
	vec3 c = stone[clamp(int(floor(tone)), 0, 4)];
	float v = p.y + 2.2 * sin(p.x * 0.055) + 1.2 * sin(p.x * 0.017 + 1.3);
	float m = v - 4.0 * floor(v / 4.0);
	if (m < 1.0) {
		c = mix(joint, c, 0.25);
	} else if (m < 2.0) {
		c = mix(c, stone[4], 0.55);
	}
	return c;
}

// Sulco concêntrico do rastelo a `d` px de arte de uma peça (ou da beira do lago).
vec3 raked(vec3 c, float d, ivec2 ap) {
	float m = d - 4.0 * floor(d / 4.0);
	vec3 base = stone[clamp(int(floor(2.0 + sc_hash(ap >> 1, 903) * 2.0)), 0, 4)];
	if (m < 1.0) {
		return mix(joint, base, 0.25);
	}
	if (m < 2.0) {
		return mix(base, stone[4], 0.55);
	}
	return base;
}

// Distância (px de arte) da borda de um retângulo arredondado (centro c, meia-largura h) em px de mundo.
float box_d(vec2 w, vec4 r) {
	vec2 q = abs(w - r.xy) - r.zw;
	return (length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0)) / SC_PX;
}

// Água do lago a `d` px de arte da beira: fundo escuro, raso claro, ninfeias com lótus e carpas.
vec3 pond(vec2 w, ivec2 ap, float d, float b, float t) {
	vec2 p = vec2(ap);
	float n = sc_fbm(p / 30.0 + vec2(t * 0.03, t * 0.02), 911) + (b - 0.5) * 0.2;
	vec3 c = d < 2.0 ? water[3] : (d < 5.0 ? water[2] : (n > 0.55 ? water[1] : water[0]));
	// Brilho que corre na superfície.
	float c1 = sc_fbm(p / 18.0 + vec2(t * 0.12, t * 0.07), 912);
	float c2 = sc_fbm(p / 18.0 - vec2(t * 0.1, -t * 0.06), 913);
	if (abs(c1 - c2) < 0.025 && d > 3.0) {
		c = mix(c, water[3], 0.6);
	}
	// Carpas: 3 em cada metade, em voltas de raios diferentes, laranja com mancha branca.
	for (int s = 0; s < 2; s++) {
		for (int k = 0; k < 3; k++) {
			float sp = (0.22 + 0.07 * float(k)) * (s == 0 ? 1.0 : -1.0);
			float a = t * sp + float(k) * 2.1 + float(s) * 0.7;
			vec2 rr = vec2(70.0 + 26.0 * float(k), 26.0 + 9.0 * float(k));
			vec2 kp = koi_at[s] + vec2(cos(a) * rr.x, sin(a) * rr.y);
			vec2 vel = normalize(vec2(-sin(a) * rr.x, cos(a) * rr.y) * sign(sp));
			vec2 q = (w - kp) / SC_PX;
			float along = dot(q, vel);
			float across = dot(q, vec2(-vel.y, vel.x));
			float body = (along / 5.0) * (along / 5.0) + (across / 2.2) * (across / 2.2);
			bool tail = along < -4.0 && along > -8.0 && abs(across) < (-along - 3.0) * 0.6;
			if ((body < 1.0 || tail) && d > 3.0) {
				c = (along > 1.5 && abs(across) < 1.2 && k != 1) ? koi[1] : koi[0];
				if (tail) {
					c = mix(koi[0], water[2], 0.35);
				}
			} else if (body < 1.8 && d > 3.0) {
				c = mix(c, water[0], 0.35); // sombra da carpa
			}
		}
	}
	// Ninfeias: uma por célula de 22 px de arte (sorteada), folha redonda com o corte, às vezes com a flor.
	ivec2 cell = ivec2(fdiv(ap.x, 22), fdiv(ap.y, 22));
	float h = sc_hash(cell, 914);
	if (h < 0.55 && d > 4.0) {
		vec2 cc = vec2(cell * 22) + vec2(5.0 + sc_hash(cell, 915) * 12.0, 5.0 + sc_hash(cell, 916) * 12.0);
		cc += vec2(sin(t * 0.4 + h * 30.0), cos(t * 0.33 + h * 20.0)) * 0.8; // balançam devagar
		float rad = 4.5 + sc_hash(cell, 917) * 3.0;
		vec2 q = p + 0.5 - cc;
		float ang = atan(q.y, q.x);
		float notch = mod(ang - h * 6.28 + 6.28, 6.28);
		if (length(q) < rad && notch > 0.5) {
			float shade = dot(normalize(q + vec2(0.001)), vec2(-0.6, -0.8));
			c = shade > 0.35 ? pad[2] : (shade > -0.3 ? pad[1] : pad[0]);
			if (length(q) < rad - 1.0 && abs(sin(ang * 4.0)) < 0.12) {
				c = pad[0]; // nervuras
			}
			if (h < 0.18 && length(q) < 2.3) {
				c = length(q) < 1.0 ? vec3(1.0, 0.93, 0.6) : lotus;
			}
		} else if (length(q - vec2(1.0, 1.0)) < rad && notch > 0.5) {
			c = mix(c, water[0], 0.4);
		}
	}
	return c;
}

// Ponte de madeira laqueada sobre o lago (corre de norte a sul): tábuas, corrimão vermelho e postes com capa dourada.
vec3 bridge_px(vec2 w, ivec2 ap, float b) {
	float x0 = bridge.x / SC_PX;
	float x1 = bridge.z / SC_PX;
	float y0 = bridge.y / SC_PX - 4.0;
	float y1 = bridge.w / SC_PX + 4.0;
	vec2 p = vec2(ap) + 0.5;
	float fx = (p.x - x0) / (x1 - x0);
	float fy = (p.y - y0) / (y1 - y0);
	// Arco: o meio da ponte é mais alto (mais claro).
	float arch = sin(fy * 3.14159);
	int row = int(floor(p.y / 4.0));
	float tone = 0.8 + arch * 1.2 + sc_hash(ivec2(row, 7), 921) * 0.8 + (b - 0.5) * 0.3;
	vec3 c = wood[clamp(int(floor(tone)), 0, 2)];
	if (int(mod(p.y, 4.0)) == 0) {
		c = wood[0] * 0.8;
	}
	if (sc_hash(ap, 922) < 0.04) {
		c = wood[0];
	}
	// Corrimão: 3 px laqueados de cada lado, com postes a cada 14 px.
	float edge = min(p.x - x0, x1 - p.x);
	if (edge < 3.0) {
		c = edge < 1.0 ? lacquer * 0.55 : (edge < 2.0 ? lacquer : mix(lacquer, vec3(1.0, 0.75, 0.6), 0.3));
		float post = mod(p.y - y0, 14.0);
		if (post < 2.5) {
			c = post < 1.0 ? vec3(0.95, 0.78, 0.32) : lacquer * 0.7;
		}
	}
	return c;
}

// Cerca de bambu do anel (varas que correm em volta, nós, amarras pretas) e as lanternas de papel.
vec3 fence(ivec2 ap, vec2 rel, float u, float t) {
	float ang = atan(rel.y, rel.x);
	float circ = (ang + 3.14159) * radius / SC_PX; // px de arte ao longo do anel
	float rr = (length(rel) - (radius - RING)) / SC_PX;
	int culm = int(floor(rr / 5.0));
	float lr = rr - float(culm) * 5.0;
	vec3 c = lr < 1.0 ? rim[0] : (lr < 2.0 ? rim[3] : (lr < 4.0 ? rim[2] : rim[1]));
	float node = mod(circ + float(culm) * 7.0, 22.0);
	if (node < 1.0) {
		c = rim[1] * 0.7;
	} else if (node < 2.0) {
		c = rim[3];
	}
	// Amarras: 40 em volta.
	float slot = (ang + 3.14159) / 6.28318 * 40.0;
	float fs = fract(slot);
	if (fs > 0.47 && fs < 0.53) {
		c = rim[0];
	}
	// Folhagem por trás da cerca (de fora).
	if (u > 0.62) {
		float f = sc_fbm(vec2(ap) / 6.0, 931) + (sc_bayer(ap) - 0.5) * 0.3;
		c = mix(moss[0] * 0.55, moss[1] * 0.75, step(0.55, f));
	}
	return c;
}

// Lanterna de papel na beira de dentro do anel: 24 em volta (na fúria, piscam em magenta). Devolve a cor (a = 0: nada).
vec4 lantern(vec2 rel, float t) {
	float ang = atan(rel.y, rel.x);
	float slot = (ang + 3.14159) / 6.28318 * 24.0;
	float si = floor(slot);
	float a0 = (si + 0.5) / 24.0 * 6.28318 - 3.14159;
	vec2 lc = vec2(cos(a0), sin(a0)) * (radius - RING - 8.0);
	vec2 q = (rel - lc) / SC_PX;
	vec3 glow = mix(lamp, vec3(1.0, 0.32, 0.6), rage * (0.55 + 0.45 * sin(t * 6.0 + si)));
	float body = (q.x / 4.0) * (q.x / 4.0) + (q.y / 4.8) * (q.y / 4.8);
	if (abs(q.y) < 5.5 && abs(q.x) < 2.5 && abs(q.y) > 4.4) {
		return vec4(rim[0], 1.0); // tampa e fundo pretos
	}
	if (body < 1.0) {
		float rib = mod(q.y + 4.8, 2.4);
		vec3 paper = mix(glow, vec3(1.0, 0.98, 0.9), 0.45 * (1.0 - body));
		if (abs(q.y) < 1.4) {
			paper = mix(lacquer, glow, rage * 0.5); // faixa vermelha do meio
		}
		return vec4(rib < 0.6 ? paper * 0.78 : paper, 1.0);
	}
	float l = length(q);
	if (l < 16.0) {
		return vec4(glow, (1.0 - l / 16.0) * (0.25 + 0.15 * rage));
	}
	return vec4(0.0);
}

// Trepadeiras: devolve a cor por cima (a = 0: nada) e quanto o chão escurece.
vec4 vines_px(vec2 w, ivec2 ap, float b, float t, out float dim) {
	dim = 0.0;
	vec4 out_c = vec4(0.0);
	for (int i = 0; i < 8; i++) {
		if (i >= vine_n) {
			break;
		}
		vec4 v = vines[i];
		if (v.w < 0.0) {
			continue;
		}
		vec2 at = v.xy;
		float r = v.z;
		float st = v.w;
		vec2 rel = w - at;
		float dd = length(rel);
		if (st < 1.0) {
			float u = st;
			// A linha que rasteja do canteiro até o alvo, ondulando, com folhas.
			vec2 s = vine_src[i].xy;
			vec2 axis = at - s;
			float L = max(length(axis), 1.0);
			vec2 dir = axis / L;
			vec2 q = w - s;
			float along = dot(q, dir);
			float across = dot(q, vec2(-dir.y, dir.x));
			float reach = L * u;
			float wig = sin(along * 0.07 + float(i) * 1.7) * 7.0 * min(1.0, along / 30.0);
			float lat = abs(across - wig);
			if (along > 0.0 && along < reach) {
				if (lat < 3.0) {
					out_c = vec4(lat < 1.2 ? vine[2] : vine[1], 1.0);
				} else if (lat < 4.5) {
					out_c = vec4(vine[0], 1.0);
				} else {
					float lf = mod(along + float(i) * 9.0, 22.0);
					float side = mod(floor((along + float(i) * 9.0) / 22.0), 2.0) < 1.0 ? 1.0 : -1.0;
					vec2 lq = vec2(lf - 8.0, (across - wig) * side - 7.0);
					if (length(lq * vec2(0.6, 1.0)) < 3.4) {
						out_c = vec4(lq.y < -0.5 ? vine[3] : vine[2], 1.0);
					}
				}
				if (along > reach - 6.0 && lat < 4.5) {
					out_c = vec4(vine[3], 1.0); // ponta que cresce
				}
			}
			// O alvo: círculo tracejado que pisca cada vez mais rápido, chão escurecendo e brotos que crescem.
			if (dd < r + 3.0) {
				float ang = atan(rel.y, rel.x);
				if (abs(dd - r) < 2.5) {
					float dash = fract(ang * 18.0 / 6.28318 + t * 0.6);
					float blink = step(0.5, fract(t * (2.0 + u * 8.0)));
					if (dash < 0.55) {
						out_c = vec4(mix(vine[3], vec3(1.0, 1.0, 0.85), 0.35 * blink), 1.0);
					}
				} else if (dd < r) {
					dim = max(dim, 0.12 + 0.22 * u);
					// Brotos: pontas que sobem do chão em células de 9 px de arte.
					vec2 g = (w - at) / SC_PX;
					ivec2 cell = ivec2(floor(g / 9.0));
					float hh = sc_hash(cell + ivec2(i * 31, 0), 941);
					vec2 sp = vec2(cell) * 9.0 + vec2(2.0 + hh * 5.0, 2.0 + sc_hash(cell, 942) * 5.0);
					vec2 lq = g - sp;
					float tall = u * 5.0;
					if (abs(lq.x) < 1.0 && lq.y < 0.0 && lq.y > -tall) {
						out_c = vec4(vine[2], 1.0);
					} else if (abs(abs(lq.x) - 1.5) < 0.6 && abs(lq.y + tall) < 0.8 && u > 0.35) {
						out_c = vec4(vine[3], 1.0);
					}
				}
			}
		} else {
			// Preso (1..2) ou recolhendo (2..3): emaranhado em espiral no círculo, com folhas e terra revirada.
			float k = st < 2.0 ? 1.0 : 1.0 - (st - 2.0);
			float burst = st < 2.0 ? min(1.0, (st - 1.0) * 6.0) : 1.0;
			float rr = dd / r;
			if (rr < k * burst * 1.05) {
				dim = max(dim, 0.35 * k);
				float ang = atan(rel.y, rel.x);
				float band = fract(ang * 3.0 / 6.28318 + rr * 1.8 + float(i) * 0.37);
				float band2 = fract(-ang * 2.0 / 6.28318 + rr * 2.4 + float(i) * 0.61);
				if (band < 0.16 || band2 < 0.12) {
					float tone = (band < 0.06 || band2 < 0.04) ? 2.0 : 1.0;
					out_c = vec4(vine[int(tone)], 1.0);
					if (sc_hash(ap, 943 + i) < 0.08) {
						out_c = vec4(vine[3], 1.0);
					}
				} else if (rr > 0.86) {
					out_c = vec4(mix(wood[0], vine[0], 0.4) * (0.8 + 0.2 * b), 1.0); // terra revirada na borda
				}
			}
		}
	}
	return out_c;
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
		float sd = shore(snapped);
		if (in_bridge(snapped + vec2(0.0, 8.0 * sign(center.y - snapped.y))) || in_bridge(snapped)) {
			col = bridge_px(snapped, ap, b);
		} else if (sd > 0.0) {
			col = pond(snapped, ap, sd, b, t);
		} else {
			col = gravel(ap, b);
			// Anéis do rastelo em volta da peça mais perto e da beira do lago.
			float best = 99.0;
			for (int i = 0; i < 12; i++) {
				if (i >= ring_n) {
					break;
				}
				best = min(best, box_d(snapped, rings[i]));
			}
			float sh = -sd;
			if (best < 18.0 && best < sh) {
				col = raked(col, best, ap);
			} else if (sh < 18.0) {
				col = raked(col, sh, ap);
			}
			// Musgo: ilhas soltas, o pé das peças e a beira do lago; pedrinhas na beira da água.
			float mf = sc_fbm(vec2(ap) / 38.0, 951) + (b - 0.5) * 0.12;
			if (mf > 0.66 || best < 3.0 + 2.0 * sc_hash(ap >> 1, 952) || (sh > 2.5 && sh < 5.5 + 2.0 * sc_hash(ap >> 1, 953))) {
				float mt = sc_fbm(vec2(ap) / 9.0, 954) * 3.0 + (b - 0.5) * 0.8;
				col = moss[clamp(int(floor(mt)), 0, 3)];
				if (sc_hash(ap, 955) < 0.06) {
					col = moss[3];
				}
			}
			if (sh <= 2.5) {
				ivec2 c3 = ivec2(fdiv(ap.x, 3), fdiv(ap.y, 3));
				float ph = sc_hash(c3, 956);
				col = ph < 0.4 ? path[0] : (ph < 0.8 ? path[1] : path[2]);
			}
			// Pedras de pisar no caminho da ponte (de norte a sul, pela linha do meio).
			float bx = (bridge.x + bridge.z) * 0.5;
			if (bridge.z > bridge.x && abs(snapped.x - bx) < 30.0 && (snapped.y < bridge.y - 10.0 || snapped.y > bridge.w + 10.0)) {
				float py = snapped.y / SC_PX;
				float k = floor(py / 13.0);
				float ox = (mod(k, 2.0) < 1.0 ? -4.0 : 4.0) + (sc_hash(ivec2(int(k), 3), 957) - 0.5) * 3.0;
				vec2 q = vec2((snapped.x - bx) / SC_PX - ox, py - (k + 0.5) * 13.0);
				float e = (q.x / 7.0) * (q.x / 7.0) + (q.y / 4.6) * (q.y / 4.6);
				if (e < 1.0) {
					col = q.y < -1.5 && q.x < 2.0 ? path[2] : (e > 0.7 ? path[0] : path[1]);
				} else if (e < 1.35 && q.y > 0.0) {
					col *= 0.78; // sombra da pedra
				}
			}
		}
		// Trepadeiras.
		float dim;
		vec4 vc = vines_px(snapped, ap, b, t, dim);
		col *= 1.0 - dim;
		if (vc.a > 0.0) {
			col = vc.rgb;
		}
		// Sombra das nuvens de pólen e o pontilhado do núcleo (a área que confunde).
		for (int i = 0; i < 12; i++) {
			if (i >= cloud_n) {
				break;
			}
			vec4 c = clouds[i];
			if (c.z <= 0.0) {
				continue;
			}
			float cd = length(snapped - c.xy);
			if (cd < c.z) {
				float k = 0.3 * c.w * (1.0 - 0.4 * cd / c.z);
				if (b < 0.75) {
					col = mix(col, pollen[0] * 0.92, k);
				}
				if (abs(cd - c.z * 0.85) < 2.0 && ((ap.x + ap.y) & 1) == 0 && c.w > 0.3) {
					col = mix(col, pollen[1], 0.75);
				}
			}
		}
		// Armação da estufa: sombra fina das vigas do vidro; luz que passa pelos painéis.
		vec2 g = snapped / 128.0 + vec2(snapped.y / 512.0, 0.0);
		vec2 fg = fract(g);
		if (fg.x < 0.025 || fg.y < 0.025) {
			col *= 0.9;
		}
		float sun = sc_fbm(snapped / 220.0 + vec2(t * 0.02, t * 0.013), 961);
		if (sun > 0.6 && b < (sun - 0.6) * 3.0) {
			col = mix(col, vec3(1.0, 0.98, 0.86), 0.12);
		}
		// Lanternas e o brilho delas no chão.
		vec4 ln = lantern(rel, t);
		col = mix(col, ln.rgb, ln.a * (ln.a >= 1.0 ? 1.0 : step(b, ln.a * 2.5) * 0.6));
		// Sombra da cerca sobre o chão (mais forte em cima) e oclusão na beira.
		float near = open - d;
		float kk = rel.y < 0.0 ? 26.0 : 12.0;
		if (near < kk * (0.6 + b * 0.4)) {
			col *= 0.76;
		} else if (near < kk * 1.6 * (0.6 + b * 0.4)) {
			col *= 0.88;
		}
	} else if (d < radius + 40.0) {
		float u = (d - open) / (radius + 40.0 - open);
		col = fence(ap, rel, u, t);
		col *= mix(0.78, 1.04, smoothstep(0.0, 0.6, u));
	} else {
		// Folhagem escura da estufa, que some no escuro.
		float f = sc_fbm(vec2(ap) / 7.0, 971) + (b - 0.5) * 0.3;
		col = hall * (0.75 + 0.55 * step(0.52, f));
		if (sc_hash(ap >> 1, 972) < 0.015) {
			col = mix(hall, lotus, 0.35);
		}
		float fade = smoothstep(radius + 40.0, radius + 520.0, d + (b - 0.5) * 40.0);
		col *= mix(1.0, 0.3, fade);
	}
	COLOR = vec4(col, 1.0);
}
