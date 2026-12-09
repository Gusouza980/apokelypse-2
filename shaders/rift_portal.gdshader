shader_type canvas_item;

// Portal da fenda em pixel-art (plano 2026-12-03-melhorias-visuais-da-run, item 2). GL Compatibility.
// O quad cobre uma grade de `grid` px de arte (cada um = 2 px de mundo, como os Pokémon) e tudo é
// calculado por célula: a fenda é um rasgo vertical em forma de lente, com contorno escuro de 1 px,
// borda clara que crepita, miolo escuro com faixas girando (paleta de 5 tons), estrelas piscando,
// dois anéis inclinados que passam por trás e pela frente, faíscas que caem em espiral para dentro,
// halo pontilhado (dither) e, no chão, sombra e poça de luz violeta.
// `power` (0..1) abre e fecha o rasgo; `pull` (0..1) é a viagem: tudo gira mais rápido e incha.

uniform vec2 grid = vec2(48.0, 64.0);
uniform float ground_row = 56.0; // linha do chão dentro da grade (o resto, abaixo, é a poça)
uniform float power = 1.0;
uniform float pull = 0.0;

const vec3 INK = vec3(0.07, 0.02, 0.13);
const vec3 VOID0 = vec3(0.04, 0.01, 0.10);
const vec3 VOID1 = vec3(0.16, 0.05, 0.36);
const vec3 VOID2 = vec3(0.35, 0.12, 0.66);
const vec3 VIOLET = vec3(0.60, 0.30, 1.00);
const vec3 LILAC = vec3(0.86, 0.68, 1.00);
const vec3 WHITE = vec3(1.00, 0.96, 1.00);
const vec3 POOL = vec3(0.55, 0.28, 0.95);

const float HALF_H = 20.0; // meia altura da fenda (px de arte)
const float HALF_W = 8.0; // meia largura no meio
const float LIFT = 24.0; // centro da fenda acima do chão
const int MOTES = 14;

float hash(float n) {
	return fract(sin(n * 12.9898) * 43758.5453);
}

// Meia largura da fenda na altura `dy` (relativa ao centro), com a borda crepitando por linha.
float half_width(float dy, float h, float t) {
	float v = clamp(1.0 - (dy * dy) / (h * h), 0.0, 1.0);
	float w = HALF_W * (1.0 + pull * 0.6) * pow(v, 0.75);
	float row = floor(dy);
	float crack = hash(row * 3.1 + floor(t * 8.0)) - 0.5;
	return w + crack * 1.4 * step(0.05, v);
}

