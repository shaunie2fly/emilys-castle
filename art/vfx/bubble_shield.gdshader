shader_type canvas_item;

uniform float pixel_size = 54.0;
uniform float hits_left = 2.0;
uniform float impact_flash = 0.0;
uniform float pop_progress = 0.0;
uniform float alpha_mult = 1.0;

vec3 rainbow_film(float t) {
	vec3 a = vec3(0.76, 0.86, 0.96);
	vec3 b = vec3(0.24, 0.16, 0.22);
	vec3 c = vec3(1.0, 1.0, 1.0);
	vec3 d = vec3(0.45, 0.80, 0.15);
	return a + b * cos(6.283185 * (c * t + d));
}

void fragment() {
	vec2 px = floor(UV * pixel_size);
	vec2 p = ((px + 0.5) / pixel_size) * 2.0 - 1.0;
	float r = length(p);
	float ang = atan(p.y, p.x);

	if (pop_progress > 0.001) {
		float ring_r = mix(0.84, 1.02, pop_progress);
		float ring_w = mix(0.11, 0.025, pop_progress);
		float in_ring = abs(r - ring_r) < ring_w ? 1.0 : 0.0;
		float burst_hash = fract(sin(floor(ang * 14.0) * 19.31 + floor(r * 18.0) * 7.13) * 43758.5453);
		float mask = step(pop_progress * 0.82, burst_hash) * in_ring;
		if (mask < 0.5) {
			discard;
		}
		vec3 pcol = mix(rainbow_film(ang / 6.283185 + TIME * 0.6), vec3(1.0, 0.98, 0.92), 0.55);
		COLOR = vec4(pcol, (1.0 - pop_progress) * 0.95 * alpha_mult);
	} else {
		// Organic soap-bubble wobble around the outer contour
		float wobble = sin(ang * 3.0 + TIME * 4.2) * 0.018 + cos(ang * 2.0 - TIME * 3.1) * 0.014;
		float rw = r - wobble;

		if (rw > 0.94) {
			discard;
		}

		float is_damaged = step(hits_left, 1.5);

		// Swirling pastel iridescent soap film
		float film_phase = ang * 0.16 + p.y * 0.42 - p.x * 0.25 + TIME * 0.48;
		vec3 film = rainbow_film(film_phase);
		vec3 warm_shift = mix(vec3(1.0, 0.58, 0.78), vec3(1.0, 0.86, 0.46), 0.5 + 0.5 * sin(ang * 2.0 + TIME * 5.0));
		film = mix(film, warm_shift, is_damaged * 0.48);

		// Translucent glassy interior with diagonal soap-film band
		float diag = (p.x * 0.72 + p.y * 0.68) + sin(TIME * 1.9 + p.y * 2.0) * 0.08;
		float band = smoothstep(0.18, 0.02, abs(diag + 0.12)) * 0.16;
		vec3 col = mix(vec3(0.72, 0.94, 1.0), film, 0.58);
		float alpha = 0.12 + band * 0.65 + smoothstep(0.35, 0.90, rw) * 0.16;

		// Soft cyan-pink Fresnel rim
		if (rw > 0.72) {
			float rim_t = smoothstep(0.72, 0.90, rw);
			col = mix(col, film * 1.08 + vec3(0.08, 0.08, 0.12), rim_t * 0.85);
			alpha = mix(alpha, 0.76, rim_t);
		}

		// Subtle indigo-plum pixel outline to match chunky sprite aesthetic
		if (rw > 0.895) {
			col = mix(vec3(0.28, 0.20, 0.48), film, 0.40);
			alpha = 0.74;
		}

		// Shimmering crackle flecks along rim when down to 1 hit left
		if (is_damaged > 0.5 && rw > 0.66 && rw <= 0.895) {
			float crack_n = fract(sin(floor(ang * 10.0) * 12.9898 + floor(TIME * 9.0) * 4.1414) * 43758.5453);
			if (crack_n > 0.88) {
				col = vec3(1.0, 0.92, 0.74);
				alpha = 0.90;
			}
		}

		// Crisp top-left pixel gloss crescent + secondary dot + bottom-right bounce glint
		float in_gloss_band = step(0.56, rw) * step(rw, 0.72);
		float gloss_angle = smoothstep(-2.72, -2.52, ang) * smoothstep(-1.62, -1.85, ang);
		if (in_gloss_band > 0.5 && gloss_angle > 0.65) {
			col = mix(col, vec3(1.0, 1.0, 1.0), 0.90);
			alpha = 0.94;
		}
		if (length(p - vec2(-0.56, 0.04)) < 0.075) {
			col = vec3(0.95, 1.0, 1.0);
			alpha = 0.88;
		}
		float bounce_angle = smoothstep(0.32, 0.50, ang) * smoothstep(1.18, 0.96, ang);
		if (step(0.66, rw) * step(rw, 0.76) > 0.5 && bounce_angle > 0.70) {
			col = mix(col, vec3(1.0, 0.92, 0.78), 0.65);
			alpha = max(alpha, 0.62);
		}

		// Expanding white-gold ripple flash when absorbing a hit
		if (impact_flash > 0.01) {
			float wave_r = mix(0.25, 0.92, 1.0 - impact_flash);
			float wave_band = smoothstep(0.14, 0.0, abs(rw - wave_r));
			col = mix(col, vec3(1.0, 0.98, 0.92), clamp(impact_flash * 0.58 + wave_band * impact_flash * 0.85, 0.0, 1.0));
			alpha = clamp(alpha + impact_flash * 0.32 + wave_band * impact_flash * 0.45, 0.0, 1.0);
		}

		COLOR = vec4(col, clamp(alpha * alpha_mult, 0.0, 1.0));
	}
}
