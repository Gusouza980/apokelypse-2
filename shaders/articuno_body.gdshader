shader_type canvas_item;

// O sprite real do Articuno (assets/pokemon/144) saindo da nevasca (plano
// 2026-12-04-articuno-fita-azul-da-nevasca). O quadro da folha é a máscara: nada de anatomia
// desenhada; só a cor e a visibilidade dos pixels do próprio quadro mudam.
// - sil: 1 = silhueta na tempestade (azul-ardósia com volume pela luminância do quadro), 0 = cores;
// - rim: luz de contorno fria do lado de cima (o contraste com o fundo escuro do vão);
// - spread: a cor se espalha de forma contínua da ponta da cauda (tail_tip) até a crista (crest_c),
//   por uma frente com ruído que deixa um rastro de geada (sem corte reto entre cor e cinza);
// - veil: estrias de neve passando por cima; frost: brilho frio no contorno (asas abrindo);
// - reveal: a silhueta nasce da neve, de dentro para fora, e as bordas se desfazem em neve enquanto
//   ela ainda é silhueta; fade: alfa final.
// COLOR já vem multiplicado pela textura no Godot 4: não multiplicar de novo. GL Compatibility.

#include "res://shaders/fire_common.gdshaderinc"

uniform vec4 frame_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec2 tail_tip = vec2(0.25, 0.65); // ponta da cauda, no quadro (0..1)
uniform vec2 crest_c = vec2(0.58, 0.24);  // crista, no quadro (0..1)
uniform float spread = 1.0;
uniform float sil = 0.0;
uniform float rim = 0.0;
uniform float veil = 0.0;
uniform float frost = 0.0;
uniform float reveal = 1.0;
uniform float fade = 1.0;
uniform float wind_t = 0.0;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 px = UV / TEXTURE_PIXEL_SIZE;
	vec2 local = (UV - frame_rect.xy) / frame_rect.zw;
	float n = fire_fbm(px * 0.11 + vec2(wind_t * 0.6, 0.0));
	float n2 = fire_noise(px * 0.35 + vec2(0.0, wind_t * 2.0));
	// a ordem da cor: 0 na ponta da cauda … 1 na crista (projeção no eixo cauda → crista)
	vec2 axis = crest_c - tail_tip;
	float order = clamp(dot(local - tail_tip, axis) / dot(axis, axis), 0.0, 1.0);
	float wave = spread * 1.3 - 0.15 - order + (n - 0.5) * 0.25;
	float shown = smoothstep(-0.06, 0.06, wave);
	float front = smoothstep(-0.16, 0.0, wave) * (1.0 - smoothstep(0.0, 0.12, wave));
	if (spread >= 0.999) {
		shown = 1.0;
		front = 0.0;
	}
	vec2 tp = TEXTURE_PIXEL_SIZE;
	float around = min(min(texture(TEXTURE, UV + vec2(tp.x, 0.0)).a, texture(TEXTURE, UV - vec2(tp.x, 0.0)).a),
		min(texture(TEXTURE, UV + vec2(0.0, tp.y)).a, texture(TEXTURE, UV - vec2(0.0, tp.y)).a));
	float edge = c.a * (1.0 - around);
	// contorno do lado da luz (de cima e da direita): 1–2 texels
	float lit_side = c.a * (1.0 - min(texture(TEXTURE, UV + vec2(tp.x, -tp.y)).a, texture(TEXTURE, UV + vec2(0.0, -tp.y * 2.0)).a));
	float lum = dot(c.rgb, vec3(0.3, 0.59, 0.11));
	// silhueta na tempestade: ardósia fria com o volume do próprio quadro (não é recorte chapado)
	vec3 s = mix(vec3(0.07, 0.1, 0.17), vec3(0.36, 0.46, 0.62), smoothstep(0.15, 0.95, lum) * 0.85 + 0.15 * n);
	s += vec3(0.75, 0.88, 1.0) * (lit_side * 0.75 + edge * 0.2) * rim;
	float k = sil * (1.0 - shown);
	vec3 col = mix(c.rgb, s, k);
	// a frente da cor deixa um rastro de geada brilhante
	col = mix(col, vec3(0.86, 0.96, 1.0), front * 0.8 * sil);
	// estrias de neve passando por cima
	float streak = smoothstep(0.62, 0.9, fire_noise(vec2(px.x * 0.05 + wind_t * 2.5, (px.y - px.x * 0.3) * 0.4)));
	col = mix(col, vec3(0.93, 0.96, 1.0), veil * streak * 0.7);
	col = mix(col, vec3(0.88, 0.93, 1.0), veil * 0.18);
	col += vec3(0.5, 0.75, 1.0) * frost * edge * 0.6;
	// nasce da neve: de dentro para fora; enquanto é silhueta, as bordas se desfazem em flocos
	float d = length(local - vec2(0.5, 0.5)) * 1.6;
	float rv = smoothstep(n - 0.1, n + 0.1, reveal * 1.4 - d * 0.5);
	if (reveal >= 0.999) {
		rv = 1.0;
	}
	float erode = 1.0 - k * (1.0 - around) * smoothstep(0.35, 0.75, n2) * 0.9;
	COLOR = vec4(col, c.a * rv * erode * fade);
}
