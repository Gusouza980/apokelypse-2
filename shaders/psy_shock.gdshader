shader_type canvas_item;
render_mode unshaded;
global uniform float attack_alpha; // opacidade dos golpes (Configurações)

// Onda de choque psíquica: anel que entorta a tela com aberração cromática
// (docs/plans/2026-11-29-mewtwo-surgimento-epico.md). Desenhado com um retângulo em px locais
// do nó (centro = 0). Só fica visível no empurrão e na onda (cerca de 1–1,6 s cada).

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float radius = 100.0;
uniform float width = 70.0;
uniform float strength = 16.0;  // deslocamento máximo, px de tela
uniform float fade = 1.0;
uniform vec3 tint = vec3(0.8, 0.65, 1.0);

varying vec2 lp;

void vertex() {
	lp = VERTEX;
}

void fragment() {
	float d = length(lp);
	float x = (d - radius) / width;
	float mask = exp(-x * x * 3.0) * fade;
	vec2 dir = lp / max(d, 1.0);
	// perfil de lente: empurra para fora na frente da onda, puxa para dentro atrás
	vec2 off = dir * (x * exp(-x * x * 2.0)) * strength * fade * SCREEN_PIXEL_SIZE * -2.0;
	float ca = 0.35 * mask;
	float r = texture(screen_tex, SCREEN_UV + off * (1.0 + ca)).r;
	float g = texture(screen_tex, SCREEN_UV + off).g;
	float b = texture(screen_tex, SCREEN_UV + off * (1.0 - ca)).b;
	vec3 col = vec3(r, g, b) + tint * mask * 0.22;
	COLOR = vec4(col, smoothstep(0.0, 0.06, mask));
	COLOR.a *= attack_alpha;
}
