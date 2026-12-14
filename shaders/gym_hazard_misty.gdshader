shader_type canvas_item;
render_mode unshaded, blend_mix;

// Golpes dos kits da Misty (família ELITE_FAMILY do LegendHazardArt com este shader quando o dono é um Pokémon dela;
// plano 2026-12-14-lideres-padrao-elite, fatia M1v): peças comuns em elite_common, as do Bruno (leitura do atlas, sombra,
// rastro, divisas) em elite_bruno, as da Lorelei (seta da varrida, rumo pontilhado) em elite_lorelei, as do Brock (grade,
// frente da pista, gota e respingo) em gym_brock e os desenhos próprios em gym_misty. O compilador só leva as funções
// usadas.

#include "res://shaders/elite_common.gdshaderinc"

#include "res://shaders/elite_bruno.gdshaderinc"

#include "res://shaders/elite_lorelei.gdshaderinc"

#include "res://shaders/gym_brock.gdshaderinc"

#include "res://shaders/gym_misty.gdshaderinc"

void fragment() {
	Hz h = hz_load(v_world, v_slot);
	if (h.rad < 0.0) {
		discard; // aquecimento do shader (LegendHazardArt._warm_up / prewarm)
	}
	vec4 col = gym_misty(h, h.skin - 5 * E4_PER_STAGE);
	if (col.a <= 0.001) {
		discard;
	}
	COLOR = col;
}
