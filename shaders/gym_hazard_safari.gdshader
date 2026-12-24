shader_type canvas_item;
render_mode unshaded, blend_mix;

// Golpes dos cinco raros da Zona Safari (família ELITE_FAMILY do LegendHazardArt com este shader quando o dono é o chefe
// do recinto; plano 2026-12-22-kanto-mapas-secretos, S2v). Um shader por dono, como na Liga: ninguém mais o paga.

#include "res://shaders/elite_common.gdshaderinc"

#include "res://shaders/gym_safari.gdshaderinc"

void fragment() {
	Hz h = hz_load(v_world, v_slot);
	if (h.rad < 0.0) {
		discard; // aquecimento do shader (LegendHazardArt._warm_up / prewarm)
	}
	vec4 col = gym_safari(h, h.skin - 13 * E4_PER_STAGE);
	if (col.a <= 0.001) {
		discard;
	}
	COLOR = col;
}
