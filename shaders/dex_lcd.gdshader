shader_type canvas_item;

// Telas de LCD da Pokédex (plano pokedex-dispositivo, T2). Dois usos, pelo `layer`:
//   0 fundo: verde-escuro com brilho mais claro no centro, grade de pixels fina e borda mais escura;
//   1 vidro (por cima do conteúdo): linhas de varredura, um reflexo diagonal fraco e a varredura de
//     "acender" (`power` 0..1: abaixo da linha, a tela ainda está apagada; a linha brilha).
// GL Compatibility: só cor e UV, sem textura de tela.

uniform int layer = 0;
uniform float power : hint_range(0.0, 1.0) = 1.0;
uniform vec4 bg_dark : source_color = vec4(0.035, 0.11, 0.085, 1.0);
uniform vec4 bg_lite : source_color = vec4(0.075, 0.2, 0.15, 1.0);
uniform vec4 glow : source_color = vec4(0.62, 0.94, 0.75, 1.0);
uniform float cell = 3.0; // px da grade de pixels

void fragment() {
	vec2 d = UV - 0.5;
	float vig = 1.0 - smoothstep(0.25, 0.75, length(d * vec2(1.0, 1.25)));
	if (layer == 0) {
		vec3 c = mix(bg_dark.rgb, bg_lite.rgb, vig);
		vec2 g = mod(FRAGCOORD.xy, cell);
		if (g.x < 1.0 || g.y < 1.0) c *= 0.88;
		COLOR = vec4(c, 1.0);
	} else {
		float a = 0.0;
		vec3 c = vec3(0.0);
		// Linhas de varredura: uma faixa escura a cada 3 px de tela.
		if (mod(FRAGCOORD.y, 3.0) < 1.0) a = 0.18;
		// Reflexo diagonal fraco no canto de cima.
		float sheen = smoothstep(0.08, 0.0, abs(UV.x + UV.y * 0.6 - 0.35)) * (1.0 - UV.y);
		c = mix(c, vec3(1.0), sheen);
		a = max(a, sheen * 0.08);
		// Acender: abaixo da linha de varredura ainda apagado; a linha brilha.
		float line = power;
		if (UV.y > line) {
			c = bg_dark.rgb * 0.6;
			a = 1.0;
		} else if (UV.y > line - 0.02 && power < 1.0) {
			c = glow.rgb;
			a = 0.75;
		}
		COLOR = vec4(c, a);
	}
}
