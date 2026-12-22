shader_type canvas_item;

uniform float grain_strength : hint_range(0.0, 0.35) = 0.08;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.42;
uniform float flicker_intensity : hint_range(0.0, 0.5) = 0.05;
uniform float sepia_mix : hint_range(0.0, 1.0) = 0.22;
uniform sampler2D SCREEN_TEXTURE : hint_screen_texture, filter_linear_mipmap;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec4 col = texture(SCREEN_TEXTURE, SCREEN_UV);

	// 1930s warm cream-sepia tone shift
	float luma = dot(col.rgb, vec3(0.299, 0.587, 0.114));
	vec3 sepia = vec3(luma * 1.06, luma * 0.96, luma * 0.78);
	col.rgb = mix(col.rgb, sepia, sepia_mix);

	// Animated film grain (12fps vintage cadence)
	float frame_time = floor(TIME * 12.0);
	float grain = (hash12(UV * 480.0 + vec2(frame_time * 17.3, frame_time * 9.1)) - 0.5) * grain_strength;
	col.rgb += vec3(grain);

	// Vintage projector bulb flicker
	float flicker = 1.0 - flicker_intensity * (0.5 + 0.5 * sin(TIME * 23.0) * cos(TIME * 11.3));
	col.rgb *= flicker;

	// Dark film vignette
	vec2 centered = UV - vec2(0.5);
	float dist = length(centered * vec2(1.15, 1.0));
	float vig = smoothstep(0.38, 0.95, dist) * vignette_strength;
	col.rgb *= (1.0 - vig);

	// Occasional vertical vintage film scratch
	float scratch_x = hash12(vec2(frame_time * 0.37, 2.0));
	float scratch = step(abs(UV.x - scratch_x), 0.0012) * step(0.72, hash12(vec2(frame_time, 5.0)));
	col.rgb = mix(col.rgb, vec3(0.12, 0.10, 0.08), scratch * 0.35);

	COLOR = vec4(clamp(col.rgb, 0.0, 1.0), 1.0);
}
