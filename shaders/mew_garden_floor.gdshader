shader_type canvas_item;

// Jardim das Pegadas, a arena do Mew na fenda (docs/plans/2026-12-04-mew-jogo-da-imitacao.md).
// Um quad só: lajes de pedra violeta (Voronoi), musgo nas juntas, pólen claro por cima, meio-fio de
// pedra entalhada no raio da arena (com a entrada ao sul), gramado e moitas do lado de fora e sombras
// de nuvem passando (céu aberto). Tudo em células de 2 px de mundo, como a pixel art dos Pokémon.
// Só o que é estático fica aqui; pegadas, terra exposta e sombras dos blocos são desenhadas por cima.
// GL Compatibility: canvas_item, sem texturas, laços de tamanho fixo.

uniform float radius = 352.0;
uniform float gate = 0.2; // meia abertura da entrada sul (rad)
uniform float slab = 62.0; // tamanho médio da laje (px de mundo)
uniform float cloud_speed = 1.0;
// Assado: o jardim é pintado uma vez numa SubViewport (1 texel = 2 px de mundo) e a arena só desenha a
// textura; as nuvens, que andam, ficam no mew_garden_clouds.gdshader.
uniform bool baked = false;
uniform vec2 span = vec2(2240.0);

varying vec2 world;

const float CELL = 2.0;
const vec3 STONE = vec3(0.285, 0.235, 0.385);
const vec3 STONE_ROSE = vec3(0.335, 0.245, 0.395);
const vec3 STONE_SLATE = vec3(0.255, 0.245, 0.345);
const vec3 JOINT = vec3(0.12, 0.095, 0.15);
const vec3 MOSS = vec3(0.205, 0.33, 0.165);
const vec3 MOSS_LIT = vec3(0.39, 0.53, 0.23);
const vec3 POLLEN = vec3(0.93, 0.87, 0.64);
const vec3 CURB = vec3(0.52, 0.46, 0.60);
const vec3 CURB_TOP = vec3(0.70, 0.64, 0.78);
const vec3 GRASS = vec3(0.215, 0.335, 0.185);
const vec3 GRASS_LIT = vec3(0.33, 0.47, 0.22);
const vec3 BUSH = vec3(0.13, 0.24, 0.14);
const vec3 BUSH_LIT = vec3(0.30, 0.45, 0.21);
const vec2 SUN = vec2(-0.6, -0.8); // luz vem do noroeste

void vertex() {
	world = VERTEX;
}

float h1(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

vec2 h2(vec2 p) {
	return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h1(i), h1(i + vec2(1.0, 0.0)), f.x), mix(h1(i + vec2(0.0, 1.0)), h1(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float a = 0.5;
	float s = 0.0;
	for (int i = 0; i < 4; i++) {
		s += a * vnoise(p);
		p = p * 2.03 + vec2(17.1, 9.3);
		a *= 0.5;
	}
	return s;
}

// Voronoi com distância à borda (Inigo Quilez). x: distância à junta (em lajes); yz: vetor até o centro.
vec3 slabs(vec2 x, out vec2 cell) {
	vec2 n = floor(x);
	vec2 f = fract(x);
	vec2 mg = vec2(0.0);
	vec2 mr = vec2(0.0);
	float md = 8.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = h2(n + g) * 0.7 + 0.15;
			vec2 r = g + o - f;
			float d = dot(r, r);
			if (d < md) {
				md = d;
				mr = r;
				mg = g;
			}
		}
	}
	md = 8.0;
	for (int j = -2; j <= 2; j++) {
		for (int i = -2; i <= 2; i++) {
			vec2 g = mg + vec2(float(i), float(j));
			vec2 o = h2(n + g) * 0.7 + 0.15;
			vec2 r = g + o - f;
			if (dot(mr - r, mr - r) > 0.00001) {
				md = min(md, dot(0.5 * (mr + r), normalize(r - mr)));
			}
		}
	}
	cell = n + mg;
	return vec3(md, mr);
}

