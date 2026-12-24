shader_type canvas_item;

// Piso da arena do Moltres, final da Estrada Vitória: o Relógio do Cume (plano docs/plans/2026-12-22-kanto-mapas-secretos.md,
// S4f; scripts/gym_arena.gd monta o quad e scripts/pyre_arena_art.gd entrega texturas e estado). A arte é pintada fora do
// jogo por tools/paint_pyre_arena.py: `art` tem 3 painéis de SIZE px: [inteiro | consumido | meta].
// meta: R = classe (0 chão, 1 fixo, 2 longe), G = limiar do consumo, B = ordem da junta (0 = miolo da laje).
// `state` (SIDE x SIDE, nearest) vem da mecânica: R = fogo (4 degraus de altura), G = cinza (inteira; menos = sumindo, em
// pontilhado; 224 e 240 = recém-caída, ainda com brasas), B = aviso (3 degraus), A > 0 = há algo nesta célula ou nas oito
// em volta (sem isso o ponto não lê mais nada). A área desenhada é a das células de 64 px, sem mentir:
// - fogo e aviso (ferem): a quina de fora quase não arredonda (RAD_HOT) e o canto de dentro da escada é preenchido por um
//   chanfro de CHAMFER px de brasa baixa; o desenho nunca esconde onde fere, e passa da célula só nesse chanfro;
// - cinza (abriga): a quina de fora arredonda bastante (RAD_ASH) e a beira ondula até WOB px para dentro; nunca passa da
//   célula. Fora dela só há pó solto, ralo.
// `burn`: quanto a arena já se consumiu (fase da luta); `cool`: a montanha esfriando (vitória).
// `inferno`: aviso do Incêndio (0..1): tudo o que não é cinza acende pelas juntas e a cinza fica branca, com contorno.
// `blast`: xy = de onde a onda do Incêndio saiu (px de arte), z = raio dela (< 0: não há), w = brasa que fica (0..1).
// `sun`: aviso do Sol Descendente (0..1). A sombra de cada coluna de pé (`col_up`, 0.5 = ainda vai subir) é o retângulo
// da regra (arena_pyre.gd, `shelter_of`): `sh_l` px para fora do centro a partir do meio dela, `sh_w` de meia largura.
// `scorch`: raio da onda de luz do impacto (< 0: não há).
// Sem leitura de tela; GL Compatibility.

#include "res://shaders/scenery_common.gdshaderinc"

const int SIZE = 1088;
const int SIDE = 26;
const int ORG = 128;
const ivec2 FIELD = ivec2(192, 144); // um quadro do campo de chamas de flames.png // SIZE / 2 - SIDE * 16: canto da grade de células na arte
const float RAD_HOT = 3.0;
const float RAD_ASH = 12.0;
const float CHAMFER = 14.0;
const float WOB = 2.5;
const vec3 CHAR = vec3(0.105, 0.050, 0.050);
const vec3 INK = vec3(0.055, 0.040, 0.047);
const vec3 HOT0 = vec3(0.290, 0.085, 0.063);
const vec3 HOT1 = vec3(0.620, 0.190, 0.082);
const vec3 HOT2 = vec3(0.930, 0.450, 0.140);
const vec3 HOT3 = vec3(1.000, 0.800, 0.400);
const vec3 WHITE = vec3(1.000, 0.957, 0.808);
const vec3 ASH0 = vec3(0.330, 0.315, 0.335);
const vec3 ASH1 = vec3(0.520, 0.505, 0.530);
const vec3 ASH2 = vec3(0.690, 0.675, 0.690);
const vec3 ASH3 = vec3(0.840, 0.830, 0.830);
const vec3 SHADE = vec3(0.36, 0.35, 0.52);
const vec3 HAZE0 = vec3(0.051, 0.055, 0.086);
const vec3 HAZE1 = vec3(0.078, 0.086, 0.130);
const vec3 HAZE2 = vec3(0.110, 0.125, 0.180);

uniform vec2 center = vec2(0.0);
uniform float radius = 832.0;
uniform sampler2D art : filter_nearest, repeat_disable;
uniform sampler2D state : filter_nearest, repeat_disable;
uniform sampler2D flames : filter_nearest, repeat_disable;
uniform float burn = 0.0;
uniform float cool = 0.0;
uniform float inferno = 0.0;
uniform vec4 blast = vec4(0.0, 0.0, -1.0, 0.0);
uniform float sun = 0.0;
uniform float scorch = -1.0;
uniform float col_up[8];
uniform vec2 col_at[8];
uniform vec2 col_out[8]; // para fora do centro, unitário
uniform float sh_w = 23.0;
uniform float sh_l = 116.0;
uniform float rage = 0.0;
uniform vec3 hall = vec3(0.051, 0.055, 0.086);

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

