shader_type canvas_item;

// Copas balançando ao vento (plano 2026-11-29-visual-cenario, 2.2). Cada linha da textura anda
// um número inteiro de pixels de arte: mais no topo, nada no tronco, então a pixel art não borra.
// Fase pela posição da árvore; a rajada é a mesma do chão (sc_gust). Nuvens escurecem a copa.

#include "res://shaders/scenery_common.gdshaderinc"

uniform float sway_px = 1.6; // deslocamento máximo no topo, em px de arte

varying vec2 origin;
varying vec2 wpos;
varying vec4 tint;

void vertex() {
	origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	tint = COLOR;
}

void fragment() {
	vec2 ts = vec2(textureSize(TEXTURE, 0));
	vec2 tp = floor(UV * ts);
	float h = 1.0 - (tp.y + 0.5) / ts.y; // 0 no pé, 1 no topo
	float bend = smoothstep(0.3, 1.0, h);
	float ph = sc_hash(ivec2(origin), 71) * 6.2832;
	float t = TIME;
	float s = sin(t * 1.3 + ph) * 0.55 + sin(t * 2.1 + ph * 1.7) * 0.2;
	float g = sc_gust(origin, t);
	float off = round((s + g * 1.4) * sway_px * bend * bend);
	vec2 src = vec2(tp.x - off, tp.y);
	vec4 c = vec4(0.0);
	if (src.x >= 0.0 && src.x < ts.x) {
		c = texture(TEXTURE, (src + 0.5) / ts);
	}
	// Folhas claras cintilam quando a rajada passa.
	if (c.a > 0.5 && c.g > 0.6 && g > 0.55 && sc_hash(ivec2(src), int(t * 6.0)) < 0.25) {
		c.rgb = mix(c.rgb, vec3(0.75, 0.92, 0.55), 0.5);
	}
	// Clima (neve no alto da copa, folhas secas, poeira, folhas molhadas), preso à árvore e não ao balanço.
	if (c.a > 0.5 && dot(wx_look, vec4(1.0)) > 0.0) {
		float lift = 0.0;
		if (wx_look.x > 0.0) {
			// Topo exposto: pixel com céu 1 ou 2 px acima pega a neve primeiro (o chapéu de neve da copa).
			float up1 = src.y >= 1.0 ? texture(TEXTURE, (src + vec2(0.0, -1.0) + 0.5) / ts).a : 0.0;
			float up2 = src.y >= 2.0 ? texture(TEXTURE, (src + vec2(0.0, -2.0) + 0.5) / ts).a : 0.0;
			lift = up1 < 0.5 ? 1.0 : (up2 < 0.5 ? 0.7 : -0.6);
		}
		c.rgb = sc_weather(c.rgb, ivec2(src) + ivec2(origin / SC_PX), lift, false, t);
	}
	ivec2 ap = ivec2(floor(wpos / SC_PX));
	if (sc_cloud(wpos, t) > sc_bayer(ap + ivec2(2, 1))) {
		c.rgb *= vec3(0.82, 0.86, 0.95);
	}
	COLOR = c * tint;
}
