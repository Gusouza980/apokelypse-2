shader_type canvas_item;

// O chão da Câmara Funda das Ilhas Espuma (roteiro "Articuno — O Gelo que Respira", plano
// docs/plans/2026-12-11-articuno-pixel-art.md). A textura (assets/arena/articuno/frost.png, 1 texel = 1 px
// de arte = 2 px de mundo) não tem cor: R = quando a geada chega ao texel (fração da janela frost_t),
// G = desenho das penas (0, 1/3, 2/3, 1), B = lago (1) ou rocha (0), A = 0 fora do disco, 64–255 nas
// duas faixas da corrente sob o gelo (posição através da faixa). Aqui só se decide a cor de cada texel,
// sempre da paleta da arena e sem degradê: a corrente (riscos que andam), a geada crescendo (frente
// branca e ciano, corpo em geada) e assentada (fosca, depois da varredura), o anel do gelo que canta
// (e o anel de pressão das asas), a névoa da expiração em 3 faixas de xadrez e as cintilações da luta.
// Onde não há nada a desenhar, descarta (o chão é a arte de grotto.png, por baixo). GL Compatibility.

uniform float frost_now = 0.0;       // relógio da geada (s do roteiro)
uniform vec2 frost_t = vec2(4.3, 8.4);
uniform float settle = -1.0;         // s desde a varredura do fim (>= 0: assentando / luta)
uniform float settle_for = 0.5;
uniform float flow = 0.0;            // px de arte que a corrente já andou
uniform float ring_r = -1.0;         // raio do anel (px de mundo); < 0 sem anel
uniform vec2 ring_at = vec2(0.0);    // centro do anel (px de mundo, local à arena)
uniform int ring_step = 0;           // 0 cheio, 1 meio, 2 fraco
uniform float mist = -1.0;           // 0..1 a névoa rolando do norte para o sul; < 0 sem névoa
uniform float glint_t = 0.0;         // relógio das cintilações (luta)
uniform vec2 oval_c = vec2(24.0, -40.0);
uniform vec2 oval_r = vec2(120.0, 84.0);
uniform vec2 tex_size = vec2(352.0);
uniform vec4 c_rock1 : source_color = vec4(0.122, 0.173, 0.271, 1.0);   // #1f2c45
uniform vec4 c_frost0 : source_color = vec4(0.310, 0.416, 0.580, 1.0);  // #4f6a94
uniform vec4 c_ice1 : source_color = vec4(0.247, 0.494, 0.651, 1.0);    // #3f7ea6
uniform vec4 c_ice2 : source_color = vec4(0.435, 0.663, 0.800, 1.0);    // #6fa9cc
uniform vec4 c_frost1 : source_color = vec4(0.659, 0.824, 0.910, 1.0);  // #a8d2e8
uniform vec4 c_snow : source_color = vec4(0.863, 0.925, 0.965, 1.0);    // #dcecf6
uniform vec4 c_light_a : source_color = vec4(0.949, 0.984, 1.0, 1.0);   // #f2fbff
uniform vec4 c_light_b : source_color = vec4(0.624, 0.953, 1.0, 1.0);   // #9ff3ff

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 texel = floor(UV * tex_size);
	vec4 m = texture(TEXTURE, (texel + 0.5) / tex_size);
	if (m.a < 0.002) {
		discard;
	}
	vec2 p = texel - tex_size * 0.5 + 0.5; // px de arte, centro da arena
	bool lake = m.b > 0.5;
	bool odd = mod(texel.x + texel.y, 2.0) > 0.5;
	float lvl = floor(m.g * 3.0 + 0.5);
	vec4 col = vec4(0.0);

	// a corrente sob o gelo: riscos de 1 px que andam de oeste para leste, cada fileira no seu passo
	float band_a = m.a * 255.0;
	if (lake && band_a > 60.0) {
		float row = floor((band_a - 64.0) / 191.0 * 34.0);
		if (hash(vec2(row, 1.0)) < 0.5) {
			float fx = texel.x - floor(flow * (0.6 + 0.8 * hash(vec2(row, 3.0))));
			float cell = floor(fx / 26.0);
			float lx = fx - cell * 26.0;
			float h = hash(vec2(cell, row));
			float start = floor(hash(vec2(cell + 7.1, row)) * 12.0);
			float len = 4.0 + floor(hash(vec2(cell, row + 3.3)) * 10.0);
			if (h < 0.7 && lx >= start && lx < start + len) {
				col = h < 0.32 ? c_ice1 : c_rock1;
				if (h < 0.1 && lx == start) {
					col = c_snow; // uma bolha levada pela corrente
				}
			}
		}
	}

	// a geada em penas
	float arr = mix(frost_t.x, frost_t.y, m.r);
	float age = frost_now - arr;
	if (lvl > 0.5 && age >= 0.0) {
		vec2 o = (p * 2.0 - oval_c) / oval_r;
		bool lit = lake && dot(o, o) < 1.0; // dentro do oval de luz do teto
		bool swept = settle >= 0.0 && p.y < -176.0 + settle / settle_for * 352.0;
		vec4 f = col;
		if (!swept) {
			// crescendo: frente branca, depois ciano, corpo em geada
			if (age < 0.05) {
				f = c_light_a;
			} else if (age < 0.25) {
				f = c_light_b;
			} else if (lake) {
				f = lvl > 2.5 ? c_frost1 : (lvl > 1.5 ? c_ice2 : (odd ? c_frost0 : col));
			} else {
				f = lvl > 1.5 ? c_frost0 : (odd ? c_frost0 : col);
			}
		} else if (settle < settle_for && p.y > -176.0 + settle / settle_for * 352.0 - 9.0) {
			f = c_light_a; // a varredura do fim
		} else if (lake) {
			// assentada, fosca
			f = lvl > 2.5 ? (lit ? c_snow : c_frost1) : (lvl > 1.5 ? (lit ? c_ice2 : c_frost0) : col);
		} else {
			f = lvl > 1.5 ? c_frost0 : col;
		}
		col = f;
	}

	// cintilações da luta: texels que acendem e apagam em degraus
	if (lake && settle > settle_for) {
		vec2 cell = floor(texel / 12.0);
		float ph = glint_t / 0.6 + hash(cell) * 7.0;
		float slot = floor(ph);
		if (hash(cell + slot * 1.7) < 0.1) {
			vec2 at = cell * 12.0 + floor(vec2(hash(cell + slot), hash(cell + slot + 3.1)) * 12.0);
			if (abs(texel.x - at.x) < 0.5 && abs(texel.y - at.y) < 0.5) {
				float u = ph - slot;
				col = u < 0.34 ? c_light_a : (u < 0.67 ? c_light_b : c_ice2);
			}
		}
	}

	// a névoa fria da expiração: 3 faixas de tufos que rolam para o sul (a frente em arco, mais adiantada
	// no meio), em xadrez no miolo e pontilhado na beirada; os tufos encolhem enquanto ela se desfaz
	if (mist >= 0.0) {
		for (int j = 0; j < 3; j++) {
			float front = -200.0 + (mist * 1.25 - float(j) * 0.13) * 400.0;
			bool on = false;
			bool core = false;
			for (int i = -1; i <= 1; i++) {
				vec2 c = vec2(floor(p.x / 16.0) + float(i), float(j));
				float h1 = hash(c);
				float h2 = hash(c + 5.3);
				float h3 = hash(c + 9.1);
				float cx = (c.x + 0.5 + (h1 - 0.5) * 0.6) * 16.0;
				float cy = front - 0.0016 * cx * cx + (h2 - 0.5) * 16.0 + floor(sin(mist * 18.0 + h1 * 6.28) * 2.0);
				vec2 q = (p - vec2(cx, cy)) / (vec2(9.0 + 7.0 * h3, 3.0 + 4.0 * h2) * (1.0 - 0.6 * mist));
				float e = dot(q, q);
				if (e < 1.0) {
					on = true;
					core = core || e < 0.45;
				}
			}
			if (on && (core ? odd : (mod(texel.x, 2.0) < 0.5 && mod(texel.y, 2.0) < 0.5))) {
				col = j == 0 ? c_frost1 : c_frost0;
			}
		}
	}

	// o anel do gelo que canta (2 px de arte), em 3 degraus de brilho
	if (ring_r > 0.0) {
		float dd = length(p * 2.0 - ring_at) - ring_r;
		if (abs(dd) < 2.0) {
			if (ring_step == 0) {
				col = lake || odd ? c_light_b : col;
			} else if (ring_step == 1) {
				col = lake ? (odd ? c_light_b : c_ice2) : (odd ? c_ice2 : col);
			} else if (odd) {
				col = lake ? c_ice2 : col;
			}
		}
	}

	if (col.a < 0.5) {
		discard;
	}
	COLOR = vec4(col.rgb, 1.0);
}