void fragment() {
	vec2 cell = floor(UV * grid);
	// x centrado; y para cima a partir do chão (centro da célula).
	float x = cell.x - grid.x * 0.5 + 0.5;
	float y = ground_row - cell.y - 0.5;
	float t = TIME * (1.0 + pull * 3.0);
	float open = clamp(power, 0.0, 1.0);
	float h = HALF_H * (0.15 + 0.85 * open) * (1.0 + pull * 0.25);
	float dy = y - LIFT;
	float hw = half_width(dy, h, t);
	// O rasgo ondula de leve (o centro de cada linha anda para os lados).
	float sway = floor(sin(dy * 0.28 + TIME * 1.6) * 1.2 + 0.5);
	float sx = x - sway;
	float inside = step(abs(dy), h) * step(abs(sx), hw - 0.5);
	float edge_d = hw - abs(sx); // > 0 dentro
	float pulse = 0.5 + 0.5 * sin(TIME * 4.0);
	vec4 col = vec4(0.0);

	// Chão: sombra de contato sob a fenda e poça de luz pontilhada em volta.
	if (y < 3.0) {
		float r = length(vec2(x / 20.0, (y + 0.5) / 5.0));
		float shadow = length(vec2(x / 8.0, (y + 0.5) / 2.2));
		float dither = mod(cell.x + cell.y, 2.0);
		if (shadow < 1.0) {
			col = vec4(INK, 0.4 * open);
		} else if (r < 0.7) {
			col = vec4(POOL, (0.34 + 0.16 * pulse) * open);
		} else if (r < 1.0 && dither < 0.5) {
			col = vec4(POOL, (0.26 + 0.12 * pulse) * open);
		}
	}

	// Dois anéis de contas girando em volta da fenda, inclinados: a metade de trás (de cima) passa
	// atrás do rasgo e a da frente por cima. Cada conta é 1 px de arte com um rastro de 2 px.
	vec4 ring_back = vec4(0.0);
	vec4 ring_front = vec4(0.0);
	for (int k = 0; k < 2; k++) {
		float fk = float(k);
		float rx = (14.0 + fk * 4.0) * (0.3 + 0.7 * open) * (1.0 + pull * 0.3);
		float ry = 3.0 + fk * 1.0;
		float cy = LIFT + 7.0 - fk * 13.0;
		float spin = t * (1.1 - fk * 1.9);
		for (int j = 0; j < 6; j++) {
			float a0 = float(j) / 6.0 * 6.2831853 + spin;
			for (int tail = 0; tail < 3; tail++) {
				float a = a0 - float(tail) * 0.13 * sign(1.1 - fk * 1.9);
				vec2 bp = floor(vec2(cos(a) * rx, cy + sin(a) * ry)) + 0.5;
				if (abs(x - bp.x) < 0.5 && abs(y - bp.y) < 0.5) {
					vec4 bc = vec4(tail == 0 ? WHITE : (tail == 1 ? LILAC : VIOLET), (1.0 - float(tail) * 0.25) * open);
					if (sin(a) > 0.0) {
						ring_back = bc;
					} else {
						ring_front = bc;
					}
				}
			}
		}
	}
	if (ring_back.a > 0.0) {
		col = ring_back;
	}

	// Contorno escuro de 1 px e halo pontilhado (3 px) em volta do rasgo.
	if (inside < 0.5 && abs(dy) < h + 1.0 && edge_d > -4.0 && open > 0.05) {
		float dither = mod(cell.x + cell.y + floor(TIME * 3.0), 2.0);
		if (edge_d > -1.0) {
			col = vec4(INK, open);
		} else if (edge_d > -2.0) {
			col = vec4(VIOLET, (0.55 + 0.25 * pulse) * open);
		} else if (dither < 0.5) {
			col = vec4(VIOLET, (0.28 + 0.2 * pulse) * open);
		}
	}

	if (inside > 0.5) {
		if (edge_d < 1.5) {
			// Borda clara que pisca por linha.
			float flick = hash(floor(dy) * 7.7 + floor(t * 10.0));
			col = vec4(flick > 0.75 ? WHITE : LILAC, 1.0);
		} else if (edge_d < 2.5) {
			col = vec4(VIOLET, 1.0);
		} else {
			// Miolo: faixas em espiral girando, quantizadas em 4 tons.
			// Espiral logarítmica: duas faixas que giram para dentro.
			vec2 q = vec2(sx / max(HALF_W, 1.0), dy / h * 1.6);
			float r = length(q);
			float ang = atan(q.y, q.x);
			float band = sin(ang * 2.0 + log(r + 0.05) * 5.0 + t * 3.0);
			float level = clamp(band * 0.5 + 0.5 - r * 0.35 + 0.15, 0.0, 1.0);
			vec3 c = VOID0;
			if (level > 0.75) {
				c = VOID2;
			} else if (level > 0.5) {
				c = VOID1;
			}
			// Coração claro no meio.
			if (r < 0.18 + pulse * 0.05 + pull * 0.4) {
				c = r < 0.08 + pull * 0.3 ? WHITE : LILAC;
			}
			// Estrelas piscando lá dentro.
			float star = hash(cell.x * 17.0 + cell.y * 131.0);
			if (star > 0.965 && fract(TIME * 0.7 + star * 9.0) < 0.5) {
				c = WHITE;
			}
			col = vec4(c, 1.0);
		}
		col.a *= smoothstep(0.0, 0.25, open);
	}

	if (ring_front.a > 0.0) {
		col = ring_front;
	}

	// Faíscas: cada uma cai em espiral para dentro da fenda e renasce longe.
	for (int i = 0; i < MOTES; i++) {
		float fi = float(i);
		float seed = hash(fi * 5.3 + 1.0);
		float speed = 0.35 + hash(fi * 2.1) * 0.35 + pull * 1.5;
		float ph = fract(TIME * speed + seed);
		float rad = mix(21.0, 1.5, ph);
		float a = seed * 6.2831853 + ph * 4.0;
		vec2 mp = vec2(cos(a) * rad * 0.8, LIFT + sin(a) * rad * 1.1);
		if (abs(x - floor(mp.x) - 0.5) < 0.5 && abs(y - floor(mp.y) - 0.5) < 0.5) {
			col = vec4(hash(fi) > 0.5 ? WHITE : LILAC, (1.0 - ph * 0.6) * open);
		}
	}

	col.rgb += pull * 0.25 * vec3(0.5, 0.2, 0.8) * step(0.01, col.a);
	COLOR = col;
}
