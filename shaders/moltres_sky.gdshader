shader_type canvas_item;

// O vale lá embaixo, visto da borda do platô do Estádio das Cinzas (plano
// 2026-12-04-moltres-ultima-volta-da-chama, revisão pixel art): mar de nuvens de fim de tarde e cristas de
// montanha ao longe. Pixel art: calculado por texel de arte (2 px de mundo), em faixas chapadas de uma
// paleta curta (3 tons de névoa, 2 de rocha, 5 de nuvem) com pontilhado 2 × 2 só na beirada entre duas
// faixas. Paralaxe e deriva das nuvens em passos de 1 px de arte. Só aparece onde stadium.png é
// transparente (o estádio cobre o resto). GL Compatibility.

#include "res://shaders/fire_common.gdshaderinc"

uniform vec2 cam = vec2(0.0);       // centro da câmera, local à arena
uniform float follow = 0.62;        // quanto o fundo acompanha a câmera (1 = parado na tela)
uniform vec2 sun = vec2(-0.82, -0.36);
uniform sampler2D mask : filter_nearest; // stadium.png: o vale só aparece onde ela é transparente
uniform float mask_half = 720.0;

const vec3 HAZE0 = vec3(0.141, 0.094, 0.212); // #241836
const vec3 HAZE1 = vec3(0.220, 0.137, 0.275); // #382346
const vec3 HAZE2 = vec3(0.329, 0.184, 0.310); // #542f4f
const vec3 ROCK0 = vec3(0.110, 0.071, 0.133); // #1c1222
const vec3 ROCK1 = vec3(0.698, 0.369, 0.251); // #b25e40
const vec3 CLOUD0 = vec3(0.376, 0.243, 0.400); // #603e66
const vec3 CLOUD1 = vec3(0.549, 0.329, 0.471); // #8c5478
const vec3 CLOUD2 = vec3(0.780, 0.459, 0.490); // #c7757d
const vec3 CLOUD3 = vec3(0.957, 0.659, 0.471); // #f4a878
const vec3 CLOUD4 = vec3(1.000, 0.835, 0.631); // #ffd5a1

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

// Índice da faixa: sobe para a próxima só perto da divisa, em pontilhado 2 × 2.
float band(float f, vec2 a) {
	float i = floor(f);
	float fr = f - i;
	vec2 q = mod(a, 2.0);
	float bay = q.x < 0.5 ? (q.y < 0.5 ? 0.125 : 0.875) : (q.y < 0.5 ? 0.625 : 0.375);
	if (fr > 0.625 || (fr > 0.375 && (fr - 0.375) / 0.25 > bay)) {
		i += 1.0;
	}
	return i;
}

void fragment() {
	vec2 a = floor(world / 2.0);
	// onde o estádio cobre, nada a calcular; na beirada, o vale passa 1/4 de texel por baixo da arte (sem
	// fresta entre os dois quando o zoom não é inteiro)
	vec2 muv = world / (mask_half * 2.0) + 0.5;
	float e = 0.25 / mask_half;
	float inside = step(e, muv.x) * step(muv.x, 1.0 - e) * step(e, muv.y) * step(muv.y, 1.0 - e);
	float cover = texture(mask, muv + vec2(e, 0.0)).a * texture(mask, muv - vec2(e, 0.0)).a
		* texture(mask, muv + vec2(0.0, e)).a * texture(mask, muv - vec2(0.0, e)).a;
	if (inside * cover > 0.5) {
		discard;
	}
	// paralaxe em passos de 1 px de arte
	vec2 b = (a - floor(cam * follow / 2.0)) * 2.0;
	vec2 q = b * 0.0024;
	// fundo do vale: névoa arroxeada que esquenta para o lado do sol
	float west = clamp(0.5 - b.x * 0.0006, 0.0, 1.0);
	float hz = band(clamp(west * 2.2 - 0.2 + (fire_noise(q * 3.0) - 0.5) * 0.5, 0.0, 2.0), a);
	vec3 col = hz < 0.5 ? HAZE0 : (hz < 1.5 ? HAZE1 : HAZE2);
	// cristas ao longe: rocha escura com a face do oeste acesa
	float r = ridge(q * 1.3 + vec2(7.0, 3.0));
	if (r > 0.84) {
		float rx = ridge(q * 1.3 + vec2(7.0, 3.0) + sun * 0.02);
		col = (r - rx) * 18.0 > 0.45 ? ROCK1 : ROCK0;
	}
	// mar de nuvens: topos rosados e dourados do lado do sol, sombra violeta; deriva em passos de 1 px de arte
	vec2 drift = vec2(floor(TIME * 1.5), floor(TIME * 0.4)) * 2.0 * 0.0024;
	float c = fire_fbm(q * 1.6 + drift);
	if (c > 0.5) {
		float cs = fire_fbm(q * 1.6 + drift + sun * 0.035);
		float lit = clamp((c - cs) * 6.0 + 0.4, 0.0, 1.0);
		float k = band(clamp((c - 0.5) / 0.22, 0.0, 1.0) * 1.3 + lit * lit * 2.7, a);
		col = k < 0.5 ? CLOUD0 : (k < 1.5 ? CLOUD1 : (k < 2.5 ? CLOUD2 : (k < 3.5 ? CLOUD3 : CLOUD4)));
	}
	COLOR = vec4(col, 1.0);
}
