shader_type canvas_item;
render_mode blend_premul_alpha;

// Chama procedural num quad (UV 0..1, base embaixo): o fogo da pira, da tocha e o fogo que desce a
// escadaria (cauda do Moltres). Num MultiMesh, INSTANCE_CUSTOM (x força, y semente, z inclinação)
// substitui os uniforms. GL Compatibility.

#include "res://shaders/fire_common.gdshaderinc"

uniform bool instanced = false;
uniform float power = 1.0;   // 0 apagada … 1 inteira
uniform float seed = 0.0;
uniform float lean = 0.0;    // a ponta vai para o lado (+x) ou para a frente
uniform float speed = 2.6;
uniform float turb = 0.0;    // 0 chama lisa (tocha) … 1 erupção: bordas rasgadas, lobos, línguas soltas no alto

varying vec4 v_custom;

void vertex() {
	v_custom = instanced ? INSTANCE_CUSTOM : vec4(power, seed, lean, 0.0);
}

void fragment() {
	float pw = v_custom.x;
	float sd = v_custom.y;
	float ln = v_custom.z;
	if (pw <= 0.001) {
		discard;
	}
	float y = 1.0 - UV.y;
	float tt = TIME * speed;
	float n = fire_fbm(vec2(UV.x * 3.2 + sd * 7.0, UV.y * 2.4 + tt + sd * 3.0));
	float n2 = fire_fbm(vec2(UV.x * 6.5 - sd, UV.y * 4.2 + tt * 1.6));
	float top = clamp(pw, 0.0, 1.0);
	// a coluna inteira se torce (turbulência grande) e as bordas rasgam em lobos
	float warp = (fire_fbm(vec2(y * 2.6 + sd * 5.0, tt * 0.55)) - 0.5) * turb * 0.7 * y;
	float x = UV.x - 0.5 - ln * y * y + (n - 0.5) * (0.26 + 0.2 * turb) * y + warp;
	float w = 0.36 * pow(max(1.0 - y / max(top, 0.01), 0.0), 0.55) * smoothstep(0.0, 0.12, y + 0.06);
	w *= 1.0 + turb * (1.1 * n2 - 0.4) * (0.35 + y);
	float d = abs(x) / max(w, 0.0001);
	float body = 1.0 - smoothstep(0.55, 1.0, d + (n2 - 0.5) * 0.3 * (1.0 + turb));
	body *= step(0.0001, w);
	// no alto, a coluna se solta em línguas e buracos (não termina lisa)
	float tongues = smoothstep(0.3, 0.62, n2 + (1.0 - y / max(top, 0.01)) * 0.95);
	body *= mix(1.0, tongues, turb);
	float temp = body * (1.05 - y / max(top, 0.01) * 0.75) * (0.7 + 0.5 * n) * (0.6 + 0.4 * pw);
	float a = clamp(body * (0.55 + 0.6 * n), 0.0, 1.0) * smoothstep(0.0, 0.25, pw);
	COLOR = fire_out(temp, a, 0.55);
}
