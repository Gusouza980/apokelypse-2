shader_type canvas_item;

// O corpo do Moltres na luta final da Estrada Vitória (S4g): o relief_actor de sempre com a paleta dele trocada na hora, no
// próprio sprite (nada por cima que possa ficar um quadro atrás). `mode`: 0 normal; 1 asas apagadas (Exposto): penas em
// carvão com brasas soltas, que reacendem do peito para as pontas conforme `relight` vai a 1; 2 renascido: corpo branco e
// fogo violeta, que tremula. As classes são as cores da folha assets/pokemon/146.
#include "res://shaders/relief_depth.gdshaderinc"
uniform sampler2D field : filter_nearest, repeat_disable;
uniform vec2 pivot;
uniform bool above = false;
uniform float behind = 0.0;
uniform bool rim = false;
uniform bool meadow = false;
uniform int mode = 0;
uniform bool reborn = false; // o que reacende já volta violeta
uniform float relight = 0.0;
uniform float frame = 0.0;
varying vec2 world;
varying float feet_y;
varying vec4 v_tint; // cor do vértice: o clarão do golpe recebido
varying float feet_x;

void vertex() {
	v_tint = COLOR;
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	feet_y = (MODEL_MATRIX * vec4(pivot, 0.0, 1.0)).y;
	feet_x = (MODEL_MATRIX * vec4(pivot, 0.0, 1.0)).x;
}

float h(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	if (mode > 0) {
		vec2 px = floor(UV / TEXTURE_PIXEL_SIZE);
		vec4 t = texelFetch(TEXTURE, ivec2(px), 0);
		vec3 c = t.rgb;
		// 0 contorno, 1 vermelho-escuro, 2 vermelho, 3 rosa, 4 ouro, 5 amarelo, 6 miúdos (bico, pés, olho)
		int k = 6;
		if (c.r < 0.1) { k = 0; }
		else if (c.g < 0.1) { k = 1; }
		else if (c.g < 0.35 && c.b < 0.1) { k = 2; }
		else if (c.b > 0.3 && c.g < 0.6) { k = 3; }
		else if (c.b < 0.1 && c.g > 0.85) { k = 5; }
		else if (c.b < 0.1 && c.g > 0.6) { k = 4; }
		bool dark = false;
		bool edge = false;
		if (mode == 1) {
			float far = clamp(length((world - vec2(feet_x, feet_y - 40.0)) * vec2(1.0, 0.8)) / 190.0, 0.0, 1.0);
			dark = relight <= 0.0 || far > relight * 1.15 - 0.05;
			edge = relight > 0.0 && dark && far < relight * 1.15 + 0.05;
		}
		if (dark) {
			const vec3 OUT[7] = vec3[7](vec3(0.03, 0.02, 0.04), vec3(0.24, 0.20, 0.27), vec3(0.37, 0.32, 0.39), vec3(0.52, 0.47, 0.53),
					vec3(0.54, 0.49, 0.53), vec3(0.76, 0.72, 0.74), vec3(0.50, 0.42, 0.40));
			c = OUT[k];
			if ((k == 1 || k == 3) && h(px + floor(frame / 3.0) * 7.0) < 0.045) {
				c = vec3(0.93, 0.36, 0.14); // brasa que ainda respira
			}
			if (k == 0 && (texelFetch(TEXTURE, ivec2(px) + ivec2(1, 0), 0).a < 0.5 || texelFetch(TEXTURE, ivec2(px) - ivec2(1, 0), 0).a < 0.5
					|| texelFetch(TEXTURE, ivec2(px) + ivec2(0, 1), 0).a < 0.5 || texelFetch(TEXTURE, ivec2(px) - ivec2(0, 1), 0).a < 0.5)) {
				c = vec3(0.80, 0.77, 0.80); // fio de cinza na silhueta: o carvão não some no basalto
			}
			if (edge && k > 0) {
				c = vec3(1.0, 0.95, 0.70); // a frente que reacende
			}
		} else if (mode == 2 || reborn) {
			const vec3 VIOLET[7] = vec3[7](vec3(0.09, 0.02, 0.16), vec3(0.30, 0.06, 0.52), vec3(0.55, 0.16, 0.90), vec3(0.88, 0.60, 1.0),
					vec3(0.98, 0.80, 0.62), vec3(1.0, 0.98, 0.84), vec3(0.95, 0.60, 0.86));
			c = VIOLET[k];
			if (k == 2 && h(vec2(px.x, px.y + frame)) < 0.16) {
				c = vec3(0.88, 0.60, 1.0);
			}
		}
		COLOR = vec4(c, t.a) * v_tint;
	}
	bool covered = !above && COLOR.a > 0.0 && relief_cover(field, world, feet_y) > 0.5;
	if (covered) {
		COLOR.rgb = mix(COLOR.rgb, vec3(0.62, 0.82, 1.0), 0.35);
		COLOR.a *= rim ? 0.62 : behind;
	}
}
