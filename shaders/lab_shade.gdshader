shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

// Camada de tela da entrada do Mewtwo (docs/plans/2026-11-29-mewtwo-surgimento-epico.md).
// Um quad de tela inteira, mistura pré-multiplicada: o alfa escurece (véu, breu do laboratório,
// compressão do ar) e o rgb soma luz (raios do título, buracos de luz, linhas que convergem).
// Coordenadas em px do Control (UV * view), as mesmas de mewtwo_intro._screen().

#include "res://shaders/fire_common.gdshaderinc"

const int MAX_LIGHTS = 24;
const vec3 SHADOW = vec3(0.165, 0.094, 0.282);
const vec3 MAIN = vec3(0.788, 0.651, 1.0);
const vec3 INK = vec3(0.02, 0.024, 0.1);

uniform vec2 view = vec2(1280.0, 720.0);
uniform float clock = 0.0;
// título (antes do teleporte)
uniform float veil = 0.0;
uniform float title_a = 0.0;
uniform float rot = 0.0;
uniform vec2 title_at = vec2(640.0, 260.0);
// laboratório
uniform float dark = 0.0;
uniform int light_n = 0;
uniform vec4 lights[MAX_LIGHTS];      // x, y, raio (px), força
uniform vec4 light_cols[MAX_LIGHTS];  // rgb, brilho somado
uniform float surge = 0.0;
uniform vec2 focus = vec2(640.0, 360.0);

void fragment() {
	vec2 px = floor(UV * view * 0.5) * 2.0 + 1.0;
	float m = min(view.x, view.y);
	float big = max(view.x, view.y);
	float alpha = 0.0;
	vec3 add = vec3(0.0);

	if (veil > 0.0) {
		vec3 base = SHADOW;
		alpha = veil;
		add += base * veil;
	}
	if (title_a > 0.0) {
		vec2 q = px - title_at;
		float r = length(q);
		float a = atan(q.y, q.x);
		// 14 raios principais girando, mais um leque fino ao contrário
		float f1 = fract((a - rot) * 14.0 / TAU);
		float w1 = 0.035 + 0.015 * sin(clock * 3.0 + floor((a - rot) * 14.0 / TAU) * 1.7);
		float ray1 = 1.0 - smoothstep(w1 * 0.4, w1, abs(f1 - 0.5));
		float f2 = fract((a + rot * 1.6) * 28.0 / TAU);
		float ray2 = (1.0 - smoothstep(0.0, 0.06, abs(f2 - 0.5))) * 0.35;
		float shimmer = 0.75 + 0.5 * fire_noise(vec2(a * 8.0, r * 0.01 - clock * 1.5));
		float fall = smoothstep(0.0, 0.12 * m, r) * (1.0 - smoothstep(0.2 * big, 0.95 * big, r) * 0.6);
		float rays = (ray1 * 0.6 + ray2) * shimmer * fall;
		float core = exp(-pow(r / (0.16 * m), 2.0)) * (0.5 + 0.12 * sin(clock * 6.0));
		float halo = exp(-r / (0.35 * m)) * 0.35;
		add += MAIN * title_a * (rays * 0.55 + halo) + vec3(0.95, 0.9, 1.0) * title_a * core * 0.22;
	}

	if (dark > 0.001) {
		vec2 uv = UV - 0.5;
		float vig = smoothstep(0.15, 0.75, length(uv * vec2(1.0, view.y / view.x) * 1.6));
		float d = dark * (0.62 + 0.55 * vig);
		float hole = 0.0;
		for (int i = 0; i < MAX_LIGHTS; i++) {
			if (i >= light_n) break;
			vec4 L = lights[i];
			vec2 q = (px - L.xy) / max(L.z, 1.0);
			float k = exp(-dot(q, q) * 2.0) * L.w;
			hole += k;
			add += light_cols[i].rgb * light_cols[i].a * k * 0.1;
		}
		d *= clamp(1.0 - hole, 0.0, 1.0);
		add += INK * d * (1.0 - alpha);
		alpha = alpha + d * (1.0 - alpha);
	}

	if (surge > 0.001) {
		vec2 q = (px - focus) / vec2(1.0, 0.7);
		float r = length(q);
		float press = smoothstep(m * (0.5 - 0.22 * surge), big * 0.8, r) * 0.55 * surge;
		add += vec3(0.04, 0.016, 0.12) * press * (1.0 - alpha);
		alpha = alpha + press * (1.0 - alpha);
		// linhas que convergem para o Mewtwo
		float a = atan(q.y, q.x);
		float bin = floor((a + PI) / TAU * 28.0);
		float h1 = fire_hash(vec2(bin, 3.0));
		float h2 = fire_hash(vec2(bin, 4.0));
		float h3 = fire_hash(vec2(bin, 5.0));
		float center = (bin + 0.25 + 0.5 * h1) / 28.0 * TAU - PI;
		float r0 = big * (0.62 - fract(clock * 0.7 + h2) * 0.45);
		float r1 = r0 - 60.0 - 90.0 * h3;
		float across = abs(sin(a - center)) * r;
		float along = smoothstep(r1, mix(r1, r0, 0.4), r) * (1.0 - smoothstep(mix(r1, r0, 0.6), r0, r));
		float line = (1.0 - smoothstep(0.4, 1.8, across)) * along;
		add += MAIN * line * 0.55 * surge;
	}

	COLOR = vec4(add, alpha);
}
