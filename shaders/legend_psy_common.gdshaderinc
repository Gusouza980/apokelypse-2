// Peças da família psíquica (Mew e Mewtwo; plano docs/plans/2026-12-10-ataques-dos-lendarios.md, passo visual): faixa
// psíquica em partículas, losango e prisma de cristal e o cristal temporário que o chefe cria (skin interna 100).
// Incluir DEPOIS de legend_common.gdshaderinc. Cada shader define a paleta pelos papéis (o nome é o papel no Mew, a cor
// muda por lendário): P_MAG (tom médio escuro), P_PINK (tom médio), P_LIL (acento frio), P_PALE (claro), além de
// K_OUT, K_DEEP e K_WHITE do comum.

float adiff(float a, float b) {
	return abs(mod(a - b + 3.14159265, 6.2831853) - 3.14159265);
}

// Faixa psíquica pela coordenada v (−1 = borda de trás, +1 = borda da frente): crista clara na frente, magenta atrás,
// ondulação que corre.
vec3 psy_band(float v, float ripple) {
	float t = v * 0.5 + 0.5 + ripple;
	if (t > 0.86) {
		return K_WHITE;
	}
	if (t > 0.64) {
		return P_PALE;
	}
	if (t > 0.4) {
		return P_PINK;
	}
	if (t > 0.18) {
		return P_MAG;
	}
	return K_DEEP;
}

// Faixa em partículas: só a crista da frente fica contínua (1–4 px); o resto vira grãos que adensam para a frente.
vec4 psy_px(float v, float rip, vec2 p, vec2 flow, float tm, float seed) {
	float t = v * 0.5 + 0.5 + rip;
	if (t > 0.93) {
		return vec4(K_WHITE, 1.0);
	}
	float g = grain(p, flow, clamp(t * 0.9, 0.12, 0.82), seed, t > 0.45, tm);
	if (g == 0.0) {
		return vec4(0.0);
	}
	return vec4(psy_band(v + (g > 1.5 ? 0.35 : 0.0), rip), 1.0);
}

// Losango de cristal com faces (clara em cima, escura embaixo) e contorno.
vec4 crystal_px(vec2 p, float hx, float hy) {
	float sd = sd_diamond(p, hx, hy);
	if (rim_out(sd)) {
		return vec4(K_OUT, 1.0);
	}
	if (sd >= 0.0) {
		return vec4(0.0);
	}
	vec3 c = p.y < 0.0 ? (p.x > 0.0 ? K_WHITE : P_PALE) : (p.x > 0.0 ? P_PINK : P_MAG);
	if (abs(p.y) < 1.0 && p.x > -hx * 0.5) {
		c = K_WHITE;
	}
	return vec4(c, 1.0);
}

// --- Cristal da Ruptura (bloqueador temporário): sobe do chão, racha a cada golpe absorvido, estilhaça ---

// Prisma de cristal com a ponta para cima: base em y = 0, altura H, meia-largura W (px de mundo; y < 0 = para cima).
vec4 prism(vec2 p, float W, float H) {
	float ax_ = abs(p.x);
	float top = -H + ax_ * 0.9;
	float bot = (W - ax_) * 0.3;
	if (ax_ > W + PX || p.y < top - PX || p.y > bot + PX) {
		return vec4(0.0);
	}
	float m = min(W - ax_, min(p.y - top, bot - p.y));
	if (m < 0.0) {
		return m > -PX ? vec4(K_OUT, 1.0) : vec4(0.0);
	}
	if (m < PX) {
		return vec4(K_OUT, 1.0);
	}
	vec3 c = p.x < -W * 0.35 ? P_PALE : (p.x > W * 0.35 ? P_MAG : P_PINK);
	if (p.y < top + W * 0.7) {
		c = p.x < 0.0 ? K_WHITE : P_LIL;
	}
	if (abs(p.x + W * 0.35) < 1.0 || abs(p.x - W * 0.35) < 1.0) {
		c = p.x < 0.0 ? K_WHITE : P_PINK;
	}
	return vec4(c, 1.0);
}

