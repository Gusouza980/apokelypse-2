shader_type canvas_item;
render_mode unshaded, blend_mix;

// Golpes do kit de Agatha na Liga (família ELITE_FAMILY do LegendHazardArt com este shader quando o integrante é Agatha):
// peças comuns em elite_common.gdshaderinc, paleta e motivos em elite_agatha.gdshaderinc.

#include "res://shaders/elite_common.gdshaderinc"
#include "res://shaders/elite_agatha.gdshaderinc"

void fragment() {
	Hz h = hz_load(v_world, v_slot);
	if (h.rad < 0.0) {
		discard; // aquecimento do shader (LegendHazardArt._warm_up / prewarm)
	}
	// Engano (LegendHazardArt.draw): a skin vem com +256 na isca (F_FAKE) e +512 na verdadeira de um golpe com cópias.
	bool fake = (h.skin / 256) % 2 == 1;
	vec4 col = e4_agatha(h, h.skin % 256 - 2 * E4_PER_STAGE, fake);
	if (col.a <= 0.001) {
		discard;
	}
	// A isca é o mesmo desenho em pontilhado que tremula a 12 quadros por segundo: fica `extra` (Rule.fake_alpha) dos pixels.
	if (fake && bayer4(h.cell + vec2(mod(e4_frame(h.tm), 2.0) * 2.0, 0.0)) >= h.extra) {
		discard;
	}
	COLOR = col;
}
