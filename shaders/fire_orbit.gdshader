shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;
global uniform float attack_alpha; // opacidade dos golpes (Configurações)

// Giro de Fogo num quad centrado no Charmander: `orbs` cometas no raio `radius`, girando com
// `rot` (o mesmo ângulo usado no acerto). Com `ring` = 1, anel contínuo (evolução).
// Base: orbe `firearc` (js/entities/vfx.js:591) e VF.drawFireRing (js/entities/vfx-fire.js:243).

#include "res://shaders/fire_pixel.gdshaderinc"

// Pixel art (plano 2026-12-10-fogo-pixel-art): grade de arte do mundo, poses, 5 tons duros; o halo no chão virou grãos.

uniform float quad_px = 200.0;
uniform float radius = 62.0;
uniform int orbs = 3;
uniform float rot = 0.0;
uniform float ring = 0.0;
uniform float fade = 1.0;

const float TAU_F = 6.28318530718;

void vertex() {
	fp_world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 uv = fp_snap(UV);
	vec2 cell = fp_cell();
	vec2 p0 = (uv - 0.5) * quad_px;
	float now = fp_time(TIME);
	// línguas que sobem: amostra um ponto mais baixo onde o ruído é alto
	float lift_n = fire_fbm(vec2(p0.x * 0.09, p0.y * 0.07 + now * 3.2));
	vec2 p = p0 + vec2(0.0, lift_n * (ring > 0.5 ? 16.0 : 9.0));
	float r = length(p);
	float ang = atan(p.y, p.x);
	float dr = r - radius;
	float shape = 0.0;
	float along_best = 1.0;
	if (ring > 0.5) {
		float n = fire_fbm(p / 7.0 + vec2(now * 0.8, -now * 3.0)); // cartesiano: sem emenda em ±π
		float w = 3.0 + 10.0 * n * n;
		shape = 1.0 - smoothstep(w * 0.25, w, abs(dr + (n - 0.5) * 8.0));
		along_best = 0.8 - n * 0.8;
	} else {
		int count = max(orbs, 1);
		float arc = min(1.25, TAU_F / float(count) * 0.7);
		for (int i = 0; i < 12; i++) {
			if (i >= count) break;
			float head = rot + TAU_F * float(i) / float(count);
			float behind = mod(head - ang, TAU_F);
			float along = behind / arc;
			float n = fire_fbm(vec2(behind * radius / 9.0 + now * 6.0, dr / 6.0) + float(i) * 7.1);
			float w = 8.0 * pow(max(1.0 - along, 0.0), 1.1) + 0.5;
			float tail = along < 1.0 ? 1.0 - smoothstep(w * 0.25, w, abs(dr + (n - 0.5) * 7.0 * along)) : 0.0;
			tail *= 1.0 - smoothstep(0.35, 1.0, along + (n - 0.5) * 0.7);
			vec2 hp = vec2(cos(head), sin(head)) * radius;
			float dh = length(p - hp) / (11.0 + (n - 0.5) * 4.0);
			float headv = 1.0 - smoothstep(0.3, 1.0, dh);
			float s = max(tail, headv);
			if (s > shape) {
				shape = s;
				along_best = min(along, dh * 0.5);
			}
		}
	}
	float fine = fire_noise(vec2(p.x * 0.3, p.y * 0.3 + now * 9.0));
	float temp = shape * (1.2 - along_best * 1.1 - lift_n * 0.3 + (fine - 0.5) * 0.4);
	// a ponta da cauda some em vez de virar um fio vermelho-escuro
	float a = clamp(shape * 1.6, 0.0, 1.0) * (1.0 - smoothstep(0.55, 1.0, along_best));
	vec4 c = fp_fire(temp, a * fade, cell, false);
	// brilho em volta do anel: grãos soltos
	if (c.a == 0.0) {
		float halo = exp(-abs(length(p0) - radius) / 10.0) * (ring > 0.5 ? 0.3 : 0.12) * fade;
		halo *= step(length(p0), quad_px * 0.5 - 4.0);
		c = fp_glints(halo, 3.0, now, false);
	}
	COLOR = c;
	COLOR *= attack_alpha;
}
