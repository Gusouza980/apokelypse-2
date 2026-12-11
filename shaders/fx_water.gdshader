shader_type canvas_item;
render_mode blend_mix, unshaded;
global uniform float attack_alpha; // opacidade dos golpes (Configurações)

// Efeitos de Água em lote (FireFx, camadas de água; plano visual-agua-planta-fogo, T2). Desenho
// próprio, sem copiar o web: água que corre, espuma que se mexe e bolhas que tremem. Pixel art em
// células de 2 px, em eixos do mundo, com 5 tons de azul e pontilhado 4 × 4. Água não emite luz: o
// brilho é reflexo (branco) e transparência.
// INSTANCE_CUSTOM: x = progresso 0..1, y = seed, z = parâmetro, w = modo:
//   0 ondas no chão (anéis achatados que abrem com atraso) · 1 bolha que se rasga (a película vira
//   arcos que voam) · 2 torrente da Hidrobomba (UV.x 0 = boca, 1 = ponta) · 3 fluxo de bolhas do Raio
//   de Bolhas (UV.x 0 = boca) · 4 lâmina do Hidrocorte (z = meio arco; o quad vem girado na mira)
//   · 5 Redemoinho (chão; quad achatado) · 6 crista e jatos do Redemoinho (acima dos personagens; z = raio
//   horizontal da borda em px)

const float PX = 2.0;
const vec3 P0 = vec3(0.059, 0.184, 0.471);
const vec3 P1 = vec3(0.122, 0.337, 0.769);
const vec3 P2 = vec3(0.239, 0.545, 1.0);
const vec3 P3 = vec3(0.549, 0.792, 1.0);
const vec3 P4 = vec3(0.918, 0.969, 1.0);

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

float bayer(vec2 c) {
	ivec2 p = ivec2(mod(c, 4.0));
	int idx = p.x + p.y * 4;
	float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[idx] + 0.5) / 16.0;
}