vec3 garden_floor(vec2 p, float r) {
	vec2 cell;
	vec3 v = slabs(p / slab, cell);
	float edge = v.x;
	float tone = h1(cell * 1.37);
	vec3 base = mix(STONE_SLATE, STONE_ROSE, tone);
	base = mix(base, STONE, 0.45) * (0.88 + 0.2 * h1(cell + 3.1));
	// textura da pedra: grão fino e manchas largas
	float grain = vnoise(p * 0.35) * 0.5 + vnoise(p * 0.9) * 0.5;
	base *= 0.9 + 0.16 * grain;
	base *= 0.94 + 0.1 * fbm(p * 0.03 + cell);
	// chanfro: a borda virada para o sol clareia, a oposta escurece
	vec2 to_center = normalize(v.yz + vec2(0.0001));
	float bevel = 1.0 - smoothstep(0.03, 0.11, edge);
	base *= 1.0 + bevel * 0.22 * dot(-to_center, -SUN);
	// rachaduras finas em algumas lajes
	float crack = abs(vnoise(p * 0.06 + cell * 7.0) - 0.5);
	if (h1(cell + 9.7) > 0.62 && crack < 0.012) {
		base *= 0.62;
	}
	// juntas, com musgo onde a umidade (ruído largo) deixa
	float moss_field = fbm(p * 0.018 + vec2(4.0, 1.0));
	vec3 col = base;
	if (edge < 0.034) {
		col = JOINT;
		float m = smoothstep(0.46, 0.6, moss_field);
		vec3 moss = mix(MOSS, MOSS_LIT, step(0.72, h1(floor(p * 0.5))) * 0.8 + 0.2 * vnoise(p * 0.4));
		col = mix(col, moss, m);
	} else if (edge < 0.09 && moss_field > 0.6) {
		// musgo que transborda da junta para a laje
		float spill = smoothstep(0.09, 0.04, edge) * smoothstep(0.6, 0.74, moss_field);
		if (h1(floor(p * 0.5) + 1.3) < spill) {
			col = mix(MOSS, MOSS_LIT, h1(floor(p * 0.5) + 7.0));
		}
	}
	// pólen claro: véu fino que engrossa nas bordas da arena e some nas juntas
	float near_rim = smoothstep(radius * 0.25, radius * 0.95, r);
	float dust = smoothstep(0.42, 0.78, fbm(p * 0.03 + vec2(11.0, 3.0)));
	float pollen = dust * mix(0.08, 0.26, near_rim) * (edge < 0.034 ? 0.35 : 1.0);
	float speck = step(0.975 - near_rim * 0.025, h1(floor(p * 0.5) + 0.77));
	col = mix(col, POLLEN, clamp(pollen + speck * 0.22, 0.0, 0.5));
	// oclusão junto ao meio-fio e a sombra dele do lado do sol
	float ao = smoothstep(radius - 42.0, radius - 2.0, r);
	float sun_side = max(0.0, dot(normalize(p + vec2(0.001)), SUN));
	col *= 1.0 - ao * (0.18 + 0.3 * sun_side);
	return col;
}

vec3 curb(vec2 p, float r, float ang) {
	// meio-fio entalhado: topo claro (aresta interna acesa), juntas a cada segmento, musgo nas pontas
	float u = (r - (radius - 4.0)) / 26.0; // 0 na aresta interna, 1 na externa
	float seg = fract(ang / 0.14 + 0.5);
	vec3 col = mix(CURB_TOP, CURB, smoothstep(0.0, 0.6, u));
	col *= 0.9 + 0.14 * vnoise(p * 0.4) + 0.06 * h1(vec2(floor(ang / 0.14), 2.0));
	float lit = dot(normalize(p + vec2(0.001)), -SUN);
	col *= 1.0 + 0.12 * lit * (1.0 - u);
	if (seg < 0.04 || seg > 0.96) {
		col *= 0.45;
	}
	// sulco entalhado no meio do topo
	if (abs(u - 0.42) < 0.06) {
		col *= 0.72;
	}
	float m = smoothstep(0.55, 0.7, fbm(p * 0.05 + vec2(2.0, 8.0)));
	if (h1(floor(p * 0.5) + 4.4) < m * 0.85) {
		col = mix(MOSS, MOSS_LIT, h1(floor(p * 0.5)));
	}
	// face externa mais escura na metade sul (vista de cima e um pouco do sul)
	col *= 1.0 - 0.3 * smoothstep(0.7, 1.0, u);
	return col;
}

