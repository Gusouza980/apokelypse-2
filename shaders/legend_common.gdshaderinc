// Peças comuns dos shaders dos perigos dos lendários (plano docs/plans/2026-12-10-ataques-dos-lendarios.md, passo
// visual): leitura da textura de dados (scripts/legend_hazard_art.gd), grade de arte de PX = 2, hash, Bayer, ruído,
// formas com a mesma conta de LegendHazards._overlaps e o aviso comum (contorno escuro, fio tracejado, miolo que adensa).
// Antes do #include, cada shader define a sua paleta curta com estes nomes:
//   K_OUT (contorno), K_DEEP (miolo do aviso), W_HI e W_LO (traços do fio do aviso), K_WHITE (pisca do fim do aviso).
// Só texelFetch e laços curtos: GL Compatibility.

const float PX = 2.0;
const int SLOTS = 64; // = LegendHazardArt.SLOTS (as linhas seguintes guardam os bloqueadores)
const int TEXELS = 5;

uniform sampler2D data : filter_nearest;

varying vec2 v_world;
varying flat float v_slot;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	v_slot = UV.x;
}

// Um perigo, lido da linha `slot` da textura de dados:
//   T0 = origem (mundo), eixo +x do perigo   T1 = skin, forma, sentido do giro (+4: lendário na Liga, tingido), t (s desde que apareceu)
//   T2 = rad, reach, thick, len (linha: comprimento útil; anel: raio atual)
//   T3 = tinta rgb, extra (anel: meio-ângulo da abertura; linha: 1 se parou num bloqueador; Ruptura: nº de bloqueadores)
//   T4 = trava da mira (s antes do golpe), semente, tele, act
struct Hz {
	vec2 o;
	vec2 ax;
	vec2 ay;
	vec2 cell; // célula de arte (índice inteiro)
	vec2 cw; // centro da célula, em mundo
	vec2 rel; // cw - o
	vec2 lp; // no referencial do perigo (+x = direção do golpe)
	int skin;
	int kind;
	float spin;
	bool league; // skin de lendário usada por um integrante da Liga (hz_league)
	float tm;
	float rad;
	float reach;
	float thick;
	float len;
	vec3 tint;
	float extra;
	float lock_t;
	float seed;
	float tele;
	float act;
};

Hz hz_load(vec2 world, float slot) {
	int s = int(slot + 0.5);
	vec4 d0 = texelFetch(data, ivec2(0, s), 0);
	vec4 d1 = texelFetch(data, ivec2(1, s), 0);
	vec4 d2 = texelFetch(data, ivec2(2, s), 0);
	vec4 d3 = texelFetch(data, ivec2(3, s), 0);
	vec4 d4 = texelFetch(data, ivec2(4, s), 0);
	Hz h;
	h.o = d0.xy;
	h.ax = d0.zw;
	h.ay = vec2(-h.ax.y, h.ax.x);
	h.cell = floor(world / PX);
	h.cw = (h.cell + 0.5) * PX;
	h.rel = h.cw - h.o;
	h.lp = vec2(dot(h.rel, h.ax), dot(h.rel, h.ay));
	h.skin = int(d1.x + 0.5);
	h.kind = int(d1.y + 0.5);
	h.league = d1.z > 2.5;
	h.spin = h.league ? d1.z - 4.0 : d1.z;
	h.tm = d1.w;
	h.rad = d2.x;
	h.reach = d2.y;
	h.thick = d2.z;
	h.len = d2.w;
	h.tint = d3.rgb;
	h.extra = d3.w;
	h.lock_t = d4.x;
	h.seed = d4.y;
	h.tele = d4.z;
	h.act = d4.w;
	return h;
}

// Bloqueador `b` (x, y, raio, 1 se criado pelo chefe), guardado depois das linhas dos perigos.
vec4 hz_blocker(int b) {
	return texelFetch(data, ivec2(b % TEXELS, SLOTS + b / TEXELS), 0);
}

float h21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float bayer2(vec2 a) {
	a = floor(a);
	return fract(a.x * 0.5 + a.y * a.y * 0.75);
}

