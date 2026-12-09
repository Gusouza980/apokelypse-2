shader_type canvas_item;
render_mode blend_add;

// Luz da abertura da cápsula (plano gacha-maquina, T3): brilho no centro e raios em leque girando,
// na cor da raridade (ou arco-íris, no brilhante). Os raios são em fatias e degraus de raio, para
// combinar com a pixel art. Feito para um ColorRect quadrado centrado na cápsula; GL Compatibility.
uniform vec4 tint : source_color = vec4(1.0, 0.8, 0.3, 1.0);
// 0..1: intensidade total, e quanto dos raios aparece (0 = só o brilho do centro).
uniform float power = 0.0;
uniform float ray_mix = 0.0;
uniform float rainbow = 0.0;
uniform int rays = 12;
uniform float spin_speed = 0.35;

vec3 hsv(float h) {
	vec3 k = clamp(abs(fract(h + vec3(0.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
	return k;
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	// Degraus de raio (24) e fatias de ângulo (96): visual em blocos.
	float rq = floor(r * 24.0) / 24.0;
	float ang = atan(p.y, p.x);
	float aq = floor((ang / 6.2831853 + 0.5) * 96.0) / 96.0 * 6.2831853;
	float t = TIME * spin_speed;
	float a1 = 0.5 + 0.5 * cos(aq * float(rays) + t * 6.2831853);
	float a2 = 0.5 + 0.5 * cos(aq * float(rays * 2) - t * 9.0);
	float beam = pow(a1, 5.0) * 0.85 + pow(a2, 8.0) * 0.35;
	float fall = smoothstep(1.0, 0.08, rq);
	float core = exp(-rq * 3.4);
	float v = (beam * fall * ray_mix + core) * power;
	vec3 col = mix(tint.rgb, hsv(ang / 6.2831853 + TIME * 0.25 + rq), rainbow);
	COLOR = vec4(col * v, v);
}
