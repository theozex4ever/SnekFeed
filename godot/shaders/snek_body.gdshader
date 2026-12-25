shader_type canvas_item;
// One instance per body sample, drawn tail to head. Every quad is a disc aligned with the
// body, so UV.x runs along Snek and UV.y across. That keeps patterns and light continuous.
// INSTANCE_CUSTOM: x = distance from the head in radii, y = 1 for outline discs,
// z = tailward angle / TAU, w = radius in pixels.

uniform vec4 body : source_color = vec4(0.63, 0.86, 0.7, 1.0);
uniform vec4 belly : source_color = vec4(0.9, 0.97, 0.88, 1.0);
uniform vec4 mark : source_color = vec4(0.46, 0.74, 0.58, 1.0);
uniform int pattern = 0;
uniform float shine = 0.0;  // 0..1 golden glow while hearts are blessed
uniform float clock = 0.0;

varying flat vec4 info;

void vertex() {
	info = INSTANCE_CUSTOM;
}

vec3 hue(float h) {
	return clamp(abs(fract(h + vec3(0.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5);
}

float heart(vec2 p) {
	p.x = abs(p.x);
	p.y = -p.y * 1.1 + 0.35;
	float a = atan(p.x, p.y) / PI;
	float d = (13.0 * a - 22.0 * a * a + 10.0 * a * a * a) / (6.0 - 5.0 * a);
	return smoothstep(0.08, -0.08, length(p) - d);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	float px = 1.0 / max(info.w, 1.0);
	float alpha = 1.0 - smoothstep(1.0 - 1.5 * px, 1.0, r);

	float along = info.x + q.x;
	vec3 col = body.rgb;
	float marks = 0.0;
	if (pattern == 0) {  // staggered spots
		float cell = floor(along / 1.9);
		vec2 c = vec2(fract(along / 1.9) - 0.5, q.y - (mod(cell, 2.0) * 2.0 - 1.0) * 0.42);
		marks = 1.0 - smoothstep(0.26, 0.32, length(c * vec2(1.9, 1.0)));
	} else if (pattern == 1) {  // soft bands
		marks = smoothstep(0.1, 0.3, sin(along * 1.9) - 0.25);
	} else if (pattern == 2) {  // a stripe down the back
		marks = 1.0 - smoothstep(0.16, 0.24, abs(q.y + 0.08 + sin(along * 1.6) * 0.1));
	} else if (pattern == 3) {  // hearts
		vec2 c = vec2(fract(along / 2.6) - 0.5, q.y);
		marks = heart(vec2(c.y * 1.9, -c.x * 4.6));
	} else if (pattern == 4) {  // rainbow
		col = mix(vec3(1.0), hue(along * 0.028 - clock * 0.05), 0.42);
	} else if (pattern == 5) {  // seeds
		vec2 g = vec2(along * 1.15, q.y * 2.1);
		g.x += 0.5 * mod(floor(g.y), 2.0);
		marks = 1.0 - smoothstep(0.12, 0.19, length((fract(g) - 0.5) * vec2(0.65, 1.0)));
	} else {  // galaxy
		col = mix(body.rgb, vec3(0.62, 0.45, 0.78), 0.5 + 0.5 * sin(along * 0.8 + q.y * 2.0));
		vec2 g = vec2(along * 1.7, q.y * 2.6);
		vec2 id = floor(g);
		float tw = 0.6 + 0.4 * sin(clock * 2.0 + hash(id) * 40.0);
		vec2 o = fract(g) - 0.5 - (vec2(hash(id + 3.0), hash(id + 7.0)) - 0.5) * 0.5;
		marks = step(0.45, hash(id)) * tw * (1.0 - smoothstep(0.04, 0.17, length(o)));
	}
	col = mix(col, mark.rgb, marks);

	// Light the cylinder from above and slightly left, whatever way this part is pointing.
	float a = info.z * TAU;
	vec2 across = vec2(-sin(a), cos(a));
	float lit = dot(across * q.y, normalize(vec2(-0.35, -1.0)));
	float height = sqrt(max(0.0, 1.0 - q.y * q.y));
	col = mix(col, belly.rgb, 0.62 * smoothstep(0.1, 0.75, lit) * smoothstep(0.0, 0.5, height));
	col *= 1.0 - 0.2 * smoothstep(0.15, 1.0, -lit);
	col += 0.32 * smoothstep(0.17, 0.0, abs(lit - 0.52)) * (0.75 + 0.25 * sin(along * 1.3));
	col = mix(col, vec3(1.0, 0.86, 0.45), shine * (0.25 + 0.2 * sin(along * 0.9 - clock * 6.0)));

	vec3 outline = body.rgb * 0.62;
	if (pattern == 4) {
		outline = col * 0.66;
	}
	COLOR = vec4(mix(col, outline, info.y), alpha) * COLOR;
}
