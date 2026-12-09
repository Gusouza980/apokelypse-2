shader_type canvas_item;

// Vinheta rosa-violeta da entrada do Mew: as bordas da tela escurecem e ganham um brilho rosado
// enquanto o jardim inteiro está suspenso no ar (o poder psíquico "segura" a cena). GL Compatibility.

uniform float power = 0.0;
uniform float pulse = 0.0;
uniform vec4 tint : source_color = vec4(0.32, 0.08, 0.34, 1.0);
uniform vec4 glow : source_color = vec4(1.0, 0.55, 0.85, 1.0);

void fragment() {
	vec2 q = UV - 0.5;
	q.x *= 1.6;
	float d = length(q);
	float edge = smoothstep(0.38, 0.95, d);
	float rim = smoothstep(0.55, 0.85, d) * (1.0 - smoothstep(0.85, 1.05, d));
	vec3 col = mix(tint.rgb, glow.rgb, rim * (0.35 + 0.25 * pulse));
	COLOR = vec4(col, clamp(edge * power * 0.85 + rim * power * 0.15 * pulse, 0.0, 0.9));
}
