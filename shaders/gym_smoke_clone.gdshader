shader_type canvas_item;

// Clone de fumaça da arena de Veneno (Ginásio de Fuchsia, plano docs/plans/2026-12-09-kanto.md, fatia K5d;
// scripts/arena_poison.gd). Vai no Sprite2D do clone, que copia o quadro do Pokémon do líder: o desenho vira fumaça
// cinza-arroxeada (pela luminância do quadro), translúcida, com a borda clara, fiapos que sobem e se desfazem no alto e um
// tremor horizontal por linha (a ilusão não é sólida). `fade` (0..1) faz o clone aparecer e se desfazer de baixo para cima.
// Pixel art: o ruído anda na grade de pixel do quadro. GL Compatibility: só aritmética e hash.

#include "res://shaders/scenery_common.gdshaderinc"

uniform vec3 smoke[3];
uniform vec3 tint = vec3(0.71, 0.51, 0.85);
uniform float fade = 1.0;
uniform float seed = 0.0;
// Quadro da folha em px (x, y, largura, altura): o alto e o pé são do quadro, não da folha inteira.
uniform vec4 frame_rect = vec4(0.0, 0.0, 1.0, 1.0);

void fragment() {
	vec2 ts = 1.0 / TEXTURE_PIXEL_SIZE;
	vec2 px = floor(UV * ts);
	float t = TIME;
	// Tremor por linha: a ilusão ondula.
	float wob = floor(sin(px.y * 0.7 + t * 6.0 + seed) * 1.2 + 0.5);
	vec2 uv = (px + vec2(wob, 0.0) + 0.5) / ts;
	vec4 tex = texture(TEXTURE, uv);
	if (tex.a < 0.5) {
		COLOR = vec4(0.0);
	} else {
		// Cores do verdadeiro, lavadas para o cinza-violeta da fumaça (ainda se reconhece o Pokémon).
		float lum = dot(tex.rgb, vec3(0.3, 0.55, 0.15));
		vec3 ghost = lum > 0.62 ? smoke[2] : (lum > 0.32 ? smoke[1] : smoke[0]);
		vec3 c = mix(tex.rgb, mix(ghost, tint, 0.3), 0.5);
		// Borda clara: vizinho transparente.
		float n = texture(TEXTURE, uv + vec2(0.0, -1.0) / ts).a + texture(TEXTURE, uv + vec2(-1.0, 0.0) / ts).a;
		if (n < 1.5) {
			c = mix(smoke[2], tint, 0.2);
		}
		// Fiapos que sobem: o alto do quadro se desfaz em pontos que correm para cima.
		float fy = clamp((px.y - frame_rect.y) / max(frame_rect.w, 1.0), 0.0, 1.0);
		float h = 1.0 - fy; // 0 embaixo, 1 em cima (no quadro)
		ivec2 cell = ivec2(px + vec2(0.0, floor(t * 10.0)));
		float hole = sc_hash(cell, 1501 + int(seed));
		float gone = h * 0.3 + (1.0 - fade) * 1.2 - 0.14;
		float a = 0.66;
		if (hole < gone) {
			a = 0.0;
		} else if (hole < gone + 0.12) {
			a = 0.4;
		}
		// O clone aparece e some de baixo para cima.
		if (h > fade * 1.05) {
			a = 0.0;
		}
		COLOR = vec4(c, a * tex.a);
	}
}
