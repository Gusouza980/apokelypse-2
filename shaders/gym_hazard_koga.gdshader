shader_type canvas_item;
render_mode unshaded, blend_mix;

// Golpes dos kits do Koga (família ELITE_FAMILY do LegendHazardArt com este shader quando o dono é um Pokémon dele;
// plano 2026-12-14-lideres-padrao-elite, fatia K1v): peças comuns em elite_common, as sem atlas do Bruno (divisas, saída
// do anel, referencial) em elite_bruno, o gb_snap em gym_brock, os desenhos de veneno da Agatha (poça, sombra, riscos) em
// elite_agatha e os próprios em gym_koga. O atlas dele repete as células da Agatha: as peças do Bruno que leem o atlas
// dele não são chamadas aqui. O compilador só leva as funções usadas.

#include "res://shaders/elite_common.gdshaderinc"

#include "res://shaders/elite_bruno.gdshaderinc"

#include "res://shaders/gym_brock.gdshaderinc"

#include "res://shaders/elite_agatha.gdshaderinc"

#include "res://shaders/gym_koga.gdshaderinc"

void fragment() {
	Hz h = hz_load(v_world, v_slot);
	if (h.rad < 0.0) {
		discard; // aquecimento do shader (LegendHazardArt._warm_up / prewarm)
	}
	vec4 col = gym_koga(h, h.skin - 8 * E4_PER_STAGE);
	if (col.a <= 0.001) {
		discard;
	}
	COLOR = col;
}
