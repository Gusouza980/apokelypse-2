shader_type canvas_item;
render_mode unshaded, blend_mix;

// Golpes dos kits da Sabrina (família ELITE_FAMILY do LegendHazardArt com este shader quando o dono é um Pokémon dela;
// plano 2026-12-14-lideres-padrao-elite, fatia Sa1v): peças comuns em elite_common, as sem atlas do Bruno (divisas, saída
// do anel, referencial) em elite_bruno, o gb_snap em gym_brock, a sombra da Agatha em elite_agatha, o Raio Psíquico, o
// aviso e a borda em gomos do Koga em gym_koga e os próprios em gym_sabrina. O atlas dela repete as células do Koga (que
// repete as da Agatha). O compilador só leva as funções usadas.

#include "res://shaders/elite_common.gdshaderinc"

#include "res://shaders/elite_bruno.gdshaderinc"

#include "res://shaders/gym_brock.gdshaderinc"

#include "res://shaders/elite_agatha.gdshaderinc"

#include "res://shaders/gym_koga.gdshaderinc"

#include "res://shaders/gym_sabrina.gdshaderinc"

void fragment() {
	Hz h = hz_load(v_world, v_slot);
	if (h.rad < 0.0) {
		discard; // aquecimento do shader (LegendHazardArt._warm_up / prewarm)
	}
	vec4 col = gym_sabrina(h, h.skin - 9 * E4_PER_STAGE);
	if (col.a <= 0.001) {
		discard;
	}
	COLOR = col;
}
