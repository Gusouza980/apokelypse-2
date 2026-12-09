shader_type canvas_item;

// Revelação do Pokémon do gacha (plano gacha-maquina, T3): sobe como uma mancha de luz (a silhueta
// no tom `tint`) e ganha as cores num estalo quando `reveal` vai de 0 a 1, com um clarão no meio.
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float reveal : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 mod = COLOR; // o modulate do nó (esmaecer, escurecer a grade) chega em COLOR
	vec4 tex = texture(TEXTURE, UV);
	float a = tex.a > 0.12 ? tex.a : 0.0;
	float pop = 1.0 - abs(reveal * 2.0 - 1.0);
	vec3 col = mix(tint.rgb, tex.rgb, reveal) + vec3(pop * 0.35);
	COLOR = vec4(col, a) * mod;
}