// Limiar 0..15/16 do Bayer 4x4 na célula de arte.
float bayer4(vec2 a) {
	return bayer2(0.5 * a) * 0.25 + bayer2(a);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = h21(i);
	float b = h21(i + vec2(1.0, 0.0));
	float c = h21(i + vec2(0.0, 1.0));
	float d = h21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float ang(vec2 p) {
	return (abs(p.x) + abs(p.y)) > 0.0001 ? atan(p.y, p.x) : 0.0;
}

// "Por cima" com alfa (cor não pré-multiplicada).
void over(inout vec4 acc, vec3 c, float a) {
	if (a <= 0.0) {
		return;
	}
	float oa = a + acc.a * (1.0 - a);
	acc.rgb = (c * a + acc.rgb * acc.a * (1.0 - a)) / max(oa, 0.0001);
	acc.a = oa;
}

// Skin de lendário num golpe da Liga (LegendHazardArt: hz.league): a cor vai para a rampa da tinta do integrante, por
// luminância em 4 degraus (contorno, fundo, cor, brilho), meio a meio com a original. Sem a marca, nada muda.
vec4 hz_league(Hz h, vec4 c) {
	if (!h.league || c.a <= 0.0) {
		return c;
	}
	float l = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	vec3 t = h.tint;
	vec3 r = l < 0.22 ? t * vec3(0.1, 0.14, 0.26) + vec3(0.02, 0.03, 0.08)
			: (l < 0.5 ? t * vec3(0.3, 0.5, 0.75) : (l < 0.8 ? t : mix(t, vec3(1.0), 0.8)));
	return vec4(mix(c.rgb, r, 0.55), c.a);
}

// --- Formas (distância com sinal em px, negativa dentro) ---

float sd_cone(vec2 p, float half_a, float reach) {
	float r = length(p);
	float off = abs(ang(p)) - half_a;
	return max(r - reach, r * sin(clamp(off, -1.5, 1.5)));
}

float sd_capsule(vec2 p, float len, float w) {
	return length(vec2(p.x - clamp(p.x, 0.0, len), p.y)) - w * 0.5;
}

float sd_ring(vec2 p, float r, float thick, float gap_h) {
	float d = length(p);
	float band = abs(d - r) - thick * 0.5;
	float gap = (gap_h - abs(ang(p))) * max(d, 1.0);
	return max(band, gap);
}

// Losango alongado (meia-largura hx ao longo, hy de través): distância aproximada.
float sd_diamond(vec2 p, float hx, float hy) {
	vec2 q = abs(p);
	return (q.x / hx + q.y / hy - 1.0) * min(hx, hy) * 0.9;
}

// Distância com sinal da área que fere do perigo `h` (a conta de LegendHazards._overlaps sem o raio do jogador), no
// referencial dele: linha (cápsula), círculo e bola, cone e anel com abertura.
float hz_sd(Hz h, vec2 p) {
	if (h.kind == 0) {
		return sd_capsule(p, h.len, h.rad);
	}
	if (h.kind == 2) {
		return sd_cone(p, h.rad, h.reach);
	}
	if (h.kind == 3) {
		return sd_ring(p, h.len, h.thick, h.extra);
	}
	return length(p) - h.rad;
}

// Contorno de 1 pixel de arte de uma forma sólida (golpe).
bool rim_out(float sd) {
	return sd >= 0.0 && sd < PX;
}

// Deslocamento inteiro, em pixels de arte, da célula atual até o ponto de mundo `c` (para "sprites" pequenos que ficam
// retos na grade mesmo num referencial girado).
vec2 art_off(vec2 cw, vec2 c) {
	return floor((cw - c) / PX + 0.5);
}

// Rachaduras: borda de Voronoi (F2 − F1) na escala `sc` px.
float cracks(vec2 p, float sc, float seed) {
	vec2 g = p / sc;
	vec2 id = floor(g);
	float f1 = 9.0;
	float f2 = 9.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = id + vec2(float(x), float(y));
			vec2 pt = c + vec2(h21(c + seed), h21(c + seed + 5.3)) * 0.8 + 0.1;
			float d = length(g - pt);
			if (d < f1) {
				f2 = f1;
				f1 = d;
			} else if (d < f2) {
				f2 = d;
			}
		}
	}
	return (f2 - f1) * sc;
}

// Ziguezague de raio ao longo de x: nós a cada `step` px com desvio até ±amp (sorteado por `seed`), devolve a distância
// perpendicular aproximada (px) de p até a poligonal. `pin` > 0 prende as pontas em x = 0 e x = pin (arco entre hastes).
float zig(vec2 p, float amp, float step, float seed, float pin) {
	float k = floor(p.x / step);
	float f = p.x / step - k;
	float y0 = (h21(vec2(k, seed)) - 0.5) * 2.0 * amp;
	float y1 = (h21(vec2(k + 1.0, seed)) - 0.5) * 2.0 * amp;
	if (pin > 0.0) {
		y0 *= sin(3.14159 * clamp(k * step / pin, 0.0, 1.0));
		y1 *= sin(3.14159 * clamp((k + 1.0) * step / pin, 0.0, 1.0));
	}
	float s = (y1 - y0) / step;
	return abs(p.y - mix(y0, y1, f)) / sqrt(1.0 + s * s);
}

// --- Partículas de pixel (o golpe é feito de grãos, nunca de massa: o chão e os sprites aparecem entre eles) ---

