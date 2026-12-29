shader_type canvas_item;
// The lawn: soft dapples plus slow cloud shadows. UV covers the whole garden.

uniform vec4 grass : source_color = vec4(0.795, 0.925, 0.815, 1.0);
uniform vec4 shade : source_color = vec4(0.636, 0.855, 0.733, 1.0);
uniform vec4 light : source_color = vec4(0.919, 0.971, 0.796, 1.0);
uniform vec2 size = vec2(1280.0, 720.0);
uniform vec2 origin = vec2(0.0);  // garden position of the top left corner
uniform float wet = 0.0;  // 0..1 through a shower
uniform sampler2D noise : repeat_enable, filter_linear;
global uniform float motion;

void fragment() {
	vec2 p = origin + UV * size;
	float big = texture(noise, p / 1100.0).r;
	float mid = texture(noise, p / 430.0 + 0.37).r;
	float fine = texture(noise, p / 90.0 + 0.11).r;
	vec3 col = mix(grass.rgb, shade.rgb, smoothstep(0.35, 0.8, big));
	col = mix(col, light.rgb, smoothstep(0.45, 0.9, mid) * 0.8);
	// A warm clearing framed by cooler grass around the edges.
	vec2 border = abs(2.0 * UV - 1.0);
	float canopy = smoothstep(0.68, 1.25, max(border.x, border.y) + 0.24 * (mid - 0.5));
	col *= mix(vec3(1.0), vec3(0.82, 0.93, 0.93), canopy);
	col *= 0.985 + 0.03 * fine;
	float cloud = texture(noise, p / 1500.0 + vec2(TIME * 0.006, TIME * 0.0025) * motion).r;
	col *= mix(vec3(1.0), vec3(0.93, 0.965, 0.97), smoothstep(0.42, 0.72, cloud));
	// Puddles gather in the low spots, with a bright edge and a slow shimmer.
	float low = texture(noise, p / 620.0 + 0.71).r + 0.05 * (fine - 0.5);
	float edge = 0.86 - 0.22 * wet;
	float puddle = smoothstep(edge, edge + 0.015, low);
	float shimmer = texture(noise, p / vec2(260.0, 120.0) + vec2(TIME * 0.02, 0.0) * motion).r;
	col = mix(col, col * vec3(0.90, 0.95, 0.97), wet);
	col = mix(col, vec3(0.70, 0.87, 0.96) + 0.16 * smoothstep(0.5, 0.75, shimmer), puddle * 0.75 * smoothstep(0.0, 0.3, wet));
	COLOR = vec4(col, 1.0) * COLOR;
}
