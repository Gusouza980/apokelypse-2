shader_type canvas_item;

// Sinais no corpo dos Pokémon da Liga (plano 2026-12-12-elite-quatro-ataques §6, fatia E1v), desenhados pelo GymMon com
// o quadro atual do sprite (RenderingServer, sem nó novo). `mode`: 0 silhueta na cor do vértice (a borda clara da
// guarda, deslocada 1 pixel de arte para os 4 lados por baixo do sprite); 1 dessaturado por cima, com o alfa do vértice
// (Exposto); 2 imagem pontilhada (Espelho Gélido): Bayer 4×4 por pixel de arte do sprite, tinta do vértice, que tremula
// a 12 quadros por segundo; 3 cópia-isca e 4 cópia cheia tingida (Agatha, fatia E3v). GL Compatibility.
uniform int mode = 0;

varying vec4 v_ink; // cor do vértice (o COLOR do fragment já vem multiplicado pela textura)

void vertex() {
	v_ink = COLOR;
}

float sign_bayer4(vec2 a) {
	a = mod(floor(a), 4.0);
	float b2 = mod(a.x * 0.5 + a.y * a.y * 0.75, 1.0);
	vec2 h = floor(a * 0.5);
	float b1 = mod(h.x * 0.5 + h.y * h.y * 0.75, 1.0);
	return b1 * 0.25 + b2;
}

void fragment() {
	vec4 t = texture(TEXTURE, UV);
	if (mode == 0) {
		COLOR = vec4(v_ink.rgb, v_ink.a * step(0.5, t.a));
	} else if (mode == 1) {
		float g = dot(t.rgb, vec3(0.299, 0.587, 0.114));
		COLOR = vec4(vec3(g) * vec3(0.92, 0.97, 1.06), t.a * v_ink.a);
	} else if (mode == 2) {
		vec2 tx = floor(UV / TEXTURE_PIXEL_SIZE);
		float fr = floor(TIME * 12.0);
		float keep = step(sign_bayer4(tx + vec2(mod(fr, 2.0) * 2.0, 0.0)), 0.55);
		COLOR = vec4(mix(t.rgb, v_ink.rgb, 0.6), t.a * keep * v_ink.a);
	} else if (mode == 3) {
		// Cópia-isca (Engano da Agatha): o sprite como ele é, em pontilhado que tremula; fica a fração `alfa do vértice`.
		vec2 tx = floor(UV / TEXTURE_PIXEL_SIZE);
		float fr = floor(TIME * 12.0);
		float keep = 1.0 - step(v_ink.a, sign_bayer4(tx + vec2(mod(fr, 2.0) * 2.0, 0.0)));
		COLOR = vec4(t.rgb, t.a * keep);
	} else {
		// Cópia cheia tingida (pele trocada, clone do Desfile, rastro): mistura `alfa do vértice` da cor do vértice.
		COLOR = vec4(mix(t.rgb, v_ink.rgb, v_ink.a), t.a);
	}
}
