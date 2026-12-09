shader_type canvas_item;

// Chão da arena Psíquica (Ginásio de Saffron, plano docs/plans/2026-12-09-kanto.md, fatia K5e; scripts/gym_arena.gd e
// scripts/arena_psychic.gd). Um quad no mundo, por cima do terreno e do mato e por baixo de tudo que anda. Pixel art na
// grade de arte (SC_PX = 2), paletas dos dados (data/gyms.json, `floor` da arena Psíquica). O salão de meditação da Sabrina:
// - dentro do disco: lajes polidas de pedra índigo (2 × 2 tiles) com o brilho do polimento que corre na diagonal e
//   inclusões de cristal que cintilam; as juntas acendem em rosa quando passa a onda que sai do meio (a sala "respira");
//   um filete dourado em volta e, no meio, a mandala de lótus (anéis, 8 pétalas, o olho e o anel de runas que gira);
// - as marcas dos objetos que levitam (rests: um círculo de runas sob cada um; acende quando ele levanta e fica rachado
//   enquanto ele não volta);
// - os portais (portals: centro, cor do par, cor que vem; popen: abertura): anel de runas dourado com as marcas da cor do
//   par que giram e o redemoinho da cor por dentro; na troca de pares o redemoinho fecha e as marcas piscam a cor nova;
//   o portal do salto do Pokémon (mark) ganha um anel que se fecha;
// - o anel: cortinas de veludo com dobras, cordões dourados e nichos com cristais acesos; na fúria as cortinas ondulam e
//   os cristais ficam vermelhos;
// - fora: o escuro com névoa rosada.
// GL Compatibility: só aritmética e hash, sem textura e sem leitura da tela (nada de BackBufferCopy).

#include "res://shaders/scenery_common.gdshaderinc"

uniform vec2 center = vec2(0.0);
uniform float radius = 416.0;
uniform vec3 stone[5];
uniform vec3 joint = vec3(0.07, 0.05, 0.12);
uniform vec3 line_col = vec3(0.91, 0.78, 0.48);
uniform vec3 seam = vec3(1.0, 0.48, 0.82);
uniform vec3 rim[4];
uniform vec3 hall = vec3(0.04, 0.02, 0.07);
uniform vec3 portal[3];
uniform vec3 mist = vec3(0.95, 0.65, 0.85);
uniform float rage = 0.0;
// Portais: (x, y, cor do par, cor que vem), abertura 0..1, quantos, raio; aviso da troca 0..1; salto (x, y, 0..1; z < 0 = nenhum).
uniform vec4 portals[6];
uniform float popen[6];
uniform int portal_n = 0;
uniform float portal_r = 30.0;
uniform float shift_warn = 0.0;
uniform vec3 mark = vec3(0.0, 0.0, -1.0);
// Objetos: lugar de repouso (x, y), estado (0 parado, 0..1 levantando, -1 fora), ligado.
uniform vec4 rests[12];
uniform int rest_n = 0;

const float RING = 28.0;

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

int fdiv(int a, int b) {
	return int(floor(float(a) / float(b)));
}

vec3 pcol(float i) {
	int k = clamp(int(i + 0.5), 0, 2);
	return portal[k];
}

