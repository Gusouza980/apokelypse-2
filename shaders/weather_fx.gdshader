shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

// Camada do clima (plano 2026-12-08-clima, W3): UMA passada de tela cheia, sem cópia de tela, que desenha o clima
// em pixel art sobre o mundo e embaixo da HUD. Tudo procedural e preso a uma grade de px de arte (2 px de mundo):
// gotas, flocos e grãos são quadrados de 1 a 2 px, degradês viram faixas pontilhadas (Bayer 4x4 da mega).
// Saída em alfa pré-multiplicado: a luz (relâmpago, raios de sol, poeira de luz) soma sem esconder nada e o
// tinte, a névoa e a poeira cobrem com alfa baixo; o meio da tela (o jogador) fica sempre mais limpo.
// `kind`: 1 sol, 2 chuva, 3 areia, 4 neve, 5 névoa. `lvl` (0..1) é Weather.lvl: a densidade e a cobertura crescem
// com ele (as gotas aparecem aos poucos, não só esmaecem). GL Compatibility: só aritmética, sem arrays.

#include "res://shaders/mega_dither.gdshaderinc"

uniform int pass_mode = 0;     // 0 = céu (sobre o mundo, na HUD), 1 = chão (poças, respingos, brilhos: sob os sprites)
uniform int kind = 0;
uniform float lvl = 0.0;
uniform float t = 0.0;          // relógio do visual (s)
uniform vec2 view = vec2(1280.0, 720.0); // tela lógica (px)
uniform vec2 cam = vec2(0.0);   // centro da câmera no mundo (px)
uniform float zoom = 1.0;
uniform float flash = 0.0;      // relâmpago (0..0,8; weather_fx.gd)
uniform float grow = 0.0;       // acúmulo da geada nas bordas (0..1)
uniform vec4 tint = vec4(0.0);  // data/weather.json (rgb 0..1, a)

const float ART = 2.0; // px de mundo por px de arte (PX do web)

float wx_hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float wx_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = wx_hash(i);
	float b = wx_hash(i + vec2(1.0, 0.0));
	float c = wx_hash(i + vec2(0.0, 1.0));
	float d = wx_hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float wx_fbm(vec2 p) {
	return wx_noise(p) * 0.6 + wx_noise(p * 2.03 + 7.1) * 0.3 + wx_noise(p * 4.01 + 3.7) * 0.1;
}

// Duas oitavas só (poças, faixas de poeira): metade do custo do fbm de 3.
float wx_fbm2(vec2 p) {
	return wx_noise(p) * 0.65 + wx_noise(p * 2.03 + 7.1) * 0.35;
}

// Degrau pontilhado: a forma `a` (0..1) em `levels` degraus com o limiar Bayer do px de arte `g`. Quem chama
// multiplica pelo alfa máximo depois: o degrau fica pequeno (alfa máximo / levels) e o pontilhado só aparece nas
// transições, sem tela de "peneira" sobre o jogo.
float wx_dq(float a, vec2 g, float levels) {
	return clamp(floor(a * levels + mega_bayer4(g)) / levels, 0.0, 1.0);
}

void wx_over(inout vec4 acc, vec3 col, float a) {
	acc.rgb = col * a + acc.rgb * (1.0 - a);
	acc.a = a + acc.a * (1.0 - a);
}

void wx_add(inout vec4 acc, vec3 col, float a) {
	acc.rgb += col * a;
}

// Grade de px de arte de uma camada: `par` é o parallax (1 = preso ao chão), `sc` o tamanho do px (1 ou 2 px de arte).
vec2 wx_grid(vec2 sp, float par, float sc) {
	return floor((sp + cam * zoom * par) / (ART * zoom * sc));
}

