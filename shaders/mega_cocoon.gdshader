// Casulo de energia da mega: esfera com faixas de arco-íris (7 cores fixas) que giram em espiral, núcleo
// claro, borda de luz e pulso. Faixas e luz em degraus pontilhados (Bayer 4x4) por pixel da SubViewport.
shader_type canvas_item;
render_mode blend_mix;
#include "res://shaders/mega_dither.gdshaderinc"

uniform float radius = 30.0;  // raio atual em pixels da SubViewport (0 = fechado)
uniform float time = 0.0;
uniform float glow = 0.0;     // 0 a 1: clareia o casulo (pulso da tensão)
uniform float opacity = 0.85;
uniform vec2 box = vec2(96.0, 96.0); // tamanho do retângulo em pixels da SubViewport

vec3 rainbow(int i) {
	if (i == 0) return vec3(1.0, 0.27, 0.42);
	if (i == 1) return vec3(1.0, 0.58, 0.22);
	if (i == 2) return vec3(1.0, 0.89, 0.30);
	if (i == 3) return vec3(0.42, 0.92, 0.45);
	if (i == 4) return vec3(0.30, 0.84, 1.0);
	if (i == 5) return vec3(0.45, 0.48, 1.0);
	return vec3(0.86, 0.42, 1.0);
}

void fragment() {
	vec2 px = floor(UV * box) + 0.5 - box * 0.5;
	float r = length(px);
	if (r > radius || radius < 1.0) {
		discard;
	}
	float b = mega_bayer4(FRAGCOORD.xy);
	float u = r / radius;
	float z = sqrt(max(0.0, 1.0 - u * u));
	float ang = atan(px.y, px.x);
	// faixas em espiral: o ângulo, a altura e a profundidade da esfera deslocam a fase
	float band = ang / 6.2831853 * 2.0 + px.y / radius * 1.1 + (1.0 - z) * 0.9 - time * 0.55;
	float idx = floor(fract(band) * 7.0 + b - 0.5);
	int i = int(mod(idx + 7.0, 7.0));
	vec3 col = rainbow(i);
	// núcleo claro (o Pokémon de luz lá dentro), borda acesa e pulso
	float core = (1.0 - smoothstep(0.0, 0.7, u)) * 0.75 + glow * 0.55;
	float rim = smoothstep(0.82, 0.98, u);
	float light = clamp(core + rim * 0.9, 0.0, 1.0);
	float step_light = floor(light * 4.0 + b) / 4.0;
	col = mix(col, vec3(1.0, 0.97, 1.0), step_light);
	float a = opacity * mix(0.62, 1.0, rim) + glow * 0.2;
	if (r > radius - 1.0) {
		col = vec3(1.0);
		a = 1.0;
	}
	COLOR = mega_dither(vec4(col, clamp(a, 0.0, 1.0)), FRAGCOORD.xy, 7.0, 4.0);
}
