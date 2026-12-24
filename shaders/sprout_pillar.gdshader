shader_type canvas_item;
// Pilar da Torre Sprout: a folha é reta e o tronco verga em passos de 1 px de arte. `bend`: px de arte no topo. `crack`: 0 a 1, a
// rachadura que sobe pelo tronco na virada; `ghost`: a luz dela passa a fogo-fátuo.
uniform float bend = 0.0;
uniform float crack = 0.0;
uniform float ghost = 0.0;
const vec2 ART = vec2(144.0, 101.0);

void fragment() {
	vec2 p = floor(UV * ART);
	float up = (100.0 - p.y) / 100.0;
	vec2 q = vec2(p.x - floor(bend * pow(max(up, 0.0), 1.6) + 0.5), p.y);
	vec4 c = q.x < 0.0 || q.x >= ART.x ? vec4(0.0) : texelFetch(TEXTURE, ivec2(q), 0);
	if (crack > 0.0 && up < crack && c.a > 0.5) {
		float zig = 72.0 + floor(abs(fract(q.y / 15.0) - 0.5) * 17.0) - 4.0 + floor(sin(q.y * 0.9) * 1.6);
		float w = 3.0 - up * 2.0;
		float d = abs(q.x - zig);
		float twig = abs(q.x - zig - mod(100.0 - q.y, 15.0)) + step(0.5, mod(floor(q.y / 15.0), 2.0)) * 99.0;
		if (d <= w) c.rgb = mix(vec3(0.06, 0.03, 0.04), vec3(0.62, 0.52, 1.0) * (0.75 + 0.25 * sin(floor(TIME * 8.0) + q.y)), ghost * step(d, w - 1.0));
		else if (d <= w + 1.0) c.rgb = vec3(0.86, 0.62, 0.36);
		else if (twig < 1.0) c.rgb = vec3(0.06, 0.03, 0.04);
	}
	c.rgb *= mix(vec3(1.0), vec3(0.70, 0.72, 1.0), ghost);
	COLOR = vec4(c.rgb, step(0.5, c.a));
}
