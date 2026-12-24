// Madeira da Torre Sprout, comum ao salão (terrain_sprout.gdshaderinc) e à arena do Ancião Li (sprout_floor.gdshader): a tábua, as
// folhas soltas e a reação do piso à inclinação. Quem inclui declara `f_moss` (cedro, 5 tons) e traz sc_hash, sc_noise e sc_fbm.
// `tower_warn` (rumo e força do aviso) faz o pó saltar das frestas; `tower_tilt` risca o chão no rumo da queda; `tower_slide` (px
// já escorridos) leva o que está solto.

uniform vec3 tower_warn = vec3(0.0);
uniform vec2 tower_tilt = vec2(0.0);
uniform vec2 tower_slide = vec2(0.0);

const vec3 SP_INK = vec3(0.050, 0.032, 0.036);
const vec3 SP_PAPER[3] = vec3[3](vec3(0.560, 0.420, 0.270), vec3(0.780, 0.640, 0.430), vec3(0.910, 0.810, 0.600));
const vec3 SP_GREEN[3] = vec3[3](vec3(0.085, 0.165, 0.095), vec3(0.150, 0.300, 0.130), vec3(0.330, 0.520, 0.210));

// Tábua: `l` dentro dela (x ao longo), `size`, `key` sorteada, `g` posição do veio.
vec3 sp_plank(ivec2 ap, vec2 l, vec2 size, float key, vec2 g) {
	float worn = sc_fbm(vec2(ap) / vec2(70.0, 52.0), 2001);
	int tone = key < 0.22 ? 1 : (key < 0.80 ? 2 : 3);
	float grain = sc_noise(vec2(g.x / 19.0, g.y / 1.7 + key * 90.0), 2002);
	if (grain > 0.70) tone -= 1;
	else if (grain < 0.16) tone += 1;
	vec3 col = f_moss[clamp(tone, 0, 4)];
	// Nó da madeira.
	if (key > 0.45 && key < 0.62) {
		vec2 k = (l - size * vec2(key * 1.3 - 0.35, 0.5)) / vec2(5.0, 2.6);
		float r = length(k);
		if (r < 1.0) col = f_moss[r < 0.5 ? 0 : 1];
	}
	if (worn > 0.56) col = mix(col, f_moss[3], (worn - 0.56) * 1.6);
	vec2 e = size - l;
	if (e.y < 1.0 || e.x < 1.0) return SP_INK * 1.5;
	if (l.y < 1.0) col = mix(col, f_moss[4], 0.42);
	else if (e.y < 2.0) col *= 0.78;
	if ((abs(l.x - 3.5) < 0.6 || abs(e.x - 3.5) < 0.6) && (abs(l.y - 3.5) < 0.6 || abs(e.y - 4.5) < 0.6)) col = SP_INK * 2.0;
	return col;
}

// Folhas e papéis soltos: a camada inteira corre com o piso.
vec3 sp_litter(ivec2 ap, vec3 col) {
	vec2 p = vec2(ap) - floor(tower_slide * 0.5);
	ivec2 c = ivec2(floor(p / 22.0));
	float key = sc_hash(c, 2030);
	if (key > 0.36) return col;
	vec2 l = floor(p - vec2(c) * 22.0 - vec2(3.0 + sc_hash(c, 2031) * 14.0, 3.0 + sc_hash(c, 2032) * 14.0));
	if (key < 0.07) { // tira de papel
		if (l.x >= 0.0 && l.x < 3.0 && l.y >= 0.0 && l.y < 5.0) return SP_PAPER[l.x < 1.0 ? 2 : 1];
		if (l.x >= 1.0 && l.x < 4.0 && l.y == 5.0) return col * 0.6;
	} else {
		bool flip = key > 0.2;
		vec2 q = flip ? l : l.yx;
		if (abs(q.x) + abs(q.y) * 2.0 < 3.0) return l.y < 0.0 ? SP_GREEN[2] : SP_GREEN[1];
		if (abs(q.x - 1.0) + abs(q.y - 1.0) * 2.0 < 3.0) return col * 0.66;
	}
	return col;
}

vec3 sp_react(ivec2 ap, vec3 col, float b, float t) {
	vec2 p = vec2(ap);
	// Aviso: o pó salta das frestas em lufadas, e uma onda de claridade corre o assoalho no rumo da queda.
	if (tower_warn.z > 0.0) {
		float run = dot(p, tower_warn.xy) - floor(t * 12.0) * 9.0;
		float wave = fract(run / 78.0);
		if (wave > 0.80 && b < (wave - 0.80) * 4.0 * tower_warn.z) col = mix(col, vec3(1.0, 0.88, 0.62), 0.55);
		ivec2 c = ap >> 1;
		if (sc_hash(c + ivec2(int(floor(t * 12.0)) * 7, 0), 2041) < 0.035 * tower_warn.z * step(0.5, sc_noise(p / 18.0, 2042) + 0.12)) col = vec3(0.90, 0.78, 0.58);
	}
	// Queda: riscos compridos no rumo da inclinação e o lado de cima clareado.
	float lean = length(tower_tilt);
	if (lean > 0.05) {
		vec2 dir = tower_tilt / lean;
		float across = floor(dot(p, vec2(-dir.y, dir.x)) / 1.6);
		float along = dot(p, dir) - tower_slide.x * dir.x - tower_slide.y * dir.y;
		float lane = sc_hash(ivec2(int(across), 7), 2043);
		if (lane < 0.16 && fract(along / 96.0 + lane * 9.0) < 0.24 * lean) col = mix(col, vec3(0.98, 0.86, 0.64), 0.34);
	}
	return col;
}
