shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;

// Visual das regras de evolução de Psíquico e Veneno (plano 2026-12-04-ataques-erros-e-evolucao, T6, visual).
// Desenho próprio do Godot, liso (não é pixel art do web): luz somada (alfa baixo na saída premultiplicada) e só o
// que é matéria (lodo, gás, gotas) com cobertura. Paleta: rosa-violeta com brilho ciano da mente; lodo roxo e ácido
// verde. FireFx (camadas PE_* e VE_*) e o AreaSystem (camada viva: corte residual, sucção da sala, orbes) usam este
// shader. INSTANCE_CUSTOM: x = progresso 0..1, y = seed, z = parâmetro, w = modo:
//   0 estalo da divisão (Confusão: anel que estala e duas lascas que abrem para os lados; UV.x 1 = frente)
//   1 clarão de saída (Psíquico: o tiro deixa o giro; cone de luz e anel; UV.x 1 = para onde sai)
//   2 ricochete (Psicorraio: raio fino em zigue-zague que corre do atingido ao próximo; quad = distância + 48 px)
//   3 corte residual (camada viva: fenda acesa no caminho de volta do Corte Psíquico; UV.x ao longo do caminho)
//   4 virada do Corte Psíquico (crescente que acende onde a lâmina vira)
//   5 pulso que volta (Extrassensorial: anel que fecha no Pokémon com riscos de sucção; quad achatado no chão)
//   6 névoa que implode (Bola de Névoa: bruma em espiral que fecha no centro e estoura)
//   7 laço (Psicocolisão: fita que dá a volta no primeiro e aperta)
//   8 Desvarío na hora (Psicocolisão: olho em espiral com rachaduras)
//   9 fio entre os dois ecos (Teletransporte; UV.x 0 = saída, 1 = destino)
//  10 sucção da sala (camada viva; x = s de vida, y = carga até a batida 0..1, z = presença 0..1; quad achatado)
//  11 batida da sala (anel curto que fecha e explode de volta até a borda; quad achatado)
//  12 orbe (camada viva; x = s, y = força extra 0..1, z = refazendo 0..1 + 2 se é orbe extra; UV.x 1 = frente)
//  13 orbe que estoura (casca que se parte em cacos, onda até o raio do estouro)
//  14 nascimento do orbe (anel que fecha e brilho em estrela)
//  15 bomba de lama (Lama Tóxica: coroa de bolotas que voam e caem)
//  16 ferrão atravessa (anel verde furado e risco; UV.x 1 = frente)
//  17 nuvem de gás (Tóxico: nuvem que cresce, sobe e se desfaz; raio = metade do quad)
//  18 chuva ácida (gotas que caem do alto até o chão; o chão fica no último 1/z do quad, z = fração do chão)
//  19 chão corroído pela chuva (respingos em anel e fumaça; quad achatado)
//  20 estouro do Venenochoque (onda roxa, bolhas verdes que irrompem)
//  21 fosso de lama (Onda de Lama: muralha de lodo que sobe no raio e afunda; z = poças, bojos nelas)
//  22 mira do mais confuso (dois arcos que fecham no alvo do Psíquico)

#include "res://shaders/fire_common.gdshaderinc"

varying vec4 fx;
varying vec2 size_px;

void vertex() {
	fx = INSTANCE_CUSTOM;
	size_px = vec2(length(MODEL_MATRIX[0].xy), length(MODEL_MATRIX[1].xy)) * 64.0;
}

vec4 over(vec4 top, vec4 under) {
	return top + under * (1.0 - top.a);
}

// Luz somada com um pouco de cobertura.
vec4 glow_px(vec3 col, float a, float cover) {
	return vec4(col * a, a * cover);
}

// Matéria (cobre o que está atrás).
vec4 solid(vec3 col, float a) {
	return vec4(col * a, a);
}

float ease_out(float u) {
	float c = clamp(u, 0.0, 1.0);
	return 1.0 - (1.0 - c) * (1.0 - c) * (1.0 - c);
}

float ease_in(float u) {
	float c = clamp(u, 0.0, 1.0);
	return c * c * c;
}

float h1(float n) {
	return fract(sin(n * 127.1 + 311.7) * 43758.5453);
}

float band(float x, float w) {
	return 1.0 - smoothstep(0.0, w, abs(x));
}

// Mente: violeta fundo, magenta, rosa, branco.
vec3 psy_ramp(float t) {
	vec3 c = mix(vec3(0.24, 0.05, 0.42), vec3(0.86, 0.2, 0.78), smoothstep(0.0, 0.35, t));
	c = mix(c, vec3(1.0, 0.56, 0.86), smoothstep(0.35, 0.7, t));
	return mix(c, vec3(1.0, 0.95, 1.0), smoothstep(0.7, 1.0, t));
}

const vec3 MIND = vec3(0.55, 0.92, 1.0);

// Lodo: quase preto, roxo, lilás.
vec3 sludge_ramp(float t) {
	vec3 c = mix(vec3(0.12, 0.03, 0.16), vec3(0.42, 0.13, 0.55), smoothstep(0.0, 0.4, t));
	c = mix(c, vec3(0.7, 0.36, 0.86), smoothstep(0.4, 0.8, t));
	return mix(c, vec3(0.93, 0.78, 1.0), smoothstep(0.8, 1.0, t));
}

