shader_type canvas_item;

// Redemoinho do Ginásio de Cerulean (TideWhirl): a piscina se abre num funil e, na margem, um cordão de raia fecha a roda da
// regra em volta do piso molhado. Tudo na grade de px de arte, em passos. O centro local é o do redemoinho.

#include "res://shaders/scenery_common.gdshaderinc"

uniform vec2 shore = vec2(32.0, 0.0); // margem marcada, em px de arte a partir do centro
uniform float ring = 23.0; // raio da regra, em px de arte
uniform float clock = 0.0;
uniform float grow = 1.0; // 0 = água parada, 1 = aberto
uniform float pull = 0.0; // 0..1 enquanto leva o jogador

// As mesmas cores da piscina (WATER, SHALLOW e FOAM do terreno) e três fundos abaixo delas.
const vec3 POOL[7] = vec3[7](vec3(0.020, 0.047, 0.110), vec3(0.043, 0.106, 0.227), vec3(0.082, 0.208, 0.400), vec3(0.138, 0.342, 0.600), vec3(0.208, 0.482, 0.776), vec3(0.445, 0.699, 0.894), vec3(0.632, 0.844, 0.980));
const vec3 WHITE = vec3(0.945, 0.985, 1.0);
const vec3 INK = vec3(0.075, 0.090, 0.165);
const vec3 RED[3] = vec3[3](vec3(0.560, 0.110, 0.170), vec3(0.850, 0.230, 0.240), vec3(1.0, 0.560, 0.480));
const vec3 PALE[3] = vec3[3](vec3(0.560, 0.660, 0.760), vec3(0.900, 0.950, 0.970), vec3(1.0));
const vec3 GOLD[3] = vec3[3](vec3(0.750, 0.420, 0.080), vec3(1.0, 0.790, 0.160), vec3(1.0, 0.950, 0.640));
const float R = 18.0; // cabe nos 3 × 3 tiles de água, fora da borda de azulejo
const float FLOATS = 18.0;

varying vec2 local;

void vertex() {
	local = VERTEX;
}

// Boia redonda de 5 px com contorno e luz no alto à esquerda.
vec4 bead(vec2 q, vec3 c[3]) {
	float d = max(max(abs(q.x), abs(q.y)), (abs(q.x) + abs(q.y)) * 0.72);
	if (d > 3.2) return vec4(0.0);
	if (d > 2.3) return vec4(INK, 1.0);
	return vec4(c[q.x + q.y < -1.2 ? 2 : (q.x + q.y > 1.6 ? 0 : 1)], 1.0);
}

