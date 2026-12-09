shader_type canvas_item;
render_mode blend_add;

// Halo do Pokémon brilhante (plano 2026-12-08-shinies, S7) e o estouro da captura. Um quad centrado na origem do nó, de meio-lado `extent` px.
// mode 0 (halo, atrás do corpo): brilho azul-claro (#9ae6ff) que respira, quatro raios dourados que giram devagar e um anel prismático
//   no chão, achatado. Vive enquanto o brilhante vive (só TIME; nada é enviado por quadro).
// mode 1 (estouro, `t` de 0 a 1): clarão dourado em estrela de 4 pontas que abre e some, e o anel azul que corre pelo chão.
// Aditivo: só soma luz. GL Compatibility.

uniform int mode = 0;
uniform vec2 extent = vec2(48.0, 48.0);
uniform vec2 body = vec2(0.0, -18.0); // meio do corpo, em px a partir dos pés (a origem)
uniform float t = 0.0;
uniform float alpha = 1.0;

varying vec2 local;

void vertex() {
	local = VERTEX;
}

vec3 hue(float h) {
	return clamp(abs(fract(h + vec3(0.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
}

// Estrela de 4 pontas: forte nos eixos, fina na ponta.
float star4(vec2 q, float r, float thin) {
	q = abs(q) / r;
	float arm = max(1.0 - (q.x + q.y * thin), 0.0) * max(1.0 - (q.y + q.x * thin), 0.0);
	float a = max(1.0 - q.x - q.y * thin, 0.0) + max(1.0 - q.y - q.x * thin, 0.0);
	return clamp(a * 0.5 + arm, 0.0, 1.0);
}

void fragment() {
	vec3 blue = vec3(0.604, 0.902, 1.0);
	vec3 gold = vec3(1.0, 0.86, 0.42);
	vec2 b = local - body; // em volta do corpo
	vec2 g = local / vec2(extent.x, extent.x * 0.42); // chão achatado
	float rg = length(g);
	vec3 col = vec3(0.0);
	if (mode == 0) {
		float breath = 0.5 + 0.5 * sin(TIME * 2.2);
		float rb = length(b / vec2(1.0, 1.15)) / extent.x;
		col += blue * exp(-rb * rb * 7.0) * (0.32 + 0.22 * breath);
		// Raios: duas cruzes defasadas girando ao contrário.
		float ang = atan(b.y, b.x);
		float rays = pow(abs(cos(2.0 * (ang + TIME * 0.35))), 18.0) + 0.6 * pow(abs(cos(2.0 * (ang - TIME * 0.22) + 0.785)), 26.0);
		col += gold * rays * exp(-rb * 3.2) * (0.16 + 0.12 * breath) * smoothstep(0.06, 0.2, rb);
		// Anel prismático no chão, que pulsa para fora.
		float ring_r = 0.72 + 0.06 * breath;
		float ring = exp(-pow((rg - ring_r) * 9.0, 2.0));
		col += mix(blue, hue(atan(g.y, g.x) / 6.2832 + TIME * 0.12) * 0.7 + 0.3, 0.45) * ring * 0.42;
		col += blue * exp(-rg * rg * 3.0) * 0.1;
	} else {
		float k = clamp(t, 0.0, 1.0);
		float fade = 1.0 - k;
		// Clarão: estrela de 4 pontas dourada que cresce, gira um pouco e some.
		float rot = k * 0.6;
		vec2 q = mat2(vec2(cos(rot), sin(rot)), vec2(-sin(rot), cos(rot))) * b;
		float r = extent.x * (0.35 + 0.65 * sqrt(k));
		float st = star4(q, r, 7.0);
		float st2 = star4(mat2(vec2(0.7071, 0.7071), vec2(-0.7071, 0.7071)) * q, r * 0.55, 6.0);
		float core = exp(-dot(b, b) / (r * r * 0.03));
		col += gold * (st * 1.3 + st2 * 0.6) * fade * fade + vec3(1.0, 0.97, 0.88) * core * fade * 0.9;
		// Anel azul no chão que corre para fora.
		float ring_r = 0.15 + 0.85 * k;
		float ring = exp(-pow((rg - ring_r) * (14.0 - 6.0 * k), 2.0));
		col += mix(blue, hue(atan(g.y, g.x) / 6.2832 + k) * 0.6 + 0.4, 0.35) * ring * fade * 1.3;
	}
	COLOR = vec4(col * alpha, 1.0);
}
