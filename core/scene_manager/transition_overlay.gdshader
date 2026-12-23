shader_type canvas_item;

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform bool use_pattern = false;
uniform bool invert_pattern = false;
uniform sampler2D pattern : filter_linear, repeat_disable;
uniform float softness : hint_range(0.001, 1.0) = 0.1;

void fragment() {
	float coverage = progress;
	if (use_pattern) {
		float order = texture(pattern, UV).r;
		if (invert_pattern) {
			order = 1.0 - order;
		}
		float edge = progress * (1.0 + softness);
		coverage = 1.0 - smoothstep(edge - softness, edge, order);
	}
	COLOR.a *= coverage;
}
