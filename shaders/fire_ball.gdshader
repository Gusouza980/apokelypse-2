shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;
global uniform float attack_alpha; // opacidade dos golpes (Configurações)

// Bola de fogo da Brasa num quad. UV.x cresce na direção do voo; a cabeça fica em HEAD_X.
// Base: drawEmber em js/entities/vfx-fire.js:146 (cauda de discos, núcleo branco com k > 0,45).

#include "res://shaders/fire_pixel.gdshaderinc"
#include "res://shaders/skin_tint.gdshaderinc"

uniform vec2 quad_px = vec2(96.0, 48.0); // tamanho do quad em px (sem escala)
// Uma instância por brasa no lote do ShotSystem (plano 2026-12-09-fogo-no-sistema-comum). Parâmetros na cor da
// instância: r = k do web (0..1 conforme a distância voada), g = seed, a = fade. Paleta em INSTANCE_CUSTOM.x:
// 0 = fogo, 1 = fogo-fátuo (azul-violeta, brasas do fantasma).
varying float v_wisp;
varying float v_skin; // INSTANCE_CUSTOM.y: skin do jogador (0 nenhuma, 1 ou 2; skin_tint.gdshaderinc)

const float HEAD_X = 0.7;

void vertex() {
	v_wisp = INSTANCE_CUSTOM.x;
	v_skin = INSTANCE_CUSTOM.y;
	fp_world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

// Pixel art (plano 2026-12-10-fogo-pixel-art): a bola é um sprite de poucas poses na grade de arte, cabeça cheia e
// cauda que se desfaz em pixels soltos; o halo aditivo virou grãos em volta da cabeça.
void fragment() {
	vec2 uv = fp_snap(UV);
	vec2 cell = fp_cell();
	bool wisp = v_wisp > 0.5;
	float grow = COLOR.r;
	float seed = COLOR.g;
	float fade = COLOR.a;
	vec2 p = (uv - vec2(HEAD_X, 0.5)) * quad_px;
	float t = fp_time(TIME) + seed * 17.0;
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
	float a = clamp(body * 1.5, 0.0, 1.0) * fade;
	vec4 c = fp_fire(temp, a, cell, wisp);
	// Brilho (glow 22·sc + 8 no web) em grãos soltos em volta da cabeça e ao longo da cauda.
	if (c.a == 0.0) {
		vec2 axis = vec2(clamp(p.x, -tail_len * 0.8, 0.0), 0.0);
		float dg = length((p - axis) * vec2(1.0, 1.15));
		float halo = (1.0 - smoothstep(4.0, 12.0 + 5.0 * grow, dg)) * (0.35 + 0.2 * grow) * (1.0 - 0.6 * along);
		vec2 e = min(uv, 1.0 - uv) * quad_px;
		halo *= step(4.0, min(e.x, e.y)) * fade;
		c = fp_glints(halo, seed * 13.0, t, wisp);
	}
	if (v_skin > 0.5 && c.a > 0.0) {
		c.rgb = skin_tint(c.rgb / c.a, v_skin) * c.a; // alfa pré-multiplicado
	}
	COLOR = c;
	COLOR *= attack_alpha;
}
