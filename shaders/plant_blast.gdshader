shader_type canvas_item;
render_mode unshaded, blend_mix;

// Descarga Total e a queda da luz do Apagão, na luta final da Usina (S1g; scripts/plant_moves_art.gd).
// Descarga Total: o desenho é o NEGATIVO do abrigo. O piso inteiro carrega (riscos que correm para o chefe, faíscas e
// pontilhado âmbar que adensa) e atrás de cada pilar inteiro fica recortada a sombra segura, escura e com contorno
// verde-água, com divisas que entram nela. No golpe, os raios saem do chefe e enchem tudo menos as sombras. A forma é a
// de arena_plant.shelter_of, com a mesma conta. Apagão: o breu fecha em pontilhado, de fora para o jogador.

#include "res://shaders/elite_common.gdshaderinc"

#include "res://shaders/plant_volt_common.gdshaderinc"

const int LANES = 10;

uniform vec3 hero = vec3(0.0); // janela em volta do jogador quando o desenho passa por cima dele (no escuro): centro, raio
uniform vec4 lane[LANES]; // pilar (xy) e rumo da sombra (zw)
uniform int lanes = 0;
uniform int inside = -1; // sombra em que o jogador está
uniform vec4 shape = vec4(84.0, 222.0, 0.0, 0.0); // largura, comprimento a partir do centro do pilar
uniform vec4 src = vec4(0.0); // chefe (xy), raio aberto
uniform vec2 mid = vec2(0.0); // centro da arena
uniform vec4 beat = vec4(0.0); // 0 aviso, 1 golpe, 2 eco, 3 apagão; fração ou s; relógio; dentro do escuro (1)

vec4 blackout(Hz h, float u) {
	float r = length(h.cw - src.xy);
	float edge = mix(820.0, 90.0, floor(u * 10.0) / 10.0);
	if (r < edge) {
		return vec4(0.0);
	}
	float dens = 0.35 + 0.5 * clamp((r - edge) / 160.0, 0.0, 1.0);
	return bayer4(h.cell) < floor(dens * 6.0) / 6.0 ? vec4(0.012, 0.018, 0.03, 1.0) : vec4(0.0);
}

