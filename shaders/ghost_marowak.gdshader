shader_type canvas_item;

// Marowak fantasma (plano 2026-12-09-kanto, fatia K6; marowak_ghost.gd). No sprite do Marowak: o corpo vira um vulto
// violeta translúcido que some em pixels (pontilhado Bayer na grade da folha, nunca rampa lisa), com o contorno claro, uma
// faixa de luz que sobe pelo corpo e o tremor de quem não é deste mundo. `presence` (0..1) dissolve o vulto ao sumir e ao
// voltar (o salto entre os pontos); `rage` puxa para o vermelho quando ela não se acalma. GL Compatibility.

uniform float presence = 1.0;
uniform float rage = 0.0;
uniform vec4 tint : source_color = vec4(0.62, 0.48, 1.0, 1.0);

float bayer4(ivec2 p) {
	int x = p.x & 3;
	int y = p.y & 3;
	int a = x ^ y;
	int v = ((a & 1) << 3) | ((y & 1) << 2) | (((a >> 1) & 1) << 1) | ((y >> 1) & 1);
	return (float(v) + 0.5) / 16.0;
}

void fragment() {
	vec2 tex_px = 1.0 / TEXTURE_PIXEL_SIZE;
	ivec2 tp = ivec2(floor(UV * tex_px));
	vec4 c = texture(TEXTURE, UV);
	if (c.a < 0.1) {
		// Contorno claro: pixel vazio colado no corpo.
		float n = texture(TEXTURE, UV + vec2(TEXTURE_PIXEL_SIZE.x, 0.0)).a + texture(TEXTURE, UV - vec2(TEXTURE_PIXEL_SIZE.x, 0.0)).a
			+ texture(TEXTURE, UV + vec2(0.0, TEXTURE_PIXEL_SIZE.y)).a + texture(TEXTURE, UV - vec2(0.0, TEXTURE_PIXEL_SIZE.y)).a;
		c = n > 0.1 ? vec4(mix(tint.rgb, vec3(1.0, 0.4, 0.45), rage) * 1.4, 0.55 * presence) : vec4(0.0);
	} else {
		float lum = dot(c.rgb, vec3(0.3, 0.55, 0.15));
		vec3 ghost = mix(tint.rgb * 0.35, tint.rgb * 1.3, lum);
		// Faixa de luz que sobe pelo corpo.
		float band = fract(float(tp.y) * 0.07 + TIME * 0.6);
		if (band < 0.08) {
			ghost += vec3(0.25, 0.2, 0.35);
		}
		ghost = mix(ghost, vec3(1.0, 0.35, 0.4), rage * 0.6);
		float keep = (0.55 + 0.25 * sin(TIME * 5.0 + float(tp.y) * 0.4)) * presence;
		c = vec4(ghost, step(bayer4(tp), keep));
	}
	COLOR = c;
}