// Grão: o plano é dividido em células de 3×3 pixels de arte que andam junto com `flow` (px, deslocamento do campo no
// tempo); uma parte das células (`dens` 0..1) tem uma partícula de 1 pixel de arte (ou 2×2 com `big`) num ponto
// sorteado, que pisca com vida própria (`tm`). Devolve 0 fora da partícula, 1 na borda, 2 no miolo (partícula grande).
// Cobertura máxima: 1/9 (pequena) ou 4/9 (grande) da área.
float grain(vec2 p, vec2 flow, float dens, float seed, bool big, float tm) {
	vec2 q = p - floor(flow / PX + 0.5) * PX;
	vec2 id = floor(q / 6.0);
	vec2 f = q - id * 6.0; // 1, 3 ou 5 (centro da célula de arte)
	float hv = h21(id + seed);
	float life = fract(tm * (0.8 + 1.6 * h21(id + seed + 2.9)) + hv * 7.0);
	if (hv > dens || life > 0.82) {
		return 0.0;
	}
	vec2 at = 1.0 + 2.0 * floor(vec2(h21(id + seed + 1.7), h21(id + seed + 5.3)) * (big ? 2.0 : 3.0));
	vec2 d = f - at;
	if (abs(d.x) < 1.0 && abs(d.y) < 1.0) {
		return 2.0;
	}
	if (big && d.x > 0.0 && d.x < 3.0 && d.y > 0.0 && d.y < 3.0) {
		return 1.0;
	}
	return 0.0;
}

// Contorno tracejado de 1 pixel de arte (golpe): marca a borda exata da área que fere sem fechar uma forma sólida.
// `cell` = célula de arte (traços diagonais de 4 pixels de arte, iguais em qualquer forma e giro).
bool rim_dash(float sd, vec2 cell) {
	return sd >= 0.0 && sd < PX && fract((cell.x + cell.y) / 8.0) < 0.5;
}

// --- Aviso comum: contorno escuro por fora, fio claro tracejado por dentro, miolo pontilhado que adensa até o golpe ---

void warn_fill(inout vec4 acc, vec2 cell, float u, bool locked) {
	float lv = floor(clamp(u, 0.0, 0.999) * 4.0);
	float dens = locked ? 0.4 : 0.12 + 0.07 * lv;
	if (bayer4(cell) < dens) {
		acc = vec4(K_DEEP, 0.85);
	}
}

void warn_edge(inout vec4 acc, float sd, float m, float u, float tm, bool locked) {
	if (sd >= 0.0 && sd < PX) {
		acc = vec4(K_OUT, 1.0);
	} else if (sd < 0.0 && sd >= -PX) {
		bool blink = (locked || u > 0.75) && fract(tm * 8.0) < 0.5;
		float dash = step(0.5, fract((m - tm * 46.0) / 16.0));
		acc = vec4(blink ? K_WHITE : (dash > 0.5 ? W_HI : W_LO), 1.0);
	}
}

// Colchetes que fecham da largura dobrada até a largura real da faixa e travam (linhas que miram).
bool warn_brackets(vec2 lp, float hw, float len, float tm, float tele, float lock_t) {
	float k = clamp(tm / max(tele - lock_t, 0.01), 0.0, 1.0);
	float br = hw + (1.0 - k) * 46.0;
	return k < 1.0 && lp.x > 0.0 && lp.x < len && abs(abs(lp.y) - br - 1.0) < 1.0
			&& fract((lp.x + tm * 60.0) / 12.0) < 0.6;
}

// Setas (>) no eixo correndo para frente, até `half_h` px de través.
bool warn_arrows(vec2 lp, float half_h, float speed, float tm) {
	float cx = fract((lp.x - tm * speed) / 40.0) * 40.0;
	float ay_ = abs(lp.y);
	return ay_ < half_h && abs(cx - 20.0 + ay_ * 0.8) < 2.0;
}

// --- Básico (lendários sem passo visual próprio): forma certa, aviso com contorno, golpe na tinta ---

vec4 sk_basic(Hz h) {
	float sd;
	if (h.kind == 0) {
		sd = sd_capsule(h.lp, h.len, h.rad);
	} else if (h.kind == 1 || h.kind == 4) {
		sd = length(h.lp) - h.rad;
	} else if (h.kind == 2) {
		sd = sd_cone(h.lp, h.rad, h.reach);
	} else {
		sd = sd_ring(h.lp, h.len, h.thick, h.extra);
	}
	vec4 acc = vec4(0.0);
	if (sd >= PX) {
		return acc;
	}
	if (h.tm < h.tele) {
		float u = h.tm / h.tele;
		if (sd < 0.0) {
			over(acc, h.tint * 0.45, 0.2 + 0.25 * floor(u * 3.0) / 3.0);
		}
		warn_edge(acc, sd, h.lp.x + h.lp.y, u, h.tm, false);
		return acc;
	}
	if (rim_out(sd)) {
		return vec4(K_OUT, 1.0);
	}
	return vec4(sd > -PX * 2.0 ? h.tint : mix(h.tint, vec3(1.0), 0.5), 0.9);
}
