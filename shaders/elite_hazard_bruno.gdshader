shader_type canvas_item;
render_mode unshaded, blend_mix;

// Golpes do kit de Bruno na Liga (família ELITE_FAMILY do LegendHazardArt com este shader quando o integrante é Bruno):
// peças comuns em elite_common.gdshaderinc, paleta e motivos em elite_bruno.gdshaderinc.

#include "res://shaders/elite_common.gdshaderinc"

// Atlas dos motivos (assets/vfx/elite_bruno_motifs.png): índice de cor × 16 no vermelho; LegendHazardArt.set_elite_stage.
uniform sampler2D motifs : filter_nearest;

#include "res://shaders/elite_bruno.gdshaderinc"

void fragment() {
	Hz h = hz_load(v_world, v_slot);
	if (h.rad < 0.0) {
		discard; // aquecimento do shader (LegendHazardArt._warm_up / prewarm)
	}
	vec4 col = e4_bruno(h, h.skin - 1 * E4_PER_STAGE);
	if (col.a <= 0.001) {
		discard;
	}
	COLOR = col;
}
