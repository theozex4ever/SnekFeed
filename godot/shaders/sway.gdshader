shader_type canvas_item;
// Bends a sprite in the breeze: the base stays put, the top moves.

uniform float amount = 5.0;
uniform float speed = 1.5;
global uniform float motion;
varying float sway_phase;

void vertex() {
	sway_phase = MODEL_MATRIX[3].x * 0.013 + MODEL_MATRIX[3].y * 0.007;
	float h = pow(1.0 - UV.y, 1.5);
	float t = TIME * speed * motion;
	VERTEX.x += (sin(t + sway_phase) + 0.4 * sin(t * 2.3 + sway_phase * 3.0)) * amount * h;
}
