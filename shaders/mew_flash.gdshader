shader_type canvas_item;

// Silhueta chapada do quadro atual (o alfa da folha com uma cor só): o clarão da transformação da
// cópia em Mew. GL Compatibility.

uniform vec4 tint : source_color = vec4(1.0, 0.92, 0.98, 1.0);
uniform float amount = 0.0;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	COLOR = vec4(tint.rgb, c.a * tint.a * amount);
}
