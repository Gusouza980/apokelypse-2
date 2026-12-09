shader_type canvas_item;

// Silhueta de quem o jogador ainda não tem na Pokédex (plano pokedex-dispositivo, T5): o sprite vira
// uma mancha de cor única, mantendo o contorno pelo alfa. Substitui a silhueta pintada pixel a pixel
// em GDScript, que custava ~20 ms na primeira vez de cada geração.
uniform vec4 tint : source_color = vec4(0.2, 0.36, 0.28, 1.0);

void fragment() {
	float a = texture(TEXTURE, UV).a;
	COLOR = vec4(tint.rgb, a > 0.12 ? a * tint.a : 0.0);
}
