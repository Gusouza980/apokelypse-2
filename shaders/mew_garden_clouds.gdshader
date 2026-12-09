shader_type canvas_item;

// Sombras de nuvem passando sobre o Jardim das Pegadas (céu aberto). Separadas do piso assado
// (mew_garden_floor.gdshader com baked = true) porque andam com o tempo. Mesmo ruído e mesma
// força de antes: escurece até 16 %. GL Compatibility.

uniform float cloud_speed = 1.0;

varying vec2 world;

void vertex() {
	world = VERTEX;
}

float h1(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h1(i), h1(i + vec2(1.0, 0.0)), f.x), mix(h1(i + vec2(0.0, 1.0)), h1(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float a = 0.5;
	float s = 0.0;
	for (int i = 0; i < 4; i++) {
		s += a * vnoise(p);
		p = p * 2.03 + vec2(17.1, 9.3);
		a *= 0.5;
	}
	return s;
}

void fragment() {
	vec2 p = (floor(world / 2.0) + 0.5) * 2.0;
	vec2 drift = vec2(0.012, 0.005) * TIME * cloud_speed;
	float cloud = smoothstep(0.42, 0.72, fbm(p * 0.0015 + drift));
	COLOR = vec4(0.0, 0.0, 0.02, 0.16 * cloud);
}
