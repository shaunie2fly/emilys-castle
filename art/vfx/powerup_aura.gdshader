shader_type canvas_item;

uniform float pixel_size = 58.0;
uniform int aura_mode = 0;
uniform float alpha_mult = 1.0;
uniform float pulse_boost = 0.0;

vec3 rush_palette(float t) {
	vec3 a = vec3(0.86, 0.78, 0.80);
	vec3 b = vec3(0.14, 0.22, 0.20);
	vec3 c = vec3(1.0, 1.0, 1.0);
	vec3 d = vec3(0.05, 0.22, 0.58);
	return a + b * cos(6.283185 * (c * t + d));
}

void fragment() {
	vec2 px = floor(UV * pixel_size);
	vec2 p = ((px + 0.5) / pixel_size) * 2.0 - 1.0;
	float r = length(p);
	float ang = atan(p.y, p.x);

	if (r > 0.98) {
		discard;
	}

	if (aura_mode == 0) {
		// Starlight Rush: counter-rotating golden/cyan/pink pixel arcs + 6-point glints
		float inner_glow = smoothstep(0.92, 0.15, r) * (0.14 + pulse_boost * 0.22);
		float arc_a = smoothstep(0.15, 0.75, sin(ang * 3.0 + TIME * 4.2));
		float arc_b = smoothstep(0.20, 0.82, cos(ang * 2.0 - TIME * 5.0));
		float band_a = step(0.76, r) * step(r, 0.88) * arc_a;
		float band_b = step(0.66, r) * step(r, 0.76) * arc_b;
		float star_glint = pow(max(0.0, cos(ang * 6.0 - TIME * 3.2)), 10.0) * step(0.80, r) * step(r, 0.95);

		vec3 col_a = mix(vec3(1.0, 0.88, 0.34), rush_palette(ang * 0.16 + TIME * 0.65), 0.55);
		vec3 col_b = mix(vec3(0.56, 0.96, 1.0), vec3(1.0, 0.54, 0.88), 0.5 + 0.5 * sin(ang * 2.0 + TIME * 3.8));
		vec3 col = mix(vec3(1.0, 0.92, 0.58), col_a, clamp(band_a, 0.0, 1.0));
		col = mix(col, col_b, clamp(band_b * 0.85, 0.0, 1.0));
		col = mix(col, vec3(1.0, 1.0, 0.92), clamp(star_glint + pulse_boost * 0.55, 0.0, 1.0));

		float alpha = inner_glow + band_a * 0.74 + band_b * 0.58 + star_glint * 0.90;
		COLOR = vec4(col, clamp(alpha * alpha_mult, 0.0, 1.0));
	} else {
		// Star Magnet: inward-pulling golden concentric wave + dashed outer ring + cardinal diamonds
		float inner_field = smoothstep(0.94, 0.20, r) * (0.10 + pulse_boost * 0.18);
		float wave_r = mix(0.96, 0.44, fract(TIME * 0.95));
		float wave_band = smoothstep(0.08, 0.0, abs(r - wave_r)) * smoothstep(0.42, 0.65, wave_r) * 0.68;

		float dash_angle = fract((ang + TIME * 1.1) / 6.283185 * 12.0);
		float dash_ring = step(0.80, r) * step(r, 0.90) * step(0.40, dash_angle);

		float cardinal = pow(max(0.0, abs(cos((ang + TIME * 0.75) * 2.0))), 18.0);
		float anchors = cardinal * step(0.75, r) * step(r, 0.96);

		vec3 gold_warm = vec3(1.0, 0.80, 0.20);
		vec3 gold_bright = vec3(1.0, 0.96, 0.62);
		vec3 col = mix(gold_warm, gold_bright, clamp(wave_band + anchors + pulse_boost * 0.6, 0.0, 1.0));
		float alpha = inner_field + wave_band + dash_ring * 0.66 + anchors * 0.92;
		COLOR = vec4(col, clamp(alpha * alpha_mult, 0.0, 1.0));
	}
}
