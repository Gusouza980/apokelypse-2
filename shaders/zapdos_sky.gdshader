shader_type canvas_item;

// O mar de nuvens carregadas muito abaixo da Ilha do Trovão (roteiro "Zapdos — A Carga do Raio", plano
// docs/plans/2026-12-11-correcoes-2.md, item 4). Pixel art: calculado por texel de arte (2 px de mundo),
// em faixas chapadas da paleta da arena (vão, ardósia, aço) com dither 2×2 só na beirada entre duas
// faixas. Paralaxe lenta (o conteúdo anda a uma fração da câmera, em passos de 1 px de arte) e deriva em
// passos inteiros. Um relâmpago dentro das nuvens sobe as faixas de um trecho por alguns quadros.
// Só aparece onde plant.png é transparente (a ilha cobre o resto). GL Compatibility.

#include "res://shaders/fire_common.gdshaderinc"

uniform vec2 cam = vec2(0.0);       // centro da câmera, local à arena
uniform float follow = 0.6;         // quanto o fundo acompanha a câmera (1 = parado na tela)
uniform sampler2D mask : filter_nearest;
uniform float mask_half = 640.0;
uniform float light = 1.0;          // nível de luz da cena (o script já dá em degraus)
uniform vec2 flash_at = vec2(0.0);  // relâmpago nas nuvens: centro (local à arena)…
uniform float flash = 0.0;          // …e força em degraus (0, 1, 2)
uniform vec4 c0 : source_color = vec4(0.055, 0.071, 0.125, 1.0); // #0e1220
uniform vec4 c1 : source_color = vec4(0.106, 0.137, 0.204, 1.0); // #1b2334
uniform vec4 c2 : source_color = vec4(0.165, 0.208, 0.282, 1.0); // #2a3548
uniform vec4 c3 : source_color = vec4(0.239, 0.298, 0.384, 1.0); // #3d4c62
uniform vec4 c4 : source_color = vec4(0.357, 0.427, 0.525, 1.0); // #5b6d86
uniform vec4 c5 : source_color = vec4(0.541, 0.608, 0.698, 1.0); // #8a9bb2

varying vec2 world;

void vertex() {
	world = VERTEX;
}

vec4 pick(float i) {
	if (i < 0.5) return c0;
	if (i < 1.5) return c1;
	if (i < 2.5) return c2;
	if (i < 3.5) return c3;
	if (i < 4.5) return c4;
	return c5;
}

void fragment() {
	vec2 a = floor(world / 2.0);
	// onde a ilha cobre, nada a calcular; na beirada, o céu passa 1/4 de texel por baixo da arte (sem fresta
	// entre os dois quando o zoom não é inteiro)
	vec2 muv = world / (mask_half * 2.0) + 0.5;
	float e = 0.25 / (mask_half);
	float inside = step(e, muv.x) * step(muv.x, 1.0 - e) * step(e, muv.y) * step(muv.y, 1.0 - e);
	float cover = texture(mask, muv + vec2(e, 0.0)).a * texture(mask, muv - vec2(e, 0.0)).a
		* texture(mask, muv + vec2(0.0, e)).a * texture(mask, muv - vec2(0.0, e)).a;
	if (inside * cover > 0.5) {
		discard;
	}
	// paralaxe e deriva em passos de 1 px de arte
	vec2 b = a - floor(cam * follow / 2.0) + vec2(floor(TIME * 3.0), floor(TIME * 1.0));
	float n = fire_fbm(b * vec2(0.011, 0.02));
	float n2 = fire_noise(b * vec2(0.05, 0.09) + 13.0);
	float v = n * 0.85 + n2 * 0.2;
	// faixas: vão → ardósia → aço; dither só na beirada (25% da faixa)
	float f = clamp((v - 0.3) / 0.5, 0.0, 0.999) * 4.0;
	float i = floor(f);
	float frac = f - i;
	vec2 q = mod(a, 2.0);
	float bay = q.x < 0.5 ? (q.y < 0.5 ? 0.125 : 0.875) : (q.y < 0.5 ? 0.625 : 0.375);
	if (frac > 0.625 || (frac > 0.375 && (frac - 0.375) / 0.25 > bay)) {
		i += 1.0;
	}
	// relâmpago dentro das nuvens: as faixas do trecho sobem (os topos de nuvem acendem)
	if (flash > 0.5) {
		float dl = length((a * 2.0 - flash_at) * vec2(1.0, 1.6));
		float reach = 150.0 + 60.0 * n2;
		if (dl < reach && i >= 1.0) {
			i += flash;
		}
	}
	vec4 col = pick(min(i, 5.0));
	COLOR = vec4(col.rgb * light, 1.0);
}
