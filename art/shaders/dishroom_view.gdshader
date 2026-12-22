shader_type canvas_item;

// Shows the pre-rendered dishroom as if the player stands in it: the picture pans with
// the look direction, near props slide faster than the back wall, and the sides bend
// slightly like a wide lens. One quad and at most eight texture reads, so it is cheap on phones.

uniform sampler2D room_tex : filter_linear, repeat_disable;
uniform sampler2D room_dark_tex : filter_linear, repeat_disable;
uniform sampler2D shutter_tex : filter_linear, repeat_disable;
uniform sampler2D shutter_dark_tex : filter_linear, repeat_disable;
uniform sampler2D depth_tex : filter_linear, repeat_disable;

uniform vec4 hatch = vec4(0.4, 0.25, 0.6, 0.5); // x0, y0, x1, y1 in the picture
uniform float shutter : hint_range(0.0, 1.0) = 1.0; // 1 is closed
uniform float lamp : hint_range(0.0, 1.2) = 1.0;
uniform vec2 view_center = vec2(0.5);
uniform vec2 view_size = vec2(0.72, 0.94);
uniform float curve : hint_range(0.0, 0.4) = 0.12;
uniform vec2 eye_shift = vec2(0.0);
uniform float wall_depth = 0.224;
uniform vec2 rattle = vec2(0.0); // moves the shutter inside the hatch, in hatch sizes

vec2 to_picture(vec2 screen) {
	vec2 c = screen - 0.5;
	c.y *= 1.0 - curve * 4.0 * c.x * c.x;
	vec2 p = view_center + c * view_size;
	vec2 q = p;
	for (int i = 0; i < 4; i++) {
		q = p + eye_shift * (texture(depth_tex, q).r - wall_depth);
	}
	return q;
}

void fragment() {
	vec2 q = to_picture(UV);
	vec3 lit = texture(room_tex, q).rgb;
	vec3 dark = texture(room_dark_tex, q).rgb;

	vec2 h = (q - hatch.xy) / (hatch.zw - hatch.xy);
	if (h.x >= 0.0 && h.x <= 1.0 && h.y >= 0.0 && h.y <= 1.0) {
		float v = h.y + 1.0 - shutter + rattle.y;
		if (v <= 1.0) {
			lit = texture(shutter_tex, vec2(h.x + rattle.x, v)).rgb;
			dark = texture(shutter_dark_tex, vec2(h.x + rattle.x, v)).rgb;
		} else {
			// Shadow under the moving edge
			float s = smoothstep(0.0, 0.08, v - 1.0);
			lit *= mix(0.35, 1.0, s);
		}
	}

	vec3 col = mix(dark, lit, lamp);
	// Half a step of noise hides banding in the dark areas on 8 bit screens
	float n = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	COLOR = vec4(col + (n - 0.5) / 255.0, 1.0);
}
