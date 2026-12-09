shader_type canvas_item;

// O vale lá embaixo, visto da borda do platô do Estádio das Cinzas (plano
// 2026-12-04-moltres-ultima-volta-da-chama): mar de nuvens de fim de tarde, cristas de montanha ao
// longe. Paralaxe: o conteúdo anda a uma fração da câmera (fica "longe"). GL Compatibility.

#include "res://shaders/fire_common.gdshaderinc"

uniform vec2 cam = vec2(0.0);       // centro da câmera, local à arena
uniform float follow = 0.62;        // quanto o fundo acompanha a câmera (1 = parado na tela)
uniform vec2 sun = vec2(-0.82, -0.36);
uniform sampler2D mask : filter_nearest; // stadium.png: o vale só aparece onde ela é transparente
uniform float mask_half = 720.0;

varying vec2 world;

void vertex() {
	world = VERTEX;
}

float ridge(vec2 p) {
	float v = 0.0;
	float a = 0.55;
	for (int i = 0; i < 4; i++) {
		v += a * (1.0 - abs(fire_noise(p) * 2.0 - 1.0));
		p = p * 2.07 + vec2(3.1, 1.7);
		a *= 0.5;
	}
	return v;
}

void fragment() {
	// onde o estádio cobre, nada a calcular (o quad cobre a tela inteira)
	vec2 muv = world / (mask_half * 2.0) + 0.5;
	float inside = step(0.0, muv.x) * step(muv.x, 1.0) * step(0.0, muv.y) * step(muv.y, 1.0);
	float covered = inside * texture(mask, clamp(muv, 0.0, 1.0)).a;
	if (covered >= 0.999) {
		discard;
	}
	vec2 b = world - cam * follow;
	vec2 q = b * 0.0024;
	// fundo do vale: névoa arroxeada que esquenta para o lado do sol
	float west = clamp(0.5 - b.x * 0.0006, 0.0, 1.0);
	vec3 col = mix(vec3(0.16, 0.11, 0.24), vec3(0.42, 0.24, 0.32), west * 0.8);
	// cristas ao longe: rocha escura com a face do oeste acesa
	float r = ridge(q * 1.3 + vec2(7.0, 3.0));
	float rx = ridge(q * 1.3 + vec2(7.0, 3.0) + sun * 0.02);
	float peak = smoothstep(0.78, 0.92, r);
	float lit = clamp((r - rx) * 18.0, 0.0, 1.0);
	vec3 rock = mix(vec3(0.12, 0.08, 0.14), vec3(0.78, 0.42, 0.28), lit * 0.8);
	col = mix(col, rock, peak * 0.85);
	// mar de nuvens: topos rosados e dourados do lado do sol, sombra violeta
	vec2 drift = vec2(TIME * 3.0, TIME * 0.8);
	float c = fire_fbm(q * 1.6 + drift * 0.003);
	float cs = fire_fbm(q * 1.6 + drift * 0.003 + sun * 0.035);
	float cloud = smoothstep(0.46, 0.7, c);
	float glow = clamp((c - cs) * 6.0 + 0.4, 0.0, 1.0);
	vec3 top = mix(vec3(0.46, 0.3, 0.46), vec3(1.0, 0.68, 0.48), glow);
	col = mix(col, top, cloud * 0.9);
	col *= 0.86 + 0.14 * west;
	COLOR = vec4(col, 1.0 - covered);
}
