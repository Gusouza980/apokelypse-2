shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;

// Visual das regras de Normal (base que faltava e evoluções; plano 2026-12-04-ataques-erros-e-evolucao,
// visual de Normal). Desenho próprio do Godot, liso (não é pixel art do web): luz somada (alfa baixo na
// saída premultiplicada) e só o que precisa cobrir (presas, fumaça, chão queimado) com alfa cheio.
// FireFx (camadas NE_*) e o AreaSystem (camada viva: carga da Explosão e anel do pulso) usam este shader.
// INSTANCE_CUSTOM: x = progresso 0..1, y = seed, z = parâmetro, w = modo:
//   0 onda de choque no chão (quad achatado; z: 0 poeira, 1 Revancha, 2 quente)
//   1 golpe de ar para a frente (Derribo evoluído; UV.x 0 = trás, 1 = frente)
//   2 impacto em 360° do Gigaimpacto (raios de impacto, anel vermelho, clarão)
//   3 a Revancha que se solta do corpo (chamas vermelhas que sobem e se abrem)
//   4 mordida (duas arcadas que fecham no alvo; z = 1: segunda mordida, girada e avermelhada)
//   5 pedaço de vida arrancado (caco da barra de vida que gira no arco do FireFx)
//   6 estouro da Explosão (clarão, bola de fogo, fumaça)
//   7 chão queimado da Explosão (quad achatado; brasas que esfriam)
//   8 estouro pequeno (z: 0 reação em cadeia, 1 soco, 2 contragolpe)
//   9 raio prismático (z = 0, 1, 2: cor; UV.x 0 = onde abre, 1 = ponta)
//  10 clarão da divisão (z: 0 prisma, 1 triângulo que se parte)
//  11 cintilar da estrela (Rapidez que segue para o próximo)
//  12 mira em quem bateu (Desquite; z = 1: contragolpe)
//  13 "!" da Emboscada · 14 linhas de foco que fecham no grupo
//  15 ressonância da Hipervoz (z = intensidade 0..1)
//  16 estouro que atordoa (boneco evoluído: anel e estrelas)
//  17 linhas de velocidade (Ataque Rápido evoluído; UV.x 1 = frente)
//  18 setas da prioridade (Ataque Rápido ao apanhar)
//  19 volta extra do Giro Rápido (quad achatado; z = voltas)
//  20 faísca do Triataque (z: 0 fogo, 1 elétrico, 2 gelo)
//  21 carga da Explosão no corpo (camada viva; x = carga 0..1)
//  22 anel do pulso da Explosão (camada viva; quad = frente × 2 + PULSE_PAD × 2)

#include "res://shaders/fire_common.gdshaderinc"

const float PULSE_PAD = 14.0; // area_system.gd NE_PULSE_PAD

varying vec4 fx;
varying vec2 size_px;

void vertex() {
	fx = INSTANCE_CUSTOM;
	size_px = vec2(length(MODEL_MATRIX[0].xy), length(MODEL_MATRIX[1].xy)) * 64.0;
}

vec4 over(vec4 top, vec4 under) {
	return top + under * (1.0 - top.a);
}

float ease_out(float u) {
	float c = clamp(u, 0.0, 1.0);
	return 1.0 - (1.0 - c) * (1.0 - c) * (1.0 - c);
}

float h1(float n) {
	return fract(sin(n * 127.1 + 311.7) * 43758.5453);
}

