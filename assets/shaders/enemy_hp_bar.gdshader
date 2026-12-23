shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform float hp_ratio : hint_range(0.0, 1.0) = 1.0;

void vertex() {
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	float sz = length(MODEL_MATRIX[2].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(INV_VIEW_MATRIX[0].xyz * sx, 0.0),
		vec4(INV_VIEW_MATRIX[1].xyz * sy, 0.0),
		vec4(INV_VIEW_MATRIX[2].xyz * sz, 0.0),
		MODEL_MATRIX[3]
	);
}

void fragment() {
	bool is_border = UV.x < 0.025 || UV.x > 0.975 || UV.y < 0.16 || UV.y > 0.84;
	if (is_border) {
		ALBEDO = vec3(0.06, 0.04, 0.04);
	} else {
		float fill_x = (UV.x - 0.025) / 0.95;
		if (fill_x <= hp_ratio) {
			ALBEDO = mix(vec3(0.96, 0.14, 0.12), vec3(0.66, 0.04, 0.04), UV.y);
		} else {
			ALBEDO = vec3(0.16, 0.04, 0.04);
		}
	}
}
