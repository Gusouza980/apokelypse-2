shader_type canvas_item;
render_mode unshaded, blend_mix;

// Golpes da equipe do Ancião Li, final da Torre Sprout (família ELITE_FAMILY do LegendHazardArt com este shader; plano
// 2026-12-24-johto, J1): os da Erika, com a vinha em verde, e os próprios em gym_sprout. O atlas repete as células dela.

#define SPROUT_VINES

#include "res://shaders/elite_common.gdshaderinc"

#include "res://shaders/elite_bruno.gdshaderinc"

#include "res://shaders/gym_brock.gdshaderinc"

#include "res://shaders/elite_agatha.gdshaderinc"

#include "res://shaders/gym_erika.gdshaderinc"

#include "res://shaders/gym_sprout.gdshaderinc"

void fragment() {
	Hz h = hz_load(v_world, v_slot);
	if (h.rad < 0.0) {
		discard; // aquecimento do shader (LegendHazardArt._warm_up / prewarm)
	}
	vec4 col = gym_sprout(h, h.skin - 16 * E4_PER_STAGE);
	if (col.a <= 0.001) {
		discard;
	}
	COLOR = col;
}
