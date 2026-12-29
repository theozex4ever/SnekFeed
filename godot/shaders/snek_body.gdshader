shader_type canvas_item;
// One instance per body sample, drawn tail to head. Every quad is a disc aligned with the
// body, so UV.x runs along Snek and UV.y across. That keeps patterns and light continuous.
// INSTANCE_CUSTOM: x = distance from the head in radii, y = 1 for outline discs,
// z = tailward angle / TAU, w = radius in pixels.
//
// With `cell` set, Snek is pixel art: quads arrive unrotated and snapped to a grid of that
// size, so every overlapping disc agrees on where the pixels are.

uniform vec4 body : source_color = vec4(0.63, 0.86, 0.7, 1.0);
uniform vec4 light : source_color = vec4(0.8, 0.95, 0.85, 1.0);
uniform vec4 dark : source_color = vec4(0.5, 0.74, 0.6, 1.0);
uniform vec4 belly : source_color = vec4(0.9, 0.97, 0.88, 1.0);
uniform vec4 mark : source_color = vec4(0.46, 0.74, 0.58, 1.0);
uniform vec4 mark2 : source_color = vec4(0.46, 0.74, 0.58, 1.0);
uniform vec4 rim : source_color = vec4(0.32, 0.6, 0.44, 1.0);
uniform int pattern = 0;
uniform float cell = 0.0;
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
	return 1.0 - smoothstep(-0.08, 0.08, length(p) - d);
}

// Round marks at random places, `keep` of the cells filled. Returns the mark and its hash.
vec2 dots(vec2 g, float keep, float size) {
	vec2 id = floor(g);
	vec2 o = fract(g) - 0.5 - (vec2(hash(id + 3.0), hash(id + 7.0)) - 0.5) * 0.45;
	return vec2(step(1.0 - keep, hash(id)) * (1.0 - smoothstep(size * 0.75, size, length(o))), hash(id + 11.0));
}

// Overlapping fish scales in staggered rows: 0 at the root of a scale, about 1 at its rim.
float scallop(vec2 g) {
	g.y += 0.5 * mod(floor(g.x), 2.0);
	vec2 f = vec2(fract(g.x), fract(g.y) - 0.5);
	return f.x + f.y * f.y * 2.4;
}

