shader_type canvas_item;

// A clean plate under a dirty one. The grime picture has one pixel per scrubbed cell, and a
// little noise turns the soft steps between the cells into ragged smears.

uniform sampler2D dirty_tex : filter_linear, repeat_disable;
uniform sampler2D grime : filter_linear, repeat_disable;
uniform float grime_span = 0.6; // width of the scrubbed square, as a part of the plate

varying vec4 tint; // the plate goes dark with the room

void vertex() {
	tint = COLOR;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	float dirt = texture(grime, (UV - 0.5) / grime_span + 0.5).r;
	float ragged = 0.65 * noise(UV * 13.0) + 0.35 * noise(UV * 37.0);
	dirt = smoothstep(ragged * 0.75, ragged * 0.75 + 0.25, dirt);
	COLOR = mix(texture(TEXTURE, UV), texture(dirty_tex, UV), dirt) * tint;
}
