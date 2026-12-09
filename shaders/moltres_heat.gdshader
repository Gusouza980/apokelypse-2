shader_type canvas_item;

// Distorção de calor sobre a pira em erupção (plano 2026-12-04-moltres-ultima-volta-da-chama): um
// quad que lê a tela já desenhada e a desloca por ruído que sobe. Uma única cópia de tela, só
// enquanto `strength` > 0 (o nó fica escondido no resto do tempo). GL Compatibility.

#include "res://shaders/fire_common.gdshaderinc"

uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
uniform float strength = 0.0;

void fragment() {
	vec2 uv = UV;
	float fall = smoothstep(0.0, 0.3, uv.x) * smoothstep(1.0, 0.7, uv.x) * smoothstep(0.0, 0.35, uv.y) * smoothstep(1.0, 0.75, uv.y);
	vec2 off = vec2(fire_noise(uv * vec2(5.0, 9.0) + vec2(0.0, TIME * 3.4)) - 0.5,
		fire_noise(uv * vec2(6.0, 8.0) - vec2(0.0, TIME * 2.7)) - 0.5);
	COLOR = texture(screen, SCREEN_UV + off * strength * fall * 0.018);
}
