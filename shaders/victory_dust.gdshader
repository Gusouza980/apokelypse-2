shader_type canvas_item;
render_mode unshaded;

// Poeira do desabamento (Estrada Vitória, S4v), em pixels de arte e passos. `front`: fileiras de nuvem com a crista em `line_y`; os
// recortes entre os arcos descem no máximo 4 px de arte (8 de mundo), então o que se vê é o que fere. Senão: fios que caem do teto.
#include "res://shaders/scenery_common.gdshaderinc"

uniform bool front = true;
uniform float amount = 1.0;
uniform float line_y = 0.0;
uniform vec2 body = vec2(1.0e6); // jogador: em volta dele a nuvem rareia

const vec3 TONE[5] = vec3[5](vec3(0.200, 0.155, 0.140), vec3(0.330, 0.265, 0.230), vec3(0.485, 0.400, 0.340), vec3(0.640, 0.545, 0.455), vec3(0.830, 0.745, 0.620));

const float ROW = 25.0; // px de arte entre duas fileiras

varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

// Alto de uma fileira de nuvem na coluna x: arcos largos com arcos menores montados neles. x = px abaixo do ponto mais alto,
// y = lado do arco (-1 esquerda, 1 direita), que decide a luz.
vec2 crown(float x, float size, float t, int row) {
	vec2 best = vec2(99.0, 0.0);
	for (int o = 0; o < 2; o++) {
		float w = o == 0 ? size : size * 0.42;
		float c = floor(x / w);
		for (int i = -1; i <= 1; i++) {
			ivec2 k = ivec2(int(c) + i, row * 2 + o);
			float h = sc_hash(k, 2001);
			float g = sc_hash(k, 2002);
			float r = w * (0.56 + g * 0.34);
			float d = x - (float(k.x) + 0.2 + h * 0.6) * w;
			if (abs(d) >= r) continue;
			float beat = floor(sin(t * (0.9 + h) + h * 40.0) * 1.5 + 0.5);
			float y = r - sqrt(r * r - d * d) + (o == 0 ? h * 3.0 : 1.0 + g * size * 0.34) + beat;
			if (y < best.x) best = vec2(y, d / r);
		}
	}
	return best;
}

void fragment() {
	vec2 ap = floor(world * 0.5);
	float b = sc_bayer(ivec2(ap));
	float t = floor(TIME * 8.0) / 8.0;
	vec4 col = vec4(0.0);
	if (front) {
		float y = ap.y - floor(line_y * 0.5); // para dentro da nuvem
		vec2 p = vec2(ap.x, y);
		if (y < 0.0) {
			// Pó solto à frente da crista: fiapos que sobem e se desfazem, cada vez mais ralos.
			float n = sc_noise(vec2(ap.x / 9.0 + y * 0.08, (ap.y + floor(t * 26.0)) / 7.0), 2003);
			if (n > 0.60 - y * 0.018 && b > 0.40 - y * 0.024) col = vec4(TONE[n > 0.78 ? 3 : 2], 0.9);
		} else {
			// Fileiras de nuvem, a de baixo na frente da de cima, cada uma correndo para um lado. Só a primeira toca a crista.
			float at = 0.0; // px abaixo do alto da fileira que se vê aqui
			float side = 0.0;
			int row = -1;
			for (int k = clamp(int(y / ROW), 0, 60) + 1; k >= 0 && row < 0; k--) {
				float way = (k & 1) == 0 ? 1.0 : -1.0;
				float x = ap.x + floor(t * (5.0 + sc_hash(ivec2(k, 0), 2004) * 7.0)) * way;
				vec2 c = crown(x, k == 0 ? 26.0 : 30.0 + sc_hash(ivec2(k, 1), 2004) * 34.0, t, k);
				float top = k == 0 ? clamp(c.x * 0.6, 0.0, 4.0) : float(k) * ROW - 22.0 + min(c.x, 20.0) + sc_noise(vec2(x / 47.0, float(k)), 2005) * 27.0; // a fileira sobe e desce: não vira telhado
				if (y >= top) {
					row = k;
					at = y - top;
					side = c.y;
				}
			}
			bool crest = row >= 0;
			// Luz de cima: o alto de cada fileira é creme e desce em pontilhado até o pardo; sem contorno, que é coisa de pedra.
			float fall = at / (row == 0 ? 6.0 : 9.0) + side * 0.55 + (sc_noise(p / vec2(9.0, 5.0) + vec2(t * 0.6, 0.0), 2006) - 0.5) * 1.6;
			float tone = 4.5 - fall - clamp((y - 24.0) / 110.0, 0.0, 1.0) + (b - 0.5) * 0.9;
			// Atrás da crista a nuvem é furada em pontilhado: quem ficou nela ainda se vê.
			tone = mix(tone, 2.4, clamp((y - 40.0) / 130.0, 0.0, 0.6)); // para dentro ela fecha e o relevo some
			float deep = y + (sc_noise(p / vec2(17.0, 30.0), 2008) - 0.5) * 16.0;
			float solid = 1.0 - clamp((deep - 14.0) / 22.0, 0.0, 1.0) * 0.36;
			float gap = length((ap - floor(body * 0.5) + vec2(0.0, 8.0)) * vec2(1.0, 0.85));
			if (gap < 21.0) solid = gap < 15.0 ? 0.20 : 0.42;
			if ((y >= 4.0 || crest) && b < solid) col = vec4(TONE[clamp(int(tone), 1, 4)], deep < 18.0 ? 1.0 : 0.86);
		}
	} else {
		// Fios de pó e pedrinhas do teto: colunas de 34 px que ligam e desligam, cada uma no seu tempo.
		float cx = floor(ap.x / 34.0);
		float cy = floor(ap.y / 210.0);
		ivec2 id = ivec2(int(cx), int(cy));
		float beat = t * 0.55 + sc_hash(id, 2010) * 7.0;
		float turn = floor(beat);
		float u = beat - turn;
		float k = sc_hash(ivec2(int(cx), int(cy) * 31 + int(turn)), 2011);
		if (k < 0.55) {
			float y = ap.y - cy * 210.0;
			float head = u * 300.0;
			float len = 90.0 * (1.0 - u * 0.4);
			float back = (head - y) / len; // 0 na ponta, 1 no rabo
			float x = ap.x - cx * 34.0 - 9.0 - k * 30.0 - floor((sc_noise(vec2(y / 14.0, k * 90.0), 2013) - 0.5) * 5.0);
			float wide = 1.5 + (1.0 - back) * 4.0;
			if (back > 0.0 && back < 1.0 && abs(x) < wide) {
				float g = sc_hash(ivec2(int(ap.x), int(floor((ap.y - floor(t * 60.0)) / 2.0))), 2012);
				if (g > 0.25 + back * 0.5 + abs(x) / wide * 0.3) col = vec4(TONE[g > 0.86 ? 3 : (g > 0.6 ? 2 : 1)], 0.9);
			}
		}
	}
	if (b > amount) col.a = 0.0;
	COLOR = col;
}
