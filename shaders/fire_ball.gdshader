shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;

// Bola de fogo da Brasa num quad. UV.x cresce na direção do voo; a cabeça fica em HEAD_X.
// Base: drawEmber em js/entities/vfx-fire.js:146 (cauda de discos, núcleo branco com k > 0,45).

#include "res://shaders/fire_common.gdshaderinc"

uniform vec2 quad_px = vec2(96.0, 48.0); // tamanho do quad em px (sem escala)
// Parâmetros por brasa no self_modulate (material compartilhado entre todas):
// r = k do web (0..1 conforme a distância voada), g = seed, b = clarão do impacto (0 = bola,
// >0 = clarão expandindo até 1), a = fade.

// Paleta: 0 = fogo, 1 = fogo-fátuo (azul-violeta, brasas do fantasma).
uniform float wisp = 0.0;

const float HEAD_X = 0.7;

vec4 ball_out(float temp, float a, float glow) {
	return wisp > 0.5 ? wisp_out(temp, a, glow) : fire_out(temp, a, glow);
}

// 1 no miolo do quad, 0 a menos de `px` px da borda: o brilho nunca termina num corte reto.
float edge_window(vec2 uv, vec2 size, float px) {
	vec2 e = min(uv, 1.0 - uv) * size;
	return smoothstep(0.0, px, min(e.x, e.y));
}

void fragment() {
	float grow = COLOR.r;
	float seed = COLOR.g;
	float flash = COLOR.b;
	float fade = COLOR.a;
	vec2 p = (UV - vec2(HEAD_X, 0.5)) * quad_px;
	float t = TIME * 1.0 + seed * 17.0;
	if (flash > 0.0) {
		// Clarão do impacto: disco quente que cresce e esfria.
		vec2 q = (UV - 0.5) * 64.0; // o clarão usa um quad quadrado de 64 px
		float r = length(q);
		float rad = 6.0 + 22.0 * flash;
		float n = fire_fbm(vec2(atan(q.y, q.x) * 2.5, r * 0.12 - t * 3.0) + seed);
		float edge = rad * (0.7 + 0.5 * n);
		float body = 1.0 - smoothstep(edge * 0.4, edge, r);
		float temp = body * (1.15 - flash) + 0.1;
		float halo = exp(-r / (10.0 + 18.0 * flash)) * 0.6;
		float a = clamp(body * 1.4, 0.0, 1.0) * (1.0 - flash);
		vec4 c = ball_out(temp, a, 0.6);
		c.rgb += (wisp > 0.5 ? vec3(0.4, 0.5, 1.0) : vec3(1.0, 0.55, 0.18)) * halo * (1.0 - flash) * edge_window(UV, vec2(64.0), 12.0);
		COLOR = c * fade;
	} else {
		float r_head = 7.0 + 1.5 * grow;
		float tail_len = 22.0 + 22.0 * grow;
		float along = clamp(-p.x / tail_len, 0.0, 1.0);
		// cauda tremendo: o fogo escorre para trás
		float n = fire_fbm(vec2(p.x * 0.16 + t * 9.0, p.y * 0.2) + seed);
		float n2 = fire_noise(vec2(p.x * 0.35 + t * 14.0, p.y * 0.4 - t * 2.0) + seed * 3.0);
		float wob = (n - 0.5) * 5.0 * along;
		float width = r_head * (1.0 - pow(along, 0.8) * 0.88);
		float d_tail = p.x < 0.0 ? abs(p.y + wob) / max(width, 0.5) : 99.0;
		if (-p.x > tail_len) d_tail = 99.0;
		float d_head = length(p * vec2(0.85, 1.0)) / r_head;
		float d = min(d_head, d_tail);
		float erode = 0.75 + (n2 - 0.5) * (0.4 + along * 1.3);
		float body = 1.0 - smoothstep(erode * 0.55, erode, d);
		float temp = body * (1.05 - along * 0.75 - d * 0.35) + grow * 0.12;
		float white = smoothstep(0.45, 1.0, grow) * (1.0 - smoothstep(0.0, 0.55, d_head));
		temp += white * 0.5;
		float a = clamp(body * 1.5, 0.0, 1.0);
		vec4 c = ball_out(temp, a, 0.45);
		// Brilho aditivo no formato da chama (glow 22·sc + 8 no web): cai com a distância ao eixo
		// cabeça→cauda, mais forte na cabeça, e zera antes da borda do quad.
		vec2 axis = vec2(clamp(p.x, -tail_len * 0.8, 0.0), 0.0);
		float dg = length((p - axis) * vec2(1.0, 1.15));
		float halo = exp(-dg / (6.5 + 3.5 * grow)) * (0.42 + 0.2 * grow) * (1.0 - 0.65 * along);
		halo *= edge_window(UV, quad_px, 10.0);
		c.rgb += (wisp > 0.5 ? vec3(0.4, 0.45, 1.0) : vec3(1.0, 0.5, 0.15)) * halo;
		COLOR = c * fade;
	}
}
