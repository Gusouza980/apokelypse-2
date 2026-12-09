shader_type canvas_item;

// O mosaico do campo do Estádio das Cinzas com a camada de cinza por cima (plano
// 2026-12-04-moltres-ultima-volta-da-chama). Antes da batida de asas o chão parece só gasto: cinza
// clara com falhas onde aparece a terracota. Na batida, duas frentes baixas varrem o piso para o sul,
// uma de cada lado do parceiro (o meio fica para trás e fecha por último); a cinza se acumula numa
// crista na frente e sobra no rejunte. Na luta o desenho fica fosco (matte). GL Compatibility.

#include "res://shaders/fire_common.gdshaderinc"

uniform float sweep = -1.0;     // s desde a batida de asas (< 0: ainda coberto)
uniform float speed = 760.0;    // px/s das frentes
uniform float start_y = -300.0; // de onde as frentes partem (norte do campo)
uniform float lag = 150.0;      // quanto o meio (onde está o parceiro) fica para trás
uniform float lag_w = 70.0;
uniform float matte = 0.0;      // 0 desenho vivo, 1 fosco da luta
uniform float half_size = 288.0;
uniform vec3 ash = vec3(0.74, 0.71, 0.68);
uniform vec3 terracotta = vec3(0.62, 0.36, 0.24);

void fragment() {
	vec4 m = texture(TEXTURE, UV);
	vec2 p = (UV - 0.5) * half_size * 2.0;
	float n = fire_fbm(p * 0.018);
	float fine = fire_noise(p * 0.21);
	// cinza: camada fina e irregular; marcas onde aparece a terracota
	// a cinza cobre o desenho inteiro; as falhas mostram só a terracota gasta de baixo (nada do mosaico)
	float cover = 1.0;
	vec3 ash_col = ash * (0.86 + 0.12 * fine + 0.1 * n);
	float scuff = smoothstep(0.64, 0.8, fire_fbm(p * 0.05 + 9.0)) * (0.5 + 0.5 * fine);
	ash_col = mix(ash_col, terracotta * (0.85 + 0.2 * n), scuff * 0.42);
	float lum = dot(m.rgb, vec3(0.3, 0.59, 0.11));
	float front = start_y + speed * max(sweep, 0.0) - lag * exp(-pow(p.x / lag_w, 2.0));
	float edge = front + (n - 0.5) * 46.0;
	float revealed = sweep < 0.0 ? 0.0 : smoothstep(edge + 8.0, edge - 10.0, p.y);
	// crista: a cinza empurrada se amontoa logo à frente das frentes
	float ridge = sweep < 0.0 ? 0.0 : exp(-pow((p.y - edge - 14.0) / 16.0, 2.0)) * (1.0 - revealed);
	// resto no rejunte (as pedras escuras finas) depois da varredura
	float grout = (1.0 - smoothstep(0.2, 0.34, lum)) * 0.55;
	float a = mix(cover, grout, revealed);
	a = clamp(a + ridge * 0.35, 0.0, 1.0);
	vec3 col = m.rgb;
	// fosco na luta: menos saturado e menos contraste, como pedra empoeirada
	vec3 grey = vec3(lum);
	col = mix(col, mix(grey, col, 0.55) * 0.86 + ash * 0.1, matte);
	col = mix(col, ash_col * (1.0 - ridge * 0.06), a);
	COLOR = vec4(col, m.a);
}