// Laje polida: tom por laje, brilho do polimento na diagonal, inclusões que cintilam; a junta acende com a onda.
vec3 slab(ivec2 q, vec2 rel, float d, float b, float t) {
	ivec2 cell = ivec2(fdiv(q.x, 32), fdiv(q.y, 32));
	ivec2 l = q - cell * 32;
	float base = 1.4 + sc_hash(cell, 1501) * 1.2 + (sc_fbm(vec2(q) / 70.0, 1502) - 0.5) * 1.1;
	// Veios suaves do mármore escuro.
	float vein = sc_fbm(vec2(q) / 16.0 + vec2(sc_hash(cell, 1503) * 9.0), 1504);
	if (abs(vein - 0.5) < 0.025) {
		base += 0.8;
	}
	// Polimento: faixa clara que atravessa na diagonal, devagar.
	float diag = (float(q.x) + float(q.y)) * 0.5;
	float sheen = sin(diag * 0.045 - t * 0.35);
	base += smoothstep(0.82, 1.0, sheen) * 1.3 + (b - 0.5) * 0.35;
	vec3 col = stone[clamp(int(floor(base)), 0, 4)];
	// Inclusões de cristal que cintilam.
	float fl = sc_hash(q, 1505);
	if (fl < 0.012) {
		float tw = 0.5 + 0.5 * sin(t * 2.4 + fl * 900.0);
		col = mix(col, seam, 0.25 + 0.55 * tw);
	}
	// Junta: 1 px de arte, com a luz de cima no lado de baixo (bisel).
	if (l.x == 0 || l.y == 0) {
		float wave = fract(d / 260.0 - t * (0.22 + rage * 0.25));
		float k = smoothstep(0.84, 1.0, wave) * (0.7 + rage * 0.3);
		return mix(joint, seam, k);
	}
	if (l.y == 1 || l.x == 1) {
		col = mix(col, stone[4], 0.35);
	}
	return col;
}

// Mandala do meio (px de mundo relativos ao centro): devolve 1 onde há filete dourado e 2 onde há rosa.
float mandala(vec2 rel, float t) {
	float d = length(rel);
	float ang = atan(rel.y, rel.x);
	if (abs(d - 118.0) < 1.6 || abs(d - 100.0) < 1.6 || abs(d - 34.0) < 1.6) {
		return 1.0;
	}
	// Anel de runas que gira entre os dois anéis de fora.
	if (d > 104.0 && d < 114.0) {
		float u = fract((ang + t * 0.12) * 24.0 / 6.28318);
		float v = (d - 104.0) / 10.0;
		if ((u < 0.12 && v > 0.2 && v < 0.8) || (u > 0.4 && u < 0.6 && abs(v - 0.5) < 0.12)) {
			return 2.0;
		}
	}
	// Oito pétalas de lótus entre 36 e 96.
	float pa = mod(ang + 3.14159 / 8.0, 3.14159 / 4.0) - 3.14159 / 8.0;
	float pr = (d - 36.0) / 60.0;
	if (pr > 0.0 && pr < 1.0) {
		float w = sin(pr * 3.14159) * 0.36;
		if (abs(abs(pa) - w) < 0.018 * (1.0 + pr)) {
			return 1.0;
		}
		if (abs(pa) < 0.012 && pr > 0.15 && pr < 0.7) {
			return 2.0;
		}
	}
	// O olho no meio: amêndoa, íris e pupila.
	vec2 e = rel / vec2(28.0, 15.0);
	float al = abs(e.y) - (1.0 - e.x * e.x) * 0.95;
	if (abs(e.x) < 1.0 && abs(al) < 0.11) {
		return 1.0;
	}
	if (length(rel) < 9.0 && length(rel) > 6.5) {
		return 2.0;
	}
	if (length(rel) < 3.5) {
		return 1.0;
	}
	return 0.0;
}

