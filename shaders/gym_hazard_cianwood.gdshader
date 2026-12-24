shader_type canvas_item;
render_mode unshaded, blend_mix;

// Golpes da equipe do Chuck, final do Ginásio de Cianwood (família ELITE_FAMILY do LegendHazardArt com este shader; plano
// 2026-12-24-johto, J8): os desenhos em gym_cianwood, com as peças comuns de gym_sprout (rachadura, aviso).

#define SPROUT_VINES

#include "res://shaders/elite_common.gdshaderinc"

#include "res://shaders/elite_bruno.gdshaderinc"

#include "res://shaders/gym_brock.gdshaderinc"

#include "res://shaders/elite_agatha.gdshaderinc"

#include "res://shaders/gym_erika.gdshaderinc"

#include "res://shaders/gym_sprout.gdshaderinc"

#include "res://shaders/gym_cianwood.gdshaderinc"

void fragment() {
	Hz h = hz_load(v_world, v_slot);
	if (h.rad < 0.0) {
		discard; // aquecimento do shader (LegendHazardArt._warm_up / prewarm)
	}
	vec4 col = gym_cianwood(h, h.skin - 22 * E4_PER_STAGE);
	if (col.a <= 0.001) {
		discard;
	}
	COLOR = col;
}