// 0..1 → um dos 5 tons, com pontilhado por célula.
vec3 tone(float t, vec2 cell) {
	float x = clamp(t, 0.0, 1.0) * 4.0 + (bayer(cell) - 0.5) * 0.7;
	int i = int(clamp(floor(x + 0.5), 0.0, 4.0));
	if (i == 0) return P0;
	if (i == 1) return P1;
	if (i == 2) return P2;
	if (i == 3) return P3;
	return P4;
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
	float par = fx.z;
	float mode = fx.w;
	vec2 q = (UV - 0.5) * size_px;
	vec2 w = vec2(q.x * axis.x - q.y * axis.y, q.x * axis.y + q.y * axis.x);
	vec2 cell = floor(w / PX);
	w = (cell + 0.5) * PX;
	q = vec2(w.x * axis.x + w.y * axis.y, -w.x * axis.y + w.y * axis.x);
	vec3 col = P2;
	float a = 0.0;

	if (mode < 0.5) {
		// Ondas: 3 anéis achatados que abrem com atraso, finos e quebrados, do branco ao azul.
		vec2 e = vec2(w.x, w.y * 2.2) / (size_px.x * 0.5);
		float r = length(e);
		for (int k = 0; k < 3; k++) {
			float uk = clamp((u - float(k) * 0.15) / 0.7, 0.0, 1.0);
			if (uk <= 0.0 || uk >= 1.0) continue;
			float rad = 0.15 + 0.85 * (1.0 - pow(1.0 - uk, 2.0));
			float d = abs(r - rad) * size_px.x * 0.5;
			float gap = step(0.25, cnoise(vec2(atan(e.y, e.x) * 4.0, float(k)), seed));
			if (d < 1.6 && gap > 0.5) {
				col = k == 0 ? P4 : P3;
				a = max(a, steps(1.0 - uk) * 0.85);
			}
		}
	} else if (mode < 1.5) {
		// Bolha que se rasga: a película se parte em arcos que se afastam e encolhem; gotículas
		// saem em partículas (GDScript).
		float R = size_px.x * 0.5;
		float r = length(w);
		float an = atan(w.y, w.x);
		float ring = R * (0.55 + 0.4 * u);
		float pieces = 7.0;
		float k = floor((an + PI) / TAU * pieces);
		float local = fract((an + PI) / TAU * pieces);
		float keep = 1.0 - u * 0.9;
		float off = (hash3(k, seed, 2.0) - 0.5) * 6.0 * u;
		if (abs(r - ring - off) < 1.4 && local < keep) {
			col = local < 0.25 ? P4 : P3;
			a = steps(1.0 - u);
		}
	} else if (mode < 2.5) {
		// Torrente: nasce fina e branca no bico e abre em cone (flare), corpo que escorre da boca à
		// ponta (riscos claros correndo), largura que pulsa e treme, espuma branca que ferve nas
		// bordas e leque de borrifo na ponta.
		float len = size_px.x;
		float x = q.x + len * 0.5;
		float xn = x / len;
		float front = smoothstep(0.0, 0.18, u) * len;
		float fade = 1.0 - smoothstep(0.6, 1.0, u);
		float hw = size_px.y * 0.5 / 2.0; // folga no quad para a boca (×1,35), a ponta (×1,5) e o tremor
		float mouth = flare(x);
		float tip = 1.0 + 0.5 * smoothstep(0.85, 1.0, xn);
		float wob = 0.12 * sin(x * 0.18 - TIME * 26.0 + seed) + 0.1 * (cnoise(vec2(x * 0.08 - TIME * 9.0, 0.0), seed) - 0.5);
		float half_w = hw * mouth * tip * (1.0 + wob) * (0.75 + 0.25 * fade);
		float d = abs(q.y) / max(half_w, 1.0);
		if (x <= front && d <= 1.0) {
			float flow = fract(x / 14.0 - TIME * 7.0 + hash3(floor(q.y / 4.0), 1.0, seed));
			float streak = step(0.75, flow) * step(d, 0.6);
			float t = 0.35 + 0.45 * (1.0 - d) + 0.3 * streak;
			col = tone(t, cell);
			float foam = step(0.78, d) * step(0.4, cnoise(vec2(x * 0.25 - TIME * 14.0, q.y * 0.3), seed + 3.0));
			if (foam > 0.5) col = P4;
			// Bico: a água sai branca e espumando nos primeiros pixels e ganha cor ao abrir.
			if (x < 8.0 && d < 0.8) col = P4;
			else if (x < 18.0 && d > 0.55 && hash3(cell.x, cell.y, floor(TIME * 24.0)) > 0.5) col = P4;
			a = steps(fade);
		} else if (x <= front + 4.0 && x > len * 0.85 && d < 1.6 && hash3(cell.x, cell.y, floor(TIME * 20.0)) > 0.8) {
			col = P4;
			a = steps(fade) * 0.85;
		}
	} else if (mode < 3.5) {
		// Fluxo de bolhas: bolhas de tamanhos sorteados correm da boca, tremem de lado e estouram
		// perto do fim (o anel se abre).
		float len = size_px.x;
		float x = q.x + len * 0.5;
		float xn = x / len;
		float cone = 0.15 + 0.85 * xn;
		float half_w = size_px.y * 0.5 * cone;
		vec2 g = vec2(x / 10.0 - TIME * 6.0, q.y / max(half_w, 1.0) * 2.5);
		vec2 c = floor(g);
		vec2 f = fract(g) - 0.5;
		float h = hash3(c.x, c.y, seed);
		f.y += sin(TIME * 12.0 + h * 20.0) * 0.12;
		float rad = 0.18 + 0.2 * h;
		float d = length(f);
		float burst = smoothstep(0.75, 0.95, xn);
		float ring = step(abs(d - rad - burst * 0.12), 0.07);
		float gaps = step(burst * 0.8, hash3(c.x, floor(atan(f.y, f.x) * 2.0), seed + 1.0));
		float glint = step(length(f - vec2(-rad * 0.4, -rad * 0.4)), 0.07);
		if (h > 0.3 && abs(q.y) < half_w && x > 2.0 && x < len - 2.0) {
			if (glint > 0.5 && burst < 0.5) { col = P4; a = 1.0; }
			else if (ring * gaps > 0.5) { col = P3; a = 0.9; }
			else if (d < rad && burst < 0.5) { col = P2; a = 0.28; }
		}
		a *= steps(1.0 - smoothstep(0.7, 1.0, u));
	} else if (mode < 4.5) {
		// Lâmina: crescente de água que varre o arco (cabeça grossa e clara, rastro que afina e
		// clareia em espuma) e se desfaz em gotas (partículas no GDScript).
		float R = size_px.x * 0.5;
		float r = length(q);
		float an = atan(q.y, q.x);
		float half_a = par;
		float sweep = clamp(u / 0.45, 0.0, 1.0);
		float head = -half_a + 2.0 * half_a * sweep;
		float behind = head - an;
		float trail = half_a * 1.3;
		if (behind >= 0.0 && behind < trail && an >= -half_a - 0.05) {
			float k = 1.0 - behind / trail;
			float thick = 2.0 + 6.0 * k * k;
			float d = abs(r - R * 0.78);
			if (d < thick) {
				float edge = d / thick;
				col = tone(0.3 + 0.7 * k * (1.0 - edge * 0.5), cell);
				if (edge > 0.7 && hash3(cell.x, cell.y, floor(TIME * 18.0)) > 0.5) col = P4;
				a = steps(k * (1.0 - smoothstep(0.5, 1.0, u)) + 0.1);
			}
		}
	} else if (mode < 5.5) {
		// Redemoinho, no chão: uma depressão de água que gira mais rápido perto do olho (rotação diferencial),
		// com braços largos e filetes finos em espiral, cristas de espuma que correm nos braços, o fundo
		// escuro com um anel no olho, luz vinda de cima à esquerda, um lábio de espuma com bolhas na borda
		// ondulante e ondas que saem para fora. Nasce inchando, esvazia encolhendo e girando no fim.
		vec2 e = vec2(q.x / (size_px.x * 0.5), q.y / (size_px.y * 0.5));
		float r = length(e);
		float an = atan(e.y, e.x);
		float born = smoothstep(0.0, 0.16, u);
		float drain = smoothstep(0.8, 1.0, u);
		float edge = 0.9 + 0.025 * sin(an * 5.0 + TIME * 2.3 + seed) + 0.02 * sin(an * 9.0 - TIME * 3.7);
		float R = edge * mix(0.25, 1.0, born * (2.0 - born)) * mix(1.0, 0.5, drain);
		float rr = r / R;
		float live = steps(1.0 - smoothstep(0.9, 1.0, u));
		float pulse = floor(TIME * 7.0);
		if (rr < 1.0) {
			float lr = log(max(rr, 0.05));
			float spin = TIME * 1.6 + seed + TIME * 5.5 * pow(1.0 - rr, 1.5) + drain * TIME * 6.0;
			float arm = 0.5 + 0.5 * sin(an * 3.0 - spin + 4.0 * lr);
			float fil = 0.5 + 0.5 * sin(an * 8.0 - spin * 1.25 + 7.5 * lr);
			float depth = 1.0 - rr;
			float side = dot(e / max(r, 0.001), vec2(-0.6, -0.8));
			float t = 0.78 * pow(rr, 1.15) + 0.2 * arm * rr + 0.08 * fil * rr - 0.32 * depth * depth + 0.1 * side * rr * depth;
			col = tone(t, cell);
			a = 0.92;
			// Espuma só no fio da frente de cada braço e em poucos filetes: o resto é água.
			if (step(0.93, arm) * step(0.3, rr) > 0.5 && hash3(cell.x, cell.y, floor(TIME * 5.0)) > 0.4) {
				col = P4;
				a = 0.97;
			} else if (step(0.8, arm) * step(0.3, rr) > 0.5) {
				col = P3;
			} else if (fil > 0.96 && rr > 0.3) {
				col = P3;
				a = 0.95;
			}
			// Fiapos de espuma presos na água: giram com cada anel na velocidade dele (mais rápido perto do olho).
			float kr = floor(rr * 7.0);
			float spin_k = TIME * (1.4 + 5.5 * pow(1.0 - (kr + 0.5) / 7.0, 1.5)) + seed + drain * TIME * 6.0;
			float ang = fract((an - spin_k) / TAU + 1.0);
			float nb = 14.0 + kr * 2.0;
			float fa = fract(ang * nb);
			float fr = fract(rr * 7.0);
			if (kr >= 1.0 && hash3(kr, floor(ang * nb), seed) > 0.78 && fa > 0.25 && fa < 0.75 && fr > 0.35 && fr < 0.65) {
				col = P4;
				a = 0.97;
			}
			float eye = 0.13 + 0.015 * sin(TIME * 9.0);
			if (rr < eye) {
				col = P0;
				a = 1.0;
			} else if (rr < eye + 0.05) {
				col = P1;
			}
			if (rr > 0.86) {
				// Lábio: faixa contínua de espuma (clara por fora, mais azul por dentro) com bolhas mais brancas
				// que se renovam devagar, e falhas só na beirada de fora.
				float bub = hash3(cell.x, cell.y, floor(TIME * 4.0));
				col = rr < 0.9 ? P3 : (bub > 0.75 ? P4 : P3);
				if (rr > 0.94) col = bub > 0.5 ? P4 : P3;
				a = (rr > 0.97 && bub < 0.35) ? 0.0 : 0.95;
			}
			a *= live;
		} else if (rr < 1.12) {
			// Ondas que saem do lábio: dois anéis quebrados, um atrás do outro.
			for (int k = 0; k < 2; k++) {
				float ph = fract(u * 3.0 + float(k) * 0.5 + seed * 0.001);
				float ring = 1.0 + 0.1 * ph;
				float d = abs(rr - ring) * R * size_px.x * 0.5;
				float gap = step(0.3, cnoise(vec2(an * 5.0 + float(k) * 3.0, floor(TIME * 3.0)), seed));
				if (d < 1.5 && gap > 0.5) {
					col = P3;
					a = max(a, (1.0 - ph) * 0.8 * live);
				}
			}
		}
	} else {
		// Crista do redemoinho, acima dos personagens: o lábio da frente com a espuma subindo em ondas e
		// jatos finos que sobem da beira e se desfazem. `par` = raio horizontal da borda em px.
		float born = smoothstep(0.0, 0.16, u);
		float drain = smoothstep(0.8, 1.0, u);
		float kk = mix(0.25, 1.0, born * (2.0 - born)) * mix(1.0, 0.5, drain) * 0.98;
		float RX = par * kk;
		float RY = par * 0.59 * kk;
		float live = steps(1.0 - smoothstep(0.9, 1.0, u));
		vec2 e = vec2(w.x / RX, w.y / RY);
		float rr = length(e);
		float an = atan(e.y, e.x);
		if (w.y > 0.0) {
			float wave = 0.5 + 0.5 * sin(an * 6.0 - TIME * 4.5 + seed);
			float thick = 2.0 + 4.0 * wave;
			float dpx = (rr - 1.0) * RY;
			if (dpx > -2.0 && dpx < thick) {
				float k = (dpx + 2.0) / (thick + 2.0);
				col = k < 0.35 ? P4 : (k < 0.7 ? P3 : P2);
				if (hash3(cell.x, cell.y, floor(TIME * 8.0)) > 0.8 && k < 0.6) col = P4;
				a = 0.95 * live;
			}
		}
		// Jatos: uma coluna fina por faixa de x, que sobe da beira de trás e da da frente e some.
		float n_bins = 22.0;
		float bx = floor((w.x + RX) / (2.0 * RX) * n_bins);
		float hb = hash3(bx, seed, 3.0);
		float cx = (bx + 0.5) / n_bins * 2.0 * RX - RX;
		if (hb > 0.35 && abs(w.x - cx) < 2.0 && abs(cx) < RX * 0.98) {
			float ph = fract(TIME * (0.9 + 0.6 * hb) + hb * 7.0);
			float ex = cx / RX;
			float rim_y = RY * sqrt(max(1.0 - ex * ex, 0.0));
			float h = ph * (10.0 + 12.0 * hb);
			for (int s = 0; s < 2; s++) {
				float dy = (s == 0 ? rim_y : -rim_y) - w.y;
				if (dy > 0.0 && dy < h) {
					col = dy > h - 4.0 ? P4 : P3;
					a = max(a, (1.0 - ph) * 0.9 * live);
				}
			}
		}
	}
	if (a <= 0.01) discard;
	COLOR = vec4(col, a);
	COLOR.a *= attack_alpha;
}
