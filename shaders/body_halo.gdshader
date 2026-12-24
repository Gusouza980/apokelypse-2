shader_type canvas_item;

// BodyHalo: linha clara no pixel vazio encostado no corpo, linha escura por fora dela e o corpo repetido a meia tinta (some
// sobre o próprio corpo; por cima da horda, mostra onde ele está). Só dentro do quadro da folha.
uniform vec4 frame; // x0, y0, x1, y1 na folha
uniform vec4 line : source_color = vec4(0.93, 1.0, 1.0, 0.92);
uniform float ghost = 0.55;

// O sampler da textura do canvas não passa por parâmetro de função: a leitura vai num macro.
#define BODY(q) ((q).x >= frame.x && (q).y >= frame.y && (q).x < frame.z && (q).y < frame.w ? step(0.5, texelFetch(TEXTURE, ivec2(q), 0).a) : 0.0)

void fragment() {
	vec2 at = floor(UV / TEXTURE_PIXEL_SIZE) + 0.5;
	float near = BODY(at + vec2(1.0, 0.0)) + BODY(at - vec2(1.0, 0.0)) + BODY(at + vec2(0.0, 1.0)) + BODY(at - vec2(0.0, 1.0));
	float far = BODY(at + vec2(2.0, 0.0)) + BODY(at - vec2(2.0, 0.0)) + BODY(at + vec2(0.0, 2.0)) + BODY(at - vec2(0.0, 2.0))
		+ BODY(at + vec2(1.0, 1.0)) + BODY(at - vec2(1.0, 1.0)) + BODY(at + vec2(1.0, -1.0)) + BODY(at - vec2(1.0, -1.0));
	if (BODY(at) > 0.5) {
		COLOR = vec4(texelFetch(TEXTURE, ivec2(at), 0).rgb, ghost);
	} else {
		COLOR = near > 0.5 ? line : (far > 0.5 ? vec4(0.09, 0.05, 0.04, 0.75) : vec4(0.0));
	}
}
