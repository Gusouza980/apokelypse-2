shader_type canvas_item;
render_mode unshaded, blend_mix;

// Escuridão do Pesadelo (Gengar ás da Agatha; plano 2026-12-12-elite-quatro-ataques §19): um retângulo do tamanho da
// tela no mundo, desenhado pelo GymMon embaixo dos perigos (os avisos continuam visíveis) e em cima do chão e dos
// sprites; a HUD é outra camada e fica de fora. UMA passada sem ler a tela (sem cópia). O disco de visão em volta do
// jogador é descartado logo no começo; a borda são 3 faixas pontilhadas (25%, 50%, 75%), sem degradê; o resto é
// pontilhado de 15/16 (nunca uma massa cheia) com pares de olhos que abrem e fecham. Grade de arte PX = 2, 12 quadros/s.

uniform vec2 center = vec2(0.0);
uniform float radius = 190.0;
uniform float frame = 0.0;

const float PX = 2.0;
const float BAND = 14.0;

varying vec2 v_world;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float bayer2(vec2 a) {
	a = floor(a);
	return fract(a.x * 0.5 + a.y * a.y * 0.75);
}

float bayer4(vec2 a) {
	return bayer2(0.5 * a) * 0.25 + bayer2(a);
}

float h21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 cell = floor(v_world / PX);
	vec2 rel = (cell + 0.5) * PX - center;
	float d2 = dot(rel, rel);
	if (d2 < radius * radius) {
		discard; // o disco de visão: sai antes de qualquer conta
	}
	float band = floor((sqrt(d2) - radius) / BAND);
	float dens = band < 3.0 ? 0.25 * (band + 1.0) : 0.94;
	if (bayer4(cell) >= dens) {
		discard;
	}
	vec3 col = vec3(0.035, 0.016, 0.07);
	if (band >= 4.0) {
		// Olhos no escuro: numa grade de 112 px, uma em cada três células tem um par que abre por uns quadros.
		vec2 g = floor(v_world / 112.0);
		vec2 f = v_world / 112.0 - g;
		// os olhos ficam no miolo da célula: fora dele nem sorteia
		float hv = (f.x > 0.2 && f.x < 0.8 && f.y > 0.25 && f.y < 0.75) ? h21(g) : 1.0;
		if (hv < 0.34) {
			float ph = fract(frame / 40.0 + hv * 9.0);
			if (ph < 0.5) {
				vec2 at = (g + 0.3 + 0.4 * vec2(h21(g + 1.7), h21(g + 5.3))) * 112.0;
				vec2 o = floor((v_world - at) / PX);
				float ax = abs(o.x + 0.5);
				bool shut = ph > 0.44 || ph < 0.04;
				if (ax > 2.0 && ax < 6.0 && o.y >= (shut ? 1.0 : floor(ax * 0.5) - 2.0) && o.y <= 1.0) {
					col = ax < 4.0 && !shut ? vec3(1.0, 0.75, 0.85) : vec3(1.0, 0.31, 0.627);
				}
			}
		}
	}
	COLOR = vec4(col, COLOR.a); // alfa do vértice: o retângulo de aquecimento (alfa 0) não aparece
}
