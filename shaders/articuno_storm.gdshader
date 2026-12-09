shader_type canvas_item;

// A cortina da nevasca do Passo das Fitas (plano 2026-12-04-articuno-fita-azul-da-nevasca): um quad
// do tamanho da vista, em coordenadas de mundo, por cima da arena (mistura alfa, sem ler a tela).
// - density: brancura geral e cortinas de neve que correm para a esquerda, um pouco inclinadas;
// - shelter: perto do paredão a neve é rala e cai quase na vertical;
// - gap: as cortinas se abrem numa fenda vertical (onde o Articuno aparece), com as bordas mais densas;
// - east: só além do precipício (a luta: o piso e os golpes ficam legíveis).
// GL Compatibility.

#include "res://shaders/fire_common.gdshaderinc"

uniform float density = 0.0;
uniform float wind_t = 0.0;
uniform vec2 shelter_at = vec2(-215.0, 22.0);
uniform float shelter_r = 190.0;
uniform float shelter_k = 0.0;
uniform vec2 gap_at = vec2(0.0);
uniform vec2 gap_size = vec2(240.0, 260.0);
uniform float gap_k = 0.0;
uniform float east_only = 0.0;
uniform float east_x = 420.0;
uniform vec2 keep_at = vec2(0.0); // o parceiro: a nevasca o deixa legível
uniform float keep_r = 120.0;

varying vec2 world;

void vertex() {
	world = VERTEX;
}

void fragment() {
	vec2 p = world;
	// na luta a cortina só existe além do precipício: o resto da tela sai cedo
	if (east_only > 0.99 && p.x < east_x - 40.0) {
		discard;
	}
	float sh = shelter_k * (1.0 - smoothstep(shelter_r * 0.55, shelter_r, length((p - shelter_at) * vec2(1.0, 1.3))));
	// cortinas grandes inclinadas (o vento vem de leste) e estrias finas; no abrigo, quase verticais
	// (os dois padrões são calculados e misturados: misturar as coordenadas fazia anéis no abrigo)
	float big = fire_fbm(vec2(p.x * 0.0035 + wind_t * 0.55, (p.y - p.x * 0.22) * 0.012));
	vec2 f_wind = vec2(p.x * 0.012 + wind_t * 1.6, (p.y - p.x * 0.3) * 0.11);
	float fine = fire_noise(f_wind);
	float fine2 = fire_noise(f_wind * 1.9 + vec2(3.0, 7.0));
	float fall = fire_noise(vec2(p.x * 0.09, p.y * 0.012 - wind_t * 0.6));
	float curtain = smoothstep(0.38, 0.85, big);
	float streaks = mix(smoothstep(0.72, 0.95, fine) * 0.55 + smoothstep(0.8, 0.97, fine2) * 0.4, smoothstep(0.82, 0.97, fall) * 0.5, sh);
	float a = density * (0.1 + 0.55 * curtain + 0.45 * streaks);
	a *= 1.0 - 0.72 * sh;
	a *= 1.0 - 0.55 * (1.0 - smoothstep(keep_r * 0.45, keep_r, length((p - keep_at - vec2(0.0, -30.0)) * vec2(1.0, 1.2))));
	if (east_only > 0.001) {
		a *= mix(1.0, smoothstep(east_x - 40.0, east_x + 120.0, p.x), east_only);
	}
	// cortinas densas mais cinza-azuladas (profundidade), estrias claras
	vec3 col = mix(vec3(0.66, 0.73, 0.86), vec3(0.96, 0.98, 1.0), clamp(0.25 + 0.75 * streaks + 0.25 * (1.0 - curtain), 0.0, 1.0));
	a = clamp(a, 0.0, 0.86);
	// o vão entre duas cortinas onde o Articuno aparece: atrás dele a tempestade funda, escura e fria
	// (contraste para a silhueta e a luz de contorno); dos dois lados, cortinas brancas densas que
	// escorrem com o vento
	if (gap_k > 0.001) {
		vec2 g = (p - gap_at) / gap_size;
		float gx = abs(g.x + (fire_noise(vec2(p.y * 0.01, wind_t * 0.3)) - 0.5) * 0.35);
		float inner = (1.0 - smoothstep(0.4, 0.95, gx)) * (1.0 - smoothstep(0.75, 1.25, abs(g.y)));
		float flow = fire_noise(vec2(p.x * 0.045, p.y * 0.007 - wind_t * 0.9));
		float flow2 = fire_noise(vec2(p.x * 0.11 + 3.0, p.y * 0.012 - wind_t * 1.4));
		float curt = smoothstep(0.6, 0.95, gx) * (1.0 - smoothstep(1.25, 1.7, gx)) * (1.0 - smoothstep(1.0, 1.6, abs(g.y)));
		curt *= 0.55 + 0.3 * flow + 0.25 * flow2;
		vec3 deep = mix(vec3(0.13, 0.18, 0.3), vec3(0.3, 0.38, 0.52), smoothstep(-1.0, 1.0, g.y) * 0.7 + 0.3 * flow);
		col = mix(col, deep, inner * gap_k);
		a = mix(a, 0.8, inner * gap_k);
		col = mix(col, vec3(0.95, 0.97, 1.0), clamp(curt * gap_k * 1.3, 0.0, 1.0));
		a = max(a, clamp(curt * gap_k, 0.0, 0.95));
	}
	COLOR = vec4(col, a);
}
