shader_type canvas_item;

// As fitas vermelhas das estacas (plano 2026-12-04-articuno-fita-azul-da-nevasca): uma faixa curta
// presa ao nó, filha da estaca (assim fica na mesma ordem por Y que ela). Uniformes por fita:
// stretch (0 frouxa, pendurada; 1 na horizontal, para a esquerda), phase, shiver (rajada), vis.
// GL Compatibility.

uniform float length_px = 46.0;
uniform float stretch = 0.0;
uniform float phase = 0.0;
uniform float shiver = 0.0;
uniform float vis = 1.0;

varying float v_shade;
varying float v_alpha;

void vertex() {
	float ph = phase;
	v_alpha = vis;
	float u = UV.x;
	float across = VERTEX.y; // −meia largura … +meia largura (px)
	// frouxa: pende do nó, balança devagar, a ponta encurvada
	float sway = sin(TIME * 1.7 + ph) * 0.35 + sin(TIME * 0.9 + ph * 2.0) * 0.2;
	vec2 hang = vec2(sin(sway * u) * u * length_px * 0.5, u * length_px * 0.85);
	// esticada: para a esquerda, ondas correndo até a ponta, a ponta sacode
	float wave = sin(TIME * 19.0 + ph * 3.0 - u * 9.0) * (2.0 + 4.0 * shiver) * u;
	vec2 taut = vec2(-u * length_px, wave + u * u * 3.0 * (1.0 - shiver));
	vec2 c = mix(hang, taut, stretch);
	vec2 nrm = normalize(mix(vec2(1.0, 0.0), vec2(0.0, 1.0), stretch));
	float twist = cos(TIME * (3.0 + 9.0 * stretch) + ph - u * 5.0);
	v_shade = 0.62 + 0.38 * abs(twist);
	VERTEX = c + nrm * across * (0.45 + 0.55 * abs(twist));
}

void fragment() {
	vec4 t = texture(TEXTURE, UV);
	COLOR = vec4(t.rgb * v_shade, t.a * v_alpha); // COLOR já vem multiplicado pela textura
}
