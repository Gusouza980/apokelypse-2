shader_type canvas_item;
render_mode unshaded, blend_mix;

// Golpes dos kits do Lt. Surge (família ELITE_FAMILY do LegendHazardArt com este shader quando o dono é um Pokémon dele;
// plano 2026-12-14-lideres-padrao-elite, fatia S1v): peças comuns em elite_common, as do Bruno (leitura do atlas, estrela
// de impacto, nuvens, rastro, divisas) em elite_bruno, as do Brock (grade e frente da pista) em gym_brock e os desenhos
// próprios em gym_surge. O compilador só leva as funções usadas.

#include "res://shaders/elite_common.gdshaderinc"

#include "res://shaders/elite_bruno.gdshaderinc"

#include "res://shaders/gym_brock.gdshaderinc"

#include "res://shaders/gym_surge.gdshaderinc"

void fragment() {
	Hz h = hz_load(v_world, v_slot);
	if (h.rad < 0.0) {
		discard; // aquecimento do shader (LegendHazardArt._warm_up / prewarm)
	}
	vec4 col = gym_surge(h, h.skin - 6 * E4_PER_STAGE);
	if (col.a <= 0.001) {
		discard;
	}
	COLOR = col;
}
