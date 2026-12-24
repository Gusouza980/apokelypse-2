shader_type canvas_item;

// Piso da arena do Articuno, final das Ilhas Espuma (plano docs/plans/2026-12-22-kanto-mapas-secretos.md, S3f;
// scripts/gym_arena.gd monta o quad e scripts/frost_arena_art.gd entrega as texturas). A arte é pintada fora do jogo por
// tools/paint_frost_arena.py: `art` tem 2 x 2 painéis de SIZE px: [seco | gelo] e [meta1 | meta2].
// - meta1: R = classe * 32 + fase, G = limiar da neve, B e A - 128 = a célula de 64 px que manda no pixel;
// - meta2: R, G = a célula do outro lado da junta, B > 0 na junta (por onde passa a borda do gelo).
// `state` (SIDE x SIDE, nearest) vem da mecânica a cada mudança: R = gelo da célula (1 inteiro; menos = derretendo, em
// pontilhado), G = zona de gelo do canal (1..3) / 8. O gelo cobre colunas inteiras, então a borda segue as juntas.
// Classes: 0 chão; 1 a 3 fio d'água do canal (`chan`: 1 corre e congela, 0 represado e seco); 4 água de poça; 5 fixo.
// `tide`: quanto da zona de cada canal ainda é água rasa (só a entrada usa; na luta é 0). `flow`: a água anda (1) ou parou.
// `snow`: neve acumulada, por fase da luta.
// Sem leitura de tela; GL Compatibility.

#include "res://shaders/scenery_common.gdshaderinc"

const int SIZE = 1088;
const int SIDE = 26;
const vec3 ICE_RIM = vec3(0.910, 0.976, 0.980);
const vec3 SEA_LO = vec3(0.063, 0.200, 0.255);
const vec3 SEA_HI = vec3(0.322, 0.557, 0.573);
const vec3 FOAM = vec3(0.890, 0.965, 0.945);
const vec3 SNOW_A = vec3(0.640, 0.650, 0.725);
const vec3 SNOW_B = vec3(0.870, 0.872, 0.910);

uniform vec2 center = vec2(0.0);
uniform float radius = 832.0;
uniform sampler2D art : filter_nearest, repeat_disable;
uniform sampler2D state : filter_nearest, repeat_disable;
uniform vec3 chan = vec3(1.0);
uniform vec3 tide = vec3(0.0);
uniform float flow = 1.0;
uniform float snow = 0.0;
uniform float rage = 0.0;
uniform vec3 hall = vec3(0.027, 0.043, 0.078);

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	ivec2 ap = ivec2(floor((wpos - center) / SC_PX)) + ivec2(SIZE / 2);
	vec3 col = hall;
	if (ap.x >= 0 && ap.y >= 0 && ap.x < SIZE && ap.y < SIZE) {
		vec3 dry = texelFetch(art, ap, 0).rgb;
		vec4 m1 = texelFetch(art, ap + ivec2(0, SIZE), 0);
		int code = int(m1.r * 255.0 + 0.5);
		int cls = code >> 5;
		int ph = code & 31;
		float b = sc_bayer(ap);
		int beat = int(floor(TIME * 8.0));
		col = dry;
		bool frozen = false;
		if (cls != 5) {
			vec3 iced = texelFetch(art, ap + ivec2(SIZE, 0), 0).rgb;
			vec4 m2 = texelFetch(art, ap + ivec2(SIZE, SIZE), 0);
			ivec2 cell = ivec2(int(m1.b * 255.0 + 0.5), int(m1.a * 255.0 + 0.5) - 128);
			ivec2 other = ivec2(int(m2.r * 255.0 + 0.5), int(m2.g * 255.0 + 0.5));
			vec4 st = texelFetch(state, cell, 0);
			vec4 so = texelFetch(state, other, 0);
			int zone = int(st.g * 8.0 + 0.5);
			float level = st.r;
			float beyond = so.r;
			// A entrada: a zona do canal ainda é água rasa, que congela de dentro para fora em degraus.
			bool shallow = false;
			if (zone > 0 && tide[zone - 1] > 0.0) {
				shallow = b < tide[zone - 1] || tide[zone - 1] > 0.99;
				if (shallow) {
					level = 0.0;
				}
			}
			int zo = int(so.g * 8.0 + 0.5);
			if (zo > 0 && tide[zo - 1] > 0.5) {
				beyond = 0.0;
			}
			frozen = level > 0.99 || (level > 0.0 && b < level);
			if (cls >= 1 && cls <= 3) {
				// Fio d'água do canal: represado fica seco; aberto corre (entrada) ou está congelado.
				if (chan[cls - 1] > 0.5) {
					if (tide[cls - 1] > 0.5) {
						int m = (ph + int(sc_hash(ivec2(ap.x, 3), 737) * 4.0) - (flow > 0.5 ? beat : 0)) & 7;
						col = m < 2 ? FOAM : (m < 5 ? SEA_HI : SEA_LO);
					} else {
						col = iced;
					}
				}
				frozen = frozen || chan[cls - 1] > 0.5;
			} else if (frozen) {
				col = iced;
				if (m2.b > 0.5 && beyond < 0.01) {
					col = ICE_RIM;
				}
			} else if (cls == 4) {
				// Água aberta: anéis lentos saindo do meio e brilhos que piscam em passos.
				int m = (ph - beat / 2) & 31;
				if (m < 2 && sc_hash(ap / 2, 733) < 0.6) {
					col = mix(col, SEA_HI, 0.8);
				}
				if (sc_hash(ap / 2, 734 + (beat / 3) % 5) < 0.012) {
					col = FOAM;
				}
			} else {
				if (shallow) {
					// Maré rasa correndo por cima do chão: o basalto adivinhado, espuma em passos.
					col = mix(dry, SEA_LO, 0.62);
					int sh = int(floor(float(ap.x + ap.y * 3) / 5.0)) + (flow > 0.5 ? beat : 0);
					if (sc_hash(ivec2(ap.x / 3, ap.y / 2 + sh / 2), 735) < 0.07) {
						col = sc_hash(ap, 736) < 0.5 ? FOAM : SEA_HI;
					}
					frozen = true;
				} else if (m2.b > 0.5 && beyond > 0.99) {
					col *= 0.62; // sombra da placa de gelo vizinha
				}
			}
		}
		if (!frozen) {
			// Neve: cobre primeiro o alto das colunas e as dunas; nunca o gelo nem a água.
			float sv = m1.g;
			if (sv < 0.999 && snow > sv) {
				col = snow > sv + 0.2 && b < 0.5 ? SNOW_B : SNOW_A;
			}
		}
	}
	COLOR = vec4(col, 1.0);
}
