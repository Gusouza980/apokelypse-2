shader_type canvas_item;

// Kecleon da Loja (plano 2026-12-09-loja-kecleon). `purple` = 1 pinta o verde do corpo de roxo, como o irmão do web
// (shop-ui.js PURPLE = [70, 175, 288]: tons entre 70° e 175° viram roxo de 281°, um pouco mais claros para o irmão não sumir no escuro). `camo` (0–1) é o Mudar de Cor: o
// corpo some quase todo e tremula em faixas, deixando só o contorno. Funciona no GL Compatibility.

uniform float purple = 0.0;
uniform float camo = 0.0;

vec3 rgb2hsv(vec3 c) {
	vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	float e = 1.0e-10;
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + e)), d / (q.x + e), q.x);
}

vec3 hsv2rgb(vec3 c) {
	vec3 p = abs(fract(c.xxx + vec3(1.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0);
	return c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y);
}

void fragment() {
	vec4 col = texture(TEXTURE, UV);
	if (purple > 0.5) {
		vec3 hsv = rgb2hsv(col.rgb);
		float deg = hsv.x * 360.0;
		if (deg > 70.0 && deg < 175.0 && hsv.y > 0.15) {
			hsv.x = 0.77;
			hsv.y = clamp(hsv.y * 1.25 + 0.2, 0.0, 1.0);
			hsv.z = min(1.0, hsv.z * 1.45 + 0.08);
			col.rgb = hsv2rgb(hsv);
		}
	}
	if (camo > 0.0) {
		float band = step(0.5, fract(FRAGCOORD.y / 6.0 + TIME * 3.0));
		col.a *= mix(1.0, 0.12 + 0.12 * band, camo);
	}
	COLOR = col * COLOR;
}
