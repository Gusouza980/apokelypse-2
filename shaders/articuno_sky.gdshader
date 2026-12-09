shader_type canvas_item;

// O que se vê além do precipício do Passo das Fitas (plano 2026-12-04-articuno-fita-azul-da-nevasca):
// céu frio de altitude, mar de nuvens lá embaixo e os dois picos distantes (peaks.png). Paralaxe: o
// fundo anda a uma fração da câmera. A tempestade apaga os picos um de cada vez, com uma faixa branca
// que entra pela direita (hide_a, hide_b), e embranquece o céu (storm). Na luta a neve densa fica
// aqui, além do precipício (storm alto, com o piso legível). Só aparece onde mirante.png é
// transparente. GL Compatibility.

#include "res://shaders/fire_common.gdshaderinc"

uniform vec2 cam = vec2(0.0);       // centro da câmera, local à arena
uniform vec2 ref = vec2(0.0);       // câmera em que os picos ficam em `peaks_at`
uniform float follow = 0.82;        // quanto o fundo acompanha a câmera
uniform sampler2D mask : filter_nearest;
uniform float mask_half = 760.0;
uniform sampler2D peaks : filter_linear;
uniform vec2 peaks_at = vec2(330.0, -470.0); // canto superior esquerdo da imagem dos picos (mundo)
uniform vec2 peaks_size = vec2(720.0, 400.0);
uniform float split = 0.53;         // onde a imagem passa do pico A (esquerda) para o B
uniform float hide_a = 0.0;
uniform float hide_b = 0.0;
uniform float storm = 0.0;
uniform float wind_t = 0.0;         // vento acumulado (s de vento), para as faixas correrem

varying vec2 world;

void vertex() {
	world = VERTEX;
}

// faixa branca de neve que entra pela direita e cobre um pico: um véu horizontal, com bordas
// esfiapadas e estrias correndo para a esquerda (em coordenadas do fundo, sem caixa visível)
float gust(vec2 b, float h, float x0, float x1, float top, float base, float seed) {
	if (h <= 0.001) {
		return 0.0;
	}
	float n = fire_fbm(vec2(b.x * 0.01 + wind_t * 1.2, b.y * 0.05 + seed));
	float front = mix(x1 + 80.0, x0 - 60.0, h);
	float across = smoothstep(front - 40.0, front + 50.0, b.x + (n - 0.5) * 90.0);
	float tail = 1.0 - smoothstep(x1 + 40.0, x1 + 260.0, b.x - (n - 0.5) * 80.0);
	float vert = smoothstep(top - 40.0, top + 10.0, b.y + (n - 0.5) * 50.0) * (1.0 - smoothstep(base - 30.0, base + 50.0, b.y + (n - 0.5) * 50.0));
	return across * tail * vert;
}

void fragment() {
	vec2 muv = world / (mask_half * 2.0) + 0.5;
	float inside = step(0.0, muv.x) * step(muv.x, 1.0) * step(0.0, muv.y) * step(muv.y, 1.0);
	float covered = inside * texture(mask, clamp(muv, 0.0, 1.0)).a;
	if (covered >= 0.999) {
		discard;
	}
	vec2 b = world - (cam - ref) * (1.0 - follow);
	// céu: cinza-azulado frio no alto, claro no horizonte
	float hy = clamp((b.y + 900.0) / 1100.0, 0.0, 1.0);
	vec3 col = mix(vec3(0.42, 0.52, 0.66), vec3(0.8, 0.85, 0.9), hy);
	// os dois picos
	vec2 puv = (b - peaks_at) / peaks_size;
	if (puv.x > 0.0 && puv.x < 1.0 && puv.y > 0.0 && puv.y < 1.0) {
		vec4 p = texture(peaks, puv);
		p.a *= smoothstep(1.0, 0.72, puv.y) * smoothstep(0.0, 0.04, puv.x) * smoothstep(1.0, 0.96, puv.x);
		col = mix(col, p.rgb, p.a);
	}
	// as faixas brancas: primeiro some o pico da esquerda, depois o da direita
	float ga = gust(b, hide_a, peaks_at.x, peaks_at.x + peaks_size.x * split, peaks_at.y, peaks_at.y + peaks_size.y * 0.85, 1.0);
	float gb = gust(b, hide_b, peaks_at.x + peaks_size.x * (split - 0.05), peaks_at.x + peaks_size.x, peaks_at.y + peaks_size.y * 0.15, peaks_at.y + peaks_size.y * 0.85, 7.0);
	float g = max(ga, gb);
	float st = fire_noise(vec2(b.x * 0.03 + wind_t * 3.0, b.y * 0.2));
	col = mix(col, mix(vec3(0.8, 0.86, 0.93), vec3(0.97, 0.98, 1.0), st), g * 0.97);
	// mar de nuvens lá embaixo (abaixo da linha dos picos)
	float sea = smoothstep(-80.0, 160.0, b.y);
	float c = fire_fbm(b * 0.004 + vec2(wind_t * 0.02, 0.0));
	vec3 cloud = mix(vec3(0.62, 0.68, 0.78), vec3(0.95, 0.96, 0.98), smoothstep(0.35, 0.75, c));
	col = mix(col, cloud, sea * (0.55 + 0.45 * smoothstep(0.4, 0.6, c)));
	// a nevasca: o céu embranquece e faixas de neve correm para a esquerda
	float streak = fire_fbm(vec2(b.x * 0.004 + wind_t * 0.5, b.y * 0.03));
	float s = storm * (0.6 + 0.4 * streak);
	col = mix(col, mix(vec3(0.62, 0.69, 0.8), vec3(0.88, 0.91, 0.95), streak), clamp(s, 0.0, 0.92));
	COLOR = vec4(col, 1.0 - covered);
}
