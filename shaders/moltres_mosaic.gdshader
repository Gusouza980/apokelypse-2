shader_type canvas_item;

// O mosaico do campo do Estádio das Cinzas com a camada de cinza por cima (plano
// 2026-12-04-moltres-ultima-volta-da-chama, revisão pixel art). Antes da batida de asas o chão parece só
// gasto: cinza clara com falhas onde aparece a terracota. Na batida, duas frentes baixas varrem o piso
// para o sul, uma de cada lado do parceiro (o meio fica para trás e fecha por último); a cinza se
// acumula numa crista na frente e sobra no rejunte. Na luta o desenho fica fosco (matte, em 4 degraus).
// Pixel art: tudo decidido por texel do mosaico (2 px de mundo), cinza em 3 tons chapados, frente e
// crista com borda em Bayer, sem degradê. GL Compatibility.

#include "res://shaders/fire_pixel.gdshaderinc"

uniform float sweep = -1.0;     // s desde a batida de asas (< 0: ainda coberto)
uniform float speed = 760.0;    // px/s das frentes
uniform float start_y = -300.0; // de onde as frentes partem (norte do campo)
uniform float lag = 150.0;      // quanto o meio (onde está o parceiro) fica para trás
uniform float lag_w = 70.0;
uniform float matte = 0.0;      // 0 desenho vivo, 1 fosco da luta
uniform float half_size = 288.0;

const vec3 ASH_HI = vec3(0.878, 0.855, 0.816);  // #e0dad0 (a crista)
const vec3 ASH0 = vec3(0.780, 0.749, 0.714);    // #c7bfb6
const vec3 ASH1 = vec3(0.698, 0.667, 0.635);    // #b2aaa2
const vec3 ASH2 = vec3(0.604, 0.573, 0.549);    // #9a928c
const vec3 WORN0 = vec3(0.667, 0.561, 0.498);   // #aa8f7f (terracota gasta sob a cinza)
const vec3 WORN1 = vec3(0.624, 0.467, 0.388);   // #9f7763

void vertex() {
	fp_world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 cell = floor(UV * half_size);
	vec2 p = (cell + 0.5) * 2.0 - half_size;
	vec4 m = texture(TEXTURE, (cell + 0.5) / half_size);
	float bay = fp_bayer(cell);
	float n = fire_fbm(p * 0.018);
	float fine = fp_hash(cell);
	// cinza: camada irregular em 3 tons; nas falhas aparece só a terracota gasta de baixo (nada do mosaico)
	float tone = n + (fine - 0.5) * 0.16;
	vec3 ash_col = tone > 0.56 ? ASH0 : (tone > 0.4 ? ASH1 : ASH2);
	float scuff = fire_fbm(p * 0.05 + 9.0) + (bay - 0.5) * 0.08;
	if (scuff > 0.69) {
		ash_col = scuff > 0.76 ? WORN1 : WORN0;
	}
	float lum = dot(m.rgb, vec3(0.3, 0.59, 0.11));
	// fosco na luta: menos saturado e menos contraste, como pedra empoeirada (a paleta inteira desloca)
	float mt = floor(clamp(matte, 0.0, 1.0) * 4.0 + 0.5) / 4.0;
	vec3 col = mix(m.rgb, mix(vec3(lum), m.rgb, 0.55) * 0.86 + ASH0 * 0.1, mt);
	if (sweep < 0.0) {
		col = ash_col;
	} else {
		float front = start_y + speed * sweep - lag * exp(-pow(p.x / lag_w, 2.0));
		float edge = front + (n - 0.5) * 46.0;
		float ahead = p.y - edge; // > 0: a frente ainda não chegou
		if (ahead > (bay - 0.5) * 12.0) {
			// crista: a cinza empurrada se amontoa logo à frente
			col = ahead < 8.0 + bay * 10.0 ? ASH_HI : ash_col;
		} else if (lum > 0.3 && lum < 0.42 && m.r - m.b < 0.2 && fine < 0.5) {
			// resto de cinza no rejunte depois da varredura
			col = ASH2;
		}
	}
	COLOR = vec4(col, m.a);
}