vec4 cell_state(ivec2 c) {
	return texelFetch(state, clamp(c, ivec2(0), ivec2(SIDE - 1)), 0);
}

// Distância com sinal à beira da área (positiva dentro), em px de arte. `n`: as nove células em volta (0 ou 1; a do
// ponto é n[4]), q: o ponto dentro da célula. `rad`: raio das quinas de fora. `cham`: cateto do chanfro que preenche o
// canto de dentro de uma escada (0 = não há); com ele, a beira da célula acesa ao lado do chanfro deixa de ser beira.
float edge(bool n[9], vec2 q, float rad, float cham) {
	vec2 p = vec2(32.0) - q;
	if (n[4]) {
		float l = n[3] ? 99.0 : q.x;
		float r = n[5] ? 99.0 : p.x;
		float u = n[1] ? 99.0 : q.y;
		float d = n[7] ? 99.0 : p.y;
		float dx = min(l, r);
		float dy = min(u, d);
		if (dx < rad && dy < rad) {
			return rad - length(vec2(rad - dx, rad - dy));
		}
		if (cham > 0.0) {
			if (!n[3]) {
				if (n[0]) l = max(l, (cham - q.y + q.x) * 0.7071);
				if (n[6]) l = max(l, (cham - p.y + q.x) * 0.7071);
			}
			if (!n[5]) {
				if (n[2]) r = max(r, (cham - q.y + p.x) * 0.7071);
				if (n[8]) r = max(r, (cham - p.y + p.x) * 0.7071);
			}
			if (!n[1]) {
				if (n[0]) u = max(u, (cham - q.x + q.y) * 0.7071);
				if (n[2]) u = max(u, (cham - p.x + q.y) * 0.7071);
			}
			if (!n[7]) {
				if (n[6]) d = max(d, (cham - q.x + p.y) * 0.7071);
				if (n[8]) d = max(d, (cham - p.x + p.y) * 0.7071);
			}
			return min(min(l, r), min(u, d));
		}
		return min(dx, dy);
	}
	float d = -99.0;
	if (n[3]) d = max(d, -q.x);
	if (n[5]) d = max(d, -p.x);
	if (n[1]) d = max(d, -q.y);
	if (n[7]) d = max(d, -p.y);
	if (cham > 0.0) {
		float s = 99.0;
		if (n[3] && n[1]) s = min(s, q.x + q.y);
		if (n[5] && n[1]) s = min(s, p.x + q.y);
		if (n[3] && n[7]) s = min(s, q.x + p.y);
		if (n[5] && n[7]) s = min(s, p.x + p.y);
		if (s < 99.0) d = max(d, (cham - s) * 0.7071);
	}
	return d;
}

// Ruído de valor com a inclinação junto (os mesmos quatro sorteios): para a luz dos montinhos de cinza.
float noise_g(vec2 p, int s, out vec2 grad) {
	vec2 i = floor(p);
	vec2 f = p - i;
	vec2 u = f * f * (3.0 - 2.0 * f);
	ivec2 c = ivec2(i);
	float a = sc_hash(c, s);
	float b = sc_hash(c + ivec2(1, 0), s);
	float d = sc_hash(c + ivec2(0, 1), s);
	float e = sc_hash(c + ivec2(1, 1), s);
	vec2 du = 6.0 * f * (1.0 - f);
	grad = vec2(mix(b - a, e - d, u.y) * du.x, mix(d - a, e - b, u.x) * du.y);
	return mix(mix(a, b, u.x), mix(d, e, u.x), u.y);
}

// O longe: nuvens escuras lá embaixo, em dois tons, que andam devagar e em passos.
vec3 far_col(vec2 w) {
	ivec2 ap = ivec2(floor(w / SC_PX));
	float t = floor(TIME * 3.0) / 3.0;
	float n = sc_fbm(vec2(ap) / vec2(210.0, 84.0) + vec2(t * 0.012, 0.0), 1971) + (sc_bayer(ap) - 0.5) * 0.07;
	return n > 0.66 ? HAZE2 : (n > 0.55 ? HAZE1 : HAZE0);
}

