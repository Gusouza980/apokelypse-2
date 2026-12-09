shader_type canvas_item;

// Terreno do radar (plano 2026-12-08-baus-e-mapa-do-tesouro, B5). TEXTURE é uma janela toroidal do mapa em volta do
// jogador, 1 px por tile (hud_radar.gd; plano 2026-12-08-mapa-infinito). O retângulo do nó é o quadrado do radar: cada
// pixel lê o tile em fract(center_uv + (UV − 0,5)·span_uv) e fora do círculo some. GL Compatibility: só texture(),
// fwidth() e aritmética.

uniform vec2 center_uv = vec2(0.5);
uniform vec2 span_uv = vec2(0.25);
uniform float dim = 0.8;  // o terreno um pouco escurecido, para os pontos lerem por cima
uniform float alpha = 0.86;

void fragment() {
	vec2 d = UV - vec2(0.5);
	float r = length(d);
	if (r > 0.5) {
		discard;
	}
	vec4 c = texture(TEXTURE, fract(center_uv + d * span_uv));
	// Borda macia de 1 px e um vinco escuro que puxa o olhar para o centro.
	float px = fwidth(r);
	float edge = 1.0 - smoothstep(0.5 - px * 1.5, 0.5, r);
	float vig = mix(1.0, 0.7, smoothstep(0.25, 0.5, r));
	COLOR = vec4(c.rgb * dim * vig, alpha * edge);
}
