shader_type spatial;

uniform vec3 shadow_color : source_color = vec3(0.14, 0.30, 0.14);
uniform vec3 base_color : source_color = vec3(0.27, 0.56, 0.22);
uniform vec3 sun_color : source_color = vec3(0.46, 0.74, 0.28);
uniform float wind_strength : hint_range(0.0, 0.35) = 0.055;
uniform float wind_speed : hint_range(0.0, 4.0) = 1.25;
uniform float translucency : hint_range(0.0, 1.0) = 0.32;

varying float v_local_y;
varying vec3 v_world_normal;

void vertex() {
	v_local_y = VERTEX.y;
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);

	// Gentle living breeze swaying upper facets softly.
	float sway = sin(world_pos.x * 0.28 + world_pos.z * 0.22 + TIME * wind_speed) * wind_strength;
	float height_weight = clamp((VERTEX.y + 1.0) * 0.5, 0.0, 1.0);
	VERTEX.x += sway * height_weight;
	VERTEX.z += sway * 0.65 * height_weight;
}

void fragment() {
	// Blend from deep cool underside shadow to bright sunlit crown.
	float up = clamp(v_world_normal.y * 0.5 + 0.5, 0.0, 1.0);
	float local_h = clamp((v_local_y + 1.1) * 0.45, 0.0, 1.0);
	float shade = clamp(up * 0.62 + local_h * 0.38, 0.0, 1.0);

	vec3 col = shade < 0.5
		? mix(shadow_color, base_color, shade * 2.0)
		: mix(base_color, sun_color, (shade - 0.5) * 2.0);

	// Stylized low-poly flat facet shading on every foliage puff cluster!
	vec3 flat_n = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
	if (dot(flat_n, NORMAL) < 0.0) {
		flat_n = -flat_n;
	}
	NORMAL = normalize(mix(NORMAL, flat_n, 0.82));

	ALBEDO = col;
	ROUGHNESS = mix(0.90, 0.72, shade);
	SPECULAR = 0.20;
	BACKLIGHT = sun_color * translucency * shade;
}
