shader_type canvas_item;

// O sprite real do Moltres (assets/pokemon/146) e o seu surgimento dentro da erupção (plano
// 2026-12-04-moltres-ultima-volta-da-chama). O quadro da folha é a máscara: nada de anatomia
// desenhada, só a cor e a visibilidade dos pixels do próprio quadro mudam.
// - reveal: a silhueta aparece de dentro para fora, por ruído que corre (ora se distingue, ora some
//   entre as línguas de fogo); a borda do que aparece fica em brasa;
// - sil: 1 = silhueta escura e incandescente, 0 = as cores do sprite (a transição é contínua, no
//   mesmo quadro, na mesma posição e escala);
// - crest: o alto do corpo (penacho e olhos) acende antes do resto;
// - burn: a silhueta inteira vira chama; heat: calor nas cores; fade: alfa final.
// GL Compatibility.

#include "res://shaders/fire_common.gdshaderinc"

uniform vec4 frame_rect = vec4(0.0, 0.0, 1.0, 1.0); // quadro atual no atlas (uv x, y, largura, altura)
uniform float reveal = 1.0;
uniform float sil = 0.0;
uniform float crest = 0.0;
uniform float cracks = 0.0; // rachaduras de brasa que se espalham do centro pela silhueta
uniform float burn = 0.0;
uniform float heat = 0.0;
uniform float fade = 1.0;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 px = UV / TEXTURE_PIXEL_SIZE;
	vec2 local = (UV - frame_rect.xy) / frame_rect.zw; // 0..1 dentro do quadro
	float n = fire_fbm(px * 0.09 + vec2(0.0, TIME * 2.6));
	float fl = fire_noise(px * 0.05 + vec2(TIME * 1.3, -TIME * 2.1));
	// de dentro para fora, com o alto (penacho, olhos) adiantado
	float d = length((local - vec2(0.5, 0.52)) * vec2(1.0, 1.25)) * 1.7;
	float top = 1.0 - smoothstep(0.18, 0.42, local.y);
	float k = reveal * 1.5 - d * 0.55 + top * crest * 0.5 + (fl - 0.5) * 0.45 * (1.0 - reveal);
	float shown = smoothstep(n - 0.06, n + 0.06, k);
	float rim = smoothstep(n - 0.2, n, k) * (1.0 - smoothstep(n, n + 0.14, k));
	if (reveal >= 0.999) {
		shown = 1.0;
		rim = 0.0;
	}
	// contorno do quadro (para a borda incandescente da silhueta)
	vec2 tp = TEXTURE_PIXEL_SIZE;
	float around = min(min(texture(TEXTURE, UV + vec2(tp.x, 0.0)).a, texture(TEXTURE, UV - vec2(tp.x, 0.0)).a),
		min(texture(TEXTURE, UV + vec2(0.0, tp.y)).a, texture(TEXTURE, UV - vec2(0.0, tp.y)).a));
	float edge = c.a * (1.0 - around);
	float lum = dot(c.rgb, vec3(0.3, 0.59, 0.11));
	// silhueta: miolo escuro de brasa, contorno incandescente, o alto aceso por `crest`
	vec3 core = mix(vec3(0.05, 0.008, 0.0), vec3(0.26, 0.05, 0.01), lum * 0.5 + 0.2 * n);
	vec3 hot = fire_ramp(0.55 + 0.4 * n);
	vec3 s = mix(core, hot, clamp(edge * 0.9 + rim * 1.2 + top * crest * smoothstep(0.45, 0.8, lum), 0.0, 1.0));
	// rachaduras de brasa: veios finos que nascem no peito e se espalham
	float vein = 1.0 - smoothstep(0.0, 0.022, abs(fire_noise(px * 0.19 + vec2(3.0, 1.0)) - 0.5));
	vein *= 1.0 - smoothstep(cracks * 1.25 - 0.15, cracks * 1.25, d);
	s = mix(s, fire_ramp(0.7 + 0.25 * n), clamp(vein * cracks, 0.0, 0.85));
	vec3 col = mix(c.rgb, s, sil);
	// o que acabou de aparecer arde por um instante
	col = mix(col, fire_ramp(0.85), rim * 0.8 * (1.0 - 0.5 * sil));
	if (burn > 0.001) {
		float temp = 0.35 + 0.5 * n + 0.35 * lum;
		col = mix(col, fire_ramp(clamp(temp, 0.0, 1.0)), burn);
	}
	col += vec3(1.0, 0.55, 0.18) * heat * 0.35;
	float a = c.a * shown * fade;
	if (burn > 0.001) {
		a *= 1.0 - burn * 0.35 * smoothstep(0.55, 0.2, n);
	}
	COLOR = vec4(col, a) * COLOR;
}
