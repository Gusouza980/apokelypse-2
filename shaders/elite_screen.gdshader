shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

// Tela da chegada do elite (plano 2026-12-08-elites, E3): vinheta escura que pulsa nas bordas (presságio e grito) e um
// clarão suave na cor do afixo. UMA passada de tela cheia sem ler a tela (sem cópia). O meio da tela (o jogador) fica
// limpo; a borda escurece em faixas pontilhadas na grade de px de arte. O clarão só soma luz (fotossensibilidade: o pico
// e a frequência são limitados no script, elite_screen_fx.gd).

#include "res://shaders/mega_dither.gdshaderinc"

uniform vec2 view = vec2(1280.0, 720.0);
uniform float vig = 0.0;       // 0..1 força da vinheta
uniform vec3 tint = vec3(1.0, 0.3, 0.2);
uniform float flash = 0.0;     // 0..0,38
uniform float art = 2.0;       // px de tela por px de arte

void fragment() {
	vec2 sp = UV * view;
	vec2 g = floor(sp / art);
	vec2 c = (UV - 0.5) * vec2(view.x / view.y, 1.0);
	float r = length(c) / length(vec2(view.x / view.y, 1.0) * 0.5);
	float edge = smoothstep(0.3, 0.95, r);
	float a = clamp(floor(edge * edge * vig * 1.5 * 6.0 + mega_bayer4(g)) / 6.0, 0.0, 0.9);
	vec3 dark = mix(vec3(0.03, 0.0, 0.03), tint * 0.25, 0.45);
	vec4 acc = vec4(dark * a, a);
	// Brasa na cor do afixo onde a sombra começa: a borda "queima" em vez de só escurecer.
	float rim = smoothstep(0.32, 0.55, r) * (1.0 - smoothstep(0.55, 0.85, r));
	acc.rgb += tint * clamp(floor(rim * vig * 0.5 * 4.0 + mega_bayer4(g)) / 4.0, 0.0, 1.0) * 0.35;
	acc.rgb += mix(vec3(1.0, 0.97, 0.92), tint, 0.35) * flash;
	COLOR = acc;
}
