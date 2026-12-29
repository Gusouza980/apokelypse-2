shader_type canvas_item;
render_mode unshaded;

// Estilo HD-2D (plano 2026-12-09-hd2d-nivel-1, T2/T3): UM passe de tela sobre o mundo, numa CanvasLayer abaixo da HUD.
// Lê a cópia da tela com mipmaps (o Compatibility gera os níveis com desfoque) e faz, na mesma leitura:
//   1. tilt-shift: o nível de mip cresce com a distância vertical ao centro (faixa nítida no jogador);
//   2. bloom (T3): limiar de brilho sobre três níveis largos do mesmo mipmap, sem passe extra. O nível mais largo
//      faz o halo que "ilumina" o chão em volta de fogo e projéteis (no lugar de uma luz por entidade);
//   3. grade: contraste, saturação e um leve calor.
// O glow nativo do WorldEnvironment foi testado e não aparece em 2D no Compatibility (plano, Registro).
// A força é relativa à altura da tela (res_lod = log2(altura / 720)), então vale igual em 720p e 1080p.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;

uniform float res_lod = 0.0;          // log2(altura da tela / 720), posto pelo script
uniform float focus_y = 0.5;          // centro da faixa nítida (fração da altura)
uniform float focus_half = 0.15;      // meia altura da faixa nítida
uniform float blur_ramp = 0.30;       // distância até o desfoque máximo
uniform float blur_lod = 2.0;         // nível de mip no desfoque máximo (em 720p)

uniform float bloom_threshold = 0.74; // brilho (canal máximo) a partir do qual acende; só o excesso brilha
uniform float bloom_strength = 0.9;
uniform vec3 bloom_tint = vec3(1.0, 0.9, 0.78);

uniform float contrast = 1.06;
uniform float saturation = 1.16;
uniform vec3 warmth = vec3(1.03, 1.0, 0.95);

// Parte brilhante: peso quadrático do excesso sobre o limiar, para chão claro (mosaico, areia) quase não brilhar e o
// miolo do fogo brilhar inteiro.
vec3 bright_part(vec3 c) {
	float m = max(c.r, max(c.g, c.b));
	float w = clamp((m - bloom_threshold) / (1.0 - bloom_threshold), 0.0, 1.0);
	return c * w * w;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	float d = abs(uv.y - focus_y);
	float blur = smoothstep(focus_half, focus_half + blur_ramp, d);
	vec3 col = textureLod(screen_tex, uv, blur * (blur_lod + res_lod)).rgb;

	vec3 glow = bright_part(textureLod(screen_tex, uv, 2.0 + res_lod).rgb) * 0.5;
	glow += bright_part(textureLod(screen_tex, uv, 3.5 + res_lod).rgb) * 0.35;
	glow += bright_part(textureLod(screen_tex, uv, 5.0 + res_lod).rgb) * 0.3;
	// Mistura "tela" (1 - (1-a)(1-b)): o brilho nunca estoura o que já é claro.
	col = 1.0 - (1.0 - col) * (1.0 - clamp(glow * bloom_tint * bloom_strength, 0.0, 1.0));

	col = (col - 0.5) * contrast + 0.5;
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(lum), col, saturation) * warmth;
	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
