shader_type canvas_item;
// A soft pastel rainbow on a quad twice as wide as high, standing on its lower edge.

vec3 hue(float h) {
	return clamp(abs(fract(h + vec3(0.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
}

void fragment() {
	vec2 q = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	float band = (length(q) - 0.70) / 0.24;  // 0 inside, 1 outside
	float alpha = smoothstep(0.0, 0.22, band) * (1.0 - smoothstep(0.78, 1.0, band)) * smoothstep(0.0, 0.45, q.y);
	float along = clamp((band - 0.12) / 0.76, 0.0, 1.0);  // the faded edges keep violet and red
	COLOR = vec4(mix(vec3(1.0), hue(0.8 - along * 0.8), 0.6), alpha * 0.6) * COLOR;
}