vec3 outside(vec2 p, float r) {
	float g = fbm(p * 0.02);
	vec3 col = mix(GRASS, GRASS_LIT, smoothstep(0.35, 0.75, g));
	// folhas de grama em 2 px
	float blade = h1(floor(p * 0.5));
	col *= 0.86 + 0.24 * blade;
	float patch = smoothstep(0.62, 0.72, fbm(p * 0.008 + vec2(3.0, 9.0)));
	if (blade > 1.0 - 0.06 * patch) {
		// florzinhas: rosa, branca e lilás
		float k = h1(floor(p * 0.5) + 5.0);
		col = k < 0.33 ? vec3(0.95, 0.62, 0.8) : (k < 0.66 ? vec3(0.95, 0.94, 0.88) : vec3(0.72, 0.62, 0.95));
	}
	// sombra do meio-fio para fora (lado oposto ao sol)
	float sh = 1.0 - smoothstep(radius + 22.0, radius + 46.0, r);
	col *= 1.0 - sh * 0.35 * max(0.0, dot(normalize(p + vec2(0.001)), -SUN));
	// moitas densas mais longe, com topo aceso
	float bush = smoothstep(0.5, 0.6, fbm(p * 0.011 + vec2(5.0, 5.0))) * smoothstep(radius + 70.0, radius + 190.0, r);
	float bump = fbm(p * 0.07 + vec2(1.0, 7.0));
	vec3 leafy = mix(BUSH, BUSH_LIT, smoothstep(0.4, 0.75, bump) * 0.8 + 0.2 * h1(floor(p * 0.5)));
	// moita com volume: aresta acesa do lado do sol, sombra do outro lado
	float lit_side = fbm((p - SUN * 6.0) * 0.011 + vec2(5.0, 5.0)) - fbm(p * 0.011 + vec2(5.0, 5.0));
	leafy *= 1.0 - clamp(lit_side * 6.0, -0.3, 0.35);
	col = mix(col, leafy, bush);
	// o jardim escurece longe da arena
	col *= 1.0 - 0.45 * smoothstep(radius + 260.0, radius + 720.0, r);
	return col;
}

vec3 threshold(vec2 p, float r) {
	// soleira da entrada sul: lajes retangulares claras que saem do jardim
	vec2 q = vec2(p.x, p.y - radius);
	float row = floor(q.y / 26.0);
	float off = mod(row, 2.0) * 18.0;
	vec2 cell = vec2(floor((q.x + off) / 36.0), row);
	vec2 f = vec2(fract((q.x + off) / 36.0), fract(q.y / 26.0));
	vec3 col = mix(STONE_SLATE, CURB, 0.55) * (0.88 + 0.18 * h1(cell));
	col *= 0.92 + 0.1 * vnoise(p * 0.4);
	if (f.x < 0.06 || f.y < 0.08) {
		col = mix(JOINT, MOSS, smoothstep(0.4, 0.6, fbm(p * 0.03)));
	}
	return col;
}

void fragment() {
	vec2 w = baked ? (UV - vec2(0.5)) * span : world;
	vec2 p = (floor(w / CELL) + 0.5) * CELL;
	float r = length(p);
	float ang = atan(p.y, p.x);
	float into_gate = abs(ang - 1.5707963);
	vec3 col;
	bool in_gate = into_gate < gate && p.y > 0.0;
	if (r < radius - 4.0) {
		col = garden_floor(p, r);
	} else if (in_gate && abs(p.x) < 58.0 && r < radius + 320.0) {
		col = threshold(p, r);
		// borda da soleira encostada na grama
		if (abs(p.x) > 52.0) {
			col *= 0.6;
		}
	} else if (r < radius + 22.0 && !in_gate) {
		col = curb(p, r, ang);
	} else {
		col = outside(p, r);
	}
	// sombras de nuvem passando (céu aberto) e luz quente de sol
	if (!baked) {
		vec2 drift = vec2(0.012, 0.005) * TIME * cloud_speed;
		float cloud = smoothstep(0.42, 0.72, fbm(p * 0.0015 + drift));
		col *= 1.0 - 0.16 * cloud;
	}
	col *= vec3(1.04, 1.0, 0.95);
	COLOR = vec4(col, 1.0);
}
