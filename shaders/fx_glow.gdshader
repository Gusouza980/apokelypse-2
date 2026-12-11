shader_type canvas_item;
render_mode blend_add, unshaded;
global uniform float attack_alpha; // opacidade dos golpes (Configurações)

// Luz dos golpes, somada à cena (FireFx, camadas de brilho; plano golpes-eletrico-normal, T3b).
// Pixel art: a queda da luz é em degraus com pontilhado 4 × 4 em células de 2 px, sem gradiente liso.
// INSTANCE_CUSTOM: x = progresso 0..1, y = seed, z = cor (0 elétrico · 1 branco-azulado · 2 laranja
// do Hiper-raio · 3 branco quente · 4 azul da paralisia · 5 verde da vida · 6 dourado do sol;
// 5 e 6 no T3 de visual-agua-planta-fogo; 7 rosa psíquico, golpes-psiquico-veneno T3; 8 violeta-cobalto e 9 ciano-elétrico
// do Dragão, golpes-dragao T6; 10 rosa e 11 prata-lavanda da Fada, golpes-fada T6; 12 branco frio do Aço e 13 azul-magenta
// do Ímã, golpes-aco T6; 14 violeta-magenta do Sombrio e 15 lilás do Medo, golpes-sombrio T6;
// 16 azul-fantasma e 17 verde-espectral do Fantasma, golpes-fantasma T6; 18 branco-azulado glacial e 19 verde-ciano da aurora do
// Gelo, golpes-gelo T6), w = modo:
//   0 clarão (disco que abre e apaga rápido) · 1 luz no chão (elipse, sobe e cai)
//   2 brilho que cresce (carga; acende com o progresso) · 3 faixa (halo ao longo do eixo x; UV.x 0 é a
//   boca: o halo nasce estreito e abre em ~40 px, como o raio — plano colisao-e-origem-dos-golpes, T2)

varying vec4 fx;
varying float len_px;

void vertex() {
	fx = INSTANCE_CUSTOM;
	len_px = length(MODEL_MATRIX[0].xy) * 64.0;
}

float bayer(vec2 frag) {
	ivec2 p = ivec2(mod(floor(frag * 0.5), 4.0));
	int idx = p.x + p.y * 4;
	float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[idx] + 0.5) / 16.0;
}

vec3 tint(float i) {
	if (i < 0.5) return vec3(1.0, 0.85, 0.25);
	if (i < 1.5) return vec3(0.75, 0.9, 1.0);
	if (i < 2.5) return vec3(1.0, 0.5, 0.15);
	if (i < 3.5) return vec3(1.0, 0.95, 0.85);
	if (i < 4.5) return vec3(0.55, 0.75, 1.0);
	if (i < 5.5) return vec3(0.5, 1.0, 0.4);
	if (i < 6.5) return vec3(1.0, 0.85, 0.35);
	if (i < 7.5) return vec3(0.95, 0.45, 0.9);
	if (i < 8.5) return vec3(0.42, 0.36, 1.0);
	if (i < 9.5) return vec3(0.3, 0.8, 1.0);
	if (i < 10.5) return vec3(1.0, 0.45, 0.78);
	if (i < 11.5) return vec3(0.78, 0.8, 1.0);
	if (i < 12.5) return vec3(0.62, 0.8, 1.0);
	if (i < 13.5) return vec3(0.55, 0.45, 1.0);
	if (i < 14.5) return vec3(0.7, 0.22, 0.95);
	if (i < 15.5) return vec3(0.78, 0.7, 1.0);
	if (i < 16.5) return vec3(0.4, 0.6, 1.0);
	if (i < 17.5) return vec3(0.35, 1.0, 0.7);
	if (i < 18.5) return vec3(0.62, 0.86, 1.0);
	return vec3(0.36, 0.98, 0.86);
}

// Luz em 4 degraus, com pontilhado entre eles.
float quant(float v, vec2 frag) {
	return floor(clamp(v, 0.0, 1.0) * 4.0 + bayer(frag)) / 4.0;
}

void fragment() {
	float u = fx.x;
	float mode = fx.w;
	vec2 q = (UV - 0.5) * 2.0;
	float v = 0.0;
	if (mode < 0.5) {
		float r = length(q) / (0.6 + 0.4 * sqrt(u));
		float k = (1.0 - u) * (1.0 - u);
		v = pow(max(1.0 - r, 0.0), 1.6) * k * 1.4;
	} else if (mode < 1.5) {
		float r = length(q);
		float k = smoothstep(0.0, 0.12, u) * (1.0 - smoothstep(0.35, 1.0, u));
		v = pow(max(1.0 - r, 0.0), 1.3) * k * 0.9;
	} else if (mode < 2.5) {
		float r = length(q) / (0.35 + 0.65 * u);
		float flick = 0.85 + 0.15 * sin(TIME * 40.0 + fx.y * 30.0);
		v = pow(max(1.0 - r, 0.0), 1.8) * u * flick;
	} else {
		float x = UV.x * len_px;
		float open = 0.2 + 0.8 * (1.0 - pow(1.0 - clamp(x / 40.0, 0.0, 1.0), 2.0));
		float d = abs(q.y) / open;
		float ends = smoothstep(0.0, 0.06, 1.0 - UV.x);
		v = pow(max(1.0 - d, 0.0), 2.0) * (1.0 - u) * ends;
	}
	v = quant(v, FRAGCOORD.xy);
	if (v <= 0.0) discard;
	COLOR = vec4(tint(fx.z) * v, 1.0);
	COLOR.a *= attack_alpha;
}
