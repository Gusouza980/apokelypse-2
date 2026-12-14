shader_type canvas_item;
render_mode unshaded, blend_mix;

// Golpes dos kits do Brock (família ELITE_FAMILY do LegendHazardArt com este shader quando o dono é um Pokémon dele;
// plano 2026-12-14-lideres-padrao-elite, fatia B1v): peças comuns em elite_common, as do Bruno (pedras, poeira, cratera,
// estrela de impacto) em elite_bruno e os desenhos próprios em gym_brock.

#include "res://shaders/elite_common.gdshaderinc"

#include "res://shaders/elite_bruno.gdshaderinc"

#include "res://shaders/gym_brock.gdshaderinc"

void fragment() {
	Hz h = hz_load(v_world, v_slot);
	if (h.rad < 0.0) {
		discard; // aquecimento do shader (LegendHazardArt._warm_up / prewarm)
	}
	vec4 col = gym_brock(h, h.skin - 4 * E4_PER_STAGE);
	if (col.a <= 0.001) {
		discard;
	}
	COLOR = col;
}
