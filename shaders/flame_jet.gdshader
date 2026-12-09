shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;

// Jato do Lança-chamas num quad: UV.x = 0 no bico, 1 na ponta; UV.y atravessa o jato.
// Envelope, onda e escoamento seguem drawFlameCone (js/entities/fx.js:304).

#include "res://shaders/fire_common.gdshaderinc"

uniform float len_px = 106.0;  // comprimento visível (max_len − PAD)
uniform float half_px = 14.0;  // meia largura visual máxima
uniform float reach = 1.0;     // acender: a frente vai de 0 a 1
uniform float cut = 0.0;       // apagar: a chama se solta do bico (0 a 1)
uniform float heat = 0.0;      // calor da evolução 0..1: miolo mais branco
uniform float blue = 0.0;      // núcleo azul da evolução
uniform float seed = 0.0;

const float QUAD_SPAN = 1.6;   // o quad tem 1,6 × half_px de meia altura, para as línguas

void fragment() {
	float t = UV.x;
	float yq = (UV.y - 0.5) * 2.0 * QUAD_SPAN;        // em unidades de half_px
	float x = t * len_px;
	float now = TIME + seed * 13.0;
	float env = t < 0.84
		? 0.16 + 0.84 * pow(t / 0.84, 0.72)
		: 1.0 - ((t - 0.84) / 0.16) * 0.62;
	float wave = (sin(x * 0.07 - now * 13.0) * (2.0 + t * half_px * 0.14)
		+ sin(x * 0.031 + now * 5.2) * t * half_px * 0.12) / half_px;
	float flow = now * 240.0;
	vec2 big = vec2((x - flow) / 26.0, yq * half_px / 13.0);
	vec2 fine = vec2((x - flow * 1.5) / 9.0, yq * half_px / 6.0);
	float n1 = fire_fbm(big + seed);
	float n2 = fire_fbm(fine + seed * 2.3);
	float d = abs(yq - wave) / max(env, 0.05);
	float edge = 0.9 + (n1 - 0.5) * (0.8 + t * 1.5);
	float body = 1.0 - smoothstep(edge * 0.3, edge, d);
	// a ponta se rasga em línguas
	float tip = 1.0 - smoothstep(0.78, 1.0, t + (n2 - 0.5) * 0.35);
	body *= tip;
	// acender e apagar
	body *= 1.0 - smoothstep(reach - 0.12, reach, t);
	if (cut > 0.0) {
		body *= smoothstep(cut, cut + 0.18, t);
	}
	float hot = 1.0 - t * (0.75 - heat * 0.25);
	float temp = body * (hot * 1.25 - d * 0.8 + (n2 - 0.5) * 0.55) + heat * 0.08 * body;
	float a = clamp(body * 1.6, 0.0, 1.0);
	vec4 c = fire_out(temp, a, 0.4 + 0.2 * t);
	// núcleo azul (evolução) perto do bico
	float core = blue * body * (1.0 - smoothstep(0.0, 0.45, d)) * (1.0 - smoothstep(0.05, 0.55, t));
	c.rgb = mix(c.rgb, vec3(0.45, 0.7, 1.0) * a, core * 0.85);
	// halo aditivo (web: elipse span·0,62 × half·1,25)
	vec2 h = vec2((t - 0.5) / 0.62, yq / 1.25);
	float halo = exp(-dot(h, h) * 2.6) * 0.16 * (1.0 - smoothstep(reach - 0.2, reach, t)) * step(cut, t + 0.3);
	c.rgb += vec3(1.0, 0.45, 0.12) * halo;
	COLOR = c;
}