vec4 sk_crystal_block(Hz h) {
	vec2 lp = h.lp;
	float r0 = h.rad;
	float hp = h.reach;
	float gone = h.len;
	float age = h.tm;
	vec4 acc = vec4(0.0);
	float frame = floor(age * 12.0);
	if (gone >= 0.0) {
		// estilhaços voando e caindo, somem em pontilhado
		float k = gone / 0.5;
		for (int i = 0; i < 8; i++) {
			float fi = float(i);
			float a = fi * 0.785 + h.seed;
			vec2 v = vec2(cos(a), sin(a) * 0.6 - 0.9) * (90.0 + 50.0 * h21(vec2(fi, h.seed)));
			vec2 c = vec2(0.0, -r0) + v * gone + vec2(0.0, 260.0 * gone * gone);
			float sa = gone * 14.0 + fi;
			vec2 p = lp - c;
			p = vec2(cos(sa) * p.x + sin(sa) * p.y, -sin(sa) * p.x + cos(sa) * p.y);
			vec4 s = crystal_px(p, 6.0, 3.0);
			if (s.a > 0.0 && bayer4(h.cell) > k) {
				acc = s;
			}
		}
		float ring = r0 * 0.8 + gone * 120.0;
		vec2 e = lp / vec2(1.0, 0.45);
		if (abs(length(e) - ring) < 1.5 && bayer4(h.cell) > k) {
			acc = vec4(P_LIL, 1.0);
		}
		return acc;
	}
	float rise = clamp(age / h.tele, 0.0, 1.0);
	rise = min(rise * (1.0 + 0.35 * sin(rise * 3.14159)), 1.12);
	// pegada no chão: o círculo que protege (raio do bloqueador), pontilhado rosa, e poeira na subida
	vec2 e = lp / vec2(1.0, 0.5);
	float de = length(e);
	if (abs(de - r0) < 1.0 && fract(ang(e) / 6.2832 * 16.0 - age * 0.5) < 0.5) {
		acc = vec4(P_PINK, 1.0);
	}
	if (age < 0.5 && abs(de - r0 * (0.6 + age * 2.4)) < 1.5) {
		acc = vec4(P_PALE, 1.0);
	}
	if (de < r0 * 0.9 && bayer4(h.cell) < 0.5) {
		acc = vec4(K_OUT, 0.45);
	}
	// cacho: o cristal grande no meio e dois menores inclinados
	float H = r0 * 2.7 * rise;
	float W = r0 * 0.62;
	vec2 base = vec2(0.0, r0 * 0.15);
	vec4 side_l = prism(vec2((lp.x + W * 1.05) * 0.94 - (lp.y - base.y) * 0.35, lp.y - base.y), W * 0.55, H * 0.55);
	vec4 side_r = prism(vec2((lp.x - W * 1.05) * 0.94 + (lp.y - base.y) * 0.35, lp.y - base.y), W * 0.55, H * 0.6);
	if (side_l.a > 0.0) {
		acc = side_l;
	}
	if (side_r.a > 0.0) {
		acc = side_r;
	}
	vec4 main_ = prism(lp - base, W, H);
	if (main_.a > 0.0) {
		acc = main_;
		// rachaduras: uma por golpe absorvido (o cristal aguenta 2)
		float cracks_n = clamp(2.0 - hp, 0.0, 2.0);
		for (int i = 0; i < 2; i++) {
			if (float(i) >= cracks_n || main_.rgb == K_OUT) {
				continue;
			}
			vec2 q = vec2(-(lp.y - base.y), lp.x - (float(i) - 0.5) * W * 0.6);
			if (zig(q, 3.0, 8.0, h.seed * 5.0 + float(i), 0.0) < 0.8 && -(lp.y - base.y) < H * 0.8) {
				acc = vec4(fract(age * 6.0) < 0.5 && age < 99.0 ? K_OUT : K_DEEP, 1.0);
			}
		}
		// brilho que corre de baixo para cima
		float sweep = fract(age * 0.6) * (H + 30.0);
		if (abs(-(lp.y - base.y) - sweep + lp.x * 0.5) < 1.5 && main_.rgb != K_OUT) {
			acc = vec4(K_WHITE, 1.0);
		}
	}
	return acc;
}
