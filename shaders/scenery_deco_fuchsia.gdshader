shader_type canvas_item;

// Decoração do aldeia de Fuchsia em lote (FuchsiaLayout; plano 2026-12-28-fuchsia-visual). Uma instância por peça.
// INSTANCE_CUSTOM = (célula do atlas, fase 0..1, pé x, pé y em px de mundo). TEXTURE = assets/maps/fuchsia.png, na grade da Zona
// Safari: 0 a 15 e 40 em diante, peças de 96 × 80 px de arte; 16 a 39, plantas baixas de 32 × 32.
// Copa e barba-de-velho balançam 1 px por passo, o estandarte ondula, o papel aceso treme; capim e junco andam com o vento e abrem
// para o jogador (`push`). O musgo não anda: afunda 1 px quando pisam nele.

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
		if (id < 4 && q.y < 44.0) {
			float w = sin(t * 1.0 + cd.y * 6.28 + floor(q.y / 6.0) * 0.5);
			q.x -= w > 0.55 ? 1.0 : (w < -0.75 ? -1.0 : 0.0);
		} else if (id == 12 && q.y > 6.0 && q.y < 48.0 && mod(q.x - 8.0, 40.0) > 14.0) {
			q.x -= floor(sin(q.y * 0.22 - t * 3.0 + cd.y * 6.28) * 0.9 + 0.5); // o pano ondula, a vara não
		}
		c = q.x < 0.0 || q.x > 95.0 ? vec4(0.0) : texelFetch(TEXTURE, ivec2(q) + cell, 0);
		// Papel aceso: a chama treme.
		if (id > 3 && c.a > 0.95 && c.r > 0.9 && c.g > 0.7 && c.b < 0.75) c.rgb *= 0.93 + 0.07 * floor(sc_noise(vec2(cd.y * 90.0, t * 1.3), 7501) * 3.0);
	} else {
		q = floor(UV * 32.0);
		float h = (31.0 - q.y) / 31.0;
		bool stiff = id < 20 || (id > 29 && id < 34) || id > 36;
		if (!stiff) {
			float soft = id == 28 || id == 29 ? 0.35 : 1.0; // o espinheiro quase não anda
			float off = wave * 2.0 * h * h * soft;
			vec2 away = base - push;
			float d = length(away * vec2(1.0, 1.3));
			if (d < push_radius) off += (q.x + base.x * 0.5 - 16.0 > push.x * 0.5 ? 1.0 : -1.0) * (1.0 - d / push_radius) * 8.0 * h * soft;
			q.x -= floor(off + 0.5);
		} else if (id < 20 && length((base - vec2(0.0, 10.0) - push) * vec2(1.0, 1.4)) < 20.0 && q.y < 28.0) {
			q.y -= 1.0;
		}
		c = q.x < 0.0 || q.x > 31.0 ? vec4(0.0) : texelFetch(TEXTURE, ivec2(q) + ivec2((id - 16) % 12 * 32, 320 + (id - 16) / 12 * 32), 0);
		lift = h * 0.8;
	}
	if (c.a > 0.5 && dot(wx_look, vec4(1.0)) > 0.0) {
		c.rgb = sc_weather(c.rgb, ivec2(q + floor(base / SC_PX)), lift, false, TIME);
	}
	COLOR = c * tint;
}
