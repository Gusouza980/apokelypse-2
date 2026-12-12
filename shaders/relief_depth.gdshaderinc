// O código é a altura em pixels de arte + 1. O pé real do ator decide a ordem,
// inclusive quando o quadro da animação muda de tamanho.
float relief_cover(sampler2D field, vec2 world, float feet_y) {
	vec2 ap = floor(world * 0.5);
	vec2 size = vec2(textureSize(field, 0));
	float code = floor(texelFetch(field, ivec2(mod(ap, size)), 0).r * 255.0 + 0.5);
	return code > 0.0 && (ap.y + code - 1.0) * 2.0 > feet_y ? 1.0 : 0.0;
}
