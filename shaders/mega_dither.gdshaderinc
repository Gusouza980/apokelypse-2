// Pontilhado ordenado da cinemática da mega (plano 2026-12-08-megaevolucao, M3). Bayer 4x4 por pixel da
// SubViewport de baixa resolução: degradês viram faixas de paleta pontilhadas, nunca rampa lisa.
// GL Compatibility: só aritmética, sem arrays nem recursos do Forward+.

float mega_bayer2(vec2 a) {
	a = floor(a);
	return fract(a.x * 0.5 + a.y * a.y * 0.75);
}

// Limiar de 0 a 15/16 no padrão Bayer 4x4.
float mega_bayer4(vec2 a) {
	return mega_bayer2(0.5 * a) * 0.25 + mega_bayer2(a);
}

// Quantiza cor e alfa em `levels` e `alpha_levels` degraus com o limiar do pixel.
vec4 mega_dither(vec4 c, vec2 px, float levels, float alpha_levels) {
	float b = mega_bayer4(px) - 0.46875;
	vec3 rgb = clamp(floor(c.rgb * levels + 0.5 + b) / levels, 0.0, 1.0);
	float a = clamp(floor(c.a * alpha_levels + 0.5 + b) / alpha_levels, 0.0, 1.0);
	return vec4(rgb, a);
}