// Gota inclinada (chuva). No espaço cisalhado a gota é um risco vertical parado; devolve 0 (nada) ou 0,35..1 (da
// cauda para a cabeça).
float wx_drop(vec2 g, float speed, vec2 cell, float len, float slant, float dens, float seed) {
	float yy = g.y - floor(t * speed);
	float xx = g.x - floor(slant * g.y + 0.5); // constante ao longo da queda (slant, 1)
	vec2 c = floor(vec2(xx, yy) / cell);
	vec2 l = vec2(xx, yy) - c * cell;
	if (wx_hash(c + seed) >= dens) {
		return 0.0;
	}
	float dx = floor(wx_hash(c + seed + 17.0) * cell.x);
	float dy = floor(wx_hash(c + seed + 41.0) * (cell.y - len));
	if (l.x != dx || l.y < dy || l.y >= dy + len) {
		return 0.0;
	}
	return 0.35 + 0.65 * (l.y - dy + 1.0) / len;
}

// Floco que cai e balança (neve). Devolve 0 ou o brilho do floco; `size` 1 ou 2 px de arte da camada.
float wx_flake(vec2 g, float speed, vec2 cell, float dens, float seed, float size, float amp) {
	float yy = g.y - floor(t * speed);
	vec2 c = floor(vec2(g.x, yy) / cell);
	vec2 l = vec2(g.x, yy) - c * cell;
	float h = wx_hash(c + seed);
	if (h >= dens) {
		return 0.0;
	}
	float sway = floor(sin(t * (1.1 + h * 1.7) + h * 40.0) * amp + 0.5);
	float dx = amp + floor(wx_hash(c + seed + 9.0) * (cell.x - size - 2.0 * amp)) + sway;
	float dy = floor(wx_hash(c + seed + 23.0) * (cell.y - size));
	vec2 d = l - vec2(dx, dy);
	if (d.x < 0.0 || d.y < 0.0 || d.x >= size || d.y >= size) {
		return 0.0;
	}
	return 0.7 + 0.3 * wx_hash(c + seed + 5.0);
}

// Grão de areia levado pelo vento: risco horizontal de 1 a `len` px que corre para a direita.
float wx_grain(vec2 g, float speed, vec2 cell, float dens, float seed, float len) {
	float xx = g.x - floor(t * speed);
	float yy = g.y + floor(sin(g.x * 0.05 + t * 3.0 + seed) * 1.5 + 0.5);
	vec2 c = floor(vec2(xx, yy) / cell);
	vec2 l = vec2(xx, yy) - c * cell;
	if (wx_hash(c + seed) >= dens) {
		return 0.0;
	}
	float n = 1.0 + floor(wx_hash(c + seed + 3.0) * len);
	float dx = floor(wx_hash(c + seed + 11.0) * (cell.x - n));
	float dy = floor(wx_hash(c + seed + 29.0) * cell.y);
	if (l.y != dy || l.x < dx || l.x >= dx + n) {
		return 0.0;
	}
	return 0.5 + 0.5 * (l.x - dx + 1.0) / n;
}

// Respingo no chão (chuva): ponto, coroa e anel que abre, em 3 quadros. Preso ao mundo.
float wx_splash(vec2 g, float dens) {
	vec2 cell = vec2(22.0, 15.0);
	vec2 c = floor(g / cell);
	float h = wx_hash(c + 71.0);
	float per = 0.8 + h * 0.5;
	float ph = t / per + h * 7.0;
	float cyc = floor(ph);
	float life = fract(ph) * per;
	if (life > 0.3 || wx_hash(c + cyc * 1.37 + 5.0) >= dens) {
		return 0.0;
	}
	vec2 at = c * cell + floor(vec2(3.0 + wx_hash(c + cyc + 13.0) * (cell.x - 6.0), 2.0 + wx_hash(c + cyc + 19.0) * (cell.y - 4.0)));
	vec2 d = g - at;
	float f = floor(life / 0.1);
	if (f < 1.0) {
		return (d.x == 0.0 && (d.y == 0.0 || d.y == -1.0)) ? 1.0 : 0.0;
	}
	if (f < 2.0) {
		return (abs(d.x) == 1.0 && d.y == -1.0) || (abs(d.x) == 2.0 && d.y == -2.0) || (d.x == 0.0 && d.y == 0.0) ? 0.8 : 0.0;
	}
	return ((abs(d.x) == 3.0 && d.y == 0.0) || (abs(d.x) == 2.0 && abs(d.y) == 1.0) || (abs(d.x) <= 1.0 && abs(d.y) == 1.0 && d.y > 0.0)) ? 0.55 : 0.0;
}

