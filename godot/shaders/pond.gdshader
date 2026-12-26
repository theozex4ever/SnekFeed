shader_type canvas_item;
// A little pond drawn on a plain quad: rim, depth, drifting caustics and ripples.

uniform vec4 water : source_color = vec4(0.62, 0.84, 0.97, 1.0);
uniform vec4 deep : source_color = vec4(0.42, 0.68, 0.90, 1.0);
uniform vec4 rim : source_color = vec4(0.90, 0.86, 0.78, 1.0);
uniform sampler2D noise : repeat_enable, filter_linear;
uniform float seed = 0.0;
global uniform float motion;
uniform vec2 ripple = vec2(0.0);  // centre in pond space
uniform float ripple_age = 9.0;

void fragment() {
	vec2 q = (UV * 2.0 - 1.0) * vec2(1.0, 1.0);
	float t = TIME * motion;
	float a = atan(q.y, q.x);
	float wobble = 0.03 * sin(a * 3.0 + seed) + 0.02 * sin(a * 5.0 + seed * 2.0);
	float r = length(q) + wobble;
	float aa = fwidth(r) * 1.2;
	float body = 1.0 - smoothstep(0.95 - aa, 0.95, r);
	float inner = 1.0 - smoothstep(0.85 - aa, 0.85, r);
	vec3 col = mix(rim.rgb * (0.82 + 0.25 * step(0.0, sin(a * 21.0 + seed))), rim.rgb, 0.65);
	vec3 w = mix(deep.rgb, water.rgb, smoothstep(0.1, 0.85, r + q.y * 0.25));
	float n = texture(noise, q * vec2(0.35, 0.6) + vec2(t * 0.02, seed)).r;
	float m = texture(noise, q * vec2(0.45, 0.8) - vec2(t * 0.025, seed * 0.3)).r;
	w += 0.3 * (1.0 - smoothstep(0.0, 0.035, abs(n - m)));
	float d = length((q - ripple) * vec2(1.0, 1.1));
	float ring = (1.0 - smoothstep(0.0, 0.05, abs(d - ripple_age * 0.45))) * (1.0 - smoothstep(0.0, 2.0, ripple_age));
	w += 0.35 * ring;
	w = mix(w, vec3(1.0), 0.5 * (1.0 - smoothstep(0.0, 0.24, length((q - vec2(-0.38, -0.42)) * vec2(1.0, 2.6)))));
	w *= 1.0 - 0.16 * smoothstep(0.66, 0.85, r) * step(q.y, 0.1);
	COLOR = vec4(mix(col, w, inner), body) * COLOR;
}
