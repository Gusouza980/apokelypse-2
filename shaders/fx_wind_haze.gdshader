shader_type canvas_item;
render_mode unshaded;

// Ar em movimento dos golpes Voadores (plano 2026-12-04-golpes-voador, T5): desloca a cópia da tela num redemoinho
// leve, em degraus de pixel inteiro (nada de borrão). Um MultiMesh só (WindHaze, um por mundo) para todos os quads:
// uma cópia de tela por quadro, só enquanto há funil ou muro de vento.
// INSTANCE_CUSTOM: x = relógio, y = força 0..1, z = forma (0 coluna do funil, 1 anel do muro), w = raio do anel
// (fração do meio lado do quad).

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
const float STRENGTH = 2.5; // deslocamento máximo, em px de tela
global uniform float attack_alpha; // opacidade dos golpes

varying vec4 fx;

void vertex() {
	fx = INSTANCE_CUSTOM;
}

float hz_hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float hz_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hz_hash(i), hz_hash(i + vec2(1.0, 0.0)), f.x), mix(hz_hash(i + vec2(0.0, 1.0)), hz_hash(i + 1.0), f.x), f.y);
}

void fragment() {
	vec2 q = (UV - 0.5) * 2.0;
	float mask;
	vec2 swirl;
	if (fx.z < 0.5) {
		// Coluna: mais forte no meio, some nas bordas e nas pontas.
		mask = (1.0 - smoothstep(0.45, 1.0, abs(q.x))) * (1.0 - smoothstep(0.6, 1.0, abs(q.y)));
		swirl = vec2(sin(q.y * 6.0 - fx.x * 9.0), 0.25 * cos(q.x * 4.0 + fx.x * 5.0));
	} else {
		float r = length(q);
		mask = 1.0 - smoothstep(0.0, 0.2, abs(r - fx.w));
		vec2 tang = r > 0.001 ? vec2(-q.y, q.x) / r : vec2(0.0);
		swirl = tang * sin(r * 20.0 - fx.x * 8.0);
	}
	float n = hz_noise(UV * vec2(7.0, 9.0) + vec2(fx.x * 2.0, -fx.x * 3.0)) - 0.5;
	mask *= fx.y;
	mask *= attack_alpha;
	if (mask <= 0.02) discard;
	vec2 off = round((swirl * 0.7 + vec2(n, -n) * 0.6) * STRENGTH * mask);
	COLOR = vec4(texture(screen_tex, SCREEN_UV + off * SCREEN_PIXEL_SIZE).rgb, 1.0);
}