// Vinheta: 0 no meio, 1 nos cantos (tela lógica).
float wx_edge(vec2 uv) {
	vec2 q = (uv - 0.5) * vec2(1.0, view.y / view.x) * 2.0;
	return length(q);
}

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

// Passada do chão: desenhada num nó do mundo (z -1, logo acima do mapa e abaixo de sombras e sprites), presa às
// coordenadas do mundo (wpos), sem depender da câmera. Só o que fica deitado no chão: poças, respingos e brilhos.
vec4 ground_pass() {
	vec2 g1 = floor(wpos / ART);
	vec4 acc = vec4(0.0);
	float L = clamp(lvl, 0.0, 1.0);
	if (L <= 0.0) {
		return acc;
	}
	if (kind == 2) {
		float pud = wx_fbm2(g1 / 34.0 + 3.0);
		float thr = mix(0.95, 0.64, L);
		if (pud > thr) {
			wx_over(acc, vec3(0.04, 0.08, 0.18), wx_dq(smoothstep(thr, thr + 0.06, pud), g1, 3.0) * 0.24);
			float up = wx_fbm2((g1 - vec2(1.0, 2.0)) / 34.0 + 3.0);
			if (up <= thr) {
				wx_add(acc, vec3(0.5, 0.66, 0.9), 0.2);
			}
			float glint = step(0.988, wx_hash(g1 + floor(t * 2.0) * 3.1)) * step(thr + 0.04, pud);
			wx_add(acc, vec3(0.75, 0.88, 1.0), glint * 0.55);
		}
		float s = wx_splash(g1, 0.6 * L);
		wx_over(acc, vec3(0.86, 0.93, 1.0), s * 0.7);
	} else if (kind == 4) {
		float tw = wx_hash(g1 + floor(t * 1.5 + wx_hash(floor(g1 / 9.0)) * 5.0) * 7.0);
		if (tw > 1.0 - 0.006 * L) {
			wx_add(acc, vec3(0.85, 0.95, 1.0), 0.55);
		}
	}
	return acc;
}

