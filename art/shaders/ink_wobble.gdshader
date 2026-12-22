shader_type canvas_item;

uniform float wobble_speed : hint_range(0.0, 20.0) = 6.0;
uniform float wobble_amount : hint_range(0.0, 0.02) = 0.003;

void fragment() {
	float step_t = floor(TIME * wobble_speed);
	vec2 offset = vec2(
		sin(UV.y * 28.0 + step_t * 3.1) * wobble_amount,
		cos(UV.x * 24.0 + step_t * 2.7) * wobble_amount
	);
	COLOR = texture(TEXTURE, UV + offset) * COLOR;
}
