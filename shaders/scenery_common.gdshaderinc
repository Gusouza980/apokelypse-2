// Funções do cenário (plano 2026-11-29-visual-cenario). GL Compatibility: só int/uint e float.
// sc_hash é o mesmo hash de scripts/pmd_hash.gd (e do H() do web): mesmos números nos dois lados.

const float SC_PX = 2.0; // 1 px de arte = 2 px de mundo (PX do web)

float sc_hash(ivec2 p, int s) {
	uint h = (uint(p.x) * 374761393u) ^ (uint(p.y) * 668265263u) ^ (uint(s) * 2246822519u);
	h = (h ^ (h >> 13u)) * 1274126177u;
	h = h ^ (h >> 16u);
	return float(h) / 4294967296.0;
}

// Ruído de valor e fbm iguais a WorldGen._noise/_fbm (e ao fbm do web).
float sc_noise(vec2 p, int s) {
	vec2 i = floor(p);
	vec2 f = p - i;
	vec2 u = f * f * (3.0 - 2.0 * f);
	ivec2 q = ivec2(i);
	float a = sc_hash(q, s);
	float b = sc_hash(q + ivec2(1, 0), s);
	float c = sc_hash(q + ivec2(0, 1), s);
	float d = sc_hash(q + ivec2(1, 1), s);
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float sc_fbm(vec2 p, int s) {
	return sc_noise(p, s) * 0.65 + sc_noise(p * 2.13 + vec2(17.0, -9.0), s + 1) * 0.35;
}

// Limiar de pontilhado ordenado 4×4 (0..1), na grade de pixels de arte.
float sc_bayer(ivec2 p) {
	int x = p.x & 3;
	int y = p.y & 3;
	int a = (x ^ y);
	// Bayer 4×4 montado bit a bit: (x^y)&1, y&1, ((x^y)>>1)&1, (y>>1)&1.
	int v = ((a & 1) << 3) | ((y & 1) << 2) | (((a >> 1) & 1) << 1) | ((y >> 1) & 1);
	return (float(v) + 0.5) / 16.0;
}

// Sombra de nuvem: 0 (sol) .. 1 (sombra), com borda pontilhada. w em px de mundo.
float sc_cloud(vec2 w, float t) {
	vec2 p = w / 760.0 + vec2(t * 0.018, t * 0.007);
	float n = sc_fbm(p, 9001);
	return smoothstep(0.56, 0.66, n);
}

// Rajada de vento 0..1 que atravessa o mapa (mesma em chão, capim e copas).
float sc_gust(vec2 w, float t) {
	float band = sin(dot(w, vec2(0.0042, 0.0019)) - t * 1.25) * 0.5 + 0.5;
	float patchy = sc_noise(w / 420.0 + vec2(t * 0.06, 0.0), 9100);
	return clamp(band * band * (0.4 + patchy * 1.1), 0.0, 1.0);
}

const vec3 SC_SHADE = vec3(0.70, 0.74, 0.86); // cor da sombra (fria)

// ---------------------------------------------------------------------------------------------------------------
// Clima no mapa (plano 2026-12-08-clima-no-mapa). WeatherMap manda quanto o clima já marcou o cenário, 0..1 cada:
// x = neve acumulada, y = vegetação seca pelo sol, z = areia assentada, w = chão molhado da chuva. Tudo em pixel
// art: a cobertura cresce em manchas de ruído preso ao mundo (ou à árvore), com borda pontilhada (Bayer), nunca
// rampa lisa. Sem marca (tudo 0) a função sai na primeira linha.
uniform vec4 wx_look = vec4(0.0);

const vec3 WX_SNOW[3] = vec3[3](vec3(0.64, 0.72, 0.88), vec3(0.83, 0.88, 0.97), vec3(0.96, 0.98, 1.0));
const vec3 WX_STRAW[5] = vec3[5](vec3(0.38, 0.33, 0.15), vec3(0.50, 0.43, 0.19), vec3(0.62, 0.53, 0.24), vec3(0.74, 0.64, 0.31), vec3(0.84, 0.76, 0.42));
const vec3 WX_SAND[3] = vec3[3](vec3(0.60, 0.47, 0.28), vec3(0.73, 0.60, 0.37), vec3(0.86, 0.75, 0.52));

float sc_lum(vec3 c) {
	return dot(c, vec3(0.3, 0.59, 0.11));
}

// Pixel de vegetação (verde): é o que seca no sol.
bool sc_leafy(vec3 c) {
	return c.g > c.r * 1.04 && c.g > c.b * 1.12;
}

// `ap`: px de arte preso ao que é pintado (mundo no chão, textura + pé na árvore). `lift`: quanto a superfície está
// virada para cima (1 topo da copa, do muro ou ponta do capim: a neve pega primeiro; negativo: miolo da copa, pega
// pouco). `on_floor`: chão (montinhos de areia e rachaduras só nele). `t`: relógio.
vec3 sc_weather(vec3 col, ivec2 ap, float lift, bool on_floor, float t) {
	if (dot(wx_look, vec4(1.0)) <= 0.0) {
		return col;
	}
	vec2 p = vec2(ap);
	float b = sc_bayer(ap);
	float lum = sc_lum(col);
	// CHUVA: o chão e as folhas molhados escurecem e esfriam aos poucos; manchas mais encharcadas.
	if (wx_look.w > 0.0) {
		float wet = wx_look.w * (0.6 + 0.4 * sc_noise(p / 26.0, 501));
		col = mix(col, col * vec3(0.74, 0.79, 0.88), wet);
	}
	// SOL: a vegetação seca em manchas que se espalham (palha pela luminância); a terra clareia e racha.
	if (wx_look.y > 0.0) {
		float field = sc_fbm(p / 70.0, 511) * 0.8 + sc_noise(p / 11.0, 513) * 0.2;
		float reach = wx_look.y * 0.98 - 0.05;
		if (sc_leafy(col)) {
			int i = clamp(int((lum - 0.2) * 13.0 + (b - 0.5) * 0.5), 0, 4);
			vec3 straw = WX_STRAW[i];
			if (field < reach - 0.06 * b) {
				col = straw;
			} else if (field < reach + 0.12) {
				col = mix(col, straw, (b < 0.5 ? 0.55 : 0.3) * wx_look.y); // capim amarelando
			} else {
				col = mix(col, straw, 0.18 * wx_look.y);
			}
		} else if (on_floor && col.r > col.b * 1.2) {
			// Terra: mais clara e com rachaduras de 1 px numa grade torta de 7 px.
			col = mix(col, col * 1.14 + vec3(0.03, 0.02, 0.0), wx_look.y * 0.8);
			ivec2 q = ap + ivec2(int(sc_hash(ivec2(ap.y >> 3, 5), 515) * 7.0), int(sc_hash(ivec2(ap.x >> 3, 9), 516) * 7.0));
			ivec2 c = ivec2(floor(vec2(q) / 7.0));
			ivec2 l = q - c * 7;
			bool crack = (l.x == 0 && sc_hash(c, 517) < 0.6) || (l.y == 0 && sc_hash(c + ivec2(3, 0), 518) < 0.6);
			if (crack && field < reach) {
				col *= 0.72;
			}
		}
	}
	// AREIA: véu ocre em faixas deitadas pelo vento, montinhos com ondinhas e grãos soltos.
	if (wx_look.z > 0.0) {
		float s = wx_look.z;
		float drift = sc_fbm(vec2(p.x / 90.0, p.y / 20.0), 531);
		int k = clamp(int(lum * 5.0 + (b - 0.5) * 0.6), 0, 2);
		vec3 sand = WX_SAND[k];
		float dust = s * (0.18 + 0.22 * drift) * (on_floor ? 1.0 : 0.7);
		col = mix(mix(col, vec3(lum), (on_floor ? 0.35 : 0.22) * s), sand, dust);
		if (on_floor && drift + (b - 0.5) * 0.08 > 1.02 - s * 0.42) {
			col = sand;
			int wave = int(mod(float(ap.y) + round(sin(float(ap.x) * 0.21) * 1.5), 5.0));
			if (wave == 0) {
				col = WX_SAND[max(k - 1, 0)];
			} else if (wave == 1) {
				col = WX_SAND[min(k + 1, 2)];
			}
		}
		float g = sc_hash(ap, 537);
		if (g < 0.025 * s) {
			col = g < 0.012 * s ? WX_SAND[2] : WX_SAND[0] * 0.85;
		}
	}
	// NEVE: cobre em manchas que crescem (as superfícies viradas para cima primeiro), mantendo a luz e a sombra do
	// que está embaixo; brilho parado de cristal aqui e ali.
	if (wx_look.x > 0.0) {
		float sn = wx_look.x;
		float field = sc_fbm(p / 38.0, 521) * 0.7 + sc_noise(p / 8.0, 523) * 0.3 + lift * 0.45;
		float th = 1.1 - sn * 0.8 + (b - 0.5) * 0.07;
		if (field > th) {
			int i = lum > 0.36 ? 2 : (lum > 0.2 ? 1 : 0);
			col = WX_SNOW[i];
			if (i > 0 && sc_hash(ap, 525) < 0.012 && sin(t * 1.7 + sc_hash(ap >> 2, 526) * 40.0) > 0.6) {
				col = vec3(1.0);
			}
		} else if (field > th - 0.07) {
			col = mix(col, WX_SNOW[1], b < 0.5 ? 0.6 : 0.25); // borda da mancha, pontilhada
		} else {
			col = mix(col, WX_SNOW[1], 0.12 * sn); // geada leve no resto
		}
	}
	return col;
}
