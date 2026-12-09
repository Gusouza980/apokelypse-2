// Lava da arena de Fogo (Ginásio de Cinnabar, plano docs/plans/2026-12-09-kanto.md, fatia K5f; scripts/arena_fire.gd).
// Comum aos três shaders da arena (chão, ar e calor). A altura da lava é a mesma conta do script: um texel por tile da
// ArenaGrid (R = (h + 1) × 28 em 8 bits, G = tipo do tile), mistura bilinear das alturas dos 4 tiles em volta do ponto;
// fora da grade, o teto. É lava onde a altura fica abaixo de `level`, fora das crostas esfriadas pelos gêiseres (cools).
// GL Compatibility: texelFetch e aritmética.

uniform sampler2D lava_map : filter_nearest, repeat_disable;
uniform vec2 grid_origin = vec2(0.0);
uniform ivec2 grid_size = ivec2(1, 1);
uniform vec2 center = vec2(0.0);
uniform float radius = 416.0;
uniform float level = 0.0;
uniform float cap_h = 7.0;
uniform float rage = 0.0;
// Crostas esfriadas (x, y, raio, 0..1 do tempo que falta) e gêiseres (x, y, aviso 0..1, vapor 0..1 ou < 0).
uniform vec4 cools[4];
uniform vec4 gys[4];
uniform int gy_n = 0;

const float LV_TILE = 32.0;
const float LV_STEP = 28.0;
const int LK_FLOOR = 0;
const int LK_RIVER = 1;
const int LK_BRIDGE = 2;
const int LK_ISLE = 3;
const int LK_PIECE = 4;
const int LK_GEYSER = 5;

float lv_tile_h(ivec2 t) {
	if (t.x < 0 || t.y < 0 || t.x >= grid_size.x || t.y >= grid_size.y) {
		return cap_h;
	}
	return floor(texelFetch(lava_map, t, 0).r * 255.0 + 0.5) / LV_STEP - 1.0;
}

int lv_kind(ivec2 t) {
	if (t.x < 0 || t.y < 0 || t.x >= grid_size.x || t.y >= grid_size.y) {
		return LK_PIECE;
	}
	return int(texelFetch(lava_map, t, 0).g * 255.0 + 0.5);
}

ivec2 lv_tile(vec2 p) {
	return ivec2(floor((p - grid_origin) / LV_TILE));
}

float lv_height(vec2 p) {
	vec2 u = (p - grid_origin) / LV_TILE - 0.5;
	vec2 i = floor(u);
	vec2 f = u - i;
	ivec2 q = ivec2(i);
	float a = lv_tile_h(q);
	float b = lv_tile_h(q + ivec2(1, 0));
	float c = lv_tile_h(q + ivec2(0, 1));
	float d = lv_tile_h(q + ivec2(1, 1));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

// O mais forte (0..1) das crostas esfriadas que cobrem o ponto, e a distância até a borda dela (px).
float lv_cool(vec2 p, out float edge) {
	float k = 0.0;
	edge = 1.0e6;
	for (int i = 0; i < 4; i++) {
		vec4 c = cools[i];
		if (c.w <= 0.0) {
			continue;
		}
		float dd = length(p - c.xy);
		if (dd < c.z) {
			k = max(k, c.w);
			edge = min(edge, c.z - dd);
		}
	}
	return k;
}