void fragment() {
	Hz h;
	h.cell = floor(v_world / PX);
	h.cw = (h.cell + 0.5) * PX;
	vec2 hd = h.cw - hero.xy;
	if (dot(hd, hd) < hero.z * hero.z) {
		discard;
	}
	float fr = floor(beat.z * E4_FPS);
	int mode = int(beat.x + 0.5);
	if (mode == 3) {
		COLOR = blackout(h, beat.y);
		if (COLOR.a <= 0.0) {
			discard;
		}
	} else {
		vec2 cr = h.cw - mid;
		if (dot(cr, cr) > src.z * src.z) {
			discard;
		}
		// a sombra mais perto: distância com sinal (negativa dentro) e a posição ao longo e de través
		float sd = 999.0;
		vec2 at = vec2(0.0);
		int who = -1;
		for (int i = 0; i < lanes; i++) {
			vec2 to = h.cw - lane[i].xy;
			vec2 p = vec2(dot(to, lane[i].zw), dot(to, vec2(-lane[i].w, lane[i].z)));
			float s = max(abs(p.y) - shape.x * 0.5, max(-p.x, p.x - shape.y));
			if (s < sd) {
				sd = s;
				at = p;
				who = i;
			}
		}
		vec2 rel = h.cw - src.xy;
		float r = length(rel);
		vec4 col = vec4(0.0);
		if (sd < 0.0) {
			if (mode == 2) {
				discard;
			}
			// abrigo
			bool mine = who == inside;
			float ay = abs(floor(at.y / PX + 0.5));
			float ax = floor(at.x / PX);
			if (sd >= -PX * 2.0) {
				bool gap = mode == 0 && !mine && mod(ax + ay - fr * 1.0, 10.0) < 2.0;
				col = vec4(gap ? PV_SAFE : (mine && mod(fr, 2.0) < 1.0 ? vec3(1.0) : PV_SAFE_L), 1.0);
			} else if (sd >= -PX * 3.0) {
				col = vec4(PV_RAMP[PR_SAFE * 4], 1.0);
			} else if (mode == 0 && ay < 13.0 && at.x > 40.0 && mod(ax - ay + fr * 1.5, 22.0) < 4.0) {
				col = vec4(mine ? PV_SAFE_L : PV_SAFE, 1.0); // divisas para o pé do pilar
			} else {
				col = bayer2(h.cell) < (mine ? 0.7 : 0.45) ? vec4(PV_RAMP[PR_SAFE * 4 + 1], 1.0) : vec4(0.01, 0.05, 0.06, beat.w > 0.5 ? 1.0 : 0.72);
			}
		} else if (sd < PX) {
			col = vec4(PV_RAMP[PR_SAFE * 4], 1.0);
			if (mode == 2) {
				discard;
			}
		} else if (mode == 0) {
			float u = beat.y;
			bool last = u > 0.84;
			// riscos que correm para o chefe, cada vez mais juntos
			float n = 72.0;
			float a = ang(rel) / TAU * n;
			float k = floor(a);
			float off = (a - k - 0.5) * TAU / n * r;
			float hv = h21(vec2(k, 4.0));
			float ph = mod(r / PX + fr * (4.0 + 5.0 * u) + hv * 60.0, 60.0);
			float dens = 0.3 + 0.7 * u;
			float ring = r - mix(420.0, 40.0, u);
			if (abs(ring) < 14.0) {
				// o anel de raio que fecha: chega no corpo no instante da descarga
				int lv = pv_bolt(vec2(ang(rel) * max(r, 40.0) / PX, floor(ring / PX + 0.5)), 8.0, 4.0, fr, 0.8);
				if (lv > 0) {
					col = pv_volt(lv, last);
				}
			}
			if (col.a <= 0.0 && r > 50.0 && hv < dens && ph < 13.0) {
				float w = ph < 4.0 ? 2.0 : 1.0;
				if (abs(off) < w) {
					col = vec4(ph < 4.0 ? PV_PALE : (ph < 8.0 ? PV_GOLD : PV_WARN), 1.0);
				} else if (abs(off) < w + PX) {
					col = vec4(PV_INK, 1.0);
				}
			}
			if (col.a <= 0.0) {
				// a carga corre em ondas para o chefe
				float wave = mod(r / PX + fr * 5.0, 48.0);
				float fill = (wave < 20.0 ? 0.13 : 0.0) + 0.3 * floor(u * 5.0) / 5.0 * (wave < 32.0 ? 1.0 : 0.3) + (last && mod(fr, 2.0) < 1.0 ? 0.13 : 0.0);
				if (bayer4(h.cell) < fill) {
					col = vec4(last ? PV_GOLD : PV_WARN, 1.0);
				}
			}
		} else if (mode == 1) {
			float f = floor(beat.y * E4_FPS + 0.001);
			// os raios do chefe: 22 troncos do corpo à borda da arena, com o clarão pontilhado por baixo
			float n = 22.0;
			float a = (ang(rel) + f * 0.09) / TAU * n;
			float k = floor(a);
			float off = (a - k - 0.5) * TAU / n * r / PX;
			int lv = pv_bolt(vec2(floor(r / PX), floor(off + 0.5)), 13.0, min(12.0, 2.0 + r * 0.02), k + f * 3.0, f < 2.0 ? 2.6 : 1.4);
			if (lv > 0) {
				col = pv_volt(lv, f < 1.0);
			} else {
				float fill = f < 1.0 ? 0.88 : (f < 2.0 ? 0.6 : 0.34);
				col = bayer4(h.cell) < fill ? vec4(f < 2.0 ? PV_PALE : PV_GOLD, 1.0) : vec4(PV_INK, f < 2.0 ? 0.0 : 0.35);
			}
		} else {
			// eco: a chapa queimada em raios que saem de onde ele estava, com brasas
			float q = beat.y;
			float n = 22.0;
			float a = ang(rel) / TAU * n;
			float k = floor(a);
			float seg = floor(r / 26.0);
			float bend = mix(h21(vec2(k, seg)), h21(vec2(k, seg + 1.0)), fract(r / 26.0)) * 14.0 - 7.0;
			float off = abs(floor((a - k - 0.5) * TAU / n * r / PX + bend));
			float w = 2.0 + 3.0 * h21(vec2(k, 2.0));
			float b4 = bayer4(h.cell);
			if (off < w && r > 40.0 && r < 240.0 + 420.0 * h21(vec2(k, 7.0)) && b4 > q) {
				col = off < 1.0 && b4 > q * 1.7 ? vec4(PV_RAMP[PR_EMBER * 4 + (q < 0.4 ? 3 : 2)], 1.0) : vec4(PV_RAMP[PR_SCORCH * 4 + 1], 0.9);
			} else if (h21(floor(h.cell / 13.0) + floor(fr / 2.0)) < 0.09 * (1.0 - q)) {
				vec2 g13 = floor(h.cell / 13.0);
				vec2 c9 = abs(mod(h.cell, 13.0) - 2.0 - floor(8.0 * vec2(h21(g13 + 3.0), h21(g13 + 8.0))));
				if (c9.x + c9.y < 2.0) {
					col = vec4(c9.x + c9.y < 1.0 ? vec3(1.0) : PV_GOLD, 1.0);
				}
			}
		}
		if (col.a <= 0.001) {
			discard;
		}
		COLOR = col;
	}
}