void fragment() {
	ivec2 ap = ivec2(floor(local / SC_PX));
	vec2 p = vec2(ap) + 0.5;
	float b = sc_bayer(ap);
	float st = floor(clock * 10.0) / 10.0;
	vec4 col = vec4(0.0);
	// ---- funil
	vec2 e = p * vec2(1.0, 1.14);
	float r = length(e);
	float turn = fract(atan(e.y, e.x) / 6.2831853 + 1.0);
	float open = R * grow;
	float edge = open + (sc_noise(vec2(turn * 14.0, st * 1.6), 1851) - 0.5) * 3.0;
	if (grow > 0.0 && r < edge) {
		float k = r / max(open, 1.0);
		float arm = fract(turn * 3.0 - log(max(r, 1.0)) * 0.95 - st * (0.85 + pull * 1.6));
		// Degraus do funil: a parede de baixo pega luz, a de cima fica na sombra.
		float depth = k * 5.0 + (e.y > 0.0 ? 0.55 : -0.25) + (b - 0.5) * 0.5;
		int tone = int(clamp(floor(depth), 0.0, 4.0));
		vec3 w = POOL[tone];
		float thick = 0.10 + 0.16 * k + pull * 0.16;
		if (k > 0.20) {
			if (arm < thick) w = k > 0.52 ? WHITE : POOL[6];
			else if (arm < thick + 0.10) w = k > 0.52 ? POOL[6] : POOL[4];
			else if (arm > 0.90) w = POOL[max(tone - 1, 0)];
		}
		if (r > edge - 1.2) w = sc_noise(vec2(turn * 30.0, st), 1852) > 0.32 ? WHITE : POOL[5];
		col = vec4(w, 1.0);
		// Boia de salva-vidas presa na corrente: dá a volta e afunda a cada ciclo.
		float trip = fract(st * 0.22);
		float br = open * (0.86 - trip * 0.62);
		float ba = 6.2831853 * (st * 0.55 + trip * trip * 1.2);
		vec2 q = floor(e - vec2(cos(ba), sin(ba)) * br + 0.5);
		float bd = length(q);
		if (grow >= 1.0 && trip < 0.88) {
			if (bd < 4.6 && bd > 1.2) {
				bool red = fract(atan(q.y, q.x) / 6.2831853 * 2.0 + st * 0.7) < 0.5;
				vec3 lc = red ? RED[q.y < 0.0 ? 2 : 1] : PALE[q.y < 0.0 ? 2 : 1];
				col.rgb = bd > 3.7 || bd < 1.9 ? INK : lc;
			}
		}
	} else if (grow > 0.0 && max(abs(p.x), abs(p.y)) < 20.0) {
		// Fora do funil a água é a da piscina, com vincos que correm para dentro.
		float wave = fract((r - open) / 5.0 + st * 0.9);
		if (r < open + 7.0 && wave < 0.20 && sc_noise(vec2(turn * 11.0, floor((r - open) / 5.0 + st * 0.9)), 1853) > 0.46) col = vec4(b < 0.5 ? POOL[6] : POOL[5], 1.0);
	}
	// ---- margem
	vec2 s = p - shore;
	vec2 dir = -sign(shore) * step(vec2(1.0), abs(shore)); // para a água
	float along = dot(s, dir);
	float side = abs(dot(s, vec2(-dir.y, dir.x)));
	float sr = length(s);
	bool ground = along < 8.0;
	if (sr < ring - 1.0 && ground && col.a == 0.0) {
		// Piso molhado: poça em manchas, mais cheia perto da água, com a linha de espuma da última onda.
		float reach = sc_noise(p / 6.0, 1854) * 0.8 + (along + ring) / (ring + 8.0) * 0.7;
		if (reach > 0.72 && reach > 0.72 + (1.0 - grow)) col = vec4(b < 0.5 ? POOL[4] : POOL[3], b < 0.5 ? 0.55 : 0.42);
		float swash = 3.5 - abs(fract(st * 0.35) - 0.5) * 9.0 + (sc_noise(vec2(dot(s, vec2(-dir.y, dir.x)) / 4.0, 1.0), 1855) - 0.5) * 5.0;
		if (abs(along - swash) < 0.8) col = vec4(WHITE, 0.9);
		// Três vês que andam para a água.
		float v = along + side * 0.8 + 16.0;
		float beat = mod(floor(st * 6.0), 8.0);
		if (side < 6.5 && v > 2.0 && v < 26.0) {
			float m = mod(v - beat, 8.0);
			if (m < 2.0) col = vec4(GOLD[1], 1.0);
			else if (m < 3.0) col = vec4(GOLD[0], 1.0);
		}
	}
	// Cordão de raia: corda e boias vermelhas e brancas; uma luz dourada corre por elas até o lado da água.
	if (abs(sr - ring) < 0.8 && grow > 0.3) col = vec4(b < 0.5 ? INK : POOL[2], 1.0);
	float place = fract(atan(s.y, s.x) / 6.2831853 + 1.0) * FLOATS;
	for (int o = -1; o <= 1; o++) {
		float n = mod(floor(place) + float(o), FLOATS);
		if ((n + 0.5) / FLOATS > grow) continue;
		float a = (n + 0.5) / FLOATS * 6.2831853;
		vec2 c = floor(vec2(cos(a), sin(a)) * ring + shore) + 0.5;
		if (dot(c - shore, dir) > 8.0) c.y -= floor(mod(st * 2.5 + n * 0.5, 2.0)); // as que boiam sobem e descem 1 px
		float near = floor((1.0 - dot(normalize(c - shore), dir)) * 4.0); // 0 do lado da água, 7 atrás
		bool lit = mod(floor(st * 8.0) + near, 9.0) < 2.0 || pull > 0.0;
		vec4 f = lit ? bead(p - c, GOLD) : (mod(n, 2.0) < 1.0 ? bead(p - c, RED) : bead(p - c, PALE));
		if (f.a > 0.0) col = f;
	}
	if (col.a <= 0.0) discard;
	COLOR = col;
}
