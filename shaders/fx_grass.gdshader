shader_type canvas_item;
render_mode blend_mix, unshaded;
global uniform float attack_alpha; // opacidade dos golpes (Configurações)

// Efeitos de Planta em lote (FireFx, camadas de planta; plano visual-agua-planta-fogo, T3). Desenho
// próprio, sem copiar o web: o cipó ondula e estala, as folhas voam em espiral, a vida escorre para
// o Pokémon, o sol desce sobre ele. Pixel art em células de 2 px, em eixos do mundo.
// INSTANCE_CUSTOM: x = progresso 0..1, y = seed, z = parâmetro, w = modo:
//   0 cipó (ao longo do eixo x do quad: sai ondulando, estala na ponta e recolhe)
//   1 Tempestade de Folhas (folhas em 3 braços de espiral que giram e se afastam, com vento)
//   2 Gigadreno (anel de vida que se fecha no Pokémon, com brilhos correndo para dentro)
//   3 nuvem de pólen (Bomba de Sementes: bolhas de pólen que incham e se desfazem)
//   4 estouro de energia (Bola de Energia: anel verde que abre, núcleo e motas)
//   5 raio de sol (Raio Solar: feixe dourado ao longo de x, motas de luz correndo)
//   6 coluna de sol (carga do Raio Solar: luz que desce do alto do quad até a base)
//   8 tufo de grama (Abrir Caminho: lâminas que saltam do centro e caem)
//   9 cipó em arco (Chicote de Vinha evoluído; x = curva, z = estalo; escrito a cada quadro pelo AreaSystem)

const float PX = 2.0;
const vec3 G0 = vec3(0.078, 0.251, 0.059);
const vec3 G1 = vec3(0.141, 0.447, 0.118);
const vec3 G2 = vec3(0.271, 0.698, 0.235);
const vec3 G3 = vec3(0.592, 0.890, 0.424);
const vec3 G4 = vec3(0.918, 1.0, 0.816);
const vec3 Y1 = vec3(0.85, 0.72, 0.18); // pólen e sol
const vec3 Y2 = vec3(1.0, 0.9, 0.42);
const vec3 Y3 = vec3(1.0, 0.98, 0.78);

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

float bayer(vec2 c) {
	ivec2 p = ivec2(mod(c, 4.0));
	int idx = p.x + p.y * 4;
	float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[idx] + 0.5) / 16.0;
}

vec3 green(float t, vec2 cell) {
	float x = clamp(t, 0.0, 1.0) * 4.0 + (bayer(cell) - 0.5) * 0.7;
	int i = int(clamp(floor(x + 0.5), 0.0, 4.0));
	if (i == 0) return G0;
	if (i == 1) return G1;
	if (i == 2) return G2;
	if (i == 3) return G3;
	return G4;
}

float steps(float a) {
	return a > 0.66 ? 1.0 : (a > 0.33 ? 0.66 : (a > 0.05 ? 0.33 : 0.0));
}

