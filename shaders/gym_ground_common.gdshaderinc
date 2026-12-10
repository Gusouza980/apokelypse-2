// Conta comum ao chão e ao ar da arena de Terra (Ginásio de Viridian, plano docs/plans/2026-12-09-kanto.md, fatia K5g;
// scripts/arena_ground.gd): a textura de tipos de tile (um texel por tile: R = tipo, G = zona + 1), o estado das zonas que
// desabam, as lâmpadas que balançam (a posição sai daqui, a mesma no chão e no ar) e o buraco do Dugtrio.

uniform sampler2D ground_map : filter_nearest, repeat_disable;
uniform vec2 grid_origin = vec2(0.0);
uniform ivec2 grid_size = ivec2(1, 1);
uniform vec2 center = vec2(0.0);
uniform float radius = 416.0;
uniform float rage = 0.0;
// Zonas: (aviso 0..1, abertura 0..1, enchimento 0..1, s na fase) e o centro de cada uma.
uniform vec4 zones[8];
uniform vec2 zone_c[8];
uniform int zone_n = 0;
// Lâmpadas penduradas: ponto de descanso (mundo), amplitude e período do balanço, raio da luz; `tremor` aumenta o balanço.
uniform vec2 lamps[8];
uniform int lamp_n = 0;
uniform float swing = 14.0;
uniform float period = 3.6;
uniform float light_r = 150.0;
uniform float tremor = 0.0;
uniform vec3 lamp_col = vec3(1.0, 0.85, 0.6);
uniform vec3 alarm_col = vec3(1.0, 0.2, 0.15);
// Buracos do Dugtrio e o da vez: (x, y, aviso 0..1, raio do golpe); z = 0 sem aviso.
uniform vec2 holes[12];
uniform int hole_n = 0;
uniform vec4 burrow = vec4(0.0);

const float GT = 32.0;
const int GK_FLOOR = 0;
const int GK_CARPET = 1;
const int GK_HOLE = 2;
const int GK_ZONE = 3;
const int GK_PIECE = 4;
const int GK_LOW = 5;

ivec2 g_tile(vec2 p) {
	return ivec2(floor((p - grid_origin) / GT));
}

int g_kind(ivec2 t) {
	if (t.x < 0 || t.y < 0 || t.x >= grid_size.x || t.y >= grid_size.y) {
		return GK_FLOOR;
	}
	return int(texelFetch(ground_map, t, 0).r * 255.0 + 0.5);
}

int g_zone(ivec2 t) {
	if (t.x < 0 || t.y < 0 || t.x >= grid_size.x || t.y >= grid_size.y) {
		return -1;
	}
	return int(texelFetch(ground_map, t, 0).g * 255.0 + 0.5) - 1;
}

// Posição da lâmpada `i` agora: pêndulo que varre uma elipse (cada uma na sua fase e direção), mais largo no tremor e com
// o tranco miúdo do chão tremendo.
vec2 g_lamp(int i, float t) {
	float ph = float(i) * 1.73 + 0.4;
	float w = 6.2831853 / max(0.5, period);
	float amp = swing * (1.0 + tremor);
	vec2 dir = vec2(cos(ph * 2.1), sin(ph * 2.1));
	float a = sin(t * w * (0.92 + 0.06 * float(i)) + ph);
	float c = sin(t * w * 0.61 + ph * 1.3);
	vec2 jolt = vec2(sin(t * 31.0 + ph), cos(t * 27.0 + ph * 2.0)) * 2.5 * tremor;
	return lamps[i] + dir * a * amp + vec2(-dir.y, dir.x) * c * amp * 0.3 + jolt;
}

// Cor da luz das lâmpadas (na fúria, a luz de emergência vermelha que pisca).
vec3 g_light_col(float t) {
	float strobe = 0.55 + 0.45 * sin(t * 7.0);
	return mix(lamp_col, alarm_col * (0.7 + 0.5 * strobe), rage * 0.75);
}

// Luz das lâmpadas no ponto (0 longe de todas; ~1 embaixo de uma). Pisca um pouco (a rede elétrica da obra).
float g_light(vec2 p, float t) {
	float sum = 0.0;
	for (int i = 0; i < 8; i++) {
		if (i >= lamp_n) {
			break;
		}
		vec2 lp = g_lamp(i, t);
		float d = length(p - lp) / light_r;
		if (d < 1.0) {
			float k = 1.0 - d * d;
			float flick = 1.0 - 0.18 * step(0.985, sin(t * 13.0 + float(i) * 5.1) * sin(t * 3.1 + float(i)));
			sum += k * k * flick;
		}
	}
	return min(sum, 1.4);
}
