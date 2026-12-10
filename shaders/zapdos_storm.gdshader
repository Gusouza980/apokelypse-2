shader_type canvas_item;

// O tempo sobre a Usina da Ilha do Trovão (roteiro "Zapdos — A Carga do Raio", plano
// docs/plans/2026-12-11-correcoes-2.md, item 4): chuva fina em diagonal, em pixels de arte (gotas de
// 5 px em escada, cor da paleta, sem transparência suave); na carga ela sobe de volta em fiapos de
// faísca amarelos; e a sombra das nuvens que giram para o centro, em xadrez (dither de 50%), nunca em
// alfa contínuo. Um quad só sobre a arena (sem ler a tela). Tudo em passos de 1 px de arte. GL Compatibility.

uniform float now = 0.0;
uniform float rain = 1.0;     // densidade da chuva (0 desliga)
uniform float rise = 0.0;     // 1: a chuva vira faísca subindo
uniform float swirl = 0.0;    // 0..1 sombra das nuvens girando (o script dá em degraus)
uniform float light = 1.0;
uniform vec4 c_rain : source_color = vec4(0.357, 0.427, 0.525, 1.0);   // #5b6d86
uniform vec4 c_rain_hi : source_color = vec4(0.541, 0.608, 0.698, 1.0); // #8a9bb2
uniform vec4 c_spark : source_color = vec4(1.0, 0.882, 0.302, 1.0);     // #ffe14d
uniform vec4 c_white : source_color = vec4(0.910, 0.957, 1.0, 1.0);     // #e8f4ff
uniform vec4 c_shade : source_color = vec4(0.055, 0.071, 0.125, 1.0);   // #0e1220

varying vec2 world;

void vertex() {
	world = VERTEX;
}

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 a = floor(world / 2.0);
	vec4 col = vec4(0.0);
	// sombra das nuvens girando (só até a borda da ilha), em xadrez
	if (swirl > 0.01) {
		float r = length(a);
		float ang = atan(a.y, a.x);
		float arm = sin(ang * 3.0 - r * 0.035 + floor(now * 10.0) * 0.12);
		if (r < 300.0 && arm > 1.0 - 0.4 * swirl && mod(a.x + a.y, 2.0) < 0.5) {
			col = c_shade;
			col.a = 0.999;
		}
	}
	if (rain > 0.01) {
		if (rise < 0.5) {
			// cai 5 px de arte por quadro e anda 2 para a esquerda (diagonal da gota)
			float fall = floor(now * 300.0);
			vec2 q = vec2(a.x + floor(fall * 0.4), a.y - fall);
			vec2 cell = floor(q / vec2(9.0, 23.0));
			vec2 l = q - cell * vec2(9.0, 23.0);
			if (hash(cell) < 0.5 * rain) {
				float dx = floor(hash(cell + 7.1) * 7.0) + 1.0;
				float dy = floor(hash(cell + 3.3) * 16.0);
				float k = l.y - dy;
				if (k >= 0.0 && k < 5.0 && l.x == dx + floor((4.0 - k) * 0.5)) {
					col = k < 1.0 ? c_rain_hi : c_rain;
					col.rgb *= light;
				}
			}
		} else {
			// fiapos de faísca subindo: 2 px, mais esparsos, piscam
			float up = floor(now * 150.0);
			vec2 q = vec2(a.x, a.y + up);
			vec2 cell = floor(q / vec2(13.0, 19.0));
			vec2 l = q - cell * vec2(13.0, 19.0);
			if (hash(cell) < 0.32 * rain && hash(cell + floor(now * 20.0)) < 0.8) {
				float dx = floor(hash(cell + 7.1) * 11.0) + 1.0;
				float dy = floor(hash(cell + 3.3) * 15.0);
				float k = l.y - dy;
				if (k >= 0.0 && k < 2.0 && l.x == dx) {
					col = k < 1.0 ? c_white : c_spark;
				}
			}
		}
	}
	if (col.a < 0.5) {
		discard;
	}
	COLOR = vec4(col.rgb, 1.0);
}
