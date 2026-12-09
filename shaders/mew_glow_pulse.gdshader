shader_type canvas_item;
render_mode blend_add;

// Brilho aditivo dos cristais do Jardim das Pegadas, pulsando sozinho na GPU (sem tocar no nó a cada
// quadro). GL Compatibility.

uniform float phase = 0.0;

void fragment() {
	COLOR = texture(TEXTURE, UV) * COLOR;
	COLOR.a *= 0.75 + 0.25 * sin(TIME * 1.3 + phase);
}
