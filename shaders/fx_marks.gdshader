shader_type canvas_item;
render_mode blend_mix, unshaded;
global uniform float attack_alpha; // opacidade dos golpes (Configurações)

// Marcas no chão que somem devagar (FireFx, camada de marcas; plano visual-agua-planta-fogo, T1).
// Pixel art em células de 2 px, em eixos do mundo (o quad pode vir girado).
// INSTANCE_CUSTOM: x = progresso 0..1, y = seed, z = parâmetro, w = modo:
//   0 chão molhado (mancha escura de borda irregular, na forma do quad, que seca da borda para o
//     centro, com brilho no começo) · 1 grama pisada (lâminas deitadas na direção do eixo x do
//     quad, que se levantam e somem) · 2 terra revirada (torrões e farelo em volta, que assentam e
//     somem)

const float PX = 2.0;

varying vec4 fx;
varying vec2 size_px;
varying vec2 axis;

void vertex() {
	fx = INSTANCE_CUSTOM;
	size_px = vec2(length(MODEL_MATRIX[0].xy), length(MODEL_MATRIX[1].xy)) * 64.0;
	axis = normalize(MODEL_MATRIX[0].xy);
}

float hash3(float a, float b, float c) {
	return fract(sin(a * 12.9898 + b * 78.233 + c * 37.719) * 43758.5453);
}

// Ruído em blocos: um sorteio por célula de `p` (1 hash por pixel; o ruído suave com 4 hashes
// pesava em quads grandes que vivem segundos — medido no T2 de visual-agua-planta-fogo).
float cnoise(vec2 p, float seed) {
	vec2 i = floor(p);
	return hash3(i.x, i.y, seed);
}

void fragment() {
	float u = fx.x;
	float seed = fx.y * 997.0;
	float mode = fx.w;
	vec2 q = (UV - 0.5) * size_px;
	vec2 w = vec2(q.x * axis.x - q.y * axis.y, q.x * axis.y + q.y * axis.x);
	vec2 cell = floor(w / PX);
	w = (cell + 0.5) * PX;
	q = vec2(w.x * axis.x + w.y * axis.y, -w.x * axis.y + w.y * axis.x);
	vec3 col = vec3(0.0);
	float a = 0.0;

	if (mode < 0.5) {
		// Chão molhado: mancha na forma do quad (poça oval ou rastro comprido da Hidrobomba) com borda
		// de ruído; seca de fora para dentro. Nos primeiros 30%, pontos de reflexo.
		vec2 e = vec2(q.x / (size_px.x * 0.5), q.y / (size_px.y * 0.5));
		float r = length(e) + (cnoise(w * 0.12, seed) - 0.5) * 0.35;
		float dry = 1.0 - u * 0.95;
		if (r < dry) {
			col = vec3(0.10, 0.13, 0.17);
			a = r > dry - 0.12 ? 0.22 : 0.34;
			if (u < 0.3 && hash3(cell.x, cell.y, seed) > 0.985) {
				col = vec3(0.75, 0.88, 1.0);
				a = 0.8 * (1.0 - u / 0.3);
			}
		}
	} else if (mode < 1.5) {
		// Grama pisada: lâminas de 3 células deitadas no sentido do avanço, na faixa do caminho.
		float len = size_px.x;
		float x = q.x + len * 0.5;
		float half_w = size_px.y * 0.5 - 2.0;
		float ends = smoothstep(0.0, 10.0, x) * smoothstep(0.0, 10.0, len - x);
		if (abs(q.y) < half_w * ends) {
			// Cada lâmina nasce numa célula sorteada e se estende 3 células para trás.
			for (int k = 0; k < 3; k++) {
				vec2 c0 = floor(q / PX) + vec2(float(k), 0.0);
				float h = hash3(c0.x, c0.y, seed);
				if (h > 0.86) {
					col = k == 0 ? vec3(0.62, 0.78, 0.36) : vec3(0.34, 0.55, 0.22);
					a = 0.85;
				}
			}
			if (a <= 0.0 && hash3(cell.x, cell.y, seed + 3.0) > 0.7) {
				col = vec3(0.30, 0.42, 0.20);
				a = 0.35;
			}
			a *= u < 0.6 ? 1.0 : (u < 0.8 ? 0.66 : 0.33);
		}
	} else {
		// Terra revirada: disco irregular escuro, torrões claros dentro e farelo espalhado fora.
		vec2 e = vec2(q.x, q.y * 1.8) / (size_px.x * 0.5);
		float r = length(e) + (cnoise(w * 0.15, seed) - 0.5) * 0.4;
		if (r < 0.7) {
			col = vec3(0.30, 0.21, 0.13);
			a = 0.8;
			if (cnoise(w * 0.3, seed + 5.0) > 0.62) col = vec3(0.46, 0.33, 0.21);
		} else if (r < 1.0 && hash3(cell.x, cell.y, seed) > 0.88) {
			col = vec3(0.40, 0.29, 0.18);
			a = 0.8;
		}
		a *= u < 0.6 ? 1.0 : (u < 0.8 ? 0.66 : 0.33);
	}
	if (a <= 0.01) discard;
	COLOR = vec4(col, a);
	COLOR.a *= attack_alpha;
}
