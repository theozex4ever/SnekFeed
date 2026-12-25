shader_type canvas_item;
// The lawn: soft dapples plus slow cloud shadows. UV covers the whole garden.

uniform vec4 grass : source_color = vec4(0.795, 0.925, 0.815, 1.0);
uniform vec4 shade : source_color = vec4(0.725, 0.892, 0.775, 1.0);
uniform vec4 light : source_color = vec4(0.875, 0.965, 0.845, 1.0);
uniform vec2 size = vec2(1280.0, 720.0);
uniform sampler2D noise : repeat_enable, filter_linear;
global uniform float motion;

void fragment() {
	vec2 p = UV * size;
	float big = texture(noise, p / 1100.0).r;
	float mid = texture(noise, p / 430.0 + 0.37).r;
	float fine = texture(noise, p / 90.0 + 0.11).r;
	vec3 col = mix(grass.rgb, shade.rgb, smoothstep(0.35, 0.8, big));
	col = mix(col, light.rgb, smoothstep(0.45, 0.9, mid) * 0.8);
	col *= 0.985 + 0.03 * fine;
	float cloud = texture(noise, p / 1500.0 + vec2(TIME * 0.006, TIME * 0.0025) * motion).r;
	col *= mix(vec3(1.0), vec3(0.93, 0.965, 0.97), smoothstep(0.42, 0.72, cloud));
	COLOR = vec4(col, 1.0) * COLOR;
}
