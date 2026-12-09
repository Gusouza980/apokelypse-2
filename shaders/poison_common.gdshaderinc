// Peças comuns dos desenhos de Veneno (plano golpes-psiquico-veneno, T4): paleta própria (pedido do
// dono: desenho novo, pixel art animado), roxo do lodo com verde do ácido. Usado por
// fx_poison.gdshader e shot_blob.gdshader.

const float PO_PX = 2.0;
const vec3 PO0 = vec3(0.110, 0.039, 0.141); // #1c0a24 contorno
const vec3 PO1 = vec3(0.290, 0.102, 0.369); // #4a1a5e
const vec3 PO2 = vec3(0.490, 0.184, 0.604); // #7d2f9a
const vec3 PO3 = vec3(0.706, 0.361, 0.839); // #b45cd6
const vec3 PO4 = vec3(0.890, 0.659, 0.961); // #e3a8f5
const vec3 POG = vec3(0.608, 0.890, 0.227); // #9be33a ácido
const vec3 POG2 = vec3(0.847, 1.0, 0.478);  // #d8ff7a brilho do ácido
const vec3 POG0 = vec3(0.180, 0.341, 0.071); // #2e5712 contorno do ácido

float po_hash(float a, float b, float c) {
	return fract(sin(a * 12.9898 + b * 78.233 + c * 37.719) * 43758.5453);
}

// 0 = contorno, 1..4 roxo do escuro ao claro, 5 = branco-lilás, 6 ácido, 7 brilho do ácido,
// 8 contorno do ácido.
vec3 po_col(int r) {
	if (r <= 0) return PO0;
	if (r == 1) return PO1;
	if (r == 2) return PO2;
	if (r == 3) return PO3;
	if (r == 4) return PO4;
	if (r == 5) return vec3(0.98, 0.92, 1.0);
	if (r == 6) return POG;
	if (r == 7) return POG2;
	return POG0;
}

float po_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = po_hash(i.x, i.y, 3.0);
	float b = po_hash(i.x + 1.0, i.y, 3.0);
	float c = po_hash(i.x, i.y + 1.0, 3.0);
	float d = po_hash(i.x + 1.0, i.y + 1.0, 3.0);
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

// Bolha com contorno e brilho: -1 fora, 0 contorno, 4 corpo claro, 5 brilho. `r` em px.
int po_bubble(vec2 d, float r) {
	float l = length(d);
	if (l > r) return -1;
	if (l > r - 1.5) return 0;
	if (length(d - vec2(-r * 0.35, -r * 0.35)) < max(r * 0.3, 1.0)) return 5;
	return 3;
}
