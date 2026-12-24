shader_type canvas_item;
render_mode unshaded, blend_mix;

// Rajada Congelante do Articuno (S3g; scripts/frost_moves_art.gd). A faixa é o retângulo de arena_frost.in_gale: `len` já vem
// cortado na muralha. Aviso: cristas de vento em brasa saem do bico e correm a faixa; dentes de geada crescem nas duas
// beiras e o chão embranquece. Golpe: cristas de neve enchem a faixa de uma vez e correm até o fim. Na muralha elas se
// dobram para os lados, e atrás dela não há nada. Eco: lascas cravadas e neve que baixa.

#include "res://shaders/elite_common.gdshaderinc"

#include "res://shaders/frost_moves_common.gdshaderinc"

const float STEP = 92.0;

uniform vec3 hero = vec3(0.0); // janela em volta do jogador quando passa por cima dele (na nevasca): centro, raio
uniform vec4 lane = vec4(0.0); // origem (xy) e rumo (zw)
uniform vec4 shape = vec4(120.0, 900.0, 0.0, 0.0); // largura, comprimento, para numa muralha (1)
uniform vec4 beat = vec4(0.0); // 0 aviso, 1 golpe e eco; fração do aviso ou s; relógio

void fragment() {
	Hz h;
	h.cell = floor(v_world / PX);
	h.cw = (h.cell + 0.5) * PX;
	vec2 hd = h.cw - hero.xy;
	if (v_slot > 0.5 || dot(hd, hd) < hero.z * hero.z) {
		discard;
	}
	h.o = lane.xy;
	h.ax = lane.zw;
	h.ay = vec2(-h.ax.y, h.ax.x);
	h.rel = h.cw - h.o;
	h.lp = vec2(dot(h.rel, h.ax), dot(h.rel, h.ay));
	vec2 lp = h.lp;
	float len = shape.y;
	float hw = shape.x * 0.5;
	float sd = max(abs(lp.y) - hw, max(-lp.x, lp.x - len));
	float fr = floor(beat.z * E4_FPS);
	vec2 o = floor(lp / PX);
	bool cut = shape.z > 0.5;
	float side = lp.y > 0.0 ? 1.0 : -1.0;
	vec4 col = vec4(0.0);
	EPal P = fm_pal();
	if (beat.x < 0.5) {
		float u = beat.y;
		bool hot = u > 0.72 && mod(fr, 2.0) < 1.0;
		float front = len * min(1.0, floor(u * 1.35 * 10.0) / 10.0);
		// as cristas que vêm: contorno em brasa, uma a cada STEP, andando
		float adv = mod(fr * 10.0, STEP);
		float k = floor((lp.x - adv) / STEP);
		float cx = (k + 0.5) * STEP + adv;
		if (cx > 34.0 && cx < len - 24.0 && cx < front) {
			int ix = e4_spr_raw(h, fm_snap(fm_w(h, vec2(cx, 0.0))), h.ax, FM_CREST0 + int(mod(fr, 2.0)), false);
			if (ix == 1) {
				col = vec4(hot ? P.w : P.c, 1.0);
			} else if (ix >= 4 && bayer2(h.cell) < 0.5) {
				col = vec4(P.d, 1.0);
			}
		}
		if (col.a == 0.0 && cut && front >= len - 1.0) {
			// a muralha segura: a última crista se parte e dobra para os lados
			col = fm_put(h, fm_snap(fm_w(h, vec2(len - 16.0, side * (hw * 0.55 + mod(fr, 3.0) * 4.0)))), normalize(h.ay * side - h.ax * 0.35), FM_SPLINT, FR_SNOW, 0);
		}
		if (col.a == 0.0 && sd < 0.0) {
			// lascas levadas pelo vento
			float row = floor(o.y / 9.0);
			float rx = mod(lp.x - fr * 26.0 + h21(vec2(row, 4.0)) * 150.0, 150.0);
			if (lp.x < front) {
				vec2 c = fm_w(h, vec2(lp.x - rx + 75.0, (row + 0.5) * 9.0 * PX));
				col = fm_put(h, fm_snap(c), h.ax, FM_SPLINT_S, FR_ICE, 0);
			}
			// dentes de geada nas beiras, apontando no sentido do sopro
			float dent = mod(o.x - abs(o.y) * 0.0, 9.0);
			float tall = (2.0 + 6.0 * floor(u * 4.0) / 4.0) * (dent / 9.0);
			float from_rim = floor((hw - abs(lp.y)) / PX);
			if (col.a == 0.0 && lp.x < front && from_rim >= 2.0 && from_rim < 2.0 + tall) {
				col = vec4(from_rim > 1.0 + tall ? FM_INK : (dent > 6.0 ? FM_PALE : FM_RAMP[FR_ICE * 4 + 2]), 1.0);
			}
			// o gelo que nasce no chão
			if (col.a == 0.0 && lp.x < front && bayer4(h.cell) < 0.08 + 0.18 * floor(u * 3.0) / 3.0) {
				col = vec4(FM_RAMP[FR_ICE * 4 + 1], 0.9);
			}
		}
		if (col.a == 0.0 || sd >= -PX) {
			vec4 e = e4_edge(P, sd, abs(lp.y) > hw - PX * 2.0 ? lp.x : lp.y, floor(beat.z * E4_FPS) / E4_FPS, u, false, 0.0);
			col = e.a > 0.0 ? e : (sd < 0.0 ? col : (cut ? col : vec4(0.0)));
		}
	} else {
		float f = floor(beat.y * E4_FPS + 0.001);
		if (f < 5.0) {
			// golpe: a faixa inteira de uma vez; as cristas correm e a cauda limpa depois do 3º quadro
			float adv = f * 36.0;
			float tail = f < 2.0 ? -10.0 : (f - 1.0) / 4.0 * len;
			float k = floor((lp.x - mod(adv, STEP)) / STEP);
			float cx = (k + 0.5) * STEP + mod(adv, STEP);
			if (cx > 20.0 && cx < len - 14.0 && cx > tail) {
				col = fm_put(h, fm_snap(fm_w(h, vec2(cx, 0.0))), h.ax, FM_CREST0 + int(mod(k + f, 2.0)), FR_ICE, f < 1.0 ? 2 : 0);
			}
			if (cut && col.a == 0.0) {
				float sp = 16.0 + f * 16.0;
				col = fm_put(h, fm_snap(fm_w(h, vec2(len - 14.0 - f * 3.0, side * (hw * 0.4 + sp)))), normalize(h.ay * side - h.ax * 0.3), FM_SPLINT, FR_ICE, 0);
				if (col.a == 0.0) {
					col = fm_puff(h, fm_snap(fm_w(h, vec2(len - 26.0, side * (hw * 0.2 + sp * 0.8)))), min(2.0, floor(f * 0.7)));
				}
			}
			if (col.a == 0.0 && sd < 0.0 && lp.x > tail) {
				// neve que voa rente: riscos compridos de um px de arte
				float v = h21(vec2(o.y, 7.0));
				if (v < 0.6 && mod(o.x - f * 22.0 + v * 200.0, 50.0) < 26.0) {
					col = vec4(FM_RAMP[(v < 0.25 ? FR_SNOW * 4 + 3 : FR_ICE * 4 + 2)], 1.0);
				}
			}
			if (col.a == 0.0) {
				col = e4_rim(P, sd, h.cell, 1.0);
			}
		} else {
			float q = clamp((beat.y - 5.0 / E4_FPS) / 0.55, 0.0, 1.0);
			float kk = floor(lp.x / 58.0);
			float v = h21(vec2(kk, 2.0));
			vec2 c = fm_w(h, vec2((kk + 0.5) * 58.0, (v - 0.5) * (shape.x - 40.0)));
			if ((kk + 0.5) * 58.0 < len - 10.0 && lp.x > 0.0) {
				col = fm_put(h, fm_snap(c), normalize(h.ax + h.ay * (v - 0.5)), FM_SPLINT, FR_ICE, 0);
				if (col.a == 0.0) {
					col = fm_puff(h, fm_snap(c + vec2(18.0, 8.0 - q * 18.0)), min(2.0, floor(q * 3.0)));
				}
			}
			if (col.a > 0.0 && bayer4(h.cell) < q * 1.2 - 0.2) {
				col = vec4(0.0);
			}
		}
	}
	if (col.a <= 0.001) {
		discard;
	}
	COLOR = col;
}
