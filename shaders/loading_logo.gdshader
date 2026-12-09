shader_type canvas_item;

// Logotipo da tela de loading (plano 2026-12-03-loading-pikachu): o texto ganha um degradê de
// amarelo-elétrico (claro em cima, âmbar embaixo) e um lampejo que corre pelas letras a cada ~1,6 s.
// O contorno (cor escura) fica como está. Relógio do script (`clock`).

uniform float clock = 0.0;
uniform float width = 640.0;
uniform float height = 80.0;
uniform float flash = 0.0;

varying vec2 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	vec4 c = COLOR * texture(TEXTURE, UV);
	float lum = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	if (lum > 0.35) {
		float t = clamp(local.y / height, 0.0, 1.0);
		// Degradê em 3 faixas de pixel art.
		vec3 g = t < 0.45 ? vec3(1.0, 0.95, 0.55) : (t < 0.7 ? vec3(1.0, 0.83, 0.16) : vec3(0.93, 0.58, 0.10));
		// Lampejo diagonal que corre da esquerda para a direita.
		float run = mod(clock * 520.0, width + 520.0) - 260.0;
		float band = local.x + local.y * 0.6 - run;
		if (abs(band) < 18.0) g = mix(g, vec3(1.0), 0.75);
		c.rgb = mix(g, vec3(1.0), flash * 0.6);
	}
	COLOR = c;
}
