// Peças comuns dos desenhos Psíquicos (plano golpes-psiquico-veneno, T3): paleta própria (não é a
// do web; pedido do dono: desenho novo, pixel art animado), hash e a estrela de 4 pontas.
// Usado por fx_psychic.gdshader e shot_blob.gdshader.

const float PS_PX = 2.0;
const vec3 PS0 = vec3(0.165, 0.039, 0.227); // #2a0a3a contorno
const vec3 PS1 = vec3(0.420, 0.122, 0.478); // #6b1f7a
const vec3 PS2 = vec3(0.722, 0.227, 0.659); // #b83aa8
const vec3 PS3 = vec3(0.941, 0.459, 0.784); // #f075c8
const vec3 PS4 = vec3(1.0, 0.769, 0.925);   // #ffc4ec
const vec3 PS5 = vec3(1.0, 0.957, 0.992);   // #fff4fd
const vec3 PSC = vec3(0.561, 0.910, 1.0);   // #8fe8ff brilho ciano da mente

float ps_hash(float a, float b, float c) {
	return fract(sin(a * 12.9898 + b * 78.233 + c * 37.719) * 43758.5453);
}

// 0 = contorno, 1..5 = do escuro ao claro, 6 = ciano.
vec3 ps_col(int r) {
	if (r <= 0) return PS0;
	if (r == 1) return PS1;
	if (r == 2) return PS2;
	if (r == 3) return PS3;
	if (r == 4) return PS4;
	if (r == 5) return PS5;
	return PSC;
}

// Ruído de valor em grade (suave, barato): névoa e brumas.
float ps_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = ps_hash(i.x, i.y, 1.0);
	float b = ps_hash(i.x + 1.0, i.y, 1.0);
	float c = ps_hash(i.x, i.y + 1.0, 1.0);
	float d = ps_hash(i.x + 1.0, i.y + 1.0, 1.0);
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

// Estrela de 4 pontas (brilho): 2 = miolo, 1 = braço, 0 = fora. `r` = tamanho do braço em px.
int ps_star(vec2 d, float r) {
	vec2 a = abs(d);
	if (a.x < 1.5 && a.y < 1.5) return 2;
	if ((a.x < 1.0 && a.y < r) || (a.y < 1.0 && a.x < r)) return 1;
	return 0;
}