vec3 hue(float h) {
	vec3 k = clamp(abs(fract(h + vec3(0.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
	return k;
}

// Raiva: vinho, vermelho, rosa, branco.
vec3 rage_ramp(float t) {
	vec3 c = mix(vec3(0.18, 0.0, 0.02), vec3(0.78, 0.06, 0.08), smoothstep(0.0, 0.3, t));
	c = mix(c, vec3(1.0, 0.3, 0.26), smoothstep(0.3, 0.65, t));
	c = mix(c, vec3(1.0, 0.88, 0.85), smoothstep(0.65, 1.0, t));
	return c;
}

// Luz somada com um pouco de cobertura (o branco do chão não apaga o efeito).
vec4 glow_px(vec3 col, float a, float cover) {
	return vec4(col * a, a * cover);
}

// Estrela de `n` pontas (raio externo 1, interno `k`), distância aproximada à borda (< 0 dentro).
float star_sd(vec2 p, float n, float k) {
	float an = 3.14159 / n;
	float a = mod(atan(p.x, -p.y) + an, 2.0 * an) - an;
	vec2 q = length(p) * vec2(cos(a), abs(sin(a)));
	vec2 tip = vec2(1.0, 0.0);
	vec2 inn = vec2(k * cos(an), k * sin(an));
	vec2 e = inn - tip;
	vec2 w = q - tip;
	float t = clamp(dot(w, e) / dot(e, e), 0.0, 1.0);
	float d = length(w - e * t);
	return (w.x * e.y - w.y * e.x) < 0.0 ? -d : d;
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
		// Onda de choque no chão: frente clara fina, poeira turbulenta atrás e riscos radiais.
		float grow = ease_out(u * 1.1);
		float rad = 0.12 + 0.8 * grow;
		float n = fire_fbm(vec2(ang * 2.5 + seed * 9.0, d * 5.0 - u * 4.0));
		float edge = abs(d - rad + (n - 0.5) * 0.06);
		float front = 1.0 - smoothstep(0.0, 0.025 + 0.04 * u, edge);
		float behind = clamp((rad - d) / (0.22 * (0.4 + u)), 0.0, 1.0);
		float dust = (1.0 - behind) * step(d, rad) * smoothstep(0.35, 0.75, n + 0.25 * (1.0 - u));
		float streak = pow(abs(sin(ang * 11.0 + seed * 20.0)), 24.0) * step(d, rad) * smoothstep(rad * 0.3, rad, d) * (1.0 - u);
		float fade = pow(1.0 - u, 1.4);
		vec3 lit = par < 0.5 ? vec3(1.0, 0.96, 0.86) : (par < 1.5 ? vec3(1.0, 0.42, 0.32) : vec3(1.0, 0.7, 0.3));
		vec3 dirt = par < 0.5 ? vec3(0.62, 0.56, 0.48) : (par < 1.5 ? vec3(0.5, 0.2, 0.16) : vec3(0.35, 0.24, 0.16));
		float da = dust * 0.55 * fade;
		c = vec4(dirt * da, da);
		c = over(glow_px(lit, (front * 0.9 + streak * 0.5) * fade, 0.25), c);
	} else if (mode < 1.5) {
		// Golpe de ar: crescente que corre para a frente e riscos de vento atrás dele.
		float x = UV.x;
		float y = (UV.y - 0.5) * 2.0;
		float fr = 0.12 + 0.78 * (1.0 - (1.0 - u) * (1.0 - u));
		float xc = fr - 0.3 * y * y;
		float th = 0.06 * (1.0 - u) + 0.015;
		float side = 1.0 - smoothstep(0.65, 1.0, abs(y));
		float arc = (1.0 - smoothstep(0.0, th, abs(x - xc))) * side;
		float trail = smoothstep(xc - 0.4, xc, x) * step(x, xc) * (1.0 - smoothstep(0.35, 0.85, abs(y)));
		float lines = smoothstep(0.62, 0.95, fire_noise(vec2(x * 2.5 - u * 9.0, y * 11.0 + seed * 7.0)));
		float fade = 1.0 - smoothstep(0.45, 1.0, u);
		c = glow_px(mix(vec3(0.72, 0.86, 1.0), vec3(1.0), arc), (arc + trail * lines * 0.55) * fade, 0.3);
	} else if (mode < 2.5) {
		// Gigaimpacto: clarão branco, anel vermelho que abre, raios de impacto e nuvem de energia.
		float grow = ease_out(u * 1.25);
		float rad = 0.12 + 0.82 * grow;
		float core = exp(-d * d * 40.0 / (0.06 + u)) * pow(1.0 - u, 2.5) * 1.6;
		float ring = (1.0 - smoothstep(0.0, 0.03 + 0.07 * u, abs(d - rad))) * (1.0 - u);
		float k = 22.0;
		float cell = floor((ang + 3.1416) / 6.2832 * k);
		float hh = h1(cell + seed * 31.0);
		float f = fract((ang + 3.1416) / 6.2832 * k) - 0.5;
		float r0 = 0.18 + 0.15 * grow;
		float len = (0.45 + 0.5 * hh) * (0.4 + 0.6 * grow);
		float t = (d - r0) / max(len, 0.01);
		float spike = step(0.0, t) * step(t, 1.0) * (1.0 - smoothstep(0.0, 0.42 * (1.0 - t) * (0.5 + hh), abs(f))) * step(0.25, hh);
		spike *= 1.0 - smoothstep(0.25, 0.6, u);
		float n = fire_fbm(p * 2.6 + vec2(seed * 5.0, -u * 2.0));
		float cloud = (1.0 - smoothstep(rad * 0.55, rad, d + (n - 0.5) * 0.3)) * (0.35 + 0.65 * n) * (1.0 - u);
		vec3 col = rage_ramp(0.35 + 0.4 * cloud + 0.3 * ring) * cloud * 0.8;
		col += rage_ramp(0.45 + 0.35 * (1.0 - hh) * (1.0 - t)) * spike * 1.3;
		col += vec3(1.0, 0.4, 0.32) * ring * 1.3 + vec3(1.0, 0.9, 0.85) * core;
		float a = clamp(cloud * 0.6 + spike + ring + core, 0.0, 1.0);
		c = vec4(col, a * 0.35);
	} else if (mode < 3.5) {
		// A Revancha se solta: línguas de energia vermelha que sobem do corpo e se abrem, mais altas em cima,
		// com a casca que se afasta; esfria de rosa para vinho.
		vec2 b = vec2(p.x, p.y + 0.1);
		float up = clamp(-b.y, 0.0, 1.2);
		float rad = (0.22 + 0.5 * ease_out(u * 1.5));
		float db = length(vec2(b.x, b.y * 0.85));
		float ab = atan(b.y, b.x);
		float n = fire_fbm(vec2(ab * 2.2 + seed * 7.0, db * 3.5 - TIME * 8.0));
		float lick = fire_fbm(vec2(b.x * 3.5 + seed * 3.0, b.y * 2.2 + TIME * 5.0));
		float reach = rad * (1.0 + 0.9 * up * (0.6 + 0.8 * lick));
		float shell = 1.0 - smoothstep(0.0, 0.07 + 0.18 * n, abs(db - reach));
		float inner = (1.0 - smoothstep(reach * 0.55, reach, db)) * smoothstep(0.5, 0.85, lick + 0.25 * up) * (1.0 - u);
		float fade = pow(1.0 - u, 1.2);
		float body = clamp(shell * (0.55 + 0.6 * n) + inner, 0.0, 1.0);
		c = glow_px(rage_ramp(0.25 + 0.5 * body * (1.0 - 0.6 * u)), body * fade, 0.55);
	} else if (mode < 4.5) {
		// Mordida: duas arcadas (gengiva escura e quatro presas cada, as de fora maiores) vêm de cima e de baixo,
		// fecham no alvo (28% da vida) com tremor, ficam e se abrem sumindo; furos vermelhos onde morderam.
		vec2 m = p;
		if (par > 0.5) {
			float r = 0.5;
			m = vec2(-(m.x * cos(r) - m.y * sin(r)), m.x * sin(r) + m.y * cos(r));
		}
		float g;
		if (u < 0.28) {
			float k = u / 0.28;
			g = mix(0.75, -0.04, k * k);
		} else if (u < 0.55) {
			g = -0.04;
		} else {
			g = 0.4 * (u - 0.55) / 0.45;
		}
		m.x += u > 0.28 && u < 0.5 ? sin(TIME * 90.0) * 0.025 : 0.0;
		vec4 jaw_c = vec4(0.0);
		for (int jaw = 0; jaw < 2; jaw++) {
			float sgn = jaw == 0 ? -1.0 : 1.0;
			float curve = 0.22 * m.x * m.x;
			float gum_y = sgn * (g + 0.1 + curve);
			// distância "para fora" da linha da gengiva (positivo = dentro da gengiva)
			float out_d = (m.y - gum_y) * sgn;
			float ends = 1.0 - smoothstep(0.62, 0.72, abs(m.x));
			float gum = step(0.0, out_d) * (1.0 - smoothstep(0.12, 0.15, out_d)) * ends;
			float lip = (1.0 - smoothstep(0.0, 0.03, abs(out_d - 0.13))) * ends;
			float off = jaw == 0 ? 0.0 : 0.14;
			float idx = clamp(floor((m.x + 0.45 - off) / 0.3 + 0.5), 0.0, 3.0);
			float tx = idx * 0.3 - 0.45 + off;
			float outer = (jaw == 0 ? (idx == 0.0 || idx == 3.0) : (idx == 0.0 || idx == 2.0)) ? 1.0 : 0.0;
			float L = mix(0.2, 0.36, outer) * (jaw == 0 ? 1.0 : 0.85);
			float t = -((m.y - sgn * (g + 0.1 + 0.22 * tx * tx)) * sgn) / L;
			float w = (0.1 + 0.03 * outer) * pow(max(1.0 - t, 0.0), 0.9);
			float tooth = step(0.0, t) * step(t, 1.0) * (1.0 - smoothstep(w - 0.025, w, abs(m.x - tx))) * step(abs(tx), 0.62);
			float edge = step(0.0, t) * step(t, 1.0) * (1.0 - smoothstep(w, w + 0.035, abs(m.x - tx))) * (1.0 - tooth) * step(abs(tx), 0.62);
			vec3 enamel = mix(vec3(1.0, 0.99, 0.95), vec3(0.78, 0.74, 0.72), t * 0.5 + (m.x - tx) * 1.2);
			if (par > 0.5) enamel = mix(enamel, vec3(1.0, 0.74, 0.72), 0.3);
			vec4 gum_c = vec4(mix(vec3(0.36, 0.03, 0.07), vec3(0.62, 0.12, 0.16), out_d / 0.13), 1.0) * gum;
			gum_c = over(vec4(vec3(0.85, 0.35, 0.4), 1.0) * lip * 0.8, gum_c);
			vec4 tooth_c = over(vec4(enamel, 1.0) * tooth, vec4(vec3(0.18, 0.05, 0.06), 1.0) * edge * 0.9);
			jaw_c = over(over(tooth_c, gum_c), jaw_c);
		}
		float app = smoothstep(0.0, 0.08, u) * (1.0 - smoothstep(0.72, 1.0, u));
		float snap = exp(-pow((u - 0.29) / 0.06, 2.0));
		float flash = exp(-d * d * 6.0) * snap * 1.5;
		float marks = 0.0;
		if (u > 0.3) {
			for (int k = 0; k < 4; k++) {
				vec2 pm = vec2((float(k) - 1.5) * 0.3, (k == 1 || k == 2) ? 0.06 : -0.04);
				marks += (1.0 - smoothstep(0.035, 0.07, length((m - pm) * vec2(1.0, 0.65)))) * (1.0 - smoothstep(0.5, 1.0, u));
			}
		}
		c = over(jaw_c * app, vec4(vec3(0.75, 0.05, 0.08) * marks, marks));
		c += glow_px(vec3(1.0, 0.95, 0.9), flash, 0.0);
	} else if (mode < 5.5) {
		// Pedaço de vida: um caco da barra de vida (verde, contorno escuro, brilho em cima) rasgado do lado de
		// trás, que voa girando no arco do FireFx, pisca e some.
		vec2 e = p;
		float jag = (fire_noise(vec2(e.y * 6.0 + seed * 17.0, seed * 5.0)) - 0.5) * 0.45;
		float body = step(abs(e.y), 0.42) * step(e.x, 0.8) * step(-0.75 + jag, e.x);
		float border = body * (1.0 - step(abs(e.y), 0.26) * step(e.x, 0.66) * step(-0.62 + jag, e.x));
		float shine = step(abs(e.y + 0.14), 0.06) * body * (1.0 - border);
		vec3 col = mix(vec3(0.32, 0.82, 0.32), vec3(0.1, 0.12, 0.1), border);
		col = mix(col, vec3(0.75, 1.0, 0.7), shine);
		float app = smoothstep(0.0, 0.05, u) * (1.0 - smoothstep(0.65, 1.0, u));
		float blink = u > 0.5 ? step(0.5, fract(TIME * 14.0)) * 0.6 + 0.4 : 1.0;
		c = vec4(col, 1.0) * body * app * blink;
		c += glow_px(vec3(1.0, 1.0, 0.9), exp(-d * d * 6.0) * (1.0 - smoothstep(0.0, 0.25, u)) * 0.8, 0.0);
	} else if (mode < 6.5) {
		// Explosão: clarão branco, bola de fogo turbulenta que esfria em fumaça subindo e anel de choque.
		vec2 e = p;
		e.y += u * u * 0.35;
		float de = length(e);
		float fb = 0.18 + 0.55 * ease_out(u / 0.3) + 0.12 * u;
		float ea = atan(e.y, e.x);
		float n = fire_fbm(vec2(ea * 2.0, de * 3.0 - u * 2.5) + seed * 7.0);
		float n2 = fire_fbm(e * 4.5 + vec2(seed * 3.0, -u * 3.0 - TIME * 0.5));
		float lobes = 0.12 * sin(ea * 5.0 + seed * 20.0) + 0.08 * sin(ea * 9.0 - seed * 11.0);
		float m = 1.0 - smoothstep(fb * 0.7, fb, de + (n - 0.5) * 0.5 - lobes * fb);
		float temp = (1.0 - de / fb) * 0.85 + (n2 - 0.5) * 0.7 + 0.5 * (1.0 - u) - 0.75 * u;
		float fa = m * (1.0 - smoothstep(0.6, 0.95, u));
		vec4 fire = fire_out(temp, fa * smoothstep(0.08, 0.25, temp), 0.45);
		float sa = m * (1.0 - smoothstep(0.25, 0.05, temp)) * smoothstep(0.15, 0.4, u) * (1.0 - smoothstep(0.7, 1.0, u)) * 0.75;
		vec4 smoke = vec4(vec3(0.2, 0.18, 0.17) * (0.6 + 0.7 * n2) * sa, sa);
		float flash = exp(-d * 5.0 / (0.15 + u * 4.0)) * (1.0 - smoothstep(0.0, 0.22, u)) * 2.5;
		float sr = ease_out(u / 0.45) * 0.98;
		float ring = (1.0 - smoothstep(0.0, 0.025 + 0.03 * u, abs(d - sr))) * (1.0 - smoothstep(0.2, 0.5, u));
		c = over(fire, smoke);
		c += glow_px(vec3(1.0, 0.85, 0.6), ring * 0.9, 0.15) + glow_px(vec3(1.0, 0.97, 0.9), clamp(flash, 0.0, 1.5), 0.1);
	} else if (mode < 7.5) {
		// Chão queimado: mancha escura de borda irregular, raios de fuligem e brasas que esfriam.
		float n = fire_fbm(p * 3.5 + seed * 11.0);
		float burn = 1.0 - smoothstep(0.45, 0.95, d + (n - 0.5) * 0.35);
		float rays = pow(abs(sin(ang * 7.0 + seed * 9.0 + n * 2.5)), 6.0) * smoothstep(0.25, 0.9, d) * (1.0 - smoothstep(0.85, 1.05, d + (n - 0.5) * 0.2));
		float fade = 1.0 - smoothstep(0.6, 1.0, u);
		float a = (burn * 0.6 + rays * 0.35) * fade * smoothstep(0.0, 0.05, u);
		float heat = 1.0 - smoothstep(0.0, 0.55, u);
		float ember = smoothstep(0.78, 0.9, fire_noise(p * 13.0 + seed * 3.0)) * burn * heat;
		c = vec4(vec3(0.05, 0.035, 0.03) * a, a);
		c += glow_px(fire_ramp(0.45 + 0.4 * heat), ember * (0.7 + 0.3 * sin(TIME * 9.0 + n * 20.0)), 0.0);
	} else if (mode < 8.5) {
		// Estouro pequeno: clarão, baforada quente (ou estrela de impacto no soco) e anel fino.
		float grow = ease_out(u);
		float flash = exp(-d * 5.0 / (0.15 + u)) * pow(1.0 - u, 2.0) * 1.6;
		float ring = (1.0 - smoothstep(0.0, 0.05, abs(d - (0.25 + 0.7 * grow)))) * (1.0 - u);
		if (par < 0.5) {
			float rad = 0.2 + 0.55 * grow;
			float n = fire_fbm(p * 3.0 + seed * 9.0 - vec2(0.0, u));
			float m = 1.0 - smoothstep(rad * 0.6, rad, d + (n - 0.5) * 0.3);
			float temp = 1.0 - d / rad * 0.6 - u * 0.95 + (n - 0.5) * 0.4;
			c = fire_out(temp, m * (1.0 - smoothstep(0.55, 1.0, u)), 0.55);
			c += glow_px(vec3(1.0, 0.8, 0.5), ring * 0.8, 0.2) + glow_px(vec3(1.0, 0.95, 0.85), flash, 0.1);
		} else {
			vec3 tint = par < 1.5 ? vec3(1.0, 0.95, 0.8) : vec3(1.0, 0.35, 0.25);
			float sd = star_sd(p / (0.35 + 0.6 * grow), 6.0, 0.42);
			float st = (1.0 - smoothstep(-0.05, 0.05, sd)) * (1.0 - smoothstep(0.3, 0.8, u));
			float edge = (1.0 - smoothstep(0.0, 0.08, abs(sd))) * (1.0 - u);
			c = glow_px(tint, st * 0.6 + edge * 0.9 + ring * 0.7, 0.3) + glow_px(vec3(1.0), flash, 0.1);
		}
	} else if (mode < 9.5) {
		// Raio prismático: abre da divisão até a ponta, núcleo branco e cor do espectro nas bordas, brilhos correndo.
		float x = UV.x;
		float y = (UV.y - 0.5) * 2.0;
		float aspect = size_px.x / max(size_px.y, 1.0);
		float front = ease_out(u / 0.2);
		float hw = 0.5 * (1.0 - 0.7 * smoothstep(0.45, 1.0, u)) * (0.55 + 0.45 * smoothstep(0.0, 0.2, x)) * (0.92 + 0.08 * sin(x * aspect * 14.0 - TIME * 40.0));
		hw *= 1.0 - smoothstep(0.88, 1.0, x) * 0.6;
		float dd = abs(y) / max(hw, 0.01);
		float inside = 1.0 - smoothstep(front - 0.04, front, x);
		float base = par < 0.5 ? 0.98 : (par < 1.5 ? 0.3 : 0.66);
		vec3 col = hue(base + y * 0.07 + x * 0.04);
		float body = 1.0 - smoothstep(0.55, 1.0, dd);
		float core = exp(-dd * dd * 7.0);
		float halo = exp(-dd * 2.2) * 0.3;
		float spark = step(0.93, fire_noise(vec2(x * aspect * 3.0 - TIME * 22.0, y * 4.0 + par * 5.0))) * body;
		float tip = exp(-length(vec2((x - front) * aspect, y) * 2.2)) * (1.0 - smoothstep(0.2, 0.5, u)) * 1.2;
		float fade = (1.0 - smoothstep(0.5, 1.0, u)) * (1.0 - smoothstep(0.6, 1.0, abs(y))) * smoothstep(0.0, 0.06, x);
		vec3 rgb = col * (body * 1.1 + halo) + vec3(1.0) * (core * 0.95 + spark) + mix(col, vec3(1.0), 0.5) * tip;
		c = vec4(rgb * inside * fade, body * 0.25 * inside * fade);
	} else if (mode < 10.5) {
		// Clarão da divisão: núcleo, estrela de 4 pontas girando com franja de arco-íris (prisma) ou três cacos coloridos
		// que saem do triângulo partido.
		float flash = exp(-d * 6.0 / (0.12 + u)) * pow(1.0 - u, 1.5) * 1.6;
		if (par < 0.5) {
			float rot = ang + u * 1.2;
			float rays = pow(abs(cos(rot * 2.0)), 60.0) * exp(-d * 2.2) * (1.0 - u) * 1.5;
			float ring = (1.0 - smoothstep(0.0, 0.06, abs(d - (0.2 + 0.7 * ease_out(u))))) * (1.0 - u);
			vec3 rb = hue(ang / 6.2832 + u * 0.5);
			c = glow_px(vec3(1.0), flash + rays, 0.1) + glow_px(rb, ring * 0.9, 0.1);
		} else {
			for (int k = 0; k < 3; k++) {
				float a0 = float(k) * 2.0944 + seed * 6.28;
				vec2 cen = vec2(cos(a0), sin(a0)) * ease_out(u) * 0.6;
				vec2 lp = (p - cen) / 0.22;
				float rr = a0 + u * 7.0;
				lp = vec2(lp.x * cos(rr) - lp.y * sin(rr), lp.x * sin(rr) + lp.y * cos(rr));
				float tri = max(abs(lp.x) * 0.866 + lp.y * 0.5, -lp.y) - 0.5;
				float m = (1.0 - smoothstep(-0.05, 0.05, tri)) * (1.0 - smoothstep(0.6, 1.0, u));
				c = over(vec4((k == 0 ? vec3(1.0, 0.48, 0.24) : (k == 1 ? vec3(1.0, 0.82, 0.25) : vec3(0.5, 0.9, 1.0))) * m, m * 0.6), c);
			}
			c += glow_px(vec3(1.0), flash, 0.1);
		}
	} else if (mode < 11.5) {
		// Cintilar dourado: cruz de 4 pontas que gira, anel que abre e brilho no meio.
		float s = sin(3.1416 * min(u * 1.6, 1.0));
		float rot = u * 2.0 + seed * 3.0;
		vec2 r = vec2(p.x * cos(rot) - p.y * sin(rot), p.x * sin(rot) + p.y * cos(rot)) / max(s, 0.05);
		float cr = exp(-abs(r.x) * 22.0) * exp(-abs(r.y) * 2.2) + exp(-abs(r.y) * 22.0) * exp(-abs(r.x) * 2.2);
		vec2 r2 = vec2(r.x + r.y, r.x - r.y) * 0.7071;
		cr += (exp(-abs(r2.x) * 30.0) * exp(-abs(r2.y) * 5.0) + exp(-abs(r2.y) * 30.0) * exp(-abs(r2.x) * 5.0)) * 0.5;
		float core = exp(-d * d * 30.0) * s;
		float ring = (1.0 - smoothstep(0.0, 0.04, abs(d - ease_out(u) * 0.9))) * (1.0 - u);
		vec3 gold = vec3(1.0, 0.84, 0.35);
		c = glow_px(mix(gold, vec3(1.0), 0.4), cr * 1.2 * s, 0.1) + glow_px(vec3(1.0), core, 0.1) + glow_px(gold, ring * 0.8, 0.1);
	} else if (mode < 12.5) {
		// Mira: quatro cantoneiras que fecham girando sobre o alvo e pulsam; o contragolpe é vermelho e tem espinhos.
		float k = ease_out(u / 0.35);
		float rot = (1.0 - k) * 0.9;
		vec2 r = vec2(p.x * cos(rot) - p.y * sin(rot), p.x * sin(rot) + p.y * cos(rot));
		float s = mix(0.95, 0.52, k) * (1.0 + 0.05 * sin(TIME * 25.0) * step(0.35, u));
		vec2 a = abs(r);
		float th = 0.06;
		float l1 = step(s - 0.3, a.x) * step(a.x, s) * (1.0 - smoothstep(th * 0.5, th, abs(a.y - s)));
		float l2 = step(s - 0.3, a.y) * step(a.y, s) * (1.0 - smoothstep(th * 0.5, th, abs(a.x - s)));
		float br = max(l1, l2);
		float dot_ = 1.0 - smoothstep(0.05, 0.09, d);
		float fade = smoothstep(0.0, 0.08, u) * (1.0 - smoothstep(0.75, 1.0, u));
		vec3 col = par > 0.5 ? vec3(1.0, 0.25, 0.18) : vec3(1.0, 0.7, 0.3);
		c = glow_px(col, (br + dot_ * 0.8) * fade, 0.6);
		if (par > 0.5) {
			float spikes = pow(abs(sin(ang * 4.0 + TIME * 3.0)), 10.0) * (1.0 - smoothstep(0.0, 0.08, abs(d - s * 1.25))) ;
			float flash = exp(-d * 4.0 / (0.1 + u)) * (1.0 - smoothstep(0.0, 0.3, u));
			c += glow_px(vec3(1.0, 0.4, 0.25), spikes * fade + flash, 0.2);
		}
	} else if (mode < 13.5) {
		// "!": salta com exagero, assenta e some; três tracinhos de susto de cada lado.
		float sc = u < 0.12 ? mix(0.2, 1.3, u / 0.12) : (u < 0.25 ? mix(1.3, 1.0, (u - 0.12) / 0.13) : 1.0);
		vec2 e = vec2(p.x * size_px.x / max(size_px.y, 1.0), p.y) / sc;
		float bar_w = mix(0.1, 0.17, clamp((0.25 - e.y) / 1.0, 0.0, 1.0));
		float bar = max(abs(e.x) - bar_w, abs(e.y + 0.28) - 0.45);
		float dt = length(e - vec2(0.0, 0.5)) - 0.13;
		float sd = min(bar, dt);
		float fill = 1.0 - smoothstep(-0.01, 0.01, sd);
		float line = 1.0 - smoothstep(0.04, 0.07, sd);
		float ticks = 0.0;
		for (int k = 0; k < 3; k++) {
			float a = (float(k) - 1.0) * 0.5;
			for (int s2 = -1; s2 <= 1; s2 += 2) {
				vec2 dir = vec2(cos(a) * float(s2), sin(a) - 0.2);
				vec2 o = dir * 0.42;
				float t = clamp(dot(e - o, dir), 0.0, 0.18);
				ticks = max(ticks, 1.0 - smoothstep(0.02, 0.045, length(e - o - dir * t)));
			}
		}
		float fade = 1.0 - smoothstep(0.75, 1.0, u);
		vec4 outline = vec4(vec3(0.45, 0.08, 0.04), 1.0) * line;
		vec4 body = vec4(mix(vec3(1.0, 0.62, 0.12), vec3(1.0, 0.97, 0.7), smoothstep(0.3, -0.6, e.y)), 1.0) * fill;
		c = over(body, outline) * fade;
		c += glow_px(vec3(1.0, 0.85, 0.4), ticks * fade * step(0.08, u), 0.6);
	} else if (mode < 14.5) {
		// Linhas de foco: riscos que fecham do anel para o meio do grupo.
		float k = 34.0;
		float cell = floor((ang + 3.1416) / 6.2832 * k);
		float hh = h1(cell + seed * 17.0);
		float f = abs(fract((ang + 3.1416) / 6.2832 * k) - 0.5);
		float r0 = mix(0.95, 0.35 + 0.3 * hh, ease_out(u / 0.4));
		float line = step(r0, d) * step(d, 1.0) * (1.0 - smoothstep(0.0, 0.12 * (d - r0 + 0.1), f)) * step(0.35, hh);
		float fade = 1.0 - smoothstep(0.4, 1.0, u);
		c = glow_px(vec3(1.0, 0.97, 0.85), line * fade * 0.9, 0.5);
	} else if (mode < 15.5) {
		// Ressonância: anéis finos e próximos que correm para fora tremendo; intensidade em z (sutil).
		float w = sin((d * 9.0 - TIME * 6.0) * 3.1416) ;
		float wob = sin(ang * 7.0 + TIME * 18.0) * 0.015;
		float rings = smoothstep(0.82, 1.0, sin((d + wob) * 28.0 - u * 30.0)) * (1.0 - smoothstep(0.55, 1.0, d)) * smoothstep(0.15, 0.3, d);
		float env = sin(3.1416 * u) * clamp(par, 0.0, 1.0) * (0.75 + 0.25 * w);
		c = glow_px(vec3(0.82, 0.76, 1.0), rings * env * 0.6, 0.0);
	} else if (mode < 16.5) {
		// Estouro que atordoa: clarão amarelo, anel e seis estrelas que abrem girando em volta.
		float grow = ease_out(u);
		float ring = (1.0 - smoothstep(0.0, 0.04, abs(d - (0.2 + 0.75 * grow)))) * (1.0 - u);
		float flash = exp(-d * 4.0 / (0.12 + u)) * pow(1.0 - u, 2.0);
		float stars = 0.0;
		float orb = 0.2 + 0.5 * grow;
		for (int k = 0; k < 6; k++) {
			float a = float(k) * 1.0472 + u * 5.0 + seed * 6.0;
			vec2 cen = vec2(cos(a), sin(a) * 0.55) * orb;
			vec2 lp = (p - cen) / 0.11;
			float rr = u * 9.0 + float(k);
			lp = vec2(lp.x * cos(rr) - lp.y * sin(rr), lp.x * sin(rr) + lp.y * cos(rr));
			stars = max(stars, 1.0 - smoothstep(-0.08, 0.08, star_sd(lp, 5.0, 0.45)));
		}
		float fade = 1.0 - smoothstep(0.65, 1.0, u);
		c = over(vec4(vec3(1.0, 0.9, 0.3), 1.0) * stars * fade, vec4(0.0));
		c += glow_px(vec3(1.0, 0.92, 0.4), ring * 0.9 + flash, 0.2);
	} else if (mode < 17.5) {
		// Linhas de velocidade: riscos claros que escorrem para trás, mais fortes na frente.
		float x = UV.x;
		float y = (UV.y - 0.5) * 2.0;
		float a = 0.0;
		for (int k = 0; k < 5; k++) {
			float hk = h1(float(k) + seed * 37.0);
			float yy = (hk - 0.5) * 1.6;
			float head = 1.0 - u * (0.5 + 0.5 * hk) - 0.15 * hk;
			float tail = head - (0.35 + 0.35 * h1(float(k) * 3.1 + seed * 11.0));
			float on = smoothstep(tail, head, x) * step(x, head);
			a = max(a, on * (1.0 - smoothstep(0.03, 0.09, abs(y - yy))));
		}
		float fade = 1.0 - smoothstep(0.4, 1.0, u);
		c = glow_px(vec3(0.85, 0.95, 1.0), a * fade, 0.25);
	} else if (mode < 18.5) {
		// Prioridade: três setas que disparam para a frente, uma depois da outra, e o clarão de onde saem.
		float x = UV.x;
		float y = (UV.y - 0.5) * 2.0;
		float a = 0.0;
		for (int k = 0; k < 3; k++) {
			float uk = clamp((u - float(k) * 0.1) / 0.6, 0.0, 1.0);
			float xc = 0.15 + 0.75 * ease_out(uk);
			float sd = abs((x - xc) + abs(y) * 0.35) ;
			float ch = (1.0 - smoothstep(0.02, 0.05, sd)) * step(abs(y), 0.7) * step(0.001, uk) * (1.0 - uk);
			a = max(a, ch);
		}
		float flash = exp(-length(vec2(x * 3.0, y)) * 3.0) * (1.0 - smoothstep(0.0, 0.3, u)) * 1.4;
		c = glow_px(vec3(0.75, 0.92, 1.0), a * 1.2 + flash, 0.3);
	} else if (mode < 19.5) {
		// Volta extra: redemoinho de poeira clara que abre do pé, mais forte a cada volta ganha.
		float grow = ease_out(u);
		float rad = 0.3 + 0.62 * grow;
		float band = 1.0 - smoothstep(0.0, 0.12 + 0.1 * u, abs(d - rad));
		float sp = smoothstep(0.2, 0.9, sin(ang * 3.0 - d * 9.0 + TIME * 24.0));
		float ring = (1.0 - smoothstep(0.0, 0.03, abs(d - rad))) * (1.0 - u);
		float kk = 0.55 + 0.15 * clamp(par, 1.0, 4.0);
		float fade = pow(1.0 - u, 1.2);
		c = glow_px(vec3(0.95, 0.97, 1.0), (band * sp * 0.6 + ring) * kk * fade, 0.35);
	} else if (mode < 20.5) {
		// Faísca do Triataque, pelo estado que o triângulo deixou.
		float fade = 1.0 - smoothstep(0.45, 1.0, u);
		float flash = exp(-d * 6.0 / (0.12 + u)) * pow(1.0 - u, 2.0);
		if (par < 0.5) {
			float n = fire_fbm(vec2(ang * 2.0 + seed * 9.0, d * 3.0 - TIME * 8.0));
			float reach = (0.3 + 0.55 * ease_out(u)) * (0.7 + 0.5 * pow(abs(cos(ang * 2.5 + seed * 6.0)), 3.0));
			float m = 1.0 - smoothstep(reach * 0.5, reach, d + (n - 0.5) * 0.25);
			c = fire_out(1.1 - d / max(reach, 0.01) * 0.6 - u * 0.8 + (n - 0.5) * 0.4, m * fade, 0.6);
		} else if (par < 1.5) {
			float a = 0.0;
			for (int k = 0; k < 5; k++) {
				float a0 = float(k) * 1.2566 + seed * 6.0;
				float jag = (fire_noise(vec2(d * 10.0, float(k) * 7.0 + floor(TIME * 30.0))) - 0.5) * 0.5;
				float da = abs(sin(ang - a0 - jag * d)) * d;
				a = max(a, (1.0 - smoothstep(0.015, 0.04, da)) * step(cos(ang - a0), 0.0) * step(d, 0.25 + 0.7 * ease_out(u)));
			}
			c = glow_px(vec3(1.0, 0.92, 0.4), a * fade * 1.3, 0.3);
		} else {
			float a = 0.0;
			for (int k = 0; k < 6; k++) {
				float a0 = float(k) * 1.0472 + seed * 3.0;
				vec2 dir = vec2(cos(a0), sin(a0));
				float along = dot(p, dir);
				float side = abs(dot(p, vec2(-dir.y, dir.x)));
				float L = 0.25 + 0.6 * ease_out(u);
				float w = 0.1 * (1.0 - clamp(along / L, 0.0, 1.0)) * clamp(along / 0.08, 0.0, 1.0);
				a = max(a, step(0.0, along) * step(along, L) * (1.0 - smoothstep(w * 0.6, w, side)));
			}
			float frost = (1.0 - smoothstep(0.0, 0.05, abs(d - 0.5 * ease_out(u)))) * (1.0 - u) * 0.6;
			c = over(vec4(vec3(0.8, 0.97, 1.0), 1.0) * a * fade * 0.85, vec4(0.0));
			c += glow_px(vec3(0.55, 0.9, 1.0), frost, 0.2);
		}
		c += glow_px(vec3(1.0), flash, 0.1);
	} else if (mode < 21.5) {
		// Carga da Explosão: núcleo branco-laranja que cresce e pisca cada vez mais rápido, faíscas sugadas
		// para o corpo e halo; no fim fica vermelho-branco instável.
		float k = clamp(u, 0.0, 1.0);
		float freq = 8.0 + 40.0 * k * k;
		float flick = 0.65 + 0.35 * sin(TIME * freq);
		float core_r = 0.1 + 0.22 * k;
		float core = exp(-pow(d / core_r, 2.0)) * (0.7 + 0.6 * flick);
		float halo = exp(-d * (4.5 - 2.5 * k)) * (0.35 + 0.55 * k) * flick;
		float warn = (1.0 - smoothstep(0.0, 0.035, abs(d - mix(0.95, 0.35, fract(TIME * 2.5 + k))))) * (0.3 + 0.5 * k);
		float suck = 0.0;
		float kk = 18.0;
		float cell = floor((ang + 3.1416) / 6.2832 * kk);
		float hh = h1(cell + seed * 13.0);
		float f = abs(fract((ang + 3.1416) / 6.2832 * kk) - 0.5);
		float ph = fract(TIME * (1.4 + hh) + hh * 5.0);
		float rr = mix(0.95, core_r, ph);
		suck = (1.0 - smoothstep(0.0, 0.1, abs(d - rr))) * (1.0 - smoothstep(0.03, 0.08, f * d * 3.0)) * step(0.4, hh) * ph;
		vec3 col = mix(vec3(1.0, 0.75, 0.35), vec3(1.0, 0.35, 0.25), smoothstep(0.7, 1.0, k) * (0.5 + 0.5 * sin(TIME * freq * 0.5)));
		c = glow_px(col, halo + suck * 0.9 + warn, 0.1) + glow_px(vec3(1.0, 0.97, 0.9), clamp(core, 0.0, 1.4), 0.1);
	} else {
		// Anel do pulso: frente quente na distância exata do acerto, faixa de calor atrás, que esfria com a vida.
		float R = (size_px.x * 0.5 - PULSE_PAD) / max(size_px.x * 0.5, 1.0);
		float n = fire_fbm(vec2(ang * 5.0 + seed * 9.0, TIME * 3.0));
		float edge = abs(d - R + (n - 0.5) * 0.025);
		float px = 1.0 / max(size_px.x * 0.5, 1.0);
		float front = 1.0 - smoothstep(px * 1.5, px * 4.0, edge);
		float band = clamp((d - R * 0.82) / max(R * 0.18, 0.001), 0.0, 1.0) * step(d, R) * (0.4 + 0.6 * n);
		float fade = 1.0 - smoothstep(0.55, 1.0, u);
		c = glow_px(mix(vec3(1.0, 0.55, 0.2), vec3(1.0, 0.95, 0.8), front), (front + band * 0.35) * fade, 0.25);
	}
	COLOR = c;
	COLOR *= attack_alpha;
}
