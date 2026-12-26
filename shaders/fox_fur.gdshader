shader_type spatial;

uniform vec3 base_color : source_color = vec3(0.92, 0.41, 0.14);
uniform vec3 fluff_color : source_color = vec3(0.98, 0.94, 0.85);
uniform vec3 dark_color : source_color = vec3(0.13, 0.10, 0.11);
uniform vec3 shadow_tint : source_color = vec3(0.58, 0.48, 0.54);
uniform vec3 rim_color : source_color = vec3(1.0, 0.94, 0.82);
uniform float rim_strength : hint_range(0.0, 1.0) = 0.34;
uniform float fur_roughness : hint_range(0.1, 1.0) = 0.86;
uniform bool use_vertex_color = false;
uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec3 coat = base_color;
	if (use_vertex_color) {
		float sum_w = max(COLOR.r + COLOR.g + COLOR.b, 0.001);
		vec3 w = COLOR.rgb / sum_w;
		coat = base_color * w.r + fluff_color * w.g + dark_color * w.b;
	}

	// Smooth velvet underside shading with zero harsh intersecting seams.
	float up = clamp(NORMAL.y * 0.5 + 0.5, 0.0, 1.0);
	float shade = smoothstep(0.06, 0.90, up);
	vec3 col = mix(coat * shadow_tint, coat * 1.05, shade);

	// Subtle stylized low-poly facet crispness blended softly over smooth velvet fur.
	vec3 flat_n = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
	if (dot(flat_n, NORMAL) < 0.0) {
		flat_n = -flat_n;
	}
	NORMAL = normalize(mix(NORMAL, flat_n, 0.32));

	float fresnel = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 3.0);
	ALBEDO = mix(col, vec3(1.0, 0.14, 0.10), hit_flash);
	ROUGHNESS = mix(0.95, fur_roughness, shade);
	SPECULAR = 0.16;
	EMISSION = rim_color * fresnel * rim_strength * shade + vec3(1.0, 0.10, 0.06) * hit_flash * 1.45;
}
