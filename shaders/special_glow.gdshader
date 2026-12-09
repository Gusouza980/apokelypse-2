shader_type canvas_item;
render_mode blend_add, unshaded;

// Luz das peças do mapa (plano 2026-12-08-altares-fontes-armadilhas, P3): somada à cena, em pixel art (degraus de
// luz com pontilhado 4 × 4 em células de 2 px, como o fx_glow). Um material por modo (SpecialArt); a cor vem do
// desenho: COLOR.rgb = tinta, COLOR.a = intensidade (modo 1) ou progresso 0..1 (modos 2 a 4).
//   1 textura que respira: brilho do altar (orbe, runa, chão), glifo da armadilha, reflexo da fonte. A fase sai
//     da posição da peça no mundo, para as peças não respirarem juntas.
//   2 clarão: disco que abre e apaga.
//   3 coluna de luz (altar tocado): sobe do pé, estreita e apaga.
//   4 anel no chão que se abre (altar tocado).
// Sem recursos fora do GL Compatibility.

uniform int mode = 1;

varying float phase;

void vertex() {
	vec2 o = floor(MODEL_MATRIX[3].xy / 8.0);
	phase = fract(sin(dot(o, vec2(12.9898, 78.233))) * 43758.5453) * 6.2831;
}

float bayer(vec2 frag) {
	ivec2 p = ivec2(mod(floor(frag * 0.5), 4.0));
	int idx = p.x + p.y * 4;
	float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[idx] + 0.5) / 16.0;
}

float quant(float v, vec2 frag) {
	return floor(clamp(v, 0.0, 1.0) * 4.0 + bayer(frag)) / 4.0;
}

void fragment() {
	vec3 tint = COLOR.rgb;
	float a = COLOR.a;
	vec2 q = (UV - 0.5) * 2.0;
	float v = 0.0;
	if (mode == 1) {
		vec4 t = texture(TEXTURE, UV);
		float breath = 0.62 + 0.38 * sin(TIME * 2.1 + phase);
		v = t.a * a * breath;
		tint *= t.rgb;
	} else if (mode == 2) {
		float u = a;
		float r = length(q) / (0.35 + 0.65 * sqrt(u));
		v = pow(max(1.0 - r, 0.0), 1.3) * (1.0 - u) * (1.0 - u) * 1.6;
		v = quant(v, FRAGCOORD.xy);
	} else if (mode == 3) {
		float u = a;
		float w = 0.55 * (1.0 - 0.7 * u);
		float x = abs(q.x) / max(w, 0.01);
		float up = smoothstep(0.0, 0.55, UV.y);
		float on = smoothstep(0.0, 0.08, u) * (1.0 - u);
		v = pow(max(1.0 - x, 0.0), 1.6) * up * on * 1.5;
		v = quant(v, FRAGCOORD.xy);
	} else {
		float u = a;
		float grow = 1.0 - pow(1.0 - u, 3.0);
		float rr = mix(0.12, 0.96, grow);
		float w = mix(0.16, 0.04, u);
		v = max(1.0 - abs(length(q) - rr) / w, 0.0) * (1.0 - u) * 1.3;
		v = quant(v, FRAGCOORD.xy);
	}
	if (v <= 0.0) {
		discard;
	}
	// O miolo forte puxa para o branco, como luz de verdade.
	COLOR = vec4(mix(tint, vec3(1.0), clamp(v * v * 0.45, 0.0, 1.0)) * v, 1.0);
}
