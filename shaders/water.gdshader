shader_type canvas_item;

void fragment() {
	vec2 uv = UV;
	float t = TIME;
	uv.x += sin(uv.y * 16.0 + t * 1.5) * 0.02;
	uv.y += cos(uv.x * 12.0 - t * 1.1) * 0.015;
	vec4 c = texture(TEXTURE, uv);
	float glint = sin(uv.x * 34.0 + t * 2.6) * sin(uv.y * 22.0 - t * 1.8);
	glint = pow(max(glint, 0.0), 6.0);
	c.rgb += vec3(0.45, 0.75, 0.9) * glint * 0.55;
	c.a *= 0.92;
	COLOR = c;
}
