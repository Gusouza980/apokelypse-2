shader_type canvas_item;
render_mode unshaded;

// Ar tremendo de calor sobre a lava da arena de Fogo (Ginásio de Cinnabar, plano docs/plans/2026-12-09-kanto.md, fatia
// K5f; scripts/arena_fire.gd). Um quad em z 2 (acima de quem anda, abaixo do quad do ar e dos efeitos de golpe) que
// desloca a cópia da tela com ruído onde há lava, sobre o rio e na coluna de vapor dos gêiseres. É a única leitura de tela
// da arena (uma cópia por quadro, só durante a luta); fora da máscara o quad não cobre nada.
// GL Compatibility: hint_screen_texture (como o heat_haze.gdshader dos golpes de Fogo), texelFetch e aritmética.

#include "res://shaders/scenery_common.gdshaderinc"
#include "res://shaders/gym_lava_common.gdshaderinc"

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float strength = 2.2; // deslocamento máximo em px de tela

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 p = wpos;
	float t = TIME;
	float mask = 0.0;
	if (length(p - center) < radius - 28.0) {
		float h = lv_height(p + vec2(0.0, 18.0));
		float edge;
		float ck = lv_cool(p, edge);
		if (level > 0.0 && h < level && ck <= 0.0) {
			mask = smoothstep(0.0, 0.5, level - h);
		} else if (h < 0.4) {
			mask = 0.55 * smoothstep(0.4, -0.3, h);
		}
		for (int i = 0; i < 4; i++) {
			if (i >= gy_n) {
				break;
			}
			vec4 g = gys[i];
			if (g.w < 0.0) {
				continue;
			}
			vec2 gq = p - g.xy;
			if (-gq.y > -10.0 && -gq.y < 180.0 && abs(gq.x) < 30.0 + (-gq.y) * 0.2) {
				mask = max(mask, 1.0 - g.w);
			}
		}
	}
	mask *= 1.0 + rage * 0.4;
	vec2 g = p / vec2(26.0, 14.0);
	vec2 off = vec2(sc_noise(g + vec2(0.0, t * 3.2), 2011), sc_noise(g + vec2(5.2, t * 4.1), 2012)) - 0.5;
	vec2 uv = SCREEN_UV + off * 2.0 * strength * mask * SCREEN_PIXEL_SIZE;
	COLOR = vec4(texture(screen_tex, uv).rgb, smoothstep(0.0, 0.25, mask));
}
