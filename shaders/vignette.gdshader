shader_type canvas_item;

void fragment() {
	vec2 uv = UV - vec2(0.5);
	float v = smoothstep(0.28, 0.78, length(uv * vec2(1.15, 1.05)));
	COLOR = vec4(0.02, 0.05, 0.03, v * 0.55);
}
