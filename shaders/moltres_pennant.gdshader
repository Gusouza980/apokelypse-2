shader_type canvas_item;

// Bandeirolas do Estádio das Cinzas (MultiMesh: um quad subdividido por mastro, em px). INSTANCE_CUSTOM:
// x = quanto está erguida (0 pendurada no mastro, 1 esticada ao vento), y = fase, z = força das ondas.
// A bandeirola se curva ao longo do comprimento e as dobras escurecem. GL Compatibility.

varying float shade;

void vertex() {
	float lift = INSTANCE_CUSTOM.x;
	float phase = INSTANCE_CUSTOM.y;
	float gust = INSTANCE_CUSTOM.z;
	float len = 60.0;
	float u = clamp(VERTEX.x / len, 0.0, 1.0);
	float w = sin(TIME * (5.0 + 4.0 * gust) - u * 7.0 + phase);
	// pendurada: quase vertical, colada ao mastro; erguida: para leste, com o vento
	float hang = mix(1.38, -0.08, lift);
	float ang = hang + w * (0.08 + 0.22 * lift * gust) * u;
	vec2 along = vec2(cos(ang), sin(ang));
	vec2 side = vec2(-along.y, along.x);
	VERTEX = along * VERTEX.x + side * VERTEX.y * (1.0 - 0.15 * w * u);
	shade = 0.8 + 0.28 * w * u * (0.4 + lift);
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	COLOR = vec4(c.rgb * shade, c.a);
}