// Abertura do raio na boca (plano colisao-e-origem-dos-golpes, T2): nasce fino (12% da largura) e
// abre em ~30 px numa curva suave, como um jato que sai de um bico e se espalha.
float flare(float x) {
	return 0.12 + 0.88 * smoothstep(0.0, 30.0, x);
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
	vec3 col = G2;
	float a = 0.0;

	if (mode < 0.5) {
		// Cipó como chicote (plano colisao-e-origem-dos-golpes, T3): sai do corpo arqueado para fora
		// (fx.z = lado, ±1: os dois cipós se espelham), com uma onda que corre da base à ponta; no
		// estalo (35–50%) fica quase reto; recolhe da ponta para a base com um arco leve.
		float len = size_px.x - 8.0;
		float x = q.x + len * 0.5;
		float front = u < 0.35 ? len * (1.0 - pow(1.0 - u / 0.35, 2.0)) : (u < 0.5 ? len : len * (1.0 - (u - 0.5) / 0.5));
		float xn = x / max(len, 1.0);
		float crack = smoothstep(0.25, 0.42, u) * (1.0 - smoothstep(0.5, 0.75, u) * 0.6);
		float bow = fx.z * size_px.y * 0.16 * sin(3.1416 * clamp(xn, 0.0, 1.0)) * (1.0 - crack);
		float amp = size_px.y * 0.16 * xn * (1.0 - crack * 0.8);
		float yc = bow + sin(xn * 8.0 - u * 26.0 + seed) * amp;
		float d = abs(q.y - yc);
		float thick = 2.6 - xn * 1.0;
		if (x >= 0.0 && x <= front) {
			if (d < thick) {
				col = q.y - yc < -0.5 ? G3 : G2;
				a = 1.0;
			} else if (d < thick + 1.6) {
				col = G0;
				a = 1.0;
			}
			// Folhinhas alternadas ao longo do cipó.
			float slot = floor(x / 12.0);
			float side = mod(slot, 2.0) < 1.0 ? 1.0 : -1.0;
			vec2 leaf = vec2(slot * 12.0 + 6.0, yc + side * (thick + 3.0));
			vec2 lq = vec2(x, q.y) - leaf;
			if (a < 0.5 && length(lq * vec2(0.5, 1.0)) < 2.2 && leaf.x < front) {
				col = G3;
				a = 1.0;
			}
		}
		// Estalo na ponta: estrela curta de 6 raios.
		if (u > 0.33 && u < 0.52) {
			vec2 tip = vec2(len - len * 0.5, sin(8.0 - u * 26.0 + seed) * size_px.y * 0.16 * 0.2);
			vec2 t = q - tip;
			float r = length(t);
			float k = (u - 0.33) / 0.19;
			float ray = pow(abs(cos(atan(t.y, t.x) * 3.0)), 8.0);
			if (r < 3.0 + 9.0 * k * ray && r > 6.0 * k) {
				col = r < 4.0 ? G4 : Y3;
				a = 1.0;
			}
		}
	} else if (mode < 1.5) {
		// Tempestade de Folhas: folhas em 3 braços de espiral que giram e se afastam, e traços de
		// vento claros. A espiral abre com o tempo.
		float R = size_px.x * 0.5;
		float r = length(w);
		float an = atan(w.y, w.x);
		float out_r = R * (0.25 + 0.75 * u);
		float arm = an * 3.0 - log(max(r, 1.0)) * 4.0 + u * 14.0 + seed;
		float on_arm = pow(abs(cos(arm * 0.5)), 6.0);
		if (r < out_r && r > 6.0) {
			// Folhas de ~8 × 4 px numa grade polar de 11 px que corre com o giro e para fora.
			vec2 g = vec2(an * r / 11.0 - u * 26.0, r / 11.0 - u * 4.0);
			vec2 c = floor(g);
			vec2 f = fract(g) - 0.5;
			float h = hash3(c.x, c.y, seed);
			float lf = length(f * vec2(1.0, 2.0));
			if (h < 0.25 + 0.5 * on_arm && lf < 0.4) {
				col = f.y > 0.0 ? G1 : (h > 0.2 ? G2 : G3);
				a = steps(1.0 - smoothstep(0.6, 1.0, u));
			} else if (on_arm > 0.9 && hash3(cell.x, cell.y, floor(u * 20.0)) > 0.86) {
				col = G4;
				a = 0.66 * (1.0 - u);
			}
		}
	} else if (mode < 2.5) {
		// Gigadreno: anel de vida que se fecha no centro e brilhos correndo para dentro em 8 raios.
		float R = size_px.x * 0.5;
		float r = length(w);
		float an = atan(w.y, w.x);
		float ring = R * (1.0 - u);
		if (abs(r - ring) < 2.0 + 2.0 * u) {
			col = u < 0.6 ? G3 : G4;
			a = steps(0.4 + 0.6 * u);
		}
		float spoke = abs(fract(an / TAU * 8.0 + seed) - 0.5) * 2.0;
		float run = fract(r / 14.0 + u * 3.0);
		if (spoke < 0.12 && run < 0.25 && r < ring) {
			col = G4;
			a = 1.0;
		}
		if (r < 6.0 + 6.0 * u && u > 0.6) {
			col = G4;
			a = steps((u - 0.6) / 0.4);
		}
	} else if (mode < 3.5) {
		// Pólen: 6 bolhas que incham do centro e se desfazem em pontos, amarelo-esverdeadas.
		float R = size_px.x * 0.5;
		float grow = 1.0 - pow(1.0 - u, 3.0);
		for (int k = 0; k < 6; k++) {
			float ang = float(k) * 1.047 + hash3(float(k), seed, 1.0);
			vec2 c = vec2(cos(ang), sin(ang) * 0.75) * R * 0.45 * grow;
			float rad = R * (0.3 + 0.15 * hash3(float(k), seed, 2.0)) * (0.5 + 0.5 * grow);
			float d = length(w - c) / rad;
			if (d < 1.0) {
				float holes = step(u * 1.1, hash3(cell.x, cell.y, seed + float(k)));
				if (holes > 0.5) {
					col = d < 0.5 ? Y3 : (d < 0.8 ? Y2 : G3);
					a = steps(1.0 - smoothstep(0.5, 1.0, u)) * 0.9;
				}
			}
		}
	} else if (mode < 4.5) {
		// Estouro de energia: anel que abre, núcleo que apaga e motas que saem em 10 raios.
		float R = size_px.x * 0.5;
		float r = length(w);
		float an = atan(w.y, w.x);
		float ring = R * (0.2 + 0.8 * (1.0 - pow(1.0 - u, 2.0)));
		if (abs(r - ring) < 2.0 * (1.0 - u) + 1.0) {
			col = G3;
			a = steps(1.0 - u);
		}
		if (r < R * 0.35 * (1.0 - u)) {
			col = r < R * 0.15 ? G4 : G3;
			a = 1.0;
		}
		float spoke = abs(fract(an / TAU * 10.0 + seed) - 0.5) * 2.0;
		float mote = abs(r - R * (0.3 + 0.9 * u));
		if (spoke < 0.15 && mote < 2.0) {
			col = G4;
			a = steps(1.0 - u);
		}
	} else if (mode < 5.5) {
		// Raio de sol: núcleo branco-dourado, borda amarela que brilha, motas correndo para a frente.
		float len = size_px.x;
		float x = q.x + len * 0.5;
		float hw = size_px.y * 0.5 / 1.6;
		float front = smoothstep(0.0, 0.15, u) * len;
		float fade = 1.0 - smoothstep(0.75, 1.0, u);
		float shimmer = 1.0 + 0.12 * sin(x * 0.2 - TIME * 30.0);
		float d = abs(q.y) / max(hw * flare(x) * shimmer * (0.6 + 0.4 * fade), 1.0);
		if (x <= front && d < 1.0) {
			col = d < 0.35 || x < 6.0 ? Y3 : (d < 0.7 ? Y2 : Y1);
			a = steps(fade);
			float mote = step(0.93, hash3(floor((x - TIME * 300.0) / 6.0), floor(q.y / 4.0), seed));
			if (mote > 0.5) col = vec3(1.0);
		}
	} else if (mode < 6.5) {
		// Coluna de sol: desce do alto do quad até a base (o Pokémon), abre com a carga e treme;
		// motas de luz descendo; mancha clara na base.
		float H = size_px.y;
		float y = q.y + H * 0.5;
		float reach = H * smoothstep(0.0, 0.25, u);
		float hw = size_px.x * 0.5 * (0.35 + 0.65 * u) * (0.85 + 0.15 * sin(y * 0.15 + TIME * 12.0));
		float d = abs(q.x) / max(hw, 1.0);
		if (y <= reach && d < 1.0) {
			col = d < 0.3 ? Y3 : (d < 0.7 ? Y2 : Y1);
			a = steps((1.0 - d) * (0.45 + 0.4 * u));
			if (step(0.94, hash3(floor(q.x / 4.0), floor((y - TIME * 120.0) / 6.0), seed)) > 0.5) {
				col = vec3(1.0);
				a = 1.0;
			}
		}
		vec2 base = vec2(q.x / (size_px.x * 0.5), (y - H) / 8.0);
		if (length(base) < 1.0 && u > 0.2) {
			col = Y3;
			a = steps(0.5 * u);
		}
	} else if (mode > 8.5) {
		// Cipó em arco (Chicote de Vinha evoluído; desenho das evoluções): escrito a cada quadro pelo
		// AreaSystem, da raiz (x = 0) até a ponta que varre. fx.x = curva com sinal (a ponta fica para trás
		// do giro, como um chicote), fx.z = estalo 0..1 quando os dois se encontram na mira.
		float len = size_px.x - 8.0;
		float x = q.x + len * 0.5;
		float xn = x / max(len, 1.0);
		float bow = fx.x * size_px.y * 0.32 * xn * xn;
		float yc = bow + sin(xn * 9.0 - TIME * 22.0 + seed) * size_px.y * 0.05 * xn;
		float d = abs(q.y - yc);
		float thick = 2.8 - xn * 1.2;
		if (x >= 0.0 && x <= len) {
			if (d < thick) {
				col = q.y - yc < -0.5 ? G3 : G2;
				a = 1.0;
			} else if (d < thick + 1.6) {
				col = G0;
				a = 1.0;
			}
			float slot = floor(x / 11.0);
			float side = mod(slot, 2.0) < 1.0 ? 1.0 : -1.0;
			float lx = slot * 11.0 + 5.5;
			float lxn = lx / max(len, 1.0);
			float ly = fx.x * size_px.y * 0.32 * lxn * lxn + sin(lxn * 9.0 - TIME * 22.0 + seed) * size_px.y * 0.05 * lxn;
			vec2 lq = vec2(x, q.y) - vec2(lx, ly + side * (thick + 3.0));
			if (a < 0.5 && length(lq * vec2(0.5, 1.0)) < 2.2 && lx < len - 4.0) {
				col = G3;
				a = 1.0;
			}
		}
		float k = fx.z;
		if (k > 0.01) {
			vec2 t = q - vec2(len * 0.5, yc);
			float r = length(t);
			float ray = pow(abs(cos(atan(t.y, t.x) * 3.0)), 8.0);
			if (r < 3.0 + 12.0 * k * ray && r > 7.0 * (1.0 - k)) {
				col = r < 4.0 ? G4 : Y3;
				a = 1.0;
			}
		}
	} else {
		// Tufo de grama: 12 lâminas saltam do centro, sobem e caem, e somem; folhinhas soltas.
		float R = size_px.x * 0.5;
		for (int k = 0; k < 12; k++) {
			float ang = -PI * 0.5 + (hash3(float(k), seed, 1.0) - 0.5) * 2.6;
			float sp = R * (0.5 + 0.5 * hash3(float(k), seed, 2.0));
			vec2 tip = vec2(cos(ang), sin(ang)) * sp * u + vec2(0.0, 40.0 * u * u);
			vec2 base = tip * 0.55;
			vec2 ab = tip - base;
			float t = clamp(dot(w - base, ab) / max(dot(ab, ab), 0.01), 0.0, 1.0);
			float d = length(w - (base + ab * t));
			if (d < 1.4) {
				col = t > 0.6 ? G3 : G2;
				a = steps(1.0 - smoothstep(0.6, 1.0, u));
			}
		}
	}
	if (a <= 0.01) discard;
	COLOR = vec4(col, a);
	COLOR.a *= attack_alpha;
}
