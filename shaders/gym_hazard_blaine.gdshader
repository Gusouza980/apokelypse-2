shader_type canvas_item;
render_mode unshaded, blend_mix;

// Golpes dos kits do Blaine (família ELITE_FAMILY do LegendHazardArt com este shader quando o dono é um Pokémon dele;
// plano 2026-12-14-lideres-padrao-elite, fatia Bl1v): peças comuns em elite_common, a poça de fogo e as peças do Bruno
// (estrela, poeira, pedras, rachaduras, divisas) em elite_bruno, o gb_snap e o gb_front em gym_brock e os próprios em
// gym_blaine. O atlas dele repete as células do Bruno. O compilador só leva as funções usadas.

#include "res://shaders/elite_common.gdshaderinc"

#include "res://shaders/elite_bruno.gdshaderinc"

#include "res://shaders/gym_brock.gdshaderinc"

#include "res://shaders/gym_blaine.gdshaderinc"

void fragment() {
	Hz h = hz_load(v_world, v_slot);
	if (h.rad < 0.0) {
		discard; // aquecimento do shader (LegendHazardArt._warm_up / prewarm)
	}
	vec4 col = gym_blaine(h, h.skin - 10 * E4_PER_STAGE);
	if (col.a <= 0.001) {
		discard;
	}
	COLOR = col;
}