// Cortinas do anel: dobras de veludo, cordões dourados e nichos com cristais acesos.
vec3 curtain(ivec2 ap, vec2 rel, float u, float t) {
	float ang = atan(rel.y, rel.x);
	float circ = (ang + 3.14159) * radius / SC_PX; // px de arte ao longo do anel
	float rr = (length(rel) - (radius - RING)) / SC_PX; // px de arte para fora
	// Rodapé de mármore com o filete dourado por dentro.
	if (rr < 3.0) {
		return rr < 1.0 ? rim[3] : stone[3];
	}
	float slot = circ / 44.0;
	float si = floor(slot);
	float fs = (slot - si) * 44.0;
	// Nicho entre os panos: moldura dourada e o cristal aceso.
	if (fs < 8.0) {
		if (rr > 18.0) {
			return hall * 1.4;
		}
		if (fs < 1.0 || fs > 7.0 || rr > 17.0) {
			return rim[3] * 0.8;
		}
		vec3 c = hall * 1.6;
		vec2 cq = vec2(fs - 4.0, rr - 10.0);
		float glowc = 0.6 + 0.4 * sin(t * 2.0 + si * 1.7);
		vec3 cc = mix(portal[int(mod(si, 3.0))], vec3(1.0, 0.25, 0.35), rage);
		if (abs(cq.x) < 2.2 - abs(cq.y) * 0.45 && abs(cq.y) < 4.5) {
			c = mix(cc, vec3(1.0), cq.x < 0.0 ? 0.45 : 0.1);
		} else {
			c = mix(c, cc, 0.35 * glowc * (1.0 - length(cq) / 8.0));
		}
		return c;
	}
	// Pano: dobras que ondulam (mais na fúria), luz de cima, sombra embaixo do pano.
	float sway = sin(t * (0.6 + rage * 2.6) + rr * 0.25 + si) * (0.6 + rage * 1.6);
	float fold = sin((fs - 8.0) * 0.55 + sway);
	float tone = 1.1 + fold * 1.0 + (sc_bayer(ap) - 0.5) * 0.4 - rr * 0.03;
	vec3 c = rim[clamp(int(floor(tone)), 0, 2)];
	// Cordão dourado com a borla, preso no meio do pano.
	float tie = abs(rr - 9.0 - 1.5 * sin((fs - 8.0) * 0.17));
	if (tie < 0.8 && fs > 12.0 && fs < 40.0) {
		c = rim[3];
	}
	if (abs(fs - 26.0) < 1.5 && rr > 9.0 && rr < 14.0) {
		c = rim[3] * (rr > 12.5 ? 0.7 : 1.0);
	}
	// Barra dourada no pé do pano e o alto que some no escuro.
	if (rr < 4.5) {
		c = mix(c, rim[3], 0.55);
	}
	if (rr > 19.0) {
		c *= 0.6;
	}
	return c * mix(0.95, 1.08, smoothstep(0.0, 0.5, u));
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
		col = slab(q, rel, d, b, t);
		// Filete dourado em volta do salão.
		if (abs(d - (open - 26.0)) < 1.6) {
			col = line_col;
		}
		// Mandala.
		if (d < 122.0) {
			float m = mandala(rel, t);
			if (m > 1.5) {
				col = mix(seam, vec3(1.0), 0.15 + 0.15 * sin(t * 2.0));
			} else if (m > 0.5) {
				col = line_col * (0.85 + 0.25 * step(0.5, b));
			}
		}
		// Marcas dos objetos que levitam: o círculo de runas sob cada um.
		for (int i = 0; i < 12; i++) {
			if (i >= rest_n) {
				break;
			}
			vec4 r = rests[i];
			vec2 rq = snapped - r.xy;
			rq.y /= 0.6;
			float rd = length(rq);
			if (rd > 22.0) {
				continue;
			}
			float ra = atan(rq.y, rq.x);
			bool ring = abs(rd - 18.0) < 1.3;
			bool tick = rd > 11.0 && rd < 15.0 && fract(ra * 8.0 / 6.28318 + t * 0.05) < 0.18;
			if (ring || tick) {
				vec3 mc = mix(line_col * 0.6, seam, 0.3);
				if (r.z > 0.0) {
					mc = mix(seam, vec3(1.0), r.z * (0.5 + 0.5 * sin(t * 18.0)));
				} else if (r.z < 0.0) {
					mc = joint * 1.6; // o objeto saiu: a marca apaga
				}
				col = mc;
			} else if (r.z > 0.0 && rd < 18.0) {
				col = mix(col, seam, 0.25 * r.z);
			}
		}
		// Portais.
		for (int i = 0; i < 6; i++) {
			if (i >= portal_n) {
				break;
			}
			vec4 p = portals[i];
			vec2 pq = snapped - p.xy;
			pq.y /= 0.62; // em perspectiva: elipse achatada
			float pd = length(pq);
			float pr = portal_r;
			if (pd > pr * 2.3) {
				continue;
			}
			float pa = atan(pq.y, pq.x);
			float op = popen[i];
			vec3 c0 = pcol(p.z);
			vec3 c1 = pcol(p.w);
			// Luz da cor no chão em volta.
			col = mix(col, col + c0 * 0.35, clamp(1.0 - pd / (pr * 2.3), 0.0, 1.0) * (0.35 + 0.65 * op) * (b < 0.85 ? 1.0 : 0.6));
			// Anel de runas dourado com as marcas da cor (piscam a cor nova na troca).
			if (abs(pd - (pr + 5.0)) < 1.3) {
				col = line_col;
			} else if (pd > pr + 0.5 && pd < pr + 4.0) {
				float u = fract((pa - t * 0.6) * 12.0 / 6.28318);
				vec3 tc = shift_warn > 0.0 && fract(t * 6.0) < 0.5 ? c1 : c0;
				if (u < 0.3) {
					col = tc;
				}
			} else if (pd < pr) {
				// Redemoinho: braços em espiral da cor, miolo claro; fecha com a abertura.
				float inner = pr * (0.25 + 0.75 * op);
				if (pd < inner) {
					float sw = fract((pa * 3.0 / 6.28318) + log(max(pd, 1.0)) * 0.9 - t * 1.4);
					float k = 1.0 - pd / inner;
					vec3 vc = mix(c0 * 0.35, c0, step(0.45, sw));
					vc = mix(vc, vec3(1.0), smoothstep(0.55, 1.0, k));
					col = mix(col * 0.4, vc, 0.55 + 0.45 * op);
				} else {
					col = mix(col, joint, 0.6);
				}
			}
			// O salto do Pokémon: anel vermelho-rosa que se fecha sobre o portal.
			if (mark.z >= 0.0 && length(p.xy - mark.xy) < 1.0) {
				float mr = mix(pr * 2.2, pr * 0.9, mark.z);
				if (abs(pd - mr) < 3.0 && fract(pa * 8.0 / 6.28318 + t) < 0.65) {
					col = mix(vec3(1.0, 0.25, 0.4), vec3(1.0), 0.35 * step(0.5, fract(t * 10.0)));
				} else if (abs(pd - mr * 0.78) < 1.5) {
					col = vec3(1.0, 0.45, 0.6);
				} else if (pd < mr) {
					col = mix(col, vec3(1.0, 0.3, 0.45), 0.25 * mark.z);
				}
			}
		}
		// Luz: a borda mais escura (as cortinas abafam), o meio aceso pela mandala; fúria tinge de vermelho.
		float near = open - d;
		float kk = rel.y < 0.0 ? 22.0 : 10.0;
		if (near < kk * (0.6 + b * 0.4)) {
			col *= 0.7;
		} else if (near < kk * 1.6 * (0.6 + b * 0.4)) {
			col *= 0.85;
		}
		col *= mix(1.08, 0.9, smoothstep(60.0, open, d));
		col = mix(col, col * vec3(1.25, 0.75, 0.8), rage * 0.35);
	} else if (d < radius + 40.0) {
		float u = (d - open) / (radius + 40.0 - open);
		col = curtain(ap, rel, u, t);
	} else {
		float f = sc_fbm(vec2(ap) / 11.0 + vec2(t * 0.02, -t * 0.01), 1551) + (b - 0.5) * 0.3;
		col = hall * (0.85 + 0.5 * step(0.55, f));
		if (f > 0.64) {
			col = mix(col, mist * 0.35, 0.3);
		}
		float fade = smoothstep(radius + 40.0, radius + 520.0, d + (b - 0.5) * 40.0);
		col *= mix(1.0, 0.35, fade);
	}
	COLOR = vec4(col, 1.0);
}
