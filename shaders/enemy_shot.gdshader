shader_type canvas_item;

// Tiro de inimigo (plano horda-variada, T3): disco na cor da instância com um miolo branco. O quad é do tamanho
// do diâmetro do tiro; todos os tiros saem num único desenho (MultiMesh).
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float disc = 1.0 - smoothstep(0.85, 1.0, d);
	float core = 1.0 - smoothstep(0.35, 0.5, d);
	COLOR = vec4(mix(COLOR.rgb, vec3(1.0), core * 0.9), COLOR.a * disc);
}