void fragment() {
	if (pass_mode == 1) {
		COLOR = ground_pass();
	} else {
	vec2 sp = UV * view;
	vec4 acc = vec4(0.0);
	float L = clamp(lvl, 0.0, 1.0);
	if (kind == 0 || L <= 0.0) {
		COLOR = vec4(0.0);
	} else {
		vec2 gs = floor(sp / (ART * zoom)); // tela (para o pontilhado das camadas de tela)
		float e = wx_edge(UV);
		float mid = smoothstep(0.18, 0.75, e); // 0 em volta do jogador, 1 longe dele
		// Tinte do data/weather.json, reforçado e pontilhado perto das bordas.
		wx_over(acc, tint.rgb, tint.a * 1.6 * L);

		if (kind == 2) {
			// CHUVA: vinheta azul-escura, poças com brilho molhado, 3 camadas de gotas, respingos e relâmpago.
			wx_over(acc, vec3(0.03, 0.05, 0.12), wx_dq(smoothstep(0.5, 1.35, e), gs, 6.0) * 0.5 * L);
			float far = wx_drop(wx_grid(sp, 0.75, 1.0), 300.0, vec2(6.0, 22.0), 5.0, 0.4, 0.8 * L, 3.0);
			wx_over(acc, vec3(0.5, 0.63, 0.85), far * 0.5);
			float midd = wx_drop(wx_grid(sp, 1.0, 1.0), 420.0, vec2(10.0, 30.0), 9.0, 0.4, 0.75 * L, 11.0);
			wx_over(acc, vec3(0.7, 0.82, 1.0), midd * 0.72);
			float near = wx_drop(wx_grid(sp, 1.35, 2.0), 300.0, vec2(12.0, 28.0), 6.0, 0.4, 0.42 * L, 29.0);
			wx_over(acc, vec3(0.86, 0.93, 1.0), near * 0.62 * mix(0.6, 1.0, mid));
			float fl = clamp(flash, 0.0, 0.8);
			wx_add(acc, vec3(0.82, 0.88, 1.0), fl * (0.75 + 0.25 * (1.0 - UV.y)));
		} else if (kind == 4) {
			// NEVE: geada que cresce nas bordas, vinheta azulada, brilhos de geada no chão e 3 camadas de flocos.
			wx_over(acc, vec3(0.62, 0.74, 0.95), wx_dq(smoothstep(0.5, 1.3, e), gs, 6.0) * 0.42 * L);
			float rim = min(min(sp.x, view.x - sp.x), min(sp.y, view.y - sp.y)) / (ART * zoom);
			float ragged = wx_noise(gs * 0.18) * 10.0 + wx_noise(gs * 0.6) * 4.0;
			float frost = 1.0 - smoothstep(0.0, 6.0 + 24.0 * grow * L, rim - ragged + 4.0);
			wx_over(acc, vec3(0.9, 0.96, 1.0), wx_dq(frost, gs, 4.0) * 0.62);
			float f0 = wx_flake(wx_grid(sp, 0.8, 1.0), 16.0, vec2(9.0, 9.0), 0.42 * L, 5.0, 1.0, 1.0);
			wx_over(acc, vec3(0.78, 0.86, 0.96), f0 * 0.55);
			float f1 = wx_flake(wx_grid(sp, 1.0, 1.0), 28.0, vec2(15.0, 15.0), 0.5 * L, 13.0, 2.0, 2.0);
			wx_over(acc, vec3(0.93, 0.97, 1.0), f1 * 0.8);
			float f2 = wx_flake(wx_grid(sp, 1.3, 2.0), 22.0, vec2(14.0, 14.0), 0.3 * L, 31.0, 1.0, 2.0);
			wx_over(acc, vec3(1.0), f2 * 0.85 * mix(0.6, 1.0, mid));
		} else if (kind == 3) {
			// AREIA: borda ocre que fecha a visão, faixas de poeira em pontilhado varrendo e rajadas de grãos.
			wx_over(acc, vec3(0.42, 0.28, 0.12), wx_dq(smoothstep(0.42, 1.25, e), gs, 6.0) * 0.6 * L);
			vec2 wg = wx_grid(sp, 1.0, 1.0);
			float gust = 0.55 + 0.45 * wx_noise(vec2(wg.x * 0.012 - t * 0.9, wg.y * 0.05));
			float band = wx_fbm2(vec2(wg.x * 0.008 - t * 1.4, wg.y * 0.045 + 2.0));
			float dust = smoothstep(0.42, 0.75, band) * mix(0.4, 1.0, mid) * L;
			wx_over(acc, vec3(0.8, 0.6, 0.32), wx_dq(dust, wg, 4.0) * 0.42);
			wx_over(acc, vec3(0.93, 0.8, 0.55), wx_dq(smoothstep(0.66, 0.85, band) * L, wg + 1.0, 3.0) * 0.25);
			float g0 = wx_grain(wx_grid(sp, 0.8, 1.0), 170.0, vec2(14.0, 4.0), 0.7 * L * gust, 7.0, 3.0);
			wx_over(acc, vec3(0.62, 0.45, 0.22), g0 * 0.75);
			float g2 = wx_grain(wx_grid(sp, 1.0, 1.0), 300.0, vec2(18.0, 6.0), 0.7 * L * gust, 19.0, 6.0);
			wx_over(acc, vec3(1.0, 0.88, 0.6), g2 * 0.9);
			float g3 = wx_grain(wx_grid(sp, 1.3, 2.0), 240.0, vec2(22.0, 8.0), 0.45 * L * gust, 37.0, 4.0);
			wx_over(acc, vec3(1.0, 0.94, 0.76), g3 * 0.8 * mix(0.5, 1.0, mid));
		} else if (kind == 1) {
			// SOL: clarão quente no canto de cima (bloom falso em anéis pontilhados), raios diagonais que andam devagar,
			// poeira de luz subindo e um calor leve nas bordas. Só soma luz: não esconde ninguém.
			vec2 gp = wx_grid(sp, 0.12, 1.0);
			float hot = length((sp - vec2(view.x * 0.08, -view.y * 0.12)) / view.x);
			float bloom = exp(-hot * 2.4);
			wx_add(acc, vec3(1.0, 0.86, 0.5), wx_dq(bloom, gs, 8.0) * 0.34 * L);
			vec2 dir = normalize(vec2(0.62, 1.0));
			float u = sp.x * dir.y - sp.y * dir.x + cam.x * zoom * 0.12;
			float v = dot(sp, dir) / length(view);
			float ray = wx_noise(vec2(u * 0.012 + t * 0.05, 0.5)) * 0.7 + wx_noise(vec2(u * 0.031 - t * 0.08, 4.5)) * 0.3;
			float shaft = smoothstep(0.52, 0.64, ray) * clamp(1.2 - v * 1.05, 0.0, 1.0);
			shaft *= 0.75 + 0.25 * sin(t * 0.7 + u * 0.004);
			wx_add(acc, vec3(1.0, 0.92, 0.62), wx_dq(shaft, gp, 4.0) * 0.24 * L);
			// poeira de luz: sobe devagar, pisca, mais forte dentro dos raios
			vec2 gm = wx_grid(sp, 0.9, 1.0);
			vec2 cell = vec2(13.0, 13.0);
			float yy = gm.y + floor(t * 9.0);
			vec2 c = floor(vec2(gm.x, yy) / cell);
			vec2 l = vec2(gm.x, yy) - c * cell;
			float h = wx_hash(c + 3.0);
			if (h < 0.35 * L) {
				float dx = 2.0 + floor(wx_hash(c + 8.0) * (cell.x - 4.0)) + floor(sin(t * 1.3 + h * 30.0) * 1.5 + 0.5);
				float dy = floor(wx_hash(c + 15.0) * (cell.y - 1.0));
				if (l.x == dx && l.y == dy) {
					float blink = 0.45 + 0.55 * step(0.4, fract(t * (0.4 + h) + h * 9.0));
					wx_add(acc, vec3(1.0, 0.96, 0.75), blink * (0.35 + shaft * 1.6));
				}
			}
			wx_over(acc, vec3(0.55, 0.3, 0.08), wx_dq(smoothstep(0.7, 1.4, e), gs, 6.0) * 0.28 * L);
		} else if (kind == 5) {
			// NÉVOA: dois bancos de ruído presos ao chão que rolam devagar (o de cima com parallax), em pontilhado, com
			// uma clareira em volta do jogador e uma vinheta clara. Alfa baixo: os inimigos seguem à vista.
			vec2 gf = wx_grid(sp, 1.0, 1.0);
			vec2 gn = wx_grid(sp, 1.2, 1.0);
			float n1 = wx_fbm(gf * 0.014 + vec2(-t * 0.05, t * 0.012));
			float n2 = wx_noise(gn * 0.024 + vec2(t * 0.08, 3.0));
			float thr = mix(0.9, 0.36, L);
			float bank = smoothstep(thr, thr + 0.3, n1 * 0.65 + n2 * 0.35);
			float clear = mix(0.3, 1.0, smoothstep(0.12, 0.6, e));
			wx_over(acc, vec3(0.8, 0.83, 0.89), wx_dq(bank * clear, gf, 5.0) * 0.42);
			float top = smoothstep(thr + 0.18, thr + 0.4, n1 * 0.65 + n2 * 0.35);
			wx_over(acc, vec3(0.93, 0.95, 0.98), wx_dq(top * clear, gf + 2.0, 3.0) * 0.22);
			wx_over(acc, vec3(0.86, 0.88, 0.93), wx_dq(smoothstep(0.5, 1.3, e), gs, 6.0) * 0.42 * L);
		}
		COLOR = acc;
	}
	}
}
