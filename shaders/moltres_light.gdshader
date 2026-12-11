shader_type canvas_item;
render_mode blend_add, unshaded;

// Luz do Estádio das Cinzas em pixel art (plano 2026-12-04-moltres-ultima-volta-da-chama, revisão pixel
// art), no lugar das texturas de brilho borrado: como a luz dos golpes (fx_glow.gdshader), é somada à
// cena em 4 degraus com pontilhado Bayer entre eles, na grade de arte do mundo (2 px), sem degradê.
// Cada quad vem de draw_primitive (moltres_stadium.gd, _light e _ring): a cor do vértice é a tinta e o
// alfa a força (luz) ou a espessura relativa (anel); a faixa do UV.x escolhe a forma:
//   0..1 luz redonda (elipse do quad, cai do centro para a borda)
//   2..3 anel (onda de choque: fio cheio na beirada, rastro pontilhado para dentro)
//   4..5 meio anel (só a metade de baixo: a onda rente ao chão, vista de cima)
// GL Compatibility.

#include "res://shaders/fire_pixel.gdshaderinc"

varying vec4 tint;
varying flat float kind;

void vertex() {
	fp_world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	tint = COLOR;
	kind = floor(UV.x * 0.5 + 0.25);
	UV.x -= kind * 2.0;
}

void fragment() {
	vec2 uv = fp_snap(UV);
	vec2 cell = fp_cell();
	vec2 q = (uv - 0.5) * 2.0;
	float r = length(q);
	float v = 0.0;
	if (kind < 0.5) {
		v = tint.a * pow(max(1.0 - r, 0.0), 1.3);
	} else if (r <= 1.0 && (kind < 1.5 || q.y > 0.04)) {
		float w = max(tint.a, 0.002);
		float inner = (1.0 - r) / w; // 0 na beirada de fora, 1 onde o fio acaba
		v = inner < 1.0 ? 1.0 : max(0.0, 0.6 - (inner - 1.0) * 0.5);
	}
	v = floor(clamp(v, 0.0, 1.0) * 4.0 + fp_bayer(cell)) / 4.0;
	if (v <= 0.0) {
		discard;
	}
	COLOR = vec4(tint.rgb * v, 1.0);
}
