shader_type canvas_item;
render_mode unshaded, blend_mix;

// Golpes do kit de Lance na Liga (família ELITE_FAMILY do LegendHazardArt com este shader quando o integrante é Lance):
// peças comuns em elite_common.gdshaderinc, paleta e motivos em elite_lance.gdshaderinc.

#include "res://shaders/elite_common.gdshaderinc"
#include "res://shaders/elite_lance.gdshaderinc"

void fragment() {
	Hz h = hz_load(v_world, v_slot);
	if (h.rad < 0.0) {
		discard; // aquecimento do shader (LegendHazardArt._warm_up / prewarm)
	}
	vec4 col = e4_lance(h, h.skin - 3 * E4_PER_STAGE);
	if (col.a <= 0.001) {
		discard;
	}
	COLOR = col;
}