// Ácido: verde-escuro, verde, amarelo-claro.
vec3 acid_ramp(float t) {
	vec3 c = mix(vec3(0.1, 0.25, 0.04), vec3(0.45, 0.82, 0.16), smoothstep(0.0, 0.5, t));
	return mix(c, vec3(0.9, 1.0, 0.6), smoothstep(0.5, 1.0, t));
}

// Raios de estrela em volta da origem (n braços), já com queda.
float rays(vec2 v, float n, float sharp, float fall) {
	float a = atan(v.y, v.x);
	return pow(abs(cos(a * n * 0.5)), sharp) * exp(-length(v) * fall);
}

global uniform float attack_alpha; // opacidade dos golpes

void fragment() {
	float u = fx.x;
	float seed = fx.y;
	float par = fx.z;
	float mode = fx.w;
	vec2 q = UV - 0.5;
	vec2 p = q * 2.0;
	float d = length(p);
	float ang = atan(p.y, p.x);
	vec4 c = vec4(0.0);
	if (mode < 0.5) {
		// Estalo da divisão: anel fino que estala, clarão e duas lascas que abrem em V para os lados.
		float rad = 0.12 + 0.55 * ease_out(u * 1.4);
		float ring = band(d - rad, 0.03 + 0.05 * u) * (1.0 - u);
		float core = exp(-d * d * 30.0) * pow(1.0 - u, 2.0) * 1.5;
		float sl = 0.0;
		for (int k = 0; k < 2; k++) {
			float a = (k == 0 ? -0.9 : 0.9);
			vec2 dir = vec2(cos(a), sin(a));
			float along = dot(p, dir);
			float side = dot(p, vec2(-dir.y, dir.x));
			float head = 0.15 + 0.8 * ease_out(u * 1.2);
			float t = clamp(along / head, 0.0, 1.0);
			sl += step(0.0, along) * step(along, head) * band(side, 0.03 + 0.06 * t) * pow(t, 1.5);
		}
		float fade = 1.0 - smoothstep(0.55, 1.0, u);
		c = glow_px(vec3(1.0, 0.45, 0.85), ring * 1.1, 0.4);
		c = over(glow_px(MIND, sl * fade * 1.5, 0.4), c);
		c = over(glow_px(vec3(1.0, 0.92, 1.0), core, 0.2), c);
	} else if (mode < 1.5) {
		// Clarão de saída: cone de luz que dispara para a frente, anel na origem e um risco de choque.
		float x = UV.x;
		float y = (UV.y - 0.5) * 2.0;
		float ox = 0.22;
		float fwd = max(x - ox, 0.0);
		float cone = step(ox, x) * exp(-abs(y) / (0.06 + 0.5 * fwd)) * exp(-fwd * 2.2) * pow(1.0 - u, 1.6);
		vec2 o = vec2((x - ox) * size_px.x / size_px.y, y * 0.5);
		float od = length(o) * 2.0;
		float ring = band(od - (0.15 + 0.6 * ease_out(u)), 0.04 + 0.06 * u) * (1.0 - u);
		float front = 0.3 + 0.65 * ease_out(u);
		float crest = band(x - front + 0.25 * y * y, 0.03) * (1.0 - smoothstep(0.5, 0.9, abs(y))) * (1.0 - u);
		float core = exp(-od * od * 18.0) * pow(1.0 - u, 2.5) * 1.6;
		c = glow_px(vec3(1.0, 0.45, 0.85), cone * 0.9, 0.3);
		c = over(glow_px(MIND, ring * 0.6 + crest * 0.8, 0.35), c);
		c = over(glow_px(vec3(1.0, 0.85, 1.0), core * 0.8, 0.3), c);
	} else if (mode < 2.5) {
		// Ricochete: raio fino em zigue-zague, cabeça que corre do atingido (x = 0) ao próximo, estrela no salto
		// e anel no alvo quando a cabeça chega.
		float L = max(size_px.x - 48.0, 1.0);
		float xp = UV.x * size_px.x - 24.0;
		float yp = (UV.y - 0.5) * size_px.y;
		float x = clamp(xp / L, 0.0, 1.0);
		float head = clamp(u / 0.35, 0.0, 1.0);
		float seg = xp / 22.0 + seed * 13.0;
		float zig = (abs(fract(seg) - 0.5) * 4.0 - 1.0) * 5.0 * sin(3.1416 * x) * (0.6 + 0.4 * h1(floor(seg)));
		float lit = step(0.0, xp) * step(xp, L) * step(x, head);
		float dy = yp - zig;
		float fade = 1.0 - smoothstep(0.45, 1.0, u);
		float core = band(dy, 2.4) * lit;
		float halo = exp(-abs(dy) / 8.0) * lit;
		float twin = band(yp + zig * 0.6 - sin(xp * 0.35 + TIME * 20.0) * 3.0, 1.0) * lit * 0.6;
		float hx = head * L;
		float spark = exp(-length(vec2(xp - hx, yp)) / 5.0) * step(head, 0.999) * 1.4;
		float kink = rays(vec2(xp, yp) / 14.0, 4.0, 18.0, 1.2) * (1.0 - smoothstep(0.0, 0.6, u)) * 1.6;
		kink += exp(-length(vec2(xp, yp)) / 4.0) * (1.0 - u) * 1.2;
		float arrive = smoothstep(0.3, 0.4, u);
		float rr = length(vec2(xp - L, yp));
		float ring = band(rr - (4.0 + 18.0 * ease_out((u - 0.35) * 2.0)), 1.8) * arrive * (1.0 - u);
		c = glow_px(vec3(0.95, 0.35, 0.85), halo * 0.55 * fade, 0.25);
		c = over(glow_px(MIND, twin * fade, 0.3), c);
		c = over(glow_px(vec3(1.0, 0.94, 1.0), (core + spark) * fade, 0.3), c);
		c = over(glow_px(mix(MIND, vec3(1.0), 0.5), kink + ring, 0.3), c);
	} else if (mode < 3.5) {
		// Corte residual: uma fenda acesa que fica no ar onde a lâmina passou; a borda treme, o miolo é
		// quase branco e motas cintilam. Abre rápido, pulsa e fecha no fim da vida do ponto.
		float x = UV.x;
		float y = (UV.y - 0.5) * 2.0;
		float open = smoothstep(0.0, 0.08, u) * (1.0 - smoothstep(0.65, 1.0, u));
		float taper = smoothstep(0.0, 0.22, x) * smoothstep(1.0, 0.78, x);
		float wob = (fire_noise(vec2(x * 6.0 + seed * 9.0, TIME * 3.0)) - 0.5) * 0.35;
		float th = (0.16 + 0.12 * (1.0 - u)) * taper * open;
		float dy = abs(y - wob);
		float slit = 1.0 - smoothstep(th * 0.35, th, dy);
		float rim = exp(-dy / max(th * 2.5, 0.02)) * taper * open;
		float flick = 0.75 + 0.25 * sin(TIME * 23.0 + seed * 40.0 + x * 9.0);
		float mote = step(0.94, fire_noise(vec2(x * 16.0 + seed * 30.0, y * 3.0 - TIME * 2.0))) * open * taper;
		c = glow_px(vec3(0.62, 0.22, 0.9), rim * 0.55 * flick, 0.35);
		c = over(glow_px(mix(vec3(1.0, 0.5, 0.85), vec3(1.0, 0.95, 1.0), slit), slit * 0.95, 0.4), c);
		c = over(glow_px(MIND, mote * 0.8, 0.2), c);
	} else if (mode < 4.5) {
		// Virada: crescente que acende de frente para onde a lâmina volta e um anel curto.
		float ca = cos(ang);
		float arc = band(d - (0.45 + 0.25 * ease_out(u)), 0.07) * smoothstep(0.0, 0.8, ca);
		float ring = band(d - (0.1 + 0.8 * ease_out(u)), 0.03) * (1.0 - u);
		float core = exp(-d * d * 25.0) * pow(1.0 - u, 2.0);
		float fade = pow(1.0 - u, 1.3);
		c = glow_px(vec3(1.0, 0.5, 0.88), arc * fade * 1.8, 0.4);
		c = over(glow_px(MIND, ring * 1.0 + core * 1.2, 0.35), c);
	} else if (mode < 5.5) {
		// Pulso que volta: um anel cheio que fecha no Pokémon, com riscos que correm para dentro (sucção)
		// e um eco atrasado; no fim, um clarão no centro.
		float k = smoothstep(0.0, 0.85, u);
		float rad = mix(1.0, 0.06, k);
		float rad2 = mix(1.0, 0.06, smoothstep(0.1, 0.95, u));
		float ring = band(d - rad, 0.012 + 0.02 * (1.0 - u));
		float ring2 = band(d - rad2, 0.02) * 0.5;
		float cell = floor((ang + 3.1416) / TAU * 40.0);
		float hh = h1(cell + seed * 17.0);
		float sfx = fract(d * 1.6 + u * 3.5 + hh);
		float streak = step(0.8, hh + 0.2 * h1(cell * 3.1)) * band(sfx - 0.5, 0.12) * step(rad, d) * (1.0 - smoothstep(0.85, 1.0, d));
		float inside = (1.0 - smoothstep(rad * 0.6, rad, d)) * 0.08 * (1.0 - u);
		float flash = exp(-d * d * 60.0) * smoothstep(0.7, 0.95, u) * 1.8;
		float fade = 1.0 - smoothstep(0.92, 1.0, u);
		c = glow_px(vec3(0.6, 0.25, 0.9), inside * fade, 0.3);
		c = over(glow_px(vec3(0.95, 0.45, 0.88), (streak * 0.7 + ring2) * fade, 0.25), c);
		c = over(glow_px(mix(MIND, vec3(1.0, 0.42, 0.88), 0.65), ring * fade * 0.8, 0.4), c);
		c = over(glow_px(vec3(1.0, 0.9, 1.0), flash, 0.2), c);
	} else if (mode < 6.5) {
		// Névoa que implode: a bruma gira cada vez mais rápido em espiral, encolhe até o centro e estoura num
		// anel curto com brilho.
		float k = ease_in(min(u / 0.78, 1.0));
		float rad = mix(1.0, 0.08, k);
		float twist = 3.0 + 10.0 * k;
		float rr = d / max(rad, 0.05);
		float n = fire_fbm(vec2(ang * 1.6 + rr * twist - u * 9.0, rr * 2.5 + seed * 5.0));
		float body = (1.0 - smoothstep(0.55, 1.0, rr + (n - 0.5) * 0.5)) * step(u, 0.8);
		float dens = body * (0.35 + 0.65 * n) * (0.55 + 0.45 * k);
		float arms = pow(max(sin(ang * 3.0 + rr * twist * 1.4 - u * 14.0), 0.0), 6.0) * body;
		float pop = smoothstep(0.76, 0.82, u);
		float ring = band(d - (0.08 + 0.75 * ease_out((u - 0.8) * 5.0)), 0.04) * pop * (1.0 - u) * 4.0;
		float core = exp(-d * d * 80.0) * (0.4 + 1.6 * pop) * (1.0 - smoothstep(0.85, 1.0, u)) * smoothstep(0.2, 0.6, u);
		vec3 mist = mix(vec3(0.62, 0.52, 0.86), vec3(0.98, 0.84, 1.0), n);
		c = solid(mist, dens * 0.55);
		c = over(glow_px(vec3(1.0, 0.6, 0.9), arms * 0.6, 0.3), c);
		c = over(glow_px(mix(MIND, vec3(1.0), 0.5), ring + core, 0.3), c);
	} else if (mode < 7.5) {
		// Laço: a fita dá a volta no primeiro (a cabeça corre o círculo), aperta e dá um clarão.
		float draw_ = clamp(u / 0.45, 0.0, 1.0);
		float cinch = smoothstep(0.45, 0.7, u);
		float rad = mix(0.72, 0.42, cinch);
		float a01 = fract((ang + 3.1416) / TAU + 0.25 + seed);
		float drawn = step(a01, draw_);
		float wave = sin(a01 * 40.0 - TIME * 18.0) * 0.02;
		float rib = band(d - rad - wave, 0.05 + 0.03 * cinch) * drawn;
		float headd = abs(a01 - draw_);
		float head = exp(-headd * 30.0) * band(d - rad, 0.12) * (1.0 - cinch);
		float flash = exp(-d * d * 8.0) * cinch * (1.0 - smoothstep(0.7, 1.0, u)) * 0.8;
		float fade = 1.0 - smoothstep(0.75, 1.0, u);
		c = glow_px(mix(vec3(1.0, 0.45, 0.85), vec3(1.0, 0.9, 1.0), cinch), rib * fade * 1.1, 0.35);
		c = over(glow_px(MIND, head * 1.5 + flash, 0.3), c);
	} else if (mode < 8.5) {
		// Desvarío na hora: um olho em espiral que gira, rachaduras que abrem e um anel violeta.
		float open = ease_out(u * 2.5);
		float spiral = pow(max(sin(ang * 2.0 + log(max(d, 0.02)) * 6.0 + TIME * 9.0), 0.0), 3.0) * (1.0 - smoothstep(0.2, 0.75 * open, d)) * smoothstep(0.03, 0.12, d);
		float eye = band(p.y / max(0.02 + 0.12 * (1.0 - abs(p.x) / 0.5), 0.001), 1.0) * step(abs(p.x), 0.5) * band(u - 0.25, 0.25);
		float crack = 0.0;
		for (int k = 0; k < 6; k++) {
			float a = float(k) / 6.0 * TAU + seed * 6.0;
			vec2 dir = vec2(cos(a), sin(a));
			float along = dot(p, dir);
			float side = dot(p, vec2(-dir.y, dir.x)) + sin(along * 22.0 + float(k)) * 0.03;
			crack += step(0.12, along) * step(along, 0.2 + 0.75 * open) * band(side, 0.018) * (1.0 - along);
		}
		float ring = band(d - (0.2 + 0.7 * open), 0.03) * (1.0 - u);
		float fade = 1.0 - smoothstep(0.6, 1.0, u);
		c = glow_px(vec3(0.6, 0.18, 0.95), spiral * fade * 0.9, 0.4);
		c = over(glow_px(vec3(1.0, 0.6, 0.95), (crack * 1.4 + ring) * fade, 0.3), c);
		c = over(glow_px(mix(MIND, vec3(1.0), 0.6), eye * 1.6, 0.3), c);
	} else if (mode < 9.5) {
		// Fio entre os ecos: fio ondulado e fino; pulsos correm nos dois sentidos e, no fim, ele arrebenta
		// do meio para as pontas (os dois ecos implodem juntos).
		float x = UV.x;
		float y = (UV.y - 0.5) * size_px.y;
		float L = size_px.x;
		float wav = sin(x * L / 18.0 - TIME * 8.0 + seed * 9.0) * 2.5 * sin(3.1416 * x);
		float snap = smoothstep(0.82, 1.0, u);
		float cut = step(snap * 0.5, abs(x - 0.5));
		float thread = band(y - wav, 1.2) * cut;
		float halo = exp(-abs(y - wav) / 4.0) * cut;
		float pulse = 0.0;
		for (int k = 0; k < 2; k++) {
			float px = fract(TIME * 0.9 + float(k) * 0.5);
			float xx = k == 0 ? px : 1.0 - px;
			pulse += exp(-abs(x - xx) * L / 10.0) * band(y - wav, 3.0);
		}
		float show = smoothstep(0.0, 0.12, u) * (1.0 - smoothstep(0.9, 1.0, u));
		c = glow_px(vec3(0.9, 0.4, 0.9), halo * 0.35 * show, 0.25);
		c = over(glow_px(mix(MIND, vec3(1.0), 0.3), (thread * 0.8 + pulse * 1.2) * show, 0.3), c);
	} else if (mode < 10.5) {
		// Sucção da sala: braços em espiral que correm para o centro, mais fortes perto da batida; borda que
		// acende com a carga e um nó de luz no meio.
		float t = u;
		float charge = seed;
		float pres = par;
		float spir = sin(ang * 3.0 + log(max(d, 0.03)) * 5.0 + t * 7.0);
		float arms = pow(max(spir, 0.0), 5.0) * smoothstep(0.08, 0.3, d) * (1.0 - smoothstep(0.82, 1.0, d));
		float cell = floor((ang + 3.1416) / TAU * 28.0);
		float hh = h1(cell + floor(t * 1.7) * 7.0);
		float fl = fract(d * 1.3 + t * 1.7 + hh);
		float streak = step(0.72, hh) * band(fl - 0.5, 0.1) * step(d, 0.95);
		float rim = band(d - 0.97, 0.04) * (0.25 + 0.75 * charge * charge);
		float core = exp(-d * d * 30.0) * (0.15 + 0.85 * charge * charge);
		float k = pres * (0.35 + 0.65 * charge);
		c = glow_px(vec3(0.7, 0.25, 0.95), arms * 0.45 * k, 0.3);
		c = over(glow_px(vec3(1.0, 0.55, 0.9), (streak * 0.6) * pres + rim * pres, 0.3), c);
		c = over(glow_px(mix(MIND, vec3(1.0), 0.5), core * pres, 0.3), c);
	} else if (mode < 11.5) {
		// Batida: um anel claro fecha da borda ao centro, um clarão, e a onda volta forte até a borda com
		// rachaduras de luz.
		float inw = clamp(u / 0.2, 0.0, 1.0);
		float outw = clamp((u - 0.2) / 0.8, 0.0, 1.0);
		float r_in = mix(1.0, 0.05, ease_in(inw));
		float r_out = 0.05 + 0.95 * ease_out(outw);
		float ring_in = band(d - r_in, 0.035) * step(u, 0.2);
		float ring_out = band(d - r_out, 0.03 + 0.06 * outw) * step(0.2, u) * (1.0 - outw);
		float wake = step(0.2, u) * step(d, r_out) * smoothstep(r_out * 0.6, r_out, d) * (1.0 - outw) * 0.16;
		float crack = 0.0;
		for (int k = 0; k < 8; k++) {
			float a = float(k) / 8.0 * TAU + seed * 4.0;
			vec2 dir = vec2(cos(a), sin(a));
			float along = dot(p, dir);
			float side = dot(p, vec2(-dir.y, dir.x)) + sin(along * 18.0 + float(k) * 2.0) * 0.025;
			crack += step(0.05, along) * step(along, r_out) * band(side, 0.015);
		}
		crack *= step(0.2, u) * (1.0 - outw);
		float flash = exp(-d * d * 25.0) * band(u - 0.2, 0.12) * 2.0;
		c = glow_px(vec3(0.85, 0.3, 0.9), wake, 0.3);
		c = over(glow_px(mix(vec3(1.0, 0.6, 0.92), vec3(1.0), 0.3), ring_in * 1.2 + ring_out * 1.3 + crack, 0.35), c);
		c = over(glow_px(vec3(1.0, 0.95, 1.0), flash, 0.25), c);
	} else if (mode < 12.5) {
		// Orbe: miolo branco, corpo rosa com braços que giram, borda violeta, halo e cauda curta atrás; o orbe extra
		// tem um anel ciano; a força extra cresce o halo e faz faíscas; refazendo, a luz se junta de fora para dentro.
		float t = u;
		float boost = seed;
		bool extra = par >= 1.5;
		float regrow = clamp(extra ? par - 2.0 : par, 0.0, 1.0);
		vec2 v = q * 6.0; // em raios do orbe (o quad tem 6 raios de lado)
		float l = length(v);
		float a = atan(v.y, v.x);
		float R = 0.95 * regrow;
		float body = 1.0 - smoothstep(R - 0.12, R, l);
		float arm = pow(max(sin(a * 2.0 - l * 4.0 + t * 12.0), 0.0), 2.0);
		float shade = clamp(1.0 - l / max(R, 0.01), 0.0, 1.0);
		vec3 col = psy_ramp(0.35 + 0.45 * shade + 0.2 * arm * shade);
		float tail = step(v.x, 0.0) * exp(v.x / 1.1) * band(v.y, 0.55 * exp(v.x / 2.0)) * regrow;
		float halo = exp(-max(l - R, 0.0) * (2.4 - 1.0 * boost)) * (0.35 + 0.5 * boost) * regrow;
		float spark = step(0.93, fire_noise(vec2(a * 3.0 + t * 7.0, l * 5.0 - t * 9.0))) * boost * band(l - R - 0.4, 0.35);
		float ex = extra ? band(l - (R + 0.35 + 0.06 * sin(t * 10.0)), 0.07) * regrow : 0.0;
		float gather = (1.0 - regrow) * band(l - (0.3 + 1.6 * (1.0 - regrow)), 0.12);
		c = glow_px(vec3(0.9, 0.35, 0.85), halo * 0.6 + tail * 0.55, 0.3);
		c = over(glow_px(MIND, ex * 1.2 + spark * 1.2 + gather, 0.3), c);
		c = over(solid(col, body * 0.95), c);
	} else if (mode < 13.5) {
		// Orbe que estoura: clarão, onda até a borda (raio do estouro), cacos de luz que voam e motas.
		float rad = 0.08 + 0.9 * ease_out(u * 1.2);
		float ring = band(d - rad, 0.03 + 0.05 * u) * (1.0 - u);
		float core = exp(-d * d * 40.0 / (0.08 + u)) * pow(1.0 - u, 2.2) * 1.8;
		float shard = 0.0;
		for (int k = 0; k < 9; k++) {
			float a = (float(k) + h1(float(k) + seed * 31.0) * 0.6) / 9.0 * TAU;
			vec2 dir = vec2(cos(a), sin(a));
			float along = dot(p, dir);
			float side = dot(p, vec2(-dir.y, dir.x));
			float hd = 0.1 + 0.85 * ease_out(u * (1.0 + 0.4 * h1(float(k) * 7.0 + seed)));
			float len = 0.26 * (1.0 - u * 0.5);
			float t = clamp((hd - along) / len, 0.0, 1.0);
			shard += step(hd - len, along) * step(along, hd) * band(side, 0.08 * (1.0 - t)) * (1.0 - t * 0.4);
		}
		float fade = 1.0 - smoothstep(0.6, 1.0, u);
		c = glow_px(vec3(0.9, 0.4, 0.95), ring * 0.9, 0.3);
		c = over(glow_px(mix(vec3(1.0, 0.55, 0.92), MIND, 0.35), shard * fade * 1.6, 0.4), c);
		c = over(glow_px(vec3(1.0, 0.95, 1.0), core, 0.25), c);
	} else if (mode < 14.5) {
		// Nascimento do orbe: anel que fecha e um brilho de quatro pontas.
		float rad = mix(1.0, 0.15, ease_out(u * 1.3));
		float ring = band(d - rad, 0.06) * (1.0 - smoothstep(0.6, 1.0, u));
		float star = rays(p * 2.0, 4.0, 40.0, 2.5) * band(u - 0.5, 0.4) * 1.6;
		float core = exp(-d * d * 30.0) * band(u - 0.55, 0.35);
		c = glow_px(MIND, ring * 0.9, 0.3);
		c = over(glow_px(vec3(1.0, 0.9, 1.0), star + core, 0.25), c);
	} else if (mode < 15.5) {
		// Bomba de lama: o lodo estoura numa coroa de bolotas que voam para fora e caem (bolotas fundidas),
		// com brilho lilás em cima, pingos de ácido e uma onda baixa.
		float field = 0.0;
		float hi = 0.0;
		float g = u * u * 0.35;
		float spread = ease_out(u * 1.3);
		for (int k = 0; k < 10; k++) {
			float hk = h1(float(k) + seed * 41.0);
			float a = (float(k) + hk * 0.7) / 10.0 * TAU;
			float dist = spread * (0.45 + 0.45 * hk);
			vec2 cc = vec2(cos(a), sin(a) * 0.8) * dist + vec2(0.0, g);
			float r = (0.13 + 0.06 * h1(float(k) * 3.0 + seed)) * (1.0 - 0.55 * u);
			vec2 dv = p - cc;
			field += r * r / max(dot(dv, dv), 0.0004);
			hi += (r * r * 0.35) / max(dot(dv + vec2(r * 0.35, r * 0.4), dv + vec2(r * 0.35, r * 0.4)), 0.0004);
		}
		float dome = 0.42 * (1.0 - ease_out(u * 2.2));
		field += dome * dome / max(d * d, 0.0004);
		float body = smoothstep(0.9, 1.2, field);
		float rim = body * (1.0 - smoothstep(1.2, 2.2, field));
		float lit = smoothstep(1.0, 2.5, hi);
		vec3 col = sludge_ramp(0.35 + 0.25 * (1.0 - rim) + 0.45 * lit);
		float speck = step(0.9, fire_noise(p * 14.0 + seed * 20.0)) * body;
		col = mix(col, vec3(0.6, 0.95, 0.25), speck * 0.8);
		float wave = band(d - (0.15 + 0.85 * ease_out(u)), 0.025) * (1.0 - u) * 0.7;
		float fade = 1.0 - smoothstep(0.7, 1.0, u);
		c = glow_px(vec3(0.75, 0.45, 0.95), wave, 0.3);
		c = over(solid(col, body * fade), c);
	} else if (mode < 16.5) {
		// Ferrão atravessa: um anel verde visto de lado (a pele furada) e um risco claro que passa por ele.
		float x = (UV.x - 0.5) * 2.0;
		float y = (UV.y - 0.5) * 2.0;
		float ell = length(vec2(x * 3.2, y * (1.0 + 0.4 * u)));
		float ring = band(ell - (0.55 + 0.35 * ease_out(u)), 0.12) * (1.0 - u);
		float streak = band(y, 0.06) * smoothstep(-1.0, 0.2, x) * (1.0 - smoothstep(0.2, 1.0, x)) * (1.0 - smoothstep(0.2, 0.7, u));
		c = glow_px(vec3(0.65, 1.0, 0.35), ring * 1.6, 0.45);
		c = over(glow_px(vec3(0.95, 1.0, 0.85), streak, 0.3), c);
	} else if (mode < 17.5) {
		// Nuvem de gás: bolhas de fumaça que crescem do centro até o raio, sobem devagar e se desfazem; verde
		// doentio no miolo, roxo na borda, com luz de cima.
		float grow = 0.5 + 0.5 * ease_out(u * 2.0);
		vec2 v = p + vec2(0.0, u * 0.18);
		float t = TIME * 0.35;
		float n = fire_fbm(v * 2.2 / grow + vec2(seed * 7.0, -u * 1.5 + t));
		float n2 = fire_fbm(v * 4.5 / grow + vec2(-u * 2.0 + seed * 3.0, t * 1.4));
		float r = length(v * vec2(1.0, 1.15)) / grow;
		float shape = 1.0 - smoothstep(0.62, 1.0, r + (n - 0.5) * 0.45);
		float dens = shape * (0.55 + 0.45 * n) * smoothstep(0.0, 0.08, u) * (1.0 - smoothstep(0.5, 1.0, u));
		float lit = clamp(n2 - fire_fbm(v * 4.5 / grow + vec2(-u * 2.0 + seed * 3.0, t * 1.4) + vec2(0.0, 0.12)) + 0.5, 0.0, 1.0);
		vec3 col = mix(vec3(0.46, 0.22, 0.58), vec3(0.58, 0.86, 0.26), (1.0 - smoothstep(0.1, 0.85, r)) * (0.45 + 0.55 * n));
		col = mix(col * 0.75, col * 1.25 + vec3(0.06), lit);
		float pop = step(0.965, fire_noise(v * 10.0 + vec2(seed * 50.0, TIME * 2.0))) * shape * (1.0 - u);
		c = solid(col, dens * 0.72);
		c = over(glow_px(vec3(0.85, 1.0, 0.55), pop * 0.8, 0.3), c);
	} else if (mode < 18.5) {
		// Chuva ácida: gotas verdes caem do alto até o chão dentro do raio; cada coluna tem três gotas com
		// tempos sorteados. O chão é a faixa de baixo do quad (fração `par`).
		float W = size_px.x;
		float H = size_px.y;
		float gh = H * par;
		float xp = UV.x * W;
		float yp = UV.y * H;
		float colw = 7.0;
		float ci = floor(xp / colw);
		float xc = (ci + 0.5) * colw;
		float rx = (xc / W - 0.5) * 2.0;
		float chord = sqrt(max(1.0 - rx * rx, 0.0));
		float acc = 0.0;
		for (int k = 0; k < 3; k++) {
			float hk = h1(ci * 3.1 + float(k) * 17.0 + seed * 91.0);
			float hy = h1(ci * 7.7 + float(k) * 5.0 + seed * 13.0);
			float t0 = hk * 0.45;
			float tt = (u - t0) / 0.28;
			float gy = H - gh * 0.5 + (hy - 0.5) * gh * chord;
			float y = mix(gy - H + gh * 0.5, gy, clamp(tt, 0.0, 1.0));
			float dy = yp - y;
			float vis = step(0.0, tt) * step(tt, 1.0) * step(0.05, chord);
			acc += vis * band(xp - xc - hk * 2.0, 1.7) * step(-9.0, dy) * step(dy, 1.5) * (0.5 + 0.5 * (dy + 9.0) / 10.5);
		}
		c = glow_px(acid_ramp(0.6), min(acc, 1.0) * 1.3, 0.7);
	} else if (mode < 19.5) {
		// Chão corroído: respingos que abrem em anel em pontos sorteados, mancha verde que chia e fumaça clara.
		float cellw = 0.28;
		vec2 g = p / cellw;
		vec2 gi = floor(g);
		float acc = 0.0;
		for (int oy = -1; oy <= 1; oy++) {
			for (int ox = -1; ox <= 1; ox++) {
				vec2 id = gi + vec2(float(ox), float(oy));
				vec2 cc = (id + 0.5 + (vec2(h1(id.x * 3.1 + id.y * 7.3 + seed * 11.0), h1(id.x * 5.7 + id.y * 1.9 + seed * 3.0)) - 0.5) * 0.7) * cellw;
				if (length(cc) > 0.92) continue;
				float t0 = 0.08 + 0.4 * h1(id.x * 1.3 + id.y * 9.1 + seed);
				float tt = (u - t0) / 0.35;
				if (tt < 0.0 || tt > 1.0) continue;
				float rr = length(p - cc);
				acc += band(rr - 0.03 - 0.12 * ease_out(tt), 0.025) * (1.0 - tt) + exp(-rr * rr * 900.0) * (1.0 - tt);
			}
		}
		float stain = (1.0 - smoothstep(0.6, 1.0, d)) * smoothstep(0.0, 0.25, u) * (1.0 - smoothstep(0.55, 1.0, u)) * 0.22;
		float edge = band(d - 0.96, 0.03) * smoothstep(0.0, 0.2, u) * (1.0 - smoothstep(0.5, 1.0, u)) * 0.6;
		float smoke = fire_fbm(p * 3.0 + vec2(seed * 9.0, -TIME * 0.8)) * stain * 1.5;
		c = solid(vec3(0.2, 0.32, 0.06), stain);
		c = over(glow_px(acid_ramp(0.62), min(acc, 1.0) * 1.2 + edge, 0.5), c);
		c = over(glow_px(vec3(0.85, 0.95, 0.75), smoke * 0.35, 0.3), c);
	} else if (mode < 20.5) {
		// Estouro do Venenochoque: o veneno de quem já estava envenenado ferve e explode: onda roxa que ondula,
		// bolhas verdes que irrompem dentro dela e clarão lilás.
		float rad = 0.1 + 0.85 * ease_out(u * 1.25);
		float wob = sin(ang * 7.0 + seed * 20.0 + u * 6.0) * 0.03;
		float ring = band(d - rad - wob, 0.035 + 0.07 * u) * (1.0 - u);
		float fill = step(d, rad) * smoothstep(rad * 0.3, rad, d) * (1.0 - u) * 0.35;
		float bub = 0.0;
		for (int k = 0; k < 7; k++) {
			float hk = h1(float(k) * 2.3 + seed * 17.0);
			float a = hk * TAU;
			float dist = rad * (0.25 + 0.6 * h1(float(k) * 9.1 + seed));
			vec2 cc = vec2(cos(a), sin(a)) * dist;
			float r = (0.05 + 0.06 * hk) * (1.0 - smoothstep(0.55, 0.85, u));
			float bl = length(p - cc);
			bub += band(bl - r, 0.02) + step(bl, r) * 0.25;
		}
		float core = exp(-d * d * 30.0 / (0.1 + u)) * pow(1.0 - u, 2.0) * 1.5;
		c = glow_px(vec3(0.5, 0.15, 0.65), fill, 0.4);
		c = over(glow_px(vec3(0.8, 0.45, 1.0), ring * 1.1, 0.35), c);
		c = over(glow_px(vec3(0.7, 1.0, 0.35), min(bub, 1.2) * (1.0 - u), 0.35), c);
		c = over(glow_px(vec3(0.95, 0.85, 1.0), core, 0.25), c);
	} else if (mode < 21.5) {
		// Fosso de lama: uma muralha de lodo sobe no raio do anel e afunda; onde nascem as poças, o lodo
		// se avoluma e respinga.
		float n = max(par, 1.0);
		float R = 0.7; // area_system.gd MOAT_RING_UV
		float rise = smoothstep(0.0, 0.25, u) * (1.0 - smoothstep(0.45, 1.0, u));
		float sect = fract(ang / TAU * n + 0.5) - 0.5;
		float bulge = exp(-sect * sect * 40.0);
		float th = (0.05 + 0.07 * bulge) * rise;
		float wn = fire_noise(vec2(ang * 6.0 + seed * 9.0, u * 4.0)) - 0.5;
		float dd = d - R - wn * 0.03;
		float wall = 1.0 - smoothstep(th * 0.6, th, abs(dd));
		float lit = smoothstep(0.0, -th, dd);
		vec3 col = sludge_ramp(0.35 + 0.5 * lit + 0.15 * bulge);
		float glow = exp(-abs(dd) / max(th * 1.4, 0.01)) * rise * 0.28;
		c = glow_px(vec3(0.6, 0.3, 0.85), glow, 0.3);
		c = over(solid(col, wall * 0.95), c);
	} else {
		// Mira do mais confuso: dois arcos que giram e fecham no alvo, com um ponto ciano no meio.
		float rad = mix(1.0, 0.45, ease_out(u * 1.6));
		float rot = ang + u * 6.0;
		float arcs = band(d - rad, 0.05) * step(0.25, abs(sin(rot)));
		float dot_ = exp(-d * d * 80.0) * smoothstep(0.3, 0.6, u);
		float fade = 1.0 - smoothstep(0.7, 1.0, u);
		c = glow_px(vec3(1.0, 0.55, 0.9), arcs * fade, 0.35);
		c = over(glow_px(MIND, dot_ * fade * 1.5, 0.3), c);
	}
	if (c.a <= 0.002 && max(c.r, max(c.g, c.b)) <= 0.002) discard;
	COLOR = c;
	COLOR *= attack_alpha;
}
