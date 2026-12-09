shader_type canvas_item;
render_mode unshaded, blend_add;

// Partículas de golpe somadas à cena (faísca, brasa): brilham sobre o que está atrás.
// Ver fx_particle_common.gdshaderinc.
#include "res://shaders/fx_particle_common.gdshaderinc"
