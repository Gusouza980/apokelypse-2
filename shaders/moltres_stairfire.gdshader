shader_type canvas_item;
render_mode blend_premul_alpha;

// O fogo que desce a escadaria norte depois da batida de asas (plano
// 2026-12-04-moltres-ultima-volta-da-chama, revisão pixel art): um líquido em chamas que escorre degrau a
// degrau, empoça nos pisos e cai pelos espelhos, com a frente irregular e torta, crosta escura correndo
// na superfície e línguas de fogo subindo dele. No pé da escada se espalha pela pista. Ao apagar, morre
// de cima para baixo em manchas e deixa o queimado com brasas que esfriam. Um quad só.
// Pixel art (fire_pixel.gdshaderinc): grade de arte do mundo, 5 tons duros de fogo, crosta e queimado em
// cor chapada com borda em Bayer, brasas de 1 pixel, 12 poses por segundo. GL Compatibility.
// UV.y 0 = topo da escada; FOOT = onde a escada encontra a pista.

#include "res://shaders/fire_pixel.gdshaderinc"

uniform float flow = 0.0;    // 0 … 1: até onde a frente desceu (1 = espalhada no pé)
uniform float fade = 0.0;    // 0 … 1: apagando (de cima para baixo)
uniform float scorch = 0.0;  // 0 … 1: o queimado que fica
uniform vec2 size = vec2(176.0, 196.0);
uniform float foot = 0.77;
uniform float steps = 8.0;
uniform float stair_half = 54.0;

const vec3 CRUST = vec3(0.18, 0.06, 0.04);
const vec3 BURNT0 = vec3(0.13, 0.08, 0.07);
const vec3 BURNT1 = vec3(0.22, 0.13, 0.10);

void vertex() {
	fp_world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float region(vec2 p, float v, float reach, float tm) {
	// frente: torta (um lado adianta) e irregular, mexendo devagar
	float fr = reach * (foot + 0.16) + (fire_fbm(vec2(p.x * 0.035 + 3.0, tm * 0.5)) - 0.5) * 0.14 + p.x * 0.0011;
	fr -= smoothstep(foot, foot + 0.2, v) * pow(abs(p.x) / (size.x * 0.5), 2.0) * 0.18 * reach;
	float inside = step(v, fr);
	// um córrego que serpenteia entre as muretas, empoça nos pisos e se espalha no pé
	float stair_v = clamp(v / foot, 0.0, 1.0);
	float ph = fract(stair_v * steps);
	float center = sin(v * 9.0 + 1.0) * 13.0 + (fire_fbm(vec2(v * 4.0, 5.0)) - 0.5) * 22.0;
	float pool = v < foot ? 1.0 + 0.45 * (1.0 - smoothstep(0.15, 0.7, ph)) : 1.0;
	float spill = smoothstep(foot - 0.02, foot + 0.16, v);
	float half_w = (17.0 + 16.0 * fire_fbm(vec2(v * 6.0, tm * 0.3 + 1.7))) * pool;
	half_w = mix(half_w, 30.0 + 60.0 * reach, spill);
	half_w = min(half_w, stair_half - 4.0 + 200.0 * spill);
	float lat = 1.0 - smoothstep(half_w * 0.6, half_w, abs(p.x - center * (1.0 - spill)));
	// um segundo braço mais fino, do outro lado, que se separa e volta
	float c2 = -center * 0.8 + 18.0 * sin(v * 5.0 + 2.0);
	float braid = (1.0 - smoothstep(5.0, 10.0, abs(p.x - c2))) * smoothstep(0.1, 0.3, v) * (1.0 - spill);
	return inside * max(lat, braid * 0.9);
}

void fragment() {
	vec2 uv = fp_snap(UV);
	vec2 cell = fp_cell();
	float bay = fp_bayer(cell);
	float tm = fp_time(TIME);
	vec2 p = vec2((uv.x - 0.5) * size.x, uv.y * size.y);
	float v = uv.y;
	float here = region(p, v, flow, tm);
	// línguas que sobem: o fogo também aparece um pouco acima de onde há líquido
	float below = region(p + vec2(0.0, 14.0), v + 14.0 / size.y, flow, tm);
	float tongue = fire_fbm(vec2(p.x * 0.07, p.y * 0.045 + tm * 3.1));
	float lick = below * smoothstep(0.3, 0.62, tongue);
	float below2 = region(p + vec2(0.0, 34.0), v + 34.0 / size.y, flow, tm);
	lick = max(lick, below2 * smoothstep(0.5, 0.75, tongue) * 0.85);
	// degraus: o líquido empoça no piso e cai brilhando pelo espelho
	float stair_v = clamp(v / foot, 0.0, 1.0);
	float ph = fract(stair_v * steps);
	float pour = v < foot ? smoothstep(0.72, 0.95, ph) : 0.0;
	// superfície derretida descendo, com crosta escura que corre
	float m = fire_fbm(p * 0.055 + vec2(0.0, -tm * 1.6));
	float crust = fire_fbm(p * 0.085 + vec2(tm * 0.25, -tm * 0.9));
	// apagando: de cima para baixo, em manchas
	float ne = fire_fbm(p * 0.045 + 7.0);
	float die = fade * 1.5 - v * 0.45;
	float alive = step(die, ne + (bay - 0.5) * 0.12);
	// o líquido corre em braços e poças: a pedra aparece nos vãos, que vão se fechando
	float gaps = smoothstep(0.32 - 0.12 * flow, 0.5 - 0.12 * flow, fire_fbm(p * 0.045 + vec2(1.3, -tm * 0.4)) + pour * 0.25);
	float liquid = here * alive * gaps;
	float flame = max(liquid, lick * alive);
	float heat = (0.5 + 0.5 * m) + pour * 0.3 + lick * 0.1;
	vec4 fire = fp_fire(clamp(heat, 0.0, 1.0), clamp(flame * 1.6, 0.0, 1.0), cell, false);
	// crosta: manchas escuras por cima do derretido
	if (fire.a > 0.5 && liquid > 0.5 && crust > 0.62 + bay * 0.1) {
		fire.rgb = CRUST;
	}
	if (fire.a > 0.5) {
		COLOR = fire;
	} else {
		// o queimado: onde o líquido passou fica escuro (pontilhado nas beiradas), com brasas de 1 pixel
		// que esfriam
		float seen = region(p, v, flow, 0.0) * scorch;
		float h = fp_hash(cell);
		if (seen * (0.55 + 0.35 * fire_noise(p * 0.12)) > 0.25 + bay * 0.5) {
			bool glint = h > 0.94 && fade > 0.1 && fp_hash(cell + 3.7) > fade * 0.7;
			COLOR = vec4(glint ? FP_ORG : (h > 0.5 ? BURNT0 : BURNT1), 1.0);
		} else {
			COLOR = vec4(0.0);
		}
	}
}