void fragment() {
	ivec2 ap = ivec2(floor((wpos - center) / SC_PX)) + ivec2(SIZE / 2);
	vec3 col = hall;
	int cls = 2;
	vec4 m = vec4(0.0);
	if (ap.x >= 0 && ap.y >= 0 && ap.x < SIZE && ap.y < SIZE) {
		m = texelFetch(art, ap + ivec2(SIZE * 2, 0), 0);
		cls = int(m.r * 255.0 + 0.5);
	}
	if (cls == 2) {
		col = far_col(wpos);
	} else {
		float b = sc_bayer(ap);
		int beat = int(floor(TIME * 9.0));
		bool vein = false;
		{
			col = texelFetch(art, ap, 0).rgb;
			// A arena se consome: o calor sai das bocas e do sol para fora, com a beira pontilhada.
			if (burn > 0.0 && burn > m.g + (b - 0.5) * 0.05) {
				col = texelFetch(art, ap + ivec2(SIZE, 0), 0).rgb;
				if (col.r > 0.14 && col.r > col.g * 2.2) {
					// brasa morta nas juntas: respira devagar, em passos, sempre abaixo de qualquer aviso; apaga na vitória
					vein = true;
					float pulse = sc_hash(ap / 6, 1972 + (beat / 5) % 4);
					if (cool > 0.0) {
						col = cool > sc_hash(ap / 3, 1973) ? vec3(0.085, 0.060, 0.066) : col * 0.7;
					} else if (pulse < 0.12) {
						col *= 1.18;
					}
				}
			}
		}
		if (cls == 0) {
			ivec2 fp = ap - ivec2(ORG);
			ivec2 cell = fp >> 5;
			vec2 q = vec2(fp - cell * 32) + 0.5;
			// As nove células em volta do ponto: S[(dy + 1) * 3 + dx + 1]. Sem nada por perto, só a do meio é lida.
			vec4 S[9];
			for (int k = 0; k < 9; k++) S[k] = vec4(0.0);
			S[4] = cell_state(cell);
			bool busy = S[4].a > 0.0;
			if (busy) {
				S[0] = cell_state(cell + ivec2(-1, -1));
				S[1] = cell_state(cell + ivec2(0, -1));
				S[2] = cell_state(cell + ivec2(1, -1));
				S[3] = cell_state(cell + ivec2(-1, 0));
				S[5] = cell_state(cell + ivec2(1, 0));
				S[6] = cell_state(cell + ivec2(-1, 1));
				S[7] = cell_state(cell + ivec2(0, 1));
				S[8] = cell_state(cell + ivec2(1, 1));
			}
			vec4 so = S[4];
			vec4 sl = S[3];
			vec4 sr = S[5];
			vec4 su = S[1];
			vec4 sd = S[7];
			float seam = m.b;
			vec2 rel = vec2(ap - ivec2(SIZE / 2)) + 0.5;
			// Sol Descendente: o chão clareia em degraus e só a sombra das colunas fica como era, fria.
			bool shade = false;
			if (sun > 0.0 || scorch >= 0.0) {
				float dim = 0.0;
				for (int i = 0; i < 8; i++) {
					if (col_up[i] > 0.0) {
						vec2 o = col_out[i];
						vec2 to = rel - col_at[i];
						float along = dot(to, o);
						float cross_d = abs(to.x * o.y - to.y * o.x);
						if (along > 0.0 && along < sh_l && cross_d < sh_w) {
							float rim = min(min(along, sh_l - along), sh_w - cross_d);
							float v = col_up[i] > 0.75 ? 1.0 : ((rim < 1.5 || b < 0.5) ? 0.6 : 0.0);
							dim = max(dim, rim < 1.5 && v > 0.9 ? 1.3 : v);
						}
					}
				}
				shade = dim > 0.9;
				if (dim > 1.2) {
					col = INK;
				} else if (dim > 0.0) {
					col = mix(col, col * SHADE, dim);
				}
				if (!shade && sun > 0.0) {
					if (vein) col = mix(col, vec3(dot(col, vec3(0.34))), 0.7); // a brasa morta não acende com a luz do sol
					float lit = floor(sun * 5.0 + b * 0.9) / 5.0;
					col = col * (1.0 + 0.42 * lit) + vec3(0.150, 0.095, 0.020) * lit;
				}
				if (!shade && scorch >= 0.0) {
					float ring = abs(length(rel) - scorch);
					if (ring < 22.0 && b < 1.0 - ring / 22.0) {
						col = ring < 7.0 ? WHITE : HOT3;
					}
				}
			}
			bool ashen = so.g > 0.0;
			// Incêndio: o aviso sobe pelas juntas de tudo o que não é cinza.
			if (inferno > 0.0 && !ashen) {
				if (seam > 0.0) {
					col = seam < inferno ? (seam < inferno - 0.45 ? HOT2 : HOT1) : col;
				} else if (b < inferno * 0.55) {
					col = mix(col, HOT0, 0.55);
				}
			}
			if (blast.z >= 0.0 && !ashen) {
				float dist = length(rel - blast.xy);
				float ring = abs(dist - blast.z);
				if (ring < 30.0 && b < 1.15 - ring / 30.0) {
					float f = sc_hash(ap / 2, 1975 + beat % 3);
					col = f < 0.3 ? HOT3 : (f < 0.75 ? HOT2 : HOT1);
				} else if (dist < blast.z && blast.w > 0.0) {
					if (seam > 0.0 && seam < blast.w) {
						col = HOT1;
					} else if (b < blast.w * 0.3) {
						col = mix(col, HOT0, 0.6);
					}
				}
			}
			if (busy) {
				// Cinza: pó solto. Montinhos com a luz de cima e da esquerda, a pedra do piso aparecendo onde ele é ralo,
				// brasas morrendo enquanto é nova, fio escuro na beira e sopros para fora. Não pega fogo.
				bool on[9];
				vec3 any = vec3(0.0);
				for (int k = 0; k < 9; k++) {
					on[k] = S[k].g > 0.0;
					any += S[k].rgb;
				}
				float da = any.g > 0.0 ? edge(on, q, RAD_ASH, 0.0) : -99.0;
				if (so.g > 0.0) {
					da -= sc_noise(vec2(ap) / 4.5, 1974) * WOB;
					if (da > 0.0 && (so.g > 0.8 || b < so.g)) {
						vec2 np = vec2(float(ap.x) / 11.0, float(ap.y) / 7.0);
						vec2 slope;
						float n = noise_g(np, 1976, slope);
						float lit = -(slope.x * 0.16 + slope.y * 0.22);
						float heap = n + min(da, 9.0) * 0.03; // mais pó no miolo, ralo na beira
						vec3 under = (col * 0.55 + vec3(0.085, 0.082, 0.09));
						vec3 a = ASH2;
						if (heap > 0.42) {
							// montinho: a encosta de cima e da esquerda clara, a de baixo e da direita na sombra
							a = lit > 0.030 && heap > 0.6 ? ASH3 : (lit < -0.036 ? ASH1 : ASH2);
						} else {
							a = b < (heap - 0.10) * 3.2 ? ASH1 : under;
						}
						float fleck = sc_hash(ap, 1977);
						if (fleck < 0.012) a = ASH0;
						if (so.g < 0.96 && so.g > 0.8 && fleck > (so.g < 0.9 ? 0.88 : 0.95)) {
							a = fleck > 0.985 ? HOT2 : HOT1; // brasas morrendo
						}
						if (da < 1.2) a = ASH0;
						if (inferno > 0.0) {
							// salta aos olhos: quase branca, com a beira que pisca em passos
							a = da < 1.3 ? INK : (da < 3.8 ? ((beat & 2) == 0 ? WHITE : ASH3) : (a == ASH3 || heap > 0.5 ? WHITE : ASH3));
						}
						if (shade) a *= SHADE * 1.5;
						col = a;
					}
				} else if (da > -8.0) {
					// fora: sombra curta colada à beira e pó soprado, ralo, mais longe aqui e ali
					float reach = 3.0 + 5.0 * sc_hash(ivec2(ap.x / 9, ap.y / 3), 1978);
					if (da > -1.2) {
						col *= 0.62;
					} else if (da > -reach && sc_hash(ap, 1978) < 0.34 * (1.0 + da / reach)) {
						col = da > -3.0 ? ASH2 : ASH1;
					}
				}
				// Aviso: as juntas acendem e a beira da área marcha; o miolo das lajes fica escuro (quem está em cima aparece).
				for (int k = 0; k < 9; k++) on[k] = S[k].b > 0.0;
				float dw = any.b > 0.0 ? edge(on, q, RAD_HOT, CHAMFER) : -99.0;
				if (dw > 0.0) {
					float lv = max(max(so.b, sl.b), max(max(sr.b, su.b), sd.b));
					int stage = int(lv * 3.0 + 0.5);
					if (dw < 1.6) {
						bool on = stage >= 3 || ((ap.x + ap.y + beat) & 3) < 2;
						if (on) col = stage >= 3 ? HOT3 : (stage == 2 ? HOT2 : HOT1);
					} else if (so.b <= 0.0) {
						if (b < 0.3) col = mix(col, HOT1, 0.6); // o chanfro: só a trama
					} else if (seam > 0.0) {
						col = stage >= 3 ? HOT3 : (stage == 2 || seam < 0.5 ? HOT2 : HOT1);
					} else if (b < 0.12 * float(stage)) {
						col = mix(col, HOT1, 0.6);
					}
				}
				// Fogo: cama de brasa escura com a beira acesa; as chamas vêm por cima, em moitas.
				for (int k = 0; k < 9; k++) on[k] = S[k].r > 0.0;
				float df = any.r > 0.0 ? edge(on, q, RAD_HOT, CHAMFER) : -99.0;
				float fire_lv = max(max(so.r, sl.r), max(max(sr.r, su.r), sd.r));
				if (df > 0.0) {
					float f = sc_hash(ap / 2, 1979 + (beat / 2) % 3);
					float n = sc_hash(ivec2(ap.x / 3, ap.y / 2), 1980 + (beat / 4) % 2) * 0.6 + f * 0.4; // brasas em blocos de 3 x 2
					vec3 bed = n > 0.70 ? HOT1 : (n > 0.44 ? HOT0 : CHAR);
					if (seam > 0.0) bed = f < 0.5 ? HOT2 : HOT1;
					else if (f < 0.045) bed = f < 0.012 ? HOT3 : HOT2;
					if (so.r <= 0.0) {
						bed = b < 0.55 ? (n > 0.5 ? HOT0 : CHAR) : col * 0.6; // o chanfro: brasa baixa, sem chama
					}
					if (fire_lv < 0.45 && b > fire_lv * 2.0) bed = mix(col, HOT0, 0.6);
					if (df < 1.4 && fire_lv > 0.45) bed = HOT3;
					else if (df < 2.8 && fire_lv > 0.45) bed = HOT1;
					col = bed;
					// fagulhas que sobem, uma coluna de cada vez
					float hc = sc_hash(ivec2(ap.x / 2, 7), 1984);
					if (hc < 0.16 && so.r > 0.45 && ((fp.y / 2 + beat + int(hc * 997.0)) & 31) == 0) col = WHITE;
				} else if (df > -3.0) {
					col = sc_hash(ap, 1981 + beat % 4) < 0.3 * (1.0 + df / 3.0) ? HOT1 : col * 0.72;
				}
				// Chamas: um campo pintado que se repete (flames.png), já em moitas, com vazios, cada chama no seu quadro e
				// a de baixo na frente. Cada ponto traz onde fica o pé da chama dele: ela só aparece com o pé em célula
				// acesa, é cortada de lado na célula vizinha que não queima, e perto de qualquer beira só as baixas passam.
				if (any.r > 0.0 && (so.r > 0.0 || sd.r > 0.0)) {
					ivec2 tp = ivec2(fp.x % FIELD.x + (beat & 7) * FIELD.x, fp.y % FIELD.y);
					vec4 fl = texelFetch(flames, tp, 0);
					if (fl.a > 0.5) {
						vec4 dd = texelFetch(flames, tp + ivec2(0, FIELD.y), 0);
						int code = int(dd.r * 255.0 + 0.5);
						int variant = code >> 5;
						int ay = fp.y + (code & 31);
						int ax = fp.x + int(dd.g * 255.0 + 0.5) - 8;
						int dy = (ay >> 5) - cell.y;
						int dx = (ax >> 5) - cell.x;
						if (dy >= 0 && dy <= 1 && dx >= -1 && dx <= 1) {
							float st = S[(dy + 1) * 3 + 1].r;
							if (st > 0.0 && S[(dy + 1) * 3 + dx + 1].r > 0.0) {
								int lx = ax & 31;
								int ly = ay & 31;
								float near = 99.0;
								if (dx == 0) {
									if (S[(dy + 1) * 3].r <= 0.0) near = min(near, float(lx));
									if (S[(dy + 1) * 3 + 2].r <= 0.0) near = min(near, float(31 - lx));
								}
								if (dy == 0 && S[7 + dx].r <= 0.0) near = min(near, float(31 - ly));
								if (S[dy * 3 + dx + 1].r <= 0.0) near = min(near, float(ly));
								int most = near < 6.0 ? 0 : (near < 14.0 ? 1 : 2);
								if (st < 0.3) most = 0;
								else if (st < 0.6) most = min(most, 1);
								if (variant <= most) col = fl.rgb;
							}
						}
					}
				}
			}
		}
	}
	COLOR = vec4(col, 1.0);
}
