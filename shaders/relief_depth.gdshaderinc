// O código é a altura em pixels de arte + 1. O pé real do ator decide a ordem,
// inclusive quando o quadro da animação muda de tamanho.
// Canal G (só na Zona Safari; nos outros mapas o campo é R8 e G vale 0): capim. Ele cobre só os pés e as pernas (4 a 7 px de
// arte), com a borda desfiada: com 8 a 12, os inimigos pequenos da Mata alta viravam só um pedaço de cabeça.
float relief_cover(sampler2D field, vec2 world, float feet_y) {
	vec2 ap = floor(world * 0.5);
	vec2 size = vec2(textureSize(field, 0));
	vec2 at = texelFetch(field, ivec2(mod(ap, size)), 0).rg;
	float code = floor(at.r * 255.0 + 0.5);
	if (at.g > 0.5 && ap.y + 4.0 + mod(ap.x * 7.0, 4.0) < feet_y * 0.5) return 0.0;
	return code > 0.0 && (ap.y + code - 1.0) * 2.0 > feet_y ? 1.0 : 0.0;
}
