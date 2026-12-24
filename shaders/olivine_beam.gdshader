shader_type canvas_item;
render_mode blend_add, unshaded;

// Luz do farol (plano 2026-12-24-johto, J9; OlivineBeamView monta um quad por trecho). Três faixas de claridade com a beira pontilhada,
// na grade de 2 px do mundo; o pó suspenso corre devagar no rumo da luz. UV.x: px ao longo; UV.y: px do meio; COLOR: r = nível / 4,
// g = meia largura / 64, a = força. Nada pisca: só o pó anda.

#include "res://shaders/scenery_common.gdshaderinc"

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 snap = (floor(wpos / SC_PX) + 0.5) * SC_PX - wpos;
	vec2 gx = dFdx(UV) / dFdx(wpos.x), gy = dFdy(UV) / dFdy(wpos.y);
	vec2 q = UV + gx * snap.x + gy * snap.y;
	float b = sc_bayer(ivec2(floor(wpos / SC_PX)));
	float lv = floor(COLOR.r * 4.0 + 0.5);
	float hf = COLOR.g * 64.0;
	float u = abs(q.y) / hf;
	if (u > 1.0) discard;
	bool raw = lv < 0.5;
	float band = floor(clamp((1.08 - u) * 3.6 + (b - 0.5) * 0.9, 0.0, 3.0)) / 3.0;
	float t = floor(TIME * 12.0) / 12.0;
	vec3 tint = raw ? vec3(0.74, 0.84, 0.92) : mix(vec3(1.0, 0.74, 0.30), vec3(1.0, 0.86, 0.52), (lv - 1.0) * 0.5);
	float k = raw ? 0.10 + band * 0.20 : 0.12 + band * (0.28 + lv * 0.07);
	// Pó na luz: riscos curtos que correm para a frente.
	ivec2 cell = ivec2(int(floor((q.x - t * (raw ? 46.0 : 110.0)) / 14.0)), int(floor(q.y / 4.0)));
	float dust = sc_hash(cell, raw ? 2611 : 2612);
	if (dust > (raw ? 0.955 : 0.90 - lv * 0.02) && u < 0.86) k += raw ? 0.14 : 0.24;
	// Fio da borda da luz concentrada: diz onde ela queima.
	if (!raw && u > 0.86) k += 0.20;
	k *= floor(clamp(COLOR.a * 5.0 + (b - 0.5) * 0.9, 0.0, 5.0)) / 5.0;
	COLOR = vec4(tint * k, 1.0);
}
