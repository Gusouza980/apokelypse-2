shader_type canvas_item;

// Piso da arena do Zapdos, final da Usina (plano docs/plans/2026-12-23-zapdos-usina-entrada.md, S1f; scripts/gym_arena.gd
// monta o quad e scripts/plant_arena_art.gd entrega a textura). A arte é pintada fora do jogo por
// tools/paint_plant_arena.gd: `art` tem o piso apagado à esquerda e, à direita, os mesmos pixels acesos com a classe no
// alfa (classe × 32 + fase). Aqui só se escolhe entre os dois, em passos:
// - classes 1 a 4: gerador 0 a 3 (`gen_on`): feixe, fio solto, terminal e quarto do coletor; a fase 31 é luz fixa, as
//   outras são o pulso que corre para o ninho;
// - classe 5: cobre do estator, que pulsa com `rage`;
// - classe 6: brasa do ninho (`nest`).
// Fora da textura, o breu do salão. Sem leitura de tela; GL Compatibility.

#include "res://shaders/scenery_common.gdshaderinc"

const int SIZE = 1088;

uniform vec2 center = vec2(0.0);
uniform float radius = 832.0;
uniform sampler2D art : filter_nearest, repeat_disable;
uniform vec4 gen_on = vec4(0.0);
uniform float nest = 0.0;
uniform float rage = 0.0;
uniform vec3 hall = vec3(0.016, 0.024, 0.05);

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	ivec2 ap = ivec2(floor((wpos - center) / SC_PX)) + ivec2(SIZE / 2);
	vec3 col = hall;
	if (ap.x >= 0 && ap.y >= 0 && ap.x < SIZE && ap.y < SIZE) {
		col = texelFetch(art, ap, 0).rgb;
		vec4 l = texelFetch(art, ap + ivec2(SIZE, 0), 0);
		int code = int(l.a * 255.0 + 0.5);
		int cls = code >> 5;
		int ph = code & 31;
		int beat = int(floor(TIME * 12.0));
		if (cls >= 1 && cls <= 4) {
			if (gen_on[cls - 1] > 0.5) {
				int m = (ph + beat) & 31;
				if (ph == 31 || m < 3) {
					col = l.rgb;
				} else if (m < 9) {
					col = mix(col, l.rgb, 0.45);
				} else {
					col += l.rgb * 0.08;
				}
			}
		} else if (cls == 5) {
			if (rage > 0.0 && ((ph + beat / 2) & 3) < 2) {
				col = mix(col, l.rgb, rage * 0.8);
			}
		} else if (cls == 6) {
			if (nest > 0.0 && (nest > 0.99 || sc_bayer(ap) < nest)) {
				col = l.rgb;
			}
		}
	}
	COLOR = vec4(col, 1.0);
}
