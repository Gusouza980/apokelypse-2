shader_type canvas_item;
render_mode unshaded, blend_mix;

// Carimbos em pixel art das reações e do golpe combinado (scripts/reaction_fx.gd; atlas feito por
// tools/make_reaction_fx_atlas.py). Cada instância do MultiMesh é um quadro de uma animação do atlas:
//   INSTANCE_CUSTOM = (célula no atlas em unidades de 32 px: linha × 32 + coluna, idade s, vida s,
//                      quadros + 32 × movimento + 256 × grande + 512 × espelhado em y)
//   COLOR           = (velocidade x, velocidade y em px/s, ângulo rad, linha da paleta + 64 × repetições)
// O atlas guarda o índice de cor no vermelho; a cor vem da linha da paleta. O movimento (linear, freando, pulo,
// queda) é resolvido aqui a partir da idade, em degraus de 2 px (PX), e o giro é feito na grade de arte (o quad não
// gira: o pixel continua reto). Só texelFetch: nada de filtro, nada desfocado. GL Compatibility.

global uniform float attack_alpha; // opacidade dos golpes

uniform sampler2D atlas : filter_nearest;
uniform sampler2D pal : filter_nearest;

const float PX = 2.0;
const float WIDE = 1.5; // quad dos carimbos girados (a célula inteira cabe girada)
const float HOP = 22.0; // altura do pulo (px)

varying flat vec4 pc;
varying flat vec4 pk;
varying flat vec2 rot;

void vertex() {
	pc = INSTANCE_CUSTOM;
	pk = COLOR;
	float age = pc.y;
	float life = max(pc.z, 0.001);
	float w = pc.w + 0.5;
	int mode = int(mod(floor(w / 32.0), 8.0));
	float n = mod(floor(w / 256.0), 2.0) >= 1.0 ? 64.0 : 32.0;
	float quad = n * PX * (pk.b != 0.0 ? WIDE : 1.0);
	rot = vec2(cos(pk.b), sin(pk.b));
	if (age < 0.0 || age >= life) {
		VERTEX = vec2(0.0);
	} else {
		float t = age / life;
		vec2 d = pk.rg * age;
		if (mode == 1) {
			d = pk.rg * life * (1.0 - (1.0 - t) * (1.0 - t));
		} else if (mode == 2) {
			d.y -= HOP * 4.0 * t * (1.0 - t);
		} else if (mode == 3) {
			d = pk.rg * life * t * t;
		}
		VERTEX += floor(d / PX + 0.5) * PX / quad;
	}
}

void fragment() {
	float w = pc.w + 0.5;
	float frames = floor(mod(w, 32.0));
	bool big = mod(floor(w / 256.0), 2.0) >= 1.0;
	bool flip = w >= 512.0;
	float n = big ? 64.0 : 32.0;
	float loops = floor((pk.a + 0.5) / 64.0);
	int row = int(mod(pk.a + 0.5, 64.0));
	float t = clamp(pc.y / max(pc.z, 0.001), 0.0, 0.9999);
	float fr = mod(floor(t * frames * (1.0 + loops)), frames);
	// O QuadMesh tem o y para cima: a imagem vem de cabeça para baixo sem isto.
	vec2 uv = vec2(UV.x, 1.0 - UV.y);
	vec2 p;
	if (pk.b != 0.0) {
		vec2 c = floor(uv * n * WIDE) + 0.5 - n * WIDE * 0.5;
		p = floor(vec2(c.x * rot.x + c.y * rot.y, c.y * rot.x - c.x * rot.y) + n * 0.5);
		if (p.x < 0.0 || p.y < 0.0 || p.x >= n || p.y >= n) {
			discard;
		}
	} else {
		p = min(floor(uv * n), vec2(n - 1.0));
	}
	if (flip) {
		p.y = n - 1.0 - p.y;
	}
	float cell = floor(pc.x + 0.5);
	ivec2 org = ivec2(int(mod(cell, 32.0)) * 32, int(floor(cell / 32.0)) * 32);
	ivec2 tc = org + ivec2(int(fr * n + p.x), int(p.y));
	int ix = int(texelFetch(atlas, tc, 0).r * 15.9375 + 0.5);
	if (ix == 0) {
		discard;
	}
	vec4 col = texelFetch(pal, ivec2(ix, row), 0);
	COLOR = vec4(col.rgb, col.a * attack_alpha);
}
