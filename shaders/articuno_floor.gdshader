shader_type canvas_item;

// O chão do Passo das Fitas (plano 2026-12-04-articuno-fita-azul-da-nevasca): a arte assada
// (mirante.png) mais a neve e o gelo, tudo neste quad (uma passada, sem ler a tela).
// - drift: neve fina correndo rente ao chão (estrias que vão para a esquerda, com o vento);
// - snow: neve que cobre a terra (mais na borda, no pé do paredão e nas frestas: mask.a);
// - wake: atrás de cada estaca a neve se divide e deixa uma faixa de terra exposta;
// - sweep: as duas frentes da batida de asas varrem a neve a partir de sweep_at;
// - ice: a terra molhada congelada no centro (placa azul com o caminho marrom visível por baixo).
// GL Compatibility.

#include "res://shaders/fire_common.gdshaderinc"

const int STAKES = 12;

uniform sampler2D mask : filter_nearest; // R piso, G laje, B trilha, A acúmulo
uniform float half_size = 760.0;
uniform float drift = 0.0;
uniform float snow = 0.0;
uniform float wind_t = 0.0;
uniform vec2 stakes[STAKES];
uniform float wake = 0.0;
uniform float sweep = -1.0;    // raio (px) já varrido; < 0 sem varredura
uniform vec2 sweep_at = vec2(0.0);
uniform float ice = 0.0;
uniform vec2 ice_c = vec2(20.0, -30.0);
uniform float ice_r = 250.0;
uniform float matte = 0.0;
uniform vec2 wall_p0 = vec2(-480.0, 90.0);   // pé do paredão (o abrigo fica na sombra dele)
uniform vec2 wall_n = vec2(0.81, 0.587);     // normal da face, para dentro da arena
uniform float shelter = 0.0;     // luta: menos brilho no gelo (golpes legíveis)

varying vec2 world;

void vertex() {
	world = VERTEX;
}

