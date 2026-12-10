shader_type canvas_item;

// Brilho do Pokémon brilhante (plano 2026-12-08-shinies, S7), no material do sprite: uma faixa de luz branco-dourada cruza o corpo na
// diagonal de tempos em tempos, o contorno respira num arco-íris suave e algumas cintilas acendem e apagam sobre o corpo. Só soma luz
// onde há pixel (alfa da folha); o modulate (clarão vermelho do acerto) continua valendo. GL Compatibility.

uniform float span = 40.0; // px locais que a faixa cruza (quadro da folha; no TextureRect, o lado do retrato)
uniform float period = 2.8; // s entre duas passadas da faixa
uniform float band = 0.14; // largura da faixa, em fração de `span`
uniform float strength = 0.7;
uniform float pixel = 1.0; // px locais por pixel de arte (cintilas e contorno no grão da folha)

varying vec2 local;
// Modulate do nó, lido no vertex(): no fragment() o COLOR já traz a cor da textura, e `c * COLOR` elevava a folha ao quadrado
// (brilhante escuro e saturado, parecido com a paleta normal; plano 2026-12-10-correcoes-pos-release, item 1).
varying vec4 tint;

void vertex() {
	local = VERTEX;
	tint = COLOR;
}

vec3 hue(float h) {
	return clamp(abs(fract(h + vec3(0.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec3 col = c.rgb;
	vec2 p = local / span;
	float s = (p.x + p.y) * 0.5;
	// Faixa: atravessa de -0,3 a 1,3 na primeira metade do período e descansa na outra.
	float t = fract(TIME / period);
	float pos = t * 3.2 - 0.3;
	float g = 1.0 - smoothstep(0.0, band, abs(s - pos));
	col += vec3(1.0, 0.94, 0.78) * g * strength;
	// Contorno: pixel opaco com vizinho transparente ganha o arco-íris que corre devagar.
	vec2 px = TEXTURE_PIXEL_SIZE;
	float around = min(min(texture(TEXTURE, UV + vec2(px.x, 0.0)).a, texture(TEXTURE, UV - vec2(px.x, 0.0)).a),
		min(texture(TEXTURE, UV + vec2(0.0, px.y)).a, texture(TEXTURE, UV - vec2(0.0, px.y)).a));
	float edge = step(0.5, c.a) * (1.0 - step(0.5, around));
	float breath = 0.5 + 0.5 * sin(TIME * 2.4);
	col = mix(col, max(col, hue(s * 1.4 - TIME * 0.18) * 0.55 + 0.5), edge * (0.35 + 0.35 * breath));
	// Cintilas: células de 2 pixels de arte, poucas acesas por vez.
	vec2 cell = floor(local / (pixel * 2.0));
	float h = hash(cell);
	float tw = pow(max(0.0, sin(TIME * 2.6 + h * 60.0)), 30.0) * step(0.9, h);
	col += vec3(1.0, 0.92, 0.6) * tw;
	// Véu azul-claro que respira (#9ae6ff).
	col += vec3(0.6, 0.9, 1.0) * 0.07 * breath;
	COLOR = vec4(min(col, vec3(1.6)), c.a) * tint;
}
