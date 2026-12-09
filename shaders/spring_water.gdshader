shader_type canvas_item;
render_mode unshaded;

// Água da fonte de cura (plano 2026-12-08-altares-fontes-armadilhas, P3). Desenhada num retângulo do tamanho da bacia;
// COLOR.a = carga da fonte (0..1). Cheia: água azul funda no meio e rasa na borda, anéis que correm devagar, uma faixa de
// reflexo do céu que passeia e cintilas. Com a carga caindo, a água encolhe para o fundo da bacia e fica turva e
// opaca; seca (carga < 0,15) não tem reflexo nem cintila. Tudo em células de 2 px (pixel art), sem gradiente liso.
// Só o tempo (TIME) anima: a peça não precisa redesenhar para a água mexer.

uniform vec2 size_px = vec2(42.0, 22.0);
uniform vec3 deep : source_color = vec3(0.10, 0.33, 0.52);
uniform vec3 shallow : source_color = vec3(0.27, 0.63, 0.82);
uniform vec3 lip : source_color = vec3(0.70, 0.90, 1.0);
uniform vec3 murk : source_color = vec3(0.30, 0.31, 0.24);
uniform vec3 murk_deep : source_color = vec3(0.20, 0.21, 0.16);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	float level = clamp(COLOR.a, 0.0, 1.0);
	vec2 cells = size_px * 0.5;
	vec2 cell = floor(UV * cells);
	vec2 uv = (cell + 0.5) / cells;
	vec2 q = (uv - 0.5) * 2.0;
	float fill = mix(0.5, 1.0, smoothstep(0.0, 0.55, level));
	float d = length(q) / fill;
	if (d > 1.0) {
		discard;
	}
	float clear = smoothstep(0.1, 0.5, level);
	float shine = smoothstep(0.15, 0.55, level);
	vec3 water = mix(shallow, deep, clamp(1.0 - d * d, 0.0, 1.0));
	vec3 mud = mix(murk, murk_deep, clamp(1.0 - d, 0.0, 1.0));
	vec3 c = mix(mud, water, clear);
	// Anéis que saem do meio (a fonte brota do fundo).
	float ring = sin(d * 15.0 - TIME * 2.3);
	c += vec3(0.07, 0.1, 0.12) * step(0.82, ring) * shine;
	c -= vec3(0.04, 0.05, 0.05) * step(ring, -0.9) * clear;
	// Reflexo do céu: faixa inclinada que passeia.
	float band = fract(q.x * 0.35 + q.y * 0.9 + TIME * 0.06);
	c = mix(c, lip, step(band, 0.07) * 0.55 * shine * step(d, 0.85));
	// Beira molhada, mais clara.
	c = mix(c, lip, step(0.84, d) * 0.45 * clear);
	// Cintilas: poucas células acendem e apagam.
	float h = hash(cell);
	float tw = pow(max(sin(TIME * 2.6 + h * 40.0), 0.0), 12.0);
	c = mix(c, vec3(1.0), step(0.93, h) * tw * shine);
	COLOR = vec4(c, mix(0.96, 0.9, clear));
}
