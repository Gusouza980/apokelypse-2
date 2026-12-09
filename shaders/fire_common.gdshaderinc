// Funções comuns dos shaders de fogo (docs/plans/2026-11-29-vfx-fogo.md).
// Ruído procedural (sem textura) e rampa de temperatura. Compatível com GL Compatibility.

float fire_hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float fire_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = fire_hash(i);
	float b = fire_hash(i + vec2(1.0, 0.0));
	float c = fire_hash(i + vec2(0.0, 1.0));
	float d = fire_hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

// fbm de 4 oitavas, saída ~0..1.
float fire_fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * fire_noise(p);
		p = p * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return v / 0.9375;
}

// Temperatura 0..1 → cor (preto, vermelho, laranja, amarelo, branco-quente).
vec3 fire_ramp(float t) {
	vec3 c = mix(vec3(0.08, 0.0, 0.0), vec3(0.62, 0.06, 0.01), smoothstep(0.0, 0.22, t));
	c = mix(c, vec3(1.0, 0.34, 0.03), smoothstep(0.18, 0.48, t));
	c = mix(c, vec3(1.0, 0.72, 0.2), smoothstep(0.42, 0.72, t));
	c = mix(c, vec3(1.0, 0.96, 0.82), smoothstep(0.7, 0.98, t));
	return c;
}

// Saída premultiplicada: `glow` 0..1 diz quanto do pixel soma luz em vez de cobrir.
vec4 fire_out(float temp, float a, float glow) {
	vec3 c = fire_ramp(clamp(temp, 0.0, 1.0));
	return vec4(c * a, a * (1.0 - glow));
}

// Fogo-fátuo: 0..1 → violeta-escuro, azul, ciano, branco.
vec3 wisp_ramp(float t) {
	vec3 c = mix(vec3(0.05, 0.0, 0.12), vec3(0.35, 0.1, 0.7), smoothstep(0.0, 0.25, t));
	c = mix(c, vec3(0.3, 0.45, 1.0), smoothstep(0.2, 0.5, t));
	c = mix(c, vec3(0.45, 0.9, 1.0), smoothstep(0.45, 0.75, t));
	c = mix(c, vec3(0.92, 1.0, 1.0), smoothstep(0.72, 0.98, t));
	return c;
}

vec4 wisp_out(float temp, float a, float glow) {
	vec3 c = wisp_ramp(clamp(temp, 0.0, 1.0));
	return vec4(c * a, a * (1.0 - glow));
}
