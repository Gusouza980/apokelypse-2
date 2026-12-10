shader_type canvas_item;

// O Zapdos da entrada (roteiro "Zapdos — A Carga do Raio", plano docs/plans/2026-12-11-correcoes-2.md,
// item 4). Só o quadro real da folha (assets/pokemon/145), decidido texel a texel, sem degradê:
// - mode 0: as cores do sprite (white = 1 pinta o corpo inteiro de branco no quadro do clarão);
// - mode 1: a silhueta feita da própria descarga: só o contorno, texels brancos e amarelos que trocam a
//   cada passo, com falhas (`holes`) que somem até o contorno fechar;
// - mode 2: o contorno se solidifica em penas amarelas: o miolo enche texel a texel (`fill`), amarelo nas
//   partes claras do sprite e cobre nas escuras;
// - mode 3: rastro (afterimage) chapado em amarelo, em xadrez (dither de 50%) quando `dither` = 1.
// GL Compatibility.

uniform vec4 frame_rect = vec4(0.0, 0.0, 1.0, 1.0); // UV do quadro na folha (x, y, w, h)
uniform int mode = 0;
uniform float fill = 0.0;
uniform float holes = 0.0;
uniform float seed_step = 0.0;
uniform float dither = 0.0;
uniform float white = 0.0;
uniform vec4 c_white : source_color = vec4(0.910, 0.957, 1.0, 1.0);
uniform vec4 c_yellow : source_color = vec4(1.0, 0.882, 0.302, 1.0);
uniform vec4 c_copper : source_color = vec4(0.753, 0.478, 0.243, 1.0);

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

// 1 dentro do quadro da folha, 0 fora (o vizinho de fora do quadro conta como vazio)
float in_frame(vec2 uv) {
	vec2 lo = frame_rect.xy;
	vec2 hi = frame_rect.xy + frame_rect.zw;
	return (uv.x < lo.x || uv.y < lo.y || uv.x > hi.x || uv.y > hi.y) ? 0.0 : 1.0;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (c.a < 0.5) {
		discard;
	}
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec2 texel = floor(UV / px);
	vec4 col = c;
	if (mode == 0) {
		col = white > 0.5 ? c_white : c;
	} else {
		float lum = dot(c.rgb, vec3(0.3, 0.59, 0.11));
		vec4 flat_col = lum > 0.42 ? c_yellow : c_copper;
		if (mode == 3) {
			col = flat_col;
			if (dither > 0.5 && mod(texel.x + texel.y, 2.0) < 0.5) {
				discard;
			}
		} else {
			vec2 ux = vec2(px.x, 0.0);
			vec2 uy = vec2(0.0, px.y);
			float n = texture(TEXTURE, UV + ux).a * in_frame(UV + ux);
			n = min(n, texture(TEXTURE, UV - ux).a * in_frame(UV - ux));
			n = min(n, texture(TEXTURE, UV + uy).a * in_frame(UV + uy));
			n = min(n, texture(TEXTURE, UV - uy).a * in_frame(UV - uy));
			bool edge = n < 0.5;
			if (edge) {
				if (hash(texel + seed_step * 1.37) < holes) {
					discard;
				}
				col = hash(texel * 0.7 + seed_step * 2.11) < 0.5 ? c_white : c_yellow;
			} else if (mode == 2 && hash(texel * 1.31 + 0.5) < fill) {
				col = flat_col;
			} else {
				discard;
			}
		}
	}
	COLOR = vec4(col.rgb, 1.0);
}
