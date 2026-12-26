shader_type sky;

uniform vec3 sky_top_color : source_color = vec3(0.18, 0.50, 0.90);
uniform vec3 sky_mid_color : source_color = vec3(0.46, 0.76, 0.98);
uniform vec3 sky_horizon_color : source_color = vec3(0.84, 0.94, 1.0);
uniform vec3 ground_color : source_color = vec3(0.46, 0.58, 0.44);
uniform vec3 sun_color : source_color = vec3(1.0, 0.97, 0.88);
uniform vec3 cloud_lit_color : source_color = vec3(1.0, 1.0, 1.0);
uniform vec3 cloud_shadow_color : source_color = vec3(0.66, 0.77, 0.90);

uniform float cloud_coverage : hint_range(0.0, 1.0) = 0.52;
uniform float cloud_softness : hint_range(0.05, 0.6) = 0.24;
uniform float cloud_scale : hint_range(0.5, 6.0) = 2.1;
uniform float cloud_speed : hint_range(0.0, 0.1) = 0.014;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	mat2 rot = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	for (int i = 0; i < 6; i++) {
		v += amp * noise(p);
		p = rot * p * 2.04;
		amp *= 0.5;
	}
	return v;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float h = clamp(dir.y, 0.0, 1.0);

	// Crisp charming noon sky gradient.
	vec3 sky_col = mix(sky_horizon_color, sky_mid_color, pow(h, 0.45));
	sky_col = mix(sky_col, sky_top_color, pow(h, 1.25));

	// Soft ground bounce below horizon.
	vec3 col = dir.y < 0.0 ? mix(sky_horizon_color * 0.92, ground_color, clamp(-dir.y * 4.0, 0.0, 1.0)) : sky_col;

	// Sun disc and warm airy halo.
	vec3 sun_dir = LIGHT0_ENABLED ? normalize(LIGHT0_DIRECTION) : normalize(vec3(0.32, 0.72, 0.61));
	float sun_dot = max(dot(dir, sun_dir), 0.0);
	float halo = pow(sun_dot, 10.0) * 0.28 + pow(sun_dot, 64.0) * 0.35;
	float disc = smoothstep(0.9985, 0.9994, sun_dot);
	col += sun_color * (halo + disc * 1.35) * smoothstep(-0.05, 0.08, dir.y);

	// Layered photorealistic drifting clouds.
	if (dir.y > 0.02) {
		float plane_t = 1.0 / (dir.y + 0.14);
		vec2 uv = dir.xz * plane_t * cloud_scale;
		vec2 drift = vec2(TIME * cloud_speed, TIME * cloud_speed * 0.35);

		// Domain-warped FBM for billowy cumulus shapes.
		float warp = fbm(uv * 0.55 + drift * 0.5);
		float n_main = fbm(uv + drift + vec2(warp * 0.75, -warp * 0.45));
		float n_detail = fbm(uv * 2.2 + drift * 1.35);
		float density = n_main * 0.8 + n_detail * 0.2;

		float thresh = 1.0 - cloud_coverage;
		float cloud_alpha = smoothstep(thresh, thresh + cloud_softness, density);

		// Sample offset toward sun for realistic self-shadowing / lit tops.
		vec2 sun_offset = normalize(sun_dir.xz + vec2(0.0001)) * 0.16;
		float n_lit = fbm(uv + drift + sun_offset + vec2(warp * 0.75, -warp * 0.45));
		float light_term = clamp((density - n_lit) * 2.4 + 0.62, 0.0, 1.0);
		float silver_lining = pow(sun_dot, 8.0) * (1.0 - cloud_alpha) * 0.35;

		vec3 cloud_col = mix(cloud_shadow_color, cloud_lit_color, light_term);
		cloud_col += sun_color * (pow(sun_dot, 6.0) * 0.18 + silver_lining);

		// Smoothly fade clouds near the horizon into the bright noon mist.
		float horizon_fade = smoothstep(0.02, 0.26, dir.y);
		col = mix(col, cloud_col, cloud_alpha * horizon_fade * 0.94);
	}

	COLOR = col;
}
