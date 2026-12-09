shader_type canvas_item;

// Padrões = a vinheta de sempre (Clássico). O estilo HD-2D (hd2d_style.gd) troca os parâmetros por uma vinheta mais
// quente e um pouco mais funda, e o Clássico os devolve.
uniform vec3 tint = vec3(0.02, 0.05, 0.03);
uniform float strength = 0.55;
uniform float inner = 0.28;
uniform float outer = 0.78;

void fragment() {
	vec2 uv = UV - vec2(0.5);
	float v = smoothstep(inner, outer, length(uv * vec2(1.15, 1.05)));
	COLOR = vec4(tint, v * strength);
}
