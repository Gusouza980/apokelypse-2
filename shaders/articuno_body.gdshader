shader_type canvas_item;

// O Articuno da entrada (roteiro "Articuno — O Gelo que Respira", plano
// docs/plans/2026-12-11-articuno-pixel-art.md). Só o quadro real da folha (assets/pokemon/144), decidido
// texel a texel, sem degradê:
// - mode 0: as cores do sprite (white = 1 pinta o corpo inteiro de branco no quadro do clarão);
// - mode 1: congelado: a luminância do quadro em 4 tons de gelo (#33476a, #3f7ea6, #6fa9cc, #dcecf6),
//   geada em xadrez por cima e um contorno de 1 px de arte em branco gelado;
// - mode 2: degelo: a cor volta a partir do peito (`chest`, em texels do quadro), com a frente em Bayer
//   4 × 4; `thaw` vai de 0 a 1 em degraus (o script dá 6);
// - mode 3: a sombra azul dentro do gelo da cachoeira (2 tons de gelo fundo, sem contorno).
// GL Compatibility.

uniform vec4 frame_rect = vec4(0.0, 0.0, 1.0, 1.0); // UV do quadro na folha (x, y, w, h)
uniform int mode = 0;
uniform float thaw = 0.0;
uniform vec2 chest = vec2(44.0, 38.0);
uniform float reach = 40.0; // texels do peito até a ponta mais distante do corpo
uniform float white = 0.0;
uniform vec3 tint = vec3(1.0);
uniform vec4 c_shade0 : source_color = vec4(0.165, 0.333, 0.471, 1.0);  // #2a5578
uniform vec4 c_shade1 : source_color = vec4(0.247, 0.494, 0.651, 1.0);  // #3f7ea6
uniform vec4 c_ice_a : source_color = vec4(0.200, 0.278, 0.416, 1.0);   // #33476a
uniform vec4 c_ice_b : source_color = vec4(0.247, 0.494, 0.651, 1.0);   // #3f7ea6
uniform vec4 c_ice_c : source_color = vec4(0.435, 0.663, 0.800, 1.0);   // #6fa9cc
uniform vec4 c_ice_d : source_color = vec4(0.863, 0.925, 0.965, 1.0);   // #dcecf6
uniform vec4 c_frost : source_color = vec4(0.659, 0.824, 0.910, 1.0);   // #a8d2e8
uniform vec4 c_light_a : source_color = vec4(0.949, 0.984, 1.0, 1.0);   // #f2fbff

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float bayer4(vec2 p) {
	const int m[16] = int[16](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	int x = int(mod(p.x, 4.0));
	int y = int(mod(p.y, 4.0));
	return (float(m[y * 4 + x]) + 0.5) / 16.0;
}

// 1 dentro do quadro da folha, 0 fora (o vizinho de fora do quadro conta como vazio)
float in_frame(vec2 uv) {
	vec2 lo = frame_rect.xy;
	vec2 hi = frame_rect.xy + frame_rect.zw;
	return (uv.x < lo.x || uv.y < lo.y || uv.x > hi.x || uv.y > hi.y) ? 0.0 : 1.0;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec2 texel = floor(UV / px);
	vec2 local = texel - floor(frame_rect.xy / px); // texel dentro do quadro
	bool solid = c.a >= 0.5;
	// ainda congelado neste texel? (modo 2: a frente do degelo avança do peito para fora)
	bool frozen = mode == 1;
	if (mode == 2) {
		float d = distance(local, chest) / reach;
		frozen = d + (bayer4(local) - 0.5) * 0.3 > thaw * 1.3 - 0.1;
	}
	vec3 col = c.rgb;
	if (!solid) {
		if (!frozen) {
			discard;
		}
		// contorno de 1 px de arte em volta do corpo congelado
		vec2 ux = vec2(px.x, 0.0);
		vec2 uy = vec2(0.0, px.y);
		float n = texture(TEXTURE, UV + ux).a * in_frame(UV + ux);
		n = max(n, texture(TEXTURE, UV - ux).a * in_frame(UV - ux));
		n = max(n, texture(TEXTURE, UV + uy).a * in_frame(UV + uy));
		n = max(n, texture(TEXTURE, UV - uy).a * in_frame(UV - uy));
		if (n < 0.5) {
			discard;
		}
		col = c_light_a.rgb;
	} else if (mode == 3) {
		float lum = dot(c.rgb, vec3(0.3, 0.59, 0.11));
		col = lum > 0.45 ? c_shade1.rgb : c_shade0.rgb;
	} else if (frozen) {
		float lum = dot(c.rgb, vec3(0.3, 0.59, 0.11));
		col = lum < 0.2 ? c_ice_a.rgb : (lum < 0.42 ? c_ice_b.rgb : (lum < 0.68 ? c_ice_c.rgb : c_ice_d.rgb));
		// geada em xadrez por cima, em manchas
		if (mod(local.x + local.y, 2.0) < 0.5 && hash(floor(local / 3.0)) < 0.45) {
			col = c_frost.rgb;
		}
	} else if (white > 0.5) {
		col = c_light_a.rgb;
	}
	COLOR = vec4(col * tint, 1.0);
}