void fragment() {
	float a = info.z * TAU;
	vec2 along_dir = vec2(cos(a), sin(a));
	vec2 across_dir = vec2(-along_dir.y, along_dir.x);
	vec2 q = UV * 2.0 - 1.0;
	float alpha;
	if (cell > 0.0) {
		float n = max(1.0, round(2.0 * info.w / cell));
		vec2 s = (floor(UV * n) + 0.5) / n * 2.0 - 1.0;
		alpha = step(length(s), 1.0);
		q = vec2(dot(s, along_dir), dot(s, across_dir));
	} else {
		alpha = 1.0 - smoothstep(1.0 - 1.5 / max(info.w, 1.0), 1.0, length(q));
	}

	float along = info.x + q.x;
	vec3 col = body.rgb;
	vec4 paint = vec4(mark.rgb, 0.0);
	if (pattern == 0) {  // big and little freckles
		vec2 d = dots(vec2(along * 0.62, q.y * 1.15 + 0.5), 0.8, 0.27);
		paint.a = d.x * 0.85;
	} else if (pattern == 1) {  // soft bands
		paint.a = smoothstep(0.1, 0.3, sin(along * 1.7) - 0.25);
	} else if (pattern == 2) {  // a wavy stripe down the back
		paint.a = 1.0 - smoothstep(0.2, 0.28, abs(q.y + sin(along * 1.4) * 0.12));
	} else if (pattern == 3) {  // hearts
		vec2 c = vec2(fract(along / 2.6) - 0.5, q.y);
		paint.a = heart(vec2(c.y * 1.7, -c.x * 4.2));
	} else if (pattern == 4) {  // rainbow
		col = mix(vec3(1.0), hue(along * 0.028 - clock * 0.05), 0.36);
	} else if (pattern == 5) {  // seeds
		vec2 g = vec2(along * 0.95, q.y * 1.7);
		g.x += 0.5 * mod(floor(g.y), 2.0);
		paint.a = 1.0 - smoothstep(0.13, 0.19, length((fract(g) - 0.5) * vec2(0.6, 1.0)));
	} else if (pattern == 6) {  // galaxy
		col = mix(body.rgb, mark2.rgb, 0.5 + 0.5 * sin(along * 0.7 + q.y * 2.0));
		vec2 d = dots(vec2(along * 1.5, q.y * 2.2), 0.55, 0.19);
		paint.a = d.x * (0.6 + 0.4 * sin(clock * 2.0 + d.y * 40.0));
	} else if (pattern == 7) {  // milk foam and tapioca pearls
		float foam = q.y * sign(-across_dir.y + 0.001);
		col = mix(col, belly.rgb, smoothstep(0.32, 0.42, foam + sin(along * 1.9) * 0.1));
		paint.a = dots(vec2(along * 1.15, q.y * 1.5 + 0.5), 0.5, 0.3).x;
	} else if (pattern == 8) {  // calico patches
		float n = sin(along * 0.55) + 0.7 * sin(along * 0.93 + q.y * 1.6 + 1.3) + 0.35 * sin(q.y * 3.0 - along * 1.7);
		paint = n > 0.0 ? vec4(mark.rgb, smoothstep(0.55, 0.66, n)) : vec4(mark2.rgb, smoothstep(0.7, 0.81, -n));
	} else if (pattern == 9) {  // little scales with golden tips
		float edge = scallop(vec2(along * 1.25, q.y * 1.9 + 0.5));
		paint.a = smoothstep(0.5, 0.62, edge) * (1.0 - smoothstep(0.78, 0.9, edge)) * 0.8;
	} else if (pattern == 10) {  // moonlit mist
		col = mix(col, mark.rgb, 0.5 + 0.5 * sin(along * 0.5 - clock * 0.8 + q.y));
	} else if (pattern == 11) {  // clouds
		float n = sin(along * 0.8) * 0.5 + sin(along * 2.1 + 1.0) * 0.28 + sin(along * 3.7) * 0.12;
		paint.a = smoothstep(0.02, 0.2, n - abs(q.y) * 0.7 + 0.14) * 0.9;
	} else if (pattern == 12) {  // checks, for the arcade
		paint.a = step(0.0, sin(along * 2.0) * sin(q.y * 5.0));
	} else if (pattern == 13) {  // golden scales under a mane of flames
		float edge = scallop(vec2(along * 1.15, q.y * 2.0 + 0.5));
		col = mix(col, dark.rgb, 0.35 * smoothstep(-0.2, 1.0, sin(along * 0.42)));
		col = mix(col, mark2.rgb, 0.75 * smoothstep(0.45, 0.62, edge) * (1.0 - smoothstep(0.74, 0.86, edge)));
		col = mix(col, dark.rgb, 0.6 * smoothstep(0.8, 0.95, edge));
		float lick = fract(along * 0.62);
		float mane = mix(0.40, 0.07, pow(lick, 0.7)) - abs(q.y + sin(along * 1.9) * 0.05);
		paint.a = smoothstep(0.0, 0.05, mane);
		paint.rgb = mix(mark.rgb, vec3(1.0, 0.76, 0.32), smoothstep(0.09, 0.15, mane));
	} else {  // mother of pearl scales
		float edge = scallop(vec2(along * 1.05, q.y * 1.8 + 0.5));
		float drift = along * 0.24 - clock * 0.35 + q.y * 0.9;
		col = mix(body.rgb, mark.rgb, 0.5 + 0.5 * sin(drift));
		col = mix(col, mark2.rgb, 0.7 * smoothstep(0.35, 1.0, sin(drift * 0.7 + 2.0)));
		col *= mix(1.0, 0.86, smoothstep(0.55, 1.0, edge));
		col = mix(col, vec3(1.0), 0.8 * smoothstep(0.5, 0.66, edge) * (1.0 - smoothstep(0.74, 0.86, edge)));
	}
	col = mix(col, paint.rgb, paint.a);

	// Light the cylinder from above and slightly left, whatever way this part is pointing.
	float lit = dot(across_dir * q.y, normalize(vec2(-0.35, -1.0)));
	if (cell > 0.0) {
		if (lit > 0.42) {
			col = mix(col, light.rgb, 0.8);
		} else if (lit < -0.42) {
			col = mix(col, dark.rgb, 0.8);
		}
	} else {
		col = mix(col, light.rgb, 0.62 * smoothstep(-0.15, 0.7, lit) * (1.0 - 0.6 * paint.a));
		col = mix(col, belly.rgb, 0.7 * (1.0 - smoothstep(-0.62, -0.38, lit)));
		col = mix(col, dark.rgb, 0.67 * (1.0 - smoothstep(-1.0, -0.52, lit)));
		// Soft edge shading also rounds sections facing straight into the light.
		col *= 1.0 - 0.095 * smoothstep(0.62, 0.98, abs(q.y));
		col += 0.13 * (1.0 - smoothstep(0.0, 0.24, abs(lit - 0.56)));
	}
	if (pattern >= 13) {  // a glint runs down the body of a gift skin
		col += 0.34 * pow(max(0.0, sin(along * 0.16 - clock * 1.5)), 24.0) * (0.4 + 0.6 * smoothstep(-0.4, 0.6, lit));
	}
	col = mix(col, vec3(1.0, 0.86, 0.45), shine * (0.25 + 0.2 * sin(along * 0.9 - clock * 6.0)));

	vec3 outline = rim.rgb;
	if (pattern == 4) {
		outline = mix(col * 0.72, rim.rgb, 0.35);
	}
	COLOR = vec4(mix(col, outline, info.y), alpha) * COLOR;
}
