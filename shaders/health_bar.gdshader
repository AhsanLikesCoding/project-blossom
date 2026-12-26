shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled;

uniform float health_ratio : hint_range(0.0, 1.0) = 1.0;
uniform float fade_alpha : hint_range(0.0, 1.0) = 1.0;
uniform vec3 full_color : source_color = vec3(0.18, 0.88, 0.28);
uniform vec3 mid_color : source_color = vec3(0.98, 0.82, 0.16);
uniform vec3 empty_color : source_color = vec3(0.95, 0.16, 0.16);
uniform vec3 bg_color : source_color = vec3(0.09, 0.08, 0.10);
uniform vec3 border_color : source_color = vec3(0.04, 0.03, 0.05);

void vertex() {
	// True camera-facing billboard keeping exact screen-aligned left-to-right fill.
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(normalize(INV_VIEW_MATRIX[0].xyz), 0.0),
		vec4(normalize(INV_VIEW_MATRIX[1].xyz), 0.0),
		vec4(normalize(INV_VIEW_MATRIX[2].xyz), 0.0),
		MODEL_MATRIX[3]
	);
}

void fragment() {
	float bx = 0.035;
	float by = 0.16;
	bool is_border = (UV.x < bx || UV.x > 1.0 - bx || UV.y < by || UV.y > 1.0 - by);

	if (is_border) {
		ALBEDO = border_color;
		ALPHA = 0.92 * fade_alpha;
	} else {
		float inner_x = (UV.x - bx) / (1.0 - 2.0 * bx);
		if (inner_x <= health_ratio) {
			vec3 bar_col = health_ratio > 0.5
				? mix(mid_color, full_color, (health_ratio - 0.5) * 2.0)
				: mix(empty_color, mid_color, health_ratio * 2.0);
			ALBEDO = bar_col;
			ALPHA = 0.96 * fade_alpha;
		} else {
			ALBEDO = bg_color;
			ALPHA = 0.78 * fade_alpha;
		}
	}
}
