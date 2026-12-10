shader_type canvas_item;

// Copas balançando ao vento (plano 2026-11-29-visual-cenario, 2.2): tronco ancorado, curva S orgânica na
// copa, balanço contínuo dentro de PAD = 3 e amostragem pixel-art sub-texel nítida via fwidth em alfa
// pré-multiplicado (sem escadinhas horizontais nem halo). Brilho contínuo nas folhas claras quando a rajada
// passa e suporte a clima (sc_weather) e sombras de nuvem (sc_cloud). Compatível com GL Compatibility.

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
	ivec2 its = textureSize(TEXTURE, 0);
	vec2 ts = vec2(its);
	vec2 tree_cell = floor(origin * 0.125 + 0.5);
	float ph = sc_hash(ivec2(tree_cell), 71) * 6.2832;
	float t = TIME;

	float h = clamp(1.0 - UV.y, 0.0, 1.0); // 0 no pé, 1 no topo
	float bend = smoothstep(0.26, 0.96, h);
	bend = bend * bend * (3.0 - 2.0 * bend);

	float g = sc_gust(origin, t);
	float breeze = sin(t * 0.95 + ph + origin.x * 0.0045) + 0.22 * sin(t * 1.7 + ph * 1.37);
	float gust_push = (g - 0.35) * 0.75;
	float sway_scale = clamp(sway_px / 1.6, 0.0, 1.5);
	float branch_flex = sin(t * 2.1 + ph + UV.y * 4.5 + UV.x * 3.5) * 0.14 * bend * (0.45 + 0.55 * g) * sway_scale;
	float off_x = clamp((breeze * 0.65 + gust_push) * sway_px * bend + branch_flex, -2.35, 2.35);
	float off_y = abs(off_x) * 0.10 + sin(t * 1.35 + ph + UV.x * 3.2) * 0.16 * bend * sway_scale;

	vec2 src_px = UV * ts - vec2(off_x, off_y);
	// Derivadas em fluxo uniforme antes de desvios condicionais (GL Compatibility).
	vec2 fw = max(fwidth(src_px), vec2(0.001));
	vec2 p0 = floor(src_px - 0.5);
	vec2 f = clamp((fract(src_px - 0.5) - 0.5) / fw + 0.5, 0.0, 1.0);

	ivec2 ip0 = ivec2(p0);
	ivec2 ip10 = ip0 + ivec2(1, 0);
	ivec2 ip01 = ip0 + ivec2(0, 1);
	ivec2 ip11 = ip0 + ivec2(1, 1);
	vec4 c00 = vec4(0.0);
	if (ip0.x >= 0 && ip0.y >= 0 && ip0.x < its.x && ip0.y < its.y) {
		vec4 s00 = texelFetch(TEXTURE, ip0, 0);
		c00 = vec4(s00.rgb * s00.a, s00.a);
	}
	vec4 c10 = vec4(0.0);
	if (ip10.x >= 0 && ip10.y >= 0 && ip10.x < its.x && ip10.y < its.y) {
		vec4 s10 = texelFetch(TEXTURE, ip10, 0);
		c10 = vec4(s10.rgb * s10.a, s10.a);
	}
	vec4 c01 = vec4(0.0);
	if (ip01.x >= 0 && ip01.y >= 0 && ip01.x < its.x && ip01.y < its.y) {
		vec4 s01 = texelFetch(TEXTURE, ip01, 0);
		c01 = vec4(s01.rgb * s01.a, s01.a);
	}
	vec4 c11 = vec4(0.0);
	if (ip11.x >= 0 && ip11.y >= 0 && ip11.x < its.x && ip11.y < its.y) {
		vec4 s11 = texelFetch(TEXTURE, ip11, 0);
		c11 = vec4(s11.rgb * s11.a, s11.a);
	}

	vec4 pm = mix(mix(c00, c10, f.x), mix(c01, c11, f.x), f.y);
	vec4 c = vec4(0.0);
	if (pm.a > 0.001) {
		c.rgb = pm.rgb / pm.a;
		c.a = pm.a;
	}

	ivec2 src_i = ivec2(clamp(floor(src_px), vec2(0.0), ts - 1.0));
	// Reflexo contínuo suave nas folhas claras quando a rajada passa.
	if (c.a > 0.001 && g > 0.45 && c.g > 0.54) {
		float gust_k = smoothstep(0.45, 0.88, g);
		float leaf_k = smoothstep(0.54, 0.72, c.g);
		float shimmer_n = sc_noise(vec2(src_i) * 0.35 + vec2(-t * 2.2, t * 0.85) + vec2(ph), 73);
		float shimmer = smoothstep(0.48, 0.86, shimmer_n) * gust_k * leaf_k;
		vec3 highlight = (c.r > 0.55 && c.b > 0.55) ? vec3(1.0, 0.98, 0.92) : vec3(0.78, 0.94, 0.56);
		c.rgb = mix(c.rgb, max(c.rgb, highlight), shimmer * 0.45);
	}

	// Clima (neve no alto da copa, folhas secas, poeira, folhas molhadas), preso à árvore e não ao balanço.
	if (c.a > 0.001 && dot(wx_look, vec4(1.0)) > 0.0) {
		float lift = 0.0;
		if (wx_look.x > 0.0) {
			// Topo exposto: pixel com céu 1 ou 2 px acima pega a neve primeiro (o chapéu de neve da copa).
			float up1 = src_i.y >= 1 ? texelFetch(TEXTURE, src_i + ivec2(0, -1), 0).a : 0.0;
			float up2 = src_i.y >= 2 ? texelFetch(TEXTURE, src_i + ivec2(0, -2), 0).a : 0.0;
			lift = up1 < 0.5 ? 1.0 : (up2 < 0.5 ? 0.7 : -0.6);
		}
		ivec2 origin_ap = ivec2(floor(origin / SC_PX + 0.5));
		c.rgb = sc_weather(c.rgb, src_i + origin_ap, lift, false, t);
	}

	ivec2 ap = ivec2(floor(wpos / SC_PX));
	if (sc_cloud(wpos, t) > sc_bayer(ap + ivec2(2, 1))) {
		c.rgb *= vec3(0.82, 0.86, 0.95);
	}
	COLOR = c * tint;
}