void fragment() {
	vec4 base = texture(TEXTURE, UV);
	vec4 m = texture(mask, UV);
	vec2 p = world;
	vec3 col = base.rgb;
	float ground = max(m.r, m.a * 0.85);
	// --- o gelo (debaixo da neve): a terra molhada congelou (só perto da placa: barato no resto)
	float icek = 0.0;
	float ir = length((p - ice_c) * vec2(1.0, 1.18));
	if (ice > 0.001 && m.r > 0.5 && ir < ice_r + 40.0) {
		float n_ice = fire_fbm(p * 0.012 + vec2(4.0, 1.0));
		ir += (n_ice - 0.5) * 70.0;
		icek = ice * (1.0 - smoothstep(ice_r - 30.0, ice_r, ir));
		vec3 frozen = base.rgb * vec3(0.5, 0.68, 0.92) + vec3(0.1, 0.2, 0.34);
		// profundidade: manchas mais escuras e mais claras na placa
		frozen *= 0.85 + 0.3 * fire_noise(p * 0.009 + vec2(9.0, 2.0));
		// reflexo do céu em faixas diagonais e brilho especular
		float sheen = pow(0.5 + 0.5 * sin(dot(p, vec2(0.011, 0.02)) + n_ice * 4.0), 6.0);
		frozen += vec3(0.55, 0.7, 0.85) * sheen * 0.35 * (1.0 - matte * 0.6);
		// rachaduras brancas finas
		float cr = abs(fire_noise(p * 0.03 + vec2(2.0, 5.0)) - 0.5);
		float cr2 = abs(fire_noise(p * 0.07 + vec2(7.0, 1.0)) - 0.5);
		frozen = mix(frozen, vec3(0.86, 0.94, 1.0), (1.0 - smoothstep(0.0, 0.012, cr)) * 0.7 + (1.0 - smoothstep(0.0, 0.01, cr2)) * 0.35);
		// geada na borda da placa
		float rim = smoothstep(ice_r - 70.0, ice_r - 10.0, ir);
		frozen = mix(frozen, vec3(0.88, 0.93, 0.99), rim * 0.55 * (0.6 + 0.4 * fire_noise(p * 0.08)));
		col = mix(col, frozen, icek);
	}
	// --- quanto de neve pode haver aqui (a varredura e o gelo limitam; se nada, pula o resto)
	float limit = step(0.05, ground) * smoothstep(0.0, 0.15, snow);
	float crest = 0.0;
	if (sweep >= 0.0 && limit > 0.0) {
		// a varredura: duas frentes largas (mais rápidas para leste e oeste), crista branca na frente
		float dd = length((p - sweep_at) * vec2(0.72, 1.25)) + (fire_noise(p * 0.03) - 0.5) * 50.0;
		float cleared = (1.0 - smoothstep(sweep - 40.0, sweep, dd)) * step(0.5, m.r);
		limit *= mix(1.0, clamp(m.a * 0.7 - 0.1, 0.0, 1.0), cleared);
		crest = smoothstep(sweep - 90.0, sweep - 15.0, dd) * (1.0 - smoothstep(sweep, sweep + 22.0, dd)) * step(0.05, ground);
	}
	limit *= 1.0 - icek * 0.85;
	if (limit > 0.002) {
		// a neve chega com o vento de leste: manchas alongadas na horizontal, bordas macias
		float cn = fire_fbm(vec2(p.x * 0.006, p.y * 0.024) + vec2(wind_t * 0.004, 0.0)) * 0.75 + fire_noise(p * 0.05) * 0.25;
		float want = snow * (0.6 + 0.9 * m.a);
		// transição larga: a neve chega fina (a terra ainda aparece por baixo) e engrossa
		float cover = smoothstep(0.86 - want, 1.38 - want, cn + 0.3);
		// atrás de cada estaca (a sotavento, à esquerda) uma faixa de terra exposta; dos lados, a neve dividida
		float wk = 0.0;
		float bank = 0.0;
		for (int i = 0; i < STAKES && wake > 0.001; i++) {
			vec2 d = p - stakes[i];
			float run = -d.x;
			float wdt = 6.0 + run * 0.05;
			float along = (1.0 - smoothstep(60.0, 110.0, run)) * step(-4.0, run);
			wk = max(wk, along * (1.0 - smoothstep(wdt * 0.6, wdt, abs(d.y + 2.0))));
			bank = max(bank, along * smoothstep(wdt * 0.6, wdt, abs(d.y + 2.0)) * (1.0 - smoothstep(wdt, wdt + 8.0, abs(d.y + 2.0))));
		}
		cover *= 1.0 - wake * wk;
		cover = max(cover, wake * bank * 0.9) * limit;
		// ondulações esculpidas pelo vento (de leste): cristas claras, vales azulados
		float ripple = 0.5 + 0.5 * sin(p.x * 0.06 + p.y * 0.22 + fire_noise(p * 0.012) * 9.0);
		float lit = 0.55 + 0.3 * fire_noise(p * 0.05) + 0.25 * ripple;
		vec3 snow_c = mix(vec3(0.56, 0.64, 0.82), vec3(0.94, 0.96, 1.0), clamp(lit, 0.0, 1.0));
		// sobre as lajes a neve fica mais alta e lisa (a forma da laje aparece em relevo, sem recorte)
		snow_c *= 1.0 + 0.05 * m.g;
		// sombra azulada no pé da neve (lado sul de cada mancha): volume
		float below = fire_fbm(vec2(p.x * 0.006, (p.y - 5.0) * 0.024) + vec2(wind_t * 0.004, 0.0)) * 0.75 + fire_noise((p - vec2(0.0, 5.0)) * 0.05) * 0.25;
		snow_c *= 1.0 - 0.26 * clamp((below - cn) * 8.0, 0.0, 1.0);
		// e um brilho na borda de cima de cada monte (relevo)
		float above = fire_fbm(vec2(p.x * 0.006, (p.y + 5.0) * 0.024) + vec2(wind_t * 0.004, 0.0)) * 0.75 + fire_noise((p + vec2(0.0, 5.0)) * 0.05) * 0.25;
		snow_c += vec3(0.08, 0.08, 0.06) * clamp((above - cn) * 8.0, 0.0, 1.0);
		col = mix(col, snow_c, clamp(cover, 0.0, 1.0));
	}
	col = mix(col, vec3(1.0), crest * 0.95);
	// o abrigo: a sombra fria do paredão no pé dele (mais funda enquanto a nevasca dura)
	float wd = dot(p - wall_p0, wall_n);
	float wshade = (1.0 - smoothstep(10.0, 170.0, wd)) * step(0.5, m.r);
	col *= 1.0 - wshade * (0.16 + 0.22 * shelter);
	col = mix(col, col * vec3(0.8, 0.88, 1.05), wshade * 0.6);
	// --- neve fina correndo rente ao chão
	if (drift > 0.001) {
		// fitas de neve fina que serpenteiam rente ao chão
		float wav = fire_noise(vec2(p.x * 0.004, p.y * 0.02)) * 6.0;
		float s1 = fire_noise(vec2(p.x * 0.01 + wind_t * 0.9, p.y * 0.07 + wav));
		float s2 = fire_noise(vec2(p.x * 0.025 + wind_t * 2.1, p.y * 0.14 + wav * 1.3 + 3.0));
		float streak = smoothstep(0.66, 0.9, s1) * 0.55 + smoothstep(0.75, 0.95, s2) * 0.4;
		col = mix(col, vec3(0.95, 0.97, 1.0), clamp(streak * drift, 0.0, 0.75) * step(0.5, m.r));
	}
	// COLOR já vem multiplicado pela textura: não multiplicar de novo
	// opaco no quadrado todo: onde a arte é transparente o fundo (articuno_sky, por cima) cobre por
	// inteiro, e nas bordas que somem na névoa o mapa da clareira não aparece por baixo
	COLOR = vec4(col, 1.0);
}
