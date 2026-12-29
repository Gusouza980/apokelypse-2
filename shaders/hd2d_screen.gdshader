shader_type canvas_item;
render_mode unshaded;

// Estilo HD-2D (plano 2026-12-09-hd2d-nivel-1, T2/T3): UM passe de tela sobre o mundo, numa CanvasLayer abaixo da HUD.
// Lê a cópia da tela com mipmaps (o Compatibility gera os níveis com desfoque) e faz, na mesma leitura:
//   1. tilt-shift: o nível de mip cresce com a distância vertical ao centro (faixa nítida no jogador);
//   2. bloom (T3): limiar de brilho sobre três níveis largos do mesmo mipmap, sem passe extra. O nível mais largo
//      faz o halo que "ilumina" o chão em volta de fogo e projéteis (no lugar de uma luz por entidade);
//   3. grade: contraste, saturação e um leve calor;
//   4. copas em primeiro plano (nível 2, plano 2026-12-29-hd2d-nivel-2-floresta, P3): só com `canopy` > 0.
// O glow nativo do WorldEnvironment foi testado e não aparece em 2D no Compatibility (plano, Registro).
// A força é relativa à altura da tela (res_lod = log2(altura / 720)), então vale igual em 720p e 1080p.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;

uniform float res_lod = 0.0;          // log2(altura da tela / 720), posto pelo script
uniform float focus_y = 0.5;          // centro da faixa nítida (fração da altura)
uniform float focus_half = 0.15;      // meia altura da faixa nítida
uniform float blur_ramp = 0.30;       // distância até o desfoque máximo
uniform float blur_lod = 2.0;         // nível de mip no desfoque máximo (em 720p)

uniform float bloom_threshold = 0.74; // brilho (canal máximo) a partir do qual acende; só o excesso brilha
uniform float bloom_strength = 0.9;
uniform vec3 bloom_tint = vec3(1.0, 0.9, 0.78);

uniform float contrast = 1.06;
uniform float saturation = 1.16;
uniform vec3 warmth = vec3(1.03, 1.0, 0.95);

// Copas em primeiro plano: folhagem procedural presa às bordas, sem leitura de textura. Fica numa camada mais perto da câmera
// que o chão, então corre mais depressa que ele (o script manda o deslocamento já com o parallax). Os tamanhos das células são
// divisores de 6144 px (Hd2dStyle.CANOPY_WRAP): o desenho emenda quando o deslocamento dá a volta.
uniform float canopy = 0.0;               // 0 = desligado (Clássico e outros mapas), 1 = inteiro
uniform vec2 canopy_shift = vec2(0.0);    // posição da camada no centro da tela, em px lógicos
uniform vec2 canopy_view = vec2(1280.0, 720.0); // tamanho lógico da tela
uniform float canopy_scale = 1.0;         // px da camada por px lógico (inverso do zoom da câmera)
const vec2 CANOPY_REACH = vec2(178.0, 124.0); // até onde a folhagem pode entrar, a partir de cada borda
const float CANOPY_MIN = 0.3;             // abaixo desta proximidade nunca há folha: nem calcula
const vec3 LEAF_DARK = vec3(0.022, 0.058, 0.046);
const vec3 LEAF_LIT = vec3(0.3, 0.52, 0.18);

float leaf_hash(ivec2 c, int seed) {
	uint h = uint(c.x) * 374761393u + uint(c.y) * 668265263u + uint(seed) * 2246822519u;
	h = (h ^ (h >> 13u)) * 1274126177u;
	return float((h ^ (h >> 16u)) & 0xffffu) / 65535.0;
}

float leaf_noise(vec2 p, int mask, int seed) {
	ivec2 c = ivec2(floor(p));
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	ivec2 m = ivec2(mask);
	return mix(mix(leaf_hash(c & m, seed), leaf_hash((c + ivec2(1, 0)) & m, seed), f.x),
		mix(leaf_hash((c + ivec2(0, 1)) & m, seed), leaf_hash((c + ivec2(1, 1)) & m, seed), f.x), f.y);
}

