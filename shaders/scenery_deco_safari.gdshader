shader_type canvas_item;

// Decoração da Zona Safari em lote (SafariLayout; plano 2026-12-22-kanto-mapas-secretos, S2v). Uma instância por peça.
// INSTANCE_CUSTOM = (célula do atlas, fase 0..1, pé x, pé y em px de mundo). TEXTURE = assets/maps/safari.png: as células 0 a
// 15 são peças de 96 × 80 px de arte; 16 a 39, capim de 32 × 32 (duas linhas a partir de y = 320); 40 em diante, peças de novo
// (y = 384). Célula + 100: capim da savana tingido de verde, na beira dos lagos.
// O vento anda em ondas pelo capinzal e desloca cada linha por pixels inteiros, em passos. Perto do jogador (`push`) as
// lâminas abrem para os lados, e o capim escurece e perde cor: o corpo dele se destaca do dourado.

#include "res://shaders/scenery_common.gdshaderinc"

uniform vec2 push = vec2(1.0e6, 1.0e6);
uniform float push_radius = 40.0;

varying flat vec4 cd;
varying vec4 tint;
varying flat float wave; // onda do vento no pé da touceira
varying flat float cell;
varying flat float calm; // 1 junto do jogador, 0 longe
varying flat vec3 hue; // o capinzal muda de tom em manchas largas

void vertex() {
	cd = INSTANCE_CUSTOM;
	tint = COLOR;
	cell = mod(cd.x, 100.0);
	float ts = floor(TIME * 8.0) / 8.0;
	wave = sin(dot(cd.zw, vec2(0.011, 0.006)) - ts * 1.7) + 0.45 * sin(cd.z * 0.031 - ts * 2.9 + cd.y * 6.28);
	float patchy = sc_noise(cd.zw / 210.0, 5210) + (cd.y - 0.5) * 0.24;
	calm = clamp(1.2 - length((cd.zw - push - vec2(0.0, 10.0)) * vec2(1.0, 1.25)) / 88.0, 0.0, 1.0);
	hue = cd.x > 99.0 ? vec3(0.62, 0.86, 0.56) : cell > 27.5 ? vec3(1.0) : patchy > 0.62 ? vec3(0.86, 0.90, 0.74) : (patchy > 0.40 ? vec3(1.0) : vec3(1.03, 0.90, 0.74));
}

void fragment() {
	int id = int(cell + 0.5);
	vec2 base = cd.zw;
	float t = floor(TIME * 8.0) / 8.0;
	vec4 c;
	float lift;
	vec2 q;
	if (id < 16 || id > 39) {
		q = floor(UV * vec2(96.0, 80.0));
		// Só a copa balança (acácias e moita), 1 px por passo, em duas faixas desencontradas.
		if ((id < 3 || id == 5 || (id > 39 && id < 43)) && q.y < 36.0) {
			float w = sin(t * 1.1 + cd.y * 6.28 + floor(q.y / 6.0) * 0.5);
			q.x -= w > 0.55 ? 1.0 : (w < -0.75 ? -1.0 : 0.0);
		}
		c = q.x < 0.0 || q.x > 95.0 ? vec4(0.0) : texelFetch(TEXTURE, ivec2(q) + (id < 16 ? ivec2((id & 3) * 96, (id >> 2) * 80) : ivec2((id & 3) * 96, 384 + ((id - 40) >> 2) * 80)), 0);
		lift = 0.3;
	} else {
		q = floor(UV * 32.0);
		float h = (31.0 - q.y) / 31.0;
		float off = wave * 2.2 * h * h;
		vec2 away = base - push;
		float d = length(away * vec2(1.0, 1.3));
		if (d < push_radius) off += (q.x + base.x * 0.5 - 16.0 > push.x * 0.5 ? 1.0 : -1.0) * (1.0 - d / push_radius) * 9.0 * h;
		q.x -= floor(off + 0.5);
		c = q.x < 0.0 || q.x > 31.0 ? vec4(0.0) : texelFetch(TEXTURE, ivec2(q) + ivec2((id - 16) % 12 * 32, 320 + (id - 16) / 12 * 32), 0);
		// A crista da onda pega o sol raso.
		if (h > 0.4 && wave > 0.95 && calm < 0.5) c.rgb *= vec3(1.16, 1.12, 1.0);
		c.rgb *= hue;
		if (calm > sc_bayer(ivec2(q + floor(base / SC_PX)))) c.rgb = mix(vec3(dot(c.rgb, vec3(0.3, 0.55, 0.15))), c.rgb, 0.80) * vec3(0.70, 0.68, 0.66);
		lift = h * 0.8;
	}
	if (c.a > 0.5 && dot(wx_look, vec4(1.0)) > 0.0) {
		c.rgb = sc_weather(c.rgb, ivec2(q + floor(base / SC_PX)), lift, false, TIME);
	}
	COLOR = c * tint;
}
