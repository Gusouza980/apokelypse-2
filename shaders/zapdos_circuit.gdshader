shader_type canvas_item;

// A fiação do piso da Usina da Ilha do Trovão (roteiro "Zapdos — A Carga do Raio", plano
// docs/plans/2026-12-11-correcoes-2.md, item 4). A textura (assets/arena/zapdos/circuit.png, 1 texel = 1 px
// de arte = 2 px de mundo) não tem cor: R = quando a carga chega naquele texel (fração da janela do tipo),
// G = tipo (60 lado da calha, 120 meio, 180 nó, 240 emblema). Aqui só se decide a cor de cada texel no
// instante `now`, sempre da paleta (branco, amarelo, cobre, latão fosco), sem degradê: a frente da carga é
// branca por 3 quadros, depois amarela; o crepitar troca texels por branco em blocos; a luta fica em
// latão fosco com um anel de cobre que corre devagar para fora. A onda de choque do raio é um anel de
// 1 texel branco + 2 amarelos, rasterizado na grade de arte. GL Compatibility.

uniform float now = 0.0;
uniform vec2 code_t = vec2(3.1, 6.1);
uniform vec2 emblem_t = vec2(5.9, 7.0);
uniform float power = 1.0;      // 0: tudo apagado (antecipação, blackout)
uniform float settle = -1.0;    // s desde a última acesa do fim (>= 0: modo assentado / luta)
uniform float flicker = 0.0;    // 0..1 crepitar da carga
uniform float shock_r = -1.0;   // raio da onda de choque (px de mundo); < 0 sem onda
uniform float pulse_t = 0.0;    // relógio do pulso fosco
uniform vec2 tex_size = vec2(352.0);
uniform vec4 c_white : source_color = vec4(0.910, 0.957, 1.0, 1.0);
uniform vec4 c_yellow : source_color = vec4(1.0, 0.882, 0.302, 1.0);
uniform vec4 c_copper : source_color = vec4(0.753, 0.478, 0.243, 1.0);
uniform vec4 c_amber : source_color = vec4(0.490, 0.416, 0.235, 1.0);

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 texel = floor(UV * tex_size);
	vec4 m = texture(TEXTURE, (texel + 0.5) / tex_size);
	vec2 p = texel - tex_size * 0.5 + 0.5;
	float d = length(p) * 2.0;
	vec4 col = vec4(0.0);
	if (m.a > 0.5) {
		float kind = floor(m.g * 255.0 / 60.0 + 0.5);
		bool emblem = kind > 3.5;
		bool core = kind > 1.5;
		vec2 win = emblem ? emblem_t : code_t;
		float arr = mix(win.x, win.y, (m.r * 255.0 - 1.0) / 254.0);
		if (settle >= 0.0) {
			// a última acesa e o brilho fosco da luta
			if (settle < 0.05) {
				col = c_white;
			} else if (settle < 0.3) {
				col = core || emblem ? c_yellow : c_copper;
			} else if (settle < 0.45) {
				bool odd = mod(texel.x + texel.y, 2.0) > 0.5;
				col = core || emblem ? (odd ? c_yellow : c_amber) : (odd ? c_copper : vec4(0.0));
			} else {
				col = core ? c_amber : vec4(0.0);
				if (emblem) {
					col = mod(texel.x + texel.y, 2.0) > 0.5 ? c_amber : vec4(0.0);
				}
				// pulso: um anel de cobre que corre devagar do altar para a borda
				float ring = mod(pulse_t * 70.0, 520.0);
				if (core && abs(d - ring) < 6.0) {
					col = c_copper;
				}
			}
		} else if (power > 0.5) {
			float age = now - arr;
			if (age >= 0.0) {
				if (age < 0.05) {
					col = c_white;
				} else {
					// a calha acende inteira em amarelo; as bordas esfriam para cobre depois de 0,4 s
					col = core || emblem || age < 0.4 ? c_yellow : c_copper;
					// crepitar: blocos de 3 texels piscam brancos (troca a cada 5 quadros)
					float h = hash(floor(texel / 3.0) + floor(now * 12.0) * 1.7);
					if (core && h < 0.07 * flicker) {
						col = c_white;
					}
				}
			}
		}
	}
	if (shock_r > 0.0 && d < 352.0) {
		float dd = d - shock_r;
		if (abs(dd) < 1.0) {
			col = c_white;
		} else if (dd < -1.0 && dd > -5.0) {
			col = c_yellow;
		}
	}
	if (col.a < 0.5) {
		discard;
	}
	COLOR = col;
}