// Cor (rgb) e cobertura (a) da folhagem; `near` = 0 longe da borda, 1 na borda, até 1,4 no canto. Uma folha por célula, em forma
// de lente e caída para baixo; ela cresce com a densidade do lugar, então entra e sai da tela inteira, sem corte reto.
vec4 canopy_leaf(vec2 px, float near) {
	vec2 p = px * canopy_scale + canopy_shift;
	p.x += sin(TIME * 0.8 + px.y * 0.012) * 1.6; // brisa
	float dense = near - CANOPY_MIN - 0.62 * (1.0 - leaf_noise(p / 192.0, 31, 7)); // o ruído largo decide onde há galho e onde há vão
	if (dense <= 0.0) {
		return vec4(0.0);
	}
	float grow = smoothstep(0.0, 0.3, dense);
	float mass = smoothstep(0.2, 0.55, dense); // miolo fechado, atrás das folhas
	vec4 res = vec4(LEAF_DARK * mass, mass);
	vec2 q = p / 48.0 - 0.5;
	ivec2 c = ivec2(floor(q));
	vec2 f = fract(q);
	for (int i = 0; i < 4; i++) {
		ivec2 o = ivec2(i & 1, i >> 1);
		float r = leaf_hash((c + o) & ivec2(127), 23);
		float r2 = fract(r * 37.0);
		float r3 = fract(r * 311.0);
		vec2 d = f - vec2(o) - (vec2(r, r2) - 0.5) * 0.5;
		vec2 dir = normalize(vec2(r3 * 2.0 - 1.0, 0.25 + r2 * 0.6));
		float u = dot(d, dir) / (0.3 + 0.42 * grow);
		float v = d.x * dir.y - d.y * dir.x;
		float g = 0.32 * grow * (1.0 - u * u) - abs(v);
		float a = smoothstep(0.0, 0.13, g);
		// Metade de cima da folha pega sol, a de baixo fica na sombra; a nervura separa as duas.
		float lit = mix(0.25, 1.0, smoothstep(-0.07, 0.07, v * sign(dir.x))) * (0.35 + 0.65 * r) * (0.75 - 0.25 * u);
		res = mix(res, vec4(mix(LEAF_DARK, LEAF_LIT, lit), 1.0), a);
	}
	return res;
}

// Parte brilhante: peso quadrático do excesso sobre o limiar, para chão claro (mosaico, areia) quase não brilhar e o
// miolo do fogo brilhar inteiro.
vec3 bright_part(vec3 c) {
	float m = max(c.r, max(c.g, c.b));
	float w = clamp((m - bloom_threshold) / (1.0 - bloom_threshold), 0.0, 1.0);
	return c * w * w;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	float d = abs(uv.y - focus_y);
	float blur = smoothstep(focus_half, focus_half + blur_ramp, d);
	vec3 col = textureLod(screen_tex, uv, blur * (blur_lod + res_lod)).rgb;

	vec3 glow = bright_part(textureLod(screen_tex, uv, 2.0 + res_lod).rgb) * 0.5;
	glow += bright_part(textureLod(screen_tex, uv, 3.5 + res_lod).rgb) * 0.35;
	glow += bright_part(textureLod(screen_tex, uv, 5.0 + res_lod).rgb) * 0.3;
	// Mistura "tela" (1 - (1-a)(1-b)): o brilho nunca estoura o que já é claro.
	col = 1.0 - (1.0 - col) * (1.0 - clamp(glow * bloom_tint * bloom_strength, 0.0, 1.0));

	col = (col - 0.5) * contrast + 0.5;
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(lum), col, saturation) * warmth;
	col = clamp(col, 0.0, 1.0);

	if (canopy > 0.0) {
		vec2 px = (uv - 0.5) * canopy_view;
		vec2 e = max(1.0 - (canopy_view * 0.5 - abs(px)) / CANOPY_REACH, 0.0);
		float near = length(e);
		if (near > CANOPY_MIN) {
			vec4 leaf = canopy_leaf(px, near);
			col = mix(col, leaf.rgb / max(leaf.a, 0.001), leaf.a * 0.92 * canopy);
		}
	}
	COLOR = vec4(col, 1.0);
}
