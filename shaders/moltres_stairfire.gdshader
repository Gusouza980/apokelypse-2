shader_type canvas_item;
render_mode blend_premul_alpha;

// O fogo que desce a escadaria norte depois da batida de asas (plano
// 2026-12-04-moltres-ultima-volta-da-chama): um líquido em chamas que escorre degrau a degrau, empoça
// nos pisos e cai pelos espelhos, com a frente irregular e torta, crosta escura correndo na superfície
// e línguas de fogo subindo dele. No pé da escada se espalha pela pista. Ao apagar, morre de cima
// para baixo em manchas e deixa o queimado com brasas que esfriam. Um quad só. GL Compatibility.
// UV.y 0 = topo da escada; FOOT = onde a escada encontra a pista.

#include "res://shaders/fire_common.gdshaderinc"

uniform float flow = 0.0;    // 0 … 1: até onde a frente desceu (1 = espalhada no pé)
uniform float fade = 0.0;    // 0 … 1: apagando (de cima para baixo)
uniform float scorch = 0.0;  // 0 … 1: o queimado que fica
uniform vec2 size = vec2(176.0, 196.0);
uniform float foot = 0.77;
uniform float steps = 8.0;
uniform float stair_half = 54.0;

float region(vec2 p, float v, float reach) {
	// frente: torta (um lado adianta) e irregular, mexendo devagar
	float fr = reach * (foot + 0.16) + (fire_fbm(vec2(p.x * 0.035 + 3.0, TIME * 0.5)) - 0.5) * 0.14 + p.x * 0.0011;
	fr -= smoothstep(foot, foot + 0.2, v) * pow(abs(p.x) / (size.x * 0.5), 2.0) * 0.18 * reach;
	float inside = smoothstep(fr, fr - 0.05, v);
	// um córrego que serpenteia entre as muretas, empoça nos pisos e se espalha no pé
	float stair_v = clamp(v / foot, 0.0, 1.0);
	float ph = fract(stair_v * steps);
	float center = sin(v * 9.0 + 1.0) * 13.0 + (fire_fbm(vec2(v * 4.0, 5.0)) - 0.5) * 22.0;
	float pool = v < foot ? 1.0 + 0.45 * (1.0 - smoothstep(0.15, 0.7, ph)) : 1.0;
	float spill = smoothstep(foot - 0.02, foot + 0.16, v);
	float half_w = (17.0 + 16.0 * fire_fbm(vec2(v * 6.0, TIME * 0.3 + 1.7))) * pool;
	half_w = mix(half_w, 30.0 + 60.0 * reach, spill);
	half_w = min(half_w, stair_half - 4.0 + 200.0 * spill);
	float lat = 1.0 - smoothstep(half_w * 0.6, half_w, abs(p.x - center * (1.0 - spill)));
	// um segundo braço mais fino, do outro lado, que se separa e volta
	float c2 = -center * 0.8 + 18.0 * sin(v * 5.0 + 2.0);
	float braid = (1.0 - smoothstep(5.0, 10.0, abs(p.x - c2))) * smoothstep(0.1, 0.3, v) * (1.0 - spill);
	return inside * max(lat, braid * 0.9);
}

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * size.x, UV.y * size.y);
	float v = UV.y;
	float here = region(p, v, flow);
	// línguas que sobem: o fogo também aparece um pouco acima de onde há líquido
	float below = region(p + vec2(0.0, 14.0), v + 14.0 / size.y, flow);
	float tongue = fire_fbm(vec2(p.x * 0.07, p.y * 0.045 + TIME * 3.1));
	float lick = below * smoothstep(0.3, 0.62, tongue);
	float below2 = region(p + vec2(0.0, 34.0), v + 34.0 / size.y, flow);
	lick = max(lick, below2 * smoothstep(0.5, 0.75, tongue) * 0.85);
	// degraus: o líquido empoça no piso e cai brilhando pelo espelho
	float stair_v = clamp(v / foot, 0.0, 1.0);
	float ph = fract(stair_v * steps);
	float pour = v < foot ? smoothstep(0.72, 0.95, ph) : 0.0;
	// superfície derretida descendo, com crosta escura que corre
	float m = fire_fbm(p * 0.055 + vec2(0.0, -TIME * 1.6));
	float crust = smoothstep(0.56, 0.76, fire_fbm(p * 0.085 + vec2(TIME * 0.25, -TIME * 0.9)));
	// apagando: de cima para baixo, em manchas
	float ne = fire_fbm(p * 0.045 + 7.0);
	float die = fade * 1.5 - v * 0.45;
	float alive = 1.0 - smoothstep(ne - 0.1, ne + 0.1, die);
	// o líquido corre em braços e poças: a pedra aparece nos vãos, que vão se fechando
	float gaps = smoothstep(0.32 - 0.12 * flow, 0.5 - 0.12 * flow, fire_fbm(p * 0.045 + vec2(1.3, -TIME * 0.4)) + pour * 0.25);
	float liquid = here * alive * gaps;
	float flame = max(liquid, lick * alive);
	float heat = (0.38 + 0.45 * m) * (1.0 - 0.7 * crust) + pour * 0.3 + lick * 0.15;
	float a = clamp(flame * (0.6 + 0.3 * m) * (1.0 - 0.35 * crust), 0.0, 1.0);
	vec4 fire = fire_out(clamp(heat * 0.9, 0.0, 1.0), a, 0.45);
	// crosta: manchas escuras por cima do derretido
	fire.rgb = mix(fire.rgb, vec3(0.12, 0.03, 0.01) * a, crust * liquid * 0.6);
	// o queimado: onde o líquido passou fica escuro, com brasas que esfriam
	float seen = region(p, v, max(flow, 0.0)) * scorch;
	float sc = seen * (0.45 + 0.25 * fire_noise(p * 0.12)) * (1.0 - a);
	float glint = step(0.9, fire_noise(p * 0.45 + 11.0)) * seen * (1.0 - fade * 0.6) * (1.0 - alive * 0.0);
	vec3 burnt = vec3(0.07, 0.035, 0.025) * sc + vec3(1.0, 0.38, 0.08) * glint * 0.5 * fade * (1.0 - a);
	COLOR = vec4(fire.rgb + burnt, fire.a + sc);
}
