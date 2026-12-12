shader_type canvas_item;
render_mode unshaded;
uniform int stage;
uniform float width_px;
uniform float spacing;
uniform float ring;
uniform float progress;
uniform vec4 tint : source_color;
uniform vec3 disc = vec3(0.0);
varying vec2 local;
varying vec2 world;
void vertex() {
	local = VERTEX * 810.0;
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}
void fragment() {
	if (disc.z > 0.0 && distance(world, disc.xy) > disc.z) discard;
	vec2 p = floor(local * 0.5) * 2.0;
	vec2 a = abs(p);
	float d = min(a.x, a.y);
	if (stage == 0) d = min(a.y, abs(a.y - spacing));
	if (stage == 1) d = length(p - vec2(clamp(round(p.x / spacing), -1.0, 1.0) * spacing, 0.0));
	if (stage == 2) d = abs(length(p) - ring);
	if (d > width_px) discard;
	float edge = width_px - d;
	float stripe = mod(p.x + p.y - floor(progress * 24.0) * 2.0, 24.0);
	vec3 c = tint.rgb;
	float alpha = 0.65;
	if (progress < 0.0) {
		c = mix(vec3(1.0, 0.26, 0.12), vec3(1.0,0.89,0.45), step(18.0, stripe));
		alpha = edge < 4.0 ? 0.96 : (stripe < 6.0 ? 0.42 : 0.18);
		if (abs(d - width_px * (1.0 + progress)) < 2.0) alpha = 0.9;
	} else {
		float tick = floor(progress*24.0);

		bool spark = false;
		if (stage == 0) {
			// Lâminas de gelo e reflexos quebrados pela corrente.
			vec2 pane = mod(vec2(p.x + floor(p.y/16.0)*12.0 - tick*4.0, p.y), vec2(36.0,16.0));
			if (pane.x < 2.0 || pane.y < 2.0) c *= 0.72;
			spark = abs(mod(pane.x + pane.y,36.0)-12.0)<2.0 && pane.y<10.0;
		} else if (stage == 1) {
			// Fissuras radiais e anel de impacto.
			vec2 q = p - vec2(clamp(round(p.x/spacing),-1.0,1.0)*spacing,0.0);
			float spoke = atan(q.y,q.x+0.01)*1.59 + floor(d/8.0)*0.47;
			c *= fract(spoke) < 0.16 ? 0.3 : 0.78;
			spark = abs(d-progress*width_px)<4.0;
		} else if (stage == 2) {
			float h = atan(p.y,p.x+0.01)*1.91+tick*0.085;
			c *= 0.58 + floor(fract(h)*4.0)*0.12;
			spark = abs(length(p)-ring) < 10.0 && abs(fract(h)-0.5)<0.08;
		} else {
			float crest = sin(floor((p.x+p.y)/10.0)*53.0 + tick) * 13.0;
			if (stripe<6.0) c *= 0.75;
			spark = abs(d-abs(crest))<4.0;
		}
		if (edge < 4.0 || spark) c = vec3(1.0);
		alpha += 0.25 * (1.0-progress);
	}
	COLOR = vec4(c, alpha);
}
