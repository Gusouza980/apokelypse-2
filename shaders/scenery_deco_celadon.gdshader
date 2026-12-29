shader_type canvas_item;

// Decoração do jardim de Celadon em lote (CeladonLayout; plano 2026-12-28-celadon-visual). Uma instância por peça.
// INSTANCE_CUSTOM = (célula do atlas, fase 0..1, pé x, pé y em px de mundo). TEXTURE = assets/maps/celadon.png, na grade da Zona
// Safari: 0 a 15 e 40 em diante, peças de 96 × 80 px de arte; 16 a 39, plantas baixas de 32 × 32.
// Copa, cacho e bambu balançam 1 px por passo; canteiro anda com o vento e abre para o jogador (`push`).

#include "res://shaders/scenery_common.gdshaderinc"

uniform vec2 push = vec2(1.0e6, 1.0e6);
uniform float push_radius = 40.0;

varying flat vec4 cd;
varying vec4 tint;
varying flat float wave;

void vertex() {
	cd = INSTANCE_CUSTOM;
	tint = COLOR;
	float ts = floor(TIME * 8.0) / 8.0;
	wave = sin(dot(cd.zw, vec2(0.011, 0.006)) - ts * 1.5) + 0.45 * sin(cd.z * 0.031 - ts * 2.6 + cd.y * 6.28);
}

void fragment() {
	int id = int(cd.x + 0.5);
	vec2 base = cd.zw;
	float t = floor(TIME * 8.0) / 8.0;
	vec4 c;
	float lift = 0.3;
	vec2 q;
	if (id < 16 || id > 39) {
		q = floor(UV * vec2(96.0, 80.0));
		ivec2 cell = id < 16 ? ivec2((id & 3) * 96, (id >> 2) * 80) : ivec2((id & 3) * 96, 384 + ((id - 40) >> 2) * 80);
		bool leafy = id < 9 && q.y < (id == 6 ? 54.0 : (id > 6 ? 34.0 : 38.0));
		if (leafy || (id == 10 && q.y > 24.0 && q.y < 42.0 && abs(q.x - 48.0) < 34.0)) {
			float w = sin(t * 1.1 + cd.y * 6.28 + floor(q.y / 6.0) * 0.5);
			q.x -= w > 0.55 ? 1.0 : (w < -0.75 ? -1.0 : 0.0);
		}
		c = q.x < 0.0 || q.x > 95.0 ? vec4(0.0) : texelFetch(TEXTURE, ivec2(q) + cell, 0);
		// O fio da bica corre.
		if (id == 13 && q.x > 48.0 && q.x < 51.0 && q.y > 33.0 && q.y < 45.0 && mod(q.y - floor(t * 8.0), 4.0) < 1.0) c.rgb = vec3(0.45, 0.72, 0.74);
	} else {
		q = floor(UV * 32.0);
		float h = (31.0 - q.y) / 31.0;
		bool stiff = id == 19 || id == 35 || id == 36;
		if (!stiff) {
			float soft = id < 19 || id == 28 || id == 29 || id == 39 ? 0.35 : 1.0; // moita densa quase não anda
			float off = wave * 2.0 * h * h * soft;
			vec2 away = base - push;
			float d = length(away * vec2(1.0, 1.3));
			if (d < push_radius) off += (q.x + base.x * 0.5 - 16.0 > push.x * 0.5 ? 1.0 : -1.0) * (1.0 - d / push_radius) * 8.0 * h * soft;
			q.x -= floor(off + 0.5);
		}
		c = q.x < 0.0 || q.x > 31.0 ? vec4(0.0) : texelFetch(TEXTURE, ivec2(q) + ivec2((id - 16) % 12 * 32, 320 + (id - 16) / 12 * 32), 0);
		lift = h * 0.8;
	}
	if (c.a > 0.5 && dot(wx_look, vec4(1.0)) > 0.0) {
		c.rgb = sc_weather(c.rgb, ivec2(q + floor(base / SC_PX)), lift, false, TIME);
	}
	COLOR = c * tint;
}
