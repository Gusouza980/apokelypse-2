shader_type canvas_item;

// Bandeirolas do Estádio das Cinzas (MultiMesh: um quad por mastro, em px; plano
// 2026-12-04-moltres-ultima-volta-da-chama, revisão pixel art). INSTANCE_CUSTOM: x = quanto está erguida
// (0 pendurada no mastro, 1 esticada ao vento), y = fase, z = força das ondas.
// Pixel art: o pano é a arte de pennant.png lida texel a texel; cada coluna de 1 px de arte desce ou sobe
// um número inteiro de pixels (a onda corre do mastro para a ponta, em 10 poses por segundo), a
// bandeirola pendurada encurta e cai em diagonal, e as colunas na descida da onda escurecem um tom.
// A origem do quad é o ponto de amarração no mastro. GL Compatibility.

const float PX = 2.0;
const vec2 CLOTH = vec2(30.0, 14.0); // texels de pennant.png

varying vec2 local;
varying vec4 inst;

void vertex() {
	local = VERTEX;
	inst = INSTANCE_CUSTOM;
}

void fragment() {
	float lift = inst.x;
	float phase = inst.y;
	float gust = inst.z;
	vec2 a = floor(local / PX);
	float len = floor(mix(13.0, CLOTH.x, clamp(lift, 0.0, 1.0)));
	if (a.x < 0.0 || a.x >= len) {
		discard;
	}
	float u = a.x / len;
	float tm = floor(TIME * 10.0) / 10.0;
	float arg = tm * (5.0 + 4.0 * gust) - u * 7.0 + phase;
	float wave = sin(arg) * (0.7 + 2.4 * lift * gust) * u;
	// pendurada: cai em diagonal junto ao mastro; erguida: reta, para leste, com o vento
	float drop = floor((1.0 - lift) * a.x * 1.15 + wave + 0.5);
	vec2 texel = vec2(floor(u * CLOTH.x), a.y - drop + CLOTH.y * 0.5);
	if (texel.y < 0.0 || texel.y >= CLOTH.y) {
		discard;
	}
	vec4 c = texelFetch(TEXTURE, ivec2(texel), 0);
	if (c.a < 0.5) {
		discard;
	}
	float fold = cos(arg) * u * (0.4 + lift);
	COLOR = vec4(c.rgb * (fold < -0.25 ? 0.78 : 1.0), 1.0);
}
